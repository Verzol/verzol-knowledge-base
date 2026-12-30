---
title: "Multi-table JOINs, Cardinality (1:1, 1:N) và Semi/Anti-Joins"
type: lesson
domain: data-engineering
tags: [sql, analytics, joins, left-join, on-vs-where, cardinality, join-fan-out, semi-join, anti-join, null-handling, not-exists]
status: growing
confidence: high
lang: vi
created: 2026-11-25
updated: 2026-11-25
sources:
  - "PostgreSQL Documentation - Section 7.2 Table Expressions, 7.2.1.1 Joined Tables (LEFT OUTER JOIN definition, ON vs WHERE restriction, USING/NATURAL, join nesting left-to-right, parentheses control join order): https://www.postgresql.org/docs/current/queries-table-expressions.html"
  - "PostgreSQL Documentation - Subquery Expressions (EXISTS, IN, NOT IN and their NULL rules, NOT IN true when the subquery returns no rows): https://www.postgresql.org/docs/current/functions-subquery.html"
  - "SQLite Documentation - SELECT (join-operator, join-constraint and parenthesized join-clause syntax): https://www.sqlite.org/lang_select.html"
  - "SQLite Documentation - SQL Language Expressions, The IN and NOT IN operators (result matrix, empty right operand rule): https://www.sqlite.org/lang_expr.html"
  - "SQLite Release 3.39.0 (2022-06-25) - added RIGHT and FULL OUTER JOIN: https://sqlite.org/releaselog/3_39_0.html"
  - "Mode SQL Tutorial (now hosted by ThoughtSpot) - SQL Joins, LEFT JOIN, Joins Using WHERE or ON: https://mode.com/sql-tutorial/sql-joins and https://www.thoughtspot.com/sql-tutorial/sql-joins-where-vs-on"
  - "Markus Winand, Use The Index, Luke! - The Join Operation (Nested Loops, Hash Join): https://use-the-index-luke.com/sql/join and https://use-the-index-luke.com/sql/join/hash-join-partial-objects"
  - "DuckDB Documentation - FROM and JOIN clauses (SEMI JOIN, ANTI JOIN, NULL handling vs NOT IN): https://duckdb.org/docs/stable/sql/query_syntax/from"
  - "Datacadamia - BusinessObjects Chasm Traps (BI universe term: two many-to-one joins converging on one table, results inflated by a cartesian product): https://datacadamia.com/dat/bobj/bobj_chasm_traps"
related:
  - ../../../10-knowledge/data-engineering/sql-for-analytics.md
---
## Mục tiêu bài học

Sau bài học này, bạn có thể:

- Giải thích cơ chế `LEFT JOIN` theo định nghĩa "inner join trước, rồi thêm dòng `NULL-extended` cho dòng bên trái không khớp", từ đó lý giải vì sao điều kiện trên cột bảng bên phải đặt ở `WHERE` biến `LEFT JOIN` thành `INNER JOIN`. Nêu được trường hợp duy nhất ta cố ý đặt điều kiện bảng phải ở `WHERE`: anti-join `LEFT JOIN ... WHERE right.key IS NULL`. Nếu cần ngữ nghĩa inner, hãy viết thẳng `INNER JOIN` thay vì dựa vào một bộ lọc `WHERE` trên `LEFT JOIN`.
- Xác định `cardinality` (`1:1`, `1:N`, `N:M`) **từ chính dữ liệu** bằng duplicate-key probe (`GROUP BY key HAVING COUNT(*) > 1`) và đối chiếu số dòng trước/sau mỗi `JOIN`, từ đó biết `grain` của kết quả và dự đoán chính xác số dòng bị nhân bản (`join fan-out`) khi một bảng cha nối đồng thời với hai bảng con `1:N` độc lập.
- Sửa lỗi `SUM` bị thổi phồng bằng kỹ thuật tiền tổng hợp (`pre-aggregation`) từng bảng con về grain của bảng cha, và giải thích vì sao `DISTINCT` / `SUM(DISTINCT ...)` không phải cách sửa đúng.
- Viết `semi-join` (`EXISTS`, `IN`) và `anti-join` (`NOT EXISTS`, `LEFT JOIN ... IS NULL`) không nhân bản dòng, đồng thời giải thích vì sao `NOT IN (subquery)` trả về 0 dòng khi subquery chứa một giá trị `NULL`.

## Lý thuyết

### 1. JOIN tạo ra một bảng ảo ngay trong bước FROM

Ở Bài 01 bạn đã biết thứ tự logic `FROM -> WHERE -> GROUP BY -> HAVING -> SELECT -> ORDER BY -> LIMIT`. Mọi `JOIN` đều thuộc bước `FROM`: engine ghép các bảng thành **một bảng ảo** (joined table), rồi `WHERE` mới lọc trên bảng ảo đó.

