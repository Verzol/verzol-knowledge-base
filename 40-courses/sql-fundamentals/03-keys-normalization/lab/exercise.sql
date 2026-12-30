-- Lab 03: Primary key, foreign key và normalization
--
-- Bối cảnh: Bạn là data engineer của một ngân hàng bán lẻ, đang rà soát chất lượng
-- dữ liệu trước khi đưa vào báo cáo. Database có chi nhánh (branches), khách hàng
-- (customers), tài khoản (accounts), cài đặt cảnh báo (account_alerts), giao dịch
-- (transactions), một lô giao dịch chờ nạp (txn_staging) và một bảng rộng xuất từ hệ
-- thống cũ (accounts_wide). Một phần dữ liệu cũ được nạp khi foreign key chưa bật.
-- Dữ liệu giả lập, đã ẩn danh; tiền tính bằng VND.
--
-- Lab dành cho SQLite (PRAGMA là cú pháp riêng của SQLite):
--   sqlite3 lab03.db < exercise.sql   rồi mở: sqlite3 lab03.db
--   hoặc chạy trong web lab (mỗi bài chạy trên một database mới).
-- PRAGMA foreign_keys mặc định là OFF trên MỖI connection mới. Bài nào cần foreign key
-- được thực thi thì câu đầu tiên của bài phải là PRAGMA foreign_keys = ON.
-- Mỗi bài có thể là một script nhiều câu lệnh; câu cuối cùng phải là SELECT trả kết quả.
-- Không câu lệnh nào trong lời giải của bạn được báo lỗi.

DROP TABLE IF EXISTS accounts_3nf;
DROP TABLE IF EXISTS customers_3nf;
DROP TABLE IF EXISTS branches_3nf;
DROP TABLE IF EXISTS accounts_wide;
DROP TABLE IF EXISTS txn_staging;
DROP TABLE IF EXISTS transactions;
DROP TABLE IF EXISTS account_alerts;
DROP TABLE IF EXISTS accounts;
DROP TABLE IF EXISTS customers;
DROP TABLE IF EXISTS branches;

-- Bảng branches: mỗi dòng là một chi nhánh của ngân hàng.
CREATE TABLE branches (
  branch_id   INTEGER PRIMARY KEY,           -- surrogate key, 1 đến 5 (alias của rowid)
  branch_code TEXT    NOT NULL UNIQUE,       -- mã chi nhánh (natural key): 'HN01', 'HN02', 'DN01', 'HCM01', 'HCM02'
  city        TEXT    NOT NULL               -- thành phố: 'Ha Noi', 'Da Nang', 'Ho Chi Minh'
);

-- Bảng customers: mỗi dòng là một khách hàng.
CREATE TABLE customers (
  customer_id INTEGER PRIMARY KEY,           -- surrogate key, 201 đến 208
  national_id TEXT    NOT NULL UNIQUE,       -- số CCCD 12 chữ số (giả lập), natural key
  full_name   TEXT    NOT NULL,              -- họ tên (giả lập, không dấu)
  segment     TEXT    NOT NULL,              -- hạng khách: 'retail' hoặc 'premier'
  city        TEXT    NOT NULL,              -- thành phố cư trú
  email       TEXT,                          -- email liên hệ; NULL = khách chưa cung cấp; người trong một gia đình có thể dùng chung
  joined_on   TEXT    NOT NULL               -- ngày trở thành khách hàng, 'YYYY-MM-DD'
);

-- Bảng accounts: mỗi dòng là một tài khoản (quan hệ customers 1:N accounts, branches 1:N accounts).
CREATE TABLE accounts (
  account_id  INTEGER PRIMARY KEY,           -- mã tài khoản, 1001 đến 1010
  customer_id INTEGER NOT NULL REFERENCES customers (customer_id), -- chủ tài khoản; không khai báo ON DELETE nên là NO ACTION
  branch_id   INTEGER REFERENCES branches (branch_id) ON DELETE SET NULL, -- chi nhánh quản lý; NULL = tài khoản mở online chưa gán chi nhánh, hoặc chi nhánh đã đóng
  product     TEXT    NOT NULL,              -- sản phẩm: 'current', 'savings' hoặc 'term_deposit'
  balance     INTEGER NOT NULL,              -- số dư hiện tại, VND
  opened_on   TEXT    NOT NULL,              -- ngày mở, 'YYYY-MM-DD'
  closed_on   TEXT                           -- ngày đóng, 'YYYY-MM-DD'; NULL = đang mở
);

