---
title: "Window Functions và Framing (OVER, PARTITION BY, ROWS vs RANGE)"
type: lesson
domain: data-engineering
tags: [sql, analytics, window-functions, partition-by, window-frame, rows-vs-range, ranking, lag-lead, qualify, cte]
status: growing
confidence: high
lang: vi
created: 2026-11-25
updated: 2026-11-25
sources:
  - "PostgreSQL Documentation - Tutorial 3.5 Window Functions (rows keep identity, window sees rows after FROM/WHERE/GROUP BY/HAVING, sub-select filter pattern): https://www.postgresql.org/docs/current/tutorial-window.html"
  - "PostgreSQL Documentation - Section 4.2.8 Window Function Calls (default frame RANGE UNBOUNDED PRECEDING, peers, ROWS/RANGE/GROUPS, offset rules, frame_exclusion, allowed only in SELECT list and ORDER BY, window functions execute after non-window aggregates so an aggregate may be an argument of a window function but not vice versa): https://www.postgresql.org/docs/current/sql-expressions.html#SYNTAX-WINDOW-FUNCTIONS"
  - "PostgreSQL Documentation - Window Functions page, functions-window (Section 9.22 or 9.23 depending on version: row_number, rank, dense_rank, lag/lead defaults, first_value/last_value frame note, aggregates as window functions; IGNORE NULLS / RESPECT NULLS only from PostgreSQL 19): https://www.postgresql.org/docs/current/functions-window.html"
  - "PostgreSQL Documentation - Sorting Rows (NULLS FIRST is the default for DESC, NULLS LAST otherwise): https://www.postgresql.org/docs/current/queries-order.html"
  - "DuckDB Documentation - Window Functions (default frame, framing, output order not guaranteed, IGNORE NULLS, QUALIFY rationale): https://duckdb.org/docs/stable/sql/functions/window_functions"
  - "DuckDB Documentation - QUALIFY Clause: https://duckdb.org/docs/stable/sql/query_syntax/qualify"
  - "SQLite Documentation - Window Functions (window functions and WINDOW clause since 3.25.0, GROUPS/EXCLUDE/RANGE offsets since 3.28.0, default frame-spec, peers, FILTER, built-in functions, only allowed in result set and ORDER BY): https://www.sqlite.org/windowfunctions.html"
  - "SQLite Documentation - SELECT (ordering-term with NULLS FIRST / NULLS LAST): https://www.sqlite.org/lang_select.html"
  - "Mode SQL Tutorial - SQL Window Functions (running total, PARTITION BY, ROW_NUMBER, RANK vs DENSE_RANK, NTILE, LAG/LEAD): https://mode.com/sql-tutorial/sql-window-functions"
related:
  - ../../../10-knowledge/data-engineering/sql-for-analytics.md
---
## Mục tiêu bài học

Sau bài học này, bạn có thể:

- Giải thích vì sao `window function` giữ nguyên `table grain` (mỗi dòng đầu vào vẫn là một dòng đầu ra) trong khi `GROUP BY` gộp nhiều dòng thành một, và chọn đúng công cụ cho bài toán "giữ chi tiết giao dịch nhưng kèm số tổng".
- Đặt `window function` đúng vị trí trong `logical query processing order`, từ đó giải thích vì sao `WHERE ROW_NUMBER() OVER (...) = 1` hay `HAVING ...` báo lỗi, và viết lại bằng `CTE` (chuẩn, chạy mọi engine) hoặc `QUALIFY` (chỉ một số dialect).
- Mô tả ba thành phần của một cửa sổ (`PARTITION BY`, `ORDER BY`, `frame`), nêu chính xác frame mặc định của chuẩn SQL, và dự đoán kết quả khác nhau giữa `RANGE` mặc định với `ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW` khi có nhiều giao dịch trùng ngày (`peers`).
- Phân biệt `ROW_NUMBER`, `RANK`, `DENSE_RANK` khi có giá trị hoà, và chọn đúng hàm cho bài toán top-N theo nhóm hoặc khử trùng (`deduplication`) với `tie-breaker` tất định.
- Dùng `LAG`, `LEAD`, `FIRST_VALUE`, `LAST_VALUE` cho so sánh tháng trước / tháng sau và lấy giá trị đầu / cuối kỳ, đồng thời giải thích và sửa bẫy `LAST_VALUE` trả về chính dòng hiện tại.

## Lý thuyết

### 1. Window function giữ nguyên grain, GROUP BY thì gộp

Ở Bài 02 bạn đã thấy `GROUP BY account_id` biến N giao dịch của một tài khoản thành **một dòng** duy nhất: grain của kết quả đổi từ "một giao dịch" sang "một tài khoản". Muốn hiển thị lại chi tiết giao dịch kèm tổng của tài khoản, cách cũ là tính tổng trong một subquery rồi `JOIN` ngược lại.

