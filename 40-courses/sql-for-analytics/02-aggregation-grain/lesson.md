---
title: "Aggregation: GROUP BY, HAVING, Table Grain và Conditional Aggregates"
type: lesson
domain: data-engineering
tags: [sql, analytics, aggregation, group-by, having, table-grain, null-handling, conditional-aggregation, pivot, filter-clause]
status: growing
confidence: high
lang: vi
created: 2026-11-25
updated: 2026-11-25
sources:
  - "PostgreSQL Documentation - 7.2.3 The GROUP BY and HAVING Clauses (ungrouped columns, functional dependency on primary key, WHERE before grouping vs HAVING after, aggregates without GROUP BY form a single group): https://www.postgresql.org/docs/current/queries-table-expressions.html"
  - "PostgreSQL Documentation - Aggregate Functions (except count, aggregates return NULL when no rows are selected; sum of no rows is NULL; avg(integer) returns numeric; array_agg includes nulls; use coalesce): https://www.postgresql.org/docs/current/functions-aggregate.html"
  - "PostgreSQL Documentation - Chapter 7 Queries: https://www.postgresql.org/docs/current/queries.html"
  - "SQLite Documentation - Built-in Aggregate Functions (avg always floating point, count(X) vs count(*), sum vs total on no non-NULL input, DISTINCT in single-argument aggregates, FILTER clause): https://www.sqlite.org/lang_aggfunc.html"
  - "SQLite Documentation - SELECT (bare columns in an aggregate query): https://www.sqlite.org/lang_select.html"
  - "SQLite Documentation - Quirks, section 6: Aggregate Queries Can Contain Non-Aggregate Result Columns That Are Not In The GROUP BY Clause (min/max bare column behaviour): https://www.sqlite.org/quirks.html"
  - "SQLite Release 3.30.0 (added FILTER clause on aggregate functions): https://www.sqlite.org/releaselog/3_30_0.html"
  - "DuckDB Documentation - GROUP BY clause and GROUP BY ALL: https://duckdb.org/docs/stable/sql/query_syntax/groupby"
  - "DuckDB Documentation - FILTER clause (pivoting vs CASE WHEN, FILTER does not automatically remove NULL values from rows that do satisfy the condition): https://duckdb.org/docs/stable/sql/query_syntax/filter"
  - "DuckDB Documentation - SQL Introduction: https://duckdb.org/docs/stable/sql/introduction"
  - "Mode SQL Tutorial - Intermediate SQL: COUNT, SUM, AVG (AVG ignores nulls; sometimes treat nulls as 0), GROUP BY, HAVING, CASE: https://mode.com/sql-tutorial"
related:
  - ../../../10-knowledge/data-engineering/sql-for-analytics.md
---
## Mục tiêu bài học

Sau bài học này, bạn có thể:

- Phát biểu `table grain` của một bảng hoặc một kết quả query ("một dòng = một đơn", "một dòng = một merchant trên một kênh"), dự đoán grain thay đổi ra sao sau `GROUP BY`, và giải thích vì sao một cột không nằm trong `GROUP BY` cũng không nằm trong hàm aggregate (`bare column`) bị PostgreSQL và DuckDB báo lỗi, còn SQLite lại âm thầm trả về giá trị của một dòng tuỳ ý.
- Dự đoán chính xác kết quả của `COUNT(*)`, `COUNT(col)`, `COUNT(DISTINCT col)`, `SUM(col)` và `AVG(col)` khi cột có `NULL` hoặc khi tập đầu vào rỗng, và quyết định khi nào cần `COALESCE(col, 0)` trước khi tính trung bình (dựa trên nghĩa nghiệp vụ của `NULL`).
- Đặt điều kiện đúng chỗ: lọc dòng bằng `WHERE` trước khi gom nhóm, lọc nhóm bằng `HAVING` sau khi gom nhóm, và nhận ra khi nào chuyển một điều kiện từ `HAVING` sang `WHERE` (hoặc ngược lại) làm thay đổi con số.
- Viết `conditional aggregation` bằng `COUNT`/`SUM` kết hợp `CASE WHEN` hoặc mệnh đề `FILTER (WHERE ...)` để xoay cột (`pivot`) một báo cáo trạng thái trong một lần quét bảng, và tự kiểm tra kết quả bằng bất biến tổng.

## Lý thuyết

### 1. Table grain: một dòng đại diện cho cái gì?

