---
title: "Hands-on Analytics Lab: Deduplication, Cohorts và Query Debugging"
type: lesson
domain: data-engineering
tags: [sql, analytics, deduplication, row-number, idempotency, scd-type-2, point-in-time-join, data-quality, invariant-checks, cohort-retention, rolling-window, date-spine, explain-analyze, query-plan, sargability, partition-pruning]
status: growing
confidence: high
lang: vi
created: 2026-11-25
updated: 2026-11-25
sources:
  - "PostgreSQL Documentation - 14.1 Using EXPLAIN (14.1.1 EXPLAIN Basics, 14.1.2 EXPLAIN ANALYZE: cost vs actual time, rows, loops, Rows Removed by Filter, BUFFERS implied by ANALYZE, BEGIN/ROLLBACK for data-modifying statements): https://www.postgresql.org/docs/current/using-explain.html"
  - "PostgreSQL 18 Release Notes - EXPLAIN changes (BUFFERS included automatically in EXPLAIN ANALYZE, fractional row counts, index lookups reported per index scan node): https://www.postgresql.org/docs/18/release-18.html"
  - "PostgreSQL Documentation - Table Partitioning, sections Partition Pruning and Best Practices for Declarative Partitioning (WHERE clauses compatible with partition bound constraints, Subplans Removed, enable_partition_pruning, partition key may be an expression): https://www.postgresql.org/docs/current/ddl-partitioning.html"
  - "Markus Winand, Use The Index, Luke! - Execution plans, PostgreSQL operations (Seq Scan, Index Scan, Bitmap scans, Nested Loops, Hash Join, Sort, HashAggregate): https://use-the-index-luke.com/sql/explain-plan and https://use-the-index-luke.com/sql/explain-plan/postgresql/operations"
  - "Markus Winand, Use The Index, Luke! - Functions in the WHERE clause (functions are black boxes, index on expression): https://use-the-index-luke.com/sql/where-clause/functions and https://use-the-index-luke.com/sql/where-clause/functions/case-insensitive-search"
  - "Markus Winand, Use The Index, Luke! - Obfuscated conditions: Dates (explicit range condition instead of TRUNC on the column): https://use-the-index-luke.com/sql/where-clause/obfuscation/dates"
  - "SQLite Documentation - EXPLAIN QUERY PLAN (SCAN vs SEARCH, COVERING INDEX, USE TEMP B-TREE, output format not stable): https://www.sqlite.org/eqp.html"
  - "SQLite Documentation - Window Functions (rows numbered in the order defined by the window ORDER BY or in arbitrary order otherwise, window functions only in result set and ORDER BY, default frame, version 3.25.0 / 3.28.0): https://www.sqlite.org/windowfunctions.html"
  - "DuckDB Documentation - Window Functions (row_number, QUALIFY, default frame, results not well-defined without ordering): https://duckdb.org/docs/stable/sql/functions/window_functions"
  - "Repo glossary note - SCD (Slowly Changing Dimension), structure only: 60-glossary/scd.md"
related:
  - ../../../10-knowledge/data-engineering/sql-for-analytics.md
---
## Mục tiêu bài học

Sau bài học này, bạn có thể:

- Khử trùng (`deduplicate`) dữ liệu sự kiện thô bằng `ROW_NUMBER() OVER (PARTITION BY event_id ORDER BY ...)` sao cho kết quả **tất định** và `idempotent`: sắp theo version của hệ nguồn chứ không theo thứ tự đến, có `tie-breaker` duy nhất, và lọc thuộc tính thay đổi được (`status`) **sau** khi chọn `rn = 1`.
- Viết `point-in-time join` với bảng lịch sử `SCD Type 2` bằng khoảng nửa mở `valid_from <= t < valid_to`, giải thích vì sao `BETWEEN` nhân bản dòng đúng ở mốc biên và vì sao `is_current = 1` làm "viết lại lịch sử".
- Viết các câu query kiểm tra bất biến (`grain`, bảo toàn số dòng và tổng tiền qua `JOIN`, không chồng lấn version, mẫu số cohort đầy đủ, mỗi ngày lịch một dòng) trước khi tin dùng một bảng `cohort retention` hoặc `rolling 7-day`.
- Đọc các dấu hiệu cơ bản trong `EXPLAIN ANALYZE` của PostgreSQL: `cost` so với `actual time`, `rows` ước lượng so với thực tế, `loops`, `Rows Removed by Filter`, `Seq Scan` so với `Index Scan`, `Nested Loop` chạy lặp nhiều lần, và hàm bọc quanh cột làm mất khả năng dùng index hoặc có thể làm mất `partition pruning`.

## Lý thuyết

### 1. Khử trùng sự kiện thô: ba tầng định danh và bốn luật

Dữ liệu thanh toán đi qua webhook thường được giao **ít nhất một lần** (`at-least-once`): cùng một thanh toán có thể đến nhiều lần, và version cũ có thể đến muộn hơn version mới (do retry hoặc backfill). Trước khi viết bất kỳ query nào, hãy tách rõ ba tầng định danh:

