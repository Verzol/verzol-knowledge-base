---
title: "DML an toàn: INSERT, UPDATE, DELETE"
type: lesson
domain: data-engineering
tags: [sql, sqlite, dml, insert, insert-select, upsert, on-conflict, insert-or-replace, update, update-from, delete, exists, returning, changes, preflight-check, archive-before-delete, placeholders, python-sqlite3, sql-injection, idempotency, null-handling]
status: growing
confidence: high
lang: vi
created: 2026-11-25
updated: 2026-11-25
sources:
  - "SQLite Documentation - INSERT (column list vs no column list, columns not in the list get DEFAULT or NULL, INSERT ... SELECT column count rule, DEFAULT VALUES, REPLACE as alias for INSERT OR REPLACE, use WHERE true before an upsert clause): https://www.sqlite.org/lang_insert.html"
  - "SQLite Documentation - UPSERT (added in 3.24.0, excluded. qualifier, parsing ambiguity with INSERT ... SELECT and WHERE true, multiple ON CONFLICT clauses since 3.35.0, conflict target must be a uniqueness constraint, UPSERT does not intervene for NOT NULL, CHECK or foreign key failures): https://www.sqlite.org/lang_upsert.html"
  - "SQLite Documentation - The ON CONFLICT clause (REPLACE deletes pre-existing rows before inserting, NOT NULL under REPLACE uses DEFAULT, delete triggers only with recursive triggers, REPLACE deletions do not increment the change counter; IGNORE skips the row, works like ABORT for foreign keys): https://www.sqlite.org/lang_conflict.html"
  - "SQLite Documentation - UPDATE (no WHERE modifies all rows, WHERE matching no row is not an error, section 2.2 UPDATE FROM since 3.33.0 with arbitrary choice when several join rows match one target row, section 2.3 ORDER BY/LIMIT only with SQLITE_ENABLE_UPDATE_DELETE_LIMIT): https://www.sqlite.org/lang_update.html"
  - "SQLite Documentation - DELETE (no WHERE deletes all rows, rows where WHERE is false or NULL are retained, truncate optimization, ORDER BY/LIMIT compile option): https://www.sqlite.org/lang_delete.html"
  - "SQLite Documentation - RETURNING (since 3.35.0, limitations: cannot be used as a subquery, output cannot be diverted into another table, arbitrary output order, only the modified table may be referenced, values before AFTER triggers, upsert reports inserted and updated rows): https://www.sqlite.org/lang_returning.html"
  - "SQLite Documentation - Built-In Scalar SQL Functions, changes() and total_changes(): https://www.sqlite.org/lang_corefunc.html"
  - "SQLite C API - sqlite3_changes() (only changes made directly by the statement are counted; changes caused by triggers, foreign key actions or REPLACE constraint resolution are not counted): https://www.sqlite.org/c3ref/changes.html"
  - "SQLite Documentation - PRAGMA statements (PRAGMA foreign_key_list, table-valued pragma functions joined with sqlite_schema via m.name): https://www.sqlite.org/pragma.html"
  - "SQLite Documentation - SQLite Foreign Key Support (enforcement off by default per connection, PRAGMA foreign_keys, ON DELETE CASCADE actions): https://www.sqlite.org/foreignkeys.html"
  - "SQLite Documentation - BEGIN TRANSACTION (DEFERRED vs IMMEDIATE: IMMEDIATE starts a write transaction at once): https://www.sqlite.org/lang_transaction.html"
  - "PostgreSQL Documentation - Chapter 6 Data Manipulation (6.1 Inserting Data, 6.2 Updating Data, 6.3 Deleting Data, 6.4 Returning Data from Modified Rows): https://www.postgresql.org/docs/current/dml.html"
  - "PostgreSQL Documentation - UPDATE, Notes (a target row should not join to more than one row in FROM; which join row is used is not readily predictable): https://www.postgresql.org/docs/current/sql-update.html"
  - "PostgreSQL Documentation - INSERT, ON CONFLICT clause (EXCLUDED, cardinality violation when DO UPDATE would affect a row twice): https://www.postgresql.org/docs/current/sql-insert.html"
  - "PostgreSQL Documentation - WITH Queries, Data-Modifying Statements in WITH (DELETE ... RETURNING feeding an INSERT): https://www.postgresql.org/docs/current/queries-with.html"
  - "Python 3 Documentation - sqlite3, How to use placeholders to bind values in SQL queries (qmark and named styles, executemany, SQL injection warning), Cursor.rowcount, Connection.total_changes: https://docs.python.org/3/library/sqlite3.html"
related:
  - ../../../10-knowledge/data-engineering/sql-fundamentals.md
---
## Mục tiêu bài học

Sau bài này, bạn có thể:

- Viết `INSERT` một dòng và nhiều dòng với **column list tường minh**, viết `INSERT ... SELECT`, và chọn đúng giữa `INSERT OR IGNORE`, `INSERT OR REPLACE` và upsert `INSERT ... ON CONFLICT (...) DO UPDATE SET col = excluded.col` / `DO NOTHING`. Giải thích được vì sao `REPLACE` làm mất dữ liệu ở các cột không được liệt kê.
- Áp dụng quy trình **preview-then-modify** cho `UPDATE` và `DELETE` trong một transaction: chạy `SELECT` với đúng mệnh đề `WHERE` đó, đối chiếu số dòng với con số kỳ vọng, lưu bản sao các dòng sắp xoá, kiểm tra foreign key và trigger phụ thuộc, sửa theo primary key, rồi đọc `changes()` (hoặc `cursor.rowcount` trong Python). Đây là nguyên liệu để bạn tự viết pre-flight checklist cho một lệnh `DELETE` trên production.
- Giải thích vì sao `UPDATE ... FROM` cho kết quả không xác định khi bảng lookup có nhiều dòng cùng khoá join, viết truy vấn kiểm tra trước khi chạy, và sửa bằng lookup đã rút về một dòng mỗi khoá hoặc bằng correlated subquery kèm `EXISTS`.
- Viết `DELETE` với `EXISTS` / `IN` tương quan đúng cách, nhận ra `EXISTS` không tương quan (xoá sạch bảng), và dùng `RETURNING` trong đúng giới hạn của SQLite.
- Giải thích vì sao trong Python `sqlite3` phải dùng placeholder `?` hoặc `:name` (kèm `executemany`) thay vì f-string, và điều gì hỏng khi `full_name` chứa dấu nháy đơn.

## Lý thuyết

### 1. Mô hình tư duy: SELECT đọc, DML ghi

`SELECT` không làm thay đổi gì: chạy sai thì chạy lại. `INSERT`, `UPDATE`, `DELETE` (gọi chung là DML) thay đổi trạng thái của database: chạy sai một lần là dữ liệu đã khác. Vì vậy với DML, câu hỏi không chỉ là "cú pháp có đúng không" mà là:

1. Câu lệnh sẽ chạm vào **những dòng nào**, và **bao nhiêu** dòng?
2. Sau khi chạy, làm sao **chứng minh** nó đã chạm đúng chừng đó dòng?
3. Nếu chạy lại lần nữa (retry, chạy lại pipeline), kết quả có giữ nguyên không?

Toàn bộ bài này là các công cụ để trả lời ba câu hỏi đó. Nội dung bám theo SQLite (engine của lab), và ghi chú chỗ PostgreSQL khác.

### 2. INSERT: luôn liệt kê cột

Tài liệu INSERT của SQLite có hai quy tắc:

- **Không có column list**: số giá trị phải bằng **số cột của bảng**, và giá trị được gán theo vị trí (giá trị trái nhất vào cột trái nhất).
- **Có column list**: số giá trị phải bằng số cột được liệt kê. Cột không được liệt kê nhận **giá trị `DEFAULT`** khai báo trong `CREATE TABLE`, hoặc `NULL` nếu không có `DEFAULT`.

Vì vậy luôn viết column list. Câu `INSERT` không có column list phụ thuộc vào thứ tự cột hiện tại của bảng: khi ai đó thêm một cột (`ALTER TABLE ... ADD COLUMN`, bài 05), câu lệnh hoặc báo lỗi, hoặc tệ hơn là gán nhầm cột nếu số cột vẫn khớp.

Nhiều dòng trong một câu: `INSERT INTO t (a, b) VALUES (1, 'x'), (2, 'y');`. Nếu một dòng vi phạm constraint, với thuật toán mặc định `ABORT`, **cả câu lệnh** bị huỷ, kể cả các dòng hợp lệ đứng trước nó (xem trang ON CONFLICT clause).

**`INSERT ... SELECT`** chèn một dòng cho mỗi dòng mà `SELECT` trả về. Số cột của `SELECT` phải bằng số cột trong column list (hoặc số cột của bảng nếu không có list). Điểm dễ sai: cột được ghép **theo vị trí, không theo tên**. `INSERT INTO t (a, b) SELECT b, a FROM s` sẽ đổ `s.b` vào `t.a` mà không báo lỗi nếu kiểu dữ liệu chấp nhận được. Alias trong `SELECT` không có tác dụng ghép cột.

### 3. Khi dòng mới đụng UNIQUE hoặc PRIMARY KEY: IGNORE, REPLACE, upsert

SQLite cho chọn thuật toán xử lý xung đột ngay trên câu `INSERT` (`INSERT OR <action>`):

| Cách viết | Khi đụng UNIQUE / PRIMARY KEY | Hệ quả cần nhớ |
|---|---|---|
| `INSERT` (mặc định `ABORT`) | Báo lỗi, huỷ thay đổi của cả câu lệnh | An toàn nhất, nhưng không chạy lại được |
| `INSERT OR IGNORE` | Bỏ qua **dòng** vi phạm, các dòng khác vẫn vào | Cũng bỏ qua lỗi `NOT NULL`; với foreign key thì vẫn hành xử như `ABORT` |
| `INSERT OR REPLACE` (hay viết tắt `REPLACE`) | **Xoá** các dòng cũ gây xung đột, rồi chèn dòng mới | Cột không liệt kê nhận `DEFAULT`/`NULL`, dữ liệu cũ ở các cột đó mất |
| `INSERT ... ON CONFLICT (target) DO UPDATE SET ...` | Sửa dòng đang có, chỉ ở các cột bạn liệt kê | Đây là upsert, thường là thứ bạn thực sự muốn |
| `INSERT ... ON CONFLICT (target) DO NOTHING` | Bỏ qua dòng xung đột | Giống `OR IGNORE` nhưng chỉ áp cho xung đột uniqueness đã nêu |

**Vì sao `REPLACE` nguy hiểm**: tài liệu ON CONFLICT clause nói rõ thuật toán `REPLACE` *xoá các dòng có sẵn gây vi phạm, trước khi chèn dòng hiện tại*. Nó không phải `UPDATE`. Một số hệ quả cũng được ghi trong tài liệu:

- Mọi cột không có trong câu `INSERT` lấy giá trị `DEFAULT` hoặc `NULL`, không giữ giá trị cũ.
- Delete trigger chỉ chạy nếu bật `recursive_triggers`, nên logic audit gắn vào `DELETE` có thể bị bỏ qua.
- Dòng bị xoá do `REPLACE` không được cộng vào change counter, nên `changes()` không cho bạn thấy đã có dòng bị xoá. Tài liệu ghi chú các hành vi ngoại lệ này có thể thay đổi ở bản sau.
- Nếu bảng khác có foreign key trỏ tới dòng bị xoá với `ON DELETE CASCADE` (bài 03) **và connection đang bật `PRAGMA foreign_keys = ON`**, việc "xoá rồi chèn" có thể kéo theo dòng con. Khi pragma này OFF (mặc định trên mọi connection mới), không có hành động foreign key nào chạy: dòng con không bị xoá, và nếu dòng cha bị xoá không được chèn lại với cùng khoá (ví dụ `REPLACE` bị kích hoạt bởi xung đột `UNIQUE` ở một cột khác khoá chính), dòng con bị bỏ lại mồ côi (orphaned), trỏ tới một khoá không còn tồn tại.

**Upsert** (có từ SQLite 3.24.0) theo cú pháp của PostgreSQL:

```sql
INSERT INTO fx_rates (currency, rate_vnd, updated_on)
VALUES ('EUR', 27150, '2026-11-25')
ON CONFLICT (currency) DO UPDATE SET
  rate_vnd   = excluded.rate_vnd,
  updated_on = excluded.updated_on;
```

- Trong `DO UPDATE`, tên cột trần (`rate_vnd`) là **giá trị cũ** của dòng đang có; `excluded.rate_vnd` là giá trị **lẽ ra được chèn** (tài liệu UPSERT).
- Conflict target `(currency)` phải là một uniqueness constraint: `PRIMARY KEY`, `UNIQUE` hoặc unique index. Từ 3.35.0, SQLite cho nhiều mệnh đề `ON CONFLICT` và cho bỏ target ở mệnh đề cuối cùng; lab chỉ dùng dạng có target, viết rõ ràng hơn.
- Upsert **không can thiệp** cho lỗi `NOT NULL`, `CHECK` hay foreign key: các lỗi đó vẫn làm câu lệnh thất bại.
- **Bẫy cú pháp với `INSERT ... SELECT`**: parser không phân biệt được `ON` mở đầu upsert hay `ON` của một join. Tài liệu INSERT và UPSERT yêu cầu `SELECT` luôn có `WHERE`, kể cả chỉ là `WHERE true`:

```sql
INSERT INTO daily_balances (account_id, balance_date, closing_balance)
SELECT account_id, balance_date, closing_balance
FROM balance_feed
WHERE true
ON CONFLICT (account_id, balance_date) DO UPDATE SET
  closing_balance = excluded.closing_balance;
```

