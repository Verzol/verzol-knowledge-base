-- Lab 01: SELECT basics
-- Dữ liệu ngân hàng giả lập (không phải dữ liệu thật).
-- Chạy được trên PostgreSQL và SQLite:
--   PostgreSQL: psql -d <db> -f exercise.sql
--   SQLite:     sqlite3 lab01.db < exercise.sql   rồi mở: sqlite3 lab01.db
-- Viết query của bạn dưới mỗi đề bài. So với solution.sql sau khi làm xong.

DROP TABLE IF EXISTS accounts;
DROP TABLE IF EXISTS customers;

CREATE TABLE customers (
  customer_id INTEGER PRIMARY KEY,
  full_name   VARCHAR(100) NOT NULL,
  city        VARCHAR(50),
  segment     VARCHAR(20) NOT NULL
);

CREATE TABLE accounts (
  account_id   INTEGER PRIMARY KEY,
  customer_id  INTEGER NOT NULL REFERENCES customers (customer_id),
  account_type VARCHAR(20) NOT NULL,
  currency     CHAR(3) NOT NULL,
  balance      NUMERIC(15, 2) NOT NULL,
  opened_on    DATE NOT NULL
);

INSERT INTO customers (customer_id, full_name, city, segment) VALUES
  (1, 'Nguyen Van An', 'Hanoi',       'mass'),
  (2, 'Tran Thi Binh', 'Ho Chi Minh', 'affluent'),
  (3, 'Le Van Cuong',  'Da Nang',     'mass'),
  (4, 'Pham Thi Dung', 'Hanoi',       'affluent'),
  (5, 'Hoang Van Em',  NULL,          'mass'),
  (6, 'Do Thi Hoa',    'Hue',         'sme');

INSERT INTO accounts (account_id, customer_id, account_type, currency, balance, opened_on) VALUES
  (101, 1, 'savings', 'VND',  50000000.00, '2023-01-15'),
  (102, 1, 'current', 'VND',   2500000.00, '2024-06-01'),
  (103, 2, 'savings', 'USD',     12000.00, '2022-11-20'),
  (104, 2, 'current', 'VND', 180000000.00, '2021-03-10'),
  (105, 3, 'current', 'VND',    750000.00, '2025-02-28'),
  (106, 4, 'savings', 'VND', 320000000.00, '2020-08-05'),
  (107, 5, 'current', 'VND',         0.00, '2025-09-12'),
  (108, 6, 'current', 'VND',  95000000.00, '2024-12-01');

-- Bài 1. Lấy full_name và city của mọi khách hàng, sắp xếp theo full_name từ A đến Z.


-- Bài 2. Lấy customer_id, full_name của khách hàng ở 'Hanoi' thuộc segment 'affluent'.


-- Bài 3. Lấy customer_id, full_name của khách hàng chưa có thông tin city.


-- Bài 4. Lấy account_id, balance của 3 tài khoản VND có số dư cao nhất.


-- Bài 5. Liệt kê các account_type khác nhau (mỗi giá trị một lần), sắp xếp A đến Z.


-- Bài 6. Lấy các tài khoản mở từ ngày 2024-01-01 trở đi: account_id, opened_on
--        và cột balance_million = balance chia 1 triệu. Sắp xếp opened_on mới nhất trước.