| Tầng | Cột trong lab | Ý nghĩa |
|---|---|---|
| Bản giao (`delivery`) | `ingest_id`, `ingested_at` | Một lần dữ liệu được nạp vào kho. Thứ tự đến không phản ánh thứ tự nghiệp vụ. |
| Version | `updated_at` | Một trạng thái của thanh toán do hệ nguồn tạo ra (`authorized` rồi `settled`, hoặc `settled` rồi `refunded`). |
| Thực thể nghiệp vụ | `event_id` | Một thanh toán. Đây là `grain` đích sau khi khử trùng: **một dòng cho mỗi `event_id`**. |

Mẫu chuẩn (SQLite và PostgreSQL không có `QUALIFY`, nên phải tính `ROW_NUMBER` trong `CTE` rồi lọc ở bước ngoài, vì window function chỉ được xuất hiện trong danh sách `SELECT` và `ORDER BY`, theo SQLite Documentation - Window Functions):

```sql
WITH ranked AS (
  SELECT r.*,
         ROW_NUMBER() OVER (
           PARTITION BY event_id
           ORDER BY updated_at DESC, ingest_id DESC
         ) AS rn
  FROM raw_payment_events AS r
)
SELECT * FROM ranked WHERE rn = 1;
```

DuckDB có thêm mệnh đề `QUALIFY rn = 1` để lọc trực tiếp trên kết quả window function mà không cần `CTE` (DuckDB Documentation - Window Functions). Đây là mở rộng, không phải chuẩn SQL.

Bốn luật làm cho phép khử trùng đúng và `idempotent` (chạy lại trên cùng dữ liệu đầu vào luôn ra cùng kết quả):

1. **Sắp theo version của hệ nguồn, không theo thứ tự đến.** `ORDER BY ingested_at DESC` chọn "bản đến sau cùng". Khi một version cũ được retry và đến muộn, nó sẽ đè lên version mới. Kết quả khi đó phụ thuộc vào thời điểm mạng giao lại, không phụ thuộc dữ liệu nghiệp vụ.
2. **Luôn có `tie-breaker` duy nhất.** Tài liệu chỉ định nghĩa thứ tự đánh số theo các khoá trong `ORDER BY` của window: SQLite Documentation nói `row_number()` đánh số theo thứ tự do `ORDER BY` của window xác định, còn nếu không có `ORDER BY` thì theo thứ tự tùy ý ("arbitrary order"); DuckDB Documentation cũng lưu ý kết quả không được định nghĩa rõ khi thiếu thứ tự. Với các dòng **hoà nhau** trên mọi khoá `ORDER BY` (giao lặp y hệt, hoặc bản phát lại đã sửa số tiền nhưng giữ nguyên `updated_at`), không tài liệu nào cam kết thứ tự giữa chúng. Vì vậy, trong thực hành phải coi lựa chọn `rn = 1` giữa các dòng hoà là không tất định: chạy lại (hoặc đổi plan, đổi engine) có thể chọn dòng khác, tức là mất tính `idempotent`. Cách sửa là thêm một cột duy nhất vào cuối `ORDER BY` để không còn dòng nào hoà (ở đây là `ingest_id DESC`, theo luật nghiệp vụ "bản phát lại sau thắng").
3. **Lọc thuộc tính thay đổi được sau khi chọn `rn = 1`.** Viết `WHERE status = 'settled'` bên trong `CTE` trước `ROW_NUMBER` sẽ loại version mới nhất (`refunded`) ra khỏi tập xếp hạng, làm version cũ (`settled`) "hồi sinh" thành `rn = 1`. Ngược lại, lọc trước trên thuộc tính **không đổi** giữa các version (ví dụ `event_time`, thời điểm khách tạo thanh toán) là an toàn và còn giảm khối lượng phải sắp xếp.
4. **Khử trùng trên toàn bộ lịch sử của khoá, không chỉ trong lô mới.** Đây là lưu ý thực hành cho pipeline chạy tăng dần (`incremental`): nếu mỗi lần chạy chỉ khử trùng trong lô vừa nạp rồi `INSERT` nối vào bảng đích, cùng một `event_id` xuất hiện ở hai lô sẽ thành hai dòng. Phải xếp hạng lại trên hợp của bảng đích và lô mới, hoặc ghi đè theo khoá (`MERGE` / upsert). Xem thêm hub note [Idempotent data pipeline](../../../10-knowledge/data-engineering/idempotent-data-pipeline.md).

---

### 2. Point-in-time join với SCD Type 2

Bảng `SCD Type 2` (xem cấu trúc trong glossary [SCD (Slowly Changing Dimension)](../../../60-glossary/scd.md)) giữ nhiều dòng cho một khách hàng, mỗi dòng có khoảng hiệu lực. Câu hỏi phân tích thường là "segment của khách **tại thời điểm thanh toán** là gì", nên điều kiện join phải chứa cả khoá lẫn thời gian.