Upsert theo khoá nghiệp vụ là cách cơ bản để một bước nạp dữ liệu trở thành **idempotent**: chạy lại cùng một file thì bảng đích vẫn như cũ. Xem hub note [Idempotent data pipeline](../../../10-knowledge/data-engineering/idempotent-data-pipeline.md). Một biểu thức như `SET load_count = load_count + 1` làm mất tính idempotent: mỗi lần chạy lại, giá trị lại tăng.

> Khác biệt PostgreSQL: không có `INSERT OR IGNORE` / `INSERT OR REPLACE`; dùng `ON CONFLICT DO NOTHING` / `DO UPDATE` (bảng đặc biệt `EXCLUDED`). PostgreSQL coi `ON CONFLICT DO UPDATE` là câu lệnh "deterministic": nếu hai dòng đề xuất trong **cùng một câu lệnh** cùng đụng một dòng đang có, nó báo lỗi cardinality violation. SQLite không có quy tắc đó trong tài liệu UPSERT, nên ở SQLite bạn phải tự bảo đảm nguồn đã duy nhất theo conflict target trước khi upsert.

### 4. UPDATE và DELETE: kỷ luật trước khi ghi

Ba quy tắc trong tài liệu UPDATE và DELETE của SQLite là nền tảng của mọi checklist:

1. **Không có `WHERE` thì mọi dòng đều bị sửa hoặc bị xoá.** Với `DELETE` không có `WHERE` (và không có `RETURNING`, không có trigger), SQLite còn dùng "truncate optimization" để xoá cả bảng mà không duyệt từng dòng: nhanh, và không có cơ hội dừng giữa chừng.
2. **`WHERE` không khớp dòng nào không phải là lỗi**: câu lệnh chỉ ảnh hưởng 0 dòng. Một mã khách gõ nhầm sẽ không gây ra cảnh báo nào cả.
3. **Dòng mà `WHERE` cho kết quả false hoặc `NULL` được giữ lại.** `DELETE FROM t WHERE status <> 'posted'` không xoá dòng có `status IS NULL` (logic ba giá trị, xem [SQL for Analytics 01](../../sql-for-analytics/01-select-filtering-null-logic/lesson.md)).

Từ đó ra quy trình **preview-then-modify**:

![Preflight then modify: the safe path for a manual UPDATE or DELETE](../../../assets/sql-fundamentals-06-preview-then-modify.png)
<!-- alt: Preflight then modify for a manual UPDATE or DELETE. Start from the row count the ticket expects and check dependent objects such as foreign keys with ON DELETE CASCADE and triggers. Open the transaction first, then run a SELECT with exactly the same WHERE inside it. If the preview count differs from the expected count, roll back and investigate. If it matches, copy the affected rows into an archive table with INSERT ... SELECT, run the UPDATE or DELETE by primary key and read changes(). Commit only when changes() equals the expected count, otherwise roll back and investigate. -->

- **Biết trước con số kỳ vọng.** Ticket "đóng 3 tài khoản" nghĩa là kỳ vọng 3 dòng.
- **Mở transaction trước khi preview.** Preview, lệnh ghi và bước đối chiếu `changes()` phải nằm trong **cùng một transaction**. Nếu preview chạy ngoài transaction, một writer khác có thể sửa hoặc chèn dòng giữa lúc bạn đếm và lúc bạn ghi, và con số preview không còn chứng minh gì về các dòng thực sự bị sửa. Trên SQLite, `BEGIN IMMEDIATE` giành quyền ghi ngay từ đầu thay vì đợi tới câu ghi đầu tiên; cơ chế lock và isolation học kỹ ở bài 07.
- **Preview bằng đúng mệnh đề `WHERE` đó**: chép nguyên văn `WHERE` của câu `UPDATE`/`DELETE` sang `SELECT COUNT(*)` và `SELECT *`. Đừng preview bằng một câu `JOIN` "trông tương đương": join có thể nhân dòng (một giao dịch có hai yêu cầu đảo sẽ đếm thành 2), xem [SQL for Analytics 03](../../sql-for-analytics/03-joins-cardinality/lesson.md).
- **Sửa theo primary key** khi có thể: `WHERE customer_id IN (102, 106)` khoanh đúng dòng; `WHERE full_name = '...'` có thể trúng người trùng tên.
- **Đọc số dòng thực sự bị ảnh hưởng** ngay sau câu lệnh:
  - `changes()`: số dòng được sửa, chèn hoặc xoá bởi câu `INSERT`/`UPDATE`/`DELETE` **gần nhất đã hoàn tất** (không tính câu lệnh trong trigger). Một câu `SELECT` chạy sau đó không làm thay đổi giá trị này.
  - `changes()` chỉ đếm dòng do **chính câu lệnh** thay đổi. Theo tài liệu C API `sqlite3_changes()` (mà `changes()` bọc lại), các thay đổi phụ do trigger, do foreign key action (ví dụ `ON DELETE CASCADE`) hay do `REPLACE` **không được đếm**. Dòng con bị cascade xoá vì thế không hiện trong con số này.
  - `total_changes()`: tổng số dòng thay đổi **từ lúc mở connection**. Hữu ích để so trước/sau một script nhiều câu, không dùng để đếm một câu lệnh.
  - Python: `cursor.rowcount` sau `execute()` một câu DML; `connection.total_changes` tương ứng với `total_changes()`.
  - PostgreSQL: `psql` in ra command tag, ví dụ `UPDATE 2`, `DELETE 3`.
  - Lưu ý: `UPDATE` đếm mọi dòng khớp `WHERE`, kể cả khi giá trị mới bằng giá trị cũ. `changes()` đo phạm vi của `WHERE`, không đo "bao nhiêu giá trị thật sự đổi".
- **Kết thúc bằng `COMMIT` hoặc `ROLLBACK`**: chỉ `COMMIT` khi `changes()` bằng con số kỳ vọng; lệch thì `ROLLBACK` và điều tra.

`UPDATE ... ORDER BY ... LIMIT` và `DELETE ... LIMIT` chỉ có khi SQLite được biên dịch với `SQLITE_ENABLE_UPDATE_DELETE_LIMIT`, và kể cả khi có, `ORDER BY` chỉ dùng để chọn dòng nào nằm trong `LIMIT`. Đừng dùng `LIMIT` làm "phanh an toàn"; hãy khoanh dòng bằng khoá.

#### Pre-flight checklist cho một DELETE thủ công: các thành phần phải có

Phần này liệt kê các thành phần và sự kiện kỹ thuật đứng sau mỗi thành phần. Cách bạn sắp xếp chúng thành checklist của riêng mình và giải thích cho một junior là phần bạn tự viết vào hub note.

