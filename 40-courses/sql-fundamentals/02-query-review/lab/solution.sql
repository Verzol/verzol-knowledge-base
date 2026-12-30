-- Lab 02: Lời giải chi tiết (chạy tiếp sau khi đã nạp bảng và dữ liệu từ exercise.sql).

-- ============================================================================
-- Bài 1. Kết quả mong đợi: 3 dòng theo đúng thứ tự:
--   1003 | 102 | current | 120000000
--   1008 | 104 | savings | 80000000
--   1002 | 101 | savings | 50000000
-- Giải thích:
-- - Trước LIMIT có 8 tài khoản current/savings đang mở.
-- - Viết `closed_on = NULL` thì so sánh luôn ra NULL, WHERE bỏ mọi dòng: 0 dòng.
-- - Viết `product = 'savings' OR product = 'current' AND closed_on IS NULL` (không
--   ngoặc) thì AND gắn với vế current, nên 3 tài khoản savings đã đóng (1005, 1011,
--   1013) lọt vào: 11 dòng trước LIMIT. Top 3 tình cờ không đổi chỉ vì các tài khoản
--   đã đóng có balance 0; luôn kiểm tra số dòng trước khi LIMIT.
-- - account_id là tie-breaker để thứ tự xác định khi balance bằng nhau.
-- ============================================================================
SELECT account_id,
       customer_id,
       product,
       balance
FROM accounts
WHERE product IN ('current', 'savings')
  AND closed_on IS NULL
ORDER BY balance DESC, account_id ASC
LIMIT 3;

-- ============================================================================
-- Bài 2. Kết quả mong đợi: 1 dòng:
--   13 | 4 | 9 | 819700000 | 500000000 | 2021-07-09
-- Giải thích:
-- - COUNT(*) đếm mọi dòng (13); COUNT(closed_on) bỏ qua NULL nên chỉ đếm 4 tài khoản
--   đã đóng (1005, 1009, 1011, 1013). Hiệu của chúng là số tài khoản còn mở (9).
-- - Viết COUNT(*) ở cả hai cột sẽ ra 13 | 13 | 0: sai vì không phân biệt được NULL.
-- - Query có aggregate mà không có GROUP BY nên trả đúng một dòng khi không có
--   HAVING (HAVING có thể loại dòng duy nhất đó); câu này không có HAVING.
-- - MIN(opened_on) đúng vì TEXT 'YYYY-MM-DD' so sánh theo chữ cũng là theo thời gian.
-- ============================================================================
SELECT COUNT(*)                    AS total_accounts,
       COUNT(closed_on)            AS closed_accounts,
       COUNT(*) - COUNT(closed_on) AS open_accounts,
       SUM(balance)                AS total_balance,
       MAX(balance)                AS max_balance,
       MIN(opened_on)              AS first_opened_on
FROM accounts;

-- ============================================================================
-- Bài 3. Kết quả mong đợi: 3 dòng theo đúng thứ tự:
--   102 | 2 | 620000000
--   104 | 2 | 122000000
--   101 | 2 | 65000000
-- Giải thích bẫy:
-- - Quên lọc `closed_on IS NULL` ở WHERE thì COUNT(*) đếm cả tài khoản đã đóng: khách
--   102 và 104 thành 3 tài khoản, và khách 105 (1 mở + 1 đóng) lọt vào với 2 tài
--   khoản: 4 dòng, sai yêu cầu.
-- - Viết `WHERE COUNT(*) >= 2` báo lỗi `misuse of aggregate: COUNT()` vì WHERE chạy
--   trước GROUP BY; điều kiện trên nhóm phải nằm ở HAVING.
-- ============================================================================
SELECT customer_id,
       COUNT(*)     AS open_accounts,
       SUM(balance) AS total_balance
FROM accounts
WHERE closed_on IS NULL
GROUP BY customer_id
HAVING COUNT(*) >= 2
ORDER BY total_balance DESC;

