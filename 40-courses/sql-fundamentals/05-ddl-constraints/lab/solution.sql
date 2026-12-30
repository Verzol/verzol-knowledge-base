-- Lab 05: lời giải. Chạy sau exercise.sql (cần bảng, index, view và dữ liệu mẫu).
-- Mỗi khối dưới đây được chấm riêng trên một bản sao mới của dữ liệu mẫu.

-- ============================================================================
-- Bài 1. Kết quả mong đợi: 3 dòng theo đúng thứ tự:
--   1 | 250000 | deposit  | positive
--   2 | NULL   | deposit  | null_passed_check
--   5 | 500000 | transfer | positive
-- Giải thích:
-- - Dòng 3 (amount = 0) và dòng 4 (amount = -50000) làm CHECK (amount > 0) trả về 0 (false) nên bị loại.
-- - Dòng 2 (amount = NULL) làm NULL > 0 trả về NULL (unknown); SQLite và PostgreSQL đều KHÔNG coi đó
--   là vi phạm CHECK, nên dòng này vẫn được ghi vào bảng. Muốn chặn NULL phải thêm NOT NULL.
-- - Không dựa vào INSERT OR IGNORE vì nó nuốt lặng lẽ lỗi CHECK/UNIQUE/NOT NULL không cho audit (trong khi
--   UPSERT ON CONFLICT DO NOTHING lại không áp dụng cho CHECK và vẫn báo lỗi). Lọc bằng WHERE rõ ràng hơn.
-- ============================================================================
CREATE TABLE txn_check_only (
  txn_id     INTEGER PRIMARY KEY,
  account_id INTEGER NOT NULL,
  amount     INTEGER CHECK (amount > 0),
  txn_type   TEXT    NOT NULL CHECK (txn_type IN ('deposit', 'withdrawal', 'transfer')),
  txn_date   TEXT    NOT NULL
);

INSERT INTO txn_check_only (txn_id, account_id, amount, txn_type, txn_date)
SELECT txn_id, account_id, amount, txn_type, txn_date
FROM txn_batch
WHERE amount IS NULL OR amount > 0;

SELECT txn_id,
       amount,
       txn_type,
       CASE
         WHEN amount IS NULL THEN 'null_passed_check'
         ELSE 'positive'
       END AS check_outcome
FROM txn_check_only
ORDER BY txn_id;

-- ============================================================================
-- Bài 2. Kết quả mong đợi: 3 dòng theo đúng thứ tự:
--   ordinary      | 3 | 2
--   strict        | 1 | 0
--   without_rowid | 1 | 0
-- Giải thích:
-- - Trên bảng rowid thường (code_ordinary), lỗi lịch sử của SQLite cho phép PRIMARY KEY chứa NULL,
--   và UNIQUE coi hai NULL là khác nhau -> cả hai dòng NULL đều vào được, chỉ dòng 'HN01' thứ hai bị bỏ qua.
-- - Trên bảng STRICT và WITHOUT ROWID, PRIMARY KEY ngầm định NOT NULL -> hai lệnh chèn NULL báo
--   NOT NULL constraint failed (được OR IGNORE bỏ qua), chỉ còn 1 dòng 'HN01'.
-- ============================================================================
CREATE TABLE code_ordinary (code TEXT PRIMARY KEY);
CREATE TABLE code_strict (code TEXT PRIMARY KEY) STRICT;
CREATE TABLE code_without_rowid (code TEXT PRIMARY KEY) WITHOUT ROWID;

INSERT OR IGNORE INTO code_ordinary VALUES (NULL);
INSERT OR IGNORE INTO code_ordinary VALUES (NULL);
INSERT OR IGNORE INTO code_ordinary VALUES ('HN01');
INSERT OR IGNORE INTO code_ordinary VALUES ('HN01');

INSERT OR IGNORE INTO code_strict VALUES (NULL);
INSERT OR IGNORE INTO code_strict VALUES (NULL);
INSERT OR IGNORE INTO code_strict VALUES ('HN01');
INSERT OR IGNORE INTO code_strict VALUES ('HN01');

INSERT OR IGNORE INTO code_without_rowid VALUES (NULL);
INSERT OR IGNORE INTO code_without_rowid VALUES (NULL);
INSERT OR IGNORE INTO code_without_rowid VALUES ('HN01');
INSERT OR IGNORE INTO code_without_rowid VALUES ('HN01');

SELECT 'ordinary' AS table_kind,
       COUNT(*) AS total_rows,
       SUM(CASE WHEN code IS NULL THEN 1 ELSE 0 END) AS null_rows
