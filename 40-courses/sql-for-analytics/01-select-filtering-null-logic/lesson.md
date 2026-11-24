---
title: "SELECT, Filtering, Logical Order và NULL Logic"
type: lesson
domain: data-engineering
tags: [sql, analytics, select, where, query-order, null-handling, three-valued-logic, case-when, pagination]
status: growing
confidence: high
lang: vi
created: 2026-11-24
updated: 2026-11-24
sources:
  - "PostgreSQL Documentation - Chapter 7 Queries (7.3 Select Lists, 7.5 Sorting Rows, 7.6 LIMIT and OFFSET): https://www.postgresql.org/docs/current/queries.html"
  - "PostgreSQL Documentation - Section 9.2 Comparison Functions and Operators (IS DISTINCT FROM): https://www.postgresql.org/docs/current/functions-comparison.html"
  - "PostgreSQL Documentation - Section 9.18 Conditional Expressions (CASE, COALESCE, NULLIF): https://www.postgresql.org/docs/current/functions-conditional.html"
  - "DuckDB SQL Documentation - SELECT, WHERE, ORDER BY & Numeric Operators: https://duckdb.org/docs/stable/sql/introduction"
  - "Mode SQL Tutorial - Basic SQL & Intermediate SQL (CASE): https://mode.com/sql-tutorial"
related:
  - ../../../10-knowledge/data-engineering/sql-for-analytics.md
  - ../../../20-findings/2026-11-23-postgres-null-in-unique-constraint.md
---

## Mục tiêu bài học

Sau bài học này, bạn có thể:

- Giải thích sự khác biệt giữa thứ tự viết câu lệnh (`lexical order`) và thứ tự thực thi logic (`logical query processing order`: `FROM -> WHERE -> SELECT -> DISTINCT -> ORDER BY -> LIMIT`), từ đó lý giải vì sao `column alias` dùng được ở `ORDER BY` nhưng báo lỗi ở `WHERE` trên chuẩn SQL và PostgreSQL.
- Vận dụng bảng chân lý của `three-valued logic` (`TRUE`, `FALSE`, `UNKNOWN`) để nhận diện và xử lý bẫy rơi dòng `NULL` khi lọc bằng `<>` / `!=`, cũng như bẫy lan truyền `NULL` trong biểu thức số học với `COALESCE`.
- Thiết kế phân trang tất định (`deterministic pagination`) với cột khoá phá hoà (`tie-breaker`) trong `ORDER BY ... LIMIT ... OFFSET`, đồng thời kiểm soát thứ tự xếp `NULL` giữa các SQL engine.
- Phòng tránh ba lỗi tính toán chỉ số phổ biến trong phân tích dữ liệu: phép chia số nguyên (`integer division`), biểu thức `CASE WHEN` đặt sai thứ tự nhánh hoặc thiếu `ELSE`, và lọc sai biên thời gian `TIMESTAMP` khi dùng `BETWEEN` hay ký tự đại diện `_` trong `LIKE`.

## Lý thuyết

### 1. Thứ tự viết câu lệnh so với Logical Query Processing Order

Khi viết SQL, ta luôn mở đầu bằng `SELECT`. Tuy nhiên, bộ xử lý truy vấn không đọc từ trên xuống dưới theo thứ tự cú pháp (`lexical order`), mà biến đổi dữ liệu qua một chuỗi bảng ảo trung gian theo **logical query processing order** (PostgreSQL Documentation, Section 7.3 - 7.6):

