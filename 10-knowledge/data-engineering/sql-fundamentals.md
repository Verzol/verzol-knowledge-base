---
title: "SQL fundamentals"
type: knowledge
domain: data-engineering
tags: [sql, sqlite, postgresql, relational-model, ddl, dml, constraints, transactions, indexes]
status: seed
confidence: low
lang: vi
created: 2026-11-25
updated: 2026-11-25
sources:
  - "SQLite Documentation: https://www.sqlite.org/lang.html"
  - "PostgreSQL Documentation - The SQL Language: https://www.postgresql.org/docs/current/sql.html"
  - "Mode SQL Tutorial: https://mode.com/sql-tutorial"
  - "Markus Winand, Use The Index, Luke!: https://use-the-index-luke.com/"
related:
  - ../../50-resources/sqlite-documentation.md
  - ../../50-resources/postgresql-documentation-the-sql-language.md
  - ../../50-resources/mode-sql-tutorial.md
  - ../../50-resources/use-the-index-luke.md
  - sql-for-analytics.md
  - idempotent-data-pipeline.md
  - ../../20-findings/2026-11-23-postgres-null-in-unique-constraint.md
  - ../../60-glossary/core-banking.md
  - ../../40-courses/sql-fundamentals/01-environment-relational-model/lesson.md
  - ../../40-courses/sql-fundamentals/02-query-review/lesson.md
  - ../../40-courses/sql-fundamentals/03-keys-normalization/lesson.md
  - ../../40-courses/sql-fundamentals/04-data-types-affinity/lesson.md
  - ../../40-courses/sql-fundamentals/05-ddl-constraints/lesson.md
  - ../../40-courses/sql-fundamentals/06-safe-dml/lesson.md
  - ../../40-courses/sql-fundamentals/07-transactions-acid/lesson.md
  - ../../40-courses/sql-fundamentals/08-functions-cast-case/lesson.md
  - ../../40-courses/sql-fundamentals/09-indexes-views/lesson.md
  - ../../40-courses/sql-fundamentals/10-mini-project-payment-ledger/lesson.md
---

## Tóm tắt 1 câu

<!-- Một câu: khái niệm này là gì và giải quyết vấn đề gì. -->

## Vì sao học

- Mục tiêu: Học lại SQL cẩn thận từ nền tảng (mô hình quan hệ, schema, sửa dữ liệu an toàn, transaction) trước khi sang SQL for analytics
- Mức cần đạt: dùng được trong công việc
- Hạn: 3-4 giờ/tuần

## Lộ trình học

![Learning path: SQL fundamentals](../../assets/sql-fundamentals-learning-path.png)
<!-- alt: SQL Fundamentals learning path. Three prerequisite gaps lead into ten lessons in order, from the lab environment and relational model through query review, keys, types, DDL, safe DML, transactions, scalar functions, indexes and views, to a mini project. Four load-bearing concepts are attached to the lessons that teach them. -->

Kiến thức cần có trước: chạy SQLite từ Python `sqlite3` và từ `sql.js` trên web lab; từ vựng kiểu dữ liệu cơ bản (integer, decimal, floating point, text, date/time, boolean); phân biệt entity và attribute trên dữ liệu ngân hàng giả lập (customer, account, transaction).

### 1. Môi trường lab và relational model

- [ ] Với bảng `transactions` giả lập, hãy phát biểu grain bằng một câu dạng 'một dòng là một ...'. Vì sao phải chốt grain trước khi chọn `primary key`?
- [ ] Dự đoán `SELECT "amout" FROM transactions;` (cột thật tên là `amount`) trả về gì trên SQLite, rồi chạy thử. Vì sao SQLite không báo lỗi?
- [ ] (L5) Giải thích cho một junior: chạy cùng một lab trên `sql.js` (in-memory) và trên Python `sqlite3` (file `.db`) khác nhau ở những điểm nào làm kết quả có thể khác?

### 2. Ôn nhanh truy vấn: SELECT, aggregate, JOIN, subquery

- [ ] Với `customers` và `accounts`, khi nào bạn chọn `LEFT JOIN` thay vì `INNER JOIN` cho câu hỏi 'liệt kê mọi khách hàng và số tài khoản của họ'? (Phân tích sâu về cardinality: xem Analytics bài 03.)
- [ ] Dự đoán vì sao `SELECT COUNT(*), COUNT(closed_at) FROM accounts;` cho hai số khác nhau.
- [ ] (L5) Một junior viết `SELECT customer_id, branch, SUM(amount) FROM transactions GROUP BY customer_id` và SQLite chạy không lỗi. Bạn review truy vấn này thế nào, và PostgreSQL sẽ phản ứng ra sao?

### 3. Primary key, foreign key và normalization