`Table grain` là câu trả lời cho câu hỏi "một dòng trong bảng (hoặc trong kết quả query) đại diện cho thực thể nào". Bảng `payment_orders` trong Lab có grain **một dòng = một đơn thanh toán**, được bảo đảm bởi khoá `order_id`. Thói quen quan trọng nhất trước khi viết một câu aggregate là tự viết ra grain đầu ra mong muốn bằng một câu, rồi mới viết `GROUP BY`.

`GROUP BY` là phép **đổi grain**: nó gom mọi dòng có cùng giá trị trên các cột nhóm thành **đúng một dòng kết quả** cho mỗi tổ hợp giá trị khác nhau (PostgreSQL Documentation, 7.2.3):

| Câu query | Grain đầu vào | Grain đầu ra | Khoá của kết quả |
|---|---|---|---|
| `FROM payment_orders` | 1 dòng = 1 đơn | 1 dòng = 1 đơn | `order_id` |
| `... GROUP BY merchant_id` | 1 dòng = 1 đơn | 1 dòng = 1 merchant | `merchant_id` |
| `... GROUP BY merchant_id, channel` | 1 dòng = 1 đơn | 1 dòng = 1 merchant trên 1 kênh | `(merchant_id, channel)` |
| Có aggregate nhưng không có `GROUP BY` | 1 dòng = 1 đơn | Đúng 1 dòng cho toàn bộ tập | (không có) |

Các hệ quả cần nhớ:

- **Các cột nhóm trở thành khoá của kết quả.** Một cách kiểm tra grain nhanh: `SELECT COUNT(*), COUNT(DISTINCT order_id) FROM payment_orders;` phải cho hai số bằng nhau. Mẫu tìm khoá bị trùng là `GROUP BY key HAVING COUNT(*) > 1`.
- **`NULL` được gom thành một nhóm riêng.** Khi `GROUP BY status`, mọi dòng `status IS NULL` rơi vào cùng một nhóm có khoá `NULL`, không bị loại bỏ như ở `WHERE`.
- **`GROUP BY` chỉ tạo nhóm từ những dòng đang có.** Merchant chưa phát sinh đơn nào sẽ không xuất hiện trong `SELECT merchant_id, COUNT(*) FROM payment_orders GROUP BY merchant_id`, chứ không hiện ra với số `0`. Muốn có dòng `0` phải đi từ bảng `merchants` và `LEFT JOIN` (Bài 03).
- **Aggregate không có `GROUP BY` vẫn là gom nhóm.** PostgreSQL 7.2.3 ghi rõ: query có aggregate mà không có `GROUP BY` tạo ra một nhóm duy nhất, nên luôn trả về một dòng, kể cả khi `WHERE` không giữ lại dòng nào (trừ khi `HAVING` loại chính nhóm đó). Ngược lại, có `GROUP BY` mà đầu vào rỗng thì kết quả có 0 dòng.
- **Số đếm `DISTINCT` không cộng dồn được qua các nhóm.** Với dữ liệu Lab, mỗi ngày 01, 02, 03/10 đều có 5 khách hàng khác nhau, nhưng cả ba ngày chỉ có 8 khách khác nhau chứ không phải 15, vì cùng một khách có thể mua ở nhiều ngày. Muốn số của cả kỳ, phải chạy lại `COUNT(DISTINCT customer_id)` ở grain cả kỳ.

#### Bare column: cột không nằm trong GROUP BY lẫn aggregate

Sau khi gom nhóm, mỗi nhóm `merchant_id = 20` chứa 5 đơn trên 3 kênh khác nhau. Nếu `SELECT` thêm cột `channel` trần (không bọc aggregate), engine không biết nên trả về kênh nào. Các engine xử lý khác nhau:

- **Chuẩn SQL và PostgreSQL:** báo lỗi. PostgreSQL 7.2.3: "if a table is grouped, columns that are not listed in GROUP BY cannot be referenced except in aggregate expressions". Thông báo lỗi có dạng `column "payment_orders.channel" must appear in the GROUP BY clause or be used in an aggregate function`. Ngoại lệ là `functional dependency`: PostgreSQL chỉ nhận ra functional dependency khi khoá chính của bảng nằm trong `GROUP BY`; khi đó các cột khác của chính bảng đó được phép xuất hiện, vì mỗi nhóm chỉ có một giá trị. Chuẩn SQL cho phép rộng hơn (ví dụ dựa trên các khoá `UNIQUE NOT NULL` khác), và PostgreSQL cũng chấp nhận hằng số và tham chiếu tới query bên ngoài (outer reference) trong `SELECT`. Việc nới lỏng theo khoá chính là tính năng của PostgreSQL; DuckDB không áp dụng và vẫn đòi đưa cột vào `GROUP BY` hoặc bọc bằng `ANY_VALUE()`.
- **DuckDB:** cũng báo lỗi `Binder Error`, gợi ý thêm cột vào `GROUP BY` hoặc bọc bằng `ANY_VALUE(col)`. DuckDB còn có cú pháp riêng `GROUP BY ALL` (tự nhóm theo mọi cột không bọc aggregate trong `SELECT`), giúp grain của `SELECT` luôn khớp với grain của `GROUP BY`. Cú pháp này là **dialect-specific**, không dùng trong Lab.
- **SQLite:** **không báo lỗi** (SQLite Quirks, mục 6). Cột trần nhận giá trị từ một dòng tuỳ ý trong nhóm; trường hợp đặc biệt là khi query có đúng một `min()` hoặc `max()`, cột trần lấy từ dòng đạt giá trị min/max đó (hoà thì lại tuỳ ý). Đây là bẫy nguy hiểm nhất trong lab chạy SQLite: câu query sai về grain vẫn chạy và trả về con số trông hợp lý. Không bao giờ dựa vào hành vi này trong code cần chạy được trên engine khác.

![GROUP BY and HAVING in the logical query order](../../../assets/sql-for-analytics-02-group-having-order.png)
<!-- alt: GROUP BY and HAVING in the logical query order. Rows flow from FROM at order grain through WHERE row filtering, then GROUP BY changes the grain to one row per merchant, aggregates are computed per group, HAVING filters whole groups, SELECT may output only group keys and aggregates, then ORDER BY and LIMIT run. Two traps are marked as misconceptions: an aggregate inside WHERE fails because groups do not exist yet, and a bare column in SELECT is an error in PostgreSQL but an arbitrary row value in SQLite. -->

---

### 2. Aggregate functions và NULL

Quy tắc chung (PostgreSQL Aggregate Functions; SQLite Built-in Aggregate Functions; Mode SQL Tutorial): **các aggregate trên một cột bỏ qua `NULL`**, chỉ `COUNT(*)` đếm dòng bất kể giá trị.

| Biểu thức | Đếm/tính trên gì | Khi nhóm có `NULL` | Khi đầu vào rỗng (0 dòng) |
|---|---|---|---|
| `COUNT(*)` | Số dòng trong nhóm | Đếm cả dòng có `NULL` | `0` |
| `COUNT(col)` | Số dòng có `col IS NOT NULL` | Bỏ qua `NULL` | `0` |
| `COUNT(DISTINCT col)` | Số giá trị khác nhau, không tính `NULL` | Bỏ qua `NULL` | `0` |
| `SUM(col)` | Tổng các giá trị khác `NULL` | Bỏ qua `NULL` | `NULL`, không phải `0` |
| `AVG(col)` | `SUM(col) / COUNT(col)` | Mẫu số chỉ gồm dòng khác `NULL` | `NULL` |
| `MIN(col)`, `MAX(col)` | Nhỏ nhất / lớn nhất | Bỏ qua `NULL` | `NULL` |

Những điểm hay sai:

- **`SUM` trên tập rỗng là `NULL`.** PostgreSQL ghi rõ "sum of no rows returns null, not zero as one might expect" và gợi ý dùng `coalesce`. Viết `COALESCE(SUM(amount), 0)` khi báo cáo cần số `0`. SQLite có thêm hàm riêng `total()` luôn trả về số thực và cho `0.0` khi không có giá trị nào (dialect-specific).
- **`NULL` lan truyền ở mức dòng trước khi vào aggregate.** `SUM(gross_amount - discount_amount)` không lỗi, nhưng mọi dòng có `discount_amount IS NULL` cho hiệu số `NULL` và bị `SUM` bỏ qua, nên cả giá trị đơn đó biến mất khỏi tổng. Phải viết `SUM(gross_amount - COALESCE(discount_amount, 0))`.
- **Kiểu trả về của `AVG` khác nhau.** SQLite: `avg()` luôn trả về số thực khi có ít nhất một giá trị khác `NULL`, kể cả cột `INTEGER`. PostgreSQL: `avg(integer)` trả về `numeric` (hiển thị như `3.6250000000000000`). Nhưng nếu bạn tự chia `SUM(col) / COUNT(*)` trên cột nguyên thì vẫn dính `integer division` (Bài 01) trên SQLite và PostgreSQL: hãy viết `SUM(col) * 1.0 / COUNT(*)`.
- **`COUNT(DISTINCT col)` trong SQLite chỉ nhận một đối số.** SQLite chỉ cho `DISTINCT` trong aggregate một đối số; đếm tổ hợp nhiều cột cần cách khác (subquery), sẽ gặp ở Bài 04.

