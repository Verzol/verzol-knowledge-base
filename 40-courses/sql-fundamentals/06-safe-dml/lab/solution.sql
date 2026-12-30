-- Lab 06: Lời giải (chạy sau exercise.sql).
-- Mỗi bài được chấm trên một bản dữ liệu mới. Các khối cũng được viết để chạy tuần tự cả file
-- một lần sau exercise.sql vẫn ra đúng kết quả mong đợi.
-- Các dòng kết quả mong đợi được liệt kê theo đúng thứ tự của ORDER BY trong lời giải.

-- ============================================================================
-- Bài 1. Kết quả mong đợi: 2 dòng
--   109 | Liam O'Connor | retail | liam.oconnor@example.com
--   111 | Trịnh Gia Quân | retail | NULL
-- Giải thích:
-- - Khách 110 trùng email với khách 102 nên OR IGNORE bỏ qua đúng dòng đó; 109 và 111 vẫn vào.
-- - Khách 111 có email NULL: UNIQUE không coi các NULL là trùng nhau (khách 104, 106 cũng NULL).
-- - segment không được liệt kê nên nhận DEFAULT 'retail'.
-- Bẫy:
-- - INSERT thường (không OR IGNORE) báo "UNIQUE constraint failed: customers.email" và ABORT
--   huỷ cả câu lệnh: cả 109 và 111 cũng không vào.
-- - Viết 'Liam O'Connor' (một dấu nháy) là lỗi cú pháp; trong literal SQL phải gấp đôi: ''.
-- ============================================================================
INSERT OR IGNORE INTO customers (customer_id, full_name, city, email, joined_on) VALUES
  (109, 'Liam O''Connor',   'Hà Nội',  'liam.oconnor@example.com', '2026-11-25'),
  (110, 'Ngô Thanh Phương', 'Đà Nẵng', 'binh.tran@example.com',    '2026-11-25'),
  (111, 'Trịnh Gia Quân',   'TP.HCM',  NULL,                       '2026-11-25');

SELECT customer_id, full_name, segment, email
FROM customers
WHERE customer_id >= 109
ORDER BY customer_id;

-- ============================================================================
-- Bài 2. Kết quả mong đợi: 1 dòng
--   2 | 4
-- Giải thích:
-- - Preview với đúng WHERE trả 2 dòng (102, 106): khách 116 không tồn tại.
-- - WHERE không khớp 116 không phải lỗi; chỉ changes() = 2 (khác con số 3 của ticket) lộ ra
--   vấn đề. Trong thực tế: dừng, hỏi lại người tạo ticket về mã 116 trước khi coi là xong.
-- - premier_customers: 103, 105 có sẵn + 102, 106 vừa nâng = 4.
-- Bẫy:
-- - Chạy hai câu UPDATE riêng (mỗi câu một khách) thì changes() chỉ còn số của câu cuối (1).
-- - Chèn một câu DML khác giữa UPDATE và SELECT cuối làm changes() phản ánh câu đó.
-- ============================================================================
SELECT customer_id, full_name, segment
FROM customers
WHERE customer_id IN (102, 106, 116);

UPDATE customers
SET segment = 'premier'
WHERE customer_id IN (102, 106, 116);

SELECT changes() AS changed_rows,
       (SELECT COUNT(*) FROM customers WHERE segment = 'premier') AS premier_customers;