-- Bảng account_alerts: mỗi dòng là một cài đặt cảnh báo SMS của một tài khoản.
CREATE TABLE account_alerts (
  alert_id    INTEGER PRIMARY KEY,           -- mã cài đặt, 1 đến 7
  account_id  INTEGER NOT NULL REFERENCES accounts (account_id) ON DELETE CASCADE, -- tài khoản được cảnh báo; xoá tài khoản thì xoá luôn cài đặt
  alert_type  TEXT    NOT NULL,              -- 'low_balance' (số dư dưới ngưỡng) hoặc 'large_txn' (giao dịch trên ngưỡng)
  threshold   INTEGER NOT NULL               -- ngưỡng cảnh báo, VND
);

-- Bảng transactions: mỗi dòng là một giao dịch trên một tài khoản.
CREATE TABLE transactions (
  txn_id      INTEGER PRIMARY KEY,           -- mã giao dịch
  account_id  INTEGER REFERENCES accounts (account_id), -- tài khoản phát sinh; NO ACTION; cột này cố ý KHÔNG có NOT NULL (xem Bài 3)
  txn_ts      TEXT    NOT NULL,              -- thời điểm giao dịch, 'YYYY-MM-DD HH:MM:SS'
  txn_type    TEXT    NOT NULL,              -- 'deposit', 'withdrawal', 'transfer_in', 'transfer_out' hoặc 'fee'
  amount      INTEGER NOT NULL,              -- số tiền, VND, luôn > 0
  channel     TEXT    NOT NULL,              -- kênh: 'branch', 'atm', 'mobile' hoặc 'internet'
  status      TEXT    NOT NULL               -- 'posted' đã hạch toán, 'pending' đang chờ, 'reversed' đã đảo
);

-- Bảng txn_staging: mỗi dòng là một giao dịch trong lô file nhận từ đối tác, chờ nạp vào transactions.
CREATE TABLE txn_staging (
  txn_id      INTEGER PRIMARY KEY,           -- mã giao dịch sẽ dùng trong transactions, 9101 đến 9104
  account_id  INTEGER,                       -- tài khoản theo file nguồn; có thể sai; NULL = file nguồn thiếu số tài khoản
  txn_ts      TEXT    NOT NULL,              -- thời điểm giao dịch, 'YYYY-MM-DD HH:MM:SS'
  txn_type    TEXT    NOT NULL,              -- như transactions.txn_type
  amount      INTEGER NOT NULL,              -- số tiền, VND, > 0
  channel     TEXT    NOT NULL,              -- như transactions.channel
  status      TEXT    NOT NULL               -- như transactions.status
);

-- Bảng accounts_wide: mỗi dòng là một tài khoản, kèm thông tin khách và chi nhánh lặp lại (bảng rộng chưa chuẩn hoá, xuất từ hệ thống cũ).
CREATE TABLE accounts_wide (
  account_id     INTEGER PRIMARY KEY,        -- mã tài khoản, 3001 đến 3010
  customer_id    INTEGER NOT NULL,           -- mã khách, 201 đến 205
  customer_name  TEXT    NOT NULL,           -- tên khách, lặp lại trên mọi tài khoản của khách
  customer_email TEXT,                       -- email khách, lặp lại; NULL = chưa cung cấp
  branch_code    TEXT    NOT NULL,           -- mã chi nhánh: 'HN01', 'HN02', 'DN01', 'HCM01'
  branch_city    TEXT    NOT NULL,           -- thành phố của chi nhánh, lặp lại
  branch_address TEXT    NOT NULL,           -- địa chỉ chi nhánh, lặp lại
  product        TEXT    NOT NULL,           -- 'current', 'savings' hoặc 'term_deposit'
  balance        INTEGER NOT NULL,           -- số dư, VND
  opened_on      TEXT    NOT NULL            -- ngày mở, 'YYYY-MM-DD'
);

INSERT INTO branches (branch_id, branch_code, city) VALUES
  (1, 'HN01',  'Ha Noi'),
  (2, 'HN02',  'Ha Noi'),
  (3, 'DN01',  'Da Nang'),
  (4, 'HCM01', 'Ho Chi Minh'),
  (5, 'HCM02', 'Ho Chi Minh');