Quy ước an toàn nhất là **khoảng nửa mở** `[valid_from, valid_to)`: `valid_to` của version cũ bằng đúng `valid_from` của version mới, version hiện hành dùng mốc cầm canh `'9999-12-31 00:00:00'`. Khi đó mỗi thời điểm `t` thuộc **đúng một** version:

```sql
JOIN customer_segment_history AS h
  ON h.customer_id = e.customer_id
 AND e.event_time >= h.valid_from
 AND e.event_time <  h.valid_to
```

Bốn bẫy thường gặp:

- **`BETWEEN` ở mốc biên.** `t BETWEEN valid_from AND valid_to` bao gồm cả hai đầu mút. Thanh toán xảy ra đúng `00:00:00` của ngày đổi segment khớp cả version cũ (vì `t <= valid_to`) lẫn version mới (vì `t >= valid_from`). Quan hệ thanh toán với lịch sử biến thành `1:N`, và đó chính là `fan-out` của Bài 03: tổng tiền bị cộng hai lần mà không có lỗi nào báo ra.
- **Lấy segment bằng `is_current = 1`.** Cách này cho kết quả của `SCD Type 1`: mọi thanh toán quá khứ bị gán segment hôm nay. Khi khách đổi segment sau kỳ báo cáo, số liệu tháng cũ "tự đổi" mỗi lần chạy lại.
- **Khe hở giữa các version.** Nếu `valid_to` của version cũ nhỏ hơn `valid_from` của version mới, thanh toán rơi vào khe hở sẽ bị `INNER JOIN` loại bỏ (mất doanh thu), còn `LEFT JOIN` thì cho segment `NULL`. Ví dụ trong glossary dùng quy ước đóng theo **ngày** (`valid_to = 2026-02-28`, version mới từ `2026-03-01`). Nếu so cột `TIMESTAMP` với `valid_to = '2026-02-28'` (tức `00:00:00`), giao dịch lúc `15:00` ngày 28/02 rơi đúng vào khe hở. Trước khi join, hãy kiểm tra quy ước của bảng lịch sử.
- **Chồng lấn version.** Hai version cùng hiệu lực tại một thời điểm cũng gây nhân bản. Câu kiểm tra chuẩn cho khoảng nửa mở: hai khoảng `a` và `b` giao nhau khi và chỉ khi `a.valid_from < b.valid_to AND b.valid_from < a.valid_to`.

![SCD Type 2 boundary join: BETWEEN vs half-open interval](../../../assets/sql-for-analytics-06-scd2-boundary-join.png)
<!-- alt: SCD Type 2 boundary join trap. Payment PAY-13 of customer 201 happens exactly at 2026-10-15 00:00, the instant the mass version ends and the affluent version starts. A closed BETWEEN condition matches both versions so the payment is counted twice. A half-open condition valid_from <= t < valid_to matches only the affluent version and keeps one row per payment. -->

---

### 3. Kiểm tra bất biến trước khi tin con số

Một bảng phân tích chỉ đáng tin khi bạn **chứng minh được** `grain` và tổng của nó, chứ không phải khi query chạy không lỗi. Mỗi bước biến đổi nên đi kèm một câu kiểm tra trả về `expected_value`, `actual_value` và `PASS` / `FAIL`:

| Bước | Bất biến | Câu kiểm tra |
|---|---|---|
| Khử trùng | Một dòng cho mỗi khoá | `COUNT(*)` của bảng sau khử trùng bằng `COUNT(DISTINCT event_id)` của bảng thô |
| Bảng lịch sử | Không chồng lấn version | Self-join đếm cặp giao nhau, kỳ vọng `0` |
| Join `N:1` với dimension | Bảo toàn số dòng và tổng tiền | `COUNT(*)` và `SUM(amount)` trước join bằng sau join |
| Cohort | Mẫu số đầy đủ | `cohort_size` đếm từ **toàn bộ** bảng đăng ký, không đếm từ tập khách đã hoạt động |
| Rolling theo ngày | Mỗi ngày lịch một dòng | Số dòng bằng số ngày trong khoảng, kể cả ngày không có giao dịch |
| Đối soát nguồn | Tổng khớp hệ nguồn | `SUM` của mart bằng `SUM` của bảng nguồn đã khử trùng trên cùng khoảng thời gian |

Khung mẫu gom nhiều kiểm tra thành một bảng kết quả bằng `UNION ALL` (dùng `UNION ALL` để không vô tình gộp hai dòng kiểm tra giống nhau). Đây là **khung (skeleton)**, chưa chạy độc lập được: `latest`, `facts_before_join` và `facts_after_join` là các `CTE` bạn đã định nghĩa ở các bước trước trong cùng câu `WITH`. Bản chạy được đầy đủ nằm ở Bài 4 của [lab/solution.sql](lab/solution.sql).

