-- Lab 09: Index và view
--
-- Bối cảnh: Bạn là data engineer ở một ngân hàng bán lẻ, đang rà soát hiệu năng truy vấn
-- và thiết kế view báo cáo trên bộ dữ liệu khách hàng - tài khoản - giao dịch quý 1/2026.
-- Schema gồm customers, accounts, transactions và view v_active_accounts (có sẵn index
-- idx_customers_name trên customers.customer_name). Dữ liệu giả lập, không phải dữ liệu thật.
--
-- Chạy trên web lab, hoặc trên máy:
--   sqlite3 lab09.db < exercise.sql   rồi mở: sqlite3 lab09.db
-- Lưu ý: mỗi bài trên web lab chạy trên một bản dữ liệu mới vừa nạp từ file này.

PRAGMA foreign_keys = ON;

DROP VIEW IF EXISTS v_posted_summary;
DROP VIEW IF EXISTS v_active_accounts;
DROP TABLE IF EXISTS transactions;
DROP TABLE IF EXISTS accounts;
DROP TABLE IF EXISTS customers;

-- Bảng customers: mỗi dòng là một khách hàng.
CREATE TABLE customers (
  customer_id   INTEGER PRIMARY KEY,  -- mã khách hàng (alias của rowid)
  customer_name TEXT NOT NULL,        -- tên khách hàng (dữ liệu giả; có tên tiếng Việt có dấu)
  segment       TEXT NOT NULL,        -- phân khúc: 'retail', 'premier', 'sme'
  email         TEXT,                 -- email liên hệ; NULL = khách chưa cung cấp
  city          TEXT NOT NULL         -- thành phố cư trú
);

INSERT INTO customers (customer_id, customer_name, segment, email, city) VALUES
  (101, 'An Nguyen',      'retail',  'an.nguyen@example.com',  'Hanoi'),
  (102, 'Binh Tran',      'premier', 'binh.tran@example.com',  'HCMC'),
  (103, 'Cuong Le',       'retail',  NULL,                     'Danang'),
  (104, 'Dung Pham',      'sme',     'dung.pham@example.com',  'Hanoi'),
  (105, 'Hoa Do',         'retail',  'hoa.do@example.com',     'HCMC'),
  (106, 'Minh Vu',        'premier', 'minh.vu@example.com',    'Hanoi'),
  (107, 'Lan Hoang',      'retail',  NULL,                     'HCMC'),
  (108, 'Nguyễn Thị Mai', 'retail',  'mai.nguyen@example.com', 'Hanoi');

-- Index thường sẵn có trên customer_name (chỉ chứa customer_name và rowid/customer_id).
CREATE INDEX idx_customers_name ON customers (customer_name);

-- Bảng accounts: mỗi dòng là một tài khoản của khách hàng.
CREATE TABLE accounts (
  account_id  INTEGER PRIMARY KEY,                        -- mã tài khoản
  customer_id INTEGER NOT NULL REFERENCES customers,      -- khách hàng sở hữu
  product     TEXT NOT NULL,                              -- loại: 'current', 'savings', 'term_deposit'
  opened_on   TEXT NOT NULL,                              -- ngày mở, dạng 'YYYY-MM-DD'
  closed_on   TEXT,                                       -- ngày đóng, dạng 'YYYY-MM-DD'; NULL = đang hoạt động
  balance     INTEGER NOT NULL CHECK (balance >= 0)       -- số dư, VND, không âm
);

INSERT INTO accounts (account_id, customer_id, product, opened_on, closed_on, balance) VALUES
  ( 1, 101, 'current',      '2025-10-01', NULL,          2500000),
  ( 2, 101, 'savings',      '2025-11-15', NULL,         15000000),
  ( 3, 102, 'current',      '2024-06-10', NULL,         42000000),
  ( 4, 103, 'current',      '2025-01-20', '2026-02-28',        0),
  ( 5, 104, 'current',      '2025-03-05', NULL,        120000000),
  ( 6, 105, 'savings',      '2025-07-01', NULL,          8500000),
  ( 7, 106, 'current',      '2024-09-12', NULL,         19000000),
  ( 8, 106, 'term_deposit', '2025-12-01', NULL,        100000000),
  ( 9, 107, 'current',      '2025-08-22', '2026-03-15',        0),
  (10, 108, 'current',      '2026-01-10', NULL,          6000000);

-- Bảng transactions: mỗi dòng là một giao dịch phát sinh trên một tài khoản.
CREATE TABLE transactions (
  txn_id     INTEGER PRIMARY KEY,                         -- mã giao dịch
  account_id INTEGER NOT NULL REFERENCES accounts,        -- tài khoản phát sinh
  txn_ts     TEXT NOT NULL,                               -- thời điểm giao dịch, dạng 'YYYY-MM-DD HH:MM:SS'
  txn_type   TEXT NOT NULL,                               -- loại: 'deposit', 'withdrawal', 'transfer_out', 'fee'
  amount     INTEGER NOT NULL CHECK (amount > 0),         -- số tiền, VND, luôn dương
  status     TEXT NOT NULL                                -- trạng thái: 'posted', 'pending', 'reversed'
);

