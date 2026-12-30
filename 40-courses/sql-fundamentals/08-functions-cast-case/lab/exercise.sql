-- Lab 08: Hàm scalar, CAST và CASE
--
-- Bối cảnh: Bạn là data engineer ở bộ phận vận hành của một ngân hàng bán lẻ, đang soát số liệu
-- quý 1/2026 trước khi lên báo cáo. accounts là tài khoản, transactions là giao dịch đã chuẩn hoá,
-- raw_transfers là file chuyển khoản thô của một đối tác (cột ngày ghi lẫn hai định dạng, có dòng
-- thiếu số tiền). Ngày chốt số liệu là 2026-03-31. Dữ liệu giả lập, không phải dữ liệu thật.
--
-- Chạy trên web lab, hoặc trên máy:
--   sqlite3 lab08.db < exercise.sql   rồi mở: sqlite3 lab08.db
-- Lab dùng hàm của SQLite (julianday, strftime). Không dùng 'now' hay ngày hiện tại.

DROP TABLE IF EXISTS raw_transfers;
DROP TABLE IF EXISTS transactions;
DROP TABLE IF EXISTS accounts;

-- Bảng accounts: mỗi dòng là một tài khoản của khách hàng.
CREATE TABLE accounts (
  account_id    INTEGER PRIMARY KEY,  -- mã tài khoản
  customer_name TEXT NOT NULL,        -- tên khách hàng (tên giả)
  product       TEXT NOT NULL,        -- sản phẩm: 'current' (thanh toán), 'savings' (tiết kiệm), 'term_deposit' (tiền gửi có kỳ hạn)
  opened_on     TEXT NOT NULL,        -- ngày mở, dạng 'YYYY-MM-DD'
  closed_on     TEXT                  -- ngày đóng, dạng 'YYYY-MM-DD'; NULL = tài khoản vẫn đang mở
);

INSERT INTO accounts (account_id, customer_name, product, opened_on, closed_on) VALUES
  (1001, 'Nguyễn Văn An',  'current',      '2025-11-15', NULL),
  (1002, 'Trần Thị Bình',  'savings',      '2026-01-31', NULL),
  (1003, 'Lê Văn Cường',   'term_deposit', '2025-12-01', '2026-03-01'),
  (1004, 'Phạm Thị Dung',  'current',      '2026-02-10', '2026-03-20'),
  (1005, 'Hoàng Văn Em',   'savings',      '2026-03-05', NULL),
  (1006, 'Đỗ Thị Hoa',     'current',      '2024-02-29', NULL);

-- Bảng transactions: mỗi dòng là một giao dịch đã chuẩn hoá trên một tài khoản.
CREATE TABLE transactions (
  txn_id     INTEGER PRIMARY KEY,                     -- mã giao dịch
  account_id INTEGER NOT NULL REFERENCES accounts,    -- tài khoản phát sinh giao dịch
  txn_ts     TEXT NOT NULL,                           -- thời điểm giao dịch, dạng 'YYYY-MM-DD HH:MM:SS'
  txn_type   TEXT NOT NULL,                           -- loại: 'deposit' (nộp tiền), 'withdrawal' (rút), 'transfer_out' (chuyển đi), 'fee' (thu phí)
  amount     INTEGER NOT NULL CHECK (amount > 0),     -- số tiền, VND, luôn dương
  channel    TEXT,                                    -- kênh: 'branch', 'atm', 'mobile', 'internet'; NULL = giao dịch do hệ thống tạo (thu phí)
  status     TEXT NOT NULL                            -- trạng thái: 'posted' (đã ghi sổ), 'pending' (chờ xử lý), 'reversed' (đã huỷ)
);