`Window function` giải quyết chuyện đó trong một bước. Theo PostgreSQL Tutorial 3.5, một window function "thực hiện phép tính trên một tập dòng có liên quan tới dòng hiện tại", tương tự aggregate, nhưng **không gộp các dòng thành một dòng đầu ra**: mỗi dòng giữ nguyên danh tính của nó. Grain của kết quả vẫn là grain đầu vào.

Cấu trúc tổng quát:

```sql
<function>(<args>) OVER (
  PARTITION BY <cột chia nhóm>      -- tuỳ chọn: chia dòng thành các partition độc lập
  ORDER BY <cột sắp xếp>            -- tuỳ chọn: thứ tự dòng bên trong partition
  <frame>                           -- tuỳ chọn: ROWS | RANGE | GROUPS BETWEEN ... AND ...
)
```

- `PARTITION BY` giống "GROUP BY nhưng không gộp": phép tính khởi động lại ở mỗi partition. Bỏ `PARTITION BY` thì toàn bộ tập dòng (sau `WHERE`) là một partition.
- `ORDER BY` trong `OVER` xác định thứ tự **để tính toán** (thứ hạng, dòng trước / dòng sau, cộng dồn). Nó **không** quyết định thứ tự dòng trả về: DuckDB docs ghi rõ kết quả không nhất thiết được sắp xếp. Luôn viết `ORDER BY` ở cuối câu query nếu cần thứ tự đầu ra.
- `frame` chọn tập con dòng bên trong partition mà các hàm aggregate (`SUM`, `AVG`, `COUNT`...) và các hàm `FIRST_VALUE`, `LAST_VALUE`, `NTH_VALUE` nhìn thấy (mục 3).

Có ba nhóm hàm hay dùng:

| Nhóm | Ví dụ | Có dùng frame không |
|---|---|---|
| Aggregate dùng như window | `SUM`, `COUNT`, `AVG`, `MIN`, `MAX` | Có, tính trên frame |
| Ranking | `ROW_NUMBER`, `RANK`, `DENSE_RANK`, `NTILE`, `PERCENT_RANK` | Không, chỉ dựa vào partition và `ORDER BY` |
| Value / offset | `LAG`, `LEAD` (theo partition); `FIRST_VALUE`, `LAST_VALUE`, `NTH_VALUE` (theo frame) | `LAG` / `LEAD` không; ba hàm còn lại có |

**Aggregate lồng trong window.** PostgreSQL Section 4.2.8 (Window Function Calls) nói window function chạy *sau* các aggregate không phải window, nên có thể đặt aggregate làm đối số của window function (ví dụ `RANK() OVER (ORDER BY SUM(amount) DESC)` trong một query có `GROUP BY`), nhưng không thể làm ngược lại. Một số tutorial nhập môn đơn giản hoá thành "không trộn window với aggregate trong cùng query". Cách viết an toàn và dễ đọc nhất vẫn là tính aggregate trong một `CTE`, rồi áp window ở query ngoài. Lab của bài này dùng cách đó.

---

### 2. Window function nằm ở đâu trong logical order, và cách lọc theo kết quả của nó

PostgreSQL Tutorial 3.5 nói các dòng mà window function nhìn thấy là bảng ảo đã đi qua `FROM`, `WHERE`, `GROUP BY` và `HAVING`. Một dòng bị `WHERE` loại thì không window function nào thấy nó. Mở rộng thứ tự logic đã học ở Bài 01:

`FROM / JOIN -> WHERE -> GROUP BY -> HAVING -> window functions -> (QUALIFY) -> DISTINCT -> ORDER BY -> LIMIT`

![Where window functions run in the logical query order](../../assets/sql-for-analytics-05-window-logical-order.png)
<!-- alt: Where window functions run in the logical query order. Logical processing order FROM, WHERE, GROUP BY, HAVING, then window functions, then QUALIFY in DuckDB only, then DISTINCT, ORDER BY and LIMIT. A filter on ROW_NUMBER in WHERE or HAVING fails because the window value does not exist yet. The portable fix wraps the window query in a CTE and filters rn = 1 in the outer query. -->

Hai hệ quả quan trọng:

1. **Không lọc được theo window function ở `WHERE` hay `HAVING`.** PostgreSQL (Section 4.2.8) và SQLite đều quy định window function chỉ được xuất hiện trong danh sách `SELECT` và mệnh đề `ORDER BY`. Lý do: lúc `WHERE` và `HAVING` chạy, giá trị `ROW_NUMBER()` chưa được tính. PostgreSQL báo `window functions are not allowed in WHERE`. SQLite cũng báo lỗi khi gặp window function viết trực tiếp trong `WHERE` (thông báo dạng `misuse of window function ...`).
2. **`WHERE` thu hẹp dữ liệu *trước* khi window tính.** `SUM(amount) OVER ()` sau `WHERE branch_code = 'HCM01'` là tổng của riêng chi nhánh đó, không phải tổng toàn ngân hàng. Muốn "tổng toàn bộ nhưng chỉ hiển thị một chi nhánh", phải tính window trong `CTE` trước rồi mới lọc ở query ngoài.