Định nghĩa chính xác trong PostgreSQL Documentation (Section 7.2.1.1 Joined Tables):

- **`INNER JOIN`**: với mỗi dòng `R1` của `T1`, bảng ảo có một dòng cho **mỗi** dòng `R2` của `T2` thoả điều kiện `ON`. Dòng không khớp ở cả hai phía đều biến mất.
- **`LEFT OUTER JOIN`**: "First, an inner join is performed. Then, for each row in T1 that does not satisfy the join condition with any row in T2, a joined row is added with null values in columns of T2." Tức là bảng ảo **luôn có ít nhất một dòng cho mỗi dòng của `T1`**. Dòng được thêm vào này gọi là dòng `NULL-extended`.
- Không có ngoặc tròn, các `JOIN` lồng nhau **từ trái sang phải** (PostgreSQL 7.2.1.1): `A LEFT JOIN B ... JOIN C ...` nghĩa là `(A LEFT JOIN B) JOIN C`. Cũng mục đó ghi: "Parentheses can be used around JOIN clauses to control the join order."

**Cardinality** mô tả một dòng bên này khớp với bao nhiêu dòng bên kia: `1:1` (một khách hàng có đúng một hồ sơ KYC), `1:N` (một đơn có nhiều dòng hàng), `N:M` (nhiều khách dùng nhiều mã khuyến mãi qua bảng trung gian). Quy tắc grain cần thuộc lòng: **sau một `JOIN 1:N`, grain của kết quả là grain của phía N**. Join `orders` với `order_items` thì mỗi dòng kết quả là một dòng hàng, không còn là một đơn.

### 2. ON và WHERE: lọc trước khi ghép hay sau khi ghép

PostgreSQL Documentation viết: "a restriction placed in the `ON` clause is processed *before* the join, while a restriction placed in the `WHERE` clause is processed *after* the join. That does not matter with inner joins, but it matters a lot with outer joins." Mode SQL Tutorial (bài Joins Using WHERE or ON) mô tả cùng hiện tượng: điều kiện trong `ON` được đánh giá trước khi ghép, còn điều kiện trong `WHERE` chạy sau khi đã ghép và có thể lọc mất các giá trị `NULL`.

![LEFT JOIN: right-table filter in ON vs in WHERE](../../../assets/sql-for-analytics-03-on-vs-where.png)
<!-- alt: LEFT JOIN right-table filter in ON vs in WHERE. Customers LEFT JOIN orders. A filter on the right table placed in ON is applied while matching, so customers without a settled order are kept with NULL order columns. The same filter placed in WHERE runs after the join, NULL compared with settled is UNKNOWN, so those customers are dropped and the result behaves like an INNER JOIN. -->

**Vì sao điều kiện bảng phải ở `WHERE` biến `LEFT JOIN` thành `INNER JOIN`:**

1. `customers c LEFT JOIN orders o ON o.customer_id = c.customer_id` tạo bảng ảo, trong đó khách không có đơn nào nhận một dòng `NULL-extended` với `o.status IS NULL`.
2. `WHERE o.status = 'settled'` đánh giá `NULL = 'settled'` thành `UNKNOWN` (three-valued logic, Bài 01). `WHERE` chỉ giữ dòng `TRUE` nên mọi dòng `NULL-extended` bị loại.
3. Dòng còn lại chỉ là những dòng đã khớp với một đơn `'settled'`, đúng y kết quả của `INNER JOIN ... ON o.customer_id = c.customer_id AND o.status = 'settled'`. Phần "outer" đã bị vô hiệu hoá mà không có cảnh báo nào.

Bảng quyết định đặt điều kiện trong một `LEFT JOIN`:

| Điều kiện trên | Đặt ở `ON` | Đặt ở `WHERE` |
|---|---|---|
| Cột **bảng phải** (ví dụ `o.status = 'settled'`) | Chỉ chọn dòng bên phải nào được khớp; dòng bên trái vẫn giữ đủ. Đây là cách đúng khi muốn "mọi khách, kèm đơn settled nếu có". | Lọc sau khi ghép, giết dòng `NULL-extended`, kết quả tương đương `INNER JOIN`. |
| Cột **bảng trái** (ví dụ `c.city = 'Ha Noi'`) | **Không lọc bỏ dòng bên trái nào**: khách ở thành phố khác chỉ đơn giản là "không khớp" và vẫn xuất hiện với cột đơn bằng `NULL`. Đây là bẫy ngược chiều. | Cách đúng để giới hạn tập dòng bên trái. |

**Trường hợp duy nhất cố ý đặt điều kiện bảng phải ở `WHERE`: anti-join.** `LEFT JOIN ... WHERE right.key IS NULL` tìm dòng bên trái *không* có dòng khớp. Ở đây ta cần chính dòng `NULL-extended`, nên điều kiện `IS NULL` phải chạy **sau** khi ghép. Hãy kiểm tra trên một cột không bao giờ `NULL` khi khớp (khoá chính hoặc chính cột join của bảng phải), không kiểm tra trên cột dữ liệu có thể `NULL` sẵn.

