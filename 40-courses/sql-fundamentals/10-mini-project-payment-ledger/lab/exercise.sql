-- Lab 10 (Capstone): Mini project sổ cái thanh toán
--
-- Bối cảnh: Bạn là data engineer phụ trách sổ cái thanh toán giả lập của một ngân hàng bán lẻ.
-- File này tạo 4 nhóm bảng: bảng staging thô raw_payments_staging (cố ý không STRICT), hai bảng
-- đích STRICT sạch là customers và accounts, cùng một cặp snapshot bị lỗi đối chiếu là
-- accounts_broken và transactions_broken để bạn khoanh vùng nguyên nhân.
--
-- Chạy trên SQLite 3.37.0+ (lab dùng STRICT và bảng-hàm pragma_*):
--   sqlite3 lab10.db < exercise.sql   rồi mở: sqlite3 lab10.db
-- Lưu ý: mỗi lần mở kết nối SQLite mới nhớ chạy PRAGMA foreign_keys = ON; trước transaction.
-- Dữ liệu giả lập, không phải dữ liệu thật.

PRAGMA foreign_keys = ON;

DROP TABLE IF EXISTS ledger_legs;
DROP TABLE IF EXISTS transfers;
DROP TABLE IF EXISTS ledger_load;
DROP VIEW IF EXISTS v_channel_quality;
DROP TABLE IF EXISTS transactions_broken;
DROP TABLE IF EXISTS accounts_broken;
DROP TABLE IF EXISTS raw_payments_staging;
DROP TABLE IF EXISTS accounts;
DROP TABLE IF EXISTS customers;

-- Bảng customers: mỗi dòng là một khách hàng của ngân hàng.
CREATE TABLE customers (
  customer_id INTEGER PRIMARY KEY,                                    -- mã khách hàng (tự động NOT NULL trong STRICT)
  full_name   TEXT NOT NULL CHECK (length(trim(full_name)) > 0),      -- họ tên đầy đủ (giả lập), không được rỗng
  segment     TEXT NOT NULL DEFAULT 'retail'                          -- phân khúc: 'retail', 'premier'
              CHECK (segment IN ('retail', 'premier')),
  status      TEXT NOT NULL DEFAULT 'active'                          -- trạng thái: 'active', 'inactive'
              CHECK (status IN ('active', 'inactive')),
  created_on  TEXT NOT NULL                                           -- ngày tạo hồ sơ, chuẩn ISO 'YYYY-MM-DD'
              CHECK (created_on GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'
                     AND date(created_on) IS created_on)
) STRICT;

INSERT INTO customers (customer_id, full_name, segment, status, created_on) VALUES
  (101, 'Nguyễn Văn An',  'premier', 'active',   '2025-01-10'),
  (102, 'Trần Thị Bình',  'retail',  'active',   '2025-03-15'),
  (103, 'Lê Minh Châu',   'retail',  'active',   '2025-06-20'),
  (104, 'Phạm Đức Dũng',  'premier', 'inactive', '2024-11-05');

-- Bảng accounts: mỗi dòng là một tài khoản tiền gửi VND của khách hàng (số dư ban đầu khớp opening_balance).
CREATE TABLE accounts (
  account_id      INTEGER PRIMARY KEY,                                -- mã tài khoản
  customer_id     INTEGER NOT NULL REFERENCES customers(customer_id), -- chủ tài khoản (FK tới customers)
  account_type    TEXT NOT NULL                                       -- loại tài khoản: 'checking', 'savings'
                  CHECK (account_type IN ('checking', 'savings')),
  currency        TEXT NOT NULL DEFAULT 'VND'                         -- đơn vị tiền tệ: chỉ 'VND'
                  CHECK (currency = 'VND'),
  opening_balance INTEGER NOT NULL CHECK (opening_balance >= 0),      -- số dư đầu kỳ (VND nguyên, >= 0)
  balance         INTEGER NOT NULL CHECK (balance >= 0),              -- số dư hiện tại (VND nguyên, >= 0)
  status          TEXT NOT NULL DEFAULT 'active'                      -- trạng thái: 'active', 'frozen', 'closed'
                  CHECK (status IN ('active', 'frozen', 'closed')),
  opened_on       TEXT NOT NULL                                       -- ngày mở tài khoản, chuẩn ISO 'YYYY-MM-DD'
                  CHECK (opened_on GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'
                         AND date(opened_on) IS opened_on)
) STRICT;

CREATE INDEX idx_accounts_customer_id ON accounts(customer_id);