- [ ] Chạy cùng một `INSERT` giao dịch trỏ tới `account_id` không tồn tại hai lần: một lần với `PRAGMA foreign_keys = OFF`, một lần với `ON`. Dự đoán kết quả từng lần trước khi chạy.
- [ ] Bảng `accounts_wide` lưu `customer_name` và `branch_address` trên mỗi dòng tài khoản. Khi một khách hàng đổi tên thì dữ liệu hỏng ở đâu (update anomaly)?
- [ ] (L5) Một đồng nghiệp đề xuất tách `city`, `zip_code` và `branch_type` thành bảng riêng 'cho đúng 3NF'. Bạn phản biện thế nào, dựa trên tần suất thay đổi của dữ liệu và chi phí `JOIN`?

### 4. Kiểu dữ liệu: type affinity của SQLite và static types của PostgreSQL

- [ ] Dự đoán `INSERT INTO t(amount) VALUES ('N/A')` vào cột `amount INTEGER` của một bảng thường, rồi `SELECT typeof(amount)`. Chạy thử và giải thích bằng type affinity.
- [ ] Dự đoán kết quả `SELECT 0.1 + 0.2 = 0.3;` trên SQLite. Vì sao kết quả này là lý do lưu số tiền dưới dạng `INTEGER` theo đơn vị nhỏ nhất (minor units)?
- [ ] (L5) Khi nào bạn khuyên team bật `STRICT` cho một bảng mới, và khi nào thì `STRICT` gây vướng (ví dụ kiểu không nằm trong danh sách cho phép, hoặc cần cột `ANY`)?

### 5. DDL và constraints: CREATE, ALTER, DROP

- [ ] Với `CHECK (amount > 0)`, một `INSERT` có `amount = NULL` có bị chặn không? Constraint nào mới chặn được NULL?
- [ ] Trên bảng thường `CREATE TABLE t(code TEXT PRIMARY KEY)`, dự đoán kết quả khi chạy `INSERT INTO t VALUES (NULL)` hai lần. Kết quả thay đổi thế nào nếu bảng là `STRICT`?
- [ ] (L5) Review kế hoạch migration này: `ALTER TABLE accounts RENAME TO accounts_old; CREATE TABLE accounts (... CHECK ...); INSERT INTO accounts SELECT * FROM accounts_old; DROP TABLE accounts_old;`. Bước nào sai so với 12-step procedure của SQLite, và cái gì có thể hỏng?

### 6. DML an toàn: INSERT, UPDATE, DELETE

- [ ] Vì sao `UPDATE accounts SET rate = r.rate FROM rate_lookup r WHERE accounts.product_code = r.product_code` cho kết quả không xác định khi `rate_lookup` có hai dòng cùng `product_code`? Viết truy vấn kiểm tra trước khi chạy.
- [ ] Vì sao trong Python `sqlite3` phải dùng placeholder `?` thay vì f-string để đưa giá trị vào câu `UPDATE`? Điều gì hỏng khi `customer_name` chứa dấu nháy đơn?
- [ ] (L5) Viết một pre-flight checklist cho một lệnh `DELETE` thủ công trên bảng `transactions` của production, và giải thích cho junior lý do của từng bước.

### 7. Transaction và ACID

- [ ] (Debug) Một script Python `sqlite3` chạy `UPDATE accounts SET balance = balance - 100 WHERE id = 1` rồi thoát; mở lại file `.db` thì số dư không đổi. Tìm nguyên nhân và cách sửa.
- [ ] Sau `BEGIN; INSERT INTO accounts(...) ...; ROLLBACK;`, dự đoán id của lần `INSERT` thành công tiếp theo trên bảng SQLite có `AUTOINCREMENT`. PostgreSQL với `IDENTITY` thì khác ở đâu?
- [ ] (L5) Dùng ví dụ chuyển tiền (ghi nợ A, ghi có B, trong đó lệnh thứ hai vi phạm `CHECK (balance >= 0)`), giải thích cho một junior dữ liệu sẽ ở trạng thái nào nếu không có transaction và nếu có transaction.

### 8. Hàm scalar, CAST và CASE

- [ ] Dự đoán kết quả `SELECT 7 / 2, 7 / 2.0, -7 / 2, CAST('123abc' AS INTEGER), CAST('abc' AS INTEGER);` rồi chạy thử. Kết quả nào làm một báo cáo tỷ lệ phần trăm sai mà không có lỗi?
- [ ] Cột `txn_date` chứa lẫn '2026-03-05' và '05/03/2026'. Vì sao lọc giao dịch tháng 3 bằng `date(txn_date)` hoặc `txn_date >= '2026-03-01'` thiếu dòng mà không báo lỗi?
- [ ] (L5) Viết một `CASE` phân loại giao dịch theo `amount` (nhỏ, vừa, lớn), rồi giải thích cho một junior vì sao thứ tự các nhánh `WHEN` và nhánh `ELSE` quan trọng khi `amount` có thể là NULL.

### 9. Index và view