**Mẫu chuẩn để lọc theo kết quả window (chạy trên mọi engine):**

```sql
WITH ranked AS (
  SELECT account_id, txn_id, txn_date, amount,
         ROW_NUMBER() OVER (PARTITION BY account_id
                            ORDER BY txn_date DESC, txn_id DESC) AS rn
  FROM account_txns
)
SELECT account_id, txn_id, txn_date, amount
FROM ranked
WHERE rn = 1
ORDER BY account_id;
```

Đây đúng là mẫu PostgreSQL Tutorial 3.5 dùng (sub-select rồi `WHERE pos < 3`). Viết bằng `CTE` hay subquery trong `FROM` thì tương đương.

**`QUALIFY` (phụ thuộc dialect).** DuckDB (và một số data warehouse như Snowflake, BigQuery) có mệnh đề `QUALIFY`: nó lọc kết quả window function như `HAVING` lọc kết quả aggregate, đặt sau `WINDOW` và trước `ORDER BY`, và giúp bỏ được subquery hay `WITH`:

```sql
-- Chỉ chạy trên DuckDB / Snowflake / BigQuery, KHÔNG chạy trên PostgreSQL hay SQLite
SELECT account_id, txn_id, txn_date, amount
FROM account_txns
QUALIFY ROW_NUMBER() OVER (PARTITION BY account_id ORDER BY txn_date DESC, txn_id DESC) = 1
ORDER BY account_id;
```

PostgreSQL và SQLite không có `QUALIFY`, nên lab của bài này luôn dùng mẫu `CTE`.

---

### 3. Frame: ROWS, RANGE, GROUPS và frame mặc định

#### 3.1 Peers là gì

Hai dòng là **peers** khi chúng bằng nhau trên **mọi** biểu thức của `ORDER BY` trong cửa sổ. Ví dụ với `ORDER BY txn_date`, hai giao dịch cùng ngày `2026-10-20` là peers. Với `ORDER BY txn_date, txn_id`, không có peers vì `txn_id` là duy nhất. Nếu không có `ORDER BY`, mọi dòng của partition là peers của nhau (SQLite docs, PostgreSQL Section 4.2.8).

**`NULL` trong `ORDER BY` của cửa sổ.** Khi sắp xếp, các giá trị `NULL` được xếp chung một chỗ như thể bằng nhau, nên các dòng có `NULL` ở cột `ORDER BY` là peers của nhau: frame `RANGE` mặc định gom chúng lại, `RANK` cho chúng cùng hạng. Vị trí của nhóm `NULL` lại phụ thuộc dialect: SQLite coi `NULL` nhỏ hơn mọi giá trị nên đặt `NULL` lên đầu khi `ASC`, còn PostgreSQL mặc định `NULLS LAST` khi `ASC` và `NULLS FIRST` khi `DESC`. Khi vị trí của `NULL` ảnh hưởng tới thứ hạng, cộng dồn hay `LAG`, hãy viết tường minh, ví dụ `ORDER BY due_date ASC NULLS LAST` (PostgreSQL, DuckDB; SQLite hỗ trợ cú pháp này từ 3.30.0).

#### 3.2 Ba kiểu frame

| Kiểu | Đơn vị đếm biên | `CURRENT ROW` nghĩa là |
|---|---|---|
| `ROWS` | Dòng vật lý | Đúng một dòng hiện tại |
| `RANGE` | Khoảng giá trị của cột `ORDER BY` | Từ peer đầu tiên (khi là biên đầu) hoặc tới peer cuối cùng (khi là biên cuối) của dòng hiện tại |
| `GROUPS` | Nhóm peers | Cả nhóm peers của dòng hiện tại |

Theo PostgreSQL Section 4.2.8: trong mode `RANGE` hoặc `GROUPS`, `frame_start = CURRENT ROW` nghĩa là bắt đầu từ peer đầu tiên của dòng hiện tại, `frame_end = CURRENT ROW` nghĩa là kết thúc ở peer cuối cùng; trong mode `ROWS`, `CURRENT ROW` chỉ là chính dòng hiện tại. SQLite docs nói tương tự: với `RANGE` và `GROUPS`, peers của dòng hiện tại luôn nằm trong frame trừ khi bị loại bằng `EXCLUDE`.

#### 3.3 Frame mặc định của chuẩn SQL

