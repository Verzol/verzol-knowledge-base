-- Lab 05: DDL và constraints: CREATE, ALTER, DROP
--
-- Bối cảnh: Bạn là data engineer ở một ngân hàng bán lẻ. Database có bảng tài khoản cũ (accounts)
-- chưa có CHECK constraint (nhưng đã có index, view và bảng con transactions tham chiếu qua FK),
-- bảng chi nhánh (branches), bảng liên hệ khách hàng có UNIQUE (customer_contacts), và một lô giao
-- dịch chờ nạp chứa cả NULL, 0 và số âm (txn_batch). Bạn sẽ kiểm tra hành vi của CHECK/PK/UNIQUE
-- với NULL, sửa schema bằng ALTER TABLE, kiểm toán dữ liệu bẩn và rebuild bảng theo 12 bước.
--
-- File này chỉ tạo bảng, index, view và nạp dữ liệu mẫu.
-- Chạy trên SQLite 3.37.0+ (cần DROP COLUMN 3.35.0+ và STRICT 3.37.0+):
--   sqlite3 lab05.db < exercise.sql   rồi mở: sqlite3 lab05.db
-- Dữ liệu giả lập, không phải dữ liệu thật. Mỗi bài được chấm trên một database mới.

DROP VIEW IF EXISTS v_active_accounts;
DROP TABLE IF EXISTS transactions;
DROP TABLE IF EXISTS accounts;
DROP TABLE IF EXISTS branches;
DROP TABLE IF EXISTS customer_contacts;
DROP TABLE IF EXISTS txn_batch;

-- Bảng accounts: mỗi dòng là một tài khoản (schema cũ chưa có CHECK và chưa bật STRICT).
CREATE TABLE accounts (
  account_id  INTEGER PRIMARY KEY,  -- mã tài khoản, 1001 đến 1007
  customer_id INTEGER NOT NULL,     -- mã khách hàng sở hữu tài khoản
  product     TEXT    NOT NULL,     -- sản phẩm: 'current' hoặc 'savings'
  balance     INTEGER NOT NULL,     -- số dư hiện tại, VND (dữ liệu cũ lọt vài số âm)
  status      TEXT    NOT NULL,     -- trạng thái chuẩn: 'active', 'frozen', 'closed' (dữ liệu cũ lọt 'pending')
  opened_on   TEXT    NOT NULL      -- ngày mở tài khoản, 'YYYY-MM-DD'
);

CREATE INDEX idx_accounts_customer ON accounts (customer_id);

CREATE VIEW v_active_accounts AS
SELECT account_id, customer_id, balance
FROM accounts
WHERE status = 'active';

INSERT INTO accounts (account_id, customer_id, product, balance, status, opened_on) VALUES
  (1001, 201, 'current',  15000000, 'active',  '2025-01-10'),
  (1002, 201, 'savings',  50000000, 'active',  '2025-03-15'),
  (1003, 202, 'current',         0, 'frozen',  '2025-05-01'),
  (1004, 203, 'current',   -500000, 'active',  '2025-07-20'),
  (1005, 204, 'savings',   8000000, 'closed',  '2024-11-05'),
  (1006, 205, 'current',   2500000, 'pending', '2026-01-12'),
  (1007, 206, 'savings',   -200000, 'pending', '2026-02-01');

-- Bảng transactions: mỗi dòng là một giao dịch đã hạch toán, có FK trỏ tới accounts.
CREATE TABLE transactions (
  txn_id     INTEGER PRIMARY KEY,                                    -- mã giao dịch
  account_id INTEGER NOT NULL REFERENCES accounts (account_id),      -- tài khoản phát sinh (FK trỏ về accounts)
  amount     INTEGER NOT NULL,                                       -- số tiền giao dịch, VND
  txn_date   TEXT    NOT NULL                                        -- ngày giao dịch, 'YYYY-MM-DD'
);

INSERT INTO transactions (txn_id, account_id, amount, txn_date) VALUES
  (1, 1001, 2000000, '2026-02-01'),
  (2, 1001,  500000, '2026-02-05'),
  (3, 1002, 1000000, '2026-02-10'),
  (4, 1005,  300000, '2026-02-12');

-- Bảng branches: mỗi dòng là một chi nhánh cần cập nhật schema bằng ALTER TABLE.
CREATE TABLE branches (
  branch_id   INTEGER PRIMARY KEY,    -- mã định danh chi nhánh
  branch_code TEXT    NOT NULL UNIQUE,-- mã nghiệp vụ: 'HN01', 'DN01', 'HCM01'
  old_city    TEXT    NOT NULL,       -- tên thành phố (cần đổi tên cột thành city)
  legacy_flag INTEGER DEFAULT 0       -- cờ cũ không còn dùng (cần xóa bằng DROP COLUMN)
);

INSERT INTO branches (branch_id, branch_code, old_city, legacy_flag) VALUES
  (1, 'HN01',  'Ha Noi',      0),
  (2, 'DN01',  'Da Nang',     1),
  (3, 'HCM01', 'Ho Chi Minh', 0);