| Bước logic | Mệnh đề | Bảng ảo đầu ra và quy tắc quan trọng |
|---|---|---|
| 1 | `FROM` | Xác định bảng nguồn (hoặc kết quả `JOIN` ở các bài sau) và nạp tập dòng ban đầu. |
| 2 | `WHERE` | Đánh giá biểu thức điều kiện trên từng dòng; **chỉ giữ lại dòng có kết quả `TRUE`**, loại bỏ cả `FALSE` lẫn `UNKNOWN`. *(Lưu ý: `GROUP BY` và `HAVING` nằm ngay sau `WHERE`, sẽ học ở Bài 02).* |
| 3 | `SELECT` | Tính toán các biểu thức cột đầu ra (`gross_amount - discount_amount`, `CASE WHEN...`) và gắn tên định danh (`AS alias`). |
| 4 | `DISTINCT` | Loại bỏ các dòng trùng lặp hoàn toàn trên danh sách cột đã chiếu ở `SELECT`. |
| 5 | `ORDER BY` | Sắp xếp tập kết quả. Vì chạy sau `SELECT`, bước này nhìn thấy các `column alias` vừa tạo. |
| 6 | `LIMIT` / `OFFSET` | Bỏ qua `OFFSET` dòng đầu và cắt lấy tối đa `LIMIT` dòng cuối cùng trả về cho client. |

![Logical query processing order](../../../assets/sql-for-analytics-01-logical-order.png)
<!-- alt: SQL Logical Query Processing Order vs Alias Scope. Six-step logical execution pipeline from FROM, WHERE, SELECT, DISTINCT, ORDER BY to LIMIT, showing that column aliases are created at step 3 SELECT so referencing them fails at step 2 WHERE in standard SQL and PostgreSQL but succeeds at step 5 ORDER BY. -->

**Hệ quả trực tiếp đối với `column alias`:**

- Ở bước 2 (`WHERE`), bước 3 (`SELECT`) chưa diễn ra nên alias đặt bằng `AS net_amount` **chưa tồn tại**. Trên chuẩn SQL và PostgreSQL, viết `WHERE net_amount > 1000000` lập tức báo lỗi `ERROR: column "net_amount" does not exist`.
- Ở bước 5 (`ORDER BY`), bước 3 đã hoàn tất nên gọi trực tiếp tên alias độc lập như `ORDER BY net_amount DESC` hoàn toàn hợp lệ trên mọi engine. *(Lưu ý PostgreSQL / chuẩn SQL Section 7.5: alias trong `ORDER BY` chỉ hợp lệ khi đứng độc lập, không được lồng vào biểu thức như `ORDER BY COALESCE(net_amount, 0)` hay `ORDER BY -net_amount` — muốn sắp xếp theo biểu thức phức tạp, hãy lặp lại công thức gốc hoặc dùng `CTE`).*
- **Lưu ý khác biệt giữa các SQL dialect:** DuckDB và SQLite mở rộng cú pháp cho phép gọi `SELECT` alias bên trong `WHERE` (tuy nhiên nếu tên alias trùng tên cột vật lý của bảng trong `FROM`, cột vật lý sẽ che khuất alias). Nếu viết code cho pipeline hoặc báo cáo cần tính khả chuyển (`portability`) sang PostgreSQL, SQL Server, Trino hay Spark SQL, tuyệt đối không dựa vào mở rộng này: hãy lặp lại biểu thức gốc trong `WHERE` hoặc bọc bước tính cột vào một `CTE` / `subquery`.

---

### 2. NULL và Three-Valued Logic (3VL)

Trong SQL, `NULL` không phải số `0` và không phải chuỗi rỗng `''`; `NULL` đại diện cho trạng thái **thiếu dữ liệu hoặc chưa biết giá trị** (`unknown / missing value`). Vì không thể khẳng định hai giá trị "chưa biết" có bằng nhau hay khác nhau không, SQL sử dụng **three-valued logic (`3VL`)** gồm ba giá trị chân lý: `TRUE`, `FALSE` và `UNKNOWN`.

Mọi phép so sánh hai ngôi chuẩn (`=`, `<>` hoặc `!=`, `<`, `>`, `<=`, `>=`, `LIKE`) khi có ít nhất một toán hạng là `NULL` đều trả về `UNKNOWN` (xem thêm bằng chứng thực tế ở finding [PostgreSQL cho phép nhiều NULL trong cột UNIQUE](../../../20-findings/2026-11-23-postgres-null-in-unique-constraint.md)). Riêng `x BETWEEN a AND b` được mở rộng thành `x >= a AND x <= b`: nếu `x` là `NULL` thì kết quả luôn là `UNKNOWN`, nhưng nếu một cận đã cho kết quả `FALSE` (ví dụ `0 BETWEEN 1 AND NULL` -> `FALSE AND UNKNOWN`) thì kết quả là `FALSE` theo đúng bảng chân lý dưới đây:

| Biểu thức | Kết quả | Giải thích trực quan |
|---|---|---|
| `NOT UNKNOWN` | `UNKNOWN` | Phủ định của một giá trị chưa biết vẫn là chưa biết (không thành `TRUE`). |
| `TRUE AND UNKNOWN` | `UNKNOWN` | Kết quả phụ thuộc vào vế chưa biết. |
| `FALSE AND UNKNOWN` | `FALSE` | Chỉ cần một vế `FALSE` là phép `AND` chắc chắn `FALSE`. |
| `TRUE OR UNKNOWN` | `TRUE` | Chỉ cần một vế `TRUE` là phép `OR` chắc chắn `TRUE`. |
| `FALSE OR UNKNOWN` | `UNKNOWN` | Chưa đủ cơ sở kết luận `TRUE`. |

#### Bẫy báo cáo kinh điển với `WHERE status <> 'cancelled'`

Mệnh đề `WHERE` chỉ giữ dòng đạt `TRUE` và **âm thầm loại bỏ cả `FALSE` lẫn `UNKNOWN`**. Khi phân tích doanh thu, nếu bạn lọc bỏ đơn huỷ bằng `WHERE status <> 'cancelled'`, các dòng có `status IS NULL` (ví dụ đơn hàng đã trừ tiền nhưng cổng thanh toán chưa gửi webhook xác nhận trạng thái) sẽ cho `NULL <> 'cancelled'` -> `UNKNOWN` -> **bị loại khỏi tập kết quả**. Báo cáo tổng doanh thu hoặc danh sách đối soát sẽ bị hụt số liệu mà không hề có cảnh báo lỗi.

![Three-valued NULL filtering](../../../assets/sql-for-analytics-01-three-valued-logic.png)
<!-- alt: Three-Valued Logic in SQL WHERE Filtering. How an inequality filter status != 'cancelled' evaluates settled rows to TRUE (kept), cancelled rows to FALSE (dropped), and NULL rows to UNKNOWN (silently dropped by WHERE), versus preserving NULL rows explicitly. -->

Hai cách viết đúng để giữ lại dòng `NULL` khi lọc khác:

1. **Chuẩn SQL-92 (chạy trên mọi engine):**
   ```sql
   WHERE (status <> 'cancelled' OR status IS NULL)
   ```
   *Cảnh báo độ ưu tiên toán tử (`operator precedence`):* `AND` luôn có độ ưu tiên cao hơn `OR`. Khi ghép thêm điều kiện khác, **bắt buộc đóng ngoặc tròn** quanh cụm `OR`, ví dụ `WHERE channel = 'web' AND (status <> 'cancelled' OR status IS NULL)`. Nếu bỏ ngoặc, SQL hiểu thành `(channel = 'web' AND status <> 'cancelled') OR status IS NULL` và kéo nhầm toàn bộ dòng `NULL` của các kênh khác vào kết quả.
2. **Toán tử `IS DISTINCT FROM` (chuẩn SQL:1999 — hỗ trợ trên PostgreSQL, DuckDB và SQLite 3.39+):**
   ```sql
   WHERE status IS DISTINCT FROM 'cancelled'
   ```
   `IS DISTINCT FROM` coi `NULL` như một giá trị có thể so sánh trực tiếp: `'settled' IS DISTINCT FROM 'cancelled'` trả về `TRUE`, `NULL IS DISTINCT FROM 'cancelled'` trả về `TRUE`, và `NULL IS DISTINCT FROM NULL` trả về `FALSE`. Ngược lại của nó là `IS NOT DISTINCT FROM` (so sánh bằng an toàn với `NULL`).

#### Lan truyền NULL trong phép tính số học (`NULL propagation`)

