---
title: "Mini project: sổ cái thanh toán"
type: lesson
domain: data-engineering
tags: [sql, sqlite, postgresql, capstone, payment-ledger, strict-tables, constraints, foreign-keys, idempotency, reconciliation, transactions, python-sqlite3, views, debugging]
status: growing
confidence: high
lang: vi
created: 2026-12-30
updated: 2026-12-30
sources:
  - "SQLite Documentation - STRICT Tables: https://www.sqlite.org/stricttables.html"
  - "SQLite Documentation - Foreign Key Support: https://www.sqlite.org/foreignkeys.html"
  - "SQLite Documentation - CREATE TABLE: https://www.sqlite.org/lang_createtable.html"
  - "SQLite Documentation - Transaction: https://www.sqlite.org/lang_transaction.html"
  - "SQLite Documentation - ON CONFLICT Clause: https://www.sqlite.org/lang_conflict.html"
  - "SQLite Documentation - UPSERT: https://www.sqlite.org/lang_upsert.html"
  - "SQLite Documentation - EXPLAIN QUERY PLAN: https://www.sqlite.org/eqp.html"
  - "SQLite Documentation - PRAGMA (foreign_keys, foreign_key_check, integrity_check): https://www.sqlite.org/pragma.html"
  - "SQLite Documentation - Deterministic SQL Functions: https://www.sqlite.org/deterministic.html"
  - "Python 3.12+ sqlite3 Documentation (autocommit, LEGACY_TRANSACTION_CONTROL, SQLITE_DBCONFIG_ENABLE_FKEY): https://docs.python.org/3/library/sqlite3.html"
  - "PostgreSQL Documentation - Constraints: https://www.postgresql.org/docs/current/ddl-constraints.html"
  - "PostgreSQL Documentation - Transactions: https://www.postgresql.org/docs/current/tutorial-transactions.html"
  - "PostgreSQL Documentation - Numeric Types: https://www.postgresql.org/docs/current/datatype-numeric.html"
  - "Mode SQL Tutorial: https://mode.com/sql-tutorial"
  - "Markus Winand, Use The Index, Luke!: https://use-the-index-luke.com/"
related:
  - ../../../10-knowledge/data-engineering/sql-fundamentals.md
  - ../../../10-knowledge/banking/double-entry-bookkeeping.md
  - ../../../10-knowledge/data-engineering/idempotent-data-pipeline.md
---
## Mục tiêu bài học

Sau bài học này, bạn có thể:

- Thiết kế schema sổ cái thanh toán (payment ledger) hoàn chỉnh trên SQLite `STRICT`, nêu rõ grain của từng bảng, và chỉ ra đúng constraint nào chặn từng loại dữ liệu xấu đã gặp ở bài 04 và 05 (`'N/A'`, `NULL` trong `CHECK`, số tiền âm/0, ngày sai lịch, orphan row, khóa trùng).
- Xây dựng luồng nạp dữ liệu an toàn và idempotent từ bảng staging bẩn (`raw_payments_staging`) sang bảng ledger `STRICT` (làm sạch có kiểm soát, loại dòng xấu, `ON CONFLICT (idempotency_key) DO NOTHING`, đối chiếu hai chiều số dòng và tổng tiền).
- Khi tổng `balance` trên `accounts` không khớp với tổng biến động trong `transactions`, chạy đúng thứ tự các truy vấn khoanh vùng để bắt cả lỗi ẩn bị bù trừ nhau (`duplicate`, `orphan`, `direction` sai, `status = 'reversed'`, thiếu cập nhật số dư).
- Viết một ca chuyển tiền nội bộ atomic (kiểm tra điều kiện tài khoản active và đủ số dư, cập nhật hai tài khoản, ghi đủ hai chân bút toán debit/credit, rollback trọn vẹn khi lỗi) và dựng read-only view KPI bằng phép chia an toàn cùng `CASE`.
- Viết và thực thi pre-flight checklist cho script Python `sqlite3` (gồm cả bẫy `PRAGMA foreign_keys = ON` khi `autocommit=False` trên Python 3.12+), đủ rõ để một junior chạy lại an toàn mà không cần hướng dẫn trực tiếp.

