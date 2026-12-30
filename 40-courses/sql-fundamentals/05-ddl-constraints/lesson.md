---
title: "DDL và constraints: CREATE, ALTER, DROP"
type: lesson
domain: data-engineering
tags: [sql, sqlite, postgresql, ddl, constraints, check-constraint, unique-constraint, not-null, primary-key, strict-tables, without-rowid, alter-table, drop-table, schema-migration, null-handling, on-conflict, sqlite-schema]
status: growing
confidence: high
lang: vi
created: 2026-12-30
updated: 2026-12-30
sources:
  - "SQLite Documentation - CREATE TABLE (CHECK cast to NUMERIC, NULL/non-zero passes, no subqueries; UNIQUE treats NULLs as distinct; PRIMARY KEY quirk; WITHOUT ROWID): https://www.sqlite.org/lang_createtable.html"
  - "SQLite Documentation - ALTER TABLE (RENAME TABLE/COLUMN, ADD COLUMN restrictions, DROP COLUMN restrictions since 3.35.0, Making Other Kinds Of Table Schema Changes 12-step procedure, PRAGMA legacy_alter_table): https://www.sqlite.org/lang_altertable.html"
  - "SQLite Documentation - DROP TABLE (removes associated indexes and triggers; implicit DELETE when foreign_keys=ON): https://www.sqlite.org/lang_droptable.html"
  - "SQLite Documentation - Quirks, Caveats, and Gotchas In SQLite, section 5 (PRIMARY KEYs can sometimes contain NULLs): https://www.sqlite.org/quirks.html"
  - "SQLite Documentation - STRICT Tables (PRIMARY KEY columns are implicitly NOT NULL; INTEGER PRIMARY KEY vs INT PRIMARY KEY): https://www.sqlite.org/stricttables.html"
  - "SQLite Documentation - The ON CONFLICT Clause (statement-level IGNORE skips CHECK; ABORT for FOREIGN KEY): https://www.sqlite.org/lang_conflict.html"
  - "SQLite Documentation - UPSERT (DO NOTHING/UPDATE does not intervene for NOT NULL, CHECK, or FK): https://www.sqlite.org/lang_upsert.html"
  - "SQLite Documentation - SQLite Foreign Key Support (PRAGMA foreign_keys, PRAGMA foreign_key_check): https://www.sqlite.org/foreignkeys.html"
  - "SQLite Documentation - PRAGMA Statements (table_info, foreign_key_check) & The Schema Table (sqlite_schema / sqlite_master): https://www.sqlite.org/pragma.html"
  - "PostgreSQL Documentation - 5.4 Constraints (CHECK satisfied on true or null, NOT NULL, UNIQUE NULLS NOT DISTINCT in PG15+, PRIMARY KEY): https://www.postgresql.org/docs/current/ddl-constraints.html"
  - "PostgreSQL Documentation - 5.6 Modifying Tables & ALTER TABLE (ADD CONSTRAINT ... NOT VALID, VALIDATE CONSTRAINT): https://www.postgresql.org/docs/current/ddl-alter.html"
  - "PostgreSQL Documentation - CREATE TABLE (GENERATED ... AS IDENTITY) & DROP TABLE (RESTRICT default vs CASCADE): https://www.postgresql.org/docs/current/sql-createtable.html"
related:
  - ../../../10-knowledge/data-engineering/sql-fundamentals.md
  - ../../../20-findings/2026-11-23-postgres-null-in-unique-constraint.md
---
## Mục tiêu bài học

Sau bài học này, bạn có thể:

- Giải thích vì sao `CHECK (amount > 0)` không chặn giá trị `NULL` trên cả SQLite lẫn PostgreSQL (logic ba giá trị), và chỉ ra constraint nào mới chặn được `NULL` (`NOT NULL` hoặc `CHECK (col IS NOT NULL)`; còn `UNIQUE NULLS NOT DISTINCT` trên PostgreSQL 15+ chỉ chặn `NULL` *trùng lặp*, vẫn cho phép tối đa một dòng `NULL`).
- Dự đoán chính xác kết quả khi chạy `INSERT INTO t VALUES (NULL)` hai lần trên bảng thường `CREATE TABLE t(code TEXT PRIMARY KEY)`, trên bảng `STRICT`, trên bảng `WITHOUT ROWID`, và phân biệt với `INTEGER PRIMARY KEY`.
- Phân biệt hành vi `UNIQUE` với `NULL` trên SQLite và PostgreSQL (liên hệ với [Finding về NULL trong UNIQUE trên PostgreSQL](../../../20-findings/2026-11-23-postgres-null-in-unique-constraint.md)), đồng thời hiểu giới hạn của `ON CONFLICT` / `INSERT OR IGNORE` với `CHECK` và `FOREIGN KEY`.
- Nắm rõ những thao tác `ALTER TABLE` nào SQLite hỗ trợ trực tiếp (`RENAME TABLE`, `RENAME COLUMN`, `ADD COLUMN`, `DROP COLUMN`) cùng các điều kiện bị chặn của từng lệnh, và đối chiếu với `ALTER TABLE ... ADD CONSTRAINT ... NOT VALID` của PostgreSQL.
- Review một kế hoạch migration sửa schema trên SQLite theo đúng **12-step procedure** chính thức, chỉ ra lỗi của kiểu `ALTER TABLE accounts RENAME TO accounts_old`, và kiểm chứng lại schema bằng `sqlite_schema`, `pragma_table_info` và `pragma_foreign_key_check`.

