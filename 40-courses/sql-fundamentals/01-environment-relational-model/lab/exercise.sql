-- Lab 01: Môi trường lab và relational model (grain, CREATE/INSERT/SELECT đầu tiên,
-- nháy đơn và nháy kép, các câu sai không báo lỗi)
--
-- Bối cảnh: Bạn là data engineer mới vào nhóm dữ liệu của một ngân hàng bán lẻ (dữ liệu
-- giả lập, đã ẩn danh). Trước khi viết báo cáo, bạn cần đọc đúng grain của từng bảng và
-- nhận ra các câu query chạy không lỗi nhưng sai. Các bảng: branches, customers, accounts,
-- transactions và bảng staging txn_import (dữ liệu nạp từ file, chưa làm sạch).
--
-- Cách làm mỗi bài: (1) dự đoán kết quả, (2) chạy, (3) tự giải thích vì sao ra như vậy.
-- File này chỉ chứa setup (DDL và INSERT). Mỗi bài kết thúc bằng một câu SELECT; bài 3
-- là một đoạn script nhiều câu lệnh.
--
-- Chạy local bằng Python (SQLite 3.49+), đứng trong thư mục lab/. Lệnh tạo lab01.db trong
-- thư mục tạm của hệ điều hành (không tạo trong repo) và in ra đường dẫn của file:
--   python -c "import os, sqlite3, tempfile; p = os.path.join(tempfile.gettempdir(), 'lab01.db'); con = sqlite3.connect(p); con.executescript(open('exercise.sql', encoding='utf-8').read()); con.close(); print(p)"
-- Đừng tạo file .db trong repo (.gitignore không bỏ qua *.db); nếu lỡ tạo, hãy xoá đi.
-- Web lab (sql.js): mỗi bài tự chạy lại toàn bộ file này trên một database mới trong bộ nhớ.

DROP TABLE IF EXISTS fx_rates;
DROP TABLE IF EXISTS txn_import;
DROP TABLE IF EXISTS transactions;
DROP TABLE IF EXISTS accounts;
DROP TABLE IF EXISTS customers;
DROP TABLE IF EXISTS branches;

-- Bảng branches: mỗi dòng là một chi nhánh của ngân hàng.
CREATE TABLE branches (
  branch_id   INTEGER PRIMARY KEY,  -- mã chi nhánh, 1 đến 3, không trùng
  branch_code TEXT,                 -- mã hiển thị, ví dụ 'HN01'
  city        TEXT                  -- thành phố đặt chi nhánh, ví dụ 'Ha Noi'
);

INSERT INTO branches (branch_id, branch_code, city) VALUES
  (1, 'HN01',  'Ha Noi'),
  (2, 'HN02',  'Ha Noi'),
  (3, 'HCM01', 'Ho Chi Minh');

-- Bảng customers: mỗi dòng là một khách hàng.
CREATE TABLE customers (
  customer_id INTEGER PRIMARY KEY,  -- mã khách hàng, 101 đến 106, không trùng
  full_name   TEXT,                 -- họ tên (giả lập, không dấu)
  segment     TEXT,                 -- phân khúc: 'retail' hoặc 'premier'
  city        TEXT,                 -- thành phố khách hàng đăng ký
  email       TEXT,                 -- email liên hệ; NULL nghĩa là khách chưa cung cấp
  joined_on   TEXT                  -- ngày trở thành khách hàng, dạng 'YYYY-MM-DD'
);

INSERT INTO customers (customer_id, full_name, segment, city, email, joined_on) VALUES
  (101, 'Nguyen Van An',  'retail',  'Ha Noi',      'an.nguyen@example.com', '2023-03-15'),
  (102, 'Tran Thi Binh',  'premier', 'Ho Chi Minh', 'binh.tran@example.com', '2021-07-01'),
  (103, 'Le Hoang Cuong', 'retail',  'Ha Noi',      NULL,                    '2024-01-20'),
  (104, 'Pham Thu Dung',  'retail',  'Da Nang',     'dung.pham@example.com', '2022-11-05'),
  (105, 'Hoang Minh Duc', 'premier', 'Ha Noi',      NULL,                    '2020-05-30'),
  (106, 'Vu Thi Lan',     'retail',  'Ho Chi Minh', 'lan.vu@example.com',    '2025-02-14');

