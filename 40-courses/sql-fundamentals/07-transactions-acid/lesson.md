---
title: "Transaction và ACID: BEGIN, COMMIT, ROLLBACK, SAVEPOINT trên SQLite và Python sqlite3"
type: lesson
domain: data-engineering
tags: [sql, sqlite, postgresql, transactions, acid, savepoint, autocommit, python-sqlite3, statement-atomicity, deferred-foreign-keys, autoincrement, concurrency, isolation-levels, serialization-failure]
status: growing
confidence: high
lang: vi
created: 2026-11-25
updated: 2026-11-25
sources:
  - "SQLite - Transaction (2 Transactions do not nest, 2.2 DEFERRED/IMMEDIATE/EXCLUSIVE, 2.3 implicit transactions and COMMIT with SQLITE_BUSY, 3 Response To Errors Within A Transaction): https://www.sqlite.org/lang_transaction.html"
  - "SQLite - SAVEPOINT (outermost SAVEPOINT behaves like BEGIN DEFERRED, ROLLBACK TO keeps the savepoint and the transaction, RELEASE of outermost savepoint equals COMMIT, inner RELEASE writes nothing to disk): https://www.sqlite.org/lang_savepoint.html"
  - "SQLite - Autoincrement (only committed ROWIDs are considered, rolled-back ROWIDs can be reused, sqlite_sequence created when an AUTOINCREMENT table is created, failed inserts may leave gaps, usual algorithm max rowid + 1): https://www.sqlite.org/autoinc.html"
  - "SQLite - Foreign Key Support, 2 Enabling Foreign Key Support (PRAGMA foreign_keys no-op inside a transaction) and 4.2 Deferred Foreign Key Constraints (an immediate FK violation reverts the effects of the statement; deferred FKs checked at COMMIT, COMMIT fails and transaction stays open, implicit transactions behave as immediate): https://www.sqlite.org/foreignkeys.html"
  - "SQLite - Atomic Commit In SQLite (all or nothing, survives crash and power failure, rollback journal, hot journal): https://www.sqlite.org/atomiccommit.html"
  - "SQLite - The ON CONFLICT Clause (clause allowed on UNIQUE, NOT NULL, PRIMARY KEY only, not on CHECK and FOREIGN KEY; ABORT is the default: backs out the current statement, prior statements preserved, transaction remains active; foreign key violation causes ABORT): https://www.sqlite.org/lang_conflict.html"
  - "SQLite - PRAGMA synchronous (FULL is the default for a rollback journal and might not be durable across power loss depending on filesystem, EXTRA for durability; WAL with NORMAL loses durability on power loss or system crash; OFF may corrupt on OS crash; durable across application crashes regardless): https://www.sqlite.org/pragma.html#pragma_synchronous"
  - "SQLite - Isolation In SQLite (serializable between connections, snapshot isolation in WAL mode, no isolation within one connection): https://www.sqlite.org/isolation.html"
  - "Python sqlite3 documentation - Connection.autocommit (3.12+, LEGACY_TRANSACTION_CONTROL default), Connection.isolation_level, Connection.close, Connection.in_transaction, connect timeout default 5.0, How to use the connection context manager, Transaction control via the autocommit attribute and via the isolation_level attribute, executescript implicit commit: https://docs.python.org/3/library/sqlite3.html"
  - "PostgreSQL 19 - 3.4 Transactions (all-or-nothing transfer, every statement runs in a transaction, transaction block, aborted state after an error, SAVEPOINT and ROLLBACK TO): https://www.postgresql.org/docs/current/tutorial-transactions.html"
  - "PostgreSQL 19 - 13.2 Transaction Isolation (Table 13.1, Read Committed default, Read Uncommitted behaves like Read Committed, serialization failure SQLSTATE 40001, retry the whole transaction): https://www.postgresql.org/docs/current/transaction-iso.html"
  - "PostgreSQL 19 - 8.1.4 Serial Types (sequence values are used up even when the inserting transaction rolls back, gaps): https://www.postgresql.org/docs/current/datatype-numeric.html"
related:
  - ../../../10-knowledge/data-engineering/sql-fundamentals.md
---
## Mục tiêu bài học

Sau bài học này, bạn có thể:

- Giải thích transaction và bốn tính chất ACID ở mức cơ bản, dùng `BEGIN`, `COMMIT`, `ROLLBACK`, và nói được vì sao SQLite luôn chạy mỗi lệnh trong một implicit transaction (chế độ autocommit) và vì sao `BEGIN` không lồng nhau được.
- Dùng `SAVEPOINT`, `RELEASE` và `ROLLBACK TO` để hoàn tác một phần công việc mà vẫn giữ nguyên transaction.
- Tìm và sửa lỗi kinh điển "script Python `sqlite3` không bao giờ commit", và chọn đúng giữa `Connection.autocommit` (Python 3.12+), `isolation_level` kiểu cũ, `commit()` và context manager `with con:`.
- Dùng ví dụ chuyển tiền có `CHECK (balance >= 0)` để phân biệt statement-level atomicity với transaction-level atomicity, và biết deferred foreign key chỉ được kiểm tra lúc `COMMIT`.
- Dự đoán id do `AUTOINCREMENT` cấp sau một `ROLLBACK`, so sánh với sequence của PostgreSQL (có khoảng trống), đọc được bảng isolation level của PostgreSQL và giải thích vì sao lỗi `40001` phải retry cả transaction.

## Lý thuyết

### 1. Transaction và ACID ở mức cơ bản

Transaction là một nhóm thao tác mà database cam kết xử lý như một đơn vị "tất cả hoặc không có gì". Tài liệu PostgreSQL (3.4 Transactions) dùng đúng ví dụ chuyển tiền: nếu có sự cố giữa chừng thì không bước nào đã chạy được phép có hiệu lực, và từ góc nhìn của các transaction khác, một transaction hoặc xảy ra trọn vẹn hoặc không xảy ra.