INSERT INTO customers (customer_id, national_id, full_name, segment, city, email, joined_on) VALUES
  (201, '001090001201', 'Nguyen Van An',  'retail',  'Ha Noi',      'an.nguyen@example.com',   '2024-03-02'),
  (202, '001190002202', 'Tran Thi Bich',  'retail',  'Ha Noi',      NULL,                      '2024-08-20'),
  (203, '048090003203', 'Le Hoang Cuong', 'premier', 'Da Nang',     'cuong.le@example.com',    '2025-01-10'),
  (204, '079090004204', 'Pham Minh Duc',  'retail',  'Ho Chi Minh', 'family.pham@example.com', '2025-07-01'),
  (205, '079190005205', 'Vo Thi Em',      'retail',  'Ho Chi Minh', NULL,                      '2025-09-09'),
  (206, '079190006206', 'Pham Thu Giang', 'premier', 'Ho Chi Minh', 'family.pham@example.com', '2025-10-15'),
  (207, '001090007207', 'Hoang Van Hai',  'retail',  'Ha Noi',      'hai.hoang@example.com',   '2026-01-20'),
  (208, '048190008208', 'Do Thi Lan',     'premier', 'Da Nang',     'lan.do@example.com',      '2026-03-05');

INSERT INTO accounts (account_id, customer_id, branch_id, product, balance, opened_on, closed_on) VALUES
  (1001, 201, 1,    'current',       15000000, '2024-03-02', NULL),
  (1002, 201, 1,    'savings',      120000000, '2024-06-15', NULL),
  (1003, 202, 2,    'current',        4500000, '2024-08-20', NULL),
  (1004, 203, 3,    'current',        8200000, '2025-01-10', NULL),
  (1005, 203, 5,    'term_deposit', 300000000, '2025-02-01', NULL),
  (1006, 204, 4,    'current',        2300000, '2025-07-01', NULL),
  (1007, 205, 5,    'current',         900000, '2025-09-09', NULL),
  (1008, 206, NULL, 'current',        2500000, '2025-10-15', NULL),
  (1009, 207, 1,    'savings',              0, '2026-01-20', NULL),
  (1010, 199, 1,    'savings',       10000000, '2023-11-30', NULL);

INSERT INTO account_alerts (alert_id, account_id, alert_type, threshold) VALUES
  (1, 1001, 'low_balance',  1000000),
  (2, 1001, 'large_txn',   50000000),
  (3, 1003, 'low_balance',   500000),
  (4, 1006, 'large_txn',   20000000),
  (5, 1009, 'low_balance',   100000),
  (6, 1009, 'large_txn',   10000000),
  (7, 1007, 'low_balance',   200000);

INSERT INTO transactions (txn_id, account_id, txn_ts, txn_type, amount, channel, status) VALUES
  (1,  1001, '2026-10-01 08:30:00', 'deposit',        5000000, 'branch',   'posted'),
  (2,  1001, '2026-10-03 12:10:00', 'withdrawal',     1200000, 'atm',      'posted'),
  (3,  1002, '2026-10-05 09:00:00', 'transfer_in',   20000000, 'internet', 'posted'),
  (4,  1003, '2026-10-06 19:45:00', 'withdrawal',      500000, 'atm',      'posted'),
  (5,  1004, '2026-10-07 10:20:00', 'deposit',        3000000, 'mobile',   'posted'),
  (6,  1004, '2026-10-08 14:05:00', 'transfer_out',   1500000, 'mobile',   'pending'),
  (7,  1005, '2026-10-10 09:30:00', 'deposit',      100000000, 'branch',   'posted'),
  (8,  1006, '2026-10-12 21:15:00', 'transfer_out',    800000, 'mobile',   'posted'),
  (9,  1007, '2026-10-15 07:50:00', 'withdrawal',      300000, 'atm',      'reversed'),
  (10, 1008, '2026-10-18 16:40:00', 'transfer_in',    2500000, 'mobile',   'posted'),
  (11, 1010, '2026-10-20 11:00:00', 'deposit',        1000000, 'branch',   'posted'),
  (12, 1002, '2026-10-25 08:00:00', 'fee',              11000, 'internet', 'posted');