INSERT INTO accounts (account_id, customer_id, account_type, currency, opening_balance, balance, status, opened_on) VALUES
  (201, 101, 'checking', 'VND',  5000000,  5000000, 'active', '2025-01-10'),
  (202, 101, 'savings',  'VND', 10000000, 10000000, 'active', '2025-02-01'),
  (203, 102, 'checking', 'VND',  3000000,  3000000, 'active', '2025-03-15'),
  (204, 103, 'checking', 'VND',  1000000,  1000000, 'active', '2025-06-20'),
  (205, 104, 'checking', 'VND',  2000000,  2000000, 'closed', '2024-11-05');

-- Bảng raw_payments_staging: mỗi dòng là một dòng thô từ file đối tác (cố ý không STRICT để giữ nguyên dữ liệu bẩn).
CREATE TABLE raw_payments_staging (
  staging_id      INTEGER PRIMARY KEY,  -- số thứ tự dòng trong lô import (1..12)
  idempotency_key TEXT,                 -- khóa chống trùng do đối tác gửi; có thể trùng hoặc NULL
  account_id      INTEGER,              -- mã tài khoản đích/nguồn; có thể orphan hoặc NULL
  direction       TEXT,                 -- chiều giao dịch mong đợi: 'credit' hoặc 'debit'
  amount          INTEGER,              -- số tiền VND; affinity INTEGER giữ nguyên 'N/A' và '1,200,000' dưới dạng TEXT, đổi '500000' thành INTEGER; NULL = ô trống
  txn_date        TEXT,                 -- ngày giao dịch; lẫn 'YYYY-MM-DD', 'DD/MM/YYYY', và ngày sai lịch '2026-02-30'
  channel         TEXT,                 -- kênh phát sinh: 'branch', 'atm', 'internet', 'mobile'
  note            TEXT                  -- ghi chú mô tả tình huống dữ liệu
);

INSERT INTO raw_payments_staging (staging_id, idempotency_key, account_id, direction, amount, txn_date, channel, note) VALUES
  (1,  'PAY-001', 201, 'credit', 2000000,     '2026-10-01', 'branch',   'Cash deposit'),
  (2,  'PAY-002', 201, 'debit',  '500000',    '2026-10-02', 'atm',      'ATM withdrawal'),
  (3,  'PAY-003', 203, 'credit', 1500000,     '03/10/2026', 'internet', 'Partner DD/MM/YYYY'),
  (4,  'PAY-004', 203, 'debit',  '1,200,000', '2026-10-04', 'mobile',   'Comma formatted amount'),
  (5,  'PAY-005', 204, 'credit', 'N/A',       '2026-10-05', 'mobile',   'Missing numeric text'),
  (6,  'PAY-006', 204, 'debit',  NULL,        '2026-10-05', 'atm',      'Blank amount'),
  (7,  'PAY-007', 202, 'credit', -300000,     '2026-10-06', 'branch',   'Negative amount'),
  (8,  'PAY-008', 202, 'credit', 0,           '2026-10-06', 'branch',   'Zero amount'),
  (9,  'PAY-009', 999, 'credit', 800000,      '2026-10-07', 'internet', 'Unknown account'),
  (10, 'PAY-001', 201, 'credit', 2000000,     '2026-10-01', 'branch',   'Duplicate idempotency key'),
  (11, 'PAY-010', 204, 'credit', 700000,      '2026-02-30', 'mobile',   'Nonexistent date'),
  (12, 'PAY-011', 204, 'credit', 900000,      '2026-10-08', 'mobile',   'Valid credit');

-- Bảng accounts_broken: mỗi dòng là snapshot một tài khoản sau một lần nạp bị lỗi đối chiếu.
CREATE TABLE accounts_broken (
  account_id      INTEGER PRIMARY KEY,  -- mã tài khoản snapshot (301..304)
  customer_name   TEXT NOT NULL,        -- tên khách hàng (giả lập)
  opening_balance INTEGER NOT NULL,     -- số dư đầu kỳ (VND)
  balance         INTEGER NOT NULL,     -- số dư đang lưu trên hệ thống sau batch lỗi (VND)
  status          TEXT NOT NULL         -- trạng thái tài khoản: 'active'
);

INSERT INTO accounts_broken (account_id, customer_name, opening_balance, balance, status) VALUES
  (301, 'Nguyễn Văn An',  1000000, 1500000, 'active'),
  (302, 'Trần Thị Bình',  2000000, 1700000, 'active'),
  (303, 'Lê Minh Châu',    500000,  900000, 'active'),
  (304, 'Phạm Đức Dũng',  1500000, 1500000, 'active');

