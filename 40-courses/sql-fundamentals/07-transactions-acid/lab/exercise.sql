-- Lab 07: Transaction và ACID - BEGIN, COMMIT, ROLLBACK, SAVEPOINT, deferred foreign key, AUTOINCREMENT
--
-- Bối cảnh: Bạn là data engineer của một ngân hàng bán lẻ (dữ liệu giả lập, ẩn danh) và viết các
-- script sửa số dư, ghi sổ giao dịch. Mỗi nhóm thay đổi phải nằm trong transaction đúng chỗ.
-- Các bài dùng ba bảng customers, accounts và transactions (sổ cái). Tiền là số nguyên VND.
-- Hôm qua có sự cố: lệnh chuyển tiền TRF-0003 chỉ ghi được một nửa (xem Bài 6).
--
-- Cách làm: toàn bộ file này là script setup, chỉ gồm DDL và INSERT. Mỗi bài là một script ngắn
-- gồm nhiều lệnh (PRAGMA, BEGIN, UPDATE, INSERT, DELETE, SAVEPOINT, COMMIT, ROLLBACK ...) và PHẢI kết thúc
-- bằng một câu SELECT. Chỉ kết quả của SELECT cuối cùng được chấm. Mọi BEGIN phải được đóng bằng
-- COMMIT hoặc ROLLBACK trước SELECT cuối. Mỗi bài chạy trên một bản dữ liệu mới, độc lập với bài khác;
-- khi chạy local, hãy chạy lại file này trước mỗi bài (ví dụ: sqlite3 lab07.db < exercise.sql).
-- PRAGMA foreign_keys mặc định là OFF trên mỗi kết nối mới; bài nào cần foreign key sẽ ghi rõ.
-- Chạy được trên SQLite 3.49+ (Python 3.12 sqlite3) và sql.js trên web lab.

DROP TABLE IF EXISTS transactions;
DROP TABLE IF EXISTS accounts;
DROP TABLE IF EXISTS customers;

-- Bảng customers: mỗi dòng là một khách hàng của ngân hàng.
CREATE TABLE customers (
  customer_id INTEGER PRIMARY KEY,                                      -- mã khách hàng: 101 đến 106 (Bài 4 thêm 107)
  full_name   TEXT    NOT NULL,                                         -- họ tên giả lập
  segment     TEXT    NOT NULL CHECK (segment IN ('retail', 'premier')), -- phân khúc: 'retail' hoặc 'premier'
  city        TEXT    NOT NULL                                          -- thành phố đăng ký
);

-- Bảng accounts: mỗi dòng là một tài khoản của một khách hàng.
CREATE TABLE accounts (
  account_id  INTEGER PRIMARY KEY,                                                                -- mã tài khoản: 1 đến 9 (Bài 4 thêm 10)
  customer_id INTEGER NOT NULL REFERENCES customers (customer_id) DEFERRABLE INITIALLY DEFERRED, -- chủ tài khoản; foreign key DEFERRED: khi PRAGMA foreign_keys = ON thì chỉ kiểm tra lúc COMMIT
  product     TEXT    NOT NULL CHECK (product IN ('current', 'savings', 'term_deposit')),        -- loại tài khoản: 'current', 'savings' hoặc 'term_deposit'
  balance     INTEGER NOT NULL CONSTRAINT balance_non_negative CHECK (balance >= 0),             -- số dư (VND), không được âm; vi phạm báo 'CHECK constraint failed: balance_non_negative'
  opened_on   TEXT    NOT NULL                                                                   -- ngày mở tài khoản 'YYYY-MM-DD'
);

-- Bảng transactions: mỗi dòng là một bút toán trên một tài khoản; một lệnh chuyển tiền gồm hai dòng (hai chân).
CREATE TABLE transactions (
  txn_id       INTEGER PRIMARY KEY AUTOINCREMENT,                                                               -- mã bút toán do AUTOINCREMENT cấp; setup dùng 1 đến 10; theo dõi trong sqlite_sequence
  account_id   INTEGER NOT NULL REFERENCES accounts (account_id),                                               -- tài khoản được ghi sổ; foreign key IMMEDIATE (khi bật thì kiểm tra ngay từng lệnh)
  txn_ts       TEXT    NOT NULL,                                                                                -- thời điểm ghi sổ 'YYYY-MM-DD HH:MM:SS'
  txn_type     TEXT    NOT NULL CHECK (txn_type IN ('deposit', 'withdrawal', 'transfer_in', 'transfer_out', 'fee')), -- loại bút toán; chiều tiền nằm ở txn_type
  amount       INTEGER NOT NULL CHECK (amount > 0),                                                             -- số tiền (VND), luôn dương
  channel      TEXT    NOT NULL CHECK (channel IN ('branch', 'atm', 'mobile', 'internet')),                     -- kênh: 'branch', 'atm', 'mobile' hoặc 'internet'
  status       TEXT    NOT NULL CHECK (status IN ('posted', 'pending', 'reversed')),                            -- 'posted' đã hạch toán, 'pending' đang chờ, 'reversed' đã huỷ
  transfer_ref TEXT                                                                                             -- mã lệnh chuyển tiền 'TRF-....' nối chân transfer_out với chân transfer_in; NULL = không phải chuyển tiền
);