#### Khi nào bọc COALESCE(col, 0) trước AVG?

`AVG(col)` và `AVG(COALESCE(col, 0))` trả lời **hai câu hỏi khác nhau**, vì mẫu số khác nhau:

- `AVG(col)` = trung bình trên các dòng **có giá trị**. Đúng khi `NULL` nghĩa là "không biết / không áp dụng". Ví dụ `csat_score IS NULL` là khách chưa đánh giá: coi là 0 điểm sẽ kéo điểm hài lòng xuống sai lệch.
- `AVG(COALESCE(col, 0))` = trung bình trên **mọi dòng**, coi `NULL` là `0`. Đúng khi nghiệp vụ định nghĩa `NULL` là "bằng 0". Ví dụ `discount_amount IS NULL` nghĩa là đơn không dùng khuyến mãi, và câu hỏi là "mỗi đơn trung bình được giảm bao nhiêu".

Quy tắc thực hành: trước khi viết `AVG`, hãy tự hỏi "mẫu số là những dòng nào" và "`NULL` ở cột này nghĩa là gì theo nghiệp vụ". Nếu nghĩa của `NULL` không được ghi trong data dictionary, đừng tự đoán: hỏi chủ dữ liệu.

---

### 3. WHERE so với HAVING

Theo logical query processing order mở rộng từ Bài 01: `FROM -> WHERE -> GROUP BY -> HAVING -> SELECT -> DISTINCT -> ORDER BY -> LIMIT`. PostgreSQL 7.2.3 mô tả: sau khi qua bộ lọc `WHERE`, bảng trung gian mới được gom nhóm bằng `GROUP BY`, rồi loại bớt các dòng nhóm bằng `HAVING`.

| | `WHERE` | `HAVING` |
|---|---|---|
| Chạy khi nào | Trước khi gom nhóm | Sau khi gom nhóm |
| Lọc cái gì | Từng dòng đầu vào | Từng nhóm (dòng kết quả đã gom) |
| Dùng được aggregate? | Không: `WHERE COUNT(*) >= 4` lỗi trên mọi engine (SQLite báo `misuse of aggregate`) | Có: `HAVING COUNT(*) >= 4` |
| Tham chiếu cột | Mọi cột của bảng nguồn | Cột nhóm hoặc biểu thức aggregate |

**Bắt buộc dùng `HAVING`** khi điều kiện phụ thuộc vào giá trị tổng hợp của cả nhóm: "merchant có từ 4 đơn trở lên", "khách có tổng chi tiêu trên 5 triệu", "khoá bị trùng (`COUNT(*) > 1`)".

**Nên dùng `WHERE`** cho mọi điều kiện trên từng dòng (trạng thái, kênh, khoảng thời gian). Ngoài việc giảm số dòng phải gom nhóm, chỗ đặt điều kiện **thay đổi nghĩa của con số**:

- `WHERE status = 'settled' ... HAVING COUNT(*) >= 2` nghĩa là "merchant có ít nhất 2 đơn settled", và mọi aggregate khác trong `SELECT` cũng chỉ tính trên đơn settled.
- Bỏ `WHERE` và chỉ viết `HAVING COUNT(*) >= 2` nghĩa là "merchant có ít nhất 2 đơn bất kỳ trạng thái", và `SUM` sẽ cộng cả đơn huỷ, hoàn tiền.
- Nếu cần vừa đếm toàn bộ đơn vừa lọc theo số đơn settled, không đưa `status` vào `WHERE` được (sẽ mất các đơn khác khỏi `COUNT(*)`); hãy dùng conditional aggregate trong `HAVING`, ví dụ `HAVING COUNT(*) FILTER (WHERE status = 'settled') >= 2`.

**Lưu ý dialect về alias:** chuẩn SQL và PostgreSQL không cho dùng alias của `SELECT` trong `HAVING` (vì `HAVING` chạy trước `SELECT`), nên hãy lặp lại biểu thức aggregate. PostgreSQL có mở rộng cho phép `GROUP BY` theo tên cột đầu ra; SQLite và DuckDB nới lỏng hơn và chấp nhận alias ở cả `HAVING`. Để code chạy được trên mọi engine, lặp lại biểu thức trong `HAVING`, chỉ dùng alias ở `ORDER BY`.