**Còn nếu bạn thật sự muốn ngữ nghĩa inner** (chỉ giữ khách có đơn settled), đó không phải là lý do để viết `LEFT JOIN` rồi lọc ở `WHERE`. Hãy viết thẳng `INNER JOIN`, để người đọc sau không tưởng nhầm là bạn muốn giữ đủ dòng bên trái và "sửa" query theo hướng sai.

**Ba bẫy đi kèm cần nhận ra ngay:**

- **`WHERE o.status = 'settled' OR o.order_id IS NULL` không tương đương với đặt điều kiện ở `ON`.** Nó giữ lại khách chưa có đơn nào, nhưng **vẫn loại** khách có đơn mà không đơn nào `'settled'` (vì dòng của họ đã khớp với đơn `'pending'`, không phải dòng `NULL-extended`).
- **`COUNT(*)` sau `LEFT JOIN` đếm cả dòng `NULL-extended`**: khách không có đơn vẫn ra `1`. Muốn ra `0`, đếm một cột của bảng phải: `COUNT(o.order_id)`.
- **Chuỗi `LEFT JOIN` rồi `INNER JOIN`**: `customers c LEFT JOIN orders o ON ... JOIN order_items oi ON oi.order_id = o.order_id`. Vì join lồng từ trái sang phải, dòng `NULL-extended` của khách không có đơn đem `NULL = oi.order_id` ra so sánh, nhận `UNKNOWN` và bị inner join loại. Cách sửa thường dùng nhất là cho các join phía sau một bảng "tuỳ chọn" cũng là `LEFT JOIN`. Có hai lựa chọn khác:
  - Tiền tổng hợp bảng con trước rồi `LEFT JOIN` kết quả (Mục 4).
  - Dùng ngoặc tròn để inner join chạy **bên trong** nhánh tuỳ chọn: `customers c LEFT JOIN (orders o JOIN order_items oi ON oi.order_id = o.order_id) ON o.customer_id = c.customer_id`. Ngữ nghĩa hơi khác chuỗi `LEFT JOIN`: đơn không có dòng hàng nào bị bỏ, nhưng khách vẫn được giữ (với cột `NULL`). Cú pháp ngoặc là chuẩn SQL và sơ đồ cú pháp `SELECT` của SQLite cũng cho phép một join-clause trong ngoặc; nó ít gặp và khó đọc hơn, nên lab không dùng.

### 3. Xác định cardinality từ dữ liệu, đừng đoán từ tên cột

Hai bảng có cột `order_id` giống nhau không nói gì về cardinality. Thứ cho biết là ràng buộc (`PRIMARY KEY`, `UNIQUE`) và chính dữ liệu. Trước khi join vào một bảng, chạy hai phép kiểm tra sau (ví dụ dùng dữ liệu của Lab).

**Kiểm tra 1: duplicate-key probe.** Chạy trên bảng sắp được join vào, theo đúng cột join:

```sql
SELECT order_id, COUNT(*) AS rows_per_key
FROM shipments
GROUP BY order_id
HAVING COUNT(*) > 1
ORDER BY order_id;
```

Kết quả (3 dòng):

| order_id | rows_per_key |
|---|---|
| 5001 | 2 |
| 5005 | 2 |
| 5008 | 2 |

Có dòng trả về nghĩa là `shipments` **không duy nhất** theo `order_id`, nên `orders -> shipments` là `1:N`: join vào sẽ đổi grain. Cùng probe trên `customers` theo `customer_id` trả về 0 dòng (đó là khoá chính), nên `orders -> customers` là `N:1`: join sang phía "một" giữ nguyên grain của `orders`. Probe trả về 0 dòng chỉ chứng minh cho dữ liệu **hôm nay**; chỉ ràng buộc `PRIMARY KEY` / `UNIQUE` mới bảo đảm cho dữ liệu nạp sau.

**Kiểm tra 2: đối chiếu số dòng trước và sau join.**

```sql
SELECT
  (SELECT COUNT(*) FROM orders) AS orders_rows,
  (SELECT COUNT(*) FROM orders o
     JOIN customers c ON c.customer_id = o.customer_id) AS join_customers,
  (SELECT COUNT(*) FROM orders o
     LEFT JOIN (SELECT order_id FROM order_items GROUP BY order_id) AS i
       ON i.order_id = o.order_id) AS join_item_totals,
  (SELECT COUNT(*) FROM orders o
     JOIN order_items oi ON oi.order_id = o.order_id) AS join_items,
  (SELECT COUNT(*) FROM order_items oi
     JOIN shipments s ON s.order_id = oi.order_id) AS items_x_shipments;
```

