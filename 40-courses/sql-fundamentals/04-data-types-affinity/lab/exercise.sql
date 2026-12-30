-- Lab 04: Kiểu dữ liệu, type affinity và STRICT tables
--
-- Bối cảnh: Bạn là data engineer ở một ngân hàng bán lẻ. File CSV giao dịch của đối tác vừa
-- được nạp nguyên trạng vào bảng staging raw_txn_import (bảng thường, không STRICT); ngoài ra có
-- bảng cấu hình app_settings và bảng giao dịch thẻ USD usd_card_payments. Bạn kiểm tra SQLite đã
-- lưu từng giá trị bằng storage class nào, rồi nạp phần dữ liệu sạch vào một bảng STRICT.
--
-- File này chỉ tạo bảng và nạp dữ liệu. Xem dữ liệu trước khi làm, ví dụ: SELECT * FROM raw_txn_import;
-- Chạy trên SQLite 3.37.0+ (Bài 5 và 6 dùng STRICT):
--   sqlite3 lab04.db < exercise.sql   rồi mở: sqlite3 lab04.db
-- Dữ liệu giả lập, không phải dữ liệu thật.

DROP TABLE IF EXISTS raw_txn_import;
DROP TABLE IF EXISTS app_settings;
DROP TABLE IF EXISTS usd_card_payments;

-- Bảng raw_txn_import: mỗi dòng là một dòng của file CSV giao dịch đối tác gửi, nạp nguyên trạng, chưa làm sạch.
CREATE TABLE raw_txn_import (
  import_id  INTEGER PRIMARY KEY,  -- số thứ tự dòng trong file
  account_id INTEGER NOT NULL,     -- tài khoản phát sinh giao dịch
  amount     INTEGER,              -- số tiền VND; file có thể ghi 'N/A' hoặc '1,500,000'; NULL = ô trống trong file
  txn_date   DATE,                 -- ngày giao dịch, chuẩn là 'YYYY-MM-DD' nhưng có dòng ghi 'YYYYMMDD'; affinity NUMERIC
  channel    VARCHAR(5)            -- kênh: 'branch', 'atm', 'mobile', 'internet' (độ dài 5 khai báo bị SQLite bỏ qua)
);

INSERT INTO raw_txn_import (import_id, account_id, amount, txn_date, channel) VALUES
  (1, 101, 1500000,     '2026-10-01', 'branch'),
  (2, 101, '250000',    '2026-10-02', 'mobile'),
  (3, 102, 'N/A',       '2026-10-02', 'atm'),
  (4, 102, '1200000.0', '20261003',   'internet'),
  (5, 103, '75000.5',   '2026-10-04', 'atm'),
  (6, 103, NULL,        '2026-10-05', 'mobile'),
  (7, 104, '1,500,000', '2026-10-05', 'internet'),
  (8, 104, 980000,      '2026-10-06', 'branch');

-- Bảng app_settings: mỗi dòng là một tham số cấu hình của ứng dụng ngân hàng số (dạng key-value).
CREATE TABLE app_settings (
  setting_key   TEXT PRIMARY KEY,  -- tên tham số, ví dụ 'otp_valid_seconds'
  setting_value                    -- giá trị; cố ý KHÔNG khai báo kiểu nên có affinity BLOB: số và chuỗi được giữ nguyên như lúc ghi
);

INSERT INTO app_settings (setting_key, setting_value) VALUES
  ('atm_daily_limit_vnd',  5000000),
  ('free_txn_per_month',   '5'),
  ('fx_buffer_pct',        120.9),
  ('interest_rate_pct',    4.5),
  ('legacy_probe_code',    '120abc'),
  ('maintenance_mode',     0),
  ('min_balance_vnd',      '50000'),
  ('otp_lockout_seconds',  '1200'),
  ('otp_valid_seconds',    120),
  ('session_idle_seconds', '120'),
  ('support_hotline',      '1900-0000');