INSERT INTO transactions (txn_id, account_id, txn_ts, txn_type, amount, channel, status) VALUES
  ( 1, 1001, '2026-01-05 09:15:00', 'deposit',       5000000, 'branch',   'posted'),
  ( 2, 1001, '2026-01-20 14:02:11', 'withdrawal',    1200000, 'atm',      'posted'),
  ( 3, 1001, '2026-01-31 23:59:59', 'fee',             22000, NULL,       'posted'),
  ( 4, 1002, '2026-02-01 08:00:00', 'deposit',      20000000, 'mobile',   'posted'),
  ( 5, 1002, '2026-02-14 19:30:45', 'transfer_out',  7500000, 'mobile',   'posted'),
  ( 6, 1002, '2026-02-28 23:10:00', 'fee',             22000, NULL,       'posted'),
  ( 7, 1003, '2026-02-03 10:20:00', 'deposit',       3000000, 'branch',   'posted'),
  ( 8, 1003, '2026-03-01 00:00:00', 'withdrawal',    3000000, 'branch',   'posted'),
  ( 9, 1004, '2026-03-02 11:11:11', 'withdrawal',     500000, 'atm',      'posted'),
  (10, 1004, '2026-03-10 16:45:00', 'fee',             11000, NULL,       'posted'),
  (11, 1005, '2026-03-05 09:00:00', 'deposit',      45000000, 'internet', 'posted'),
  (12, 1005, '2026-03-15 13:30:00', 'transfer_out', 12000000, 'internet', 'pending'),
  (13, 1005, '2026-03-31 18:20:00', 'fee',             22000, NULL,       'posted'),
  (14, 1006, '2026-01-10 07:45:00', 'deposit',       8000000, 'mobile',   'posted'),
  (15, 1006, '2026-03-20 20:05:00', 'withdrawal',    2000000, 'mobile',   'reversed'),
  (16, 1006, '2026-03-31 23:59:59', 'fee',             11000, NULL,       'posted');

-- Bảng raw_transfers: mỗi dòng là một dòng thô trong file chuyển khoản của đối tác, chưa làm sạch.
CREATE TABLE raw_transfers (
  row_id     INTEGER PRIMARY KEY,  -- số thứ tự dòng trong file
  account_id INTEGER NOT NULL,     -- tài khoản nhận
  txn_date   TEXT,                 -- ngày giao dịch dạng TEXT, lẫn 'YYYY-MM-DD' và 'DD/MM/YYYY' (ngày/tháng/năm theo đặc tả đối tác); có dòng sai định dạng
  amount     INTEGER               -- số tiền, VND; NULL = file đối tác bỏ trống số tiền
);

INSERT INTO raw_transfers (row_id, account_id, txn_date, amount) VALUES
  ( 1, 1001, '2026-03-05',  1500000),
  ( 2, 1002, '05/03/2026',   250000),
  ( 3, 1003, '2026-02-27', 75000000),
  ( 4, 1004, '28/02/2026',   980000),
  ( 5, 1005, '2026-03-31',     NULL),
  ( 6, 1006, '15/03/2026', 50000000),
  ( 7, 1001, '2026-04-01',  1000000),
  ( 8, 1002, '01/04/2026',   999999),
  ( 9, 1003, '2026-3-7',     300000),
  (10, 1004, '31/03/2026',     NULL),
  (11, 1005, '12/03/2026', 12000000);

-- Bài 1 (Dự đoán: chia số nguyên và CAST):
-- Tình huống: Trước khi viết báo cáo tỷ lệ, bạn kiểm tra SQLite xử lý phép chia và CAST ra sao. Ghi dự đoán từng cột ra giấy, rồi mới chạy.
-- Bảng: không dùng bảng nào (chỉ SELECT các biểu thức hằng, không có FROM)
-- Cột kết quả (đúng thứ tự):
--   - int_div = 7 / 2
--   - real_div = 7 / 2.0
--   - neg_div = -7 / 2
--   - cast_prefix = CAST('123abc' AS INTEGER)
--   - cast_text = CAST('abc' AS INTEGER)
--   - cast_comma = CAST('1,500,000' AS INTEGER)
-- Điều kiện: không có. Kết quả có đúng 1 dòng.
-- Lưu ý: Sau khi chạy, tự trả lời: cột nào sẽ làm một báo cáo phần trăm hoặc tổng tiền sai mà không báo lỗi?


-- Bài 2 (Gom theo tháng bằng strftime):
-- Tình huống: Báo cáo vận hành cần số giao dịch đã ghi sổ và tổng giá trị của chúng theo từng tháng.
-- Bảng: transactions
-- Cột kết quả (đúng thứ tự):
--   - txn_month = tháng của txn_ts, dạng 'YYYY-MM' (ví dụ '2026-01')
--   - posted_count = số giao dịch trong tháng
--   - posted_volume = SUM(amount) của các giao dịch đó (VND, cộng mọi loại giao dịch)
-- Điều kiện: chỉ giao dịch có status = 'posted'.
-- Sắp xếp: txn_month tăng dần.
-- Lưu ý: Giao dịch lúc '2026-01-31 23:59:59' thuộc tháng 1. Không lọc bằng BETWEEN trên chuỗi ngày.


