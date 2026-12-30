---
title: "Ôn nhanh truy vấn: SELECT, aggregate, JOIN, subquery"
type: lesson
domain: data-engineering
tags: [sql, sqlite, postgresql, select, aggregate-functions, group-by, joins, subqueries, null-handling, dialect-differences]
status: growing
confidence: high
lang: vi
created: 2026-11-25
updated: 2026-11-25
sources:
  - "SQLite Documentation - SELECT (Simple Select Processing: aggregate queries with and without GROUP BY, non-aggregate expressions evaluated on an arbitrarily selected row of the group, zero-row dataset; ORDER BY and NULL sort order; LIMIT): https://www.sqlite.org/lang_select.html"
  - "SQLite Documentation - Built-in Aggregate Functions (avg, count, max, min, sum, total): https://www.sqlite.org/lang_aggfunc.html"
  - "SQLite Documentation - Quirks, section 6: Aggregate Queries Can Contain Non-Aggregate Result Columns That Are Not In The GROUP BY Clause (SQLite does not enforce the restriction; single min()/max() special case): https://www.sqlite.org/quirks.html"
  - "SQLite Documentation - SQL Language Expressions, sections 8 (IN and NOT IN), 10 (EXISTS), 11 (Subquery Expressions): https://www.sqlite.org/lang_expr.html"
  - "PostgreSQL Documentation - Chapter 7 Queries: 7.2.1.1 Joined Tables (LEFT OUTER JOIN, ON vs WHERE), 7.2.2 WHERE, 7.2.3 GROUP BY and HAVING, 7.5 Sorting Rows (output column name must stand alone in ORDER BY), 7.6 LIMIT and OFFSET: https://www.postgresql.org/docs/current/queries.html"
  - "PostgreSQL Documentation - SELECT reference, SELECT List (output column name usable in ORDER BY and GROUP BY, not in WHERE or HAVING): https://www.postgresql.org/docs/current/sql-select.html"
  - "PostgreSQL Documentation - 4.2.11 Scalar Subqueries: https://www.postgresql.org/docs/current/sql-expressions.html"
  - "Mode SQL Tutorial - Basic SQL and Intermediate SQL (WHERE, logical operators, ORDER BY, LIMIT, COUNT, SUM, MIN/MAX, AVG, GROUP BY, HAVING, INNER JOIN, LEFT JOIN): https://mode.com/sql-tutorial"
related:
  - ../../../10-knowledge/data-engineering/sql-fundamentals.md
---
## Mục tiêu bài học

Sau bài này bạn có thể:

1. Viết một câu `SELECT` lọc nhiều điều kiện (`AND`/`OR` có ngoặc, `IS NULL`), sắp xếp có tie-breaker, cắt bằng `LIMIT`, và giải thích mỗi mệnh đề chạy ở bước nào trong logical order.
2. Dự đoán kết quả của `COUNT(*)`, `COUNT(col)`, `SUM`, `AVG`, `MIN`, `MAX` khi cột có `NULL` hoặc khi tập đầu vào rỗng, và giải thích vì sao `SELECT COUNT(*), COUNT(closed_on) FROM accounts;` cho hai số khác nhau.
3. Gom nhóm bằng `GROUP BY`, lọc nhóm bằng `HAVING`, và review một truy vấn có bare column (cột không nằm trong `GROUP BY` lẫn aggregate): SQLite chạy không lỗi, PostgreSQL từ chối, còn bạn phải chốt lại grain.
4. Chọn `INNER JOIN` hay `LEFT JOIN` cho câu hỏi "liệt kê mọi khách hàng và số tài khoản của họ", đặt điều kiện lọc của bảng bên phải đúng chỗ, và đếm bằng `COUNT(a.account_id)` thay vì `COUNT(*)`.
5. Dùng `IN`, `EXISTS` / `NOT EXISTS` và scalar subquery, biết khi nào chúng an toàn hơn `JOIN`, và nhận ra bẫy `NOT IN` gặp `NULL`.

## Lý thuyết

Đây là bài ôn tốc độ cao. Mỗi phần chỉ nêu các quy tắc chịu lực (load-bearing rules) và một bẫy hay gặp, rồi trỏ sang bài tương ứng của khoá SQL for Analytics để đi sâu. Mọi ví dụ chạy trên bộ dữ liệu ngân hàng giả lập của Lab: nạp [lab/exercise.sql](lab/exercise.sql) trước (ví dụ `sqlite3 lab02.db < lab/exercise.sql`, hoặc mở lab trên web), rồi chạy từng câu.

| Bảng | Một dòng là | Số dòng | Điểm cần chú ý |
|---|---|---|---|
| `branches` | một chi nhánh | 4 | `branch_code` như `'HN01'`, `'HCM01'` |
| `customers` | một khách hàng | 8 | `email` NULL = chưa cung cấp; khách 107 chưa có tài khoản nào, khách 108 chỉ có một tài khoản đã đóng |
| `accounts` | một tài khoản | 13 | `closed_on` NULL = còn mở; 4 tài khoản đã đóng, đều có `balance = 0`; khách 102 và 104 có tài khoản ở hai chi nhánh |
| `transactions` | một giao dịch | 18 | `status` là `'posted'`, `'pending'` hoặc `'reversed'`; `amount` luôn dương, chiều tiền xem ở `txn_type` |

