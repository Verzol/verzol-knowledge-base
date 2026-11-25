-- Lab 01: SELECT basics
--
-- Bối cảnh: Bạn làm báo cáo cho bộ phận bán lẻ của một ngân hàng. Có 6 khách hàng
-- và 8 tài khoản. Một khách hàng có thể có nhiều tài khoản. Dữ liệu giả lập, không
-- phải dữ liệu thật. Hãy xem dữ liệu trước khi làm:
-- SELECT * FROM customers; và SELECT * FROM accounts;
--
-- Chạy được trên PostgreSQL và SQLite:
--   PostgreSQL: psql -d <db> -f exercise.sql
--   SQLite:     sqlite3 lab01.db < exercise.sql   rồi mở: sqlite3 lab01.db
-- Viết query của bạn dưới mỗi đề bài. So với solution.sql sau khi làm xong.

DROP TABLE IF EXISTS accounts;
DROP TABLE IF EXISTS customers;

-- Bảng customers: mỗi dòng là một khách hàng.
CREATE TABLE customers (
  customer_id INTEGER PRIMARY KEY,       -- mã khách hàng, 1 đến 6
  full_name   VARCHAR(100) NOT NULL,     -- họ tên (không dấu)
  city        VARCHAR(50),               -- thành phố; NULL nếu chưa có thông tin
  segment     VARCHAR(20) NOT NULL       -- phân khúc: 'mass' (phổ thông), 'affluent' (khách giàu), 'sme' (doanh nghiệp nhỏ)
);

-- Bảng accounts: mỗi dòng là một tài khoản của một khách hàng.
CREATE TABLE accounts (
  account_id   INTEGER PRIMARY KEY,      -- mã tài khoản, 101 đến 108
  customer_id  INTEGER NOT NULL REFERENCES customers (customer_id), -- chủ tài khoản
  account_type VARCHAR(20) NOT NULL,     -- loại: 'savings' (tiết kiệm) hoặc 'current' (thanh toán)
  currency     CHAR(3) NOT NULL,         -- loại tiền: 'VND' hoặc 'USD'
  balance      NUMERIC(15, 2) NOT NULL,  -- số dư hiện tại, tính theo currency của tài khoản
  opened_on    DATE NOT NULL             -- ngày mở tài khoản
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

-- Bài 1 (Chọn cột và sắp xếp):
-- Bảng: customers
-- Cột kết quả (đúng thứ tự): full_name, city
-- Điều kiện: lấy mọi khách hàng.
-- Sắp xếp: full_name từ A đến Z.


-- Bài 2 (Lọc với AND):
-- Bảng: customers
-- Cột kết quả (đúng thứ tự): customer_id, full_name
-- Điều kiện: city là 'Hanoi' và segment là 'affluent'.


-- Bài 3 (Lọc giá trị NULL):
-- Bảng: customers
-- Cột kết quả (đúng thứ tự): customer_id, full_name
-- Điều kiện: khách hàng chưa có thông tin city (city là NULL).


-- Bài 4 (Top N với ORDER BY và LIMIT):
-- Bảng: accounts
-- Cột kết quả (đúng thứ tự): account_id, balance
-- Điều kiện: chỉ tài khoản có currency là 'VND'.
-- Sắp xếp: balance cao nhất trước.
-- Giới hạn: 3 dòng.


-- Bài 5 (Giá trị không trùng với DISTINCT):
-- Bảng: accounts
-- Cột kết quả: account_type, mỗi giá trị chỉ xuất hiện một lần.
-- Sắp xếp: account_type từ A đến Z.


-- Bài 6 (Cột tính toán và alias):
-- Bảng: accounts
-- Cột kết quả (đúng thứ tự):
--   - account_id, opened_on
--   - balance_million = balance chia cho 1,000,000, giữ phần thập phân (ví dụ 2.5)
-- Điều kiện: opened_on từ ngày 2024-01-01 trở đi.
-- Sắp xếp: opened_on mới nhất trước.