```sql
-- Skeleton: latest, facts_before_join, facts_after_join là các CTE từ các bước trước
-- (WITH ranked AS (...), latest AS (...), facts_before_join AS (...), facts_after_join AS (...))
SELECT 1 AS check_id, 'dedup_one_row_per_event' AS check_name,
       (SELECT COUNT(DISTINCT event_id) FROM raw_payment_events) AS expected_value,
       (SELECT COUNT(*) FROM latest) AS actual_value
UNION ALL
SELECT 2, 'join_preserves_rows',
       (SELECT COUNT(*) FROM facts_before_join),
       (SELECT COUNT(*) FROM facts_after_join);
```

![Analytics pipeline with an invariant check at every step](../../../assets/sql-for-analytics-06-invariant-checks.png)
<!-- alt: Analytics pipeline with invariant checks. Raw payment deliveries are deduplicated to one latest version per event_id, filtered to settled payments after deduplication, joined point-in-time to SCD Type 2 history, and feed a cohort retention mart and a rolling 7-day mart. Each step has a check: rows equal distinct event_id, no overlapping SCD versions, row count and amount unchanged by the join, cohort denominator from all signups, and one row per calendar day. -->

#### Cohort retention theo tháng

1. **Gán cohort** từ bảng đăng ký: `cohort_month = strftime('%Y-%m', signup_at)` trên SQLite (trên PostgreSQL dùng `date_trunc('month', signup_at)`).
2. **Tập hoạt động** lấy từ bảng thanh toán **đã khử trùng**, lọc `status = 'settled'` trên version mới nhất, rồi thu về `DISTINCT (customer_id, tháng hoạt động)`.
3. **`month_offset`** theo tháng lịch: `(năm * 12 + tháng)` của tháng hoạt động trừ `(năm * 12 + tháng)` của tháng đăng ký. Không chia số ngày cho 30, vì khách đăng ký ngày 31/08 và thanh toán ngày 01/09 phải ở `month_offset = 1`.
4. **Mẫu số** là số khách đăng ký của cohort, gồm cả khách chưa từng thanh toán. Đếm mẫu số từ tập khách hoạt động ở tháng 0 sẽ thổi phồng retention, thậm chí vượt 100%.
5. **Tử số** là `COUNT(DISTINCT customer_id)`, không phải số giao dịch: một khách thanh toán hai lần trong tháng vẫn chỉ là một khách được giữ chân.

#### Rolling 7 ngày: `ROWS` đếm dòng, không đếm ngày

`SUM(x) OVER (ORDER BY day ROWS BETWEEN 6 PRECEDING AND CURRENT ROW)` cộng **7 dòng**, không phải 7 ngày lịch. Nếu bảng theo ngày chỉ có những ngày phát sinh giao dịch, cửa sổ sẽ với ra xa hơn 7 ngày. Hai cách sửa:

- **Date spine:** sinh đủ mọi ngày (SQLite dùng recursive `CTE` với `date(day, '+1 day')`, PostgreSQL dùng `generate_series`), `LEFT JOIN` số liệu ngày, `COALESCE(..., 0)`, rồi mới áp `ROWS BETWEEN 6 PRECEDING AND CURRENT ROW`. Khi đó mỗi dòng đúng là một ngày.
- **`RANGE` theo khoảng giá trị:** PostgreSQL 11+ cho phép `RANGE BETWEEN INTERVAL '6 days' PRECEDING AND CURRENT ROW` khi `ORDER BY` theo cột date/timestamp. SQLite (3.28+) chỉ hỗ trợ `RANGE` với offset khi `ORDER BY` là một biểu thức số duy nhất, nên phải đổi ngày sang số (ví dụ `julianday`). Cách này không tạo dòng cho ngày trống, nên dashboard vẫn cần date spine nếu muốn hiện đủ mọi ngày.

Bẫy đi kèm: nếu lọc `WHERE day >= '2026-10-01'` **cùng cấp** với window function, các ngày cuối tháng 9 bị loại trước khi tính cửa sổ, nên rolling của 01/10 đến 06/10 thiếu dữ liệu. Hãy tính window trên khoảng rộng hơn (lùi 6 ngày) rồi lọc ở query ngoài.

---

### 4. Đọc `EXPLAIN ANALYZE` của PostgreSQL

`EXPLAIN` in kế hoạch thực thi kèm **ước lượng**. `EXPLAIN ANALYZE` **chạy thật** câu lệnh và in thêm số đo thực tế. Vì chạy thật, mọi tác dụng phụ đều xảy ra; muốn phân tích một câu `UPDATE` / `DELETE` mà không đổi dữ liệu, hãy bọc trong `BEGIN; ... ROLLBACK;` (PostgreSQL Documentation, 14.1.2). Trên tài liệu hiện hành, tùy chọn `ANALYZE` cũng tự bật `BUFFERS` (tắt bằng `EXPLAIN (ANALYZE, BUFFERS OFF)`).