| Tính chất | Ý nghĩa | Trên SQLite dựa vào |
|---|---|---|
| Atomicity | Mọi thay đổi trong transaction cùng có hiệu lực hoặc cùng bị huỷ | Rollback journal (hoặc WAL). Theo "Atomic Commit In SQLite", transaction vẫn atomic kể cả khi hệ điều hành crash hoặc mất điện: journal chứa đủ thông tin để khôi phục file về trạng thái cũ ("hot journal" được rollback ở lần mở sau) |
| Consistency | Transaction đưa dữ liệu từ một trạng thái hợp lệ sang một trạng thái hợp lệ khác | Chỉ các constraint **đã khai báo**: `NOT NULL`, `UNIQUE`, `CHECK`, foreign key (khi bật `PRAGMA foreign_keys`). Bất biến nghiệp vụ như "chuyển tiền nội bộ không làm đổi tổng số dư" là việc của ứng dụng |
| Isolation | Các transaction chạy đồng thời không nhìn thấy trạng thái dở dang của nhau | Giữa các connection khác nhau, SQLite cho isolation "serializable"; ở WAL mode là "snapshot isolation". Trong **cùng một** connection thì không có isolation: `SELECT` thấy cả thay đổi chưa commit (Isolation In SQLite) |
| Durability | Đã báo `COMMIT` thành công thì thay đổi còn nguyên sau crash | Với cấu hình mặc định (rollback journal, `PRAGMA synchronous = FULL`), SQLite sync nội dung xuống đĩa trước khi đi tiếp, nên crash hệ điều hành hay mất điện không làm hỏng database. Mức durability phụ thuộc `synchronous` và journal mode: xem ghi chú dưới bảng |

Ghi chú về Durability (theo tài liệu `PRAGMA synchronous`): `synchronous` thấp hơn đánh đổi durability lấy tốc độ.

- `FULL` là mặc định khi dùng rollback journal. Tài liệu ghi rõ FULL với rollback journal "không nhất thiết durable khi mất điện", tuỳ filesystem; cần durability chắc chắn thì đặt `EXTRA`.
- Ở WAL mode với `synchronous = NORMAL`, database vẫn nhất quán nhưng mất durability: một transaction đã commit có thể bị rollback sau khi mất điện hoặc system crash.
- `synchronous = OFF` trao dữ liệu cho hệ điều hành rồi đi tiếp ngay; nếu hệ điều hành crash hoặc mất điện trước khi dữ liệu xuống đĩa, database có thể bị hỏng.
- Nếu chỉ ứng dụng crash (hệ điều hành vẫn chạy), transaction đã commit không bị mất, với mọi `synchronous` và mọi journal mode.

PostgreSQL phát biểu cùng nguyên tắc (3.4 Transactions: thay đổi được ghi xuống bộ nhớ bền trước khi transaction được báo là hoàn tất) và cũng có tham số cấu hình đánh đổi tương tự (`synchronous_commit`, `fsync`).

Bẫy hay gặp ở chữ C: database không biết "tổng tiền phải bảo toàn" nếu bạn không viết logic đó. Constraint chỉ chặn từng dòng xấu; transaction mới là thứ giữ cho **nhóm** lệnh không bị cắt đôi.

### 2. Autocommit, BEGIN, COMMIT, ROLLBACK

Theo tài liệu SQLite "Transaction":

- Không có lệnh đọc hay ghi nào chạy ngoài transaction. Nếu bạn không viết `BEGIN`, SQLite tự mở một **implicit transaction** cho lệnh đó và tự commit khi lệnh đang chạy cuối cùng kết thúc. Đây là chế độ **autocommit**. PostgreSQL cũng vậy: mỗi lệnh không nằm trong `BEGIN` được bọc bởi một `BEGIN` và (nếu thành công) `COMMIT` ngầm.
- `BEGIN [DEFERRED | IMMEDIATE | EXCLUSIVE] [TRANSACTION]` tắt autocommit cho đến khi gặp `COMMIT` (bí danh `END`) hoặc `ROLLBACK`.
- Transaction tạo bằng `BEGIN ... COMMIT` **không lồng nhau**: `BEGIN` khi đang có transaction (dù mở bằng `BEGIN` hay `SAVEPOINT`) sẽ lỗi `cannot start a transaction within a transaction`. Muốn "lồng" thì dùng `SAVEPOINT`.
- `COMMIT` khi không có transaction nào lỗi `cannot commit - no transaction is active`; `ROLLBACK` tương ứng lỗi `cannot rollback - no transaction is active`.

```sql
CREATE TABLE accounts (account_id INTEGER PRIMARY KEY, balance INTEGER NOT NULL);
INSERT INTO accounts VALUES (1, 500000);

BEGIN;
UPDATE accounts SET balance = balance - 100000 WHERE account_id = 1;
SELECT balance FROM accounts WHERE account_id = 1;
ROLLBACK;
SELECT balance FROM accounts WHERE account_id = 1;
```

Kết quả hai câu `SELECT`:

```text
400000
500000
```

Câu thứ nhất thấy `400000` dù chưa commit, vì nó chạy trên **cùng connection** với lệnh `UPDATE`. Một connection khác lúc đó vẫn thấy `500000` (mục 5).

### 3. Statement-level atomicity khác transaction-level atomicity

Đây là điểm hay bị hiểu sai nhất. Khi một lệnh vi phạm `CHECK`, `NOT NULL`, `UNIQUE` hoặc `PRIMARY KEY` và không có thuật toán xung đột nào được chỉ định (`INSERT OR ...`, `UPDATE OR ...`, hoặc `ON CONFLICT` trong `CREATE TABLE`), SQLite dùng thuật toán mặc định là `ABORT`. Theo "The ON CONFLICT Clause": `ABORT` dừng lệnh hiện tại với lỗi `SQLITE_CONSTRAINT` và **hoàn tác mọi thay đổi của chính lệnh đó**, nhưng **thay đổi của các lệnh trước trong cùng transaction được giữ lại và transaction vẫn mở**.

Foreign key không thuộc phạm vi của mệnh đề `ON CONFLICT` (trang đó ghi rõ mệnh đề này không được dùng trên foreign key constraint). Tuy vậy kết quả giống nhau: theo "Foreign Key Support" mục 4.2, khi một lệnh làm một immediate foreign key bị vi phạm lúc lệnh kết thúc, lệnh đó báo lỗi và **hiệu ứng của chính lệnh đó bị hoàn tác**.

Hệ quả thứ nhất: một lệnh nhiều dòng là atomic ở mức lệnh. Dự đoán, chạy, rồi đọc lỗi:

```sql
CREATE TABLE accounts (
  account_id INTEGER PRIMARY KEY,
  balance    INTEGER NOT NULL CONSTRAINT balance_non_negative CHECK (balance >= 0)
);
INSERT INTO accounts VALUES (1, 2500000), (2, 150000), (3, 5000);

UPDATE accounts SET balance = balance - 11000;   -- lỗi ở dòng account_id = 3
SELECT account_id, balance FROM accounts ORDER BY account_id;
```

Lệnh `UPDATE` báo `CHECK constraint failed: balance_non_negative` (sqlite3 shell hoặc web lab có thể thêm tiền tố như số dòng hay mã lỗi; phần thông điệp là chuỗi này). `SELECT` sau đó trả về số dư **không đổi** ở cả ba dòng, kể cả hai dòng đã được trừ trước khi gặp dòng 3:

```text
1|2500000
2|150000
3|5000
```

Hệ quả thứ hai, nguy hiểm hơn: trong một transaction nhiều lệnh, lệnh lỗi **không** kéo theo các lệnh trước nó. Nếu ứng dụng bắt lỗi rồi vẫn `COMMIT`, phần đã chạy được lưu bền. Muốn "tất cả hoặc không có gì" thì **ứng dụng phải tự `ROLLBACK`** khi có lỗi. Ví dụ 2 chạy đủ ba kịch bản của bài toán chuyển tiền.

Hai chú thích từ tài liệu SQLite "Transaction", mục 3:

- Một số lỗi khác (`SQLITE_FULL`, `SQLITE_IOERR`, `SQLITE_INTERRUPT`, `SQLITE_NOMEM`) có thể khiến SQLite tự rollback **cả** transaction, tuỳ thời điểm lỗi. Tài liệu khuyên ứng dụng luôn chủ động `ROLLBACK` khi gặp lỗi để trạng thái luôn như nhau; nếu transaction đã bị rollback sẵn thì `ROLLBACK` báo lỗi nhưng không gây hại.
- PostgreSQL khác hẳn (chỉ đọc tài liệu, không chạy trong lab): theo 3.4 Transactions, khi có lỗi trong một transaction block, transaction chuyển sang trạng thái **aborted**; mọi lệnh trừ `COMMIT` và `ROLLBACK` đều bị từ chối, và **cả hai** lệnh này đều rollback rồi đóng transaction. Muốn cứu phần việc trước lỗi thì chỉ có `ROLLBACK TO` một savepoint.

![How a failed debit changes the outcome of a transfer](../../../assets/sql-fundamentals-07-transfer-outcomes.png)
<!-- alt: Transfer outcomes with and without a transaction. A transfer of 300000 credits account B first, then the debit of account A fails its CHECK constraint. In autocommit mode the credit is already committed. Inside BEGIN, SQLite undoes only the failed statement, so committing anyway keeps the half transfer. Only an application ROLLBACK returns both accounts to their starting balances. -->

### 4. SAVEPOINT, RELEASE và ROLLBACK TO

Theo tài liệu SQLite "SAVEPOINT":

- `SAVEPOINT name` đánh dấu một điểm trên "transaction stack". Nếu đó là savepoint ngoài cùng và không nằm trong `BEGIN ... COMMIT`, nó hoạt động như `BEGIN DEFERRED TRANSACTION`.
- `ROLLBACK TO name` hoàn tác mọi thay đổi sau savepoint đó, **không** huỷ transaction, và savepoint đó **vẫn còn** trên stack (có thể `ROLLBACK TO` nhiều lần). Các savepoint tạo sau nó bị huỷ.
- `RELEASE name` gỡ savepoint đó và mọi savepoint mới hơn khỏi stack. `RELEASE` một savepoint bên trong không ghi gì xuống đĩa; nội dung chỉ được commit khi transaction ngoài cùng commit. Nếu `RELEASE` làm stack rỗng (savepoint ngoài cùng, không có `BEGIN`), nó tương đương `COMMIT`.
- `COMMIT` và `ROLLBACK` (không có `TO`) tác động lên cả transaction, kể cả khi transaction được mở bằng `SAVEPOINT`.
- Tên savepoint không cần duy nhất; `RELEASE` hoặc `ROLLBACK TO` một tên không có trên stack sẽ báo lỗi và không đổi gì.

PostgreSQL có cùng ba lệnh với cùng ý nghĩa (ví dụ "Wally" trong 3.4 Transactions).

![Transaction lifecycle in SQLite](../../../assets/sql-fundamentals-07-transaction-lifecycle.png)
<!-- alt: Transaction lifecycle in SQLite. In autocommit mode every statement is its own transaction. BEGIN or an outermost SAVEPOINT opens an explicit transaction. A statement that fails a constraint is undone alone and the transaction stays open. ROLLBACK TO a savepoint undoes the work after it and keeps both the savepoint and the transaction. COMMIT checks deferred foreign keys; if they are violated the COMMIT fails and the transaction stays open. ROLLBACK undoes everything. -->

### 5. DEFERRED, IMMEDIATE, EXCLUSIVE: một writer, nhiều reader

Theo tài liệu SQLite "Transaction", mục 2.2:

- `DEFERRED` là **mặc định**. `BEGIN DEFERRED` chỉ bật một cờ tắt autocommit; transaction thật chỉ bắt đầu khi database được truy cập lần đầu. Lệnh đầu tiên là `SELECT` thì mở read transaction; lệnh ghi sau đó sẽ nâng lên write transaction nếu được, nếu không thì trả về `SQLITE_BUSY`.
- `IMMEDIATE` mở write transaction ngay lập tức. `BEGIN IMMEDIATE` có thể trả về `SQLITE_BUSY` nếu một connection khác đang có write transaction.
- `EXCLUSIVE` giống `IMMEDIATE`; ở WAL mode hai loại là một. Ở các journal mode khác, `EXCLUSIVE` còn chặn connection khác **đọc** trong suốt transaction.
- `COMMIT` cũng có thể gặp `SQLITE_BUSY` nếu connection khác đang đọc; khi đó transaction vẫn mở và có thể thử `COMMIT` lại.