| orders_rows | join_customers | join_item_totals | join_items | items_x_shipments |
|---|---|---|---|---|
| 10 | 10 | 10 | 15 | 18 |

Cách đọc:

- `join_customers = 10`: join `N:1` sang phía "một", grain vẫn là đơn.
- `join_item_totals = 10`: subquery có đúng một dòng cho mỗi `order_id`, nên đây là join `1:1`. Grain giữ nguyên. Đây chính là hình dạng mà kỹ thuật tiền tổng hợp ở Mục 4 tạo ra.
- `join_items = 15`: join `1:N`, grain đổi thành dòng hàng. Đúng nếu bạn chủ ý muốn grain này, sai nếu báo cáo được thiết kế một dòng cho mỗi đơn.
- `items_x_shipments = 18`: `order_items` (15 dòng) và `shipments` (9 dòng) nối với nhau qua khoá của bảng cha, tức là quan hệ `N:M`. Mỗi đơn sinh `n x m` dòng (5001: 3 x 2 = 6, 5005: 2 x 2 = 4, 5008: 2 x 2 = 4, ...). Kết quả **lớn hơn cả hai bảng**, đồng thời 4 dòng hàng của các đơn chưa có kiện (5004, 5006, 5007, 5010) biến mất vì đây là inner join. Vừa nhân bản vừa mất dòng.

Quy tắc thực hành: sau khi `LEFT JOIN` sang một bảng mà bạn *tin* là phía "một", số dòng phải **bằng** số dòng trước join. Nếu lớn hơn, khoá bên phải không duy nhất và bạn vừa tạo fan-out.

### 4. Join fan-out: khi hai quan hệ 1:N độc lập gặp nhau

Giả sử đơn `5001` có 3 dòng `order_items` (300,000 + 300,000 + 200,000 = 800,000 VND) và được giao thành 2 kiện trong `shipments`. Viết:

```sql
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
LEFT JOIN shipments s ON s.order_id = o.order_id
```

`order_items` và `shipments` đều nối vào `orders` qua `order_id` nhưng **không liên quan với nhau**. Engine không biết item nào đi kèm kiện nào, nên mỗi item ghép với mọi kiện của cùng đơn: `3 x 2 = 6` dòng. Tổng quát, một đơn có `n` items và `m` shipments sinh ra `n x m` dòng (hoặc `n` dòng nếu `m = 0` với `LEFT JOIN`). Khi đó:

- `SUM(oi.item_amount)` cộng mỗi item `m` lần: 1,600,000 thay vì 800,000.
- `COUNT(*)`, `COUNT(oi.item_id)` và `COUNT(s.shipment_id)` đều ra 6.

Bài này gọi hiện tượng chung là **join fan-out**. Trong chuẩn SQL không có tên riêng cho nó. Tên **chasm trap** đến từ công cụ BI: trong mô hình universe của SAP BusinessObjects, chasm trap là "a type of join path between three tables when two many-to-one joins converge on a single table", và nó "inflates results without warning" bằng một cartesian product (Datacadamia, BusinessObjects Chasm Traps). Nhìn từ bảng cha thì đó chính là hai nhánh `1:N` độc lập như ở đây. Gặp tên này trong tài liệu BI hay hub note, hãy hiểu nó là tên do công cụ BI đặt, không phải thuật ngữ SQL.

![Join fan-out when one order has two independent 1:N children](../../../assets/sql-for-analytics-03-join-fan-out.png)
<!-- alt: Join fan-out with two independent 1:N children. Order 5001 has 3 order_items rows totalling 800000 and 2 shipments rows. Joining both children directly produces 3 x 2 = 6 rows, so SUM of item_amount doubles to 1600000 and SUM DISTINCT collapses two equal prices to 500000; both are wrong. Pre-aggregating each child to one row per order before the join gives the correct 800000. -->

**Vì sao `DISTINCT` không phải là cách sửa:**

- `SUM(DISTINCT oi.item_amount)` loại trùng theo **giá trị**, không theo **dòng gốc**. Hai cuốn sách khác nhau cùng giá 300,000 bị gộp thành một: đơn `5001` ra 500,000, vẫn sai. Có khi nó lại đúng "nhờ may mắn" (đơn có các giá khác nhau), nên lỗi chỉ lộ ra khi dữ liệu thay đổi.
- `SELECT DISTINCT` trên cả dòng cũng có thể gộp nhầm hai dòng hợp lệ trùng giá trị, và che giấu nguyên nhân thay vì sửa nó.
- `COUNT(DISTINCT oi.item_id)` hay `COUNT(DISTINCT s.shipment_id)` thì **đúng**, vì đếm khoá duy nhất. Nhưng chỉ áp dụng được cho phép đếm, không áp dụng cho tổng tiền.

**Cách sửa đúng: tiền tổng hợp (pre-aggregation) mỗi nhánh về grain của bảng cha, rồi mới join.**