## Lý thuyết

### 1. Bức tranh chung: DDL định nghĩa cấu trúc và ràng buộc (constraints)

Ở bài 04, bạn đã thấy `STRICT` (trên SQLite) và static types (trên PostgreSQL) chỉ chặn sai **kiểu dữ liệu**. Chúng không chặn được số tiền âm (`-50000`), trạng thái sai danh mục (`'pending'` khi nghiệp vụ chỉ cho phép `'active'`, `'frozen'`, `'closed'`), mã khách bị trùng, hay giá trị bắt buộc bị bỏ trống (`NULL`). Các luật nghiệp vụ cấp bảng đó là việc của **constraint** khai báo qua DDL (`CREATE TABLE`, `ALTER TABLE`, `DROP TABLE`).

Năm constraint cốt lõi (khác với `FOREIGN KEY` đã học kỹ ở bài 03):

| Constraint | Mục tiêu | Ghi chú hành vi trên SQLite / PostgreSQL |
|---|---|---|
| `NOT NULL` | Chặn giá trị `NULL` | Bắt buộc phải viết tường minh nếu muốn cấm `NULL` |
| `CHECK (expr)` | Kiểm tra điều kiện logic trên mỗi dòng | Chặn khi biểu thức ra sai (`0`/`false`); `NULL` **vẫn lọt qua** |
| `UNIQUE` | Cấm trùng tổ hợp giá trị khác `NULL` | Mặc định cho phép nhiều `NULL` (trừ PG 15+ `NULLS NOT DISTINCT`) |
| `PRIMARY KEY` | Định danh duy nhất mỗi dòng | PostgreSQL và SQLite `STRICT`/`WITHOUT ROWID`: ngầm định `NOT NULL`. SQLite bảng thường: **vẫn cho phép `NULL`** (trừ cột đơn `INTEGER PRIMARY KEY` tự sinh `rowid`) |
| `DEFAULT` | Giá trị mặc định khi `INSERT` bỏ cột đó | Không phải constraint, nhưng gắn chặt với `NOT NULL` khi `ALTER TABLE ... ADD COLUMN` |

### 2. Vì sao `CHECK (amount > 0)` vẫn để `NULL` lọt qua

Theo SQLite Documentation (*CREATE TABLE*, mục CHECK constraints): mỗi khi ghi một dòng mới hoặc cập nhật, biểu thức trong `CHECK` được tính và ép về `NUMERIC` giống `CAST`. Nếu kết quả bằng `0` (hoặc `0.0`), constraint bị vi phạm. **Nếu biểu thức trả về `NULL` hoặc bất kỳ giá trị khác `0` nào, đó không phải vi phạm.**

PostgreSQL Documentation (*Constraints*, mục Check Constraints) dùng đúng quy tắc logic ba giá trị (three-valued logic) đó: *"a check constraint is satisfied if the check expression evaluates to true or the null value."*

Áp dụng với `CHECK (amount > 0)`:

- `amount = 150000`: `150000 > 0` ra `1` (`true`) -> **cho phép**.
- `amount = 0` hoặc `-50000`: biểu thức ra `0` (`false`) -> **bị chặn** (`CHECK constraint failed`).
- `amount = NULL`: `NULL > 0` ra `NULL` (`unknown`) -> **cho phép**.

Vì vậy, muốn chặn cả số không dương lẫn `NULL`, phải khai báo thêm `NOT NULL`:

```sql
amount INTEGER NOT NULL CHECK (amount > 0)
```

(Hoặc `CHECK (amount IS NOT NULL AND amount > 0)`, nhưng `NOT NULL` tường minh hơn, dễ đọc hơn và trên PostgreSQL còn được tối ưu hơn.)

Hai giới hạn quan trọng khác của `CHECK`:

