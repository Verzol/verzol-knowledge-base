-- Lab 02: lời giải. Chạy sau exercise.sql (cần bảng và dữ liệu mẫu).

-- Bài 1. 12 | 10. COUNT(*) đếm mọi dòng; COUNT(channel) bỏ qua 2 dòng channel NULL.
SELECT COUNT(*)       AS total_txn,
       COUNT(channel) AS txn_with_channel
FROM transactions;

-- Bài 2. deposit 73000000 | transfer_out 19500000 | withdrawal 2500000 | fee 33000.
-- WHERE lọc dòng USD trước khi gom nhóm: cộng VND với USD là sai về nghiệp vụ.
SELECT txn_type,
       SUM(amount) AS total_amount
FROM transactions
WHERE currency = 'VND'
GROUP BY txn_type
ORDER BY total_amount DESC;

-- Bài 3. 3 dòng: 201 (3 | 6211000), 203 (3 | 4300000), 204 (3 | 57022000).
-- Điều kiện trên aggregate (COUNT) phải nằm ở HAVING, không phải WHERE.
SELECT account_id,
       COUNT(*)    AS txn_count,
       SUM(amount) AS total_amount
FROM transactions
WHERE currency = 'VND'
GROUP BY account_id
HAVING COUNT(*) >= 3
ORDER BY account_id;

-- Bài 4. Da Nang 1 | Hanoi 2 | Ho Chi Minh 1 (tài khoản 205 là USD nên bị loại).
SELECT branch,
       COUNT(DISTINCT account_id) AS active_accounts
FROM transactions
WHERE currency = 'VND'
GROUP BY branch
ORDER BY branch;

-- Bài 5. Da Nang 3000000 | Hanoi 12500000 | Ho Chi Minh 45000000.
SELECT branch,
       ROUND(AVG(amount), 0) AS avg_deposit
FROM transactions
WHERE currency = 'VND'
  AND txn_type = 'deposit'
GROUP BY branch
ORDER BY branch;

-- Bài 6. 33000 | 2.
SELECT SUM(amount)                AS total_fee,
       COUNT(DISTINCT account_id) AS charged_accounts
FROM transactions
WHERE txn_type = 'fee';