FROM code_ordinary
UNION ALL
SELECT 'strict',
       COUNT(*),
       SUM(CASE WHEN code IS NULL THEN 1 ELSE 0 END)
FROM code_strict
UNION ALL
SELECT 'without_rowid',
       COUNT(*),
       SUM(CASE WHEN code IS NULL THEN 1 ELSE 0 END)
FROM code_without_rowid
ORDER BY table_kind;

-- ============================================================================
-- Bài 3. Kết quả mong đợi: 1 dòng:
--   5 | 3 | 2 | 3
-- Giải thích:
-- - Khách 204 ('EXT-01') trùng giá trị khác NULL nên bị OR IGNORE bỏ qua.
-- - Khách 205 (NULL) được chèn dù đã có khách 202 (NULL), vì UNIQUE mặc định coi các NULL là khác nhau
--   trên cả SQLite và PostgreSQL (PG 15+ phải viết UNIQUE NULLS NOT DISTINCT nếu muốn tối đa 1 NULL).
-- - Khách 206 ('EXT-03') được chèn bình thường.
-- ============================================================================
INSERT OR IGNORE INTO customer_contacts (customer_id, full_name, external_ref) VALUES
  (204, 'Pham Minh Duc', 'EXT-01'),
  (205, 'Vo Thi Em', NULL),
  (206, 'Hoang Van Hai', 'EXT-03');

SELECT COUNT(*) AS total_rows,
       COUNT(external_ref) AS non_null_refs,
       SUM(CASE WHEN external_ref IS NULL THEN 1 ELSE 0 END) AS null_rows,
       COUNT(DISTINCT external_ref) AS distinct_non_null_refs
FROM customer_contacts;

-- ============================================================================
-- Bài 4. Kết quả mong đợi: 4 dòng theo đúng thứ tự:
--   0 | branch_id   | INTEGER | 0 | NULL   | 1
--   1 | branch_code | TEXT    | 1 | NULL   | 0
--   2 | city        | TEXT    | 1 | NULL   | 0
--   3 | status      | TEXT    | 1 | 'open' | 0
-- Giải thích:
-- - DROP COLUMN legacy_flag chạy được vì cột không có PK, UNIQUE, index, CHECK, FK, trigger hay view phụ thuộc.
-- - ADD COLUMN status chạy được vì NOT NULL đi kèm DEFAULT khác NULL ('open'), không phải CURRENT_TIMESTAMP,
--   và giá trị mặc định 'open' thỏa CHECK (status IN ('open', 'closed')).
-- - Lưu ý: trên bảng thường SQLite, cột INTEGER PRIMARY KEY báo notnull = 0 trong pragma_table_info
--   (trừ khi viết tường minh NOT NULL); dflt_value lưu kèm dấu nháy đơn là 'open'.
-- ============================================================================
ALTER TABLE branches RENAME COLUMN old_city TO city;
ALTER TABLE branches DROP COLUMN legacy_flag;
ALTER TABLE branches ADD COLUMN status TEXT NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'closed'));

SELECT cid,
       name,
       type,
       "notnull" AS is_not_null,
       dflt_value,
       pk
FROM pragma_table_info('branches')
ORDER BY cid;

-- ============================================================================
-- Bài 5. Kết quả mong đợi: 3 dòng theo đúng thứ tự:
--   1004 | -500000 | active  | negative_balance
--   1006 | 2500000 | pending | invalid_status
--   1007 | -200000 | pending | both
-- Giải thích:
-- - 1003 có balance = 0, thỏa mãn balance >= 0 nên KHÔNG nằm trong danh sách vi phạm.
-- - Phải kiểm tra nhánh 'both' đầu tiên trong CASE, nếu không dòng 1007 sẽ bị gán nhầm thành 'negative_balance'.
-- ============================================================================
SELECT account_id,
       balance,
       status,
       CASE
         WHEN balance < 0 AND status NOT IN ('active', 'frozen', 'closed') THEN 'both'
         WHEN balance < 0 THEN 'negative_balance'
         ELSE 'invalid_status'
       END AS violation_reason
FROM accounts
WHERE balance < 0
   OR status NOT IN ('active', 'frozen', 'closed')
ORDER BY account_id;