-- Bảng accounts: mỗi dòng là một tài khoản; một khách hàng có thể có nhiều tài khoản.
CREATE TABLE accounts (
  account_id  INTEGER PRIMARY KEY,                     -- mã tài khoản, 1001 đến 1008, không trùng
  customer_id INTEGER REFERENCES customers(customer_id), -- chủ tài khoản (khoá ngoại, học ở bài 03)
  branch_id   INTEGER REFERENCES branches(branch_id),  -- chi nhánh quản lý tài khoản
  product     TEXT,                                    -- loại sản phẩm: 'current', 'savings' hoặc 'term_deposit'
  balance     INTEGER,                                 -- số dư hiện tại (VND, số nguyên)
  opened_on   TEXT,                                    -- ngày mở, dạng 'YYYY-MM-DD'
  closed_on   TEXT                                     -- ngày đóng, dạng 'YYYY-MM-DD'; NULL nghĩa là tài khoản còn mở
);

INSERT INTO accounts (account_id, customer_id, branch_id, product, balance, opened_on, closed_on) VALUES
  (1001, 101, 1, 'current',      15200000,  '2023-03-15', NULL),
  (1002, 101, 1, 'savings',      50000000,  '2023-06-01', NULL),
  (1003, 102, 3, 'current',      8750000,   '2021-07-01', NULL),
  (1004, 102, 3, 'term_deposit', 200000000, '2024-01-10', NULL),
  (1005, 102, 3, 'savings',      0,         '2022-02-01', '2025-08-31'),
  (1006, 103, 2, 'current',      1250000,   '2024-01-20', NULL),
  (1007, 104, 2, 'current',      3400000,   '2022-11-05', NULL),
  (1008, 105, 1, 'savings',      120000000, '2020-05-30', NULL);

-- Bảng transactions: mỗi dòng là một giao dịch phát sinh trên một tài khoản.
CREATE TABLE transactions (
  txn_id     INTEGER PRIMARY KEY,                    -- mã giao dịch, 5001 đến 5012, không trùng
  account_id INTEGER REFERENCES accounts(account_id), -- tài khoản phát sinh giao dịch
  txn_ts     TEXT,                                   -- thời điểm ghi nhận, dạng 'YYYY-MM-DD HH:MM:SS'
  txn_type   TEXT,                                   -- 'deposit' nộp tiền, 'withdrawal' rút tiền, 'transfer_in' nhận chuyển khoản, 'transfer_out' chuyển khoản đi, 'fee' giao dịch thu phí dịch vụ riêng
  amount     INTEGER,                                -- số tiền của giao dịch (VND), luôn > 0
  fee        INTEGER,                                -- phí thu kèm chính giao dịch này (VND); 0 nghĩa là miễn phí
  channel    TEXT,                                   -- kênh: 'branch', 'atm', 'mobile' hoặc 'internet'
  status     TEXT                                    -- 'posted' đã hạch toán, 'pending' đang chờ, 'reversed' đã huỷ
);

INSERT INTO transactions (txn_id, account_id, txn_ts, txn_type, amount, fee, channel, status) VALUES
  (5001, 1001, '2026-11-02 08:15:00', 'deposit',      5000000,  0,     'branch',   'posted'),
  (5002, 1001, '2026-11-02 12:40:00', 'withdrawal',   1500000,  0,     'atm',      'posted'),
  (5003, 1003, '2026-11-03 09:05:00', 'transfer_out', 2000000,  11000, 'mobile',   'posted'),
  (5004, 1006, '2026-11-03 09:05:00', 'transfer_in',  2000000,  0,     'mobile',   'posted'),
  (5005, 1003, '2026-11-03 18:30:00', 'withdrawal',   500000,   0,     'atm',      'pending'),
  (5006, 1007, '2026-11-04 10:00:00', 'deposit',      3000000,  0,     'branch',   'posted'),
  (5007, 1003, '2026-11-05 00:00:00', 'fee',          22000,    0,     'internet', 'posted'),
  (5008, 1006, '2026-11-05 14:20:00', 'transfer_out', 750000,   5500,  'internet', 'reversed'),
  (5009, 1002, '2026-11-06 11:11:00', 'deposit',      10000000, 0,     'mobile',   'pending'),
  (5010, 1007, '2026-11-06 16:45:00', 'fee',          11000,    0,     'internet', 'posted'),
  (5011, 1008, '2026-11-07 09:30:00', 'withdrawal',   20000000, 0,     'branch',   'posted'),
  (5012, 1003, '2026-11-07 20:10:00', 'transfer_in',  1200000,  0,     'mobile',   'posted');