## Lý thuyết

Bài này gom toàn bộ kiến thức từ bài 01 đến bài 09 vào một hệ thống duy nhất: **sổ cái thanh toán** giả lập cho ngân hàng bán lẻ. Để đọc sâu thêm về nghiệp vụ hạch toán kép và pipeline lặp lại an toàn, xem thêm [Double-entry bookkeeping](../../../10-knowledge/banking/double-entry-bookkeeping.md) và [Idempotent data pipeline](../../../10-knowledge/data-engineering/idempotent-data-pipeline.md).

### 1. Thiết kế schema sổ cái thanh toán: grain và hàng rào constraint

Mọi thiết kế bảng đều bắt đầu bằng **grain** (một dòng đại diện cho cái gì) trước khi chọn `PRIMARY KEY` và constraint:

| Bảng | Grain (1 dòng là 1 ...) | Primary key | Index bổ sung | Vai trò |
|---|---|---|---|---|
| `raw_payments_staging` | Dòng thô đối tác gửi trong file import (chưa làm sạch) | `staging_id` | Không cần | Hứng dữ liệu nguyên trạng, cố ý **không** `STRICT` |
| `customers` | Khách hàng của ngân hàng | `customer_id` | Không cần | Danh mục chủ tài khoản |
| `accounts` | Tài khoản tiền gửi VND của khách hàng | `account_id` | `idx_accounts_customer_id` (FK child key) | Lưu `opening_balance` và `balance` hiện tại |
| `transactions` / `ledger_load` | Bút toán thanh toán hợp lệ đã vào sổ cái | `entry_id` | `idx_ledger_load_account_date (account_id, txn_date)` | Nguồn sự thật bất biến (immutable), có `UNIQUE(idempotency_key)` |
| `transfers` | Yêu cầu chuyển tiền nội bộ giữa 2 tài khoản | `transfer_id` | Index FK khi bảng lớn | Ghi cả lệnh `'posted'` và `'rejected'` để audit |
| `ledger_legs` | Một chân bút toán (`debit` hoặc `credit`) của 1 lệnh chuyển tiền | `leg_id` | `UNIQUE(transfer_id, direction)` | Bảo đảm mỗi transfer tối đa 1 debit và 1 credit |

Với mọi cột tiền trong SQLite, luôn lưu số nguyên theo **minor units** (VND nguyên, hoặc cent với USD) bằng `INTEGER`, không dùng `REAL` để tránh sai số nhị phân (bài 04).

**Bảng đối chiếu dữ liệu xấu và hàng rào chặn:**

| Dữ liệu xấu | Chuyện gì xảy ra ở bảng thường (bài 04, 05) | Constraint chặn trên SQLite `STRICT` | Điểm khác ở PostgreSQL |
|---|---|---|---|
| `'N/A'` hoặc `'1,200,000'` vào cột `amount INTEGER` | SQLite lưu thành `TEXT` không báo lỗi (type affinity) | `STRICT` với cột `amount INTEGER` từ chối ngay (`cannot store TEXT value in INTEGER column`) | Static type `BIGINT` / `INTEGER` luôn từ chối từ đầu |
| `amount = NULL` khi chỉ có `CHECK (amount > 0)` | `NULL > 0` ra `NULL`, nên `CHECK` **cho qua** | Phải thêm `NOT NULL` cạnh `CHECK (amount > 0)` | Giống hệt: `CHECK` cũng cho qua khi biểu thức ra `NULL`, vẫn cần `NOT NULL` |
| `amount = -300000` hoặc `0` | Lọt vào nếu thiếu `CHECK` | `CHECK (amount > 0)` | Giống hệt |
| `account_id = 999` (orphan row) | Lọt vào khi `PRAGMA foreign_keys = OFF` (mặc định của SQLite mỗi lần mở kết nối) | `FOREIGN KEY (account_id) REFERENCES accounts(account_id)` **kèm** `PRAGMA foreign_keys = ON` trước transaction | FK luôn được bật mặc định trên mỗi connection |
| Trùng `idempotency_key` (`'PAY-001'`) | Tạo 2 giao dịch giống nhau, lệch số dư | `UNIQUE (idempotency_key)` + `NOT NULL` | Giống hệt (mặc định trên PostgreSQL; từ PG 15+ có tùy chọn `NULLS NOT DISTINCT`) |
| `txn_date = '2026-02-30'` (sai lịch) | Qua mặt `GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'` | `CHECK (txn_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]' AND date(txn_date) IS txn_date)` | Dùng thẳng kiểu `DATE`; PostgreSQL tự từ chối `'2026-02-30'` |
| `PRIMARY KEY` bị chèn `NULL` (khác `INTEGER PRIMARY KEY`) | Bảng thường cho phép `NULL` trong cột PK dạng `TEXT` | Bảng `STRICT` tự ép `NOT NULL` cho mọi cột thuộc `PRIMARY KEY` | `PRIMARY KEY` luôn ngầm định `NOT NULL` |