**Lưu ý phiên bản.** Các plan mẫu dưới đây được sinh từ PostgreSQL bản mới (18 trở lên). Release notes của PostgreSQL 18 liệt kê ba thay đổi liên quan: `EXPLAIN ANALYZE` tự kèm output `BUFFERS`, `EXPLAIN` in số dòng có phần thập phân, và mỗi node index scan báo số lần tra index (dòng `Index Searches`). Trên server PostgreSQL 17 trở về trước, bạn sẽ thấy `actual ... rows` là số nguyên, không có dòng `Index Searches`, và không có các dòng `Buffers` (kể cả mục `Planning: Buffers`) trừ khi viết rõ `EXPLAIN (ANALYZE, BUFFERS)`.

Plan mẫu dưới đây **trích nguyên văn từ PostgreSQL Documentation 14.1.2** (bảng `tenk1` của bộ regression test, không phải dữ liệu lab):

```text
EXPLAIN ANALYZE SELECT * FROM tenk1 WHERE ten < 7;

 Seq Scan on tenk1  (cost=0.00..470.00 rows=7000 width=244) (actual time=0.030..1.995 rows=7000.00 loops=1)
   Filter: (ten < 7)
   Rows Removed by Filter: 3000
   Buffers: shared hit=345
 Planning Time: 0.102 ms
 Execution Time: 2.145 ms
```

Cách đọc:

- `cost=0.00..470.00` là chi phí ước lượng theo **đơn vị tùy ý** (chi phí khởi động..tổng chi phí), còn `actual time` tính bằng **mili-giây thật**. Hai loại số này không so trực tiếp với nhau được.
- `rows=7000` (ước lượng) so với `rows=7000.00` (thực tế) là tín hiệu quan trọng nhất. `rows` là số dòng node **trả ra**, không phải số dòng nó quét. Tài liệu nhấn mạnh việc cần xem nhất là ước lượng có gần thực tế không.
- `Rows Removed by Filter: 3000` nghĩa là node đọc 10000 dòng và loại 3000. Ở đây `Seq Scan` là hợp lý vì điều kiện giữ 70% bảng. `Seq Scan` không mặc nhiên xấu; nó đáng nghi khi điều kiện rất chọn lọc (giữ vài dòng) mà `Rows Removed by Filter` lại khổng lồ.

Plan join mẫu, cũng **trích nguyên văn từ cùng mục tài liệu**:

```text
EXPLAIN ANALYZE SELECT *
FROM tenk1 t1, tenk2 t2
WHERE t1.unique1 < 10 AND t1.unique2 = t2.unique2;

 Nested Loop  (cost=4.65..118.50 rows=10 width=488) (actual time=0.017..0.051 rows=10.00 loops=1)
   Buffers: shared hit=36 read=6
   ->  Bitmap Heap Scan on tenk1 t1  (cost=4.36..39.38 rows=10 width=244) (actual time=0.009..0.017 rows=10.00 loops=1)
         Recheck Cond: (unique1 < 10)
         Heap Blocks: exact=10
         Buffers: shared hit=3 read=5 written=4
         ->  Bitmap Index Scan on tenk1_unique1  (cost=0.00..4.36 rows=10 width=0) (actual time=0.004..0.004 rows=10.00 loops=1)
               Index Cond: (unique1 < 10)
               Index Searches: 1
               Buffers: shared hit=2
   ->  Index Scan using tenk2_unique2 on tenk2 t2  (cost=0.29..7.90 rows=1 width=244) (actual time=0.003..0.003 rows=1.00 loops=10)
         Index Cond: (unique2 = t1.unique2)
         Index Searches: 10
         Buffers: shared hit=24 read=6
 Planning:
   Buffers: shared hit=15 dirtied=9
 Planning Time: 0.485 ms
 Execution Time: 0.073 ms
```

- `Nested Loop` chạy node con bên trong **một lần cho mỗi dòng** của node ngoài. Node `Index Scan` bên trong có `loops=10`: các số `actual time` và `rows` là **trung bình mỗi lần chạy**, phải nhân với `loops` để ra tổng (ở đây 1 dòng x 10 lần = 10 dòng). Chi phí ước lượng của vòng lặp cũng được tính bằng chi phí node ngoài cộng `10 * 7.90` cho node trong.
- `Nested Loop` rất rẻ khi node ngoài nhỏ và node trong tra index. Nó thành thảm họa khi planner **ước lượng** node ngoài nhỏ (ví dụ `rows=10`) nhưng **thực tế** trả ra rất nhiều dòng: node trong bị chạy lại theo đúng số đó (`loops` khổng lồ). Dấu hiệu nhận biết là `rows` ước lượng lệch xa `rows` thực tế ở node ngoài, đi kèm `loops` lớn ở node trong. Thống kê do lệnh `ANALYZE` thu thập là đầu vào của ước lượng, nên thống kê cũ là nghi phạm đầu tiên. `Hash Join` (nạp một bên vào bảng băm rồi dò bên kia) thường hợp với hai tập lớn.
- `Index Cond` là điều kiện dùng để **tra** index; `Filter` là điều kiện áp **sau khi** đã đọc dòng. Một điều kiện mà bạn tưởng dùng index nhưng lại nằm ở `Filter` của `Seq Scan` là tín hiệu cần xem lại cách viết.