-- Bảng customer_contacts: mỗi dòng là thông tin ánh xạ khách hàng với hệ thống ngoài.
CREATE TABLE customer_contacts (
  customer_id  INTEGER PRIMARY KEY,   -- mã khách hàng
  full_name    TEXT    NOT NULL,      -- họ tên giả lập
  external_ref TEXT    UNIQUE         -- mã tham chiếu hệ thống ngoài; NULL = chưa đồng bộ
);

INSERT INTO customer_contacts (customer_id, full_name, external_ref) VALUES
  (201, 'Nguyen Van An',  'EXT-01'),
  (202, 'Tran Thi Bich',  NULL),
  (203, 'Le Hoang Cuong', 'EXT-02');

-- Bảng txn_batch: mỗi dòng là một bản ghi giao dịch từ file đối tác gửi, chưa kiểm tra CHECK.
CREATE TABLE txn_batch (
  txn_id     INTEGER PRIMARY KEY,     -- mã giao dịch trong lô
  account_id INTEGER NOT NULL,        -- mã tài khoản
  amount     INTEGER,                 -- số tiền VND; có thể là NULL, 0 hoặc số âm
  txn_type   TEXT    NOT NULL,        -- loại giao dịch: 'deposit', 'withdrawal', 'transfer'
  txn_date   TEXT    NOT NULL         -- ngày giao dịch, 'YYYY-MM-DD'
);

INSERT INTO txn_batch (txn_id, account_id, amount, txn_type, txn_date) VALUES
  (1, 1001,  250000, 'deposit',    '2026-03-01'),
  (2, 1001,    NULL, 'deposit',    '2026-03-02'),
  (3, 1002,       0, 'withdrawal', '2026-03-03'),
  (4, 1002,  -50000, 'deposit',    '2026-03-04'),
  (5, 1003,  500000, 'transfer',   '2026-03-05');

-- Bài 1 (CHECK (amount > 0) và NULL):
-- Tình huống: Bạn tạo bảng đích có CHECK (amount > 0) nhưng quên NOT NULL, rồi nạp tất cả các dòng
-- trong txn_batch thỏa mãn CHECK để chứng minh rằng NULL vẫn lọt qua được.
-- Bảng: txn_batch; tạo mới txn_check_only (txn_id INTEGER PRIMARY KEY, account_id INTEGER NOT NULL, amount INTEGER CHECK (amount > 0), txn_type TEXT NOT NULL CHECK (txn_type IN ('deposit', 'withdrawal', 'transfer')), txn_date TEXT NOT NULL)
-- Cột kết quả (đúng thứ tự):
--   - txn_id
--   - amount
--   - txn_type
--   - check_outcome = 'null_passed_check' nếu amount IS NULL, ngược lại 'positive'
-- Điều kiện: nạp vào txn_check_only mọi dòng từ txn_batch không vi phạm CHECK (amount > 0), rồi truy vấn toàn bộ txn_check_only.
-- Sắp xếp: txn_id tăng dần.
-- Lưu ý: không dựa vào INSERT OR IGNORE vì nó nuốt lặng lẽ mọi lỗi CHECK/UNIQUE/NOT NULL khiến khó audit dòng rớt (còn UPSERT ON CONFLICT DO NOTHING không xử lý CHECK); hãy lọc bằng WHERE amount IS NULL OR amount > 0 khi nạp.


-- Bài 2 (PRIMARY KEY chứa NULL: bảng thường vs STRICT vs WITHOUT ROWID):
-- Tình huống: Bạn kiểm chứng xem khi chèn hai dòng NULL và hai dòng 'HN01' bằng INSERT OR IGNORE,
-- bảng nào giữ lại cả hai dòng NULL trong cột code TEXT PRIMARY KEY.
-- Bảng: tạo mới 3 bảng cùng một cột code TEXT PRIMARY KEY:
--   1) code_ordinary (bảng thường)
--   2) code_strict (bảng STRICT)
--   3) code_without_rowid (bảng WITHOUT ROWID)
-- Cột kết quả (đúng thứ tự):
--   - table_kind = 'ordinary', 'strict' hoặc 'without_rowid'
--   - total_rows = tổng số dòng còn trong bảng
--   - null_rows = số dòng có code IS NULL
-- Điều kiện: với MỖI bảng, chạy đúng 4 câu INSERT OR IGNORE theo thứ tự: (NULL), (NULL), ('HN01'), ('HN01'). Sau đó ghép kết quả bằng UNION ALL.
-- Sắp xếp: table_kind tăng dần.