### 1. SELECT, WHERE, ORDER BY, LIMIT và logical order

Câu query được **viết** theo thứ tự `SELECT ... FROM ... WHERE ...`, nhưng được **tính** (về mặt logic) theo thứ tự khác (SQLite SELECT, mục "Simple Select Processing"; PostgreSQL Chapter 7):

1. `FROM` và `JOIN`: dựng tập dòng đầu vào.
2. `WHERE`: chỉ giữ những dòng mà điều kiện cho TRUE. Dòng cho FALSE **hoặc NULL** đều bị bỏ.
3. `GROUP BY`: gom các dòng thành nhóm.
4. `HAVING`: chỉ giữ những nhóm thoả điều kiện.
5. `SELECT`: tính các cột kết quả và đặt alias.
6. `ORDER BY`: sắp xếp. Lúc này alias của `SELECT` đã tồn tại nên dùng được ở đây. Trên PostgreSQL, alias chỉ dùng được khi đứng một mình (`ORDER BY posted_amount`), không dùng được bên trong một biểu thức (`ORDER BY posted_amount + 1` là lỗi) (PostgreSQL 7.5).
7. `LIMIT` / `OFFSET`: cắt lấy một phần kết quả.

![Logical order of a SELECT query](../../../assets/sql-fundamentals-02-logical-order.png)
<!-- alt: Logical order of a SELECT query. A SELECT query is evaluated logically in seven steps. FROM and JOIN build the input rows, WHERE filters rows, GROUP BY forms one row per group, HAVING filters groups, SELECT computes keys, aggregates and aliases, ORDER BY sorts and may use a SELECT alias on its own, and LIMIT keeps the first n rows. Three traps are attached. An aggregate inside WHERE is an error because groups do not exist yet. A bare column in SELECT is an error in PostgreSQL but an arbitrary row value in SQLite. LIMIT without ORDER BY returns an unpredictable subset. -->

Quy tắc chịu lực:

- **`AND` được tính trước `OR`.** `WHERE product = 'savings' OR product = 'current' AND closed_on IS NULL` được hiểu là `product = 'savings' OR (product = 'current' AND closed_on IS NULL)`, nên mọi tài khoản savings, kể cả đã đóng, đều lọt vào. Luôn đặt ngoặc, hoặc viết `product IN ('current', 'savings')`.
- **`NULL` không bằng gì cả, kể cả `NULL`.** `closed_on = NULL` cho NULL trên mọi dòng, nên `WHERE` bỏ hết. Dùng `IS NULL` / `IS NOT NULL`.
- **Alias trong `WHERE` / `HAVING` khác nhau giữa engine.** SQLite còn cho dùng alias của `SELECT` trong `WHERE` và `HAVING` (một mở rộng không chuẩn, ví dụ `HAVING posted_txns >= 3`). PostgreSQL thì không: tên cột output dùng được ở `ORDER BY` và `GROUP BY`, nhưng không dùng được ở `WHERE` hay `HAVING` (PostgreSQL SELECT reference, mục SELECT List). Vì vậy trong `HAVING` hãy viết lại biểu thức aggregate, ví dụ `HAVING COUNT(*) >= 3`.
- **`ORDER BY` mặc định là `ASC`**, nhiều khoá thì sắp lần lượt. Khi khoá đầu bằng nhau, thứ tự giữa các dòng hoà không được bảo đảm, nên thêm một tie-breaker là cột duy nhất (ví dụ `account_id`).
- **`NULL` khi sắp xếp khác nhau giữa engine.** SQLite coi `NULL` nhỏ hơn mọi giá trị, nên `NULL` đứng đầu khi `ASC` và cuối khi `DESC`. PostgreSQL thì ngược lại: mặc định `NULLS LAST` cho `ASC` và `NULLS FIRST` cho `DESC` (PostgreSQL 7.5). Muốn chắc chắn, viết tường minh `NULLS FIRST` / `NULLS LAST` (SQLite hỗ trợ từ 3.30.0).
- **Không có `ORDER BY` thì thứ tự dòng là undefined** (SQLite SELECT). `LIMIT` mà không có `ORDER BY` xác định thứ tự duy nhất sẽ trả về một tập con không dự đoán được (PostgreSQL 7.6).

Đi sâu hơn về three-valued logic, thứ tự logic đầy đủ và bẫy `NULL` khi lọc: [SQL for Analytics, bài 01](../../sql-for-analytics/01-select-filtering-null-logic/lesson.md).

### 2. Aggregate functions: COUNT(*), COUNT(col), SUM, AVG, MIN, MAX

Quy tắc chung (SQLite Built-in Aggregate Functions; Mode SQL Tutorial): **aggregate trên một cột bỏ qua `NULL`**, chỉ `COUNT(*)` đếm dòng bất kể giá trị.

