-- Lab 01: lời giải. Chạy sau exercise.sql (cần bảng và dữ liệu mẫu).

-- Bài 1. 6 dòng, bắt đầu bằng 'Do Thi Hoa', kết thúc bằng 'Tran Thi Binh'.
SELECT full_name, city
FROM customers
ORDER BY full_name;

-- Bài 2. 1 dòng: 4, 'Pham Thi Dung'.
SELECT customer_id, full_name
FROM customers
WHERE city = 'Hanoi'
  AND segment = 'affluent';

-- Bài 3. 1 dòng: 5, 'Hoang Van Em'.
-- Lưu ý: WHERE city = NULL trả về 0 dòng; phải dùng IS NULL.
SELECT customer_id, full_name
FROM customers
WHERE city IS NULL;

-- Bài 4. 106 (320000000), 104 (180000000), 108 (95000000).
-- Lọc currency trước: không so sánh số dư VND với USD.
SELECT account_id, balance
FROM accounts
WHERE currency = 'VND'
ORDER BY balance DESC
LIMIT 3;

-- Bài 5. 2 dòng: 'current', 'savings'.
SELECT DISTINCT account_type
FROM accounts
ORDER BY account_type;

-- Bài 6. 4 dòng: 107, 105, 108, 102.
-- Chia cho 1000000.0 (số thập phân): trên SQLite, cột NUMERIC có thể được lưu
-- dạng INTEGER, và 2500000 / 1000000 sẽ ra 2 do chia số nguyên.
-- Alias balance_million dùng được trong ORDER BY nhưng không dùng được trong WHERE.
SELECT account_id,
       opened_on,
       balance / 1000000.0 AS balance_million
FROM accounts
WHERE opened_on >= '2024-01-01'
ORDER BY opened_on DESC;