Tóm lại SQLite cho **một writer tại một thời điểm**, nhiều reader. Trong Python, `SQLITE_BUSY` hiện ra thành `sqlite3.OperationalError: database is locked` sau khi hết `timeout` của `connect()` (mặc định 5 giây). Đoạn sau dùng hai connection trên một file tạm, journal mode mặc định (rollback journal) và `timeout=0` để lỗi hiện ngay:

```python
import os
import sqlite3
import tempfile

path = os.path.join(tempfile.mkdtemp(), "bank.db")
setup = sqlite3.connect(path, autocommit=True)
setup.execute("CREATE TABLE accounts (account_id INTEGER PRIMARY KEY, balance INTEGER NOT NULL)")
setup.execute("INSERT INTO accounts VALUES (1, 500000)")
setup.close()

writer = sqlite3.connect(path, autocommit=True, timeout=0)
other = sqlite3.connect(path, autocommit=True, timeout=0)

def read(con):
    return con.execute("SELECT balance FROM accounts WHERE account_id = 1").fetchall()[0][0]

writer.execute("BEGIN IMMEDIATE")
writer.execute("UPDATE accounts SET balance = balance - 100000 WHERE account_id = 1")
print("other reads while writer is open:", read(other))
try:
    other.execute("BEGIN IMMEDIATE")
except sqlite3.OperationalError as e:
    print("other tries to write:", e)
writer.execute("COMMIT")
print("other reads after COMMIT:", read(other))
writer.close()
other.close()
```

```text
other reads while writer is open: 500000
other tries to write: database is locked
other reads after COMMIT: 400000
```

Connection `other` vẫn đọc được, nhưng chỉ thấy giá trị đã commit (không có dirty read); nó không thể bắt đầu ghi khi `writer` chưa xong. Quy tắc thực hành: với transaction "đọc rồi mới ghi" (đọc số dư rồi trừ tiền), dùng `BEGIN IMMEDIATE` để giành quyền ghi ngay từ đầu, thay vì `DEFERRED` rồi bị `SQLITE_BUSY` ở giữa chừng.

### 6. Điều khiển transaction trong Python sqlite3

Module `sqlite3` có hai cơ chế (Python docs, "Transaction control"). Python 3.12 thêm thuộc tính `autocommit`; giá trị mặc định hiện tại là `LEGACY_TRANSACTION_CONTROL`, nghĩa là hành vi do `isolation_level` quyết định. Tài liệu ghi rõ mặc định sẽ chuyển sang `False` trong một bản Python tương lai.

| Cấu hình | Ai mở transaction | `commit()` / `rollback()` | `close()` khi còn thay đổi chưa commit |
|---|---|---|---|
| Mặc định: `autocommit=LEGACY_TRANSACTION_CONTROL`, `isolation_level=""` (tức `"DEFERRED"`) | Module **ngầm** chạy `BEGIN` trước `INSERT`, `UPDATE`, `DELETE`, `REPLACE` nếu chưa có transaction. Lệnh khác (kể cả DDL, từ Python 3.6) không mở transaction | Có tác dụng | Không tự commit: thay đổi mất |
| Legacy với `isolation_level=None` | Không mở ngầm; bạn tự viết `BEGIN` / `COMMIT` | Chỉ có tác dụng nếu có transaction đang mở | Không tự commit |
| `autocommit=True` (3.12+) | Không mở ngầm, SQLite ở autocommit; bạn tự viết `BEGIN` / `COMMIT` | **Không có tác dụng** | Không tự commit |
| `autocommit=False` (3.12+, được khuyến nghị) | Luôn có một transaction mở (`BEGIN DEFERRED`) ngay từ `connect()`, và mở cái mới ngay sau `commit()` / `rollback()` | Cách duy nhất để kết thúc transaction | Rollback ngầm |

Thêm ba quy tắc từ tài liệu:

- Context manager `with con:` commit nếu khối lệnh kết thúc không có exception, rollback nếu có exception hoặc commit thất bại (exception vẫn được ném ra). Nếu không có transaction nào đang mở, hoặc `autocommit=True`, nó **không làm gì**. Nó **không đóng** connection: `with sqlite3.connect(path) as con:` không thay được `con.close()` (dùng `contextlib.closing()` nếu cần).
- `in_transaction` cho biết SQLite có đang ở trong transaction hay không (đây là autocommit mức thấp của SQLite, khác thuộc tính `autocommit` theo PEP 249 của module).
- Ở chế độ legacy, `executescript()` tự commit transaction đang treo trước khi chạy script.

```python
import sqlite3

for mode in (True, False):
    con = sqlite3.connect(":memory:", autocommit=mode)
    con.execute("CREATE TABLE t (x INTEGER)")
    con.execute("INSERT INTO t VALUES (1)")
    print(f"autocommit={mode}: in_transaction={con.in_transaction}")
    con.close()
```

```text
autocommit=True: in_transaction=False
autocommit=False: in_transaction=True
```

### 7. Deferred foreign key: kiểm tra lúc COMMIT

Theo "Foreign Key Support", mục 4.2: foreign key mặc định là **immediate** (kiểm tra ngay sau mỗi lệnh). Khai báo `DEFERRABLE INITIALLY DEFERRED` thì chỉ kiểm tra khi transaction `COMMIT`; trong lúc transaction còn mở, dữ liệu được phép vi phạm tạm thời. Nếu đến `COMMIT` vẫn còn vi phạm, `COMMIT` thất bại và **transaction vẫn mở**. Ở implicit transaction (không có `BEGIN`), deferred hoạt động y như immediate. Nhắc lại từ bài 03: `PRAGMA foreign_keys = ON` phải chạy trên mỗi connection, và đặt nó **bên trong** transaction thì không có tác dụng, cũng không báo lỗi.

```python
import sqlite3

con = sqlite3.connect(":memory:", autocommit=True)
con.execute("PRAGMA foreign_keys = ON")
con.execute("CREATE TABLE customers (customer_id INTEGER PRIMARY KEY, full_name TEXT NOT NULL)")
con.execute("""CREATE TABLE accounts (
  account_id  INTEGER PRIMARY KEY,
  customer_id INTEGER NOT NULL REFERENCES customers (customer_id) DEFERRABLE INITIALLY DEFERRED
)""")

con.execute("BEGIN")
con.execute("INSERT INTO accounts VALUES (10, 107)")   # parent 107 chua ton tai
print("insert child first: ok")
try:
    con.execute("COMMIT")
except sqlite3.IntegrityError as e:
    print("COMMIT:", e, "| in_transaction:", con.in_transaction)
con.execute("INSERT INTO customers VALUES (107, 'Dang Hai Yen')")
con.execute("COMMIT")
print(con.execute("SELECT a.account_id, c.customer_id FROM accounts AS a JOIN customers AS c USING (customer_id)").fetchall())
```