| Biểu thức | Tính trên gì | Khi nhóm có `NULL` | Khi đầu vào rỗng | Ghi chú SQLite |
|---|---|---|---|---|
| `COUNT(*)` | số dòng | đếm cả dòng có `NULL` | `0` | |
| `COUNT(col)` | số dòng có `col IS NOT NULL` | bỏ qua | `0` | |
| `COUNT(DISTINCT col)` | số giá trị khác nhau | bỏ qua, `NULL` không được tính là một giá trị | `0` | |
| `SUM(col)` | tổng | bỏ qua | `NULL` | trả integer nếu mọi input là integer; báo lỗi `integer overflow` nếu tràn; `total(col)` thì trả `0.0` cho tập rỗng và luôn là số thực |
| `AVG(col)` | trung bình các giá trị non-NULL | bỏ qua, mẫu số không tính dòng `NULL` | `NULL` | luôn là floating point khi có ít nhất một input, ví dụ `11000.0` |
| `MIN(col)` / `MAX(col)` | nhỏ nhất / lớn nhất theo thứ tự `ORDER BY` của cột | bỏ qua | `NULL` | |

Hệ quả cần nhớ:

- `COUNT(*)` trả lời "có bao nhiêu dòng", `COUNT(col)` trả lời "có bao nhiêu dòng mà `col` có giá trị". Với cột mang nghĩa nghiệp vụ như `closed_on` (NULL = còn mở), hai câu hỏi này có hai đáp án khác nhau, và hiệu của chúng cũng có nghĩa.
- Query có aggregate mà **không có `GROUP BY`** vẫn là một phép gom nhóm: toàn bộ tập là một nhóm, nên kết quả có **đúng một dòng khi không có `HAVING`** (`HAVING` có thể loại dòng duy nhất đó) (PostgreSQL 7.2.3). Dòng này vẫn xuất hiện kể cả khi `WHERE` không giữ lại dòng nào: đó là hành vi chuẩn của SQL, và SQLite SELECT (mục "Simple Select Processing") mô tả rõ trường hợp tập đầu vào rỗng.
- Dialect: trên PostgreSQL, `AVG(integer)` trả kiểu `numeric` (hiển thị dạng `11000.0000000000000000`) còn `SUM(integer)` trả `bigint`. Giá trị không đổi, chỉ khác kiểu và cách hiển thị.
- Ngày lưu dạng TEXT `'YYYY-MM-DD'` so sánh theo thứ tự chữ cũng là thứ tự thời gian, nên `MIN(opened_on)` cho ngày sớm nhất. Hàm ngày giờ để dành cho bài 08.

Đi sâu hơn về aggregate gặp `NULL`, khi nào bọc `COALESCE` và conditional aggregation: [SQL for Analytics, bài 02](../../sql-for-analytics/02-aggregation-grain/lesson.md).

### 3. GROUP BY và HAVING

- **`GROUP BY` đổi grain.** Đầu vào `accounts` có grain "một dòng là một tài khoản"; `GROUP BY customer_id` cho grain "một dòng là một khách hàng". Các cột trong `GROUP BY` trở thành khoá của kết quả. Mọi dòng có `NULL` ở cột nhóm rơi vào cùng một nhóm.
- **Quy tắc chuẩn:** khi bảng đã được gom nhóm, cột không nằm trong `GROUP BY` chỉ được tham chiếu bên trong aggregate (PostgreSQL 7.2.3).
- **`WHERE` lọc dòng trước khi gom, `HAVING` lọc nhóm sau khi gom.** Aggregate không dùng được trong `WHERE`, vì lúc đó nhóm chưa tồn tại: SQLite báo `misuse of aggregate: COUNT()`.

#### Bare column: SQLite và PostgreSQL phản ứng khác nhau

Xét truy vấn `SELECT customer_id, branch_id, SUM(balance) FROM accounts GROUP BY customer_id`. Khách 104 có 3 tài khoản ở 2 chi nhánh, nên nhóm của khách 104 chứa hai giá trị `branch_id` khác nhau. Cột `branch_id` trần là mơ hồ.

- **PostgreSQL** báo lỗi `column "accounts.branch_id" must appear in the GROUP BY clause or be used in an aggregate function`. Ngoại lệ duy nhất là functional dependency: nếu **khoá chính** của một bảng nằm trong `GROUP BY`, các cột khác của chính bảng đó được phép xuất hiện, vì mỗi nhóm chỉ có một giá trị (PostgreSQL 7.2.3). Ở đây `customer_id` không phải khoá chính của `accounts`, nên không được miễn.
- **SQLite không báo lỗi.** SQLite Quirks mục 6 nói thẳng SQLite không áp (does not enforce) quy tắc trên. Còn giá trị lấy từ đâu thì SQLite SELECT (mục "Simple Select Processing") quy định: mỗi biểu thức không phải aggregate được tính trên **một dòng được chọn tuỳ ý** trong nhóm. Trường hợp đặc biệt, theo Quirks mục 6: nếu query có đúng một `min()` hoặc `max()`, cột trần lấy từ dòng đạt giá trị min/max đó (hoà thì lại tuỳ ý). Đây là hành vi riêng của SQLite, đừng dựa vào nó trong code phải chạy trên engine khác.