-- ============================================================================
-- Bài 6. Kết quả mong đợi: 7 dòng theo đúng thứ tự:
--   accounts_rows        | 7
--   active_view_rows     | 3
--   child_fk_intact      | 1
--   fk_violations        | 0
--   has_check_constraint | 1
--   has_customer_index   | 1
--   has_strict           | 1
-- Giải thích bẫy nếu làm sai:
-- - Nếu chạy ALTER TABLE accounts RENAME TO accounts_old trước, SQLite 3.26.0+ tự động viết lại FK của
--   transactions thành REFERENCES "accounts_old" (account_id) và view v_active_accounts thành FROM accounts_old.
--   Khi DROP TABLE accounts_old, cả FK lẫn view đều gãy (child_fk_intact = 0).
-- - Theo đúng 12 bước (tạo new_accounts -> INSERT với column list -> DROP accounts -> RENAME new_accounts
--   -> tạo lại index/view -> foreign_key_check -> COMMIT -> bật lại FK), mọi tham chiếu đều nguyên vẹn.
-- - active_view_rows = 3 gồm tài khoản 1001, 1002 và 1004 (1004 vẫn status 'active', chỉ chuẩn hóa balance về 0;
--   1006 và 1007 chuyển từ 'pending' sang 'frozen').
-- ============================================================================
-- Bước 1: Tắt foreign keys (bắt buộc ngoài transaction)
PRAGMA foreign_keys = OFF;

-- Bước 2: Mở transaction
BEGIN TRANSACTION;

-- Bước 3: Ghi nhận DDL của index, trigger và view liên quan từ sqlite_schema
-- (SELECT type, name, sql FROM sqlite_schema WHERE tbl_name = 'accounts' OR sql LIKE '%accounts%';)

-- Bước 4: Tạo bảng mới new_accounts với STRICT và CHECK constraints
CREATE TABLE new_accounts (
  account_id  INTEGER PRIMARY KEY,
  customer_id INTEGER NOT NULL,
  product     TEXT    NOT NULL,
  balance     INTEGER NOT NULL CHECK (balance >= 0),
  status      TEXT    NOT NULL CHECK (status IN ('active', 'frozen', 'closed')),
  opened_on   TEXT    NOT NULL
) STRICT;

-- Bước 5: Chép dữ liệu với column list tường minh và làm sạch dòng vi phạm
INSERT INTO new_accounts (account_id, customer_id, product, balance, status, opened_on)
SELECT account_id,
       customer_id,
       product,
       CASE WHEN balance < 0 THEN 0 ELSE balance END,
       CASE WHEN status NOT IN ('active', 'frozen', 'closed') THEN 'frozen' ELSE status END,
       opened_on
FROM accounts;

-- Bước 6: Drop view phụ thuộc TRƯỚC khi xóa bảng gốc (SQLite 3.25.0+ sẽ báo lỗi no such table khi RENAME nếu còn view trỏ tới accounts)
DROP VIEW IF EXISTS v_active_accounts;
DROP TABLE accounts;

-- Bước 7: Đổi tên bảng mới về tên gốc
ALTER TABLE new_accounts RENAME TO accounts;

-- Bước 8: Tạo lại index (và trigger nếu có)
CREATE INDEX idx_accounts_customer ON accounts (customer_id);

-- Bước 9: Tạo lại view bị ảnh hưởng (đã drop ở bước 6 từ DDL lưu ở bước 3)
CREATE VIEW v_active_accounts AS
SELECT account_id, customer_id, balance
FROM accounts
WHERE status = 'active';

-- Bước 10: Kiểm tra lại ràng buộc foreign key
PRAGMA foreign_key_check;

-- Bước 11: Commit transaction
COMMIT;

-- Bước 12: Bật lại foreign keys
PRAGMA foreign_keys = ON;

-- Truy vấn kiểm chứng toàn diện sau rebuild
SELECT 'accounts_rows' AS check_name,
       COUNT(*) AS check_value
FROM accounts
UNION ALL
SELECT 'active_view_rows',
       COUNT(*)
FROM v_active_accounts
UNION ALL
SELECT 'child_fk_intact',
       CASE
         WHEN sql LIKE '%REFERENCES accounts (%' AND sql NOT LIKE '%accounts_old%' THEN 1
         ELSE 0
       END
FROM sqlite_schema
WHERE type = 'table' AND name = 'transactions'
UNION ALL
SELECT 'fk_violations',
       COUNT(*)
FROM pragma_foreign_key_check
UNION ALL
SELECT 'has_check_constraint',
       CASE WHEN sql LIKE '%CHECK%' THEN 1 ELSE 0 END
FROM sqlite_schema
WHERE type = 'table' AND name = 'accounts'
UNION ALL
SELECT 'has_customer_index',
       COUNT(*)
FROM sqlite_schema
WHERE type = 'index' AND name = 'idx_accounts_customer'
UNION ALL
SELECT 'has_strict',
       CASE WHEN sql LIKE '%STRICT%' THEN 1 ELSE 0 END
FROM sqlite_schema
WHERE type = 'table' AND name = 'accounts'
ORDER BY check_name;