```text
insert child first: ok
COMMIT: FOREIGN KEY constraint failed | in_transaction: True
[(10, 107)]
```

Dùng khi thứ tự ghi không trùng thứ tự cha trước con (ví dụ nạp dữ liệu từ hai message queue), nhưng nhớ rằng nó chỉ có ý nghĩa khi có `BEGIN` bao quanh.

### 8. Id AUTOINCREMENT sau ROLLBACK, và sequence của PostgreSQL

Theo "Autoincrement" của SQLite:

- Với `INTEGER PRIMARY KEY AUTOINCREMENT`, rowid mới luôn lớn hơn rowid lớn nhất **từng tồn tại** trong bảng; giá trị đó được lưu trong bảng nội bộ `sqlite_sequence` (cột `name`, `seq`). Bảng `sqlite_sequence` chỉ được tạo khi database có ít nhất một bảng dùng `AUTOINCREMENT`.
- **Chỉ các rowid từ transaction đã commit mới được tính. Rowid bị rollback bị bỏ qua và có thể được cấp lại.**
- Insert thất bại (ví dụ vi phạm unique) có thể để lại khoảng trống: `AUTOINCREMENT` chỉ cam kết id tăng dần, không cam kết liên tiếp.
- Không có `AUTOINCREMENT`, thuật toán thông thường là "rowid lớn nhất hiện có + 1", nên id của dòng bị xoá ở cuối bảng có thể được dùng lại.

PostgreSQL (`serial` hoặc `GENERATED ... AS IDENTITY`, cả hai dựa trên sequence): theo 8.1.4 Serial Types, giá trị lấy từ sequence đã bị "dùng hết" kể cả khi dòng không bao giờ được insert thành công, ví dụ khi transaction insert bị rollback. Vì vậy id có khoảng trống ngay cả khi không ai xoá dòng nào. Ví dụ 3 chạy trường hợp SQLite và đặt cạnh trường hợp PostgreSQL.

Bài học rút ra: id chỉ là định danh. Không dùng `MAX(id) + 1` để tự cấp id, và không coi "id bị nhảy" là dấu hiệu mất dữ liệu.

### 9. Isolation level của PostgreSQL (chỉ đọc tài liệu, không chạy trong lab)

Lab chạy trên SQLite, nơi các connection khác nhau luôn được cách ly ở mức serializable. PostgreSQL cho chọn mức isolation (`BEGIN ISOLATION LEVEL SERIALIZABLE;`). Các hiện tượng theo 13.2 Transaction Isolation:

- **Dirty read**: đọc dữ liệu do một transaction khác ghi mà chưa commit.
- **Nonrepeatable read**: đọc lại một dòng đã đọc và thấy nó đã bị transaction khác (đã commit) sửa.
- **Phantom read**: chạy lại một truy vấn có điều kiện và thấy tập dòng thoả điều kiện đã thay đổi do transaction khác vừa commit.
- **Serialization anomaly**: kết quả commit của một nhóm transaction không khớp với bất kỳ thứ tự chạy lần lượt nào của chúng.

| Isolation level | Dirty read | Nonrepeatable read | Phantom read | Serialization anomaly |
|---|---|---|---|---|
| Read uncommitted | Chuẩn cho phép, PostgreSQL không có | Có thể | Có thể | Có thể |
| Read committed (mặc định) | Không | Có thể | Có thể | Có thể |
| Repeatable read | Không | Không | Chuẩn cho phép, PostgreSQL không có | Có thể |
| Serializable | Không | Không | Không | Không |

PostgreSQL chỉ cài ba mức thật; Read Uncommitted chạy như Read Committed. Ở Repeatable Read và Serializable, transaction có thể bị huỷ với `ERROR: could not serialize access due to concurrent update` hoặc `ERROR: could not serialize access due to read/write dependencies among transactions`, luôn kèm SQLSTATE `40001`. Tài liệu yêu cầu ứng dụng huỷ transaction hiện tại và **retry toàn bộ transaction từ đầu**, không retry riêng lệnh lỗi. Muốn retry an toàn thì cả transaction phải idempotent: xem lại hub note [Idempotent data pipeline](../../../10-knowledge/data-engineering/idempotent-data-pipeline.md).

## Ví dụ

### Ví dụ 1 (Debug): script Python không bao giờ commit

Một script chạy `UPDATE` rồi thoát. Mở lại file `.db` thì số dư không đổi:

```python
import os
import sqlite3
import tempfile

path = os.path.join(tempfile.mkdtemp(), "bank.db")
setup = sqlite3.connect(path)
setup.execute("CREATE TABLE accounts (account_id INTEGER PRIMARY KEY, balance INTEGER NOT NULL)")
setup.execute("INSERT INTO accounts VALUES (1, 500000), (2, 200000)")
setup.commit()
setup.close()

# Script loi: UPDATE roi dong ket noi, khong commit
con = sqlite3.connect(path)
con.execute("UPDATE accounts SET balance = balance - 100000 WHERE account_id = 1")
print("legacy mode:", con.autocommit == sqlite3.LEGACY_TRANSACTION_CONTROL, "| in_transaction:", con.in_transaction)
con.close()

check = sqlite3.connect(path)
print("after buggy script:", check.execute("SELECT balance FROM accounts WHERE account_id = 1").fetchone()[0])
check.close()

# Cach sua: with con: commit khi khoi lenh ket thuc khong co exception
con = sqlite3.connect(path)
with con:
    con.execute("UPDATE accounts SET balance = balance - 100000 WHERE account_id = 1")
print("in_transaction after with:", con.in_transaction)
con.close()

check = sqlite3.connect(path)
print("after fixed script:", check.execute("SELECT balance FROM accounts WHERE account_id = 1").fetchone()[0])
check.close()
```

```text
legacy mode: True | in_transaction: True
after buggy script: 500000
in_transaction after with: False
after fixed script: 400000
```