INSERT INTO customers (customer_id, full_name, segment, city) VALUES
  (101, 'Nguyễn Thị Lan', 'retail',  'Hà Nội'),
  (102, 'Trần Văn Minh',  'premier', 'TP HCM'),
  (103, 'Lê Thu Hà',      'retail',  'Đà Nẵng'),
  (104, 'Phạm Quốc Bảo',  'retail',  'Hà Nội'),
  (105, 'Hoàng Mai Anh',  'premier', 'Hải Phòng'),
  (106, 'Vũ Đức Long',    'retail',  'Cần Thơ');

-- Lưu ý dữ liệu: tài khoản 8 đang có 300000 là do sự cố TRF-0003 (lẽ ra là 0); tài khoản 9 chỉ có 5000.
INSERT INTO accounts (account_id, customer_id, product, balance, opened_on) VALUES
  (1, 101, 'current',       2500000, '2025-03-10'),
  (2, 101, 'savings',      10000000, '2025-03-10'),
  (3, 102, 'current',        800000, '2025-05-02'),
  (4, 103, 'current',        150000, '2025-07-21'),
  (5, 104, 'current',       4200000, '2025-09-14'),
  (6, 105, 'term_deposit', 50000000, '2025-11-30'),
  (7, 105, 'current',         60000, '2026-01-08'),
  (8, 106, 'current',        300000, '2026-02-17'),
  (9, 104, 'current',          5000, '2026-06-05');

INSERT INTO transactions (txn_id, account_id, txn_ts, txn_type, amount, channel, status, transfer_ref) VALUES
  ( 1, 1, '2026-11-02 08:30:00', 'deposit',      3000000, 'branch',   'posted',   NULL),
  ( 2, 3, '2026-11-03 12:10:00', 'withdrawal',    500000, 'atm',      'posted',   NULL),
  ( 3, 1, '2026-11-05 09:00:00', 'transfer_out',  500000, 'mobile',   'posted',   'TRF-0001'),
  ( 4, 3, '2026-11-05 09:00:00', 'transfer_in',   500000, 'mobile',   'posted',   'TRF-0001'),
  ( 5, 5, '2026-11-08 14:20:00', 'fee',            11000, 'branch',   'posted',   NULL),
  ( 6, 5, '2026-11-10 19:45:00', 'transfer_out',  200000, 'internet', 'posted',   'TRF-0002'),
  ( 7, 7, '2026-11-10 19:45:00', 'transfer_in',   200000, 'internet', 'posted',   'TRF-0002'),
  ( 8, 4, '2026-11-12 07:55:00', 'withdrawal',    100000, 'atm',      'reversed', NULL),
  ( 9, 2, '2026-11-15 10:00:00', 'deposit',      1000000, 'branch',   'pending',  NULL),
  (10, 8, '2026-11-18 16:40:00', 'transfer_in',   300000, 'internet', 'posted',   'TRF-0003');

-- ============================================================================
-- Bài 1 (COMMIT và ROLLBACK):
-- Tình huống: Giao dịch viên nộp 200000 VND tiền mặt vào tài khoản 3 (phải lưu lại), sau đó thử áp phí quản lý 11000 VND cho các tài khoản current nhưng phí chưa được duyệt nên phải huỷ.
-- Bảng: accounts, transactions
-- Cột kết quả (đúng thứ tự):
--   - account_id
--   - balance: số dư sau khi đã chạy xong cả hai transaction
-- Điều kiện: chỉ các tài khoản có product = 'current'.
-- Sắp xếp: account_id tăng dần.
-- Lưu ý: chạy đúng thứ tự trước SELECT cuối:
--   1) Transaction thứ nhất: BEGIN; cộng 200000 vào balance của tài khoản 3; ghi một bút toán (account_id 3, txn_ts '2026-11-20 08:05:00', txn_type 'deposit', amount 200000, channel 'branch', status 'posted', transfer_ref NULL, không ghi txn_id); COMMIT;
--   2) Transaction thứ hai: BEGIN; trừ 11000 khỏi balance của mọi tài khoản current có balance >= 11000; ROLLBACK;
--   3) SELECT kết quả.

