-- Lab 07: Lời giải chi tiết. Mỗi khối chạy trên một bản dữ liệu mới vừa nạp từ exercise.sql.
-- Mỗi khối kết thúc bằng một SELECT; không khối nào để transaction còn mở trước SELECT đó.
-- Số dư ban đầu: 1=2500000, 2=10000000, 3=800000, 4=150000, 5=4200000, 6=50000000,
-- 7=60000, 8=300000, 9=5000 (tổng 68015000). sqlite_sequence ban đầu: transactions | 10.

-- ============================================================================
-- Bài 1. Kết quả mong đợi: 7 dòng theo đúng thứ tự:
--   1 | 2500000
--   3 | 1000000
--   4 | 150000
--   5 | 4200000
--   7 | 60000
--   8 | 300000
--   9 | 5000
-- Giải thích:
-- - Transaction thứ nhất đã COMMIT nên tài khoản 3 giữ 800000 + 200000 = 1000000.
-- - Transaction thứ hai bị ROLLBACK nên không tài khoản nào bị trừ 11000.
-- - Bẫy: bỏ điều kiện balance >= 11000 thì UPDATE lỗi 'CHECK constraint failed: balance_non_negative'
--   ở tài khoản 9 (5000). Lệnh bị huỷ trọn vẹn (ABORT), transaction vẫn mở; vẫn phải ROLLBACK.
-- ============================================================================
BEGIN;
UPDATE accounts SET balance = balance + 200000 WHERE account_id = 3;
INSERT INTO transactions (account_id, txn_ts, txn_type, amount, channel, status, transfer_ref)
VALUES (3, '2026-11-20 08:05:00', 'deposit', 200000, 'branch', 'posted', NULL);
COMMIT;

BEGIN;
UPDATE accounts
SET balance = balance - 11000
WHERE product = 'current' AND balance >= 11000;
ROLLBACK;

SELECT account_id, balance
FROM accounts
WHERE product = 'current'
ORDER BY account_id;

-- ============================================================================
-- Bài 2. Kết quả mong đợi: 2 dòng theo đúng thứ tự:
--   1 | 2000000 | transfer_out | 500000 | 68015000
--   4 | 650000  | transfer_in  | 500000 | 68015000
-- Giải thích:
-- - Bốn lệnh (hai UPDATE, hai chân bút toán) nằm trong một transaction: hoặc cùng có hiệu lực,
--   hoặc cùng không. txn_id của hai chân là 11 và 12 nhưng không được chấm.
-- - total_balance là phép kiểm tra bất biến: chuyển tiền nội bộ giữ nguyên tổng 68015000.
--   Nếu chỉ chạy một trong hai UPDATE, tổng lệch 500000 và lỗi lộ ra ngay.
-- ============================================================================
BEGIN;
UPDATE accounts SET balance = balance - 500000 WHERE account_id = 1;
UPDATE accounts SET balance = balance + 500000 WHERE account_id = 4;
INSERT INTO transactions (account_id, txn_ts, txn_type, amount, channel, status, transfer_ref) VALUES
  (1, '2026-11-20 09:15:00', 'transfer_out', 500000, 'mobile', 'posted', 'TRF-0004'),
  (4, '2026-11-20 09:15:00', 'transfer_in',  500000, 'mobile', 'posted', 'TRF-0004');
COMMIT;

SELECT a.account_id,
       a.balance,
       t.txn_type,
       t.amount,
       (SELECT SUM(balance) FROM accounts) AS total_balance
FROM accounts AS a
JOIN transactions AS t ON t.account_id = a.account_id
WHERE t.transfer_ref = 'TRF-0004'
ORDER BY a.account_id;