INSERT INTO transactions (txn_id, account_id, txn_ts, txn_type, amount, status) VALUES
  ( 1,  1, '2026-01-05 09:00:00', 'deposit',        3000000, 'posted'),
  ( 2,  1, '2026-01-12 14:30:00', 'withdrawal',      500000, 'posted'),
  ( 3,  2, '2026-01-20 10:15:00', 'deposit',       15000000, 'posted'),
  ( 4,  3, '2026-02-01 08:45:00', 'deposit',       50000000, 'posted'),
  ( 5,  3, '2026-02-14 19:00:00', 'transfer_out',   8000000, 'posted'),
  ( 6,  4, '2026-02-10 11:00:00', 'fee',              22000, 'posted'),
  ( 7,  5, '2026-02-18 16:20:00', 'deposit',      120000000, 'posted'),
  ( 8,  5, '2026-03-01 09:10:00', 'transfer_out',   5000000, 'pending'),
  ( 9,  6, '2026-03-03 13:05:00', 'deposit',        8500000, 'posted'),
  (10,  7, '2026-03-05 10:00:00', 'deposit',       20000000, 'posted'),
  (11,  7, '2026-03-10 15:40:00', 'withdrawal',     1000000, 'posted'),
  (12,  7, '2026-03-15 21:00:00', 'transfer_out',   2000000, 'reversed'),
  (13,  8, '2026-03-18 09:30:00', 'deposit',      100000000, 'posted'),
  (14,  9, '2026-03-12 12:00:00', 'fee',              11000, 'posted'),
  (15, 10, '2026-03-20 08:15:00', 'deposit',        6000000, 'pending'),
  (16, 10, '2026-03-25 17:45:00', 'transfer_out',    500000, 'pending');

-- View v_active_accounts: chỉ hiển thị các tài khoản đang mở (closed_on IS NULL).
CREATE VIEW v_active_accounts AS
SELECT account_id, customer_id, product, opened_on, balance
FROM accounts
WHERE closed_on IS NULL;


-- Bài 1 (EXPLAIN QUERY PLAN: sargable vs non-sargable):
-- Tình huống: Trước khi tối ưu tra cứu khách hàng, bạn kiểm tra kế hoạch thực thi của câu SELECT theo tên gốc trên bảng đã có idx_customers_name.
-- Bảng: customers
-- Cột kết quả (đúng thứ tự): kết quả trực tiếp của EXPLAIN QUERY PLAN (4 cột mặc định: id, parent, notused, detail) cho câu SELECT lấy customer_id, customer_name, city với WHERE customer_name = 'An Nguyen'.
-- Điều kiện: customer_name = 'An Nguyen'.
-- Lưu ý: Trước khi nộp, tự chạy thêm EXPLAIN QUERY PLAN với WHERE UPPER(customer_name) = 'AN NGUYEN' (ra SCAN) và với SELECT customer_id, customer_name (bỏ cột city, ra USING COVERING INDEX) để đối chiếu.


-- Bài 2 (Expression index và giới hạn ASCII của UPPER):
-- Tình huống: Ứng dụng tìm kiếm khách hàng bằng WHERE UPPER(customer_name) IN (...). Bạn tạo expression index để tránh SCAN rồi chạy truy vấn kiểm tra hành vi của UPPER() với tên tiếng Việt có dấu.
-- Bảng: customers
-- Cột kết quả (đúng thứ tự):
--   - customer_id
--   - customer_name
--   - upper_name = UPPER(customer_name)
-- Điều kiện:
--   1) Tạo index tên idx_customers_upper_name trên customers (UPPER(customer_name)).
--   2) Truy vấn cuối lọc WHERE UPPER(customer_name) IN ('AN NGUYEN', 'NGUYỄN THỊ MAI').
-- Sắp xếp: customer_id tăng dần.
-- Lưu ý: Quan sát khách hàng 108 ('Nguyễn Thị Mai') có xuất hiện trong kết quả không, và tự chạy EXPLAIN QUERY PLAN để xác nhận idx_customers_upper_name được sử dụng.