INSERT INTO txn_staging (txn_id, account_id, txn_ts, txn_type, amount, channel, status) VALUES
  (9101, 1003, '2026-11-02 09:00:00', 'deposit',    2000000, 'mobile', 'posted'),
  (9102, 1777, '2026-11-02 09:05:00', 'deposit',     750000, 'mobile', 'posted'),
  (9103, 1006, '2026-11-02 09:10:00', 'withdrawal',  400000, 'atm',    'posted'),
  (9104, NULL, '2026-11-02 09:15:00', 'deposit',    1500000, 'mobile', 'pending');

INSERT INTO accounts_wide (account_id, customer_id, customer_name, customer_email, branch_code, branch_city, branch_address, product, balance, opened_on) VALUES
  (3001, 201, 'Nguyen Van An',  'an.nguyen@example.com', 'HN01',  'Ha Noi',      '12 Ly Thai To, Hoan Kiem', 'current',       15000000, '2024-03-02'),
  (3002, 201, 'Nguyen Van An',  'an.nguyen@example.com', 'HN01',  'Ha Noi',      '12 Ly Thai To, Hoan Kiem', 'savings',      120000000, '2024-06-15'),
  (3003, 202, 'Tran Thi Binh',  NULL,                    'HN02',  'Ha Noi',      '88 Xuan Thuy, Cau Giay',   'current',        4500000, '2024-08-20'),
  (3004, 202, 'Tran Thi Bich',  NULL,                    'HN02',  'Ha Noi',      '88 Xuan Thuy, Cau Giay',   'savings',       30000000, '2026-02-14'),
  (3005, 203, 'Le Hoang Cuong', 'cuong.le@example.com',  'DN01',  'Da Nang',     '45 Bach Dang, Hai Chau',   'current',        8200000, '2025-01-10'),
  (3006, 203, 'Le Hoang Cuong', 'cuong.le@example.com',  'DN01',  'Da Nang',     '45 Bach Dang, Hai Chau',   'term_deposit', 300000000, '2025-02-01'),
  (3007, 203, 'Le Hoang Cuong', 'cuong.le@example.com',  'HCM01', 'Ho Chi Minh', '210 Nguyen Hue, Quan 1',   'savings',       50000000, '2025-05-12'),
  (3008, 204, 'Pham Minh Duc',  'duc.pham@example.com',  'HCM01', 'Ho Chi Minh', '210 Nguyen Hue, Quan 1',   'current',        2300000, '2025-07-01'),
  (3009, 205, 'Vo Thi Em',      NULL,                    'HCM01', 'Ho Chi Minh', '210 Nguyen Hue, Quan 1',   'current',         900000, '2025-09-09'),
  (3010, 205, 'Vo Thi Em',      'em.vo@example.com',     'HCM01', 'Ho Chi Minh', '210 Nguyen Hue, Quan 1',   'savings',       25000000, '2026-04-01');

-- ============================================================================
-- Bài 1 (Candidate key: cột nào xác định duy nhất một khách hàng):
-- Tình huống: Trước khi chọn khoá để ghép dữ liệu CRM vào customers, bạn kiểm tra cột nào đủ điều kiện làm candidate key.
-- Bảng: customers
-- Cột kết quả (đúng thứ tự):
--   - total_rows = tổng số dòng của customers
--   - distinct_customer_id = số giá trị customer_id khác nhau
--   - distinct_national_id = số giá trị national_id khác nhau
--   - email_filled = số dòng có email khác NULL
--   - distinct_email = số giá trị email khác nhau (không tính NULL)
-- Điều kiện: tính trên toàn bộ bảng; kết quả có đúng 1 dòng.
-- Sắp xếp: không cần (chỉ có 1 dòng).
-- Lưu ý: một cột là candidate key khi không có NULL và số giá trị khác nhau bằng total_rows. Đọc kết quả rồi tự kết luận email có phải candidate key hay không.
-- ============================================================================