-- ============================================================================
-- Bài 3. Kết quả mong đợi: 7 dòng
--   2001 | 2026-11-24 | 15200000 | B20261124 | B20261124
--   2001 | 2026-11-25 | 14700000 | B20261125 | B20261125
--   2002 | 2026-11-24 | 835000 | B20261124 | B20261125
--   2002 | 2026-11-25 | 790000 | B20261125 | B20261125
--   2003 | 2026-11-24 | 50000000 | B20261124 | B20261124
--   2003 | 2026-11-25 | 50000000 | B20261125 | B20261125
--   2004 | 2026-11-25 | 2300000 | B20261125 | B20261125
-- Giải thích:
-- - 4 dòng feed ngày 2026-11-25 là dòng mới; dòng feed 2002/2026-11-24 đụng PRIMARY KEY nên
--   đi vào DO UPDATE: closing_balance 830000 -> 835000, updated_batch -> B20261125,
--   created_batch vẫn B20261124.
-- - Chạy lần hai: cả 5 dòng feed đều đụng khoá, DO UPDATE ghi lại đúng các giá trị cũ, nên bảng
--   không đổi (idempotent).
-- - WHERE true tránh việc parser hiểu ON của upsert là ON của một join.
-- Bẫy:
-- - INSERT thường: lỗi "UNIQUE constraint failed: daily_balances.account_id,
--   daily_balances.balance_date" ở dòng 2002/2026-11-24, cả câu bị huỷ.
-- - INSERT OR IGNORE: không lỗi nhưng bản sửa 835000 bị bỏ qua, 2002/2026-11-24 vẫn 830000.
-- - INSERT OR REPLACE: dòng 2002/2026-11-24 bị xoá rồi chèn lại, created_batch thành B20261125
--   (mất lịch sử lô đầu tiên).
-- - SET ... = closing_balance (không có excluded.) giữ nguyên giá trị CŨ, bản sửa không vào.
-- ============================================================================
INSERT INTO daily_balances (account_id, balance_date, closing_balance, created_batch, updated_batch)
SELECT account_id, balance_date, closing_balance, batch_id, batch_id
FROM balance_feed
WHERE true
ON CONFLICT (account_id, balance_date) DO UPDATE SET
  closing_balance = excluded.closing_balance,
  updated_batch   = excluded.updated_batch;

-- Chạy lại lần hai để kiểm tra tính idempotent.
INSERT INTO daily_balances (account_id, balance_date, closing_balance, created_batch, updated_batch)
SELECT account_id, balance_date, closing_balance, batch_id, batch_id
FROM balance_feed
WHERE true
ON CONFLICT (account_id, balance_date) DO UPDATE SET
  closing_balance = excluded.closing_balance,
  updated_batch   = excluded.updated_batch;

SELECT account_id, balance_date, closing_balance, created_batch, updated_batch
FROM daily_balances
ORDER BY account_id, balance_date;

-- ============================================================================
-- Bài 4. Kết quả mong đợi: 5 dòng
--   2001 | current | 0
--   2002 | savings | 2
--   2004 | savings | 2
--   2006 | savings | 2
--   2007 | current | 0
-- Giải thích:
-- - savings có hai mức đã hiệu lực (400 từ 2026-07-01, 450 từ 2026-11-01): UPDATE ... FROM
--   sẽ chọn tùy ý một trong hai.
-- - current chỉ có mức 5 từ 2026-12-01 (chưa hiệu lực): khớp 0 dòng, UPDATE ... FROM sẽ lặng
--   lẽ bỏ qua; correlated subquery không có EXISTS sẽ trả NULL.
-- - term_deposit (2003, 2009) khớp đúng 1 dòng (550) nên không hiện; 2005, 2008 đã đóng.
-- Bẫy:
-- - COUNT(*) thay cho COUNT(r.product): dòng LEFT JOIN không khớp vẫn đếm là 1, nên 2001 và 2007
--   biến mất (chỉ còn 3 dòng savings).
-- - Đặt r.effective_on <= '2026-11-25' ở WHERE thay vì ở ON: dòng không khớp có
--   r.effective_on NULL bị loại, LEFT JOIN thành INNER JOIN, cũng mất 2001 và 2007.
-- - Bỏ điều kiện effective_on: term_deposit đếm 2 (tính cả mức 600 tương lai), current đếm 1,
--   ra một danh sách khác (2002, 2003, 2004, 2006, 2009).
-- ============================================================================
SELECT a.account_id,
       a.product,
       COUNT(r.product) AS match_count
FROM accounts AS a
LEFT JOIN rate_lookup AS r
  ON r.product = a.product
 AND r.effective_on <= '2026-11-25'
WHERE a.closed_on IS NULL
GROUP BY a.account_id, a.product
HAVING COUNT(r.product) <> 1
ORDER BY a.account_id;