- **Không chứa subquery** trên SQLite (*CREATE TABLE*). Đừng cố viết `CHECK (account_id IN (SELECT id FROM accounts))`; ràng buộc liên bảng phải dùng `FOREIGN KEY` hoặc trigger.
- **Phân biệt 3 cơ chế `ON CONFLICT` / `OR IGNORE` / `UPSERT` với `CHECK`:**
  1. Inline `ON CONFLICT` trong `CREATE TABLE` chỉ được phép gắn trên `UNIQUE`, `NOT NULL` và `PRIMARY KEY` (`lang_createtable.html`).
  2. Statement-level `INSERT OR IGNORE` (`lang_conflict.html`) áp dụng cho `UNIQUE`, `NOT NULL`, **`CHECK`** và `PRIMARY KEY`: trên SQLite 3.49.1, `INSERT OR IGNORE` **bỏ qua lặng lẽ** dòng vi phạm `CHECK` (`changes() = 0`); chỉ `FOREIGN KEY` mới vẫn báo lỗi `ABORT`. (Lưu ý: với lỗi `STRICT` datatype thì bài 04 đã quan sát thấy `OR IGNORE` không nuốt lỗi.)
  3. **`UPSERT` (`INSERT ... ON CONFLICT DO NOTHING / DO UPDATE`)** (`lang_upsert.html`) chỉ xử lý xung đột uniqueness, **không** chặn/bỏ qua lỗi `NOT NULL`, `CHECK` hay `FOREIGN KEY` — câu lệnh vẫn báo lỗi `CHECK constraint failed`.
  Dù `INSERT OR IGNORE` bỏ qua được lỗi `CHECK`, không nên dùng nó để nạp dữ liệu bẩn vì nó nuốt luôn cả lỗi `UNIQUE`/`NOT NULL` ngoài ý muốn mà không cho biết dòng nào rớt. Cách an toàn nhất là lọc tường minh bằng `WHERE` trong `INSERT ... SELECT`.

![NULL handling across SQL constraints in SQLite and PostgreSQL](../../../assets/sql-fundamentals-05-null-and-constraints.png)
<!-- alt: Decision flowchart showing how INSERT value = NULL behaves under different constraints. CHECK (amount > 0) passes because NULL is not 0 or false. Default UNIQUE passes and allows multiple NULLs. Under PRIMARY KEY, an ordinary SQLite rowid table with TEXT PRIMARY KEY allows multiple NULLs due to a legacy quirk, an INTEGER PRIMARY KEY auto-generates the next rowid, and a STRICT or WITHOUT ROWID table rejects NULL because PRIMARY KEY is implicitly NOT NULL. Explicit NOT NULL and PostgreSQL 15 UNIQUE NULLS NOT DISTINCT reject NULL with a constraint error. -->

### 3. `PRIMARY KEY` và `NULL`: lỗi lịch sử của SQLite vs `STRICT` và `WITHOUT ROWID`

Theo chuẩn SQL và PostgreSQL, `PRIMARY KEY` tương đương `UNIQUE` cộng `NOT NULL`. Nhưng trên SQLite, *Quirks, Caveats, and Gotchas In SQLite* (mục 5) ghi rõ: do một lỗi từ những phiên bản đầu được giữ lại để tương thích ngược, **bảng rowid thường của SQLite cho phép `PRIMARY KEY` chứa `NULL`** nếu bạn không viết `NOT NULL`.

Thử chạy hai lần `INSERT INTO t VALUES (NULL)` trên từng kiểu khai báo:

| Khai báo bảng trên SQLite | Kết quả `INSERT` `NULL` hai lần | Số dòng sau 2 lệnh |
|---|---|---|
| `CREATE TABLE t(code TEXT PRIMARY KEY);` | Cả 2 lần đều **thành công** (vì `UNIQUE` coi hai `NULL` là khác nhau) | 2 dòng, đều là `NULL` |
| `CREATE TABLE t(code TEXT NOT NULL PRIMARY KEY);` | Cả 2 lần đều lỗi `NOT NULL constraint failed` | 0 dòng |
| `CREATE TABLE t(code TEXT PRIMARY KEY) STRICT;` | Cả 2 lần đều lỗi `NOT NULL constraint failed` (`STRICT` ngầm định `NOT NULL` cho PK) | 0 dòng |
| `CREATE TABLE t(code TEXT PRIMARY KEY) WITHOUT ROWID;` | Cả 2 lần đều lỗi `NOT NULL constraint failed` (`WITHOUT ROWID` bắt buộc PK là `NOT NULL`) | 0 dòng |
| `CREATE TABLE t(id INTEGER PRIMARY KEY);` | `NULL` được tự đổi thành `rowid` mới (`1`, `2`, ...) | 2 dòng (`1`, `2`) |