-- Bảng txn_import: bảng staging, mỗi dòng là một dòng đọc từ một file CSV của core banking
-- (kỳ vọng mỗi dòng là một giao dịch, nhưng bảng không có khoá nên có thể bị trùng).
CREATE TABLE txn_import (
  txn_id      INTEGER,  -- mã giao dịch trong file nguồn; có thể lặp lại nếu file bị nạp lại
  account_id  INTEGER,  -- tài khoản phát sinh giao dịch
  txn_ts      TEXT,     -- thời điểm giao dịch, dạng 'YYYY-MM-DD HH:MM:SS'
  amount      INTEGER,  -- số tiền (VND), luôn > 0
  source_file TEXT      -- tên file đã nạp dòng này, ví dụ 'core_20261108.csv'
);

INSERT INTO txn_import (txn_id, account_id, txn_ts, amount, source_file) VALUES
  (5013, 1001, '2026-11-08 08:00:00', 300000,  'core_20261108.csv'),
  (5014, 1004, '2026-11-08 09:00:00', 4500000, 'core_20261108.csv'),
  (5015, 1006, '2026-11-08 10:30:00', 150000,  'core_20261108.csv'),
  (5016, 1008, '2026-11-08 11:45:00', 2500000, 'core_20261108.csv'),
  (5017, 1002, '2026-11-08 15:00:00', 800000,  'core_20261108.csv'),
  (5016, 1008, '2026-11-08 11:45:00', 2500000, 'core_20261108_retry.csv'),
  (5017, 1002, '2026-11-08 15:00:00', 800000,  'core_20261108_retry.csv'),
  (5018, 1003, '2026-11-08 17:20:00', 60000,   'core_20261108_retry.csv');

-- ============================================================================
-- Bài 1 (Đọc grain: một khách hàng, nhiều dòng tài khoản):
-- Tình huống: Khách hàng Tran Thi Binh (customer_id 102) gọi tổng đài hỏi "tôi có những
-- tài khoản nào"; bạn liệt kê để thấy một khách hàng chiếm nhiều dòng trong accounts.
-- Bảng: accounts
-- Cột kết quả (đúng thứ tự):
--   - account_id
--   - product
--   - balance
--   - closed_on (NULL nghĩa là tài khoản còn mở)
-- Điều kiện: customer_id = 102, lấy cả tài khoản đã đóng.
-- Sắp xếp: account_id tăng dần.
-- Lưu ý: trước khi chạy, dự đoán số dòng và phát biểu grain của accounts bằng câu
-- "một dòng là một ...".
-- ============================================================================


-- ============================================================================
-- Bài 2 (Kiểm tra grain của bảng staging):
-- Tình huống: txn_import được kỳ vọng có grain "một dòng là một giao dịch", nhưng file
-- ngày 2026-11-08 bị nạp lại một phần (file _retry). Bạn cần đo xem grain có vỡ không
-- và tổng tiền đang bị thổi phồng đến mức nào.
-- Bảng: txn_import
-- Cột kết quả (đúng thứ tự):
--   - row_count = số dòng của bảng, COUNT(*)
--   - distinct_txn_ids = số giá trị txn_id khác nhau
--   - duplicate_rows = row_count - distinct_txn_ids
--   - total_amount = tổng amount của mọi dòng, kể cả dòng trùng
-- Điều kiện: không lọc, lấy toàn bộ bảng.
-- Sắp xếp: không cần (kết quả chỉ có một dòng).
-- Lưu ý: kết quả có đúng một dòng. Nếu grain đúng thì duplicate_rows bằng 0. Dự đoán
-- trước: nhìn cột source_file, những txn_id nào xuất hiện hai lần?
-- ============================================================================