1. **Ticket có con số kỳ vọng**: số dòng sẽ bị xoá và tiêu chí nghiệp vụ, do người yêu cầu xác nhận. Không có con số này thì không có gì để đối chiếu `changes()`.
2. **Preview với `WHERE` y hệt**, chạy bên trong transaction (xem trên): `SELECT COUNT(*)` và `SELECT *` với nguyên văn mệnh đề `WHERE` của câu `DELETE`.
3. **Danh sách primary key**: từ kết quả preview, chốt danh sách khoá (`txn_id`) và cho câu `DELETE` chạy theo `WHERE txn_id IN (...)`. Danh sách khoá cũng là thứ ghi lại trong ticket.
4. **Bản sao vào archive table** bằng `INSERT INTO <archive> (...) SELECT ... WHERE <cùng điều kiện>`, chạy **trong cùng transaction, trước `DELETE`**. Lý do kỹ thuật: trong SQLite, output của `DELETE ... RETURNING` chỉ đi về ứng dụng, không đổ được vào một bảng (mục 5). PostgreSQL thì làm được trong một câu bằng data-modifying CTE: `WITH deleted AS (DELETE FROM transactions WHERE ... RETURNING *) INSERT INTO transactions_archive SELECT * FROM deleted;` (chỉ PostgreSQL).
5. **Kiểm tra đối tượng phụ thuộc**: bảng nào có foreign key trỏ vào bảng sắp xoá (và có `ON DELETE CASCADE` hay không), bảng có trigger `DELETE` nào không. Một câu `DELETE` có thể chạm tới những bảng khác ngoài bảng đích. Nhớ hai sự kiện: cascade chỉ chạy khi connection đó bật `PRAGMA foreign_keys = ON`; và `changes()` không đếm dòng do cascade hay trigger thay đổi, nên số dòng con phải được đếm riêng.
6. **`BEGIN`, rồi `changes()` so với con số kỳ vọng, rồi `COMMIT` hoặc `ROLLBACK`.**
7. **Sổ cái thật không bị xoá.** Giao dịch trong ledger gốc được đảo bằng một bút toán bù trừ (offsetting entry, ví dụ một dòng ghi ngược số tiền), không bằng `DELETE`. `DELETE` thủ công chỉ hợp lý trên bản sao báo cáo, dữ liệu staging hay dữ liệu test.

Ví dụ chạy được: ticket giả lập `OPS-0412` yêu cầu xoá 2 giao dịch test (3 và 4) khỏi một bảng staging. Bảng `txn_notes` có foreign key `ON DELETE CASCADE` trỏ vào `txn_live`.

```sql
DROP TABLE IF EXISTS txn_notes;
DROP TABLE IF EXISTS txn_archive;
DROP TABLE IF EXISTS txn_live;
CREATE TABLE txn_live (
  txn_id     INTEGER PRIMARY KEY,
  account_id INTEGER NOT NULL,
  amount     INTEGER NOT NULL,
  status     TEXT NOT NULL
);
CREATE TABLE txn_notes (
  note_id INTEGER PRIMARY KEY,
  txn_id  INTEGER NOT NULL REFERENCES txn_live (txn_id) ON DELETE CASCADE,
  note    TEXT NOT NULL
);
CREATE TABLE txn_archive (
  txn_id     INTEGER PRIMARY KEY,
  account_id INTEGER NOT NULL,
  amount     INTEGER NOT NULL,
  status     TEXT NOT NULL,
  ticket_id  TEXT NOT NULL
);
INSERT INTO txn_live (txn_id, account_id, amount, status) VALUES
  (1, 2001, 11000, 'posted'),
  (2, 2002, 500000, 'posted'),
  (3, 2003, 1000, 'pending'),
  (4, 2003, 1000, 'pending');
INSERT INTO txn_notes (note_id, txn_id, note) VALUES (1, 2, 'customer called');

-- Đối tượng phụ thuộc: foreign key trỏ vào txn_live, và trigger trên txn_live
SELECT m.name AS child_table, f.on_delete
FROM sqlite_master AS m, pragma_foreign_key_list(m.name) AS f
WHERE m.type = 'table' AND f."table" = 'txn_live';

SELECT COUNT(*) AS trigger_count
FROM sqlite_master
WHERE type = 'trigger' AND tbl_name = 'txn_live';

-- Ticket OPS-0412: kỳ vọng 2 dòng
PRAGMA foreign_keys = ON;
BEGIN;
SELECT COUNT(*) AS preview_rows FROM txn_live WHERE txn_id IN (3, 4);
SELECT COUNT(*) AS child_rows FROM txn_notes WHERE txn_id IN (3, 4);
INSERT INTO txn_archive (txn_id, account_id, amount, status, ticket_id)
SELECT txn_id, account_id, amount, status, 'OPS-0412'
FROM txn_live
WHERE txn_id IN (3, 4);
SELECT changes() AS archived_rows;
DELETE FROM txn_live WHERE txn_id IN (3, 4);
SELECT changes() AS deleted_rows;
COMMIT;

SELECT txn_id, status FROM txn_live ORDER BY txn_id;
SELECT txn_id, ticket_id FROM txn_archive ORDER BY txn_id;
```

Kết quả:

```text
child_table | on_delete
txn_notes   | CASCADE

trigger_count
0

preview_rows
2

child_rows
0

archived_rows
2

deleted_rows
2

txn_id | status
1      | posted
2      | posted

txn_id | ticket_id
3      | OPS-0412
4      | OPS-0412
```

Đọc kết quả: có một bảng con với `CASCADE`, nhưng không dòng con nào trỏ tới giao dịch 3 hay 4, nên câu `DELETE` không lan sang `txn_notes`. Preview, archive và delete đều bằng 2, khớp ticket, nên mới `COMMIT`. `PRAGMA foreign_keys` phải đặt **trước** `BEGIN`: pragma này không có tác dụng khi đang ở trong transaction.

### 5. RETURNING: xem ngay dòng vừa ghi, trong giới hạn

Từ SQLite 3.35.0, `INSERT`, `UPDATE`, `DELETE` có thể kèm `RETURNING <cột>` để trả về các dòng vừa ghi, tiện để ghi log hoặc lấy id vừa sinh. Các giới hạn quan trọng theo tài liệu RETURNING:

- **Thứ tự dòng là tùy ý** và có thể đổi giữa các lần chạy; không có cách nào ép thứ tự. Muốn kết quả có thứ tự, chạy thêm một `SELECT ... ORDER BY` sau đó.
- **Không dùng được làm subquery**: output của `RETURNING` chỉ đi về ứng dụng, không đổ được vào một bảng hay một query khác. PostgreSQL thì cho dùng câu DML có `RETURNING` bên trong `WITH` (data-modifying CTE); SQLite hiện chưa có khả năng này.
- Hệ quả thực tế: trong SQLite không thể dùng `DELETE ... RETURNING` để lưu các dòng bị xoá vào một bảng archive. Bản sao phải được tạo **trước** bằng `INSERT ... SELECT` với cùng điều kiện, trong cùng transaction với `DELETE` (checklist ở mục 4).
- Chỉ tham chiếu được **bảng đang bị sửa**; trong `UPDATE ... FROM`, các bảng ở `FROM` không được xuất hiện trong `RETURNING`.
- Giá trị trả về là giá trị do chính câu lệnh ghi, **trước** khi các `AFTER` trigger sửa tiếp.
- Với upsert, `RETURNING` trả về cả dòng được chèn lẫn dòng được cập nhật.