-- ============================================================================
-- Bài 4. Kết quả mong đợi: 8 dòng theo đúng thứ tự:
--   101 | Nguyen Van An | 2
--   102 | Tran Thi Binh | 2
--   103 | Le Hoang Cuong | 1
--   104 | Pham Thu Dung | 2
--   105 | Hoang Minh Duc | 1
--   106 | Vu Thi Hoa | 1
--   107 | Dang Quoc Khanh | 0
--   108 | Bui Ngoc Lan | 0
-- Giải thích bẫy:
-- - INNER JOIN bỏ khách 107 (không có tài khoản) và khách 108 (không có tài khoản mở
--   khớp điều kiện): 6 dòng.
-- - LEFT JOIN nhưng đặt `a.closed_on IS NULL` ở WHERE: lọc chạy SAU khi ghép, dòng
--   duy nhất của khách 108 có closed_on = '2026-09-30' nên bị loại: 7 dòng. Khách 107
--   còn lại chỉ vì dòng NULL-extended của nó tình cờ có closed_on IS NULL.
-- - Đặt điều kiện trong ON thì nó lọc tài khoản TRƯỚC khi ghép, mọi khách vẫn được giữ.
-- - COUNT(*) cho khách 107 và 108 ra 1 (đếm dòng NULL-extended); COUNT(a.account_id)
--   bỏ qua NULL nên ra 0.
-- - GROUP BY có cả full_name để chạy được trên mọi engine; PostgreSQL cũng nhận
--   GROUP BY c.customer_id một mình vì đó là khoá chính của customers.
-- ============================================================================
SELECT c.customer_id,
       c.full_name,
       COUNT(a.account_id) AS open_accounts
FROM customers AS c
LEFT JOIN accounts AS a
  ON a.customer_id = c.customer_id
 AND a.closed_on IS NULL
GROUP BY c.customer_id, c.full_name
ORDER BY c.customer_id;

-- ============================================================================
-- Bài 5. Kết quả mong đợi: 2 dòng theo đúng thứ tự:
--   101 | Nguyen Van An | retail
--   104 | Pham Thu Dung | premier
-- Giải thích bẫy:
-- - Chi nhánh HN01 quản lý 1001 và 1002 (khách 101, đang mở), 1005 (khách 102, đã
--   đóng) và 1008 (khách 104, đang mở).
-- - JOIN thẳng customers, accounts, branches trả khách 101 hai lần (hai tài khoản):
--   3 dòng. IN chỉ kiểm tra tồn tại nên mỗi khách xuất hiện tối đa một lần.
-- - Quên lọc closed_on IS NULL thì khách 102 lọt vào nhờ tài khoản 1005 đã đóng.
-- - Scalar subquery trên branches trả đúng một giá trị vì branch_code là duy nhất
--   trong dữ liệu; nếu không tìm thấy mã, nó trả NULL và kết quả là 0 dòng.
-- ============================================================================
SELECT customer_id,
       full_name,
       segment
FROM customers
WHERE customer_id IN (
        SELECT customer_id
        FROM accounts
        WHERE closed_on IS NULL
          AND branch_id = (SELECT branch_id FROM branches WHERE branch_code = 'HN01')
      )
ORDER BY customer_id;

-- ============================================================================
-- Bài 6. Kết quả mong đợi: 7 dòng theo đúng thứ tự:
--   101 | HN01 | 2 | 65000000
--   102 | HCM01 | 2 | 620000000
--   103 | DN01 | 1 | 3500000
--   104 | HN01 | 1 | 80000000
--   104 | HN02 | 1 | 42000000
--   105 | HCM01 | 1 | 8000000
--   106 | HN02 | 1 | 1200000
-- Kiểm tra: 65000000 + 620000000 + 3500000 + 80000000 + 42000000 + 8000000 + 1200000
-- = 819700000 = tổng balance các tài khoản đang mở.
-- Giải thích các lỗi trong câu nháp:
-- 1) `a.closed_on = NULL` luôn ra NULL nên WHERE bỏ hết: 0 dòng. Sửa thành IS NULL.
-- 2) `GROUP BY a.customer_id` nhưng SELECT có `b.branch_code` trần. Sau khi sửa lỗi 1,
--    SQLite vẫn chạy và trả 6 dòng: khách 104 bị gộp thành một dòng account_count 2,
--    total_balance 122000000, với branch_code lấy tuỳ ý từ HN01 hoặc HN02. PostgreSQL
--    từ chối: column "b.branch_code" must appear in the GROUP BY clause or be used in
--    an aggregate function. Sửa bằng cách đưa branch_code vào GROUP BY, đúng grain
--    "1 khách tại 1 chi nhánh".
-- 3) ORDER BY chỉ theo customer_id không xác định thứ tự giữa hai dòng của khách 104;
--    thêm branch_code làm khoá thứ hai.
-- ============================================================================
SELECT a.customer_id,
       b.branch_code,
       COUNT(*)       AS account_count,
       SUM(a.balance) AS total_balance
FROM accounts AS a
JOIN branches AS b ON b.branch_id = a.branch_id
WHERE a.closed_on IS NULL
GROUP BY a.customer_id, b.branch_code
ORDER BY a.customer_id, b.branch_code;