-- ============================================================================
-- Bài 5. Kết quả mong đợi: 9 dòng
--   2001 | current | NULL | 10
--   2002 | savings | NULL | 450
--   2003 | term_deposit | NULL | 550
--   2004 | savings | NULL | 450
--   2005 | term_deposit | 2025-09-15 | 520
--   2006 | savings | NULL | 450
--   2007 | current | NULL | 10
--   2008 | savings | 2026-10-31 | 380
--   2009 | term_deposit | NULL | 550
-- Giải thích:
-- - Subquery r rút rate_lookup về đúng một dòng mỗi product: dòng có effective_on bằng MAX
--   của các ngày <= '2026-11-25'. savings -> 450, term_deposit -> 550. current không có ngày
--   nào hợp lệ nên MAX là NULL, so sánh = NULL không đúng, current không có dòng trong r.
-- - Join với r chỉ cho tối đa một dòng mỗi tài khoản, nên kết quả tất định; current không khớp
--   nên giữ 10; tài khoản đóng bị loại bởi closed_on IS NULL.
-- - changes() sau UPDATE này là 5 (2002, 2003, 2004, 2006, 2009).
-- Vì sao câu nháp sai:
-- - savings nhận 400 HOẶC 450, term_deposit nhận 550 HOẶC 600 (tùy ý, có thể đổi giữa các
--   lần chạy); current nhận 5 dù mức này chưa hiệu lực; 2005 và 2008 đã đóng cũng bị sửa.
-- Cách viết thay thế tương đương (correlated subquery + EXISTS):
--   UPDATE accounts
--   SET rate_bp = (SELECT l.rate_bp FROM rate_lookup AS l
--                  WHERE l.product = accounts.product AND l.effective_on <= '2026-11-25'
--                  ORDER BY l.effective_on DESC LIMIT 1)
--   WHERE accounts.closed_on IS NULL
--     AND EXISTS (SELECT 1 FROM rate_lookup AS l
--                 WHERE l.product = accounts.product AND l.effective_on <= '2026-11-25');
--   Thiếu EXISTS: subquery của current rỗng trả NULL, câu lệnh vỡ với
--   "NOT NULL constraint failed: accounts.rate_bp" (nếu cột cho phép NULL thì lãi suất bị xoá).
-- ============================================================================
UPDATE accounts
SET rate_bp = r.rate_bp
FROM (
  SELECT l.product, l.rate_bp
  FROM rate_lookup AS l
  WHERE l.effective_on = (
    SELECT MAX(l2.effective_on)
    FROM rate_lookup AS l2
    WHERE l2.product = l.product
      AND l2.effective_on <= '2026-11-25'
  )
) AS r
WHERE accounts.product = r.product
  AND accounts.closed_on IS NULL;

SELECT account_id, product, closed_on, rate_bp
FROM accounts
ORDER BY account_id;

-- ============================================================================
-- Bài 6. Kết quả mong đợi: 7 dòng
--   5001 | 2001 | fee | 11000
--   5002 | 2002 | deposit | 2000000
--   5004 | 2004 | withdrawal | 500000
--   5005 | 2007 | fee | 22000
--   5006 | 2003 | transfer_out | 3000000
--   5008 | 2009 | deposit | 10000000
--   5010 | 2007 | withdrawal | 200000
-- Giải thích:
-- - Preview trả 3 (5003, 5007, 5009); changes() sau DELETE cũng là 3.
-- - 5005 chỉ có yêu cầu 'rejected' nên được giữ; 5003 có hai yêu cầu 'approved' trùng nhau
--   nhưng EXISTS chỉ hỏi "có hay không", nên vẫn là một dòng bị xoá.
-- Vì sao câu nháp sai:
-- - Subquery không tương quan với dòng đang xét: reversals có dòng 'approved', nên EXISTS đúng
--   với MỌI giao dịch; câu nháp xoá cả 10 dòng và SELECT cuối trả 0 dòng. Không có lỗi nào.
-- Bẫy khi preview:
-- - Preview bằng JOIN transactions với reversals (approved) đếm 4, vì 5003 xuất hiện hai lần;
--   con số đó không khớp changes() = 3 của DELETE. Preview phải dùng đúng WHERE của DELETE.
-- ============================================================================
SELECT COUNT(*) AS rows_to_delete
FROM transactions
WHERE EXISTS (SELECT 1
              FROM reversals AS r
              WHERE r.txn_id = transactions.txn_id
                AND r.approval_status = 'approved');

DELETE FROM transactions
WHERE EXISTS (SELECT 1
              FROM reversals AS r
              WHERE r.txn_id = transactions.txn_id
                AND r.approval_status = 'approved');

SELECT txn_id, account_id, txn_type, amount
FROM transactions
ORDER BY txn_id;