Khi review một cột trần, luôn quay về câu hỏi grain: kết quả nên là "một dòng mỗi khách hàng" hay "một dòng mỗi khách hàng tại mỗi chi nhánh"? Tuỳ câu trả lời mà thêm cột vào `GROUP BY` (đổi grain), bọc nó trong aggregate (ví dụ `COUNT(DISTINCT branch_id)`), hoặc bỏ nó đi.

Luyện thêm đổi grain, bẫy bare column và `WHERE` so với `HAVING`: các mục "Bare column", "WHERE so với HAVING" và Ví dụ 1 của [SQL for Analytics, bài 02](../../sql-for-analytics/02-aggregation-grain/lesson.md).

### 4. INNER JOIN và LEFT JOIN

- **`INNER JOIN`** chỉ giữ các cặp dòng thoả điều kiện `ON`. Khách hàng không có tài khoản nào thì biến mất.
- **`LEFT JOIN`**: trước tiên làm inner join; sau đó, với mỗi dòng bên trái không khớp được dòng nào bên phải, thêm một dòng kết quả với `NULL` ở mọi cột bên phải (PostgreSQL 7.2.1.1). Bảng bên trái vì thế được giữ đủ.
- **Chọn thế nào:** nếu câu hỏi nói "**mọi** khách hàng" thì `customers` là danh sách đầy đủ và phải đứng bên trái của `LEFT JOIN`. `INNER JOIN` chỉ hợp khi câu hỏi tự giới hạn vào khách đã có tài khoản.
- **Điều kiện trên bảng bên phải: `ON` khác `WHERE`.** Điều kiện ở `ON` được xử lý trước khi ghép, điều kiện ở `WHERE` được xử lý sau khi ghép (PostgreSQL 7.2.1.1). Với `LEFT JOIN`, `WHERE a.closed_on IS NULL` loại khách 108 (dòng duy nhất của khách này có `closed_on` khác NULL), dù khách 107 vẫn còn vì dòng NULL-extended của nó tình cờ có `closed_on IS NULL`. Đặt `a.closed_on IS NULL` vào `ON` thì giữ đủ 8 khách.
- **Đếm sau `LEFT JOIN`:** khách không khớp vẫn chiếm một dòng, nên `COUNT(*)` ra 1. Đếm bằng một cột không-NULL của bảng bên phải, thường là khoá chính `COUNT(a.account_id)`, để ra 0.
- **One-to-many:** sau khi join `customers` với `accounts`, mỗi khách lặp lại theo số tài khoản (13 dòng thay vì 8). Đếm hay cộng một cột cấp khách hàng sau join sẽ bị nhân lên. Đây là fan-out, bài Analytics 03 phân tích kỹ.

![INNER JOIN versus LEFT JOIN from customers to accounts](../../../assets/sql-fundamentals-02-inner-vs-left-join.png)
<!-- alt: INNER JOIN versus LEFT JOIN from customers to accounts. Starting from 8 customers, INNER JOIN with accounts yields 13 rows and drops customer 107, who has no account. LEFT JOIN yields 14 rows and keeps customer 107 with NULL account columns. Filtering a.closed_on IS NULL in WHERE after the LEFT JOIN leaves 10 rows and drops customer 108, whose only account is closed. Putting the same filter in ON keeps all 8 customers in 11 rows; COUNT(a.account_id) then gives 0 for customers 107 and 108, while COUNT(*) wrongly gives 1. -->

Đi sâu hơn về cardinality, fan-out và `ON` so với `WHERE`: [SQL for Analytics, bài 03](../../sql-for-analytics/03-joins-cardinality/lesson.md).

### 5. Subquery: IN, EXISTS và scalar subquery

- **`x IN (SELECT col ...)`** cho TRUE nếu `x` xuất hiện trong kết quả subquery. Mỗi dòng của query ngoài xuất hiện **tối đa một lần**, dù nó khớp nhiều dòng trong subquery. Đây là khác biệt lớn nhất so với `JOIN`, vốn nhân dòng theo số lần khớp.
- **`EXISTS (SELECT ...)`** cho 1 nếu subquery trả về ít nhất một dòng, 0 nếu không trả về dòng nào; số cột và giá trị trong dòng không ảnh hưởng gì (SQLite Expressions, mục 10). Thường viết dạng correlated, tức subquery tham chiếu bảng ngoài: `WHERE t.account_id = a.account_id`. `NOT EXISTS` là cách chuẩn để tìm "những dòng không có bản ghi liên quan".
- **Bẫy `NOT IN` gặp `NULL`:** nếu kết quả subquery chứa `NULL` và `x` không có trong danh sách, `x NOT IN (...)` cho NULL chứ không phải TRUE, nên dòng bị loại (SQLite Expressions, mục 8). Dùng `NOT EXISTS`, hoặc lọc `IS NOT NULL` trong subquery.
- **Scalar subquery** là subquery trả về một cột, dùng như một giá trị trong `SELECT` hoặc `WHERE`. Nếu subquery không trả dòng nào, giá trị là `NULL` (cả SQLite và PostgreSQL). Nếu trả **nhiều hơn một dòng**: SQLite lấy dòng đầu tiên của kết quả mà không báo lỗi (SQLite Expressions, mục 11), còn PostgreSQL báo lỗi `more than one row returned by a subquery used as an expression` (PostgreSQL 4.2.11).

