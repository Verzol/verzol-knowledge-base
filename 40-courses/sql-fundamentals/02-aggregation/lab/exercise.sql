-- Lab 02: Aggregation
--
-- Bối cảnh: Bạn tổng hợp giao dịch tháng 10/2026 của một ngân hàng. Mỗi giao dịch
-- thuộc một tài khoản và một chi nhánh. Bảng đã được làm phẳng (có sẵn branch,
-- currency) để tập trung vào aggregation; JOIN học ở bài sau. Có cả giao dịch USD,
-- nên các bài về tiền thường chỉ xét VND. Dữ liệu giả lập, không phải dữ liệu thật.
-- Hãy xem dữ liệu trước khi làm: SELECT * FROM transactions;
--
-- Chạy được trên PostgreSQL và SQLite:
--   PostgreSQL: psql -d <db> -f exercise.sql
--   SQLite:     sqlite3 lab02.db < exercise.sql   rồi mở: sqlite3 lab02.db

DROP TABLE IF EXISTS transactions;

-- Bảng transactions: mỗi dòng là một giao dịch trên một tài khoản.
CREATE TABLE transactions (
  txn_id     INTEGER PRIMARY KEY,      -- mã giao dịch
  account_id INTEGER NOT NULL,         -- tài khoản phát sinh giao dịch
  branch     VARCHAR(50) NOT NULL,     -- chi nhánh quản lý tài khoản: 'Hanoi', 'Da Nang', 'Ho Chi Minh'
  txn_date   DATE NOT NULL,            -- ngày giao dịch
  txn_type   VARCHAR(20) NOT NULL,     -- loại: 'deposit' (nộp tiền), 'withdrawal' (rút tiền), 'transfer_out' (chuyển đi), 'fee' (thu phí)
  currency   CHAR(3) NOT NULL,         -- loại tiền: 'VND' hoặc 'USD'
  amount     NUMERIC(15, 2) NOT NULL,  -- số tiền, luôn dương, tính theo currency
  channel    VARCHAR(20)               -- kênh: 'counter' (quầy), 'atm', 'mobile', 'internet'; NULL khi giao dịch do hệ thống tạo (ví dụ thu phí)
);

INSERT INTO transactions (txn_id, account_id, branch, txn_date, txn_type, currency, amount, channel) VALUES
  ( 1, 201, 'Hanoi',       '2026-10-01', 'deposit',      'VND',  5000000.00, 'counter'),
  ( 2, 201, 'Hanoi',       '2026-10-03', 'withdrawal',   'VND',  1200000.00, 'atm'),
  ( 3, 201, 'Hanoi',       '2026-10-15', 'fee',          'VND',    11000.00, NULL),
  ( 4, 202, 'Hanoi',       '2026-10-02', 'deposit',      'VND', 20000000.00, 'mobile'),
  ( 5, 202, 'Hanoi',       '2026-10-20', 'transfer_out', 'VND',  7500000.00, 'mobile'),
  ( 6, 203, 'Da Nang',     '2026-10-05', 'deposit',      'VND',  3000000.00, 'counter'),
  ( 7, 203, 'Da Nang',     '2026-10-06', 'withdrawal',   'VND',   500000.00, 'atm'),
  ( 8, 203, 'Da Nang',     '2026-10-28', 'withdrawal',   'VND',   800000.00, 'atm'),
  ( 9, 204, 'Ho Chi Minh', '2026-10-09', 'deposit',      'VND', 45000000.00, 'mobile'),
  (10, 204, 'Ho Chi Minh', '2026-10-11', 'transfer_out', 'VND', 12000000.00, 'internet'),
  (11, 204, 'Ho Chi Minh', '2026-10-31', 'fee',          'VND',    22000.00, NULL),
  (12, 205, 'Ho Chi Minh', '2026-10-12', 'deposit',      'USD',     1500.00, 'counter');

-- Bài 1 (COUNT(*) và COUNT(cột)):
-- Bảng: transactions
-- Cột kết quả (đúng thứ tự):
--   - total_txn = tổng số giao dịch
--   - txn_with_channel = số giao dịch có channel (channel khác NULL)
-- Kết quả chỉ có 1 dòng, tính trên toàn bộ bảng.


-- Bài 2 (GROUP BY và SUM):
-- Bảng: transactions
-- Cột kết quả (đúng thứ tự): txn_type, total_amount (tổng amount của loại đó)
-- Điều kiện: chỉ xét giao dịch có currency là 'VND'.
-- Sắp xếp: total_amount giảm dần.


-- Bài 3 (Lọc nhóm với HAVING):
-- Bảng: transactions
-- Cột kết quả (đúng thứ tự):
--   - account_id
--   - txn_count = số giao dịch của tài khoản
--   - total_amount = tổng amount của tài khoản
-- Điều kiện: chỉ xét giao dịch VND; chỉ giữ tài khoản có từ 3 giao dịch trở lên.
-- Sắp xếp: account_id tăng dần.


-- Bài 4 (COUNT DISTINCT):
-- Bảng: transactions
-- Cột kết quả (đúng thứ tự):
--   - branch
--   - active_accounts = số tài khoản khác nhau có giao dịch tại chi nhánh đó
-- Điều kiện: chỉ xét giao dịch VND.
-- Sắp xếp: branch từ A đến Z.


-- Bài 5 (AVG và ROUND):
-- Bảng: transactions
-- Cột kết quả (đúng thứ tự):
--   - branch
--   - avg_deposit = số tiền nộp trung bình của chi nhánh, làm tròn đến đơn vị
-- Điều kiện: chỉ xét giao dịch có txn_type là 'deposit' và currency là 'VND'.
-- Sắp xếp: branch từ A đến Z.


-- Bài 6 (Nhiều aggregate trên một nhóm lọc):
-- Bảng: transactions
-- Cột kết quả (đúng thứ tự):
--   - total_fee = tổng số tiền phí đã thu
--   - charged_accounts = số tài khoản khác nhau bị thu phí
-- Điều kiện: chỉ xét giao dịch có txn_type là 'fee'.
-- Kết quả chỉ có 1 dòng.
