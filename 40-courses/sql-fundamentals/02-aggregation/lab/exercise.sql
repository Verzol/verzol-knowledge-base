-- Lab 02: Aggregation
-- Dữ liệu ngân hàng giả lập (không phải dữ liệu thật).
-- Bảng được làm phẳng (có sẵn branch, currency) để tập trung vào aggregation; JOIN học ở bài sau.
-- Chạy được trên PostgreSQL và SQLite:
--   PostgreSQL: psql -d <db> -f exercise.sql
--   SQLite:     sqlite3 lab02.db < exercise.sql   rồi mở: sqlite3 lab02.db

DROP TABLE IF EXISTS transactions;

CREATE TABLE transactions (
  txn_id     INTEGER PRIMARY KEY,
  account_id INTEGER NOT NULL,
  branch     VARCHAR(50) NOT NULL,
  txn_date   DATE NOT NULL,
  txn_type   VARCHAR(20) NOT NULL,  -- deposit | withdrawal | transfer_out | fee
  currency   CHAR(3) NOT NULL,
  amount     NUMERIC(15, 2) NOT NULL,
  channel    VARCHAR(20)            -- NULL khi giao dịch do hệ thống tạo (ví dụ thu phí)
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

-- Bài 1. Trong cùng một câu query: đếm tổng số giao dịch, và số giao dịch có channel.


-- Bài 2. Chỉ xét giao dịch VND: tổng amount theo txn_type, sắp xếp tổng giảm dần.


-- Bài 3. Chỉ xét giao dịch VND: với mỗi account_id, đếm số giao dịch và tổng amount.
--        Chỉ giữ các tài khoản có từ 3 giao dịch trở lên.


-- Bài 4. Chỉ xét giao dịch VND: mỗi branch có bao nhiêu tài khoản khác nhau phát sinh giao dịch?


-- Bài 5. Chỉ xét deposit bằng VND: số tiền deposit trung bình theo branch, làm tròn đến đơn vị.


-- Bài 6. Tổng phí (txn_type = 'fee') đã thu và số tài khoản bị thu phí.