Đi sâu hơn về correlated subquery, CTE và set operations: [SQL for Analytics, bài 04](../../sql-for-analytics/04-ctes-subqueries-set-operations/lesson.md).

## Ví dụ

Mọi ví dụ dưới đây chạy sau khi đã nạp `lab/exercise.sql`.

### Ví dụ 1: Lọc, sắp xếp, LIMIT và bẫy AND/OR

Lấy 2 khách premier có email, vào ngân hàng sớm nhất:

```sql
SELECT customer_id, full_name, city
FROM customers
WHERE segment = 'premier'
  AND email IS NOT NULL
ORDER BY joined_on ASC
LIMIT 2;
```

| customer_id | full_name | city |
|---|---|---|
| 104 | Pham Thu Dung | Ha Noi |
| 102 | Tran Thi Binh | Ho Chi Minh |

Khách 108 cũng là premier nhưng có `email` NULL nên bị loại.

Bẫy thứ tự `AND`/`OR`: đếm tài khoản savings hoặc current **đang mở**.

```sql
SELECT COUNT(*) AS n_no_parens
FROM accounts
WHERE product = 'savings' OR product = 'current' AND closed_on IS NULL;
```

| n_no_parens |
|---|
| 11 |

```sql
SELECT COUNT(*) AS n_with_parens
FROM accounts
WHERE (product = 'savings' OR product = 'current') AND closed_on IS NULL;
```

| n_with_parens |
|---|
| 8 |

Câu đầu ra 11 vì 3 tài khoản savings đã đóng (1005, 1011, 1013) lọt vào: `closed_on IS NULL` chỉ gắn với vế `product = 'current'`.

Bẫy `= NULL`:

```sql
SELECT COUNT(*) AS eq_null FROM accounts WHERE closed_on = NULL;
SELECT COUNT(*) AS is_null FROM accounts WHERE closed_on IS NULL;
```

Câu đầu ra `0` (không có lỗi nào, chỉ là không có dòng nào cho TRUE), câu sau ra `9`.

### Ví dụ 2: Aggregate, NULL, tập rỗng và GROUP BY / HAVING

```sql
SELECT COUNT(*)             AS total_customers,
       COUNT(email)         AS with_email,
       COUNT(DISTINCT city) AS cities
FROM customers;
```

| total_customers | with_email | cities |
|---|---|---|
| 8 | 5 | 3 |

Ba khách 103, 105, 108 chưa cung cấp email nên `COUNT(email)` ra 5.

```sql
SELECT COUNT(*) AS fee_count, SUM(amount) AS fee_total, AVG(amount) AS fee_avg
FROM transactions
WHERE txn_type = 'fee';
```

| fee_count | fee_total | fee_avg |
|---|---|---|
| 2 | 22000 | 11000.0 |

`AVG` trên SQLite luôn trả số thực, dù mọi input là integer.

Tập rỗng: không có giao dịch nào tại quầy (`'branch'`) đang `'pending'`.

```sql
SELECT COUNT(*) AS n, SUM(amount) AS sum_amount, TOTAL(amount) AS total_amount
FROM transactions
WHERE channel = 'branch' AND status = 'pending';
```

| n | sum_amount | total_amount |
|---|---|---|
| 0 | NULL | 0.0 |

Vẫn có đúng một dòng vì query có aggregate, không có `GROUP BY` và không có `HAVING`. `COUNT` ra 0, `SUM` ra `NULL`, `TOTAL` (hàm riêng của SQLite) ra `0.0`.

Gom nhóm và lọc nhóm: kênh nào có từ 3 giao dịch posted trở lên?

```sql
SELECT channel,
       COUNT(*)    AS posted_txns,
       SUM(amount) AS posted_amount
FROM transactions
WHERE status = 'posted'
GROUP BY channel
HAVING COUNT(*) >= 3
ORDER BY posted_amount DESC;
```

| channel | posted_txns | posted_amount |
|---|---|---|
| branch | 4 | 70000000 |
| mobile | 4 | 30000000 |
| internet | 4 | 29022000 |

`WHERE` bỏ 4 giao dịch pending/reversed trước khi gom. Kênh `atm` chỉ có 2 giao dịch posted nên bị `HAVING` loại. `ORDER BY` dùng được alias `posted_amount` vì nó chạy sau `SELECT` và alias đứng một mình. `HAVING` viết lại `COUNT(*)` thay vì alias `posted_txns` để câu này cũng chạy được trên PostgreSQL.

### Ví dụ 3: Review truy vấn có bare column

Một junior viết truy vấn sau và SQLite chạy không lỗi:

```sql
SELECT customer_id, branch_id, SUM(balance) AS total_balance
FROM accounts
GROUP BY customer_id
ORDER BY customer_id;
```

Kết quả có 7 dòng, một dòng cho mỗi khách có tài khoản. Năm khách chỉ có tài khoản ở một chi nhánh, nên `branch_id` của họ là xác định. Bảng dưới chỉ in 5 dòng đó:

| customer_id | branch_id | total_balance |
|---|---|---|
| 101 | 1 | 65000000 |
| 103 | 4 | 3500000 |
| 105 | 3 | 8000000 |
| 106 | 2 | 1200000 |
| 108 | 3 | 0 |

Hai dòng còn lại là khách 102 (`total_balance` 620000000) và khách 104 (`total_balance` 122000000). Khi chạy, mỗi dòng sẽ hiện một `branch_id` cụ thể (với khách 102 là 1 hoặc 3, với khách 104 là 1 hoặc 2). Tuy vậy, giá trị thực tế có thể khác giữa phiên bản/engine; SQLite không bảo đảm chọn dòng nào. Vì vậy bài học không in hai giá trị đó như một kết quả cố định. Truy vấn chẩn đoán để biết nhóm nào bị mơ hồ:

```sql
SELECT customer_id, COUNT(DISTINCT branch_id) AS branch_count
FROM accounts
GROUP BY customer_id
HAVING COUNT(DISTINCT branch_id) > 1
ORDER BY customer_id;
```

| customer_id | branch_count |
|---|---|
| 102 | 2 |
| 104 | 2 |

Cùng truy vấn gốc trên PostgreSQL:

```sql
-- PostgreSQL
SELECT customer_id, branch_id, SUM(balance) AS total_balance
FROM accounts
GROUP BY customer_id;
-- ERROR:  column "accounts.branch_id" must appear in the GROUP BY clause or be used in an aggregate function
```

Cách sửa phụ thuộc grain mà người hỏi cần. Nếu cần "một dòng mỗi khách hàng", bọc cột trong aggregate:

```sql
SELECT customer_id,
       COUNT(DISTINCT branch_id) AS branch_count,
       SUM(balance)              AS total_balance
FROM accounts
GROUP BY customer_id
ORDER BY customer_id;
```

| customer_id | branch_count | total_balance |
|---|---|---|
| 101 | 1 | 65000000 |
| 102 | 2 | 620000000 |
| 103 | 1 | 3500000 |
| 104 | 2 | 122000000 |
| 105 | 1 | 8000000 |
| 106 | 1 | 1200000 |
| 108 | 1 | 0 |

Nếu cần "một dòng mỗi khách hàng tại mỗi chi nhánh" thì thêm cột vào `GROUP BY`. Lab Bài 6 luyện đúng tình huống này.

### Ví dụ 4: INNER JOIN, LEFT JOIN và đếm đúng

So sánh ba khách 106 (một tài khoản mở), 107 (chưa có tài khoản), 108 (chỉ có tài khoản đã đóng):

```sql
SELECT c.customer_id, a.account_id
FROM customers AS c
INNER JOIN accounts AS a ON a.customer_id = c.customer_id
WHERE c.customer_id IN (106, 107, 108)
ORDER BY c.customer_id;
```

| customer_id | account_id |
|---|---|
| 106 | 1012 |
| 108 | 1013 |

```sql
SELECT c.customer_id, a.account_id, a.closed_on
FROM customers AS c
LEFT JOIN accounts AS a ON a.customer_id = c.customer_id
WHERE c.customer_id IN (106, 107, 108)
ORDER BY c.customer_id;
```

| customer_id | account_id | closed_on |
|---|---|---|
| 106 | 1012 | NULL |
| 107 | NULL | NULL |
| 108 | 1013 | 2026-09-30 |

Điều kiện `c.customer_id IN (...)` ở `WHERE` là an toàn vì nó lọc bảng bên trái. Dòng của khách 107 cho thấy vì sao `COUNT(*)` sai:

```sql
SELECT c.customer_id,
       COUNT(*)            AS count_star,
       COUNT(a.account_id) AS count_accounts
FROM customers AS c
LEFT JOIN accounts AS a ON a.customer_id = c.customer_id
WHERE c.customer_id IN (106, 107, 108)
GROUP BY c.customer_id
ORDER BY c.customer_id;
```

| customer_id | count_star | count_accounts |
|---|---|---|
| 106 | 1 | 1 |
| 107 | 1 | 0 |
| 108 | 1 | 1 |

### Ví dụ 5: NOT EXISTS và scalar subquery

Tài khoản đang mở nhưng chưa có giao dịch posted nào:

```sql
SELECT a.account_id, a.product, a.balance
FROM accounts AS a
WHERE a.closed_on IS NULL
  AND NOT EXISTS (
        SELECT 1
        FROM transactions AS t
        WHERE t.account_id = a.account_id
          AND t.status = 'posted'
      )
ORDER BY a.account_id;
```

| account_id | product | balance |
|---|---|---|
| 1004 | term_deposit | 500000000 |
| 1012 | current | 1200000 |