Chú ý chi tiết tinh vi từ *STRICT Tables*: trong bảng `STRICT`, mọi cột thuộc `PRIMARY KEY` đều ngầm định `NOT NULL`, **trừ** quy tắc tự sinh của đúng tên kiểu `INTEGER PRIMARY KEY` (alias của `rowid`). Nếu bạn viết `INT PRIMARY KEY` thay vì `INTEGER PRIMARY KEY` trong bảng `STRICT`, đó **không** phải alias của `rowid` nên `INSERT (NULL)` sẽ bị từ chối bằng lỗi `NOT NULL constraint failed`. Trên PostgreSQL, khóa chính tự tăng chuẩn là `GENERATED ALWAYS AS IDENTITY` hoặc `GENERATED BY DEFAULT AS IDENTITY` (xem bài 07 để so sánh với `AUTOINCREMENT`).

### 4. `UNIQUE` và `NULL`: SQLite, PostgreSQL và `NULLS NOT DISTINCT`

Cả SQLite (*CREATE TABLE*) lẫn PostgreSQL mặc định coi mọi giá trị `NULL` là **khác nhau** (`distinct`) khi kiểm tra `UNIQUE`. Vì thế, cột `external_ref TEXT UNIQUE` vẫn nhận nhiều dòng có `external_ref = NULL`. Điều này đúng về mặt chuẩn SQL (vì `NULL` nghĩa là "chưa biết"), nhưng thường gây bất ngờ khi team mong muốn "chỉ tối đa một khách chưa có mã ngoài".

Cách kiểm soát:

- Nếu nghiệp vụ bắt buộc có giá trị: thêm `NOT NULL UNIQUE`.
- Trên **PostgreSQL 15+**: dùng `UNIQUE NULLS NOT DISTINCT` để coi hai `NULL` là trùng và chỉ cho phép tối đa một dòng `NULL` (xem thêm ví dụ chạy thật tại [Finding: NULL trong UNIQUE constraint của PostgreSQL](../../../20-findings/2026-11-23-postgres-null-in-unique-constraint.md)).
- Trên **SQLite**: chưa có cú pháp `NULLS NOT DISTINCT`. Nếu thực sự cần cho phép tối đa một dòng `NULL` trong khi vẫn giữ cột nullable, có thể kết hợp hai partial unique index: `CREATE UNIQUE INDEX idx_ref_nn ON t(external_ref) WHERE external_ref IS NOT NULL;` và `CREATE UNIQUE INDEX idx_ref_one_null ON t(1) WHERE external_ref IS NULL;` (chỉ `WHERE external_ref IS NOT NULL` không đủ vì nó vẫn cho nhiều `NULL`), hoặc dùng trigger (sẽ học index ở bài 09).

Lưu ý khi migrate giữa các engine: SQL Server mặc định chỉ cho phép **một** `NULL` trong cột `UNIQUE`, còn SQLite, PostgreSQL (mặc định) và MySQL cho phép nhiều `NULL`.

### 5. `CREATE`, `ALTER`, `DROP` và giới hạn của SQLite

#### `ALTER TABLE` trực tiếp được hỗ trợ trên SQLite

Theo *ALTER TABLE* (`lang_altertable.html`), SQLite chỉ hỗ trợ 4 lệnh sửa schema trực tiếp:

1. `ALTER TABLE old_name RENAME TO new_name;` (tự cập nhật tham chiếu trong view/trigger từ 3.25.0, và trong foreign key bất kể `PRAGMA foreign_keys` từ 3.26.0).
2. `ALTER TABLE t RENAME COLUMN old_col TO new_col;` (từ 3.25.0).
3. `ALTER TABLE t ADD COLUMN col_def;` với các **giới hạn chặt**:
   - Không được là `PRIMARY KEY` hoặc có `UNIQUE`.
   - Không được có `DEFAULT CURRENT_TIME`, `DEFAULT CURRENT_DATE`, `DEFAULT CURRENT_TIMESTAMP` hoặc biểu thức trong ngoặc `(...)`.
   - Nếu có `NOT NULL`, **bắt buộc** phải có `DEFAULT` khác `NULL` (để điền cho các dòng cũ).
   - Nếu `PRAGMA foreign_keys = ON` và có `REFERENCES`, cột mới **bắt buộc** có giá trị mặc định là `NULL` (tức không đặt `DEFAULT`, hoặc viết `DEFAULT NULL`).
   - Không được là `GENERATED ALWAYS ... STORED` (`VIRTUAL` thì được).
   - Nếu có `CHECK`, SQLite kiểm tra mọi dòng cũ (từ 3.37.0) nên thời gian tỷ lệ với số dòng và sẽ lỗi nếu dòng cũ vi phạm.
   - Trên bảng `STRICT`, cột thêm mới cũng phải dùng một trong sáu kiểu được phép (`INT`, `INTEGER`, `REAL`, `TEXT`, `BLOB`, `ANY`).