- **Có `ORDER BY` trong `OVER`:** frame mặc định là `RANGE BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW` (PostgreSQL viết gọn `RANGE UNBOUNDED PRECEDING`; SQLite thêm `EXCLUDE NO OTHERS`; DuckDB giống vậy). Frame này chạy **từ đầu partition tới peer cuối cùng của dòng hiện tại**.
- **Không có `ORDER BY`:** mọi dòng là peers, nên frame là **toàn bộ partition**. Vì thế `SUM(amount) OVER (PARTITION BY account_id)` cho tổng cả tài khoản, còn thêm `ORDER BY` vào thì nó thành tổng cộng dồn (`running total`).

Trang Window Functions (functions-window) của PostgreSQL cảnh báo đúng điều này: aggregate dùng với `ORDER BY` và frame mặc định cho hành vi "running sum", có thể không phải điều bạn muốn. Muốn tổng của cả partition thì bỏ `ORDER BY` hoặc dùng `ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING`.

#### 3.4 Bẫy số dư cộng dồn khi trùng ngày

Viết `SUM(amount) OVER (PARTITION BY account_id ORDER BY txn_date)` để tính số dư sau mỗi giao dịch là sai khi một ngày có nhiều giao dịch. Các giao dịch cùng ngày là peers, frame `RANGE` mặc định kéo **tất cả** chúng vào, nên mọi dòng trong ngày đó hiện cùng một con số: **số dư cuối ngày**, không phải số dư sau từng giao dịch.

![ROWS vs RANGE frame on duplicate transaction dates](../../assets/sql-for-analytics-05-rows-vs-range.png)
<!-- alt: ROWS vs RANGE frame on duplicate transaction dates. Account 102 has four transactions; 7009 and 7010 share the date 2026-10-20 and are peers. For current row 7009, the ROWS frame ending at CURRENT ROW covers 7007 to 7009 and sums to 7,000,000, while the default RANGE frame also includes peer 7010 and sums to 9,000,000. -->

Quy tắc thực hành cho running balance hay running count:

```sql
SUM(amount) OVER (
  PARTITION BY account_id
  ORDER BY txn_date, txn_id                              -- tie-breaker duy nhất
  ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW       -- frame theo dòng vật lý
)
```

Hai thứ đi cùng nhau: `ROWS` để frame dừng đúng ở dòng hiện tại, và `txn_id` trong `ORDER BY` để thứ tự giữa các giao dịch cùng ngày cố định. Nếu chỉ có `ROWS` mà thiếu tie-breaker, thứ tự hai giao dịch cùng ngày không được đảm bảo, nên số dư trung gian có thể đổi giữa các lần chạy.

Ngược lại, khi nghiệp vụ thật sự cần **số dư cuối ngày** trên từng dòng, `RANGE` mặc định với `ORDER BY txn_date` lại cho đúng kết quả đó. Đây không phải lỗi của engine, chỉ là ngữ nghĩa khác nhau. Hãy luôn viết frame tường minh để người đọc biết bạn chọn ngữ nghĩa nào.

#### 3.5 Frame có offset, GROUPS và EXCLUDE

- `ROWS BETWEEN 2 PRECEDING AND CURRENT ROW` là cửa sổ trượt 3 dòng (ví dụ trung bình 3 giao dịch gần nhất). Ở đầu partition, frame tự cắt ngắn theo biên partition (DuckDB docs).
- `RANGE BETWEEN <offset> PRECEDING AND ...` đo theo **khoảng cách giá trị**, nên `ORDER BY` phải có đúng một cột (PostgreSQL Section 4.2.8). PostgreSQL cho offset kiểu `interval` với cột ngày, ví dụ `RANGE BETWEEN '7 days' PRECEDING AND CURRENT ROW`. Cách này xử lý đúng các ngày không có giao dịch, điều `ROWS` không làm được. SQLite hỗ trợ offset trong `RANGE` từ 3.28.0. SQLite lưu ngày dạng `TEXT`, nên thường phải đổi sang số (ví dụ `julianday(txn_date)`) trước khi dùng `RANGE` theo ngày.
- `GROUPS BETWEEN 1 PRECEDING AND CURRENT ROW` đếm theo **nhóm peers**: nhóm ngày hiện tại cộng nhóm ngày liền trước, bất kể mỗi ngày có bao nhiêu giao dịch.
- `EXCLUDE CURRENT ROW | GROUP | TIES | NO OTHERS` loại bớt dòng khỏi frame, ví dụ so sánh một giao dịch với trung bình của *các giao dịch khác*. SQLite có `GROUPS` và `EXCLUDE` từ 3.28.0. Bản SQLite 3.49 có đủ, nhưng lab không dùng tới chúng.

---

### 4. Ranking: ROW_NUMBER, RANK, DENSE_RANK

Với điểm tín dụng sắp `ORDER BY score DESC` gồm `900, 800, 800, 700`:

| score | `ROW_NUMBER()` | `RANK()` | `DENSE_RANK()` |
|---|---|---|---|
| 900 | 1 | 1 | 1 |
| 800 | 2 | 2 | 2 |
| 800 | 3 | 2 | 2 |
| 700 | 4 | 4 | 3 |

- `ROW_NUMBER()` đánh số liên tục 1, 2, 3... và không bao giờ trùng. Khi có peers, việc dòng nào nhận số nhỏ hơn **không được đảm bảo** (SQLite docs: "arbitrary order" khi không có `ORDER BY`; giữa các peers cũng không có thứ tự). Luôn thêm tie-breaker duy nhất vào `ORDER BY` khi dùng `ROW_NUMBER` để chọn đúng một dòng.
- `RANK()` bằng `row_number` của peer đầu tiên trong nhóm, nên có **khoảng trống** (`gaps`) sau nhóm hoà (trang Window Functions của PostgreSQL).
- `DENSE_RANK()` đếm số nhóm peers, nên **không có khoảng trống**.
- Không có `ORDER BY` trong `OVER` thì `RANK` và `DENSE_RANK` luôn trả về 1 vì mọi dòng là peers (SQLite docs).
- Ranking function bỏ qua frame. Viết `ROWS BETWEEN ...` cho `ROW_NUMBER` không đổi kết quả.
- `NTILE(n)` chia partition thành n nhóm gần bằng nhau (nhóm lớn hơn đứng trước), hay dùng để chia khách hàng thành quartile.

**Chọn hàm nào cho top-N theo nhóm:**

- "Lấy **đúng 1** giao dịch mới nhất mỗi tài khoản" hoặc khử trùng bản ghi: dùng `ROW_NUMBER()` kèm tie-breaker. Nếu dùng `RANK()`, khi hai giao dịch cùng ngày mới nhất, cả hai đều có hạng 1 và tài khoản đó xuất hiện 2 lần, làm nhân đôi grain ở các bước `JOIN` sau.
- "Lấy **mọi** khách hàng đứng hạng 1, kể cả đồng hạng" (ví dụ trao thưởng): dùng `RANK()` hoặc `DENSE_RANK()`.
- "Top 3 mức giá trị khác nhau": dùng `DENSE_RANK() <= 3`.

---

### 5. Value functions: LAG, LEAD, FIRST_VALUE, LAST_VALUE

#### 5.1 LAG và LEAD

`LAG(value [, offset [, default]])` trả về `value` của dòng đứng **TRƯỚC** dòng hiện tại `offset` dòng (theo `ORDER BY` của cửa sổ, trong cùng partition), tức là nhìn ngược về các dòng đã qua. Nếu không có dòng đó thì trả `default`. Khi bỏ trống, `offset` là 1 và `default` là `NULL` (trang Window Functions của PostgreSQL). `LEAD(value [, offset [, default]])` làm điều tương tự theo hướng ngược lại: lấy dòng đứng **SAU** dòng hiện tại `offset` dòng, tức là nhìn tới các dòng kế tiếp. Hai hàm này dựa vào thứ tự của partition và **bỏ qua frame**.

Ví dụ với tài khoản `102` sắp theo `ORDER BY txn_date, txn_id`: ở dòng `7008`, `LAG(txn_id)` là `7007` và `LEAD(txn_id)` là `7009`; ở dòng cuối `7010`, `LEAD(txn_id)` là `NULL`; ở dòng đầu `7007`, `LAG(txn_id)` là `NULL`.

Ba bẫy hay gặp:

1. **Dòng biên của partition cho `NULL`.** `net_flow - LAG(net_flow)` ở tháng đầu tiên ra `NULL` (lan truyền `NULL` như ở Bài 01); `LEAD` thì ra `NULL` ở tháng cuối cùng. Nếu muốn coi tháng trước là 0, dùng `LAG(net_flow, 1, 0)`. Cân nhắc cẩn thận, vì "tháng đầu tiên tăng 100%" thường không phải con số có nghĩa.
2. **`LAG` lấy dòng trước, không lấy tháng lịch trước.** Nếu chi nhánh không có giao dịch tháng 9, bảng tổng hợp tháng không có dòng `2026-09`, nên `LAG` ở tháng 10 trả về số của **tháng 8** (và `LEAD` ở tháng 8 trả về số của tháng 10). Muốn so sánh đúng theo tháng lịch, phải tạo bảng lịch (calendar spine) đủ mọi tháng rồi `LEFT JOIN` số liệu vào trước khi dùng `LAG` / `LEAD`.
3. **Không phân biệt được "không có dòng trước" với "dòng trước có giá trị `NULL`"**: cả hai đều ra `NULL` nếu không có `default`. PostgreSQL 19 trở lên (không có ở PostgreSQL 18 và cũ hơn) và DuckDB có tuỳ chọn `IGNORE NULLS` cho `lag`, `lead`, `first_value`, `last_value`, `nth_value`. Đây là cú pháp phụ thuộc dialect; SQLite không hỗ trợ, nên lab không dùng.

