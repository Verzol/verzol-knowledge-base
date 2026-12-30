-- Lab 09: Lời giải chi tiết. Mỗi khối chạy trên một bản dữ liệu mới vừa nạp từ exercise.sql.
-- Lưu ý về EXPLAIN QUERY PLAN (Bài 1): cột id và notused có thể thay đổi giữa các phiên bản SQLite/sql.js;
-- phần trọng tâm là cột detail.

-- ============================================================================
-- Bài 1. Kết quả mong đợi: 1 dòng EXPLAIN QUERY PLAN (id, parent, notused, detail)
--   cột detail: SEARCH customers USING INDEX idx_customers_name (customer_name=?)
-- (Trên SQLite 3.49.1, id/parent/notused có thể là dạng integer nội bộ, không dùng để so sánh phiên bản.)
-- Giải thích & đối chiếu:
-- - Lấy thêm cột city (không có trong idx_customers_name) nên SQLite phải tra lại bảng gốc (USING INDEX).
-- - Nếu bỏ cột city (chỉ SELECT customer_id, customer_name), detail đổi thành:
--   SEARCH customers USING COVERING INDEX idx_customers_name (customer_name=?)
--   vì customer_id là alias của rowid và mọi secondary index trên rowid table đều lưu sẵn rowid.
-- - Nếu viết WHERE UPPER(customer_name) = 'AN NGUYEN', detail tụt về: SCAN customers
--   vì B-tree chỉ sắp theo giá trị gốc của customer_name, không có sẵn kết quả của UPPER().
-- ============================================================================
EXPLAIN QUERY PLAN
SELECT customer_id, customer_name, city
FROM customers
WHERE customer_name = 'An Nguyen';

-- ============================================================================
-- Bài 2. Kết quả mong đợi: 1 dòng
--   101 | An Nguyen | AN NGUYEN
-- Thứ tự: customer_id tăng dần.
-- Giải thích bẫy:
-- - Sau khi tạo idx_customers_upper_name ON customers (UPPER(customer_name)), bước tìm kiếm trong
--   EXPLAIN QUERY PLAN đổi từ SCAN customers sang:
--   SEARCH customers USING INDEX idx_customers_upper_name (<expr>=?)
--   (kèm USE TEMP B-TREE FOR ORDER BY do ORDER BY customer_id kết hợp điều kiện IN).
-- - Tuy nhiên, khách hàng 108 ('Nguyễn Thị Mai') KHÔNG xuất hiện vì UPPER() mặc định
--   của SQLite chỉ đổi ký tự ASCII: UPPER('Nguyễn Thị Mai') = 'NGUYễN THị MAI'
--   (khác 'NGUYỄN THỊ MAI'). Muốn tìm tiếng Việt có dấu ổn định, lưu thêm cột chuẩn hoá
--   do ứng dụng tính hoặc nạp ICU extension.
-- ============================================================================
CREATE INDEX idx_customers_upper_name ON customers (UPPER(customer_name));

SELECT customer_id,
       customer_name,
       UPPER(customer_name) AS upper_name
FROM customers
WHERE UPPER(customer_name) IN ('AN NGUYEN', 'NGUYỄN THỊ MAI')
ORDER BY customer_id;

-- ============================================================================
-- Bài 3. Kết quả mong đợi: 4 dòng
--   3 | posted | 2026-02-01 08:45:00 | 50000000
--   3 | posted | 2026-02-14 19:00:00 | 8000000
--   7 | posted | 2026-03-05 10:00:00 | 20000000
--   7 | posted | 2026-03-10 15:40:00 | 1000000
-- Thứ tự: account_id tăng dần, cùng account_id thì txn_ts tăng dần.
-- Giải thích bẫy:
-- - Index (account_id, status, txn_ts, amount) đặt cột lọc '=' lên trước, cột sắp xếp sau,
--   và cột payload amount ở cuối. EXPLAIN QUERY PLAN cho:
--   SEARCH transactions USING COVERING INDEX idx_txns_acc_status_ts_amt (account_id=? AND status=?)
--   (không cần đọc bảng gốc, cũng không cần USE TEMP B-TREE FOR ORDER BY).
-- - Nếu bỏ điều kiện account_id (chỉ lọc status = 'posted'), truy vấn vi phạm quy tắc
--   leftmost prefix nên index không còn dùng để tìm trực tiếp.
-- - Với giao dịch 12 của tài khoản 7, status = 'reversed' nên bị loại.
-- ============================================================================
CREATE INDEX idx_txns_acc_status_ts_amt
ON transactions (account_id, status, txn_ts, amount);

SELECT account_id, status, txn_ts, amount
FROM transactions
WHERE account_id IN (3, 7)
  AND status = 'posted'
ORDER BY account_id, txn_ts;