```sql
SELECT o.order_id,
       i.items_total,
       COALESCE(s.shipment_count, 0) AS shipment_count
FROM orders o
LEFT JOIN (SELECT order_id, SUM(item_amount) AS items_total
           FROM order_items GROUP BY order_id) AS i
  ON i.order_id = o.order_id
LEFT JOIN (SELECT order_id, COUNT(*) AS shipment_count
           FROM shipments GROUP BY order_id) AS s
  ON s.order_id = o.order_id;
```

Mỗi subquery trả về đúng **một dòng cho mỗi `order_id`**, nên cả hai join trở thành `1:1` và không còn nhân bản. Bài 04 sẽ viết cùng ý tưởng này gọn hơn bằng `CTE` (`WITH`).

**Phân biệt với chuỗi 1:N một nhánh**: `customers -> orders -> order_items` là một chuỗi thẳng. Mỗi item vẫn chỉ xuất hiện một lần, nên `SUM(oi.item_amount)` ở mức lá vẫn đúng. Thứ bị thổi phồng là phép đếm ở các tầng trên (`COUNT(o.order_id)` đếm theo số item). Trường hợp này dùng `COUNT(DISTINCT o.order_id)` là hợp lệ.

**Kiểm tra bất biến trước khi tin con số:**

- Kiểm tra grain: `SELECT order_id, COUNT(*) FROM (<query>) AS q GROUP BY order_id HAVING COUNT(*) > 1` phải trả về 0 dòng nếu kết quả được thiết kế một dòng cho mỗi đơn. Luôn đặt alias (`AS q`) cho subquery trong `FROM`: SQLite và DuckDB chấp nhận khi thiếu alias, nhưng PostgreSQL trước bản 16 báo lỗi "subquery in FROM must have an alias".
- Đối soát tổng: tổng của báo cáo phải bằng `SELECT SUM(item_amount) FROM order_items` (với cùng bộ lọc). Nếu báo cáo lớn hơn, gần như chắc chắn có fan-out.

### 5. Semi-join và anti-join

- **Semi-join**: giữ dòng bên trái **nếu tồn tại ít nhất một** dòng khớp, và mỗi dòng bên trái xuất hiện **tối đa một lần**. Viết bằng `EXISTS (correlated subquery)` hoặc `IN (subquery)`. Nếu dùng `JOIN` thường thay thế, khách có 2 đơn settled sẽ xuất hiện 2 lần.
- **Anti-join**: giữ dòng bên trái **khi không có** dòng khớp nào. Viết bằng `NOT EXISTS`, `LEFT JOIN ... WHERE right.key IS NULL`, hoặc `NOT IN` (có bẫy).

Theo PostgreSQL Documentation (Subquery Expressions): `EXISTS` là "true" nếu subquery trả về ít nhất một dòng, "false" nếu không có dòng nào. Kết quả chỉ phụ thuộc vào việc *có dòng hay không*, không phụ thuộc nội dung dòng, nên `EXISTS (SELECT 1 ...)` và `EXISTS (SELECT * ...)` tương đương. `EXISTS` không bao giờ trả về `NULL`.

**Bẫy `NOT IN` với `NULL`.** PostgreSQL Documentation viết: "if the left-hand expression yields null, or if there are no equal right-hand values and at least one right-hand row yields null, the result of the `NOT IN` construct will be null, not true." Mở rộng ra cho dễ thấy:

```text
201 NOT IN (205, 209, NULL)
= 201 <> 205 AND 201 <> 209 AND 201 <> NULL
= TRUE       AND TRUE       AND UNKNOWN
= UNKNOWN   -> WHERE loại dòng
```

Với **mọi** khách không nằm trong danh sách, biểu thức luôn có vế `x <> NULL` là `UNKNOWN`, nên kết quả không bao giờ là `TRUE`. Khách có trong danh sách thì ra `FALSE`. Vậy chỉ cần **một** dòng `blacklist.customer_id IS NULL` là `WHERE customer_id NOT IN (SELECT customer_id FROM blacklist)` trả về 0 dòng.

Hai chi tiết biên cần nhớ:

- Nếu chính cột bên trái là `NULL` thì kết quả cũng là `NULL`, **với điều kiện subquery trả về ít nhất một dòng**. Nếu subquery rỗng, `NOT IN` luôn là `TRUE` (và `IN` luôn là `FALSE`), kể cả khi bên trái là `NULL`. PostgreSQL ghi kết quả `NOT IN` là true khi chỉ gặp các dòng không bằng, kể cả trường hợp subquery không trả về dòng nào; SQLite Documentation (The IN and NOT IN operators) viết rõ: "regardless of the left operand and even if the left operand is NULL".
- Viết `NOT (x IN (...))` cũng không thoát bẫy vì `NOT UNKNOWN` vẫn là `UNKNOWN`.