### 6. UPDATE ... FROM: lookup phải duy nhất theo khoá join

`UPDATE ... FROM` (SQLite 3.33.0+, PostgreSQL cũng có) cho phép lấy giá trị mới từ một bảng khác. Cơ chế: bảng đích được join với các bảng trong `FROM`, mỗi dòng kết quả join là một "lệnh cập nhật" cho dòng đích tương ứng. Bảng đích không được lặp lại trong `FROM`, trừ khi self-join với alias khác.

Vấn đề nằm ở cardinality của join. Tài liệu SQLite viết: nếu join tạo ra **nhiều dòng cho cùng một dòng đích**, chỉ một dòng được dùng, và **dòng được chọn là tùy ý, có thể đổi giữa các release, thậm chí giữa các lần chạy**. Tài liệu PostgreSQL nói tương tự: một dòng đích không nên join với nhiều hơn một dòng của bảng kia; nếu có, dòng nào được dùng là "not readily predictable". Không engine nào báo lỗi.

![UPDATE FROM with a non-unique lookup: two candidate rows, one arbitrary winner](../../../assets/sql-fundamentals-06-update-from-ambiguity.png)
<!-- alt: UPDATE FROM with a non-unique lookup. Account 2002 with product savings joins two rate_lookup rows, rate 400 from 2026-07-01 and rate 450 from 2026-11-01. The join yields two candidate rows for one target row and SQLite uses only one of them, chosen arbitrarily, so the result is not deterministic. The fix reduces the lookup to one row per product, the latest effective rate, so the join yields one row and the account always gets 450. -->

Câu `UPDATE accounts SET rate_bp = r.rate_bp FROM rate_lookup AS r WHERE accounts.product = r.product` vì thế chỉ an toàn khi `rate_lookup` có **tối đa một dòng cho mỗi `product`** (trong phạm vi điều kiện join). Quy trình đúng:

1. **Kiểm tra uniqueness của lookup theo khoá join**, trước khi chạy:

   ```sql
   SELECT product, COUNT(*) AS row_count
   FROM rate_lookup
   GROUP BY product
   HAVING COUNT(*) > 1;
   ```

   Chặt hơn nữa: với mỗi dòng đích, đếm số dòng lookup khớp (dùng `LEFT JOIN` và `COUNT(cột_của_lookup)`), giữ những dòng có số khớp khác 1. Số khớp 0 cũng là tín hiệu: `UPDATE ... FROM` sẽ lặng lẽ bỏ qua dòng đó.
2. **Rút lookup về một dòng mỗi khoá** trước khi join, theo một luật nghiệp vụ rõ ràng (ví dụ "mức có `effective_on` mới nhất đã hiệu lực"), rồi `UPDATE ... FROM (subquery) AS r`.
3. Hoặc dùng **correlated subquery**, vốn chỉ được phép trả một giá trị cho mỗi dòng đích:

   ```sql
   UPDATE accounts
   SET rate_bp = (SELECT l.rate_bp FROM rate_lookup AS l
                  WHERE l.product = accounts.product
                  ORDER BY l.effective_on DESC LIMIT 1)
   WHERE EXISTS (SELECT 1 FROM rate_lookup AS l
                 WHERE l.product = accounts.product);
   ```

   `ORDER BY ... LIMIT 1` biến "nhiều dòng" thành "đúng một dòng theo luật". Mệnh đề `EXISTS` là bắt buộc: thiếu nó, dòng đích không có lookup nào sẽ nhận `NULL` (correlated subquery rỗng trả `NULL`), hoặc câu lệnh vỡ nếu cột có `NOT NULL`.

### 7. DELETE với IN / EXISTS: tương quan đúng chỗ

Xoá dựa trên một bảng khác thường viết bằng `IN` hoặc `EXISTS` (đã gặp ở bài 02):

```sql
DELETE FROM transactions
WHERE EXISTS (SELECT 1 FROM reversals AS r
              WHERE r.txn_id = transactions.txn_id
                AND r.approval_status = 'approved');
```

- `EXISTS` chỉ hỏi "có ít nhất một dòng khớp hay không", nên một giao dịch có hai yêu cầu đảo trùng nhau vẫn chỉ bị xoá một lần.
- **Bẫy lớn nhất là quên điều kiện tương quan** `r.txn_id = transactions.txn_id`. Khi đó subquery không phụ thuộc vào dòng đang xét: nếu bảng `reversals` có bất kỳ dòng `approved` nào, `EXISTS` đúng với **mọi** dòng và câu `DELETE` xoá sạch bảng. Câu lệnh vẫn hợp lệ, không có lỗi nào cảnh báo; chỉ có preview count mới bắt được.
- `NOT IN (subquery)` khi subquery chứa `NULL` sẽ không khớp dòng nào (học kỹ ở [SQL for Analytics 04](../../sql-for-analytics/04-ctes-subqueries-set-operations/lesson.md)). Với `DELETE ... WHERE x NOT IN (...)` hậu quả là "không xoá gì" mà không báo lỗi; ưu tiên `NOT EXISTS`.
- Trong hệ thống ngân hàng thật, sổ cái gốc không xoá giao dịch mà ghi bút toán đảo. Lab xoá trên một bản sao dùng làm báo cáo.

### 8. Python sqlite3: placeholder, không bao giờ f-string

Ghép giá trị vào câu SQL bằng f-string hay `%` biến **dữ liệu thành cú pháp SQL**. Tài liệu Python sqlite3 cảnh báo đây là lỗ hổng SQL injection và yêu cầu dùng parameter substitution: đặt placeholder trong câu lệnh, truyền giá trị riêng ở tham số thứ hai của `execute()`.

- **qmark style** `?`: truyền một sequence (thường là tuple), số phần tử phải bằng số placeholder, sai thì `ProgrammingError`.
- **named style** `:name`: truyền một `dict` có đủ các khoá; khoá thừa bị bỏ qua.
- `executemany(sql, rows)` chạy cùng một câu cho nhiều bộ giá trị.
- Placeholder chỉ thay cho **giá trị**, không thay được tên bảng hay tên cột.

Đoạn sau chạy độc lập (`:memory:`) và cho thấy hai kiểu hỏng của f-string:

```python
import sqlite3

con = sqlite3.connect(":memory:")
con.execute(
    "CREATE TABLE customers (customer_id INTEGER PRIMARY KEY, full_name TEXT NOT NULL)"
)
con.executemany(
    "INSERT INTO customers (customer_id, full_name) VALUES (?, ?)",
    [(101, "Nguyen Van An"), (102, "Tran Thi Binh"), (103, "Le Hoang Cuong")],
)

# 1) f-string + tên có dấu nháy đơn: chuỗi SQL bị cắt ở giữa tên
full_name = "Liam O'Connor"
sql = f"UPDATE customers SET full_name = '{full_name}' WHERE customer_id = 101"
print(sql)
try:
    con.execute(sql)
except sqlite3.OperationalError as exc:
    print("OperationalError:", exc)

# 2) f-string + giá trị chứa "--": phần WHERE biến thành comment, mọi dòng bị sửa
full_name = "X' --"
con.execute(f"UPDATE customers SET full_name = '{full_name}' WHERE customer_id = 101")
print(con.execute("SELECT customer_id, full_name FROM customers ORDER BY customer_id").fetchall())

# 3) Placeholder: giá trị đi riêng, không bao giờ trở thành cú pháp SQL
cur = con.execute(
    "UPDATE customers SET full_name = ? WHERE customer_id = ?",
    ("Liam O'Connor", 101),
)
print("rowcount:", cur.rowcount)
con.executemany(
    "UPDATE customers SET full_name = :name WHERE customer_id = :id",
    [{"id": 102, "name": "Tran Thi Binh"}, {"id": 103, "name": "X' --"}],
)
cur = con.execute("UPDATE customers SET full_name = ? WHERE customer_id = ?", ("Ghost", 999))
print("rowcount:", cur.rowcount)
print(con.execute("SELECT customer_id, full_name FROM customers ORDER BY customer_id").fetchall())
con.close()
```

Output:

```text
UPDATE customers SET full_name = 'Liam O'Connor' WHERE customer_id = 101
OperationalError: near "Connor": syntax error
[(101, 'X'), (102, 'X'), (103, 'X')]
rowcount: 1
rowcount: 0
[(101, "Liam O'Connor"), (102, 'Tran Thi Binh'), (103, "X' --")]
```

Đọc kết quả:

- Trường hợp 1: dấu nháy trong `O'Connor` đóng chuỗi `'Liam O'`, phần `Connor' WHERE ...` thành rác cú pháp. May mắn là có lỗi.
- Trường hợp 2 nguy hiểm hơn nhiều: `--` biến `WHERE customer_id = 101` thành comment, câu lệnh hợp lệ trở thành `UPDATE` **không có `WHERE`**, cả ba khách bị đổi tên. Không có lỗi nào.
- Trường hợp 3: với placeholder, `O'Connor` và `X' --` được lưu nguyên văn như dữ liệu. `rowcount: 0` cho thấy `WHERE` không khớp không phải là lỗi: chương trình phải tự kiểm tra con số này.
- Viết SQL tay thì escape nháy đơn bằng cách gấp đôi: `'Liam O''Connor'`. Trong code ứng dụng, đừng tự escape; dùng placeholder.

Bài 07 sẽ học cách module `sqlite3` tự mở transaction trước câu DML và vì sao phải `commit()`.

## Ví dụ

Mỗi khối SQL dưới đây chạy độc lập trên SQLite 3.49 (tự `DROP`/`CREATE`).

### Ví dụ 1: REPLACE xoá rồi chèn, upsert chỉ sửa cột được nêu

```sql
DROP TABLE IF EXISTS fx_rates;
CREATE TABLE fx_rates (
  currency   TEXT PRIMARY KEY,
  rate_vnd   INTEGER NOT NULL,
  source     TEXT NOT NULL DEFAULT 'manual',
  updated_on TEXT
);
INSERT INTO fx_rates (currency, rate_vnd, source, updated_on) VALUES
  ('USD', 25300, 'reuters', '2026-11-24'),
  ('EUR', 27100, 'reuters', '2026-11-24');

-- Cách 1: REPLACE. Dòng USD cũ bị xoá, dòng mới chỉ có currency và rate_vnd.
INSERT OR REPLACE INTO fx_rates (currency, rate_vnd) VALUES ('USD', 25350);

-- Cách 2: upsert. Chỉ rate_vnd và updated_on của EUR bị sửa, source giữ nguyên.
INSERT INTO fx_rates (currency, rate_vnd, updated_on) VALUES ('EUR', 27150, '2026-11-25')
ON CONFLICT (currency) DO UPDATE SET
  rate_vnd   = excluded.rate_vnd,
  updated_on = excluded.updated_on;

SELECT currency, rate_vnd, source, updated_on FROM fx_rates ORDER BY currency;
```

Kết quả:

```text
currency | rate_vnd | source  | updated_on
EUR      | 27150    | reuters | 2026-11-25
USD      | 25350    | manual  | NULL
```

Dòng USD mất `source = 'reuters'` và `updated_on`: `REPLACE` không "cập nhật" mà thay cả dòng. Đây là lý do pipeline nạp dữ liệu nên dùng upsert với danh sách cột `SET` tường minh.

Dự đoán, chạy, đọc lỗi (chạy tiếp sau khối trên, mỗi câu báo một lỗi):

```sql
-- INSERT thường đụng PRIMARY KEY
INSERT INTO fx_rates (currency, rate_vnd) VALUES ('USD', 25500);
-- Lỗi: UNIQUE constraint failed: fx_rates.currency

-- Thiếu column list: số giá trị phải bằng số cột của bảng
INSERT INTO fx_rates VALUES ('JPY', 168);
-- Lỗi: table fx_rates has 4 columns but 2 values were supplied
```

### Ví dụ 2: UPDATE ... FROM với lookup không duy nhất, kiểm tra rồi sửa

```sql
DROP TABLE IF EXISTS accounts_demo;
DROP TABLE IF EXISTS rate_lookup_demo;
CREATE TABLE accounts_demo (
  account_id INTEGER PRIMARY KEY,
  product    TEXT NOT NULL,
  rate_bp    INTEGER NOT NULL
);
CREATE TABLE rate_lookup_demo (
  product      TEXT NOT NULL,
  rate_bp      INTEGER NOT NULL,
  effective_on TEXT NOT NULL
);
INSERT INTO accounts_demo (account_id, product, rate_bp) VALUES
  (1, 'savings', 380), (2, 'savings', 380), (3, 'term_deposit', 520);
INSERT INTO rate_lookup_demo (product, rate_bp, effective_on) VALUES
  ('savings',      400, '2026-07-01'),
  ('savings',      450, '2026-11-01'),
  ('term_deposit', 550, '2026-11-01');

-- Bước 1: lookup có duy nhất theo khoá join không?
SELECT product, COUNT(*) AS row_count
FROM rate_lookup_demo
GROUP BY product
HAVING COUNT(*) > 1;
```

Kết quả:

```text
product | row_count
savings | 2
```

Có một khoá bị trùng, nên câu nháp `UPDATE accounts_demo SET rate_bp = r.rate_bp FROM rate_lookup_demo AS r WHERE accounts_demo.product = r.product` sẽ cho tài khoản 1 và 2 giá trị 400 **hoặc** 450, tùy ý. Không chạy câu nháp; rút lookup về một dòng mỗi product theo luật "mức mới nhất":