Lưu ý về `date(txn_date)` trong `CHECK`: theo tài liệu SQLite về hàm tất định (Deterministic SQL Functions), `date()` chỉ tất định khi **không** dùng `'now'`, `localtime` hay `utc` (và không gọi không tham số). Biểu thức `GLOB` chạy trước để bảo đảm chỉ chuỗi `'YYYY-MM-DD'` mới đi vào `date(txn_date)`, tránh lỗi `non-deterministic use of date()`. Dùng `IS` (thay vì `=`) để khi `date()` trả về `NULL` (như `'2026-02-32'` hay `'2026-13-01'`), biểu thức trả về `0` (bị `CHECK` chặn) thay vì `NULL` (lọt qua `CHECK`). Khi gặp `'2026-02-30'`, hàm `date('2026-02-30')` tự chuẩn hóa sang `'2026-03-02'`, nên `date(txn_date) IS txn_date` cũng trả về `0` và chặn dòng đó.

![Payment ledger end-to-end pipeline](../../../assets/sql-fundamentals-10-ledger-pipeline.png)
<!-- alt: Payment ledger end-to-end pipeline. Data flows from a non-strict raw_payments_staging table through validation and normalization into either a reject queue or an idempotent load into STRICT ledger tables, then into atomic transfers, reconciliation checks, and read-only KPI views. -->

### 2. Pipeline nạp dữ liệu: tách staging bẩn khỏi ledger sạch

Không bao giờ `INSERT` thẳng file CSV của đối tác vào bảng sổ cái `STRICT`. Luôn đi qua 4 bước:

1. **Hứng thô vào staging không `STRICT`** (`raw_payments_staging`) để giữ nguyên bằng chứng (`'N/A'`, `'1,200,000'`, `'03/10/2026'`, dòng trùng, dòng orphan) phục vụ kiểm toán.
2. **Profiling bằng `typeof()`, `GLOB` và `date()`** để phân loại từng dòng:
   - `ok`: hợp lệ nguyên bản (chú ý `'500000'` nạp vào cột `INTEGER` ở bảng thường đã bị type affinity tự đổi sang storage class `integer`).
   - `cleanable_format`: định dạng xác định, chuẩn hóa an toàn không đoán mò (`'DD/MM/YYYY'` -> `'YYYY-MM-DD'`, `'1,200,000'` -> bỏ dấu phẩy sau khi kiểm tra chỉ còn chữ số bằng `NOT GLOB '*[^0-9]*'`).
   - Nhóm bị từ chối (`reject`): `duplicate_key`, `orphan_account`, `bad_direction`, `null_amount`, `bad_amount_format`, `non_positive_amount`, `invalid_date`.
3. **Nạp idempotent bằng `INSERT ... SELECT ... WHERE ... ON CONFLICT (idempotency_key) DO NOTHING`**:
   - Không dùng `INSERT` thường vì một khóa trùng làm câu lệnh bị `ABORT`, hỏng cả lô.
   - Không dùng `INSERT OR REPLACE` vì SQLite xóa dòng cũ rồi chèn lại, làm mất `entry_id` gốc và lịch sử audit (thậm chí gãy khóa ngoại nếu bảng con đang trỏ vào).
   - Bẫy cú pháp SQLite (`lang_upsert.html`): luôn có mệnh đề `WHERE` (ví dụ `WHERE true` nếu không lọc) trước `ON CONFLICT` để parser không nhầm `ON` của upsert với `ON` của `JOIN`.
   - Chạy lại cùng câu `INSERT` lần thứ hai phải cho `changes() = 0` và tổng số dòng không đổi.