**Vì sao `NOT EXISTS` không gặp bẫy:** `NOT EXISTS (SELECT 1 FROM blacklist b WHERE b.customer_id = c.customer_id)` chỉ hỏi "có dòng nào thoả điều kiện không". Dòng `b.customer_id IS NULL` cho `NULL = 201`, tức `UNKNOWN`, nên dòng đó chỉ đơn giản là **không khớp**. Nó không "nhiễm" sang kết quả của cả biểu thức, vì `EXISTS` chỉ trả về `TRUE` hoặc `FALSE`.

Ba cách viết anti-join an toàn:

1. `WHERE NOT EXISTS (SELECT 1 FROM blacklist b WHERE b.customer_id = c.customer_id)` (khuyên dùng, rõ ý nhất).
2. `LEFT JOIN blacklist b ON b.customer_id = c.customer_id WHERE b.entry_id IS NULL`.
3. `WHERE c.customer_id NOT IN (SELECT customer_id FROM blacklist WHERE customer_id IS NOT NULL)` (vá tạm, dễ bị người sau xoá mất dòng lọc).

Chiều dương thì `IN` an toàn: `x IN (205, NULL)` vẫn là `TRUE` khi `x = 205`. Khi không khớp, kết quả là `UNKNOWN` thay vì `FALSE`, nhưng `WHERE` loại cả hai nên kết quả không đổi. Bẫy chỉ xuất hiện khi phủ định.

### 6. Ghi chú dialect và hiệu năng

- **RIGHT / FULL OUTER JOIN**: PostgreSQL và DuckDB hỗ trợ từ lâu. SQLite chỉ hỗ trợ từ bản 3.39.0 (2022-06-25), nên một số bản SQLite cũ vẫn còn gặp trong thực tế không chạy được. Mọi `RIGHT JOIN` đều viết lại được thành `LEFT JOIN` bằng cách đổi vị trí hai bảng; lab dùng `LEFT JOIN` để chạy được ở mọi nơi.
- **`USING` / `NATURAL`**: `USING (order_id)` tương đương `ON a.order_id = b.order_id` và chỉ in cột join một lần. PostgreSQL cảnh báo `NATURAL` "considerably more risky": khi schema thêm một cột trùng tên (ví dụ `status` hoặc `created_at`), cột đó tự động thành điều kiện join và âm thầm làm rơi dòng. Trong pipeline, hãy viết `ON` tường minh.
- **Chỉ có ở DuckDB (dialect-specific)**: DuckDB có cú pháp `SEMI JOIN` và `ANTI JOIN` (`FROM customers ANTI JOIN blacklist USING (customer_id)`). Tài liệu DuckDB ghi rõ anti join "ignore `NULL` values from the right table", tức là không gặp bẫy `NOT IN`. PostgreSQL và SQLite không có cú pháp này.
- **Hiệu năng (Use The Index, Luke!)**: `nested loops join` tra bảng bên trong một lần cho mỗi dòng của bảng ngoài, nên cần index trên cột join của bảng bên trong. Ngược lại, với `hash join`, "Indexing join predicates doesn't improve hash join performance"; chỉ index trên các điều kiện lọc độc lập của từng bảng mới giúp ích. Tiền tổng hợp còn có lợi thêm: bảng ảo nhỏ lại trước khi join, giảm số dòng phải ghép.

## Ví dụ

Các ví dụ dùng bộ dữ liệu của Lab: 8 khách (`201` đến `208`), 10 đơn (`5001` đến `5010`), 15 dòng hàng, 9 kiện giao và 4 dòng `blacklist` (trong đó một dòng có `customer_id IS NULL`). Hãy chạy `lab/exercise.sql` trước để nạp dữ liệu.

Trích lược dữ liệu liên quan:

| customer_id | full_name | city | đơn (status) |
|---|---|---|---|
| 202 | Lan Pham | Ho Chi Minh | 5002 (settled), 5009 (refunded) |
| 203 | Huy Le | Da Nang | 5004 (pending) |
| 204 | Thao Vu | Ho Chi Minh | 5005 (settled), 5007 (settled) |
| 208 | Linh Dang | Ho Chi Minh | không có đơn |

### Ví dụ 1: ON, WHERE và biến thể "OR IS NULL" cho ba kết quả khác nhau

Bài toán: liệt kê mọi khách ở Đà Nẵng và TP.HCM, kèm các đơn `'settled'` của họ nếu có.

```sql
SELECT c.customer_id, c.full_name, o.order_id, o.order_date
FROM customers c
LEFT JOIN orders o
  ON o.customer_id = c.customer_id
 AND o.status = 'settled'                       -- bảng phải: lọc ở ON
WHERE c.city IN ('Da Nang', 'Ho Chi Minh')      -- bảng trái: lọc ở WHERE
ORDER BY c.customer_id, o.order_id;
```

Kết quả đúng (5 dòng):