---

### 4. Conditional aggregation và pivot trong một lần quét bảng

Báo cáo vận hành thường cần xoay trạng thái thành cột: mỗi dòng là một kênh, các cột là số đơn `settled`, `refunded`, `cancelled`... Cách ngây thơ là viết nhiều query (mỗi trạng thái một query) rồi ghép lại; cách đúng là đặt điều kiện **bên trong** aggregate để mỗi cột chỉ "nhìn thấy" những dòng nó cần, còn bảng chỉ được quét một lần.

Ba cách viết tương đương để đếm đơn settled trong mỗi nhóm:

```sql
COUNT(CASE WHEN status = 'settled' THEN 1 END)        -- không có ELSE: dòng khác cho NULL, COUNT bỏ qua
SUM(CASE WHEN status = 'settled' THEN 1 ELSE 0 END)   -- cộng 1 hoặc 0
COUNT(*) FILTER (WHERE status = 'settled')            -- mệnh đề FILTER chuẩn SQL
```

Và để cộng tiền có điều kiện: `SUM(CASE WHEN status = 'settled' THEN gross_amount ELSE 0 END)` hoặc `SUM(gross_amount) FILTER (WHERE status = 'settled')`.

Các bẫy kinh điển:

1. **`COUNT(CASE WHEN ... THEN 1 ELSE 0 END)` đếm mọi dòng.** `0` không phải `NULL`, nên `COUNT` đếm luôn cả dòng không khớp và trả về tổng số dòng của nhóm. Với `COUNT` thì bỏ `ELSE`; với `SUM` thì dùng `ELSE 0`.
2. **`SUM(CASE ... END)` không có `ELSE` trả về `NULL` cho nhóm không có dòng khớp,** chứ không phải `0`. Ngược lại, `COUNT` luôn trả về `0`. Với `FILTER`, `SUM(x) FILTER (WHERE ...)` cũng là `NULL` khi không dòng nào khớp, nên cần `COALESCE(..., 0)` nếu báo cáo cần số.
3. **Điều kiện trong `CASE` vẫn tuân theo `three-valued logic`.** Cột "chưa chốt" định nghĩa là `pending` hoặc chưa có trạng thái phải viết `status = 'pending' OR status IS NULL`; viết `status NOT IN ('settled', 'refunded', 'cancelled')` sẽ làm rơi dòng `NULL` y như ở `WHERE`.
4. **`FILTER` lọc dòng chứ không lọc giá trị.** DuckDB Documentation nhấn mạnh: `FILTER` không tự loại `NULL` của những dòng thoả điều kiện. Hệ quả tuỳ vào aggregate đặt trước `FILTER`:
   - Với `COUNT(col)` và `SUM(col)`, điều này không đổi kết quả vì bản thân aggregate đã bỏ qua `NULL`.
   - `COUNT(*) FILTER (WHERE ...)` đếm **mọi dòng khớp điều kiện**, kể cả khi các cột khác của dòng đó là `NULL`. Với dữ liệu Lab, `COUNT(*) FILTER (WHERE status = 'settled')` = 9, còn `COUNT(csat_score) FILTER (WHERE status = 'settled')` = 6 vì 3 đơn settled chưa được đánh giá.
   - Với aggregate **không** bỏ qua `NULL` (ví dụ `list`, `first`, `last` của DuckDB, hay `array_agg` của PostgreSQL vốn gom cả giá trị `NULL`; đều là dialect-specific), muốn loại `NULL` phải viết rõ trong điều kiện: `FILTER (WHERE status = 'settled' AND csat_score IS NOT NULL)`.

**Hỗ trợ của `FILTER`:** chuẩn SQL:2003; PostgreSQL từ 9.4; SQLite từ 3.30.0 (release log: "Add support for the FILTER clause on aggregate functions"); DuckDB có hỗ trợ, và tài liệu DuckDB gọi `FILTER` là cú pháp pivot gọn hơn `CASE WHEN`. Khi cần chạy trên engine cũ hoặc không có `FILTER`, `CASE WHEN` bên trong aggregate là cách khả chuyển nhất. DuckDB còn có câu lệnh `PIVOT` riêng (dialect-specific, không dùng trong Lab).