4. **Đối chiếu hai chiều sau khi nạp**:
   - Đếm dòng: `staged_rows = loaded_rows + rejected_rows` (`count_diff = 0`).
   - Đối chiếu số tiền: `valid_credit_vnd - valid_debit_vnd = valid_net_vnd`, và kiểm tra chéo tổng với bảng đích đã nạp.

### 3. Quy trình debug khi `SUM(balance)` không khớp `SUM(amount)`

Bẫy lớn nhất khi đối chiếu sổ cái là **chỉ so một con số tổng toàn cục**. Nếu tài khoản 302 bị lệch `+300,000` (do nạp trùng giao dịch rút tiền) và tài khoản 304 bị lệch `-250,000` (do quên cập nhật `balance` khi nạp giao dịch ghi có), tổng toàn cục chỉ lệch `+50,000`. Nhìn một con số nhỏ dễ khiến bạn đoán nhầm nguyên nhân.

Luôn chạy các truy vấn kiểm tra theo đúng **5 bước từ thô đến tinh**:

1. **Chốt phạm vi `status` và kiểm tra `direction`**:
   - Giao dịch `'reversed'` hoặc `'pending'` không được cộng vào số dư đã chốt.
   - Tìm `direction NOT IN ('credit', 'debit')` (như `'refund'`). Không bao giờ viết `CASE WHEN direction = 'credit' THEN amount ELSE -amount END` vì mọi giá trị rác rơi vào nhánh `ELSE` và bị âm thầm trừ tiền.
2. **Tìm khóa trùng (`idempotency_key`)**:
   - `GROUP BY idempotency_key HAVING COUNT(*) > 1` (chỉ tính `IS NOT NULL`), và kiểm tra thêm `idempotency_key IS NULL`.
3. **Tìm orphan row (`account_id` không tồn tại)**:
   - Dùng `LEFT JOIN accounts a ON a.account_id = t.account_id WHERE a.account_id IS NULL`. Đồng thời chạy `PRAGMA foreign_key_check;` (nhớ rằng `PRAGMA integrity_check;` **không** kiểm tra khóa ngoại).
4. **Đối chiếu từng tài khoản bằng `LEFT JOIN` từ `accounts`**:
   - Tính `expected_balance = opening_balance + COALESCE(posted_net_vnd, 0)` và `diff_vnd = balance - expected_balance`.
   - `LEFT JOIN` từ `accounts` để các tài khoản có 0 giao dịch vẫn xuất hiện; `diff > 0` gợi ý dư dòng debit ở ledger (thường do duplicate) hoặc thiếu dòng credit; `diff < 0` gợi ý có dòng credit đã vào ledger nhưng chưa cập nhật `accounts.balance`.
5. **Sửa nguyên nhân gốc (trong transaction có audit), chạy lại bước 4 cho tới khi mọi tài khoản đều `diff = 0`, và chạy lại `PRAGMA foreign_key_check;`**.

![Balance mismatch diagnostic decision tree](../../../assets/sql-fundamentals-10-reconcile-debug.png)
<!-- alt: Balance mismatch diagnostic decision tree. Starting from a global sum mismatch, check status and direction, duplicate idempotency keys, and orphan accounts, then compute per-account diffs so offsetting errors cannot hide before fixing the root cause and running foreign_key_check. -->

### 4. Chuyển tiền atomic và view KPI

Với chuyển tiền nội bộ (`from_account_id` -> `to_account_id`, cùng `amount > 0`):