| customer_id | full_name | order_id | order_date |
|---|---|---|---|
| 202 | Lan Pham | 5002 | 2026-10-01 |
| 203 | Huy Le | *NULL* | *NULL* |
| 204 | Thao Vu | 5005 | 2026-10-03 |
| 204 | Thao Vu | 5007 | 2026-10-04 |
| 208 | Linh Dang | *NULL* | *NULL* |

So sánh với hai cách viết sai (giữ nguyên `WHERE c.city IN (...)`, chỉ di chuyển điều kiện status):

- Chuyển `o.status = 'settled'` xuống `WHERE`: còn **3 dòng** (202, 204, 204). Cả 203 và 208 biến mất, đúng y một `INNER JOIN`.
- Viết `WHERE c.city IN (...) AND (o.status = 'settled' OR o.order_id IS NULL)`: còn **4 dòng**. 208 (chưa có đơn) được giữ, nhưng 203 vẫn mất vì dòng của 203 đã khớp với đơn `5004 'pending'`, không phải dòng `NULL-extended`.
- Bẫy ngược chiều: nếu chuyển `c.city IN (...)` lên `ON`, query trả về **cả 8 khách**. Khách ở Hà Nội, Cần Thơ vẫn xuất hiện với cột đơn `NULL`, vì điều kiện ở `ON` không bao giờ loại dòng bên trái của `LEFT JOIN`.

### Ví dụ 2: Fan-out làm SUM gấp đôi, và DISTINCT "sửa" ngẫu nhiên

```sql
-- SAI: order_items và shipments là hai nhánh 1:N độc lập của orders
SELECT o.order_id,
       COUNT(*)                     AS joined_rows,
       SUM(oi.item_amount)          AS naive_items_total,
       SUM(DISTINCT oi.item_amount) AS distinct_items_total,
       COUNT(DISTINCT s.shipment_id) AS shipment_count
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
LEFT JOIN shipments s ON s.order_id = o.order_id
WHERE o.order_id IN (5001, 5005)
GROUP BY o.order_id
ORDER BY o.order_id;
```

| order_id | joined_rows | naive_items_total | distinct_items_total | shipment_count |
|---|---|---|---|---|
| 5001 | 6 | 1600000 | 500000 | 2 |
| 5005 | 4 | 11000000 | 5500000 | 2 |

Đơn `5001` có 3 items x 2 kiện = 6 dòng, nên tổng bị gấp đôi. `SUM(DISTINCT)` gộp hai cuốn sách cùng giá 300,000 nên ra 500,000, vẫn sai. Với đơn `5005`, `SUM(DISTINCT)` tình cờ ra đúng 5,500,000 chỉ vì hai item có giá khác nhau. Đây là lý do `DISTINCT` nguy hiểm: nó qua được test hôm nay rồi hỏng khi dữ liệu đổi. Chỉ `COUNT(DISTINCT s.shipment_id)` là đúng, vì đếm khoá. Duplicate-key probe ở Mục 3 đã báo trước điều này: cả `order_items` và `shipments` đều có nhiều dòng cho đơn 5001 và 5005.

Cách sửa bằng tiền tổng hợp:

```sql
SELECT o.order_id,
       i.items_total,
       COALESCE(s.shipment_count, 0) AS shipment_count
FROM orders o
LEFT JOIN (SELECT order_id, SUM(item_amount) AS items_total
           FROM order_items GROUP BY order_id) AS i
  ON i.order_id = o.order_id
LEFT JOIN (SELECT order_id, COUNT(*) AS shipment_count
           FROM shipments GROUP BY order_id) AS s
  ON s.order_id = o.order_id
WHERE o.order_id IN (5001, 5005)
ORDER BY o.order_id;
```

| order_id | items_total | shipment_count |
|---|---|---|
| 5001 | 800000 | 2 |
| 5005 | 5500000 | 2 |

### Ví dụ 3: Một dòng NULL trong blacklist xoá sạch kết quả NOT IN

Bảng `blacklist` có 4 dòng: `customer_id` lần lượt là `205`, `209`, `NULL` (entry trùng tên từ danh sách sanctions, chưa gắn được với khách nào) và `206`.

```sql
-- SAI: trả về 0 dòng
SELECT customer_id, full_name
FROM customers
WHERE customer_id NOT IN (SELECT customer_id FROM blacklist)
ORDER BY customer_id;

-- Kiểm chứng trực tiếp: kết quả là NULL, không phải 1 (true)
SELECT 201 NOT IN (205, 209, NULL, 206) AS is_not_listed;
```

Cách đúng:

```sql
SELECT c.customer_id, c.full_name
FROM customers c
WHERE NOT EXISTS (
  SELECT 1 FROM blacklist b WHERE b.customer_id = c.customer_id
)
ORDER BY c.customer_id;
```

Kết quả đúng (6 dòng):