**Bất biến kiểm tra pivot:** nếu các cột pivot phủ kín mọi trạng thái (kể cả `NULL`) và không chồng lấn nhau, thì tổng các cột pivot của mỗi dòng phải bằng `COUNT(*)` của dòng đó. Nếu tổng nhỏ hơn, gần như chắc chắn có trạng thái bị bỏ sót (thường là `NULL`); nếu lớn hơn, có hai cột cùng đếm một dòng.

---

## Ví dụ

Các ví dụ dùng bảng `payment_orders` trong Lab: 16 đơn (`2001` đến `2016`) của 4 merchant (`10`, `20`, `30`, `40`), tiền tính bằng VND. `discount_amount IS NULL` nghĩa là đơn không dùng khuyến mãi (giảm 0 VND); `csat_score IS NULL` nghĩa là khách chưa đánh giá.

| order_id | customer_id | merchant_id | channel | status | gross_amount | discount_amount | csat_score | created_at |
|---|---|---|---|---|---|---|---|---|
| 2001 | 501 | 10 | app | settled | 2000000 | 200000 | 5 | 2026-10-01 08:00:00 |
| 2002 | 502 | 10 | web | settled | 1000000 | *NULL* | *NULL* | 2026-10-01 09:30:00 |
| 2003 | 501 | 10 | app | refunded | 500000 | *NULL* | 2 | 2026-10-02 10:00:00 |
| 2004 | 503 | 10 | qr_pos | pending | 800000 | 0 | *NULL* | 2026-10-03 11:00:00 |
| 2005 | 504 | 20 | qr_pos | settled | 300000 | *NULL* | 4 | 2026-10-01 12:00:00 |
| 2006 | 504 | 20 | qr_pos | settled | 200000 | *NULL* | 5 | 2026-10-02 12:30:00 |
| 2007 | 505 | 20 | app | settled | 600000 | 100000 | 3 | 2026-10-02 13:00:00 |
| 2008 | 502 | 20 | web | cancelled | 400000 | *NULL* | *NULL* | 2026-10-03 14:00:00 |
| 2009 | 506 | 20 | app | *NULL* | 700000 | *NULL* | *NULL* | 2026-10-03 15:00:00 |
| 2010 | 503 | 30 | web | settled | 5000000 | 500000 | 4 | 2026-10-01 16:00:00 |
| 2011 | 507 | 30 | app | refunded | 3000000 | 300000 | 1 | 2026-10-02 17:00:00 |
| 2012 | 503 | 30 | web | settled | 2500000 | 100000 | *NULL* | 2026-10-03 18:00:00 |
| 2013 | 508 | 40 | app | settled | 900000 | *NULL* | *NULL* | 2026-10-01 19:00:00 |
| 2014 | 508 | 40 | app | pending | 900000 | *NULL* | *NULL* | 2026-10-02 20:00:00 |
| 2015 | 505 | 40 | web | cancelled | 1200000 | *NULL* | *NULL* | 2026-10-03 21:00:00 |
| 2016 | 501 | 40 | qr_pos | settled | 400000 | 40000 | 5 | 2026-10-03 22:00:00 |

### Ví dụ 1: Đổi grain và bẫy bare column

Bài toán: với merchant `20` và `30`, đếm số đơn và tổng `gross_amount` theo từng kênh.

Câu sai về grain:

```sql
-- SAI: channel không nằm trong GROUP BY và không bọc aggregate
SELECT merchant_id, channel, COUNT(*) AS order_count
FROM payment_orders
WHERE merchant_id IN (20, 30)
GROUP BY merchant_id;
```

- PostgreSQL: `ERROR: column "payment_orders.channel" must appear in the GROUP BY clause or be used in an aggregate function`.
- DuckDB: `Binder Error` cùng ý nghĩa.
- SQLite: chạy được và trả về 2 dòng (`20 | ? | 5`, `30 | ? | 3`) với `channel` lấy từ một đơn tuỳ ý trong nhóm. Con số `5` là của cả merchant chứ không phải của kênh đang hiện, nên báo cáo sai mà không có cảnh báo nào.

Câu đúng: grain mong muốn là "một dòng = một merchant trên một kênh", nên cả hai cột phải nằm trong `GROUP BY`:

```sql
SELECT merchant_id,
       channel,
       COUNT(*)          AS order_count,
       SUM(gross_amount) AS total_gross
FROM payment_orders
WHERE merchant_id IN (20, 30)
GROUP BY merchant_id, channel
ORDER BY merchant_id, channel;
```