4. `ALTER TABLE t DROP COLUMN col_name;` (từ 3.35.0), **bị chặn** nếu cột đó:
   - Là `PRIMARY KEY` hoặc một phần của nó; có `UNIQUE` hoặc đang được đánh index.
   - Nằm trong mệnh đề `WHERE` của partial index, trong `CHECK` (cấp bảng hoặc gắn cột khác), trong biểu thức của generated column.
   - Được tham chiếu bởi `FOREIGN KEY`, trigger hoặc view.

SQLite **không** hỗ trợ sửa trực tiếp kiểu cột, thêm/xóa `CHECK`/`UNIQUE`/`PRIMARY KEY` hay `FOREIGN KEY` trên cột có sẵn bằng `ALTER TABLE`. (Và sẽ gặp lại ở bài 06: khi thêm cột mới bằng `ADD COLUMN`, mọi câu `INSERT INTO t VALUES (...)` không ghi danh sách cột sẽ gãy hoặc ghi lệch cột.)

#### Đối chiếu với PostgreSQL

- PostgreSQL hỗ trợ đầy đủ `ALTER TABLE ... ALTER COLUMN ... TYPE`, `SET/DROP NOT NULL`, `ADD CONSTRAINT`, `DROP CONSTRAINT`.
- Khi thêm `CHECK` hoặc `FOREIGN KEY` lên bảng lớn ở production, PostgreSQL hỗ trợ **`NOT VALID`** để không phải quét toàn bộ dữ liệu cũ ngay trong lúc giữ khoá mạnh (`ADD CONSTRAINT ... NOT VALID` chỉ giữ khoá metadata ngắn hạn: `ACCESS EXCLUSIVE` cho `CHECK` hoặc `SHARE ROW EXCLUSIVE` cho `FOREIGN KEY`):
  ```sql
  ALTER TABLE accounts
    ADD CONSTRAINT chk_balance_nonneg CHECK (balance >= 0) NOT VALID;
  ALTER TABLE accounts VALIDATE CONSTRAINT chk_balance_nonneg;
  ```
  `NOT VALID` áp luật ngay cho dòng mới/cập nhật, sau đó `VALIDATE CONSTRAINT` (giữ `SHARE UPDATE EXCLUSIVE`) kiểm tra dòng cũ mà không chặn các lệnh `SELECT`/`INSERT`/`UPDATE`/`DELETE` đồng thời.

#### `DROP TABLE`

- **SQLite** (*DROP TABLE*): xóa bảng đồng thời xóa mọi index và trigger gắn với bảng đó (view tham chiếu bảng không bị xóa tự động, nhưng sẽ lỗi khi truy vấn). Khi `PRAGMA foreign_keys = ON`, SQLite chạy một `DELETE` ngầm trước khi xóa; nếu còn bảng con trỏ tới, lệnh `DROP TABLE` bị từ chối với lỗi foreign key (trừ khi FK khai báo `ON DELETE CASCADE` hoặc `SET NULL`, khi đó `DELETE` ngầm sẽ thực thi các hành động đó). SQLite **không có** cú pháp `DROP TABLE ... CASCADE`.
- **PostgreSQL**: mặc định là `RESTRICT` (từ chối nếu còn view hoặc FK phụ thuộc). Thêm `CASCADE` sẽ tự động xóa view phụ thuộc và **xóa ràng buộc foreign key** trên bảng con (không xóa bảng con).

### 6. Quy trình 12 bước (12-step procedure) khi sửa schema trên SQLite

Mỗi khi cần thay đổi kiểu cột, thêm/xóa `CHECK`/`UNIQUE`/`PK`, hoặc bật `STRICT` cho bảng đã có dữ liệu trên SQLite, bạn phải rebuild bảng theo đúng 12 bước trong `lang_altertable.html` (*Making Other Kinds Of Table Schema Changes*):

1. Tắt foreign key (nếu đang bật): `PRAGMA foreign_keys = OFF;` (phải chạy **ngoài** transaction).
2. Mở transaction: `BEGIN TRANSACTION;`.
3. Lưu lại toàn bộ định nghĩa index, trigger và view liên quan đến bảng `X` từ `sqlite_schema` (tên cũ là `sqlite_master`, vẫn được hỗ trợ làm alias): `SELECT type, name, sql FROM sqlite_schema WHERE tbl_name = 'X';` (và kiểm tra view/trigger ở bảng khác có nhắc tới `X`).
4. Tạo bảng mới với tên tạm: `CREATE TABLE new_X (...);`.
5. Chép dữ liệu từ `X` sang `new_X` với **column list tường minh** (làm sạch dữ liệu nếu thêm constraint mới): `INSERT INTO new_X (col1, col2, ...) SELECT ... FROM X;`.
6. Xóa bảng cũ: `DROP TABLE X;` (mọi index và trigger gắn với `X` bị xóa theo).
7. Đổi tên bảng mới thành tên cũ: `ALTER TABLE new_X RENAME TO X;`.
8. Tạo lại các index và trigger đã lưu ở bước 3 (`CREATE INDEX`, `CREATE TRIGGER`).
9. Nếu có view tham chiếu `X` bị ảnh hưởng, xóa và tạo lại (`DROP VIEW` rồi `CREATE VIEW`).
10. Kiểm tra lại toàn vẹn tham chiếu (nếu ban đầu FK bật): `PRAGMA foreign_key_check;`.
11. `COMMIT;` (hoặc `ROLLBACK;` nếu có bước nào sai).
12. Bật lại foreign key (nếu ban đầu FK bật): `PRAGMA foreign_keys = ON;`.