-- Bảng transactions_broken: mỗi dòng là một bản ghi giao dịch đã lọt vào hệ thống cũ (không có FK và UNIQUE).
CREATE TABLE transactions_broken (
  txn_id          INTEGER PRIMARY KEY,  -- mã dòng giao dịch
  idempotency_key TEXT,                 -- khóa chống trùng (có thể trùng do thiếu UNIQUE)
  account_id      INTEGER NOT NULL,     -- mã tài khoản tham chiếu (có thể orphan do tắt FK)
  direction       TEXT NOT NULL,        -- chiều giao dịch: 'credit', 'debit', hoặc giá trị sai 'refund'
  amount          INTEGER NOT NULL,     -- số tiền giao dịch (VND nguyên dương)
  txn_date        TEXT NOT NULL,        -- ngày giao dịch ISO 'YYYY-MM-DD'
  status          TEXT NOT NULL         -- trạng thái: 'posted' hoặc 'reversed'
);

INSERT INTO transactions_broken (txn_id, idempotency_key, account_id, direction, amount, txn_date, status) VALUES
  (1, 'K-301-A', 301, 'credit', 500000, '2026-10-01', 'posted'),
  (2, 'K-302-A', 302, 'debit',  300000, '2026-10-02', 'posted'),
  (3, 'K-302-A', 302, 'debit',  300000, '2026-10-02', 'posted'),
  (4, 'K-303-A', 303, 'credit', 400000, '2026-10-03', 'posted'),
  (5, 'K-303-B', 303, 'debit',  200000, '2026-10-04', 'reversed'),
  (6, 'K-304-A', 304, 'credit', 250000, '2026-10-05', 'posted'),
  (7, 'K-999-A', 999, 'credit', 600000, '2026-10-05', 'posted'),
  (8, 'K-304-B', 304, 'refund', 100000, '2026-10-06', 'posted');

-- Bài 1 (Profiling dữ liệu bẩn trong staging):
-- Tình huống: Trước khi nạp vào sổ cái STRICT, bạn cần rà soát từng dòng của file import và gán đúng một mã tình trạng issue_code theo thứ tự ưu tiên cố định.
-- Bảng: raw_payments_staging, accounts
-- Cột kết quả (đúng thứ tự):
--   - staging_id
--   - idempotency_key
--   - account_id
--   - amount
--   - amount_type = typeof(amount)
--   - txn_date
--   - issue_code (theo đúng thứ tự ưu tiên ở Điều kiện)
-- Điều kiện: không lọc, lấy đủ 12 dòng. Gán issue_code theo thứ tự ưu tiên đầu tiên khớp:
--   1) 'duplicate_key' nếu idempotency_key IS NOT NULL và có dòng cùng idempotency_key với staging_id nhỏ hơn
--   2) 'orphan_account' nếu account_id IS NULL hoặc không tồn tại trong bảng accounts
--   3) 'bad_direction' nếu direction IS NULL hoặc không thuộc ('credit', 'debit')
--   4) 'null_amount' nếu amount IS NULL
--   5) 'bad_amount_format' nếu amount không phải INTEGER và khi làm sạch bằng replace(trim(amount), ',', '') không phải chuỗi chữ số dương/không (hoặc rỗng)
--   6) 'non_positive_amount' nếu số tiền nguyên sau làm sạch <= 0
--   7) 'invalid_date' nếu txn_date không ở dạng 'YYYY-MM-DD' hoặc 'DD/MM/YYYY', hoặc sau khi chuẩn hóa sang ISO thì date(iso_date) IS NOT iso_date
--   8) 'cleanable_format' nếu typeof(amount) = 'text' hoặc txn_date ở dạng 'DD/MM/YYYY'
--   9) 'ok' cho các dòng còn lại
-- Sắp xếp: staging_id tăng dần.
-- Lưu ý: dự đoán trước amount_type của dòng 2 ('500000'), dòng 4 ('1,200,000') và dòng 5 ('N/A').


-- Bài 2 (Tạo bảng STRICT ledger và nạp dữ liệu idempotent):
-- Tình huống: Tạo bảng đích STRICT ledger_load kèm index (account_id, txn_date), chuẩn hóa và nạp các dòng hợp lệ (nhóm 'ok' và 'cleanable_format'), sau đó chạy lại đúng câu INSERT lần thứ hai để chứng minh tính idempotent.
-- Bảng: raw_payments_staging, accounts, ledger_load (tạo mới bằng CREATE TABLE ... STRICT)
-- Cột kết quả (đúng thứ tự):
--   - idempotency_key
--   - account_id
--   - direction
--   - amount (INTEGER VND sau làm sạch)
--   - txn_date (TEXT chuẩn ISO 'YYYY-MM-DD')
--   - channel
--   - status (mặc định 'posted')
-- Điều kiện: chỉ nạp các dòng có issue_code IN ('ok', 'cleanable_format'); dùng WHERE và ON CONFLICT (idempotency_key) DO NOTHING; phải chạy lại câu INSERT hai lần và kết quả vẫn chỉ có 5 dòng.
-- Sắp xếp: idempotency_key tăng dần.
-- Lưu ý: nhớ đặt DROP TABLE IF EXISTS ledger_load trước CREATE TABLE để chạy lại an toàn.