Kết quả (5 dòng; tổng `order_count` = 8 = số đơn của hai merchant, đúng bất biến grain):

| merchant_id | channel | order_count | total_gross |
|---|---|---|---|
| 20 | app | 2 | 1300000 |
| 20 | qr_pos | 2 | 500000 |
| 20 | web | 1 | 400000 |
| 30 | app | 1 | 3000000 |
| 30 | web | 2 | 7500000 |

---

### Ví dụ 2: COUNT, AVG, NULL và tập rỗng

```sql
SELECT COUNT(*)                    AS all_rows,
       COUNT(status)               AS status_known,
       COUNT(DISTINCT status)      AS status_kinds,
       COUNT(csat_score)           AS rated_orders,
       AVG(csat_score)             AS avg_csat_rated,
       AVG(COALESCE(csat_score, 0)) AS avg_csat_zero_filled
FROM payment_orders;
```

Kết quả trên SQLite (1 dòng):

| all_rows | status_known | status_kinds | rated_orders | avg_csat_rated | avg_csat_zero_filled |
|---|---|---|---|---|---|
| 16 | 15 | 4 | 8 | 3.625 | 1.8125 |

- `COUNT(status)` = 15 vì đơn `2009` chưa có trạng thái; `COUNT(DISTINCT status)` = 4 (`settled`, `pending`, `refunded`, `cancelled`) vì `NULL` không được tính là một giá trị.
- Tổng điểm của 8 đơn đã đánh giá là 29: `AVG(csat_score)` = 29 / 8 = 3.625 là điểm hài lòng đúng. `AVG(COALESCE(csat_score, 0))` = 29 / 16 = 1.8125 coi 8 khách chưa đánh giá là chấm 0 điểm, sai nghiệp vụ.
- Trên PostgreSQL, hai cột `AVG` có kiểu `numeric` và hiển thị nhiều chữ số thập phân hơn, nhưng giá trị như trên.

`NULL` như một nhóm khi `GROUP BY`:

```sql
SELECT status,
       COUNT(*)      AS order_count,
       COUNT(status) AS status_count
FROM payment_orders
GROUP BY status
ORDER BY status;
```

Kết quả trên SQLite (5 dòng; SQLite xếp `NULL` lên đầu khi `ASC`, PostgreSQL xếp xuống cuối):

| status | order_count | status_count |
|---|---|---|
| *NULL* | 1 | 0 |
| cancelled | 2 | 2 |
| pending | 2 | 2 |
| refunded | 2 | 2 |
| settled | 9 | 9 |

Tập rỗng: merchant `50` chưa có đơn nào.

```sql
SELECT COUNT(*)                       AS n,
       SUM(gross_amount)              AS total_gross,
       COALESCE(SUM(gross_amount), 0) AS total_gross_safe,
       AVG(gross_amount)              AS avg_gross
FROM payment_orders
WHERE merchant_id = 50;
```

Kết quả: đúng 1 dòng `0 | NULL | 0 | NULL`. Thêm `GROUP BY merchant_id` vào cuối câu trên thì kết quả có **0 dòng**, vì không có nhóm nào được tạo ra.

---

### Ví dụ 3: Conditional aggregation và bẫy chuyển điều kiện vào WHERE

Bài toán: liệt kê merchant có ít nhất một đơn bị hoàn tiền, kèm tổng số đơn, số đơn settled và tổng giá trị đã hoàn.

```sql
SELECT merchant_id,
       COUNT(*)                                                  AS total_orders,
       COUNT(*) FILTER (WHERE status = 'settled')                AS settled_orders,
       SUM(CASE WHEN status = 'refunded' THEN gross_amount ELSE 0 END) AS refunded_gross
FROM payment_orders
GROUP BY merchant_id
HAVING COUNT(*) FILTER (WHERE status = 'refunded') >= 1
ORDER BY merchant_id;
```

Kết quả (2 dòng):

| merchant_id | total_orders | settled_orders | refunded_gross |
|---|---|---|---|
| 10 | 4 | 2 | 500000 |
| 30 | 3 | 2 | 3000000 |

Bẫy: nếu nghĩ "chỉ cần merchant có đơn refunded" rồi đưa điều kiện vào `WHERE status = 'refunded'` (bỏ `HAVING`), câu query vẫn trả về đúng hai merchant `10` và `30`, nhưng **mọi aggregate đều sai** vì các đơn không phải `refunded` đã bị loại trước khi gom nhóm:

| merchant_id | total_orders | settled_orders | refunded_gross |
|---|---|---|---|
| 10 | 1 | 0 | 500000 |
| 30 | 1 | 0 | 3000000 |

Bài học: điều kiện chọn **nhóm** ("có ít nhất một đơn refunded") nằm ở `HAVING` với conditional aggregate; điều kiện ở `WHERE` thu hẹp **dữ liệu đầu vào** của mọi cột aggregate. Trên engine không có `FILTER`, thay `COUNT(*) FILTER (WHERE status = 'refunded')` bằng `COUNT(CASE WHEN status = 'refunded' THEN 1 END)`.

---

## Lab

Lab dùng một bảng `payment_orders` (16 đơn) tự tạo và nạp dữ liệu trong file đề. Chạy trực tiếp trên trình duyệt (SQLite qua sql.js) hoặc SQLite 3.30+ trên máy; lời giải cũng chạy được trên PostgreSQL và DuckDB.

- Đề bài (tạo bảng, nạp dữ liệu và 6 bài tăng dần: grain, NULL trong aggregate, WHERE và HAVING, pivot, bẫy grain trung bình, debug): [lab/exercise.sql](lab/exercise.sql)
- Lời giải kèm số dòng, giá trị kỳ vọng và phân tích vì sao cách viết ngây thơ sai: [lab/solution.sql](lab/solution.sql)

Sau khi làm xong Lab, làm quiz:

```bash
python scripts/quiz.py 40-courses/sql-for-analytics/02-aggregation-grain/quiz.yml
```

## Tóm tắt

- `GROUP BY` đổi grain: các cột nhóm trở thành khoá của kết quả, mỗi tổ hợp giá trị (kể cả `NULL`) thành đúng một dòng. Viết grain đầu ra bằng một câu trước khi viết query, và kiểm tra bằng bất biến tổng (tổng số đếm theo nhóm bằng số dòng đầu vào).
- Mọi cột trong `SELECT` của query có gom nhóm phải nằm trong `GROUP BY` hoặc trong aggregate (PostgreSQL chỉ nới lỏng khi khoá chính nằm trong `GROUP BY`). PostgreSQL và DuckDB báo lỗi với bare column; SQLite âm thầm lấy giá trị một dòng tuỳ ý, nên lab chạy được chưa có nghĩa là đúng.
- `COUNT(*)` đếm dòng; `COUNT(col)`, `COUNT(DISTINCT col)`, `SUM`, `AVG`, `MIN`, `MAX` bỏ qua `NULL`. Trên tập rỗng `COUNT` ra `0` còn `SUM`/`AVG` ra `NULL`. `COUNT(DISTINCT)` không cộng dồn được qua các nhóm.
- `AVG(col)` và `AVG(COALESCE(col, 0))` khác nhau ở mẫu số: chỉ `COALESCE` khi nghiệp vụ định nghĩa `NULL` là `0`, không `COALESCE` khi `NULL` là "chưa biết".
- `WHERE` lọc dòng trước khi gom nhóm và không dùng được aggregate; `HAVING` lọc nhóm sau khi gom. Chuyển một điều kiện giữa hai chỗ này làm thay đổi đầu vào của mọi aggregate.
- Conditional aggregation (`COUNT(CASE WHEN ... THEN 1 END)`, `SUM(CASE WHEN ... ELSE 0 END)`, `FILTER (WHERE ...)`) pivot báo cáo trong một lần quét; tránh `COUNT(... ELSE 0)`, nhớ xử lý `NULL` trong điều kiện (`FILTER` lọc dòng, không lọc `NULL` của cột), và kiểm tra tổng các cột pivot bằng `COUNT(*)`.

## Tự đúc kết vào hub note

Sau khi chạy xong Lab và làm quiz, mở hub note [SQL for analytics](../../../10-knowledge/data-engineering/sql-for-analytics.md) và **tự viết bằng lời của bạn** câu trả lời cho 3 câu hỏi dưới mục `### 2. Aggregation: GROUP BY, HAVING, Table Grain và Conditional Aggregates`. Đồng thời điền định nghĩa ngắn cho hai thuật ngữ `Table grain` và `Conditional aggregation` trong mục `## Thuật ngữ cần nắm`. Khi bạn giải thích được trôi chảy mà không cần nhìn lại bài học, hãy đánh dấu `[x]` cho từng câu hỏi.