#### 5.2 FIRST_VALUE, LAST_VALUE và bẫy frame mặc định

`FIRST_VALUE`, `LAST_VALUE`, `NTH_VALUE` lấy giá trị ở dòng đầu, dòng cuối, hoặc dòng thứ N **của frame**, không phải của partition. Trang Window Functions của PostgreSQL nói thẳng: frame mặc định chỉ chứa các dòng từ đầu partition tới peer cuối cùng của dòng hiện tại, nên `last_value` "dễ cho kết quả vô ích".

Cơ chế cụ thể với `LAST_VALUE(txn_id) OVER (PARTITION BY account_id ORDER BY txn_date, txn_id)`:

- Frame mặc định là `RANGE BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW`.
- `ORDER BY txn_date, txn_id` là duy nhất, nên dòng hiện tại không có peer khác. Dòng cuối của frame **chính là dòng hiện tại**, và `LAST_VALUE` trả về `txn_id` của chính nó.
- Nếu `ORDER BY` chỉ có `txn_date` và có giao dịch trùng ngày, `LAST_VALUE` trả về peer cuối cùng của ngày đó. Trong số các peers, dòng nào là "cuối cùng" lại không được đảm bảo. Kết quả vừa sai vừa không tất định.

Hai cách sửa:

```sql
-- Cách 1: mở rộng frame ra toàn partition
LAST_VALUE(txn_id) OVER (PARTITION BY account_id ORDER BY txn_date, txn_id
                         ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING)

-- Cách 2: đảo chiều sắp xếp và dùng FIRST_VALUE (frame mặc định luôn bắt đầu ở đầu partition)
FIRST_VALUE(txn_id) OVER (PARTITION BY account_id ORDER BY txn_date DESC, txn_id DESC)
```

`FIRST_VALUE` với frame mặc định không bị bẫy này, vì frame luôn bắt đầu ở `UNBOUNDED PRECEDING`.

#### 5.3 Named WINDOW clause

Khi nhiều hàm dùng chung một định nghĩa cửa sổ, đặt tên cho nó bằng mệnh đề `WINDOW` (đứng sau `HAVING`, trước `ORDER BY`; SQLite hỗ trợ cùng lúc với window function từ 3.25.0):

```sql
SELECT ...,
       LAG(net_flow) OVER w AS prev_net_flow,
       net_flow - LAG(net_flow) OVER w AS mom_change
FROM monthly
WINDOW w AS (PARTITION BY branch_code ORDER BY txn_month)
ORDER BY branch_code, txn_month;
```

Cách này tránh lỗi copy-paste, kiểu một hàm có `ORDER BY` khác với hàm bên cạnh. Một lưu ý về hiệu năng: mỗi tổ hợp `PARTITION BY + ORDER BY` khác nhau thường đòi engine sắp xếp lại dữ liệu, nên gom các hàm về ít định nghĩa cửa sổ nhất có thể là thói quen tốt trên bảng lớn.

---

## Ví dụ

Các ví dụ dùng chung bộ dữ liệu ẩn danh của phần Lab: bảng `accounts` (6 tài khoản thuộc 2 chi nhánh `HN01`, `HCM01`) và `account_txns` (19 giao dịch, mã `7001` đến `7019`, `amount` là VND có dấu: dương là tiền vào, âm là tiền ra). Các giao dịch của tài khoản `102`:

| txn_id | account_id | txn_date | txn_type | amount |
|---|---|---|---|---|
| 7007 | 102 | 2026-08-10 | deposit | 5000000 |
| 7008 | 102 | 2026-09-12 | deposit | 3000000 |
| 7009 | 102 | 2026-10-20 | withdrawal | -1000000 |
| 7010 | 102 | 2026-10-20 | deposit | 2000000 |

### Ví dụ 1: Cùng một câu hỏi "tổng tài khoản", hai grain khác nhau

`GROUP BY` gộp 4 giao dịch thành 1 dòng:

```sql
SELECT account_id, COUNT(*) AS txn_count, SUM(amount) AS net_amount
FROM account_txns
WHERE account_id = 102
GROUP BY account_id;
```

| account_id | txn_count | net_amount |
|---|---|---|
| 102 | 4 | 9000000 |

Window function giữ nguyên 4 dòng và gắn tổng tài khoản vào từng dòng, nên tính được tỷ trọng của từng giao dịch mà không cần `JOIN` ngược:

```sql
SELECT txn_id,
       amount,
       SUM(amount) OVER (PARTITION BY account_id) AS account_net,
       ROUND(100.0 * amount / SUM(amount) OVER (PARTITION BY account_id), 2) AS pct_of_net
FROM account_txns
WHERE account_id = 102
ORDER BY txn_id;
```