-- Bài 3 (Đối chiếu hai chiều staged vs hợp lệ vs rejected):
-- Tình huống: Sau khi phân loại staging, kế toán cần một dòng báo cáo đối chiếu để xác nhận không có dòng nào bị thất thoát giữa tổng staging, nhóm hợp lệ và nhóm bị loại.
-- Bảng: raw_payments_staging, accounts
-- Cột kết quả (đúng thứ tự):
--   - staged_rows = tổng số dòng trong raw_payments_staging
--   - valid_rows = số dòng thuộc nhóm 'ok' hoặc 'cleanable_format'
--   - rejected_rows = số dòng không thuộc nhóm 'ok' hoặc 'cleanable_format'
--   - valid_credit_vnd = tổng amount (sau làm sạch) của các dòng hợp lệ có direction = 'credit'
--   - valid_debit_vnd = tổng amount (sau làm sạch) của các dòng hợp lệ có direction = 'debit'
--   - valid_gross_vnd = valid_credit_vnd + valid_debit_vnd
--   - valid_net_vnd = valid_credit_vnd - valid_debit_vnd
--   - count_diff = staged_rows - (valid_rows + rejected_rows)
-- Điều kiện: trả về đúng 1 dòng tổng hợp từ toàn bộ raw_payments_staging (dùng cùng quy tắc phân loại như Bài 1).
-- Sắp xếp: không cần (chỉ 1 dòng).


-- Bài 4 (Debug lệch số dư bước 1 - lọc lỗi cấu trúc trong transactions_broken):
-- Tình huống: Hệ thống cũ báo tổng số dư accounts_broken không khớp transactions_broken; trước khi tính lại từng tài khoản, bạn tách các dòng bất thường hoặc không phải 'posted'.
-- Bảng: transactions_broken, accounts_broken
-- Cột kết quả (đúng thứ tự):
--   - txn_id
--   - idempotency_key
--   - account_id
--   - direction
--   - amount
--   - status
--   - issue_type (một trong: 'duplicate_key', 'orphan_account', 'invalid_direction', 'reversed_excluded')
-- Điều kiện: chỉ giữ các dòng có issue_type khác NULL, gán theo thứ tự ưu tiên:
--   1) 'duplicate_key' nếu idempotency_key IS NOT NULL và có dòng cùng idempotency_key với txn_id nhỏ hơn
--   2) 'orphan_account' nếu account_id không tồn tại trong accounts_broken
--   3) 'invalid_direction' nếu direction không thuộc ('credit', 'debit')
--   4) 'reversed_excluded' nếu status <> 'posted'
-- Sắp xếp: txn_id tăng dần.
-- Lưu ý: bản ghi txn_id = 6 ('K-304-A') hợp lệ về mặt cấu trúc nên không xuất hiện ở bước này; bước đối chiếu theo tài khoản sẽ bắt được lỗi thiếu cập nhật balance của nó.


-- Bài 5 (Debug lệch số dư bước 2 - đối chiếu theo từng tài khoản):
-- Tình huống: Tổng chênh lệch toàn cục dễ che giấu các lỗi bù trừ nhau; bạn cần tính độ lệch số dư cho từng tài khoản trong accounts_broken để khoanh vùng chính xác tài khoản nào lệch và lệch về chiều nào.
-- Bảng: accounts_broken, transactions_broken
-- Cột kết quả (đúng thứ tự):
--   - account_id
--   - opening_balance
--   - recorded_balance (= accounts_broken.balance)
--   - posted_net_vnd = tổng biến động có dấu (+amount cho 'credit', -amount cho 'debit') của các giao dịch status = 'posted' và direction IN ('credit', 'debit'); 0 nếu không có
--   - expected_balance = opening_balance + posted_net_vnd
--   - diff_vnd = recorded_balance - expected_balance
--   - reconcile_status ('matched' nếu diff_vnd = 0, ngược lại 'mismatch')
-- Điều kiện: giữ tất cả tài khoản trong accounts_broken (dùng LEFT JOIN với transactions_broken đã lọc status = 'posted' và direction IN ('credit', 'debit')).
-- Sắp xếp: account_id tăng dần.