- Mọi thay đổi phải nằm trong **một** transaction (`BEGIN IMMEDIATE ... COMMIT` trên SQLite để lấy write lock sớm, tránh xung đột khi nhiều writer cùng chạy).
- Phải kiểm tra ba điều kiện trước khi ghi: hai tài khoản khác nhau (`from_account_id <> to_account_id`), cả hai đều `'active'`, và `from_account.balance >= amount`.
- Cập nhật hai số dư **và** ghi đủ hai chân `ledger_legs` (`debit` cho nguồn, `credit` cho đích). Bất biến bắt buộc sau khi commit: `SUM(balance)` không đổi so với trước lệnh chuyển tiền.
- Với báo cáo KPI (`v_channel_quality`), dùng **read-only view** để người đọc không chạm thẳng bảng gốc. Luôn dùng công thức tỷ lệ `100.0 * x / NULLIF(y, 0)` (ép số thực trước khi chia, tránh division by zero trên PostgreSQL) và đặt nhánh `WHEN x IS NULL` **lên đầu** trong `CASE` để giá trị `NULL` không rơi xuống `ELSE`.

### 5. Pre-flight checklist cho script nạp dữ liệu và chuyển tiền (dành cho junior)

Chạy đủ 9 mục sau **theo thứ tự** mỗi khi chạy script trên file `.db` thật:

| Bước | Hành động | Lý do / Lệnh kiểm tra |
|---|---|---|
| 1 | Backup file `.db` trước khi chạy | `cp ledger.db ledger.db.bak` (không chạy thử nghiệm trực tiếp lên bản duy nhất) |
| 2 | Mở connection ở chế độ cho phép đặt `PRAGMA`, rồi bật `PRAGMA foreign_keys = ON` **trước** `BEGIN` | Trên SQLite, `PRAGMA foreign_keys = ON` bên trong transaction đang mở là no-op âm thầm. Trên Python 3.12+, mặc định vẫn là `LEGACY_TRANSACTION_CONTROL`; nếu bạn bật chế độ `autocommit=False` (opt-in PEP 249), connection mở sẵn implicit transaction (và cũng không cho tự gọi `BEGIN IMMEDIATE;`). Dùng `autocommit=True` để bật pragma và tự quản lý `BEGIN IMMEDIATE;`, hoặc dùng `con.setconfig(sqlite3.SQLITE_DBCONFIG_ENABLE_FKEY, True)` |
| 3 | Verify lại giá trị pragma | `SELECT foreign_keys;` phải trả về `1` |
| 4 | Dùng placeholder `?` cho mọi giá trị biến | Chặn SQL injection và lỗi dấu nháy đơn trong tên khách hàng (`Liam O'Connor`) |
| 5 | Bọc toàn bộ ghi dữ liệu trong transaction tường minh | Với `autocommit=True` (hoặc `LEGACY_TRANSACTION_CONTROL` khi chưa phát sinh DML), chạy `BEGIN IMMEDIATE` -> các lệnh ghi -> `COMMIT`; nếu có bất kỳ lỗi nào thì `ROLLBACK` nếu `con.in_transaction` (dưới `autocommit=False`, `BEGIN IMMEDIATE;` sẽ báo `OperationalError: cannot start a transaction within a transaction`) |
| 6 | Kiểm tra số dòng tác động (`cur.rowcount` / `changes()`) | Với chuyển tiền: debit phải tác động đúng `1` dòng và credit đúng `1` dòng; khác `1` là dừng và rollback |
| 7 | Đối chiếu hai chiều số dòng và tổng tiền | `staged_rows == loaded_rows + rejected_rows`; `SUM(balance) == SUM(opening_balance) + SUM(posted_net)` |
| 8 | Chạy `PRAGMA foreign_key_check;` và `PRAGMA integrity_check;` | `foreign_key_check` phải trả `0` dòng; `integrity_check` phải trả `'ok'` |
| 9 | Kiểm tra idempotency bằng cách chạy lại cùng batch nạp | Lần chạy thứ hai phải nạp thêm `0` dòng và không đổi tổng tiền |