Bất kỳ phép cộng, trừ, nhân, chia nào dính tới `NULL` cũng cho ra `NULL`: `800000 - NULL` trả về `NULL` chứ không phải `800000`. Khi cột giảm giá `discount_amount` dùng `NULL` để biểu diễn "không áp mã giảm giá", công thức `gross_amount - discount_amount` sẽ biến doanh thu ròng của đơn đó thành `NULL`. Luôn bọc giá trị mặc định hợp lệ theo nghiệp vụ bằng `COALESCE(discount_amount, 0)` trước khi tính toán.

---

### 3. Sắp xếp, Phân trang tất định (Deterministic Pagination) và Thứ tự NULL

Theo lý thuyết tập hợp quan hệ (PostgreSQL Section 7.5 & 7.6), bảng không có thứ tự dòng mặc định:

- **`LIMIT` không kèm `ORDER BY`:** trả về tập dòng ngẫu nhiên phụ thuộc vào vị trí vật lý trên đĩa, kế hoạch quét song song (`parallel seq scan`) hoặc bộ nhớ đệm. Không bao giờ dùng `LIMIT` thiếu `ORDER BY` cho báo cáo hay kiểm thử tự động.
- **Bẫy phân trang trên cột có giá trị trùng (`tie-breaker trap`):** Ngay cả khi đã viết `ORDER BY created_at DESC LIMIT 10 OFFSET 0` (trang 1) và `LIMIT 10 OFFSET 10` (trang 2), nếu có nhiều đơn hàng trùng đúng giây `created_at`, thứ tự tương đối giữa các dòng hoà nhau là **không tất định (`non-deterministic`)**. Giữa hai lần truy vấn trang 1 và trang 2, một dòng có thể xuất hiện ở cả hai trang hoặc bị bỏ sót hoàn toàn.
  - **Cách sửa chuẩn:** luôn thêm một cột khoá duy nhất (`PRIMARY KEY` như `order_id`) vào cuối `ORDER BY` để phá hoà tuyệt đối: `ORDER BY created_at DESC, order_id DESC`.
- **Vị trí của `NULL` trong `ORDER BY` khác nhau giữa các engine:**
  - **PostgreSQL:** coi `NULL` lớn hơn mọi giá trị khác -> `ASC` xếp `NULL` xuống cuối (`NULLS LAST`), `DESC` đẩy `NULL` lên đầu (`NULLS FIRST`).
  - **SQLite:** coi `NULL` nhỏ hơn mọi giá trị khác -> `ASC` đẩy `NULL` lên đầu (`NULLS FIRST`), `DESC` xếp `NULL` xuống cuối (`NULLS LAST`).
  - **DuckDB:** mặc định đặt `NULLS LAST` cho **cả** `ASC` lẫn `DESC` để giữ các giá trị thực luôn nổi lên đầu bảng phân tích.
  - **Quy tắc thực hành:** khi sắp xếp trên cột có thể chứa `NULL`, hãy chỉ định tường minh `NULLS FIRST` hoặc `NULLS LAST`.

---

### 4. Ba bẫy tính chỉ số và lọc biên thường gặp

#### Bẫy 1: Phép chia số nguyên (`Integer Division`) và chia cho 0

- Trên **PostgreSQL** và **SQLite**, phép chia `/` giữa hai số nguyên (`INTEGER / INTEGER`) thực hiện **chia lấy phần nguyên về phía 0** (`truncating integer division`): `150 / 100` ra `1` (mất `.5`), còn `75 / 100` hay `150 / 10000` ra thẳng `0`. Nếu tính tỷ lệ phí `fee_bps / 10000`, mọi mức phí dưới 100% đều biến thành `0`!
- **Lưu ý dialect DuckDB:** Từ phiên bản 0.8, DuckDB mặc định đổi toán tử `/` sang chia số thực dấu phẩy động (`75 / 100 = 0.75`, trừ khi bật `SET integer_division = true`) và tách toán tử `//` riêng cho chia lấy nguyên (`75 // 100 = 0`). Để câu SQL chạy đúng đồng nhất trên cả PostgreSQL, SQLite và DuckDB, hãy luôn ép ít nhất một vế sang số thập phân: nhân `* 1.0`, chia cho hằng số có dấu chấm thập phân (`100.0`, `10000.0`), hoặc dùng `CAST(col AS NUMERIC)`.
- Nếu mẫu số có thể bằng `0`, luôn bọc mẫu số bằng `NULLIF(denominator, 0)` để trả về `NULL` đồng nhất trên mọi engine (nếu không có `NULLIF`, PostgreSQL báo lỗi dừng query `division by zero`, DuckDB 1.1+ với `/` trả về `inf`, còn SQLite trả về `NULL`).