![SQLite 12-step table rebuild procedure](../../../assets/sql-fundamentals-05-sqlite-12-step-rebuild.png)

> **Lưu ý thực thi quan trọng trên SQLite 3.25.0+ (bao gồm 3.49.1):** Mặc dù `lang_altertable.html` ghi `DROP VIEW` ở bước 9 sau bước 7, nếu database đang có **view** tham chiếu tới bảng `X` (như `v_active_accounts` trong lab), bước 7 (`ALTER TABLE new_X RENAME TO X`) sẽ kiểm tra lại mọi view/trigger hiện có và **báo lỗi `no such table: main.X`**. Để chạy thành công, hãy chạy `DROP VIEW` **trước** bước 6 (`DROP TABLE X`) dựa trên DDL đã lưu ở bước 3 rồi `CREATE VIEW` lại ở bước 9 (hoặc tạm bật `PRAGMA legacy_alter_table = ON` quanh bước 6–7 rồi tắt lại sau bước 7).
<!-- alt: Diagram of SQLite's 12-step table rebuild procedure grouped into three phases: Prepare (disable foreign keys, begin transaction, save schema from sqlite_schema), Rebuild and swap (create new_X, copy data with explicit column list, drop X, rename new_X to X), and Restore and verify (recreate indexes and triggers, drop and recreate affected views, run PRAGMA foreign_key_check, commit, re-enable foreign keys). A dashed warning points out the anti-pattern of renaming X to X_old first, which rewrites foreign keys, views, and triggers to X_old. -->

#### Review kế hoạch migration lỗi: `ALTER TABLE accounts RENAME TO accounts_old`

Xét kế hoạch migration thường gặp này:

```sql
ALTER TABLE accounts RENAME TO accounts_old;
CREATE TABLE accounts (... CHECK ...);
INSERT INTO accounts SELECT * FROM accounts_old;
DROP TABLE accounts_old;
```

So với 12-step procedure, kế hoạch này sai ở nhiều điểm chí mạng:

| Lỗi trong kế hoạch | Chuyện gì sẽ hỏng |
|---|---|
| Đổi tên bảng cũ `accounts` thành `accounts_old` ngay từ đầu (sai bước 4-7) | Từ SQLite 3.25.0/3.26.0, `RENAME TO` tự động viết lại mọi tham chiếu trong **view, trigger và foreign key** của bảng con (ví dụ `transactions.account_id REFERENCES accounts` bị sửa âm thầm thành `REFERENCES accounts_old`). Khi chạy `DROP TABLE accounts_old`, toàn bộ FK, view và trigger đó trở thành tham chiếu gãy |
| Không chạy `PRAGMA foreign_keys = OFF` và không kiểm tra `PRAGMA foreign_key_check` (thiếu bước 1, 10, 12) | Nếu FK đang bật, `DROP TABLE accounts_old` bị chặn (vì `transactions` giờ đang trỏ tới `accounts_old`!). Nếu FK đang tắt, lỗi hỏng FK không bị phát hiện |
| Không bọc trong `BEGIN TRANSACTION; ... COMMIT;` (thiếu bước 2, 11) | Nếu `INSERT` lỗi giữa chừng vì một dòng cũ vi phạm `CHECK`, database kẹt ở trạng thái nửa vời (`accounts_old` còn đó, `accounts` rỗng) |
| Dùng `INSERT INTO accounts SELECT *` không ghi rõ column list (sai bước 5) | Dễ lệch thứ tự cột hoặc gãy ngay khi schema mới thêm/đổi/xóa cột |
| Không lưu và tạo lại index, trigger, view (thiếu bước 3, 8, 9) | `DROP TABLE accounts_old` xóa sạch mọi index và trigger cũ gắn với bảng; hiệu năng truy vấn tụt và các trigger audit biến mất âm thầm |

*Lưu ý từ `lang_altertable.html`:* `PRAGMA legacy_alter_table = ON` chỉ được tài liệu nhắc như một công tắc tương thích cũ để tắt tính năng tự viết lại tên bảng (hữu ích nếu tạm bật quanh bước 6–7 khi còn view phụ thuộc, nhưng nhớ tắt lại). Cách chuẩn và an toàn nhất vẫn là **`CREATE TABLE new_X` -> (`DROP VIEW` nếu có) -> `DROP TABLE X` -> `ALTER TABLE new_X RENAME TO X` -> `CREATE VIEW` lại**.