```sql
-- Bước 2: join với lookup đã duy nhất theo product
UPDATE accounts_demo
SET rate_bp = r.rate_bp
FROM (
  SELECT l.product, l.rate_bp
  FROM rate_lookup_demo AS l
  WHERE l.effective_on = (SELECT MAX(l2.effective_on)
                          FROM rate_lookup_demo AS l2
                          WHERE l2.product = l.product)
) AS r
WHERE accounts_demo.product = r.product;

SELECT changes() AS changed_rows;
SELECT account_id, product, rate_bp FROM accounts_demo ORDER BY account_id;
```

Kết quả:

```text
changed_rows
3

account_id | product      | rate_bp
1          | savings      | 450
2          | savings      | 450
3          | term_deposit | 550
```

Subquery chỉ trả một dòng cho mỗi product vì `(product, effective_on)` không trùng trong dữ liệu này; nếu hai dòng cùng product có cùng `effective_on` lớn nhất, kiểm tra ở bước 1 phải được làm lại trên chính subquery.

### Ví dụ 3: preview bắt được EXISTS không tương quan, rồi DELETE và RETURNING

```sql
DROP TABLE IF EXISTS txn_demo;
DROP TABLE IF EXISTS reversal_demo;
CREATE TABLE txn_demo (
  txn_id     INTEGER PRIMARY KEY,
  account_id INTEGER NOT NULL,
  amount     INTEGER NOT NULL
);
CREATE TABLE reversal_demo (
  txn_id          INTEGER NOT NULL,
  approval_status TEXT NOT NULL
);
INSERT INTO txn_demo (txn_id, account_id, amount) VALUES
  (1, 2001, 11000), (2, 2001, 11000), (3, 2002, 500000), (4, 2003, 22000);
INSERT INTO reversal_demo (txn_id, approval_status) VALUES
  (2, 'approved'), (4, 'rejected');

-- Bản nháp SAI (không tương quan): preview trước khi xoá
SELECT COUNT(*) AS rows_to_delete
FROM txn_demo
WHERE EXISTS (SELECT 1 FROM reversal_demo WHERE approval_status = 'approved');

-- Bản đúng: subquery tương quan với dòng đang xét
SELECT COUNT(*) AS rows_to_delete
FROM txn_demo
WHERE EXISTS (SELECT 1 FROM reversal_demo AS r
              WHERE r.txn_id = txn_demo.txn_id
                AND r.approval_status = 'approved');
```

Kết quả hai câu preview:

```text
rows_to_delete
4

rows_to_delete
1
```

Bảng chỉ có 4 dòng: bản nháp sẽ xoá sạch bảng. Kỳ vọng là 1 (chỉ giao dịch 2 có yêu cầu đảo được duyệt), khớp với bản đúng. Chạy thật và đếm:

```sql
DELETE FROM txn_demo
WHERE EXISTS (SELECT 1 FROM reversal_demo AS r
              WHERE r.txn_id = txn_demo.txn_id
                AND r.approval_status = 'approved');
SELECT changes() AS deleted_rows;

-- RETURNING trên một dòng theo primary key: sửa phí bị tính sai
UPDATE txn_demo SET amount = 12000 WHERE txn_id = 1 RETURNING txn_id, amount;

SELECT txn_id, account_id, amount FROM txn_demo ORDER BY txn_id;
```

Kết quả:

```text
deleted_rows
1

txn_id | amount
1      | 12000

txn_id | account_id | amount
1      | 2001       | 12000
3      | 2002       | 500000
4      | 2003       | 22000
```

`RETURNING` ở đây chỉ trả một dòng nên thứ tự không thành vấn đề. Khi câu lệnh chạm nhiều dòng, thứ tự output của `RETURNING` là tùy ý; bảng cuối cùng được lấy bằng `SELECT ... ORDER BY`.

## Lỗi thường gặp

- **`UPDATE`/`DELETE` thiếu `WHERE`**, hoặc `WHERE` bị "nuốt" thành comment do ghép chuỗi (trường hợp 2 của đoạn Python). Phòng bằng preview count và placeholder.
- **Preview khác `WHERE` của lệnh thật.** Preview bằng `JOIN` đếm 4 trong khi `DELETE ... EXISTS` chỉ xoá 3, vì một giao dịch có hai yêu cầu đảo. Chép nguyên văn mệnh đề `WHERE`.
- **Preview ngoài transaction.** Giữa lúc đếm và lúc ghi, một writer khác có thể đổi dữ liệu; preview, lệnh ghi và `changes()` phải nằm trong cùng một transaction.
- **Xoá mà không giữ bản sao**, hoặc định dùng `DELETE ... RETURNING` để đổ vào bảng archive trong SQLite: không được. `INSERT ... SELECT` vào archive trước, trong cùng transaction.
- **Quên bảng con và trigger.** Khi `PRAGMA foreign_keys = ON`, `ON DELETE CASCADE` xoá cả dòng con, và `changes()` không đếm các dòng đó.
- **Coi "0 dòng bị ảnh hưởng" là thành công.** `WHERE` không khớp không phải lỗi; mã khách gõ nhầm chỉ lộ ra khi bạn so `changes()` với con số kỳ vọng.
- **`EXISTS` không tương quan** trong `DELETE`: đúng với mọi dòng, xoá sạch bảng.
- **`UPDATE ... FROM` với lookup trùng khoá**: kết quả tùy ý, không lỗi. Kiểm tra `GROUP BY ... HAVING COUNT(*) > 1` trước, hoặc đếm số khớp trên từng dòng đích.
- **Correlated subquery trong `SET` thiếu `EXISTS`**: dòng không có lookup nhận `NULL` (hoặc câu lệnh vỡ với `NOT NULL constraint failed`).
- **`INSERT OR REPLACE` thay cho upsert**: cột không liệt kê bị reset về `DEFAULT`/`NULL`, delete trigger có thể không chạy, `changes()` không cho thấy dòng đã bị xoá.
- **`INSERT ... SELECT` tin vào tên cột**: cột ghép theo vị trí. Luôn viết column list và giữ đúng thứ tự trong `SELECT`.
- **Upsert từ `INSERT ... SELECT` thiếu `WHERE`**: parser có thể hiểu `ON` là của join. Thêm `WHERE true`.
- **Tin vào thứ tự của `RETURNING`** hoặc định dùng nó làm subquery trong SQLite: không được.

## Tự kiểm tra

Dự đoán kết quả của từng khối trước khi chạy. Đáp án ở cuối mục.

**Câu 1.**

```sql
DROP TABLE IF EXISTS t_acc;
CREATE TABLE t_acc (account_id INTEGER PRIMARY KEY, closed_on TEXT);
INSERT INTO t_acc (account_id, closed_on) VALUES (1, NULL), (2, NULL);
UPDATE t_acc SET closed_on = '2026-11-25' WHERE account_id = 9999;
SELECT changes() AS changed_rows, COUNT(*) AS still_open FROM t_acc WHERE closed_on IS NULL;
```