-- ============================================================================
-- Bài 4. Kết quả mong đợi: 3 dòng
--   customers    | idx_customers_email_uniq
--   customers    | idx_customers_name
--   transactions | idx_txns_pending_ts
-- Thứ tự: tbl_name tăng dần, cùng tbl_name thì name tăng dần.
-- Giải thích:
-- - idx_txns_pending_ts là partial index chỉ chứa các dòng pending (hiện tại là 3 dòng: 8, 15, 16);
--   khi hệ thống ghi thêm giao dịch 'posted' liên tục, SQLite không phải cập nhật index này.
-- - idx_customers_email_uniq chặn trùng email thật nhưng vẫn cho phép khách 103 và 107 có email NULL.
-- - Lưu ý: mỗi bài trên web lab chạy trên DB mới từ exercise.sql nên không thấy
--   idx_customers_upper_name (Bài 2) hay idx_txns_acc_status_ts_amt (Bài 3).
-- - Khi chạy EXPLAIN QUERY PLAN cho SELECT txn_id, txn_ts FROM transactions WHERE status = 'pending' ORDER BY txn_ts,
--   SQLite chọn SCAN transactions USING COVERING INDEX idx_txns_pending_ts (quét riêng index nhỏ đã sắp theo txn_ts; vì txn_id là rowid nên không phải chạm bảng gốc).
-- ============================================================================
CREATE INDEX idx_txns_pending_ts
ON transactions (txn_ts)
WHERE status = 'pending';

CREATE UNIQUE INDEX idx_customers_email_uniq
ON customers (email)
WHERE email IS NOT NULL;

SELECT tbl_name, name
FROM sqlite_master
WHERE type = 'index'
  AND name NOT LIKE 'sqlite_autoindex_%'
ORDER BY tbl_name, name;

-- ============================================================================
-- Bài 5. Kết quả mong đợi: 8 dòng
--   1  | An Nguyen      | current      | 2500000   | 2 | 3500000
--   2  | An Nguyen      | savings      | 15000000  | 1 | 15000000
--   3  | Binh Tran      | current      | 42000000  | 2 | 58000000
--   5  | Dung Pham      | current      | 120000000 | 1 | 120000000
--   6  | Hoa Do         | savings      | 8500000   | 1 | 8500000
--   7  | Minh Vu        | current      | 19000000  | 2 | 21000000
--   8  | Minh Vu        | term_deposit | 100000000 | 1 | 100000000
--   10 | Nguyễn Thị Mai | current      | 6000000   | 0 | 0
-- Thứ tự: account_id tăng dần.
-- Kiểm tra: tổng txn_count = 10 (12 giao dịch posted trừ txn 6 ở acc 4 và txn 14 ở acc 9 đã đóng).
-- Giải thích bẫy:
-- - Đặt t.status = 'posted' trong WHERE thay vì ON làm LEFT JOIN biến thành INNER JOIN
--   và làm rơi tài khoản 10 (chỉ còn 7 dòng).
-- - Dùng COUNT(*) thay vì COUNT(t.txn_id) sẽ đếm dòng nối NULL của tài khoản 10 thành 1 thay vì 0.
-- - Dùng SUM(t.amount) không bọc COALESCE sẽ trả NULL cho posted_volume của tài khoản 10 thay vì 0.
-- ============================================================================
CREATE VIEW v_posted_summary AS
SELECT a.account_id,
       c.customer_name,
       a.product,
       a.balance,
       COUNT(t.txn_id)         AS txn_count,
       COALESCE(SUM(t.amount), 0) AS posted_volume
FROM v_active_accounts AS a
JOIN customers AS c
  ON c.customer_id = a.customer_id
LEFT JOIN transactions AS t
  ON t.account_id = a.account_id
 AND t.status = 'posted'
GROUP BY a.account_id, c.customer_name, a.product, a.balance;

SELECT account_id, customer_name, product, balance, txn_count, posted_volume
FROM v_posted_summary
ORDER BY account_id;

-- ============================================================================
-- Bài 6. Kết quả mong đợi: 3 dòng
--   4 | 2026-02-28 | 0        | 0
--   7 | 2026-03-31 | 19000000 | 0
--   9 | 2026-03-15 | 0        | 0
-- Thứ tự: account_id tăng dần.
-- Giải thích:
-- - Trước khi tạo trigger, DELETE FROM v_active_accounts WHERE account_id = 7 báo lỗi:
--   cannot modify v_active_accounts because it is a view (mọi view trên SQLite đều read-only).
-- - Trigger INSTEAD OF DELETE chặn câu DELETE và đổi thành UPDATE đóng mềm trên bảng accounts.
-- - Tài khoản 7 vẫn nằm trong accounts (giữ lịch sử giao dịch và FK hợp lệ), nhưng
--   in_active_view = 0 vì closed_on không còn NULL.
-- - Trên production, ưu tiên UPDATE trực tiếp bảng accounts để tránh gây bất ngờ cho người đọc code.
-- ============================================================================
CREATE TRIGGER trg_v_active_accounts_close
INSTEAD OF DELETE ON v_active_accounts
BEGIN
  UPDATE accounts
  SET closed_on = '2026-03-31'
  WHERE account_id = OLD.account_id
    AND closed_on IS NULL;
END;

DELETE FROM v_active_accounts WHERE account_id = 7;

SELECT a.account_id,
       a.closed_on,
       a.balance,
       CASE WHEN v.account_id IS NOT NULL THEN 1 ELSE 0 END AS in_active_view
FROM accounts AS a
LEFT JOIN v_active_accounts AS v
  ON v.account_id = a.account_id
WHERE a.account_id IN (4, 7, 9)
ORDER BY a.account_id;