-- ============================================================================
-- Bài 3. Kết quả mong đợi: 9 dòng theo đúng thứ tự:
--   1 | 2489000
--   2 | 10120000
--   3 | 800000
--   4 | 139000
--   5 | 4189000
--   6 | 50000000
--   7 | 60000
--   8 | 289000
--   9 | 5000
-- Giải thích:
-- - Lãi của tài khoản 2 được chạy TRƯỚC savepoint nên ROLLBACK TO before_fees không đụng tới nó.
-- - ROLLBACK TO huỷ lần thu phí nhầm (đã trừ cả tài khoản premier 3 và 7), giữ savepoint và
--   transaction; lần thu phí đúng chỉ trừ tài khoản current của khách retail (101, 103, 104, 106)
--   có balance >= 11000: tài khoản 1, 4, 5, 8. Tài khoản 9 (5000) không bị thu.
-- - RELEASE before_fees nằm trong BEGIN nên chưa ghi gì xuống đĩa; COMMIT mới lưu.
-- - Bẫy 1: dùng ROLLBACK thay vì ROLLBACK TO before_fees sẽ huỷ luôn cả phần cộng lãi
--   và đóng transaction, nên COMMIT sau đó lỗi 'cannot commit - no transaction is active'.
-- - Bẫy 2: thiếu balance >= 11000 thì UPDATE lỗi CHECK ở tài khoản 9.
-- ============================================================================
BEGIN;
UPDATE accounts SET balance = balance + 120000 WHERE account_id = 2;

SAVEPOINT before_fees;
UPDATE accounts
SET balance = balance - 11000
WHERE product = 'current' AND balance >= 11000;

ROLLBACK TO before_fees;
UPDATE accounts
SET balance = balance - 11000
WHERE product = 'current'
  AND balance >= 11000
  AND customer_id IN (SELECT customer_id FROM customers WHERE segment = 'retail');
RELEASE before_fees;
COMMIT;

SELECT account_id, balance
FROM accounts
ORDER BY account_id;

-- ============================================================================
-- Bài 4. Kết quả mong đợi: 1 dòng:
--   10 | Đặng Hải Yến | 1000000 | 1 | 0
-- Giải thích:
-- - accounts.customer_id được khai báo DEFERRABLE INITIALLY DEFERRED, nên INSERT tài khoản 10
--   (khách 107 chưa tồn tại) không lỗi; SQLite chỉ kiểm tra lúc COMMIT, khi khách 107 đã có.
-- - Bút toán mở tài khoản tham chiếu accounts bằng foreign key IMMEDIATE; nó chạy được vì
--   tài khoản 10 đã được ghi ở lệnh trước.
-- - Bẫy 1: không có BEGIN (autocommit) thì deferred hoạt động như immediate, INSERT tài khoản
--   lỗi 'FOREIGN KEY constraint failed'.
-- - Bẫy 2: đặt PRAGMA foreign_keys = ON sau BEGIN thì không có tác dụng (không báo lỗi),
--   foreign key không được kiểm tra chút nào.
-- - Nếu thiếu khách 107 lúc COMMIT, COMMIT lỗi 'FOREIGN KEY constraint failed' và transaction
--   vẫn mở: phải thêm khách hoặc ROLLBACK.
-- ============================================================================
PRAGMA foreign_keys = ON;
BEGIN;
INSERT INTO accounts (account_id, customer_id, product, balance, opened_on)
VALUES (10, 107, 'current', 1000000, '2026-11-21');
INSERT INTO transactions (account_id, txn_ts, txn_type, amount, channel, status, transfer_ref)
VALUES (10, '2026-11-21 09:30:00', 'deposit', 1000000, 'branch', 'posted', NULL);
INSERT INTO customers (customer_id, full_name, segment, city)
VALUES (107, 'Đặng Hải Yến', 'retail', 'Huế');
COMMIT;

SELECT a.account_id,
       c.full_name,
       a.balance,
       (SELECT COUNT(*) FROM transactions AS t WHERE t.account_id = a.account_id) AS ledger_rows,
       (SELECT COUNT(*)
        FROM accounts AS x
        LEFT JOIN customers AS y ON y.customer_id = x.customer_id
        WHERE y.customer_id IS NULL) AS orphan_accounts
FROM accounts AS a
JOIN customers AS c ON c.customer_id = a.customer_id
WHERE a.account_id = 10;

-- ============================================================================
-- Bài 5. Kết quả mong đợi: 2 dòng theo đúng thứ tự:
--   10 | 2026-11-18 16:40:00 | 300000 | posted  | 12
--   12 | 2026-11-22 10:05:00 | 200000 | pending | 12
-- Giải thích từng bước (seq là giá trị trong sqlite_sequence):
--   1) BEGIN; INSERT nhận id 11 (seq 11 trong transaction); ROLLBACK đưa seq về 10.
--      Tài liệu Autoincrement: rowid bị rollback bị bỏ qua và có thể được cấp lại.
--   2) INSERT autocommit nhận lại id 11; seq = 11 và đã commit.
--   3) DELETE dòng 11: seq vẫn là 11 vì id 11 đã từng tồn tại trong một transaction đã commit.
--   4) INSERT nhận id 12; seq = 12.
-- - Bẫy: đoán dòng cuối là 13 (nghĩ rằng id bị rollback cũng "cháy" như sequence PostgreSQL),
--   hoặc đoán 11 (nghĩ rằng AUTOINCREMENT dùng lại id đã xoá như bảng không có AUTOINCREMENT).
-- ============================================================================
BEGIN;
INSERT INTO transactions (account_id, txn_ts, txn_type, amount, channel, status, transfer_ref)
VALUES (3, '2026-11-22 10:00:00', 'withdrawal', 300000, 'atm', 'pending', NULL);
ROLLBACK;