| txn_id | amount | account_net | pct_of_net |
|---|---|---|---|
| 7007 | 5000000 | 9000000 | 55.56 |
| 7008 | 3000000 | 9000000 | 33.33 |
| 7009 | -1000000 | 9000000 | -11.11 |
| 7010 | 2000000 | 9000000 | 22.22 |

`OVER (PARTITION BY account_id)` không có `ORDER BY`, nên frame là toàn partition. Phép nhân `100.0` tránh bẫy `integer division` của Bài 01.

---

### Ví dụ 2: Bẫy frame mặc định với giao dịch trùng ngày và LAST_VALUE

```sql
SELECT txn_id,
       txn_date,
       amount,
       SUM(amount) OVER (ORDER BY txn_date) AS default_frame,
       SUM(amount) OVER (ORDER BY txn_date, txn_id
                         ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS rows_frame,
       LAST_VALUE(txn_id) OVER (ORDER BY txn_date, txn_id) AS last_default,
       LAST_VALUE(txn_id) OVER (ORDER BY txn_date, txn_id
                                ROWS BETWEEN UNBOUNDED PRECEDING
                                         AND UNBOUNDED FOLLOWING) AS last_full
FROM account_txns
WHERE account_id = 102
ORDER BY txn_date, txn_id;
```

| txn_id | txn_date | amount | default_frame | rows_frame | last_default | last_full |
|---|---|---|---|---|---|---|
| 7007 | 2026-08-10 | 5000000 | 5000000 | 5000000 | 7007 | 7010 |
| 7008 | 2026-09-12 | 3000000 | 8000000 | 8000000 | 7008 | 7010 |
| 7009 | 2026-10-20 | -1000000 | 9000000 | 7000000 | 7009 | 7010 |
| 7010 | 2026-10-20 | 2000000 | 9000000 | 9000000 | 7010 | 7010 |

Đọc kết quả:

- Ở dòng `7009`, `default_frame` hiện `9000000`, tức là số dư *đã tính cả* khoản nạp `7010` xảy ra sau nó trong cùng ngày, vì `7009` và `7010` là peers dưới `ORDER BY txn_date`. `rows_frame` cho `7000000`, đúng số dư ngay sau giao dịch rút.
- `last_default` chỉ lặp lại `txn_id` của chính dòng đó, vì frame mặc định dừng ở dòng hiện tại (không có peer khi `ORDER BY` gồm cả `txn_id`). Chỉ `last_full` trả về giao dịch cuối thật sự của tài khoản.

---

### Ví dụ 3: Top-1 mỗi nhóm, lỗi WHERE, bẫy RANK và cách sửa

Bài toán: với mỗi tài khoản của chi nhánh `HCM01`, lấy **đúng một** khoản nạp lớn nhất. Nếu hoà về số tiền thì lấy khoản gần nhất.

Cách viết sai thứ nhất báo lỗi ngay, vì window function không được phép trong `WHERE`:

```sql
-- LỖI: PostgreSQL "window functions are not allowed in WHERE"; SQLite báo misuse of window function
SELECT t.account_id, t.txn_id, t.amount
FROM account_txns t
JOIN accounts a ON a.account_id = t.account_id
WHERE a.branch_code = 'HCM01'
  AND t.txn_type = 'deposit'
  AND ROW_NUMBER() OVER (PARTITION BY t.account_id ORDER BY t.amount DESC) = 1;
```

Cách viết sai thứ hai chạy được nhưng sai grain, vì dùng `RANK()`:

```sql
WITH ranked AS (
  SELECT t.account_id, t.txn_id, t.txn_date, t.amount,
         RANK() OVER (PARTITION BY t.account_id ORDER BY t.amount DESC) AS rnk
  FROM account_txns t
  JOIN accounts a ON a.account_id = t.account_id
  WHERE a.branch_code = 'HCM01'
    AND t.txn_type = 'deposit'
)
SELECT account_id, txn_id, txn_date, amount
FROM ranked
WHERE rnk = 1
ORDER BY account_id, txn_id;
```

| account_id | txn_id | txn_date | amount |
|---|---|---|---|
| 201 | 7013 | 2026-08-20 | 6000000 |
| 202 | 7016 | 2026-08-25 | 4000000 |
| 202 | 7017 | 2026-10-15 | 4000000 |
| 203 | 7019 | 2026-10-11 | 3000000 |

Tài khoản `202` có hai khoản nạp cùng `4000000` nên cả hai cùng hạng 1, ra 4 dòng cho 3 tài khoản. Cách sửa: `ROW_NUMBER()` với tie-breaker theo đúng nghiệp vụ ("hoà thì lấy khoản gần nhất"):