-- ============================================================================
-- Bài 3 (CREATE TABLE + INSERT + SELECT đầu tiên):
-- Tình huống: Phòng ngoại hối gửi tỷ giá của 2 ngày; bạn tạo một bảng nhỏ để lưu, với
-- grain "một dòng là một loại tiền trong một ngày", rồi đọc lại tỷ giá USD.
-- Bảng: fx_rates (bạn tự tạo)
-- Cột kết quả (đúng thứ tự):
--   - rate_date
--   - rate_vnd
-- Điều kiện: chỉ currency = 'USD'.
-- Sắp xếp: rate_date tăng dần.
-- Lưu ý: đây là bài dạng script, chạy lần lượt:
--   1) CREATE TABLE fx_rates với 3 cột: rate_date TEXT (ngày áp dụng, 'YYYY-MM-DD'),
--      currency TEXT (mã tiền tệ 'USD' hoặc 'EUR'), rate_vnd INTEGER (số VND cho
--      1 đơn vị ngoại tệ).
--   2) INSERT đúng 4 dòng (rate_date, currency, rate_vnd):
--      ('2026-11-02', 'USD', 26350), ('2026-11-02', 'EUR', 30410),
--      ('2026-11-03', 'USD', 26380), ('2026-11-03', 'EUR', 30395).
--   3) Câu SELECT cuối cùng trả về kết quả được chấm.
--   Mọi giá trị chuỗi dùng nháy đơn; liệt kê tên cột trong INSERT.
-- ============================================================================


-- ============================================================================
-- Bài 4 (Debug: identifier gõ sai trong nháy kép):
-- Tình huống: Đồng nghiệp gửi câu query đối soát tài khoản 1003; cột số tiền trên mọi
-- dòng đều là chữ 'amout' mà SQLite không báo lỗi. Hãy viết lại cho đúng.
-- Bảng: transactions
-- Cột kết quả (đúng thứ tự):
--   - txn_id
--   - txn_type
--   - amount = số tiền thật của giao dịch (VND, kiểu số), không phải chuỗi
-- Điều kiện: account_id = 1003, lấy mọi status.
-- Sắp xếp: txn_id tăng dần.
-- Lưu ý: chạy câu query nháp trước và dự đoán vì sao nó không báo lỗi.
-- Câu query nháp:
--
--   SELECT txn_id, txn_type, "amout" AS amount
--   FROM transactions
--   WHERE account_id = 1003
--   ORDER BY txn_id;
-- ============================================================================


-- ============================================================================
-- Bài 5 (Debug: chuỗi nháy kép trùng tên một cột thật):
-- Tình huống: Báo cáo các giao dịch thu phí dịch vụ ra 0 dòng, dù sổ phụ có giao dịch
-- thu phí. Hãy tìm nguyên nhân và viết lại cho đúng.
-- Bảng: transactions
-- Cột kết quả (đúng thứ tự):
--   - txn_id
--   - account_id
--   - amount
-- Điều kiện: txn_type = 'fee' (giao dịch thu phí riêng), lấy mọi status.
-- Sắp xếp: txn_id tăng dần.
-- Lưu ý: câu query nháp không báo lỗi. Xem lại danh sách cột của transactions: có cột
-- nào tên là fee không?
-- Câu query nháp:
--
--   SELECT txn_id, account_id, amount
--   FROM transactions
--   WHERE txn_type = "fee"
--   ORDER BY txn_id;
-- ============================================================================


-- ============================================================================
-- Bài 6 (Debug: thiếu dấu phẩy biến cột thành alias):
-- Tình huống: Nhóm vận hành cần danh sách giao dịch đang chờ (pending) gồm mã giao dịch
-- và số tiền để gọi điện xác nhận, nhưng câu query nháp chỉ trả về một cột tên amount
-- chứa các số 5005 và 5009.
-- Bảng: transactions
-- Cột kết quả (đúng thứ tự):
--   - txn_id
--   - amount
-- Điều kiện: status = 'pending'.
-- Sắp xếp: txn_id tăng dần.
-- Lưu ý: dự đoán số cột của câu query nháp trước khi chạy.
-- Câu query nháp:
--
--   SELECT txn_id amount
--   FROM transactions
--   WHERE status = 'pending'
--   ORDER BY txn_id;
-- ============================================================================