INSERT INTO transactions (account_id, txn_ts, txn_type, amount, channel, status, transfer_ref)
VALUES (3, '2026-11-22 10:00:30', 'withdrawal', 300000, 'atm', 'pending', NULL);

DELETE FROM transactions WHERE txn_ts = '2026-11-22 10:00:30';

INSERT INTO transactions (account_id, txn_ts, txn_type, amount, channel, status, transfer_ref)
VALUES (3, '2026-11-22 10:05:00', 'withdrawal', 200000, 'atm', 'pending', NULL);

SELECT txn_id,
       txn_ts,
       amount,
       status,
       (SELECT seq FROM sqlite_sequence WHERE name = 'transactions') AS seq_value
FROM transactions
WHERE txn_id >= 10
ORDER BY txn_id;

-- ============================================================================
-- Bài 6. Kết quả mong đợi: 1 dòng:
--   150000 | 0 | reversed | 0
-- Giải thích nguyên nhân sự cố:
-- - Ở chế độ legacy, module Python ngầm mở transaction trước UPDATE đầu tiên. Lệnh trừ tiền lỗi
--   CHECK chỉ huỷ chính nó (ABORT); lệnh cộng tiền và chân transfer_in vẫn nằm trong transaction,
--   chân transfer_out không bao giờ chạy, và finally: con.commit() lưu nửa giao dịch đó.
-- - Cách sửa script: gọi con.rollback() trong except (hoặc bọc cả bốn lệnh trong with con:),
--   và chỉ commit khi mọi lệnh thành công.
-- Phát hiện trước khi sửa (truy vấn kiểm tra, không chấm):
--   SELECT transfer_ref, COUNT(*) FROM transactions
--   WHERE transfer_ref IS NOT NULL AND status = 'posted'
--   GROUP BY transfer_ref HAVING COUNT(*) <> 2;      -- trả về TRF-0003 | 1
-- Sau khi sửa, TRF-0003 không còn bút toán posted nào nên bị WHERE loại trước khi GROUP BY,
-- và unpaired_refs = 0. Đề bài quy định rõ một transfer_ref không còn bút toán posted thì không
-- được tính; nếu đếm theo mọi dòng với SUM(status = 'posted') <> 2 thì TRF-0003 (0 posted) bị
-- tính và kết quả là 1, sai với định nghĩa của cột.
-- Bẫy:
-- - Chạy hai UPDATE sửa dữ liệu ở chế độ autocommit: nếu lệnh thứ hai lỗi hoặc bị quên,
--   lại tạo ra một trạng thái nửa vời mới; vì vậy sửa trong một transaction.
-- - Chỉ trừ số dư mà quên đổi status thì unpaired_refs vẫn bằng 1.
-- - Chạy lại lệnh chuyển tiền thì UPDATE tài khoản 4 lỗi CHECK (150000 < 300000).
-- ============================================================================
BEGIN;
UPDATE accounts SET balance = balance - 300000 WHERE account_id = 8;
UPDATE transactions
SET status = 'reversed'
WHERE transfer_ref = 'TRF-0003' AND txn_type = 'transfer_in' AND status = 'posted';
COMMIT;

SELECT (SELECT balance FROM accounts WHERE account_id = 4) AS acc4_balance,
       (SELECT balance FROM accounts WHERE account_id = 8) AS acc8_balance,
       (SELECT status FROM transactions WHERE transfer_ref = 'TRF-0003') AS trf0003_status,
       (SELECT COUNT(*)
        FROM (SELECT transfer_ref
              FROM transactions
              WHERE transfer_ref IS NOT NULL AND status = 'posted'
              GROUP BY transfer_ref
              HAVING COUNT(*) <> 2) AS refs) AS unpaired_refs;