-- Bài 6 (Read-only view KPI chất lượng dữ liệu theo kênh):
-- Tình huống: Trưởng nhóm vận hành cần một view chỉ đọc v_channel_quality tổng hợp tỷ lệ dòng bị loại theo kênh từ raw_payments_staging, tránh lỗi chia số nguyên và bẫy NULL trong CASE.
-- Bảng: raw_payments_staging, accounts, v_channel_quality (tạo mới bằng CREATE VIEW)
-- Cột kết quả (đúng thứ tự):
--   - channel
--   - total_rows = tổng số dòng của kênh
--   - valid_rows = số dòng thuộc nhóm 'ok' hoặc 'cleanable_format'
--   - rejected_rows = số dòng bị loại
--   - reject_rate_pct = ROUND(100.0 * rejected_rows / NULLIF(total_rows, 0), 1)
--   - valid_amount_vnd = tổng amount sau làm sạch của các dòng hợp lệ trong kênh
--   - quality_tier ('no_data' nếu reject_rate_pct IS NULL; 'critical' nếu > 50.0; 'warning' nếu > 0.0; ngược lại 'clean')
-- Điều kiện: tạo view v_channel_quality dùng cùng quy tắc phân loại như Bài 1, sau đó SELECT từ v_channel_quality.
-- Sắp xếp: reject_rate_pct giảm dần, rồi channel tăng dần.


-- Bài 7 (Chuyển tiền nội bộ atomic và kiểm tra bảo toàn tổng tiền):
-- Tình huống: Tạo hai bảng STRICT transfers và ledger_legs, rồi xử lý 3 yêu cầu chuyển tiền trong cùng một transaction BEGIN IMMEDIATE ... COMMIT:
--   - 'TRF-001': 201 -> 203, 1000000 VND (cả hai active và đủ tiền -> 'posted')
--   - 'TRF-002': 204 -> 203, 1500000 VND (tài khoản 204 chỉ có 1000000 -> 'rejected', reason = 'insufficient_funds')
--   - 'TRF-003': 205 -> 201, 500000 VND (tài khoản 205 đang 'closed' -> 'rejected', reason = 'account_not_active')
-- Bảng: accounts, transfers (tạo mới STRICT), ledger_legs (tạo mới STRICT)
-- Cột kết quả (đúng thứ tự):
--   - account_id
--   - status
--   - opening_balance
--   - balance (sau khi xử lý 3 yêu cầu chuyển tiền)
--   - posted_transfer_net = tổng biến động có dấu từ ledger_legs (+amount cho 'credit', -amount cho 'debit'); 0 nếu không có
--   - diff_vnd = balance - (opening_balance + posted_transfer_net)
-- Điều kiện: giữ cả 5 tài khoản trong accounts; chỉ cập nhật balance và ghi 2 chân ledger_legs cho lệnh 'posted' (dùng câu lệnh có điều kiện bảo vệ thay vì để câu SQL báo lỗi).
-- Sắp xếp: account_id tăng dần.


-- Bài 8 (Kiểm toán pre-flight tổng hợp):
-- Tình huống: Trước khi bàn giao database cho junior vận hành, bạn chạy một truy vấn tổng hợp kiểm tra cấu trúc file, khóa ngoại, tính bảo toàn số dư bảng accounts sạch và đếm lại các lỗi tồn đọng trên bộ bảng snapshot cũ.
-- Bảng: accounts, accounts_broken, transactions_broken, pragma_integrity_check(), pragma_foreign_key_check(), pragma_foreign_keys()
-- Cột kết quả (đúng thứ tự):
--   - integrity_status (cột integrity_check từ pragma_integrity_check(), dòng đầu tiên)
--   - fk_violations = COUNT(*) từ pragma_foreign_key_check()
--   - fk_enabled = giá trị foreign_keys từ pragma_foreign_keys()
--   - negative_balance_accounts = số dòng trong accounts có balance < 0
--   - accounts_balance_delta = SUM(balance) - SUM(opening_balance) trên accounts
--   - broken_orphan_txns = số dòng trong transactions_broken có account_id không tồn tại trong accounts_broken
--   - broken_duplicate_keys = số giá trị idempotency_key (IS NOT NULL) xuất hiện hơn 1 lần trong transactions_broken
--   - broken_invalid_directions = số dòng trong transactions_broken có direction NOT IN ('credit', 'debit')
-- Điều kiện: bật PRAGMA foreign_keys = ON; trước khi chạy câu SELECT; trả về đúng 1 dòng.
-- Sắp xếp: không cần (chỉ 1 dòng).