-- ============================================================================
-- Bài 2 (chuyển tiền atomic):
-- Tình huống: Khách 101 chuyển 500000 VND từ tài khoản 1 sang tài khoản 4 qua mobile; hai chân của lệnh phải cùng thành công hoặc cùng không xảy ra.
-- Bảng: accounts, transactions
-- Cột kết quả (đúng thứ tự):
--   - account_id
--   - balance: số dư sau chuyển tiền
--   - txn_type: loại bút toán của lệnh TRF-0004 trên tài khoản đó
--   - amount: số tiền của bút toán đó
--   - total_balance: SUM(balance) của toàn bộ bảng accounts (bất biến: chuyển tiền nội bộ không làm đổi tổng)
-- Điều kiện: một dòng cho mỗi bút toán có transfer_ref = 'TRF-0004' (nối accounts với transactions theo account_id).
-- Sắp xếp: account_id tăng dần.
-- Lưu ý: trong MỘT transaction BEGIN ... COMMIT:
--   1) trừ 500000 ở tài khoản 1 và cộng 500000 ở tài khoản 4;
--   2) ghi hai bút toán, không ghi txn_id: tài khoản 1 'transfer_out' và tài khoản 4 'transfer_in', cả hai có txn_ts '2026-11-20 09:15:00', amount 500000, channel 'mobile', status 'posted', transfer_ref 'TRF-0004';
--   3) COMMIT; rồi SELECT.

-- ============================================================================
-- Bài 3 (SAVEPOINT và ROLLBACK TO):
-- Tình huống: Job cuối tháng cộng lãi 120000 VND vào tài khoản tiết kiệm 2, rồi thu phí SMS 11000 VND; lần thu phí đầu áp nhầm cho cả khách premier, nên chỉ huỷ phần thu phí, giữ phần cộng lãi, rồi thu lại cho đúng đối tượng.
-- Bảng: accounts, customers
-- Cột kết quả (đúng thứ tự):
--   - account_id
--   - balance: số dư sau khi transaction đã commit
-- Điều kiện: tất cả tài khoản.
-- Sắp xếp: account_id tăng dần.
-- Lưu ý: chạy trong MỘT transaction, đúng thứ tự:
--   1) BEGIN; cộng 120000 vào balance của tài khoản 2;
--   2) SAVEPOINT before_fees; trừ 11000 ở mọi tài khoản current có balance >= 11000 (đây là lần chạy nhầm, gồm cả premier);
--   3) ROLLBACK TO before_fees; rồi trừ 11000 chỉ ở các tài khoản current có balance >= 11000 VÀ chủ tài khoản có segment = 'retail';
--   4) RELEASE before_fees; COMMIT; rồi SELECT.
--   Tài khoản có balance < 11000 không bị thu phí. Nếu quên điều kiện balance >= 11000, lệnh UPDATE sẽ lỗi 'CHECK constraint failed: balance_non_negative'.

-- ============================================================================
-- Bài 4 (deferred foreign key):
-- Tình huống: Hệ thống onboarding nhận message "mở tài khoản" trước message "tạo khách hàng", nên script ghi tài khoản trước, khách hàng sau, trong cùng một transaction khi foreign key đang bật.
-- Bảng: customers, accounts, transactions
-- Cột kết quả (đúng thứ tự):
--   - account_id
--   - full_name: họ tên chủ tài khoản (từ customers)
--   - balance
--   - ledger_rows: số bút toán của tài khoản này trong transactions
--   - orphan_accounts: số tài khoản trong TOÀN bảng accounts có customer_id không tồn tại trong customers (phải bằng 0)
-- Điều kiện: chỉ tài khoản 10.
-- Sắp xếp: không cần (kết quả 1 dòng).
-- Lưu ý: chạy đúng thứ tự:
--   1) PRAGMA foreign_keys = ON; (lệnh đầu tiên, nằm ngoài transaction)
--   2) BEGIN;
--   3) ghi tài khoản 10: customer_id 107, product 'current', balance 1000000, opened_on '2026-11-21';
--   4) ghi bút toán mở tài khoản, không ghi txn_id: account_id 10, txn_ts '2026-11-21 09:30:00', txn_type 'deposit', amount 1000000, channel 'branch', status 'posted', transfer_ref NULL;
--   5) ghi khách hàng 107: full_name 'Đặng Hải Yến', segment 'retail', city 'Huế';
--   6) COMMIT; rồi SELECT.