#### Bẫy 2: Thứ tự nhánh và thiếu `ELSE` trong `CASE WHEN`

Biểu thức `CASE WHEN` (PostgreSQL Section 9.18; Mode SQL Tutorial) hoạt động theo hai quy tắc cứng:

1. **Đánh giá tuần tự từ trên xuống dưới và dừng ở nhánh `TRUE` đầu tiên:** Nếu bạn viết `WHEN gross_amount >= 500000 THEN 'medium'` ở dòng trên rồi mới viết `WHEN gross_amount >= 2000000 THEN 'large'` ở dòng dưới, một đơn hàng `3,000,000` sẽ khớp ngay nhánh đầu tiên và bị gắn nhãn nhầm thành `'medium'`; nhánh `'large'` trở thành đoạn mã chết (`dead branch`). Khi phân bậc từ cao xuống thấp bằng `>=`, phải xếp ngưỡng cao nhất lên trước.
2. **Không viết `ELSE` đồng nghĩa với `ELSE NULL`:** Mọi dòng không khớp bất kỳ `WHEN` nào sẽ âm thầm nhận giá trị `NULL`. Nếu cột phân loại đó tiếp tục được lọc hoặc cộng trừ ở bước sau, các dòng `NULL` này sẽ rơi vào bẫy `3VL` hoặc làm hỏng phép cộng. Hãy luôn khai báo `ELSE` tường minh (ví dụ `ELSE 'small'` hoặc `ELSE 0`).

#### Bẫy 3: `BETWEEN` trên cột `TIMESTAMP` và ký tự `_` trong `LIKE`

- **Biên thời gian với `BETWEEN`:** `x BETWEEN a AND b` tương đương `x >= a AND x <= b` (bao gồm cả hai đầu mút). Khi cột `created_at` lưu cả ngày lẫn giờ (`TIMESTAMP`), viết `WHERE created_at BETWEEN '2026-10-01' AND '2026-10-02'` sẽ so sánh cận trên với mốc `2026-10-02 00:00:00`, làm **rơi toàn bộ giao dịch phát sinh trong ngày `2026-10-02` sau `00:00:00`**. Ngược lại, nếu viết `BETWEEN '2026-10-01 00:00:00' AND '2026-10-03 00:00:00'`, giao dịch phát sinh đúng `00:00:00` ngày `2026-10-03` lại bị tính lọt vào báo cáo ngày 01-02/10.
  - **Mẫu chuẩn trong Data Engineering (khoảng nửa mở - `half-open interval`):**
    ```sql
    WHERE created_at >= '2026-10-01 00:00:00'
      AND created_at <  '2026-10-03 00:00:00'
    ```
    Cách viết này vừa lấy trọn mọi mili-giây của ngày 01 và 02/10, không lọt mốc `00:00:00` ngày 03/10, vừa giữ nguyên cột `created_at` trần để database dùng được B-tree index (khác với `WHERE DATE(created_at) = ...` làm mất khả năng quét index thông thường).