Tài khoản 1012 có một giao dịch nhưng đang `'pending'`, nên vẫn thoả `NOT EXISTS`, vì điều kiện `status = 'posted'` nằm **bên trong** subquery.

Scalar subquery trong `SELECT`: số giao dịch của từng tài khoản của khách 101.

```sql
SELECT a.account_id,
       a.balance,
       (SELECT COUNT(*) FROM transactions AS t WHERE t.account_id = a.account_id) AS txn_count
FROM accounts AS a
WHERE a.customer_id = 101
ORDER BY a.account_id;
```

| account_id | balance | txn_count |
|---|---|---|
| 1001 | 15000000 | 3 |
| 1002 | 50000000 | 2 |

Scalar subquery trả nhiều dòng (khách 104 có 3 tài khoản):

```sql
SELECT (SELECT account_id FROM accounts WHERE customer_id = 104) AS first_account;
```

| first_account |
|---|
| 1007 |

Trên dữ liệu này SQLite trả 1007 (dòng đầu tiên theo thứ tự quét, không được bảo đảm) mà không báo lỗi, còn PostgreSQL báo `ERROR:  more than one row returned by a subquery used as an expression`. Đừng dựa vào "dòng đầu tiên" của SQLite: hãy viết subquery sao cho chắc chắn chỉ có một dòng (lọc theo khoá, hoặc dùng aggregate như `MIN(account_id)`).

## Lỗi thường gặp

1. **Aggregate trong `WHERE`.** Dự đoán, chạy, rồi đọc lỗi:

   ```sql
   SELECT customer_id, COUNT(*) AS n
   FROM accounts
   WHERE COUNT(*) >= 2
   GROUP BY customer_id;
   ```

   SQLite báo `misuse of aggregate: COUNT()`. `WHERE` chạy trước `GROUP BY` nên nhóm chưa tồn tại. Sửa: chuyển điều kiện sang `HAVING COUNT(*) >= 2`.
2. **`= NULL` thay vì `IS NULL`.** Không có lỗi, chỉ ra 0 dòng (Ví dụ 1).
3. **`OR` không có ngoặc** làm điều kiện `AND` chỉ gắn với một vế (Ví dụ 1). Khi đi kèm `LIMIT`, lỗi này có thể bị che vì top N tình cờ không đổi; hãy kiểm tra số dòng trước khi `LIMIT`.
4. **Dùng alias trong `HAVING` hoặc `WHERE`.** SQLite chấp nhận, PostgreSQL báo lỗi vì không thấy cột đó. Viết lại biểu thức (phần 1).
5. **`LEFT JOIN` rồi lọc cột bảng bên phải ở `WHERE`** làm mất khách hàng mà bạn muốn giữ (diagram ở phần 4).
6. **`COUNT(*)` sau `LEFT JOIN`** ra 1 cho khách không có tài khoản (Ví dụ 4).
7. **Dùng `JOIN` khi chỉ cần kiểm tra tồn tại.** Khách 101 có hai tài khoản ở HN01, nên `customers JOIN accounts` lặp khách này hai lần; `IN` hoặc `EXISTS` thì không lặp.
8. **`NOT IN` với subquery có `NULL`.** Đếm khách có email không trùng email của khách premier:

   ```sql
   SELECT COUNT(*) AS n
   FROM customers
   WHERE email NOT IN (SELECT email FROM customers WHERE segment = 'premier');
   ```

   Kết quả là `0`, vì khách premier 108 có `email` NULL nên mọi so sánh `NOT IN` chỉ ra FALSE hoặc NULL. Lọc `NULL` trong subquery:

   ```sql
   SELECT COUNT(*) AS n
   FROM customers
   WHERE email NOT IN (
           SELECT email FROM customers
           WHERE segment = 'premier' AND email IS NOT NULL
         );
   ```

   Kết quả là `3` (khách 101, 106, 107). Ba khách có `email` NULL vẫn không được đếm, vì `NULL NOT IN (...)` vẫn là NULL.
9. **Bare column** chạy được trên SQLite nhưng sai về grain và lỗi trên PostgreSQL (Ví dụ 3).
10. **`LIMIT` không có `ORDER BY`**, hoặc `ORDER BY` không có tie-breaker: kết quả có thể khác nhau giữa các lần chạy hoặc giữa các engine.

## Tự kiểm tra

Dự đoán kết quả trước, rồi chạy để đối chiếu.

1. `SELECT COUNT(*), COUNT(closed_on), COUNT(DISTINCT customer_id) FROM accounts;`
2. `SELECT COUNT(*) FROM customers AS c INNER JOIN accounts AS a ON a.customer_id = c.customer_id;` và cùng câu đó với `LEFT JOIN`.
3. `SELECT MAX(balance), MIN(closed_on) FROM accounts WHERE product = 'term_deposit';`
4. `SELECT customer_id FROM accounts GROUP BY customer_id HAVING SUM(balance) = 0;`

Đáp án (chỉ đọc sau khi đã tự dự đoán):