-- ============================================================================
-- Bài 2 (Foreign key OFF: orphan row lọt vào và cách tìm lại):
-- Tình huống: Một job nạp dữ liệu chạy trên connection mặc định (chưa bật PRAGMA foreign_keys) và ghi một giao dịch vào tài khoản 999 không tồn tại. Bạn cần liệt kê MỌI dòng vi phạm foreign key trong database, giống những gì PRAGMA foreign_key_check sẽ báo.
-- Bảng: accounts, customers, branches, transactions, account_alerts
-- Cột kết quả (đúng thứ tự):
--   - child_table = tên bảng con chứa dòng vi phạm, dạng chuỗi (ví dụ 'transactions')
--   - child_key = primary key của dòng vi phạm trong bảng con
--   - parent_table = tên bảng cha được tham chiếu, dạng chuỗi (ví dụ 'accounts')
--   - missing_key = giá trị foreign key không tìm thấy trong bảng cha
-- Điều kiện:
--   1) Kiểm tra đủ 4 quan hệ: accounts.customer_id -> customers, accounts.branch_id -> branches, transactions.account_id -> accounts, account_alerts.account_id -> accounts.
--   2) Foreign key mang giá trị NULL KHÔNG phải là vi phạm.
-- Sắp xếp: child_table tăng dần, rồi child_key tăng dần.
-- Lưu ý: chạy câu INSERT sau trước câu SELECT cuối, và KHÔNG bật PRAGMA foreign_keys trong bài này:
--   INSERT INTO transactions (txn_id, account_id, txn_ts, txn_type, amount, channel, status)
--   VALUES (9001, 999, '2026-11-01 10:00:00', 'deposit', 2000000, 'atm', 'posted');
-- ============================================================================


-- ============================================================================
-- Bài 3 (Debug: PRAGMA đặt trong transaction và lô nạp có orphan):
-- Tình huống: Đồng nghiệp nạp lô txn_staging bằng script nháp bên dưới, tin rằng foreign key sẽ chặn dòng sai. Kết quả là cả 4 dòng đều vào transactions. Hãy viết lại script để chỉ nạp các dòng có tài khoản thật.
-- Bảng: txn_staging, transactions, accounts
-- Cột kết quả (đúng thứ tự):
--   - txn_id = mã giao dịch trong transactions
--   - account_id = tài khoản của giao dịch đó
-- Điều kiện:
--   1) Bật PRAGMA foreign_keys = ON sao cho lệnh này thật sự có hiệu lực.
--   2) Nạp trong một transaction tường minh (BEGIN ... COMMIT).
--   3) Chỉ nạp dòng staging có account_id tồn tại trong accounts; dòng có account_id NULL hoặc trỏ tới tài khoản không tồn tại bị bỏ qua.
--   4) Không câu lệnh nào được báo lỗi.
--   5) Câu SELECT cuối chỉ lấy các dòng của transactions có txn_id thuộc txn_staging, sau khi nạp.
-- Sắp xếp: txn_id tăng dần.
-- Lưu ý:
--   - Script gồm: PRAGMA, BEGIN, INSERT ... SELECT, COMMIT, rồi SELECT kết quả.
--   - INSERT OR IGNORE không bỏ qua lỗi foreign key: với lỗi này nó vẫn dừng như ABORT.
--   - transactions.account_id không có NOT NULL, nên foreign key đơn thuần vẫn cho dòng NULL đi qua.
-- Câu query nháp:
--
-- BEGIN;
-- PRAGMA foreign_keys = ON;
-- INSERT INTO transactions SELECT * FROM txn_staging;
-- COMMIT;
--
-- Hãy viết lại script hoàn chỉnh, sửa hết các lỗi.
-- ============================================================================


-- ============================================================================
-- Bài 4 (ON DELETE CASCADE và ON DELETE SET NULL):
-- Tình huống: Vận hành cần (a) xoá tài khoản 1009 mở nhầm (chưa có giao dịch nào, đã có 2 cài đặt cảnh báo) và (b) xoá chi nhánh 5 (HCM02) vừa đóng cửa; tài khoản của chi nhánh này chuyển sang trạng thái chờ gán chi nhánh mới.
-- Bảng: accounts, account_alerts, branches
-- Cột kết quả (đúng thứ tự):
--   - accounts_left = số dòng còn lại trong accounts
--   - alerts_left = số dòng còn lại trong account_alerts
--   - orphan_alerts = số dòng account_alerts có account_id không còn trong accounts
--   - accounts_without_branch = số dòng accounts có branch_id NULL (tính cả tài khoản vốn đã NULL từ trước)
-- Điều kiện: chỉ dùng hai câu DELETE (một trên accounts, một trên branches); để foreign key action tự xử lý bảng con, không UPDATE hay DELETE bảng con bằng tay.
-- Sắp xếp: không cần (kết quả có 1 dòng).
-- Lưu ý: chạy theo thứ tự PRAGMA foreign_keys = ON; DELETE tài khoản 1009; DELETE chi nhánh 5; rồi SELECT. Đọc các mệnh đề REFERENCES ... ON DELETE trong CREATE TABLE ở trên để dự đoán kết quả trước khi chạy.
-- ============================================================================