## Ví dụ

### Ví dụ 1: `CHECK (amount > 0)` vẫn nhận `NULL`, và `INSERT OR IGNORE` vs `UPSERT` với `CHECK`

```sql
DROP TABLE IF EXISTS txn_check_demo;
CREATE TABLE txn_check_demo (
  txn_id INTEGER PRIMARY KEY,
  amount INTEGER CHECK (amount > 0) -- cố ý chưa có NOT NULL
);

INSERT INTO txn_check_demo (txn_id, amount) VALUES (1, 150000), (2, NULL);
SELECT txn_id, amount, typeof(amount) AS amount_type
FROM txn_check_demo
ORDER BY txn_id;
```

Kết quả (2 dòng, không có lỗi):

```text
1 | 150000 | integer
2 | NULL   | null
```

Bẫy đi kèm (đã chạy thử trên SQLite 3.49.1):
- `INSERT OR IGNORE INTO txn_check_demo (txn_id, amount) VALUES (3, 0);` **bỏ qua lặng lẽ** dòng `3` (`changes() = 0`), không báo lỗi (`lang_conflict.html`). Rủi ro là nó nuốt luôn cả các lỗi `UNIQUE`/`NOT NULL` ngoài ý muốn.
- `INSERT INTO txn_check_demo (txn_id, amount) VALUES (3, 0) ON CONFLICT DO NOTHING;` (cú pháp `UPSERT`, `lang_upsert.html`) **vẫn báo lỗi** `CHECK constraint failed: amount > 0` vì `UPSERT` không can thiệp vào lỗi `CHECK`, `NOT NULL` hay `FOREIGN KEY`.
Muốn kiểm soát tường minh, luôn lọc bằng `WHERE` trong `INSERT ... SELECT` và thêm `NOT NULL` cạnh `CHECK`: `amount INTEGER NOT NULL CHECK (amount > 0)`.

### Ví dụ 2: `TEXT PRIMARY KEY` với `INSERT` hai lần `NULL`

```sql
DROP TABLE IF EXISTS t_ord;
DROP TABLE IF EXISTS t_strict;
DROP TABLE IF EXISTS t_wor;

CREATE TABLE t_ord (code TEXT PRIMARY KEY);
CREATE TABLE t_strict (code TEXT PRIMARY KEY) STRICT;
CREATE TABLE t_wor (code TEXT PRIMARY KEY) WITHOUT ROWID;

INSERT OR IGNORE INTO t_ord VALUES (NULL);
INSERT OR IGNORE INTO t_ord VALUES (NULL);
INSERT OR IGNORE INTO t_strict VALUES (NULL);
INSERT OR IGNORE INTO t_strict VALUES (NULL);
INSERT OR IGNORE INTO t_wor VALUES (NULL);
INSERT OR IGNORE INTO t_wor VALUES (NULL);

SELECT 'ordinary' AS kind, COUNT(*) AS rows FROM t_ord
UNION ALL
SELECT 'strict', COUNT(*) FROM t_strict
UNION ALL
SELECT 'without_rowid', COUNT(*) FROM t_wor;
```

Kết quả (3 dòng):

```text
ordinary      | 2
strict        | 0
without_rowid | 0
```

Nếu bỏ `OR IGNORE` và chạy `INSERT INTO t_strict VALUES (NULL);`, SQLite báo lỗi `NOT NULL constraint failed: t_strict.code`. Ở bảng thường `t_ord`, không có lỗi nào được báo và bảng chứa tới hai khóa chính là `NULL`.

### Ví dụ 3: Bằng chứng `ALTER TABLE accounts RENAME TO accounts_old` làm hỏng foreign key

```sql
PRAGMA foreign_keys = OFF;
DROP TABLE IF EXISTS transactions_demo;
DROP TABLE IF EXISTS accounts_demo;

CREATE TABLE accounts_demo (
  account_id INTEGER PRIMARY KEY,
  balance    INTEGER NOT NULL
);
CREATE TABLE transactions_demo (
  txn_id     INTEGER PRIMARY KEY,
  account_id INTEGER NOT NULL REFERENCES accounts_demo (account_id)
);

-- Migration sai: đổi tên bảng cũ trước
ALTER TABLE accounts_demo RENAME TO accounts_demo_old;

SELECT name, sql
FROM sqlite_schema
WHERE type = 'table' AND name = 'transactions_demo';
```

Kết quả trên SQLite 3.26.0+ (bao gồm 3.49.1):