#### Hàm bọc quanh cột: mất index, và có thể mất partition pruning

Với optimizer, hàm là "hộp đen" (Use The Index, Luke!): `TRUNC(sale_date)` là một thứ hoàn toàn khác `sale_date`, nên index thường trên `sale_date` không dùng để tra được. Các điều kiện như `WHERE date(event_time) = '2026-10-05'`, `strftime('%Y-%m', event_time) = '2026-10'` hay `date_trunc('month', event_time) = ...` cho **kết quả đúng** nhưng buộc engine tính hàm trên từng dòng. Hai cách sửa:

- Viết lại thành **điều kiện khoảng tường minh** trên cột trần (nửa mở): `event_time >= '2026-10-01 00:00:00' AND event_time < '2026-11-01 00:00:00'`. Use The Index, Luke! khuyên luôn cân nhắc cách này khi so sánh ngày.
- Hoặc tạo index trên đúng biểu thức (`index on expression` trên PostgreSQL, `function-based index` trên Oracle). Biểu thức trong query phải khớp chính xác biểu thức của index.

`Partition pruning` của PostgreSQL loại bỏ những partition không thể chứa dòng thoả `WHERE`. Điều tài liệu (mục Partition Pruning và Best Practices for Declarative Partitioning trong Table Partitioning) khẳng định là: chỉ các mệnh đề `WHERE` **tương thích với ràng buộc biên partition** mới dùng được để prune. Ví dụ `WHERE logdate >= DATE '2008-01-01'` khiến plan chỉ còn `Seq Scan on measurement_y2008m01`. Partition bị loại ở pha khởi tạo không hiện trong plan; số lượng của chúng xem ở dòng `Subplans Removed`.

Từ đó rút ra một **nguyên tắc thực hành** (không phải câu trích từ tài liệu): hãy so **khoá partition trần** với hằng số hoặc tham số, ví dụ `logdate >= DATE '2026-10-01' AND logdate < DATE '2026-11-01'`, thay vì bọc khoá trong hàm như `date_trunc('month', logdate) = ...`, vì một điều kiện trên biểu thức khác khoá partition có thể không tương thích với ràng buộc biên. Ngoại lệ: khoá partition có thể chính là một biểu thức (ví dụ `PARTITION BY RANGE (date_trunc('month', logdate))`); khi đó điều kiện viết trên đúng biểu thức ấy vẫn có thể prune. Trong mọi trường hợp, hãy xác nhận bằng `EXPLAIN`: plan có còn quét **mọi** partition hay không.

#### SQLite: chỉ có `EXPLAIN QUERY PLAN`

SQLite không có `EXPLAIN ANALYZE`. `EXPLAIN QUERY PLAN` in cây kế hoạch dạng `SCAN t1` (quét toàn bộ) hoặc `SEARCH t1 USING INDEX i1 (a=?)` (chỉ duyệt một phần dòng). `USING COVERING INDEX` nghĩa là chỉ cần đọc index, và `USE TEMP B-TREE FOR ORDER BY` nghĩa là phải sắp xếp tạm. Tài liệu SQLite cảnh báo định dạng output chỉ dùng để debug tương tác và có thể đổi giữa các phiên bản. Bạn có thể tự thử trên dữ liệu lab (không chấm điểm):

```sql
CREATE INDEX idx_raw_event_time ON raw_payment_events (event_time);

EXPLAIN QUERY PLAN
SELECT COUNT(*) FROM raw_payment_events
WHERE strftime('%Y-%m', event_time) = '2026-10';

EXPLAIN QUERY PLAN
SELECT COUNT(*) FROM raw_payment_events
WHERE event_time >= '2026-10-01 00:00:00' AND event_time < '2026-11-01 00:00:00';
```

Câu đầu chỉ có thể `SCAN` (dù có thể quét qua covering index, nó vẫn duyệt hết). Câu sau có thể `SEARCH ... (event_time>? AND event_time<?)`. Bỏ `EXPLAIN QUERY PLAN` đi để chạy thật, cả hai đều đếm ra 11 dòng (bản giao `ingest_id` 11 đến 21, tính trên bảng thô chưa khử trùng): kết quả giống nhau, chỉ khác cách truy cập.

---

## Ví dụ

Các ví dụ chạy trên dữ liệu của Lab (`raw_payment_events`: 24 bản giao của 17 thanh toán; `customer_segment_history`: 12 version của 8 khách). Trích các dòng liên quan:

| ingest_id | event_id | customer_id | status | amount_vnd | event_time | updated_at | ingested_at |
|---|---|---|---|---|---|---|---|
| 12 | PAY-09 | 203 | authorized | 250000 | 2026-10-05 08:30:00 | 2026-10-05 08:30:05 | 2026-10-05 08:31:00 |
| 13 | PAY-09 | 203 | settled | 250000 | 2026-10-05 08:30:00 | 2026-10-05 08:40:00 | 2026-10-05 08:41:00 |
| 14 | PAY-09 | 203 | authorized | 250000 | 2026-10-05 08:30:00 | 2026-10-05 08:30:05 | 2026-10-05 09:30:00 |
| 16 | PAY-11 | 204 | settled | 900000 | 2026-10-07 13:00:00 | 2026-10-07 13:05:00 | 2026-10-07 13:06:00 |
| 17 | PAY-11 | 204 | settled | 950000 | 2026-10-07 13:00:00 | 2026-10-07 13:05:00 | 2026-10-07 15:00:00 |
| 20 | PAY-13 | 201 | settled | 700000 | 2026-10-15 00:00:00 | 2026-10-15 00:01:00 | 2026-10-15 00:02:00 |

### Ví dụ 1: Sắp theo thứ tự đến so với sắp theo version

Bản giao `14` là retry của version `authorized` cũ, đến muộn lúc `09:30`. Hai cách xếp hạng cho kết quả khác nhau:

```sql
WITH ranked AS (
  SELECT ingest_id, event_id, status, amount_vnd,
         ROW_NUMBER() OVER (PARTITION BY event_id ORDER BY ingested_at DESC) AS rn_arrival,
         ROW_NUMBER() OVER (PARTITION BY event_id
                            ORDER BY updated_at DESC, ingest_id DESC) AS rn_version
  FROM raw_payment_events
  WHERE event_id IN ('PAY-09', 'PAY-11')
)
SELECT event_id, ingest_id, status, amount_vnd, rn_arrival, rn_version
FROM ranked
ORDER BY event_id, ingest_id;
```

Kết quả (5 dòng):

| event_id | ingest_id | status | amount_vnd | rn_arrival | rn_version |
|---|---|---|---|---|---|
| PAY-09 | 12 | authorized | 250000 | 3 | 3 |
| PAY-09 | 13 | settled | 250000 | 2 | 1 |
| PAY-09 | 14 | authorized | 250000 | 1 | 2 |
| PAY-11 | 16 | settled | 900000 | 2 | 2 |
| PAY-11 | 17 | settled | 950000 | 1 | 1 |

- Với `rn_arrival = 1`, `PAY-09` bị chọn là `authorized`: một thanh toán đã `settled` biến mất khỏi báo cáo doanh thu.
- `PAY-11` có hai bản cùng `updated_at = '2026-10-07 13:05:00'`. Nếu chỉ viết `ORDER BY updated_at DESC`, hai dòng hoà nhau trên khoá sắp xếp duy nhất, không có thứ tự được cam kết, nên `rn = 1` có thể là `900000` hoặc `950000`. `ingest_id DESC` khoá cứng lựa chọn là `950000`.

### Ví dụ 2: `BETWEEN` nhân bản thanh toán ở mốc đổi segment

Khách `201` có version `mass` hiệu lực `['2026-08-05 10:00:00', '2026-10-15 00:00:00')` và `affluent` từ `'2026-10-15 00:00:00'`. Thanh toán `PAY-13` xảy ra đúng mốc đó.

```sql
-- SAI: BETWEEN bao gồm cả valid_to
SELECT e.event_id, h.customer_sk, h.segment
FROM raw_payment_events AS e
JOIN customer_segment_history AS h
  ON h.customer_id = e.customer_id
 AND e.event_time BETWEEN h.valid_from AND h.valid_to
WHERE e.event_id = 'PAY-13'
ORDER BY h.customer_sk;
```

| event_id | customer_sk | segment |
|---|---|---|
| PAY-13 | 1 | mass |
| PAY-13 | 2 | affluent |

Thay điều kiện join bằng `e.event_time >= h.valid_from AND e.event_time < h.valid_to` thì chỉ còn đúng 1 dòng: `PAY-13 | 2 | affluent`.

### Ví dụ 3: Một câu kiểm tra bất biến bắt được lỗi trên

Kiểm tra số dòng và tổng tiền trước và sau join cho các thanh toán `settled` của tháng 10, khi dùng `BETWEEN`:

```sql
WITH ranked AS (
  SELECT e.*,
         ROW_NUMBER() OVER (PARTITION BY event_id
                            ORDER BY updated_at DESC, ingest_id DESC) AS rn
  FROM raw_payment_events AS e
),
oct_settled AS (
  SELECT event_id, customer_id, amount_vnd, event_time
  FROM ranked
  WHERE rn = 1
    AND status = 'settled'
    AND event_time >= '2026-10-01 00:00:00'
    AND event_time <  '2026-11-01 00:00:00'
)
SELECT COUNT(*)                   AS joined_rows,
       COUNT(DISTINCT o.event_id) AS distinct_events,
       SUM(o.amount_vnd)          AS joined_amount
FROM oct_settled AS o
JOIN customer_segment_history AS h
  ON h.customer_id = o.customer_id
 AND o.event_time BETWEEN h.valid_from AND h.valid_to;
```

| joined_rows | distinct_events | joined_amount |
|---|---|---|
| 7 | 5 | 3950000 |

`joined_rows` (7) khác `distinct_events` (5) nghĩa là `grain` "một dòng một thanh toán" đã vỡ; tổng tiền thật của 5 thanh toán là `2650000`, bị thổi phồng thêm `1300000` (`PAY-13` 700000 và `PAY-14` 600000 đều nằm đúng mốc biên). Với điều kiện nửa mở, kết quả là `5 | 5 | 2650000`.

---

## Lab

Thực hành trên ba bảng `customers`, `customer_segment_history` và `raw_payment_events` (chạy trên SQLite 3.25+ hoặc ngay trên trình duyệt ở khung lab của trang này; mỗi bài là một câu `SELECT` duy nhất, có thể mở đầu bằng `WITH`):

- Đề bài (tạo bảng, nạp dữ liệu và 6 bài từ phát hiện trùng lặp tới debug rolling 7 ngày): [lab/exercise.sql](lab/exercise.sql)
- Lời giải kèm số dòng, giá trị mong đợi và phân tích vì sao cách viết ngây thơ sai: [lab/solution.sql](lab/solution.sql)

Sau khi làm xong Lab, làm quiz:

```bash
python scripts/quiz.py 40-courses/sql-for-analytics/06-analytics-lab-debugging/quiz.yml
```

## Tóm tắt

- Khử trùng theo version của hệ nguồn (`updated_at DESC`) kèm `tie-breaker` duy nhất (`ingest_id DESC`), không theo thứ tự đến; tài liệu chỉ định nghĩa thứ tự theo các khoá `ORDER BY`, nên các dòng hoà nhau không có thứ tự được cam kết và pipeline có thể mất tính `idempotent`.
- Lọc thuộc tính thay đổi được (`status`) sau khi chọn `rn = 1`; lọc trước chỉ an toàn với thuộc tính không đổi giữa các version (`event_time`).
- Join `SCD Type 2` bằng khoảng nửa mở `valid_from <= t < valid_to`: `BETWEEN` nhân bản dòng ở mốc biên, `is_current = 1` viết lại lịch sử, khe hở làm rơi dòng.
- Trước khi tin một mart, chạy kiểm tra bất biến: số dòng bằng số khoá, số dòng và tổng tiền không đổi qua join `N:1`, version không chồng lấn, mẫu số cohort lấy từ toàn bộ khách đăng ký, mỗi ngày lịch một dòng.
- `ROWS BETWEEN 6 PRECEDING` đếm 7 dòng chứ không phải 7 ngày: cần date spine (hoặc `RANGE` theo interval) và lọc khoảng hiển thị ở query ngoài, sau khi đã tính window.
- Trong `EXPLAIN ANALYZE`: `cost` là đơn vị tùy ý, `actual time` là mili-giây; so `rows` ước lượng với thực tế; nhân với `loops`; cảnh giác `Nested Loop` có `loops` lớn và hàm bọc quanh cột (mất index; so khoá partition trần để giữ `partition pruning`, rồi xác nhận bằng `EXPLAIN`). Câu lệnh được chạy thật, nên với lệnh ghi dữ liệu hãy bọc `BEGIN ... ROLLBACK`.

## Tự đúc kết vào hub note

Sau khi chạy xong Lab và làm Quiz, mở hub note [SQL for analytics](../../../10-knowledge/data-engineering/sql-for-analytics.md), mục `### 6. Hands-on Analytics Lab: Deduplication, Cohorts và Query Debugging`, và **tự viết bằng lời của bạn** câu trả lời cho 3 câu hỏi ở đó: (1) điều gì làm phép khử trùng hoặc join `SCD Type 2` mất tính `idempotent` hay nhân bản dòng ở mốc biên, (2) những câu kiểm tra bất biến nào bạn sẽ chạy trước khi tin một bảng `cohort retention` hoặc `rolling 7-day`, (3) những dấu hiệu nào trong `EXPLAIN ANALYZE` cho thấy query chậm hoặc ước lượng sai. Bạn cũng có thể bổ sung định nghĩa của riêng mình cho `Table grain` trong mục `## Thuật ngữ cần nắm` dựa trên các kiểm tra `grain` vừa làm. Chỉ đánh dấu `[x]` khi đã tự giải thích được mà không cần nhìn lại bài.