- **Ký tự đại diện trong `LIKE`:** Ngoài `%` (khớp chuỗi độ dài bất kỳ từ 0 ký tự trở lên), dấu gạch dưới `_` khớp **bất kỳ một ký tự đơn nào**. Vì vậy `promo_code LIKE 'VIP_%'` sẽ khớp luôn cả `'VIPX2026'`. Muốn tìm đúng dấu gạch dưới thật một cách khả chuyển giữa các engine, hãy khai báo tường minh mệnh đề `ESCAPE`, ví dụ `promo_code LIKE 'VIP!_%' ESCAPE '!'` (tránh phụ thuộc vào ký tự `\` vốn là escape mặc định trên PostgreSQL nhưng không phải mặc định trên SQLite và DuckDB). Ngoài ra, `LIKE` phân biệt hoa thường trên PostgreSQL và DuckDB (có thể dùng `ILIKE` khi cần không phân biệt), nhưng trên SQLite mặc định không phân biệt hoa thường với ký tự ASCII.

---

## Ví dụ

Các ví dụ dưới đây dùng trực tiếp bảng giao dịch thanh toán ẩn danh `payment_orders` trong phần Lab (12 đơn hàng từ `1001` đến `1012`, tiền tệ tính bằng VND kiểu `INTEGER`, `fee_bps` tính theo basis points với `100 bps = 1%`).

Dữ liệu đầu vào trích lược của bảng `payment_orders`:

| order_id | customer_id | channel | promo_code | status | gross_amount | discount_amount | fee_bps | created_at |
|---|---|---|---|---|---|---|---|---|
| 1001 | 501 | app | WELCOME10 | settled | 2000000 | 200000 | 150 | 2026-09-30 22:10:00 |
| 1002 | 502 | web | *NULL* | settled | 800000 | *NULL* | 125 | 2026-10-01 09:15:00 |
| 1003 | 503 | app | VIP_2026 | settled | 3200000 | 400000 | 150 | 2026-10-01 14:30:00 |
| 1004 | 501 | web | VIPX2026 | pending | 1600000 | *NULL* | 225 | 2026-10-01 14:30:00 |
| 1005 | 504 | qr_pos | *NULL* | refunded | 500000 | 0 | 75 | 2026-10-02 10:20:00 |
| 1006 | 505 | app | *NULL* | *NULL* | 1200000 | *NULL* | 50 | 2026-10-02 18:45:00 |
| 1007 | 502 | web | VIP_2026 | settled | 600000 | 30000 | 150 | 2026-10-02 23:50:00 |
| 1008 | 506 | app | VIP_2026 | settled | 4000000 | 600000 | 225 | 2026-10-03 00:00:00 |
| 1009 | 503 | qr_pos | *NULL* | cancelled | 300000 | *NULL* | 0 | 2026-10-03 11:05:00 |
| 1010 | 507 | web | FLASH50 | *NULL* | 2400000 | 180000 | 150 | 2026-10-03 16:40:00 |
| 1011 | 504 | app | *NULL* | settled | 400000 | 0 | 125 | 2026-10-04 08:30:00 |
| 1012 | 505 | qr_pos | VIP_FALL | refunded | 1000000 | 125000 | 75 | 2026-10-04 19:00:00 |

### Ví dụ 1: Logical Order, COALESCE trong số học và phân trang có Tie-Breaker

Bài toán: Lấy tối đa 4 đơn hàng ở trạng thái `'settled'` hoặc `'pending'` có doanh thu ròng `net_amount >= 800000`, ưu tiên thời điểm `created_at` mới nhất trước và phá hoà bằng `order_id DESC`.

- Phải viết lại biểu thức `gross_amount - COALESCE(discount_amount, 0)` ở `WHERE` (không gọi `net_amount` ở `WHERE`), nhưng gọi được `net_amount` ở `ORDER BY` nếu cần.
- Nếu thiếu `COALESCE(discount_amount, 0)`, hai đơn `1002` và `1004` (`discount_amount IS NULL`) sẽ có hiệu số bằng `NULL` và bị `WHERE` loại bỏ.
- Hai đơn `1003` và `1004` trùng khít mốc `2026-10-01 14:30:00`; nhờ `, order_id DESC`, `1004` luôn đứng trước `1003` một cách tất định.

```sql
SELECT order_id,
       channel,
       created_at,
       gross_amount - COALESCE(discount_amount, 0) AS net_amount
FROM payment_orders
WHERE status IN ('settled', 'pending')
  AND gross_amount - COALESCE(discount_amount, 0) >= 800000
ORDER BY created_at DESC, order_id DESC
LIMIT 4;
```

Kết quả chính xác (4 dòng — đơn `1001` đứng thứ 5 bị cắt bởi `LIMIT 4`):

| order_id | channel | created_at | net_amount |
|---|---|---|---|
| 1008 | app | 2026-10-03 00:00:00 | 3400000 |
| 1004 | web | 2026-10-01 14:30:00 | 1600000 |
| 1003 | app | 2026-10-01 14:30:00 | 2800000 |
| 1002 | web | 2026-10-01 09:15:00 | 800000 |

---

### Ví dụ 2: Bẫy mất dòng NULL khi lọc `<>` và cách sửa an toàn

Bài toán: Đội đối soát cần lấy mọi đơn hàng trên kênh `'web'` **không bị huỷ** (`status` khác `'cancelled'`).

Nếu viết ngây thơ:

```sql
-- SAI NGHIỆP VỤ: làm rơi đơn 1010 (2,400,000 VND) vì status IS NULL!
SELECT order_id, status, gross_amount
FROM payment_orders
WHERE channel = 'web'
  AND status <> 'cancelled'
ORDER BY order_id;
```

Câu trên chỉ trả về **3 dòng** (`1002`, `1004`, `1007`), làm bốc hơi đơn `1010` có `gross_amount = 2400000` (chiếm tới 44% tổng giá trị giao dịch kênh `'web'`) chỉ vì cổng thanh toán chưa cập nhật `status`.

Cách sửa chuẩn (bọc ngoặc tròn quanh `OR status IS NULL`, hoặc dùng `status IS DISTINCT FROM 'cancelled'`):

```sql
SELECT order_id,
       COALESCE(status, 'UNCONFIRMED') AS clean_status,
       gross_amount
FROM payment_orders
WHERE channel = 'web'
  AND (status <> 'cancelled' OR status IS NULL)
ORDER BY order_id;
```

Kết quả chính xác (4 dòng):

| order_id | clean_status | gross_amount |
|---|---|---|
| 1002 | settled | 800000 |
| 1004 | pending | 1600000 |
| 1007 | settled | 600000 |
| 1010 | UNCONFIRMED | 2400000 |

---

### Ví dụ 3: Sửa đồng thời bẫy Integer Division, CASE WHEN và khoảng TIMESTAMP

Bài toán: Với các đơn phát sinh trong ngày `2026-10-02`, tính phần trăm phí cổng thanh toán `fee_pct` (`100 bps = 1.0%`) và gắn nhãn quy mô đơn `order_tier` (`>= 1000000` là `'large'`, từ `600000` đến dưới `1000000` là `'medium'`, còn lại là `'small'`).

So sánh câu lệnh lỗi và câu lệnh chuẩn trên PostgreSQL / SQLite:

```sql
-- CÂU LỆNH LỖI:
-- 1) fee_bps / 100 chia nguyên làm 75/100 -> 0, 50/100 -> 0, 150/100 -> 1
-- 2) Nhánh >= 600000 đặt trước >= 1000000 nên đơn 1006 (1.2M) bị gắn nhầm 'medium'
-- 3) Thiếu ELSE làm đơn 1005 (500K) bị biến thành NULL
SELECT order_id,
       gross_amount,
       fee_bps / 100 AS broken_fee_pct,
       CASE
         WHEN gross_amount >= 600000  THEN 'medium'
         WHEN gross_amount >= 1000000 THEN 'large'
       END AS broken_tier