```text
transactions_demo | CREATE TABLE transactions_demo (
  txn_id     INTEGER PRIMARY KEY,
  account_id INTEGER NOT NULL REFERENCES "accounts_demo_old" (account_id)
)
```

Chỉ sau một lệnh `RENAME TO`, `transactions_demo` đã bị sửa âm thầm sang trỏ vào `accounts_demo_old`! Cách sửa: không bao giờ đổi tên bảng gốc; tạo `new_accounts_demo`, copy dữ liệu với column list tường minh, `DROP TABLE accounts_demo`, rồi `ALTER TABLE new_accounts_demo RENAME TO accounts_demo` bên trong transaction theo đủ 12 bước.

## Lab

Thực hành 6 bài tăng dần (từ `CHECK` + `NULL`, `PRIMARY KEY` trên bảng thường vs `STRICT` vs `WITHOUT ROWID`, `UNIQUE` + `NULL`, `ALTER TABLE` trực tiếp + `pragma_table_info`, pre-migration audit dữ liệu vi phạm, đến rebuild bảng `accounts` theo đủ 12 bước có index, view và FK):

- Đề bài và dữ liệu mẫu: [lab/exercise.sql](lab/exercise.sql)
- Lời giải và kết quả mong đợi: [lab/solution.sql](lab/solution.sql)

Chạy kiểm tra trắc nghiệm cuối bài:

```bash
python scripts/quiz.py 40-courses/sql-fundamentals/05-ddl-constraints/quiz.yml
```

## Tóm tắt

- `CHECK (expr)` chỉ chặn dòng khi biểu thức ra sai (`0`/`false`); `NULL` trả về `unknown` nên **vẫn lọt qua**. Chặn `NULL` phải dùng `NOT NULL`.
- Trên SQLite, bảng rowid thường có `TEXT PRIMARY KEY` (thiếu `NOT NULL`) vẫn cho phép chèn nhiều `NULL`. Bật `STRICT`, dùng `WITHOUT ROWID` hoặc khai báo `NOT NULL` tường minh để chặn. `INTEGER PRIMARY KEY` là ngoại lệ tự sinh `rowid` (còn `INT PRIMARY KEY` trong `STRICT` thì không).
- Mặc định `UNIQUE` trên cả SQLite và PostgreSQL coi các `NULL` là khác nhau. Từ PostgreSQL 15, dùng `UNIQUE NULLS NOT DISTINCT` nếu chỉ muốn tối đa một `NULL`.
- `INSERT OR IGNORE` bỏ qua lỗi `UNIQUE`, `NOT NULL`, `PRIMARY KEY` và `CHECK` (chỉ `ABORT` với `FOREIGN KEY`); ngược lại `UPSERT` (`INSERT ... ON CONFLICT DO NOTHING`) chỉ xử lý uniqueness và **vẫn lỗi** với `CHECK`, `NOT NULL`, `FOREIGN KEY`. Inline `ON CONFLICT` trong `CREATE TABLE` không dùng được cho `CHECK` hay `FOREIGN KEY`.
- SQLite hỗ trợ trực tiếp `RENAME TABLE`, `RENAME COLUMN`, `ADD COLUMN` (nhiều giới hạn về `NOT NULL`, `DEFAULT`, `UNIQUE`, `PK`, `REFERENCES`) và `DROP COLUMN` (bị chặn khi còn constraint, index, view, trigger phụ thuộc).
- Để đổi constraint hoặc kiểu cột trên SQLite, luôn theo đúng **12-step procedure** (`CREATE TABLE new_X` -> `INSERT` với column list -> `DROP TABLE X` -> `RENAME new_X TO X`, bọc transaction, lưu/tạo lại index/trigger/view, chạy `PRAGMA foreign_key_check`), tuyệt đối không đổi tên bảng cũ trước.

## Tự đúc kết vào hub note

Bạn đã có đủ dữ liệu kiểm chứng để tự viết câu trả lời **bằng lời của chính mình** cho cả 3 câu hỏi ở mục `### 5. DDL và constraints: CREATE, ALTER, DROP` trong [sql-fundamentals.md](../../../10-knowledge/data-engineering/sql-fundamentals.md):

- Câu 1: Hành vi của `CHECK (amount > 0)` khi `amount = NULL` và constraint nào mới chặn được `NULL`.
- Câu 2: Kết quả `INSERT INTO t VALUES (NULL)` hai lần trên bảng thường `TEXT PRIMARY KEY` so với bảng `STRICT` (và bổ sung nếu nhớ thêm `WITHOUT ROWID` / `INTEGER PRIMARY KEY`).
- Câu 3 (L5): Đánh giá kế hoạch migration `ALTER TABLE accounts RENAME TO accounts_old` theo 12-step procedure của SQLite và liệt kê những thứ có thể hỏng.