Đọc kết quả: ở chế độ mặc định, module đã ngầm mở transaction trước `UPDATE` (`in_transaction: True`), và `close()` không commit. Cách sửa tương đương: gọi `con.commit()` trước `close()`, bọc trong `with con:`, hoặc dùng `autocommit=False` và `commit()` rõ ràng. Lưu ý `with con:` không đóng connection, nên vẫn cần `con.close()`.

### Ví dụ 2: chuyển tiền khi lệnh thứ hai vi phạm CHECK

Tài khoản 1 có 200000, tài khoản 2 có 50000. Script chuyển 300000 từ 1 sang 2 theo thứ tự: ghi có tài khoản 2 trước, rồi ghi nợ tài khoản 1. Lệnh thứ hai vi phạm `CHECK (balance >= 0)`. Chạy ba kịch bản:

```python
import sqlite3

DDL = """CREATE TABLE accounts (
  account_id INTEGER PRIMARY KEY,
  balance    INTEGER NOT NULL CONSTRAINT balance_non_negative CHECK (balance >= 0)
)"""
CREDIT_2 = "UPDATE accounts SET balance = balance + 300000 WHERE account_id = 2"
DEBIT_1 = "UPDATE accounts SET balance = balance - 300000 WHERE account_id = 1"

def new_db(autocommit):
    con = sqlite3.connect(":memory:", autocommit=autocommit)
    con.execute(DDL)
    con.execute("INSERT INTO accounts VALUES (1, 200000), (2, 50000)")
    con.commit()  # khong co tac dung khi autocommit=True
    return con

def balances(con):
    return con.execute("SELECT account_id, balance FROM accounts ORDER BY account_id").fetchall()

# 1) Khong co transaction: moi lenh tu commit
con = new_db(autocommit=True)
con.execute(CREDIT_2)
try:
    con.execute(DEBIT_1)
except sqlite3.IntegrityError as e:
    print("1) error:", e)
print("1) no transaction:", balances(con))

# 2) Co BEGIN nhung ung dung van COMMIT sau khi bat loi
con = new_db(autocommit=True)
con.execute("BEGIN")
con.execute(CREDIT_2)
try:
    con.execute(DEBIT_1)
except sqlite3.IntegrityError as e:
    print("2) error:", e, "| in_transaction:", con.in_transaction)
con.execute("COMMIT")
print("2) BEGIN + COMMIT anyway:", balances(con))

# 3) Transaction va rollback khi loi (context manager, autocommit=False)
con = new_db(autocommit=False)
try:
    with con:
        con.execute(CREDIT_2)
        con.execute(DEBIT_1)
except sqlite3.IntegrityError as e:
    print("3) error:", e, "-> rolled back")
print("3) with con:", balances(con))
```

```text
1) error: CHECK constraint failed: balance_non_negative
1) no transaction: [(1, 200000), (2, 350000)]
2) error: CHECK constraint failed: balance_non_negative | in_transaction: True
2) BEGIN + COMMIT anyway: [(1, 200000), (2, 350000)]
3) error: CHECK constraint failed: balance_non_negative -> rolled back
3) with con: [(1, 200000), (2, 50000)]
```

Kịch bản 2 là cái bẫy: có `BEGIN` vẫn chưa đủ. SQLite chỉ hoàn tác lệnh lỗi, transaction vẫn mở, và `COMMIT` lưu nửa giao dịch. Chỉ kịch bản 3 giữ được bất biến "tổng số dư không đổi" (250000 trước và sau).

Cùng kịch bản 2 viết bằng SQL, chạy từng lệnh trong sqlite3 shell hoặc web lab (dự đoán, chạy, đọc lỗi):

```sql
CREATE TABLE accounts (
  account_id INTEGER PRIMARY KEY,
  balance    INTEGER NOT NULL CONSTRAINT balance_non_negative CHECK (balance >= 0)
);
INSERT INTO accounts VALUES (1, 200000), (2, 50000);

BEGIN;
UPDATE accounts SET balance = balance + 300000 WHERE account_id = 2;
UPDATE accounts SET balance = balance - 300000 WHERE account_id = 1;  -- CHECK constraint failed: balance_non_negative
SELECT account_id, balance FROM accounts ORDER BY account_id;         -- vẫn trong transaction
ROLLBACK;
SELECT account_id, balance FROM accounts ORDER BY account_id;
```

`SELECT` thứ nhất trả `1|200000` và `2|350000` (lệnh credit vẫn còn trong transaction). Sau `ROLLBACK`, `SELECT` thứ hai trả `1|200000` và `2|50000`.

Cách phòng thủ thêm ở tầng SQL: ghi nợ trước với điều kiện `WHERE account_id = 1 AND balance >= 300000`, kiểm tra số dòng bị ảnh hưởng (`cursor.rowcount` trong Python, `changes()` trong SQL) bằng 1 rồi mới ghi có; nếu bằng 0 thì `ROLLBACK`.

### Ví dụ 3: SAVEPOINT chọn nhầm người nhận, và id sau ROLLBACK

Phần a, giống ví dụ "Wally" của PostgreSQL: trừ tiền người gửi, cộng nhầm cho tài khoản 2, quay lại savepoint rồi cộng cho tài khoản 3.

```sql
CREATE TABLE accounts (account_id INTEGER PRIMARY KEY, balance INTEGER NOT NULL);
INSERT INTO accounts VALUES (1, 1000000), (2, 0), (3, 0);

BEGIN;
UPDATE accounts SET balance = balance - 300000 WHERE account_id = 1;
SAVEPOINT pick_payee;
UPDATE accounts SET balance = balance + 300000 WHERE account_id = 2;  -- nhầm người nhận
ROLLBACK TO pick_payee;                                               -- huỷ phần sau savepoint, giữ lệnh trừ tiền
UPDATE accounts SET balance = balance + 300000 WHERE account_id = 3;
RELEASE pick_payee;                                                   -- bên trong BEGIN: chưa ghi gì xuống đĩa
COMMIT;
SELECT account_id, balance FROM accounts ORDER BY account_id;
```

```text
1|700000
2|0
3|300000
```

Phần b, id `AUTOINCREMENT` sau `ROLLBACK`:

```sql
CREATE TABLE ledger (txn_id INTEGER PRIMARY KEY AUTOINCREMENT, amount INTEGER NOT NULL);
INSERT INTO ledger (amount) VALUES (100000), (250000);

BEGIN;
INSERT INTO ledger (amount) VALUES (999000);
SELECT last_insert_rowid() AS id_inside_txn;
ROLLBACK;

INSERT INTO ledger (amount) VALUES (50000);
SELECT txn_id, amount FROM ledger ORDER BY txn_id;
SELECT name, seq FROM sqlite_sequence;
```

```text
3
1|100000
2|250000
3|50000
ledger|3
```

Id 3 được cấp trong transaction rồi bị rollback, nên được cấp lại: `sqlite_sequence` cũng là dữ liệu trong transaction và quay về `seq = 2` khi `ROLLBACK`.

Đối chiếu PostgreSQL (chỉ đọc, không chạy trong lab), một phiên duy nhất, sequence mặc định:

```sql
-- PostgreSQL
CREATE TABLE ledger (
  txn_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  amount bigint NOT NULL
);
INSERT INTO ledger (amount) VALUES (100000), (250000);   -- txn_id 1, 2
BEGIN;
INSERT INTO ledger (amount) VALUES (999000);             -- lấy giá trị 3 từ sequence
ROLLBACK;                                                -- dòng biến mất, giá trị 3 vẫn bị "dùng hết"
INSERT INTO ledger (amount) VALUES (50000);              -- txn_id 4: bảng có 1, 2, 4
```

## Lỗi thường gặp

- **Quên commit trong Python.** Ở chế độ mặc định, `UPDATE` / `INSERT` / `DELETE` ngầm mở transaction; thoát hoặc `close()` mà không `commit()` là mất thay đổi (Ví dụ 1).
- **Tin rằng `with sqlite3.connect(path) as con:` đóng connection.** Nó chỉ commit hoặc rollback. Với `autocommit=True` nó còn không làm gì: lệnh đã tự commit từng câu nên exception trong khối `with` không hoàn tác được gì.
- **Tin rằng lỗi constraint tự rollback cả transaction trên SQLite.** Chỉ lệnh lỗi bị hoàn tác; transaction vẫn mở và `COMMIT` sau đó lưu phần còn lại (Ví dụ 2, kịch bản 2). Ngược lại, trên PostgreSQL transaction bị aborted và `COMMIT` thực chất là rollback.
- **Gọi `BEGIN` khi transaction đã mở**, kể cả mở ngầm bởi module Python ở chế độ legacy:

  ```python
  import sqlite3

  con = sqlite3.connect(":memory:")          # legacy mode mac dinh
  con.execute("CREATE TABLE t (x INTEGER)")
  con.execute("INSERT INTO t VALUES (1)")    # module ngam chay BEGIN
  try:
      con.execute("BEGIN")
  except sqlite3.OperationalError as e:
      print(e)
  ```

  ```text
  cannot start a transaction within a transaction
  ```

  Muốn tự viết `BEGIN` / `COMMIT` thì dùng `autocommit=True` (hoặc `isolation_level=None` kiểu cũ), đừng trộn hai cơ chế.
- **`PRAGMA foreign_keys = ON` đặt sau `BEGIN`.** Không lỗi, không tác dụng. Đặt nó ngay sau khi mở connection.
- **Coi id là liên tiếp**, hoặc tự cấp id bằng `MAX(id) + 1`. SQLite có thể cấp lại id đã rollback; PostgreSQL thì để lại khoảng trống.
- **`BEGIN` (DEFERRED) cho thao tác đọc rồi ghi** khi có connection khác cũng ghi: lệnh ghi giữa chừng có thể gặp `SQLITE_BUSY`. Dùng `BEGIN IMMEDIATE`.
- **Hạ `PRAGMA synchronous` để chạy nhanh mà không biết cái giá.** `OFF` hoặc WAL với `NORMAL` có thể làm mất transaction đã commit (hoặc hỏng database với `OFF`) khi mất điện hay hệ điều hành crash.
- **Retry riêng lệnh lỗi sau SQLSTATE `40001` trên PostgreSQL.** Phải retry cả transaction, và transaction phải idempotent.

## Tự kiểm tra

Dự đoán trước, rồi mới mở đáp án.

1. Chạy lần lượt từng lệnh. Lệnh nào báo lỗi, và `SELECT` cuối trả về gì?

   ```sql
   CREATE TABLE accounts (account_id INTEGER PRIMARY KEY, balance INTEGER NOT NULL);
   INSERT INTO accounts VALUES (1, 500000);
   BEGIN;
   UPDATE accounts SET balance = balance - 100000 WHERE account_id = 1;
   BEGIN;
   ROLLBACK;
   SELECT balance FROM accounts WHERE account_id = 1;
   ```

2. Trên một database mới, `SELECT` cuối trả về gì? Nếu bỏ `AUTOINCREMENT`, `SELECT MAX(txn_id) FROM ledger` trả về gì, và vì sao câu `SELECT` cuối hiện tại sẽ lỗi?

   ```sql
   CREATE TABLE ledger (txn_id INTEGER PRIMARY KEY AUTOINCREMENT, amount INTEGER NOT NULL);
   INSERT INTO ledger (amount) VALUES (10000), (20000), (30000), (40000), (50000);
   DELETE FROM ledger WHERE txn_id = 5;
   BEGIN;
   INSERT INTO ledger (amount) VALUES (60000);
   ROLLBACK;
   INSERT INTO ledger (amount) VALUES (70000);
   SELECT MAX(txn_id) AS max_id, (SELECT seq FROM sqlite_sequence WHERE name = 'ledger') AS seq FROM ledger;
   ```

3. Đoạn Python sau in ra số nào? Nếu đổi thành `autocommit=False` thì sao?

   ```python
   import sqlite3

   con = sqlite3.connect(":memory:", autocommit=True)
   con.execute("CREATE TABLE t (x INTEGER)")
   con.commit()  # khong co tac dung khi autocommit=True; bat buoc khi autocommit=False
   try:
       with con:
           con.execute("INSERT INTO t VALUES (1)")
           raise RuntimeError("payment gateway timeout")
   except RuntimeError:
       pass
   print(con.execute("SELECT COUNT(*) FROM t").fetchone()[0])
   ```