-- Bảng usd_card_payments: mỗi dòng là một giao dịch thẻ bằng USD; hệ thống cũ ghi số tiền dạng REAL, hệ thống mới ghi bằng cent.
CREATE TABLE usd_card_payments (
  payment_id   INTEGER PRIMARY KEY,  -- mã giao dịch thẻ
  account_id   INTEGER NOT NULL,     -- tài khoản thẻ
  merchant     TEXT NOT NULL,        -- tên đơn vị chấp nhận thẻ (giả lập)
  amount_usd   REAL NOT NULL,        -- số tiền USD dạng số thực do hệ thống cũ ghi, ví dụ 4.35
  amount_cents INTEGER NOT NULL      -- cùng số tiền theo minor units (nguồn đúng): 4.35 USD = 435 cent
);

INSERT INTO usd_card_payments (payment_id, account_id, merchant, amount_usd, amount_cents) VALUES
  (1, 201, 'Coffee shop',   0.29,   29),
  (2, 201, 'Bookstore',     12.00, 1200),
  (3, 202, 'Taxi',          4.35,  435),
  (4, 202, 'Online course', 0.57,   57),
  (5, 203, 'Pharmacy',      1.15,  115),
  (6, 203, 'Parking',       2.50,  250),
  (7, 204, 'Cloud storage', 0.75,   75),
  (8, 204, 'Museum',        7.50,  750);

-- Bài 1 (typeof và affinity khi INSERT):
-- Tình huống: Trước khi làm sạch, bạn cần biết SQLite đã lưu số tiền và ngày của từng dòng staging bằng storage class nào.
-- Bảng: raw_txn_import
-- Cột kết quả (đúng thứ tự):
--   - import_id
--   - amount
--   - amount_type = typeof(amount)
--   - date_type = typeof(txn_date)
-- Điều kiện: không lọc, lấy cả 8 dòng.
-- Sắp xếp: import_id tăng dần.
-- Lưu ý: dự đoán storage class của từng dòng trước khi chạy, nhất là các dòng 3, 4, 5 và 7.


-- Bài 2 (Sắp xếp một cột có nhiều storage class):
-- Tình huống: Một đồng nghiệp sắp xếp staging theo amount để tìm giao dịch nhỏ nhất và lớn nhất; bạn cần xem SQLite thực sự xếp các giá trị lẫn kiểu như thế nào.
-- Bảng: raw_txn_import
-- Cột kết quả (đúng thứ tự):
--   - import_id
--   - amount
--   - amount_type = typeof(amount)
-- Điều kiện: không lọc, lấy cả 8 dòng.
-- Sắp xếp: amount tăng dần (sắp trực tiếp trên cột amount, không CAST), rồi import_id tăng dần.
-- Lưu ý: dự đoán trước NULL, các số và các chuỗi sẽ đứng ở đâu.


-- Bài 3 (So sánh TEXT '120' với INTEGER 120):
-- Tình huống: Đội bảo mật hỏi những tham số nào đang được đặt đúng bằng 120 (giây); giá trị có thể đã được ghi dưới dạng số hoặc dạng chuỗi.
-- Bảng: app_settings
-- Cột kết quả (đúng thứ tự):
--   - setting_key
--   - setting_value
--   - value_type = typeof(setting_value)
-- Điều kiện: setting_value bằng đúng 120, dù được lưu là INTEGER 120 hay TEXT '120'; không được khớp giá trị khác như TEXT '1200', TEXT '120abc' hay REAL 120.9.
-- Sắp xếp: setting_key tăng dần.
-- Lưu ý: setting_value không khai báo kiểu nên có affinity BLOB, còn literal 120 và '120' không có affinity; vì vậy trong WHERE setting_value = 120 không vế nào được chuyển đổi. Đọc kỹ các dòng fx_buffer_pct, legacy_probe_code và otp_lockout_seconds trước khi chọn cách so sánh.