-- Bài 3 (UNIQUE với nhiều NULL):
-- Tình huống: Hệ thống gửi thêm 3 khách hàng vào customer_contacts bằng INSERT OR IGNORE để bỏ qua mã trùng;
-- bạn kiểm tra xem cột external_ref UNIQUE có chặn dòng thứ hai mang NULL hay không.
-- Bảng: customer_contacts
-- Cột kết quả (đúng thứ tự):
--   - total_rows = COUNT(*)
--   - non_null_refs = COUNT(external_ref)
--   - null_rows = số dòng có external_ref IS NULL
--   - distinct_non_null_refs = COUNT(DISTINCT external_ref)
-- Điều kiện: chạy INSERT OR IGNORE INTO customer_contacts (customer_id, full_name, external_ref) VALUES
--   1) (204, 'Pham Minh Duc', 'EXT-01')
--   2) (205, 'Vo Thi Em', NULL)
--   3) (206, 'Hoang Van Hai', 'EXT-03')
--   rồi trả về đúng 1 dòng thống kê toàn bảng customer_contacts.
-- Sắp xếp: không cần (kết quả đúng 1 dòng).


-- Bài 4 (ALTER TABLE trực tiếp và kiểm tra bằng pragma_table_info):
-- Tình huống: Đội vận hành cần đổi tên cột old_city thành city, xóa cột legacy_flag không còn dùng,
-- và thêm cột status (chỉ nhận 'open' hoặc 'closed', mặc định 'open', không được NULL) trên bảng branches.
-- Bảng: branches
-- Cột kết quả (đúng thứ tự):
--   - cid
--   - name
--   - type
--   - is_not_null = cột "notnull" của pragma_table_info('branches')
--   - dflt_value
--   - pk
-- Điều kiện: thực hiện lần lượt 3 lệnh ALTER TABLE trên branches:
--   1) RENAME COLUMN old_city TO city
--   2) DROP COLUMN legacy_flag
--   3) ADD COLUMN status TEXT NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'closed'))
--   rồi đọc metadata bằng SELECT ... FROM pragma_table_info('branches').
-- Sắp xếp: cid tăng dần.


-- Bài 5 (Kiểm toán dữ liệu vi phạm trước khi thêm CHECK constraint):
-- Tình huống: Trước khi rebuild bảng accounts để bật CHECK (balance >= 0) và
-- CHECK (status IN ('active', 'frozen', 'closed')), bạn phải liệt kê mọi tài khoản hiện có sẽ làm migration thất bại.
-- Bảng: accounts
-- Cột kết quả (đúng thứ tự):
--   - account_id
--   - balance
--   - status
--   - violation_reason = 'both' nếu vi phạm cả hai luật, 'negative_balance' nếu chỉ âm số dư, 'invalid_status' nếu chỉ sai trạng thái
-- Điều kiện: chỉ giữ các dòng có balance < 0 hoặc status NOT IN ('active', 'frozen', 'closed').
-- Sắp xếp: account_id tăng dần.


-- Bài 6 (Rebuild bảng accounts theo đúng 12-step procedure của SQLite):
-- Tình huống: Bạn rebuild bảng accounts để bật STRICT, CHECK (balance >= 0) và
-- CHECK (status IN ('active', 'frozen', 'closed')) mà KHÔNG làm gãy index idx_accounts_customer,
-- view v_active_accounts hay FK từ bảng transactions. Không được dùng ALTER TABLE accounts RENAME TO accounts_old.
-- Bảng: accounts, transactions, sqlite_schema, pragma_foreign_key_check
-- Cột kết quả (đúng thứ tự):
--   - check_name
--   - check_value
-- Điều kiện: thực hiện đủ 12 bước (PRAGMA foreign_keys = OFF; BEGIN TRANSACTION; tạo new_accounts với STRICT và 2 CHECK;
--   chép dữ liệu với column list tường minh trong đó balance < 0 được chuẩn hóa thành 0 và status ngoài danh mục
--   được chuyển thành 'frozen'; DROP VIEW IF EXISTS v_active_accounts (bắt buộc trên SQLite 3.25.0+ trước khi DROP TABLE
--   và RENAME, nếu không ALTER TABLE new_accounts RENAME TO accounts sẽ lỗi no such table: main.accounts);
--   DROP TABLE accounts; ALTER TABLE new_accounts RENAME TO accounts; tạo lại index idx_accounts_customer;
--   CREATE lại view v_active_accounts; PRAGMA foreign_key_check; COMMIT;
--   PRAGMA foreign_keys = ON). Cuối cùng trả về đúng 7 dòng kiểm chứng với check_name lần lượt:
--   - 'accounts_rows': COUNT(*) của accounts
--   - 'active_view_rows': COUNT(*) của v_active_accounts
--   - 'child_fk_intact': 1 nếu sql của bảng transactions khớp '%REFERENCES accounts (%' và không khớp '%accounts_old%', ngược lại 0
--   - 'fk_violations': COUNT(*) của pragma_foreign_key_check
--   - 'has_check_constraint': 1 nếu sql của accounts chứa 'CHECK', ngược lại 0
--   - 'has_customer_index': COUNT(*) index tên 'idx_accounts_customer' trong sqlite_schema
--   - 'has_strict': 1 nếu sql của accounts chứa 'STRICT', ngược lại 0
-- Sắp xếp: check_name tăng dần.
-- Lưu ý: chạy PRAGMA foreign_keys = OFF trước BEGIN TRANSACTION (bên trong transaction PRAGMA là no-op).