<details>
<summary>Đáp án</summary>

1. `BEGIN` thứ hai lỗi `cannot start a transaction within a transaction`, nhưng transaction thứ nhất vẫn mở. `ROLLBACK` huỷ lệnh `UPDATE`, nên `SELECT` trả `500000`.
2. `6|6`. Sau 5 lần insert, `seq = 5`; xoá dòng 5 không làm giảm `seq`; id 6 bị rollback nên `seq` quay về 5 và id 6 được cấp lại. Nếu bỏ `AUTOINCREMENT`: `SELECT MAX(txn_id) FROM ledger` trả `5`, vì rowid mới là "rowid lớn nhất hiện có + 1" = 4 + 1 (id 5 đã xoá được dùng lại, id 5 bị rollback cũng vậy). Còn câu `SELECT` cuối hiện tại sẽ lỗi `no such table: sqlite_sequence` ngay khi chuẩn bị lệnh: bảng `sqlite_sequence` chỉ được tạo khi database có một bảng dùng `AUTOINCREMENT`, mà database mới này không có bảng nào như vậy.
3. In `1`: với `autocommit=True`, `INSERT` tự commit ngay, còn `con.commit()` và context manager đều không làm gì. Với `autocommit=False` in `0`: `connect()` đã mở sẵn một transaction, `con.commit()` lưu `CREATE TABLE` và mở transaction mới, rồi exception trong `with con:` làm context manager rollback lệnh `INSERT`. Điểm thêm: nếu bỏ dòng `con.commit()` thì biến thể `autocommit=False` không in `0` mà lỗi `sqlite3.OperationalError: no such table: t`, vì `CREATE TABLE` (DDL trong SQLite cũng là transactional) nằm trong cùng transaction và bị rollback cùng với `INSERT`.

</details>

## Lab

Thực hành trên sổ cái ngân hàng giả lập gồm `customers`, `accounts` và `transactions`, chạy trên web lab hoặc local bằng Python 3.12 `sqlite3` / `sqlite3 lab07.db < exercise.sql`. Mỗi bài là một script ngắn (`BEGIN`, `UPDATE`, `SAVEPOINT`, `COMMIT`, `ROLLBACK`, `PRAGMA` ...) kết thúc bằng một `SELECT`; chỉ kết quả của `SELECT` cuối được chấm, và không được để transaction nào còn mở trước nó.

- Đề bài (tạo bảng, nạp dữ liệu và 6 bài: COMMIT và ROLLBACK, chuyển tiền atomic, SAVEPOINT, deferred foreign key, id `AUTOINCREMENT` sau rollback, sửa sự cố chuyển tiền nửa vời): [lab/exercise.sql](lab/exercise.sql)
- Lời giải kèm số dòng, giá trị kỳ vọng và phân tích bẫy: [lab/solution.sql](lab/solution.sql)

Bài 6 dùng kiểu truy vấn kiểm tra bất biến (mỗi lệnh chuyển tiền có đúng hai chân); phần kiểm tra bất biến được dạy sâu ở [SQL for Analytics 06](../../sql-for-analytics/06-analytics-lab-debugging/lesson.md).

Sau khi hoàn thành Lab, làm bài quiz:

```bash
python scripts/quiz.py 40-courses/sql-fundamentals/07-transactions-acid/quiz.yml
```

## Tóm tắt

- Mọi lệnh SQLite đều chạy trong một transaction: không có `BEGIN` thì mỗi lệnh là một implicit transaction tự commit. `BEGIN ... COMMIT` không lồng nhau; muốn hoàn tác một phần thì dùng `SAVEPOINT` / `ROLLBACK TO` (giữ savepoint và transaction) / `RELEASE`.
- Lỗi constraint chỉ hoàn tác **lệnh** gây lỗi (`ABORT` mặc định cho `CHECK`, `NOT NULL`, `UNIQUE`, `PRIMARY KEY`; immediate foreign key cũng chỉ hoàn tác lệnh đó), transaction vẫn mở. "Tất cả hoặc không có gì" chỉ đạt được khi ứng dụng chủ động `ROLLBACK` lúc có lỗi. PostgreSQL thì đưa transaction vào trạng thái aborted.
- Python `sqlite3` mặc định (legacy, `isolation_level=""`) ngầm mở transaction trước `INSERT` / `UPDATE` / `DELETE` / `REPLACE` và không bao giờ tự commit khi `close()`. Dùng `commit()`, `with con:` (không đóng connection), hoặc `autocommit=False` (3.12+, được khuyến nghị).
- SQLite cho một writer, nhiều reader: ghi đồng thời gặp `SQLITE_BUSY` (`database is locked`). Thao tác đọc rồi ghi nên mở bằng `BEGIN IMMEDIATE`. Durability phụ thuộc `PRAGMA synchronous` và journal mode.
- Deferred foreign key chỉ được kiểm tra lúc `COMMIT` và chỉ có ý nghĩa trong `BEGIN`; vi phạm thì `COMMIT` thất bại và transaction vẫn mở.
- `AUTOINCREMENT` cấp lại id của transaction đã rollback; sequence PostgreSQL thì không, nên có khoảng trống. Trên PostgreSQL, Read Committed là mặc định, và lỗi `40001` phải retry cả transaction.

## Tự đúc kết vào hub note

Sau khi chạy xong Lab và làm Quiz, mở hub note [SQL Fundamentals](../../../10-knowledge/data-engineering/sql-fundamentals.md) và **tự viết bằng lời của bạn** câu trả lời cho 3 câu hỏi dưới mục `### 7. Transaction và ACID`: lỗi script Python `sqlite3` thoát mà số dư không đổi (nguyên nhân và cách sửa); id của lần `INSERT` tiếp theo sau `BEGIN ... ROLLBACK` trên bảng có `AUTOINCREMENT` và khác biệt với `IDENTITY` của PostgreSQL; và lời giải thích cho junior về trạng thái dữ liệu của lệnh chuyển tiền có lệnh thứ hai vi phạm `CHECK`, khi không có và khi có transaction. Đồng thời điền định nghĩa ngắn cho thuật ngữ `transaction` trong mục `## Thuật ngữ cần nắm`. Khi tự giải thích được mà không cần nhìn tài liệu, đánh dấu `[x]` cho các câu hỏi đó.