-- ============================================================================
-- Bài 5 (id AUTOINCREMENT sau ROLLBACK):
-- Tình huống: ATM ghi lệnh rút tiền pending cho tài khoản 3; lần đầu bị timeout nên ROLLBACK, lần thử lại thành công; trên môi trường UAT, QA xoá dòng thử đó rồi ghi một lệnh rút mới. Bạn cần biết txn_id thực sự được cấp.
-- Bảng: transactions, sqlite_sequence
-- Cột kết quả (đúng thứ tự):
--   - txn_id
--   - txn_ts
--   - amount
--   - status
--   - seq_value: cột seq của dòng name = 'transactions' trong sqlite_sequence (cùng một giá trị ở mọi dòng)
-- Điều kiện: các bút toán có txn_id >= 10.
-- Sắp xếp: txn_id tăng dần.
-- Lưu ý: không ghi txn_id trong INSERT (để AUTOINCREMENT cấp). Mọi bút toán mới có account_id 3, txn_type 'withdrawal', channel 'atm', status 'pending', transfer_ref NULL. Chạy đúng thứ tự:
--   1) BEGIN; ghi bút toán txn_ts '2026-11-22 10:00:00', amount 300000; ROLLBACK;
--   2) không có BEGIN (autocommit): ghi bút toán txn_ts '2026-11-22 10:00:30', amount 300000;
--   3) xoá bút toán có txn_ts '2026-11-22 10:00:30';
--   4) ghi bút toán txn_ts '2026-11-22 10:05:00', amount 200000;
--   5) SELECT. Hãy dự đoán các txn_id trước khi chạy.

-- ============================================================================
-- Bài 6 (debug sự cố chuyển tiền nửa vời và kiểm tra bất biến):
-- Tình huống: Hôm qua script Python dưới đây chuyển 300000 VND từ tài khoản 4 sang tài khoản 8 (TRF-0003); lệnh trừ tiền vi phạm CHECK vì tài khoản 4 chỉ có 150000, nhưng khối finally vẫn commit, nên tài khoản 8 được cộng 300000 và chỉ chân transfer_in được ghi sổ. Hãy sửa dữ liệu trong một transaction rồi chạy kiểm tra.
-- Bảng: accounts, transactions
-- Cột kết quả (đúng thứ tự):
--   - acc4_balance: balance của tài khoản 4
--   - acc8_balance: balance của tài khoản 8
--   - trf0003_status: status của bút toán có transfer_ref = 'TRF-0003'
--   - unpaired_refs: số transfer_ref bị lệch chân, phải bằng 0. Cách đếm:
--     chỉ xét các bút toán có status = 'posted' và transfer_ref khác NULL;
--     một transfer_ref không còn bút toán posted nào thì không được tính;
--     đếm các transfer_ref có số bút toán posted khác 2.
-- Điều kiện: một dòng duy nhất; mỗi cột là một scalar subquery.
-- Sắp xếp: không cần (kết quả 1 dòng).
-- Lưu ý: trong MỘT transaction BEGIN ... COMMIT: trừ lại 300000 ở tài khoản 8 và đổi status của bút toán TRF-0003 thành 'reversed'; rồi SELECT.
--   Với unpaired_refs: lọc WHERE transfer_ref IS NOT NULL AND status = 'posted' TRƯỚC, rồi GROUP BY transfer_ref HAVING COUNT(*) <> 2, rồi đếm số nhóm còn lại.
--   Không chạy lại lệnh chuyển tiền: tài khoản 4 vẫn không đủ tiền. Hệ thống thật thường ghi một bút toán đảo (compensating entry) thay vì sửa status; lab sửa status cho gọn.
-- Câu query nháp:
--
--   con = sqlite3.connect("bank.db")   # Python, chế độ mặc định (legacy)
--   try:
--       con.execute("UPDATE accounts SET balance = balance + 300000 WHERE account_id = 8")
--       con.execute("INSERT INTO transactions (account_id, txn_ts, txn_type, amount, channel, status, transfer_ref) "
--                   "VALUES (8, '2026-11-18 16:40:00', 'transfer_in', 300000, 'internet', 'posted', 'TRF-0003')")
--       con.execute("UPDATE accounts SET balance = balance - 300000 WHERE account_id = 4")   # IntegrityError
--       con.execute("INSERT INTO transactions (account_id, txn_ts, txn_type, amount, channel, status, transfer_ref) "
--                   "VALUES (4, '2026-11-18 16:40:00', 'transfer_out', 300000, 'internet', 'posted', 'TRF-0003')")
--   except sqlite3.Error as e:
--       print("transfer failed:", e)
--   finally:
--       con.commit()