1. `13 | 4 | 7`. Có 13 dòng, 4 dòng có `closed_on`, 7 khách khác nhau có tài khoản (khách 107 không có).
2. `13` với `INNER JOIN` (mọi tài khoản đều có chủ), `14` với `LEFT JOIN` (thêm một dòng NULL-extended cho khách 107).
3. `500000000 | 2025-07-09`. `MIN` bỏ qua `closed_on` NULL của tài khoản 1004.
4. Một dòng: `108`. Khách 105 có một tài khoản đã đóng (balance 0) nhưng tài khoản còn lại có 8000000.

## Lab

Lab dùng 4 bảng `branches`, `customers`, `accounts`, `transactions` tự tạo và nạp dữ liệu trong file đề. Chạy trên web lab (sql.js) hoặc SQLite 3.49+ trên máy; lời giải cũng chạy được trên PostgreSQL.

- Đề bài (tạo bảng, nạp dữ liệu, 6 bài: lọc và `LIMIT`, `COUNT(*)` so với `COUNT(col)`, `GROUP BY` và `HAVING`, `LEFT JOIN` đếm cả khách không có tài khoản, `IN` với scalar subquery, debug bare column): [lab/exercise.sql](lab/exercise.sql)
- Lời giải kèm số dòng, giá trị kỳ vọng và giải thích vì sao cách viết ngây thơ sai: [lab/solution.sql](lab/solution.sql)

Sau khi làm xong Lab, làm quiz:

```bash
python scripts/quiz.py 40-courses/sql-fundamentals/02-query-review/quiz.yml
```

## Tóm tắt

- Thứ tự logic là `FROM/JOIN -> WHERE -> GROUP BY -> HAVING -> SELECT -> ORDER BY -> LIMIT`. Aggregate không dùng được ở `WHERE`. Alias của `SELECT` dùng được ở `ORDER BY` (trên PostgreSQL chỉ khi đứng một mình); SQLite cho dùng alias cả ở `WHERE`/`HAVING` nhưng PostgreSQL thì không, nên trong `HAVING` hãy viết lại biểu thức aggregate. `AND` tính trước `OR`, nên luôn đặt ngoặc.
- So sánh với `NULL` bằng `IS NULL`, không bằng `=`. `LIMIT` chỉ có nghĩa khi có `ORDER BY` với tie-breaker duy nhất; thứ tự của `NULL` khi sắp xếp khác nhau giữa SQLite và PostgreSQL.
- `COUNT(*)` đếm dòng; `COUNT(col)`, `SUM`, `AVG`, `MIN`, `MAX` bỏ qua `NULL`. Trên tập rỗng `COUNT` ra 0 còn các hàm khác ra `NULL`. Query có aggregate mà không có `GROUP BY` trả đúng một dòng khi không có `HAVING` (`HAVING` có thể loại dòng duy nhất đó).
- Mọi cột trong `SELECT` của query có gom nhóm phải nằm trong `GROUP BY` hoặc trong aggregate. PostgreSQL báo lỗi với bare column, SQLite lấy giá trị của một dòng tuỳ ý: chạy được chưa có nghĩa là đúng.
- "Mọi khách hàng" nghĩa là `customers LEFT JOIN accounts`, điều kiện trên `accounts` đặt ở `ON`, và đếm bằng `COUNT(a.account_id)`.
- `IN` / `EXISTS` kiểm tra tồn tại mà không nhân dòng; `NOT IN` gặp `NULL` thì loại hết, nên ưu tiên `NOT EXISTS`. Scalar subquery trả nhiều dòng: SQLite lấy dòng đầu, PostgreSQL báo lỗi.

## Tự đúc kết vào hub note

Sau khi chạy xong Lab và làm quiz, mở hub note [SQL fundamentals](../../../10-knowledge/data-engineering/sql-fundamentals.md) và **tự viết bằng lời của bạn** câu trả lời cho 3 câu hỏi dưới mục `### 2. Ôn nhanh truy vấn: SELECT, aggregate, JOIN, subquery`:

- khi nào chọn `LEFT JOIN` thay vì `INNER JOIN` cho câu hỏi "mọi khách hàng và số tài khoản của họ";
- vì sao `COUNT(*)` và `COUNT(closed_on)` cho hai số khác nhau (trong hub note cột này tên `closed_at`; trong dataset của lab là `closed_on`);
- (L5) bạn review truy vấn có bare column thế nào, và PostgreSQL phản ứng ra sao (hub note viết truy vấn trên `transactions` với cột `branch` và `amount`; lab và bài học dùng bảng `accounts` với `branch_id` và `balance`, nhưng cách lập luận giống hệt).

Hai chỗ lệch tên trên nằm trong hub note của bạn, nên bài học không sửa hộ. Nếu muốn, hãy chỉnh lại câu hỏi trong hub note cho khớp với schema của lab (`closed_on`, `accounts`, `branch_id`, `balance`) để lần ôn sau không bị nhầm.

Nếu được, bổ sung một ví dụ của riêng bạn vào mục `## Ví dụ` của hub note. Chỉ đánh dấu `[x]` khi bạn giải thích được trôi chảy mà không cần nhìn lại bài học.