- [ ] Chỉ có index trên `customer_name`. Dùng `EXPLAIN QUERY PLAN`, dự đoán khác biệt giữa `WHERE customer_name = ?` và `WHERE UPPER(customer_name) = ?`. Vì sao dòng thứ hai ra `SCAN`?
- [ ] Khi nào thêm một index lại làm hệ thống chậm hơn? Nêu một tình huống cụ thể với bảng `transactions` được ghi liên tục.
- [ ] (L5) Một đồng nghiệp chạy `DELETE FROM v_active_accounts WHERE id = 7` trên một view và gặp lỗi. Giải thích cho họ lý do, và nêu cách làm đúng.

### 10. Mini project: sổ cái thanh toán

- [ ] Review schema của chính bạn: với mỗi bảng, grain là gì, và constraint nào chặn được từng loại dữ liệu xấu đã gặp ở bài 04 và 05 ('N/A', NULL trong `CHECK`, orphan row)?
- [ ] (Debug) Sau khi nạp dữ liệu, tổng `balance` của các tài khoản không khớp với tổng `amount` trong `transactions`. Viết các truy vấn kiểm tra theo thứ tự để khoanh vùng nguyên nhân.
- [ ] (L5) Viết checklist pre-flight cho script nạp dữ liệu và chuyển tiền của project (`PRAGMA`, transaction, placeholder, kiểm tra row count), đủ rõ để một junior chạy lại mà không cần bạn.

## Thuật ngữ cần nắm

- grain: <!-- tự định nghĩa bằng lời mình, rồi tạo file glossary -->
- primary key: <!-- tự định nghĩa bằng lời mình, rồi tạo file glossary -->
- foreign key: <!-- tự định nghĩa bằng lời mình, rồi tạo file glossary -->
- normalization: <!-- tự định nghĩa bằng lời mình, rồi tạo file glossary -->
- type affinity: <!-- tự định nghĩa bằng lời mình, rồi tạo file glossary -->
- constraint: <!-- tự định nghĩa bằng lời mình, rồi tạo file glossary -->
- transaction: <!-- tự định nghĩa bằng lời mình, rồi tạo file glossary -->
- index: <!-- tự định nghĩa bằng lời mình, rồi tạo file glossary -->

## Lý thuyết

<!-- Cơ chế, quy tắc, điều kiện. Viết lại bằng lời mình, giữ thuật ngữ English. -->

## Ví dụ

<!-- Code, query, số liệu hoặc tình huống cụ thể. -->

## Khi nào dùng, khi nào không

- Dùng khi:
- Không dùng khi:

## Liên quan

- [Bài 01: Môi trường lab và relational model](../../40-courses/sql-fundamentals/01-environment-relational-model/lesson.md)
- [Bài 02: Ôn nhanh truy vấn: SELECT, aggregate, JOIN, subquery](../../40-courses/sql-fundamentals/02-query-review/lesson.md)
- [Bài 03: Primary key, foreign key và normalization](../../40-courses/sql-fundamentals/03-keys-normalization/lesson.md)
- [Bài 04: Kiểu dữ liệu: type affinity của SQLite và static types của PostgreSQL](../../40-courses/sql-fundamentals/04-data-types-affinity/lesson.md)
- [Bài 05: DDL và constraints: CREATE, ALTER, DROP](../../40-courses/sql-fundamentals/05-ddl-constraints/lesson.md)
- [Bài 06: DML an toàn: INSERT, UPDATE, DELETE](../../40-courses/sql-fundamentals/06-safe-dml/lesson.md)
- [Bài 07: Transaction và ACID: BEGIN, COMMIT, ROLLBACK, SAVEPOINT trên SQLite và Python sqlite3](../../40-courses/sql-fundamentals/07-transactions-acid/lesson.md)
- [Bài 08: Hàm scalar, CAST và CASE](../../40-courses/sql-fundamentals/08-functions-cast-case/lesson.md)
- [Bài 09: Index và view](../../40-courses/sql-fundamentals/09-indexes-views/lesson.md)
- [Bài 10: Mini project: sổ cái thanh toán](../../40-courses/sql-fundamentals/10-mini-project-payment-ledger/lesson.md)
- [SQLite Documentation](../../50-resources/sqlite-documentation.md)
- [PostgreSQL Documentation - The SQL Language](../../50-resources/postgresql-documentation-the-sql-language.md)
- [Mode SQL Tutorial](../../50-resources/mode-sql-tutorial.md)
- [Use The Index, Luke!](../../50-resources/use-the-index-luke.md)
- [SQL for analytics](sql-for-analytics.md) (khoá tiếp theo)
- [Idempotent data pipeline](idempotent-data-pipeline.md)
- [Finding: NULL trong UNIQUE constraint của PostgreSQL](../../20-findings/2026-11-23-postgres-null-in-unique-constraint.md)
- [Core banking](../../60-glossary/core-banking.md)