**Câu 2.**

```sql
DROP TABLE IF EXISTS t_note;
CREATE TABLE t_note (id INTEGER PRIMARY KEY, note TEXT NOT NULL DEFAULT 'n/a', v INTEGER);
INSERT INTO t_note (id, note, v) VALUES (1, 'keep me', 10);
INSERT OR REPLACE INTO t_note (id, v) VALUES (1, 20);
SELECT id, note, v FROM t_note;
```

**Câu 3.**

```sql
DROP TABLE IF EXISTS t_txn;
CREATE TABLE t_txn (txn_id INTEGER PRIMARY KEY, status TEXT);
INSERT INTO t_txn (txn_id, status) VALUES (1, 'posted'), (2, 'reversed'), (3, NULL);
DELETE FROM t_txn WHERE status <> 'posted';
SELECT txn_id, status FROM t_txn ORDER BY txn_id;
```

**Câu 4.**

```sql
DROP TABLE IF EXISTS t_fx;
CREATE TABLE t_fx (currency TEXT PRIMARY KEY, rate_vnd INTEGER NOT NULL);
INSERT INTO t_fx (currency, rate_vnd) VALUES ('USD', 25300);
INSERT INTO t_fx (currency, rate_vnd) VALUES ('USD', 25400), ('EUR', 27100)
ON CONFLICT (currency) DO NOTHING;
SELECT changes() AS inserted, (SELECT rate_vnd FROM t_fx WHERE currency = 'USD') AS usd_rate;
```

**Câu 5 (không cần chạy).** Trong ví dụ archive-rồi-xoá ở mục 4, giả sử ticket là xoá giao dịch 2 (có một dòng trong `txn_notes`) và connection đã bật `PRAGMA foreign_keys = ON`. `SELECT changes()` ngay sau câu `DELETE FROM txn_live WHERE txn_id IN (2);` trả về bao nhiêu, và `txn_notes` còn mấy dòng?

**Đáp án.**

1. `0 | 2`. `WHERE` không khớp dòng nào: không lỗi, 0 dòng bị sửa, cả hai tài khoản vẫn mở.
2. `1 | n/a | 20`. `REPLACE` xoá dòng cũ, dòng mới không liệt kê `note` nên nhận `DEFAULT 'n/a'`; `'keep me'` mất.
3. Hai dòng: `1 | posted` và `3 | NULL`. Với dòng 3, `NULL <> 'posted'` là `NULL`, không phải true, nên dòng được giữ lại.
4. `1 | 25300`. Dòng USD xung đột nên bị bỏ qua, chỉ EUR được chèn; tỷ giá USD giữ nguyên.
5. `changes()` là 1 và `txn_notes` còn 0 dòng. Cascade xoá dòng con, nhưng `changes()` chỉ đếm dòng do chính câu `DELETE` xoá, không đếm dòng do foreign key action. Đó là lý do checklist đếm dòng con riêng trước khi xoá.

## Lab

- Bài tập: [lab/exercise.sql](lab/exercise.sql). Toàn bộ file là script dựng dữ liệu (chỉ có DDL và `INSERT`). Mỗi bài là một script ngắn kết thúc bằng một câu `SELECT`; chỉ kết quả của câu `SELECT` cuối được chấm, trên một bản dữ liệu mới cho mỗi bài.
- Lời giải: [lab/solution.sql](lab/solution.sql), có số dòng và giá trị mong đợi phía trên từng bài, kèm giải thích vì sao câu viết ngây thơ sai.
- Chạy cục bộ: `sqlite3 lab06.db < lab/exercise.sql` rồi mở `sqlite3 lab06.db` (cần SQLite 3.33.0 trở lên cho `UPDATE ... FROM`), hoặc dùng web lab.

Làm quiz:

```bash
python scripts/quiz.py 40-courses/sql-fundamentals/06-safe-dml/quiz.yml
```

## Tóm tắt

- Luôn viết column list trong `INSERT`; `INSERT ... SELECT` ghép cột theo vị trí, không theo tên.
- `INSERT OR REPLACE` xoá dòng cũ rồi chèn dòng mới, nên cột không liệt kê mất giá trị cũ; muốn "cập nhật nếu đã có" thì dùng upsert `ON CONFLICT (khoá) DO UPDATE SET col = excluded.col`, và thêm `WHERE true` khi nguồn là `INSERT ... SELECT`.
- `UPDATE`/`DELETE` không có `WHERE` chạm mọi dòng; `WHERE` không khớp không phải lỗi. Mở transaction, preview bằng đúng mệnh đề `WHERE`, sửa theo primary key, đối chiếu `changes()` (hoặc `cursor.rowcount`) với con số kỳ vọng rồi mới `COMMIT`; với `DELETE`, sao các dòng vào archive bằng `INSERT ... SELECT` trước và kiểm tra foreign key `CASCADE` cùng trigger, vì `changes()` không đếm các dòng đó.
- `UPDATE ... FROM` chọn tùy ý khi một dòng đích khớp nhiều dòng lookup: kiểm tra uniqueness theo khoá join trước, rút lookup về một dòng mỗi khoá, hoặc dùng correlated subquery kèm `EXISTS`.
- `DELETE ... WHERE EXISTS` phải tương quan với dòng đang xét; `RETURNING` (3.35.0+) có thứ tự tùy ý và không làm subquery hay nguồn cho bảng khác được trong SQLite.
- Trong Python, giá trị luôn đi qua placeholder `?` / `:name` và `executemany`; f-string làm vỡ câu lệnh khi tên có dấu nháy đơn và mở đường cho SQL injection.

## Tự đúc kết vào hub note

Mở [hub note SQL Fundamentals](../../../10-knowledge/data-engineering/sql-fundamentals.md), mục `### 6. DML an toàn: INSERT, UPDATE, DELETE`. Sau bài này bạn đã có đủ nguyên liệu để tự trả lời, **bằng lời của bạn**, ba câu hỏi (hub note dùng tên cột `product_code` và `customer_name`, cùng ý với `product` và `full_name` ở đây):

- Vì sao `UPDATE ... FROM rate_lookup` cho kết quả không xác định khi lookup có hai dòng cùng khoá, kèm truy vấn kiểm tra bạn sẽ chạy trước.
- Vì sao phải dùng placeholder thay vì f-string, và điều gì hỏng khi tên khách chứa dấu nháy đơn.
- (L5) Pre-flight checklist cho một lệnh `DELETE` thủ công trên bảng `transactions` của production, với lý do của từng bước, đủ rõ để giải thích cho một junior. Các thành phần ở mục 4 là nguyên liệu; thứ tự, cách diễn đạt và ví dụ minh hoạ là của bạn.

Bài này không viết sẵn các câu trả lời đó cho bạn. Hãy tự viết, rồi tick checkbox.