**Khác biệt khi chạy trên `sql.js` (web lab) so với Python `sqlite3` (file `.db`):**
- `sql.js` chạy in-memory trong trình duyệt: tải lại trang là mất toàn bộ thay đổi, và mỗi lần kết nối mới `PRAGMA foreign_keys` lại về `OFF`.
- Python `sqlite3` ghi xuống file `.db`: nếu không `COMMIT` (hoặc script thoát khi transaction chưa commit), toàn bộ thay đổi bị hoàn tác âm thầm dù không có lỗi.

## Ví dụ

### Ví dụ 1: Bẫy bảng thường vs bảng `STRICT` với dữ liệu bẩn

Chạy đoạn SQL sau để thấy 3 lỗi kinh điển (`'N/A'`, `NULL` trong `CHECK`, orphan `account_id`) lọt qua bảng thường khi `PRAGMA foreign_keys = OFF`, nhưng bị chặn trên bảng `STRICT` khi `PRAGMA foreign_keys = ON`:

```sql
CREATE TABLE parents (account_id INTEGER PRIMARY KEY) STRICT;
INSERT INTO parents VALUES (201);

CREATE TABLE txn_loose (
  id INTEGER PRIMARY KEY,
  account_id INTEGER REFERENCES parents(account_id),
  amount INTEGER CHECK (amount > 0)
);

PRAGMA foreign_keys = OFF;
INSERT INTO txn_loose (id, account_id, amount) VALUES (1, 999, 'N/A');
INSERT INTO txn_loose (id, account_id, amount) VALUES (2, 201, NULL);

SELECT id, account_id, amount, typeof(amount) AS amt_type
FROM txn_loose
ORDER BY id;
```

Kết quả (không có lỗi nào!):

| id | account_id | amount | amt_type |
|---|---|---|---|
| 1 | 999 | N/A | text |
| 2 | 201 | NULL | null |

**Cách sửa:** Dùng bảng `STRICT`, thêm `NOT NULL` cho `amount`, và bật `PRAGMA foreign_keys = ON;` **trước** transaction:

```sql
PRAGMA foreign_keys = ON;
CREATE TABLE txn_strict (
  id INTEGER PRIMARY KEY,
  account_id INTEGER NOT NULL REFERENCES parents(account_id),
  amount INTEGER NOT NULL CHECK (amount > 0)
) STRICT;
```

Khi đó cả 3 trường hợp (`'N/A'`, `NULL`, `account_id = 999`) đều bị từ chối bằng lỗi `SQLITE_CONSTRAINT`.

### Ví dụ 2: Tổng toàn cục che giấu hai lỗi bù trừ nhau

Giả sử bạn có bảng `accounts_broken` (`opening_balance` tổng `5,000,000`, `balance` tổng `5,600,000`) và `transactions_broken` (như trong lab bài 10). Khi chỉ so tổng toàn cục các giao dịch `posted` hợp lệ đã join với `accounts_broken`:

```sql
SELECT
  (SELECT SUM(balance) FROM accounts_broken) AS total_recorded,
  (SELECT SUM(opening_balance) FROM accounts_broken)
    + COALESCE(SUM(CASE WHEN t.direction = 'credit' THEN t.amount ELSE -t.amount END), 0) AS total_expected,
  (SELECT SUM(balance) FROM accounts_broken)
    - ((SELECT SUM(opening_balance) FROM accounts_broken)
       + COALESCE(SUM(CASE WHEN t.direction = 'credit' THEN t.amount ELSE -t.amount END), 0)) AS global_diff
FROM transactions_broken t
JOIN accounts_broken a ON a.account_id = t.account_id
WHERE t.status = 'posted'
  AND t.direction IN ('credit', 'debit');
```

Kết quả chỉ hiện lệch `+50,000`:

| total_recorded | total_expected | global_diff |
|---|---|---|
| 5600000 | 5550000 | 50000 |

Con số `+50,000` không khớp với bất kỳ giao dịch nào! Phải tách theo từng tài khoản (Bài 5 của lab) mới thấy thật ra có **hai** lỗi bù trừ nhau: tài khoản `302` lệch `+300,000` (trùng khóa `K-302-A`) và tài khoản `304` lệch `-250,000` (thiếu cập nhật `balance` cho `K-304-A`).