-- Bài 3 (Composite covering index và leftmost prefix):
-- Tình huống: Báo cáo vận hành thường xuyên lấy các giao dịch 'posted' của một vài tài khoản theo thứ tự thời gian, chỉ cần 4 cột (account_id, status, txn_ts, amount). Tạo một composite covering index tối ưu cho truy vấn này rồi chạy truy vấn cho tài khoản 3 và 7.
-- Bảng: transactions
-- Cột kết quả (đúng thứ tự):
--   - account_id
--   - status
--   - txn_ts
--   - amount
-- Điều kiện:
--   1) Tạo index tên idx_txns_acc_status_ts_amt trên transactions (account_id, status, txn_ts, amount).
--   2) Lọc account_id IN (3, 7) AND status = 'posted'.
-- Sắp xếp: account_id tăng dần; cùng account_id thì txn_ts tăng dần.
-- Lưu ý: Tự chạy EXPLAIN QUERY PLAN để kiểm tra USING COVERING INDEX và không còn TEMP B-TREE cho ORDER BY; sau đó thử bỏ điều kiện account_id để thấy vi phạm quy tắc leftmost prefix.


-- Bài 4 (Partial index cho ngoại lệ và kiểm tra metadata bằng sqlite_master):
-- Tình huống: Bảng transactions được ghi liên tục và chỉ số ít dòng đang 'pending'. Để giảm chi phí ghi, tạo partial index chỉ cho dòng 'pending', đồng thời tạo partial unique index chặn trùng email khi email không NULL. Cuối cùng liệt kê tất cả index do người dùng tạo.
-- Bảng: transactions, customers, sqlite_master
-- Cột kết quả (đúng thứ tự):
--   - tbl_name
--   - name
-- Điều kiện:
--   1) Tạo partial index tên idx_txns_pending_ts trên transactions (txn_ts) WHERE status = 'pending'.
--   2) Tạo partial unique index tên idx_customers_email_uniq trên customers (email) WHERE email IS NOT NULL.
--   3) Truy vấn sqlite_master lấy type = 'index' AND name NOT LIKE 'sqlite_autoindex_%'.
-- Sắp xếp: tbl_name tăng dần; cùng tbl_name thì name tăng dần.
-- Lưu ý: Sau đó tự kiểm tra EXPLAIN QUERY PLAN cho truy vấn SELECT txn_id, txn_ts FROM transactions WHERE status = 'pending' ORDER BY txn_ts; (để thấy index nhỏ được dùng mà không cần TEMP B-TREE).


-- Bài 5 (View tổng hợp giao dịch posted trên tài khoản đang hoạt động):
-- Tình huống: Bộ phận kế toán cần một view tái sử dụng tên v_posted_summary thống kê số giao dịch và tổng giá trị đã ghi sổ ('posted') của từng tài khoản đang mở, giữ nguyên cả tài khoản chưa có giao dịch 'posted' nào.
-- Bảng: v_active_accounts, customers, transactions
-- Cột kết quả (đúng thứ tự):
--   - account_id
--   - customer_name
--   - product
--   - balance
--   - txn_count = số giao dịch status = 'posted' của tài khoản (0 nếu không có)
--   - posted_volume = tổng amount của các giao dịch status = 'posted' (0 nếu không có)
-- Điều kiện:
--   1) Tạo view tên v_posted_summary dựa trên v_active_accounts, customers và LEFT JOIN transactions (chỉ lấy status = 'posted' trong điều kiện JOIN để không làm rơi tài khoản 10).
--   2) Truy vấn cuối đọc toàn bộ view v_posted_summary.
-- Sắp xếp: account_id tăng dần.
-- Lưu ý: Cẩn thận hai bẫy: đặt t.status = 'posted' ở WHERE làm mất tài khoản 10, và dùng COUNT(*) thay vì COUNT(t.txn_id) sẽ đếm sai tài khoản 10 thành 1.


-- Bài 6 (Debug: DELETE FROM v_active_accounts và INSTEAD OF DELETE trigger):
-- Tình huống: Một đồng nghiệp chạy câu lệnh dưới đây để đóng tài khoản 7 và gặp lỗi 'cannot modify v_active_accounts because it is a view'. Trong nghiệp vụ ngân hàng, không được xoá cứng tài khoản mà phải đóng mềm bằng closed_on = '2026-03-31'.
-- Bảng: v_active_accounts, accounts
-- Cột kết quả (đúng thứ tự):
--   - account_id
--   - closed_on
--   - balance
--   - in_active_view = 1 nếu account_id vẫn còn trong v_active_accounts, ngược lại 0
-- Điều kiện:
--   1) Tạo trigger tên trg_v_active_accounts_close kiểu INSTEAD OF DELETE ON v_active_accounts, cập nhật accounts SET closed_on = '2026-03-31' WHERE account_id = OLD.account_id AND closed_on IS NULL.
--   2) Thực thi DELETE FROM v_active_accounts WHERE account_id = 7;.
--   3) Truy vấn kiểm chứng các tài khoản có account_id IN (4, 7, 9).
-- Sắp xếp: account_id tăng dần.
-- Câu query nháp:
--
-- DELETE FROM v_active_accounts WHERE account_id = 7;
-- Lưu ý: Trên hệ thống production thật, nên ưu tiên UPDATE trực tiếp bảng accounts thay vì giấu soft-close sau một câu DELETE trên view.