-- Bài 3 (Số ngày giữa hai ngày và modifier):
-- Tình huống: Tính mỗi tài khoản đã mở bao nhiêu ngày tính đến ngày chốt 2026-03-31 (hoặc đến ngày đóng nếu đã đóng), và ngày cuối của tháng mở tài khoản (ngày chốt sao kê đầu tiên).
-- Bảng: accounts
-- Cột kết quả (đúng thứ tự):
--   - account_id
--   - opened_on
--   - end_date = closed_on nếu tài khoản đã đóng, ngược lại là '2026-03-31'
--   - days_open = số ngày từ opened_on đến end_date, kiểu INTEGER (ví dụ mở '2026-03-01', end_date '2026-03-31' thì days_open = 30)
--   - opening_month_end = ngày cuối cùng của tháng chứa opened_on, dạng 'YYYY-MM-DD'
-- Điều kiện: tất cả tài khoản.
-- Sắp xếp: account_id tăng dần.
-- Lưu ý: closed_on NULL nghĩa là tài khoản còn mở. Chú ý tài khoản mở ngày 31 và ngày 29/02.


-- Bài 4 (Chuẩn hoá cột ngày lẫn định dạng bằng CASE và substr):
-- Tình huống: File đối tác ghi txn_date lúc theo 'YYYY-MM-DD', lúc theo 'DD/MM/YYYY'. Lấy mọi dòng phát sinh trong tháng 3/2026.
-- Bảng: raw_transfers
-- Cột kết quả (đúng thứ tự):
--   - row_id
--   - txn_date = chuỗi gốc, giữ nguyên
--   - clean_date = ngày đã chuẩn hoá về 'YYYY-MM-DD', theo quy tắc:
--     - nếu txn_date có dạng 'YYYY-MM-DD' (10 ký tự, gạch ngang ở vị trí 5 và 8): date(txn_date)
--     - nếu txn_date có dạng 'DD/MM/YYYY' (10 ký tự, gạch chéo ở vị trí 3 và 6): ghép năm, tháng, ngày bằng substr và || rồi bọc date(...)
--     - mọi dạng khác: NULL
-- Điều kiện: clean_date nằm trong tháng 3/2026 (từ '2026-03-01' đến '2026-03-31', gồm cả hai đầu).
-- Sắp xếp: clean_date tăng dần; cùng clean_date thì row_id tăng dần.
-- Lưu ý: Lọc thẳng txn_date >= '2026-03-01' hoặc date(txn_date) sẽ thiếu dòng. Có thể đặt CASE trong một subquery ở FROM rồi lọc theo clean_date ở query ngoài.


-- Bài 5 (Phân loại bằng CASE khi amount có thể NULL):
-- Tình huống: Phân loại các dòng chuyển khoản thô theo số tiền cho báo cáo rủi ro; dòng thiếu số tiền phải được tách riêng, không được lẫn vào nhóm nào.
-- Bảng: raw_transfers
-- Cột kết quả (đúng thứ tự):
--   - size_band = 'unknown' nếu amount là NULL; 'small' nếu amount < 1000000; 'medium' nếu 1000000 <= amount < 50000000; 'large' nếu amount >= 50000000
--   - txn_count = số dòng trong nhóm
--   - total_amount = SUM(amount) của nhóm (nhóm 'unknown' ra NULL)
-- Điều kiện: tất cả dòng của raw_transfers, kể cả dòng có ngày sai định dạng.
-- Sắp xếp: size_band tăng dần theo bảng chữ cái.


-- Bài 6 (Tỷ lệ phần trăm an toàn với NULLIF):
-- Tình huống: Với mỗi tài khoản, phí đã thu bằng bao nhiêu phần trăm so với số tiền khách đã nộp vào, chỉ tính giao dịch đã ghi sổ.
-- Bảng: transactions
-- Cột kết quả (đúng thứ tự):
--   - account_id
--   - deposit_total = tổng amount của các giao dịch txn_type = 'deposit' (0 nếu không có)
--   - fee_total = tổng amount của các giao dịch txn_type = 'fee' (0 nếu không có)
--   - fee_pct = 100 * fee_total / deposit_total tính bằng số thực, ROUND 2 chữ số thập phân; NULL khi deposit_total = 0
-- Điều kiện: chỉ giao dịch có status = 'posted'; mỗi tài khoản có ít nhất một giao dịch posted là một dòng.
-- Sắp xếp: account_id tăng dần.
-- Lưu ý: Câu trả lời phải chạy được cả trên PostgreSQL, nơi chia cho 0 làm cả query lỗi.