```sql
WITH ranked AS (
  SELECT t.account_id, t.txn_id, t.txn_date, t.amount,
         ROW_NUMBER() OVER (PARTITION BY t.account_id
                            ORDER BY t.amount DESC, t.txn_date DESC, t.txn_id DESC) AS rn
  FROM account_txns t
  JOIN accounts a ON a.account_id = t.account_id
  WHERE a.branch_code = 'HCM01'
    AND t.txn_type = 'deposit'
)
SELECT account_id, txn_id, txn_date, amount
FROM ranked
WHERE rn = 1
ORDER BY account_id;
```

| account_id | txn_id | txn_date | amount |
|---|---|---|---|
| 201 | 7013 | 2026-08-20 | 6000000 |
| 202 | 7017 | 2026-10-15 | 4000000 |
| 203 | 7019 | 2026-10-11 | 3000000 |

Trên DuckDB, có thể thay `CTE` bằng `QUALIFY ROW_NUMBER() OVER (...) = 1` đặt sau `WHERE`. Cú pháp đó không chạy trên SQLite.

---

## Lab

Thực hành trên bộ dữ liệu `accounts` và `account_txns`, chạy trên trình duyệt ở khung tương tác hoặc bằng `sqlite3 lab05.db < exercise.sql`. Lab cần SQLite 3.25+ (có window function và mệnh đề `WINDOW`); chỉ cần 3.28+ nếu bạn tự thử thêm `GROUPS`, `EXCLUDE` hoặc `RANGE` có offset, những thứ lab không dùng.

- Đề bài (tạo bảng, nạp dữ liệu và 6 bài tập tăng dần độ khó, có cả `LAG` và `LEAD` ở Bài 5): [lab/exercise.sql](lab/exercise.sql)
- Lời giải kèm số dòng, giá trị kỳ vọng và phân tích bẫy: [lab/solution.sql](lab/solution.sql)

Sau khi hoàn thành Lab, làm bài quiz:

```bash
python scripts/quiz.py 40-courses/sql-for-analytics/05-window-functions-framing/quiz.yml
```

## Tóm tắt

- Window function tính trên một tập dòng liên quan nhưng **giữ nguyên grain** (N dòng vào, N dòng ra). `GROUP BY` gộp N dòng thành một dòng cho mỗi nhóm.
- Window function chạy sau `WHERE`, `GROUP BY`, `HAVING` và chỉ được đặt trong `SELECT` hoặc `ORDER BY`. Muốn lọc theo kết quả của nó, bọc vào `CTE` rồi lọc ở query ngoài. `QUALIFY` chỉ có trên DuckDB và một số warehouse.
- Có `ORDER BY` trong `OVER` thì frame mặc định là `RANGE BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW`, gồm **cả peers** của dòng hiện tại (kể cả các dòng cùng `NULL`). Không có `ORDER BY` thì frame là toàn partition. Running balance phải dùng `ROWS ... CURRENT ROW` kèm tie-breaker duy nhất.
- `ROW_NUMBER` luôn duy nhất (cần tie-breaker để tất định), `RANK` hoà thì có khoảng trống, `DENSE_RANK` hoà thì không có khoảng trống. Khử trùng hoặc lấy đúng 1 dòng mỗi nhóm thì dùng `ROW_NUMBER`.
- `LAG` nhìn về dòng đứng trước, `LEAD` nhìn về dòng đứng sau, theo dòng trong partition (không theo lịch, không theo frame), và cho `NULL` ở biên nếu không truyền `default`. `FIRST_VALUE` / `LAST_VALUE` đi theo frame, nên `LAST_VALUE` với frame mặc định thường chỉ trả về dòng hiện tại. Sửa bằng `ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING`.
- `ORDER BY` trong `OVER` không quyết định thứ tự đầu ra. Luôn viết `ORDER BY` ở cuối query.

## Tự đúc kết vào hub note

Sau khi chạy xong Lab và làm Quiz, mở hub note [SQL for analytics](../../../10-knowledge/data-engineering/sql-for-analytics.md) và **tự viết bằng lời của bạn** câu trả lời cho 3 câu hỏi dưới mục `### 5. Window Functions và Framing (OVER, PARTITION BY, ROWS vs RANGE)`: window function khác `GROUP BY` thế nào về grain và vì sao phải lọc qua `CTE`; frame mặc định và khác biệt `ROWS` với `RANGE` khi trùng ngày; khác biệt giữa các hàm ranking và value function, kèm bẫy `LAST_VALUE`. Đồng thời điền định nghĩa ngắn cho thuật ngữ `Window frame (ROWS vs RANGE)` trong mục `## Thuật ngữ cần nắm`. Khi tự giải thích được mà không cần nhìn tài liệu, đánh dấu `[x]` cho các câu hỏi đó.