### Ví dụ 3: Script Python 3.12+ `sqlite3` thực thi pre-flight và chuyển tiền atomic

```python
import sqlite3

def transfer(con: sqlite3.Connection, transfer_id: str, src: int, dst: int, amount: int) -> None:
    if amount <= 0 or src == dst:
        raise ValueError("Invalid transfer amount or accounts")
    if con.execute("PRAGMA foreign_keys;").fetchone()[0] != 1:
        raise RuntimeError("PRAGMA foreign_keys must be ON before transaction")

    con.execute("BEGIN IMMEDIATE;")
    try:
        # 1. Check source & destination are active and source has enough balance
        c1 = con.execute(
            "UPDATE accounts SET balance = balance - ? "
            "WHERE account_id = ? AND status = 'active' AND balance >= ?",
            (amount, src, amount),
        )
        if c1.rowcount != 1:
            raise ValueError(f"Debit failed for account {src} (inactive or insufficient funds)")

        # 2. Credit destination (must be active)
        c2 = con.execute(
            "UPDATE accounts SET balance = balance + ? "
            "WHERE account_id = ? AND status = 'active'",
            (amount, dst),
        )
        if c2.rowcount != 1:
            raise ValueError(f"Credit failed for account {dst} (missing or inactive)")

        # 3. Record header + 2 balanced ledger legs
        con.execute(
            "INSERT INTO transfers (transfer_id, from_account_id, to_account_id, amount, status) "
            "VALUES (?, ?, ?, ?, 'posted')",
            (transfer_id, src, dst, amount),
        )
        con.executemany(
            "INSERT INTO ledger_legs (transfer_id, account_id, direction, amount) "
            "VALUES (?, ?, ?, ?)",
            [(transfer_id, src, "debit", amount), (transfer_id, dst, "credit", amount)],
        )
        con.execute("COMMIT;")
    except Exception:
        if con.in_transaction:
            con.execute("ROLLBACK;")
        raise

# Setup using autocommit=True so PRAGMA foreign_keys takes effect immediately (Python 3.12+)
con = sqlite3.connect(":memory:", autocommit=True)
try:
    con.execute("PRAGMA foreign_keys = ON;")
    assert con.execute("PRAGMA foreign_keys;").fetchone()[0] == 1

    con.execute("CREATE TABLE accounts (account_id INTEGER PRIMARY KEY, opening_balance INTEGER NOT NULL, balance INTEGER NOT NULL CHECK (balance >= 0), status TEXT NOT NULL CHECK (status IN ('active', 'closed'))) STRICT")
    con.execute("CREATE TABLE transfers (transfer_id TEXT PRIMARY KEY, from_account_id INTEGER NOT NULL REFERENCES accounts(account_id), to_account_id INTEGER NOT NULL REFERENCES accounts(account_id), amount INTEGER NOT NULL CHECK (amount > 0), status TEXT NOT NULL) STRICT")
    con.execute("CREATE TABLE ledger_legs (leg_id INTEGER PRIMARY KEY, transfer_id TEXT NOT NULL REFERENCES transfers(transfer_id), account_id INTEGER NOT NULL REFERENCES accounts(account_id), direction TEXT NOT NULL CHECK (direction IN ('debit', 'credit')), amount INTEGER NOT NULL CHECK (amount > 0), UNIQUE (transfer_id, direction)) STRICT")
    con.executemany("INSERT INTO accounts VALUES (?, ?, ?, ?)", [(201, 5000000, 5000000, "active"), (203, 3000000, 3000000, "active")])

    transfer(con, "TRF-001", 201, 203, 1000000)
    try:
        transfer(con, "TRF-002", 201, 203, 9000000)  # exceeds balance 4,000,000
    except ValueError as err:
        print("Rejected:", err)

    print("Balances:", con.execute("SELECT account_id, balance FROM accounts ORDER BY account_id").fetchall())
    print("Conservation diff:", con.execute("SELECT SUM(balance) - SUM(opening_balance) FROM accounts").fetchone()[0])
    print("FK violations:", con.execute("PRAGMA foreign_key_check;").fetchall())
    print("Integrity:", con.execute("PRAGMA integrity_check;").fetchone()[0])
finally:
    con.close()
```