-- Bài 4 (Tiền: REAL so với integer cents):
-- Tình huống: Khi chuyển dữ liệu từ hệ thống cũ, script đổi USD sang cent bằng CAST(amount_usd * 100 AS INTEGER); bạn cần tìm các giao dịch bị lệch so với amount_cents (nguồn đúng).
-- Bảng: usd_card_payments
-- Cột kết quả (đúng thứ tự):
--   - payment_id
--   - amount_usd
--   - amount_cents
--   - naive_cents = CAST(amount_usd * 100 AS INTEGER)
--   - fixed_cents = CAST(ROUND(amount_usd * 100) AS INTEGER)
-- Điều kiện: chỉ giữ dòng có naive_cents khác amount_cents.
-- Sắp xếp: payment_id tăng dần.


-- Bài 5 (STRICT và bảng thường đặt cạnh nhau, với INSERT OR IGNORE):
-- Tình huống: Hai đối tác khác nhau có mã tham chiếu '000123' và '123' (số 0 đầu có ý nghĩa); job nạp dùng INSERT OR IGNORE để bỏ qua dòng trùng mã tham chiếu. Bạn so sánh bảng thường và bảng STRICT xem bảng nào giữ đủ hai đối tác.
-- Bảng: tạo mới partner_ref_loose và partner_ref_strict, cùng ba cột ref_id INTEGER PRIMARY KEY, amount INTEGER, partner_ref ANY UNIQUE; bảng thứ hai khai báo STRICT.
-- Cột kết quả (đúng thứ tự):
--   - table_kind = 'loose' cho dòng lấy từ partner_ref_loose, 'strict' cho dòng lấy từ partner_ref_strict
--   - ref_id
--   - amount
--   - amount_type = typeof(amount)
--   - partner_ref
--   - ref_type = typeof(partner_ref)
-- Điều kiện: lấy mọi dòng có trong hai bảng sau khi nạp.
-- Sắp xếp: table_kind tăng dần, rồi ref_id tăng dần.
-- Lưu ý: chạy trước hai câu CREATE TABLE; rồi với MỖI bảng chạy đúng hai câu INSERT OR IGNORE theo thứ tự:
--   1) ref_id = 1, amount = '250000', partner_ref = '000123'
--   2) ref_id = 2, amount = '90000', partner_ref = '123'
--   Câu cuối là một SELECT ghép hai bảng bằng UNION ALL. Dự đoán trước mỗi bảng còn mấy dòng.


-- Bài 6 (Nạp có kiểm soát vào bảng STRICT và đối soát):
-- Tình huống: Bạn nạp staging vào bảng đích STRICT. Không thể trông vào INSERT OR IGNORE để bỏ qua dòng sai kiểu (trên SQLite 3.49 lỗi datatype vẫn làm câu lệnh dừng, xem Ví dụ 6 của bài học), nên bạn tự lọc dòng sạch trước khi nạp, rồi đối soát số dòng và số tiền.
-- Bảng: raw_txn_import; tạo mới txn_clean (import_id INTEGER PRIMARY KEY, account_id INTEGER NOT NULL, amount INTEGER NOT NULL, txn_date TEXT NOT NULL) STRICT
-- Cột kết quả (đúng thứ tự):
--   - staged_rows = số dòng của raw_txn_import
--   - loaded_rows = số dòng của txn_clean sau khi nạp
--   - rejected_rows = staged_rows - loaded_rows
--   - loaded_amount = SUM(amount) của txn_clean
-- Điều kiện: chỉ nạp các dòng mà amount thực sự được lưu là số nguyên (typeof = 'integer') và txn_date thực sự được lưu là chuỗi (typeof = 'text').
-- Sắp xếp: không cần (kết quả đúng 1 dòng).
-- Lưu ý: chạy trước CREATE TABLE txn_clean (...) STRICT và một câu INSERT INTO txn_clean ... SELECT ... FROM raw_txn_import WHERE ...; câu cuối là SELECT đối soát trả về đúng 1 dòng.