-- ============================================================================
-- Bài 5 (Debug: update anomaly làm hỏng việc tách bảng):
-- Tình huống: Đồng nghiệp tách thông tin khách từ accounts_wide bằng script nháp bên dưới và nhận lỗi "UNIQUE constraint failed: customers_3nf.customer_id". Hãy viết câu SELECT chẩn đoán, tìm MỌI customer_id gây lỗi.
-- Bảng: accounts_wide
-- Cột kết quả (đúng thứ tự):
--   - customer_id
--   - version_count = số tổ hợp (customer_name, customer_email) khác nhau của khách đó, so sánh đúng như SELECT DISTINCT: hai NULL coi là giống nhau, NULL và một email có giá trị coi là khác nhau
-- Điều kiện: chỉ giữ khách có version_count lớn hơn 1.
-- Sắp xếp: customer_id tăng dần.
-- Lưu ý: COUNT(DISTINCT cột) bỏ qua NULL. Kiểm tra xem cách đếm của bạn có bỏ sót khách có một dòng email NULL và một dòng email có giá trị hay không. Không cần chạy lại script nháp.
-- Câu query nháp:
--
-- CREATE TABLE customers_3nf (customer_id INTEGER PRIMARY KEY, full_name TEXT NOT NULL, email TEXT);
-- INSERT INTO customers_3nf (customer_id, full_name, email)
-- SELECT DISTINCT customer_id, customer_name, customer_email FROM accounts_wide;
--
-- Viết câu SELECT chẩn đoán thay cho script nháp.
-- ============================================================================


-- ============================================================================
-- Bài 6 (Chuẩn hoá accounts_wide về 3NF rồi JOIN lại):
-- Tình huống: Bộ phận KYC đã xác nhận dữ liệu đúng. Bạn tách accounts_wide thành ba bảng và chứng minh JOIN lại cho đúng các giá trị ban đầu.
-- Bảng: accounts_wide, customers_3nf, branches_3nf, accounts_3nf (ba bảng sau do bạn tạo)
-- Cột kết quả (đúng thứ tự):
--   - account_id
--   - customer_name = customers_3nf.full_name
--   - customer_email = customers_3nf.email
--   - branch_code
--   - branch_address = branches_3nf.address
--   - balance
-- Điều kiện:
--   1) Sửa dữ liệu trước: tên đúng của khách 202 là 'Tran Thi Bich'; email đúng của khách 205 là 'em.vo@example.com'. Cập nhật MỌI dòng accounts_wide của hai khách này.
--   2) Tạo ba bảng đúng như sau:
--      customers_3nf (customer_id INTEGER PRIMARY KEY, full_name TEXT NOT NULL, email TEXT)
--      branches_3nf  (branch_code TEXT PRIMARY KEY, city TEXT NOT NULL, address TEXT NOT NULL)
--      accounts_3nf  (account_id INTEGER PRIMARY KEY, customer_id INTEGER NOT NULL REFERENCES customers_3nf (customer_id), branch_code TEXT NOT NULL REFERENCES branches_3nf (branch_code), product TEXT NOT NULL, balance INTEGER NOT NULL, opened_on TEXT NOT NULL)
--   3) Nạp cả ba bảng bằng INSERT ... SELECT từ accounts_wide (bảng cha dùng SELECT DISTINCT), khi PRAGMA foreign_keys đang ON.
--   4) Câu SELECT cuối JOIN accounts_3nf với customers_3nf và branches_3nf; mỗi tài khoản đúng một dòng.
-- Sắp xếp: account_id tăng dần.
-- Lưu ý: PRAGMA foreign_keys = ON là câu đầu tiên của script; nạp bảng cha trước bảng con. Tự kiểm tra trước câu SELECT cuối: customers_3nf có 5 dòng, branches_3nf có 4 dòng, accounts_3nf có 10 dòng.
-- ============================================================================