Output mong đợi:

```text
Rejected: Debit failed for account 201 (inactive or insufficient funds)
Balances: [(201, 4000000), (203, 4000000)]
Conservation diff: 0
FK violations: []
Integrity: ok
```

## Lab

Thực hành 8 bài tích hợp từ profiling staging, nạp `STRICT` idempotent, đối chiếu hai chiều, debug `accounts_broken` / `transactions_broken`, view KPI, chuyển tiền atomic đến kiểm toán pre-flight:

- Đề bài và dữ liệu mẫu: [lab/exercise.sql](lab/exercise.sql)
- Lời giải và giải thích bẫy: [lab/solution.sql](lab/solution.sql)

Làm xong bài lab, chạy quiz để kiểm tra độ chắc:

```bash
python scripts/quiz.py 40-courses/sql-fundamentals/10-mini-project-payment-ledger/quiz.yml
```

## Tóm tắt

- Chốt **grain** trước khi viết `CREATE TABLE`, lưu tiền bằng `INTEGER` minor units, và dùng bảng `STRICT` kết hợp `NOT NULL`, `UNIQUE`, `CHECK`, `FOREIGN KEY` để chặn dữ liệu bẩn ngay ở ranh giới schema.
- `CHECK (amount > 0)` vẫn cho qua `NULL` (trên cả SQLite lẫn PostgreSQL); `GLOB` chỉ kiểm tra hình dạng chuỗi ngày nên cần kèm `date(col) IS col` trên SQLite để chặn cả ngày tràn như `'2026-02-30'` lẫn ngày ngoài phạm vi trả `NULL` như `'2026-02-32'` hay `'2026-13-01'`.
- Không nạp thẳng dữ liệu thô vào ledger: luôn tách staging không `STRICT`, chuẩn hóa có kiểm soát, nạp idempotent bằng `INSERT ... WHERE ... ON CONFLICT (idempotency_key) DO NOTHING`, và đối chiếu hai chiều `staged = loaded + rejected`.
- Khi tổng `balance` không khớp tổng `transactions`, đừng dừng ở độ lệch toàn cục (lỗi bù trừ dễ che nhau): lọc `status` & kiểm tra `direction`, tìm `duplicate`, tìm `orphan`, rồi tính `diff` theo từng tài khoản.
- Trên Python 3.12+ `sqlite3`, mở với `autocommit=True` (hoặc dùng `setconfig`) để `PRAGMA foreign_keys = ON` thực sự có hiệu lực trước `BEGIN IMMEDIATE`; kiểm tra `rowcount`, `ROLLBACK` khi lỗi, và chạy `PRAGMA foreign_key_check;` (vì `integrity_check` không kiểm tra khóa ngoại).
- Luôn đóng gói báo cáo tỷ lệ vào read-only view với `100.0 * x / NULLIF(y, 0)` và đặt nhánh `WHEN x IS NULL` lên đầu trong `CASE`.

## Tự đúc kết vào hub note

Bạn đã hoàn thành bài 10 (capstone). Hãy quay lại [SQL fundamentals](../../../10-knowledge/data-engineering/sql-fundamentals.md), mục `### 10. Mini project: sổ cái thanh toán`, và tự viết câu trả lời **bằng lời của chính bạn** cho cả 3 câu hỏi:

1. Review grain và các constraint chặn dữ liệu xấu (`'N/A'`, `NULL` trong `CHECK`, orphan row) trên schema của riêng bạn.
2. Quy trình các truy vấn kiểm tra theo thứ tự để khoanh vùng lệch số dư giữa `accounts` và `transactions`.
3. Pre-flight checklist cho script nạp dữ liệu và chuyển tiền đủ rõ để một junior chạy lại an toàn.

Sau khi điền xong các mục `## Lý thuyết`, `## Ví dụ`, và `## Thuật ngữ cần nắm` trong hub note, bạn có thể chạy `/learn audit sql-fundamentals` để tự kiểm tra độ hiểu sâu trước khi sang khoá `sql-for-analytics`.