| customer_id | full_name |
|---|---|
| 201 | Minh Tran |
| 202 | Lan Pham |
| 203 | Huy Le |
| 204 | Thao Vu |
| 207 | Nam Bui |
| 208 | Linh Dang |

Đây là lỗi nghiêm trọng trong ngân hàng: một báo cáo "khách đủ điều kiện nhận ưu đãi" đột nhiên trả về 0 dòng ngay sau khi đội compliance nạp một entry chưa gắn mã khách. Hãy để ý chiều của lỗi: khi `NOT IN` được dùng làm bước kiểm tra cho phép ("chỉ xử lý khách không nằm trong danh sách chặn"), một entry `NULL` không làm lọt khách bị chặn. Ngược lại, nó khiến **không ai** được cho phép. Query vẫn chạy thành công, không có lỗi hay cảnh báo nào, nên sự cố thường chỉ lộ ra khi có người hỏi vì sao chiến dịch không gửi cho ai hoặc vì sao cả loạt giao dịch hợp lệ bị giữ lại.

## Lab

Thực hành trên 5 bảng `customers`, `orders`, `order_items`, `shipments`, `blacklist` (chạy trực tiếp trong trình duyệt ở khung tương tác, hoặc trên SQLite 3, PostgreSQL và DuckDB):

- Đề bài (tạo bảng, nạp dữ liệu mẫu và 6 bài tập tăng dần độ khó): [lab/exercise.sql](lab/exercise.sql)
- Lời giải chi tiết kèm số dòng, giá trị kỳ vọng và phân tích vì sao cách viết ngây thơ bị sai: [lab/solution.sql](lab/solution.sql)

Sau khi hoàn thành Lab, làm bài quiz 8 câu ngay trên trang web (hoặc qua terminal):

```bash
python scripts/quiz.py 40-courses/sql-for-analytics/03-joins-cardinality/quiz.yml --shuffle
```

## Tóm tắt

- `LEFT JOIN` = inner join cộng thêm một dòng `NULL-extended` cho mỗi dòng bên trái không khớp. Điều kiện ở `ON` chạy trước khi ghép, điều kiện ở `WHERE` chạy sau khi ghép.
- Điều kiện trên cột bảng phải đặt ở `WHERE` làm `NULL = ...` thành `UNKNOWN`, giết dòng `NULL-extended` và biến `LEFT JOIN` thành `INNER JOIN`. Chỉ cố ý làm vậy cho anti-join `WHERE right.key IS NULL`; cần ngữ nghĩa inner thì viết thẳng `INNER JOIN`. Điều kiện trên cột bảng trái thì luôn đặt ở `WHERE`.
- Sau `LEFT JOIN`, đếm bằng `COUNT(right.key)` chứ không phải `COUNT(*)`. Các join phía sau một bảng tuỳ chọn thường nên là `LEFT JOIN` (hoặc tiền tổng hợp bảng con, hoặc đặt inner join trong ngoặc tròn bên trong nhánh tuỳ chọn).
- Chứng minh cardinality từ dữ liệu trước khi join: `GROUP BY key HAVING COUNT(*) > 1` trên bảng bên phải, và so số dòng trước/sau join. Join sang phía "một" hoặc `1:1` giữ grain, `1:N` đổi grain sang phía N, `N:M` nhân số dòng.
- Hai bảng con `1:N` độc lập nối cùng lúc vào một bảng cha sinh ra `n x m` dòng cho mỗi khoá. Hãy sửa bằng tiền tổng hợp từng nhánh về grain của bảng cha rồi mới join `1:1`. `SUM(DISTINCT)` loại trùng theo giá trị nên không phải cách sửa; `COUNT(DISTINCT key)` chỉ đúng cho phép đếm.
- Semi-join viết bằng `EXISTS`/`IN` để không nhân bản dòng. Anti-join viết bằng `NOT EXISTS` hoặc `LEFT JOIN ... IS NULL`. Một `NULL` trong subquery của `NOT IN` khiến mọi dòng không khớp ra `UNKNOWN`, nên kết quả là 0 dòng.

## Tự đúc kết vào hub note

Sau khi chạy xong Lab và đạt kết quả tốt ở Quiz, mở hub note [SQL for analytics](../../../10-knowledge/data-engineering/sql-for-analytics.md) và **tự viết lại bằng lời của bạn** câu trả lời cho 3 câu hỏi dưới mục `### 3. Multi-table JOINs, Cardinality (1:1, 1:N) và Semi/Anti-Joins`. Đồng thời điền định nghĩa ngắn cho thuật ngữ `Join fan-out (Chasm trap)` trong mục `## Thuật ngữ cần nắm`, và tự ghi chú vì sao "chasm trap" là tên của công cụ BI chứ không phải thuật ngữ SQL. Khi đã tự giải thích được mà không cần nhìn tài liệu, hãy đánh dấu `[x]` cho từng câu hỏi.