FROM payment_orders
WHERE created_at >= '2026-10-02 00:00:00'
  AND created_at <  '2026-10-03 00:00:00'
ORDER BY order_id;
```

Kết quả sai của câu lệnh lỗi trên SQLite / PostgreSQL:

| order_id | gross_amount | broken_fee_pct | broken_tier |
|---|---|---|---|
| 1005 | 500000 | 0 | *NULL* |
| 1006 | 1200000 | 0 | medium |
| 1007 | 600000 | 1 | medium |

Câu lệnh đã sửa đúng:

```sql
SELECT order_id,
       gross_amount,
       fee_bps / 100.0 AS fee_pct,
       CASE
         WHEN gross_amount >= 1000000 THEN 'large'
         WHEN gross_amount >= 600000  THEN 'medium'
         ELSE 'small'
       END AS order_tier
FROM payment_orders
WHERE created_at >= '2026-10-02 00:00:00'
  AND created_at <  '2026-10-03 00:00:00'
ORDER BY order_id;
```

Kết quả chính xác (3 dòng):

| order_id | gross_amount | fee_pct | order_tier |
|---|---|---|---|
| 1005 | 500000 | 0.75 | small |
| 1006 | 1200000 | 0.5 | large |
| 1007 | 600000 | 1.5 | medium |

---

## Lab

Thực hành trực tiếp trên bộ dữ liệu `merchants` và `payment_orders` (chạy sạch ngay trên trình duyệt web ở khung tương tác bên dưới, hoặc trên SQLite 3, PostgreSQL và DuckDB):

- Đề bài (tạo bảng, nạp dữ liệu mẫu và 6 bài tập tăng dần độ khó): [lab/exercise.sql](lab/exercise.sql)
- Lời giải chi tiết kèm số dòng, giá trị kỳ vọng và phân tích bẫy: [lab/solution.sql](lab/solution.sql)

Sau khi hoàn thành Lab, làm bài quiz 7 câu ngay trên trang web này (hoặc qua terminal):

```bash
python scripts/quiz.py 40-courses/sql-for-analytics/01-select-filtering-null-logic/quiz.yml --shuffle
```

## Tóm tắt

- Bộ thực thi SQL xử lý theo thứ tự logic `FROM -> WHERE -> SELECT -> DISTINCT -> ORDER BY -> LIMIT`: `column alias` sinh ra ở bước `SELECT` nên dùng được tại `ORDER BY` nhưng báo lỗi tại `WHERE` trên chuẩn SQL và PostgreSQL.
- Trong `three-valued logic`, mọi phép so sánh thường với `NULL` đều trả về `UNKNOWN` và bị `WHERE` loại bỏ; khi lọc khác (`<>`), phải chủ động xét `OR col IS NULL` (đóng ngoặc tròn khi đi cùng `AND`) hoặc dùng `IS DISTINCT FROM` nếu nghiệp vụ cần giữ dòng chưa rõ trạng thái.
- Luôn dùng `COALESCE(col, 0)` trước khi cộng trừ cột số cho phép `NULL`, và ép kiểu thập phân (`* 1.0` hoặc `/ 100.0`) kèm `NULLIF(denom, 0)` để tránh bẫy `integer division` và lỗi chia cho 0.
- `LIMIT` / `OFFSET` bắt buộc đi kèm `ORDER BY` có cột khoá duy nhất làm `tie-breaker` (ví dụ `ORDER BY created_at DESC, order_id DESC`) để phân trang không bị nhảy hoặc sót dòng.
- Trong `CASE WHEN`, sắp xếp điều kiện từ chặt đến lỏng và luôn viết `ELSE` tường minh; khi lọc khoảng ngày trên cột `TIMESTAMP`, ưu tiên khoảng nửa mở `>= start_date AND < next_day` thay vì `BETWEEN`.

## Tự đúc kết vào hub note

Sau khi tự chạy xong Lab và đạt kết quả tốt ở bài Quiz, hãy mở hub note [SQL for analytics](../../../10-knowledge/data-engineering/sql-for-analytics.md) và **tự viết lại bằng lời của bạn** câu trả lời cho 3 câu hỏi dưới mục `### 1. SELECT, Filtering, Logical Order và NULL Logic`, đồng thời điền định nghĩa ngắn gọn cho thuật ngữ `Three-valued logic (3VL)` trong mục `## Thuật ngữ cần nắm`. Khi đã tự giải thích trôi chảy không cần nhìn tài liệu, bạn có thể đánh dấu hoàn thành `[x]` cho 3 câu hỏi đó.
