-- Lab 06: DML an toàn: INSERT, UPDATE, DELETE
--
-- Bối cảnh: Bạn là data engineer trực vận hành dữ liệu của một ngân hàng bán lẻ giả lập và
-- nhận các ticket sửa dữ liệu: nạp khách mới, nâng hạng khách, nạp số dư cuối ngày, cập nhật
-- lãi suất theo bảng tra cứu, dọn giao dịch đã được đảo. Bảng dùng: customers, accounts,
-- rate_lookup, daily_balances, balance_feed, transactions, reversals. Dữ liệu giả lập.
--
-- Cách làm: mỗi bài là một script ngắn (INSERT, UPDATE hoặc DELETE) và PHẢI kết thúc bằng một
-- câu SELECT chứng minh kết quả; chỉ kết quả của câu SELECT cuối được chấm. Mỗi bài chạy trên
-- một bản dữ liệu mới, nên bài sau không thấy thay đổi của bài trước.
-- Thói quen bắt buộc: trước mỗi UPDATE/DELETE, chạy SELECT với đúng mệnh đề WHERE đó.
-- Chạy cục bộ: sqlite3 lab06.db < exercise.sql   rồi mở: sqlite3 lab06.db  (SQLite 3.33.0+)

DROP TABLE IF EXISTS reversals;
DROP TABLE IF EXISTS transactions;
DROP TABLE IF EXISTS balance_feed;
DROP TABLE IF EXISTS daily_balances;
DROP TABLE IF EXISTS rate_lookup;
DROP TABLE IF EXISTS accounts;
DROP TABLE IF EXISTS customers;

-- Bảng customers: mỗi dòng là một khách hàng.
CREATE TABLE customers (
  customer_id INTEGER PRIMARY KEY,                                                    -- mã khách hàng
  full_name   TEXT NOT NULL,                                                          -- họ tên (giả lập)
  segment     TEXT NOT NULL DEFAULT 'retail' CHECK (segment IN ('retail', 'premier')), -- hạng khách: 'retail' hoặc 'premier'; không liệt kê khi INSERT thì nhận 'retail'
  city        TEXT NOT NULL,                                                          -- thành phố: 'Hà Nội', 'Đà Nẵng', 'TP.HCM'
  email       TEXT UNIQUE,                                                            -- email liên hệ, không được trùng giữa hai khách; NULL = chưa cung cấp (nhiều khách cùng NULL vẫn hợp lệ)
  joined_on   TEXT NOT NULL                                                           -- ngày trở thành khách hàng, 'YYYY-MM-DD'
);

INSERT INTO customers (customer_id, full_name, segment, city, email, joined_on) VALUES
  (101, 'Nguyễn Văn An',  'retail',  'Hà Nội',  'an.nguyen@example.com', '2024-03-12'),
  (102, 'Trần Thị Bình',  'retail',  'Hà Nội',  'binh.tran@example.com', '2024-07-01'),
  (103, 'Lê Hoàng Cường', 'premier', 'Đà Nẵng', 'cuong.le@example.com',  '2023-11-20'),
  (104, 'Phạm Minh Dũng', 'retail',  'TP.HCM',  NULL,                    '2025-01-05'),
  (105, 'Hoàng Thu Hà',   'premier', 'TP.HCM',  'ha.hoang@example.com',  '2022-09-15'),
  (106, 'Vũ Đức Khánh',   'retail',  'Hà Nội',  NULL,                    '2025-06-30'),
  (107, 'Đặng Ngọc Lan',  'retail',  'Đà Nẵng', 'lan.dang@example.com',  '2026-02-14'),
  (108, 'Bùi Quốc Minh',  'retail',  'TP.HCM',  'minh.bui@example.com',  '2026-08-03');

-- Bảng accounts: mỗi dòng là một tài khoản của một khách hàng.
CREATE TABLE accounts (
  account_id  INTEGER PRIMARY KEY,                                  -- mã tài khoản
  customer_id INTEGER NOT NULL REFERENCES customers (customer_id),  -- chủ tài khoản
  product     TEXT NOT NULL,                                        -- sản phẩm: 'current' (thanh toán), 'savings' (tiết kiệm), 'term_deposit' (tiền gửi có kỳ hạn)
  balance     INTEGER NOT NULL,                                     -- số dư hiện tại, VND
  rate_bp     INTEGER NOT NULL,                                     -- lãi suất năm đang áp dụng, basis point: 450 = 4,50%/năm; không được NULL
  opened_on   TEXT NOT NULL,                                        -- ngày mở, 'YYYY-MM-DD'
  closed_on   TEXT                                                  -- ngày đóng, 'YYYY-MM-DD'; NULL = tài khoản còn mở
);

INSERT INTO accounts (account_id, customer_id, product, balance, rate_bp, opened_on, closed_on) VALUES
  (2001, 101, 'current',      15200000,  10, '2024-03-12', NULL),
  (2002, 102, 'savings',        835000, 380, '2024-07-01', NULL),
  (2003, 103, 'term_deposit', 50000000, 520, '2023-11-20', NULL),
  (2004, 104, 'savings',       2300000, 380, '2025-01-05', NULL),
  (2005, 105, 'term_deposit',        0, 520, '2022-09-15', '2025-09-15'),
  (2006, 105, 'savings',       8000000, 380, '2022-09-15', NULL),
  (2007, 106, 'current',        450000,  10, '2025-06-30', NULL),
  (2008, 107, 'savings',             0, 380, '2026-02-14', '2026-10-31'),
  (2009, 108, 'term_deposit', 30000000, 520, '2026-08-03', NULL);

-- Bảng rate_lookup: mỗi dòng là một mức lãi suất của một sản phẩm có hiệu lực từ một ngày; một sản phẩm có thể có nhiều dòng (lịch sử và mức đã công bố cho tương lai).
CREATE TABLE rate_lookup (
  product      TEXT NOT NULL,             -- sản phẩm, khớp với accounts.product
  rate_bp      INTEGER NOT NULL,          -- lãi suất năm, basis point
  effective_on TEXT NOT NULL,             -- ngày bắt đầu hiệu lực, 'YYYY-MM-DD'; dòng có effective_on sau ngày chạy là chưa hiệu lực
  PRIMARY KEY (product, effective_on)     -- khoá: mỗi sản phẩm tối đa một dòng cho mỗi ngày hiệu lực
);

INSERT INTO rate_lookup (product, rate_bp, effective_on) VALUES
  ('savings',      400, '2026-07-01'),
  ('savings',      450, '2026-11-01'),
  ('term_deposit', 550, '2026-11-01'),
  ('term_deposit', 600, '2026-12-01'),
  ('current',        5, '2026-12-01');

-- Bảng daily_balances: mỗi dòng là số dư cuối ngày của một tài khoản trong một ngày (khoá account_id + balance_date).
CREATE TABLE daily_balances (
  account_id      INTEGER NOT NULL,              -- tài khoản
  balance_date    TEXT NOT NULL,                 -- ngày chốt số dư, 'YYYY-MM-DD'
  closing_balance INTEGER NOT NULL,              -- số dư cuối ngày, VND
  created_batch   TEXT NOT NULL,                 -- mã lô nạp ĐẦU TIÊN tạo ra dòng này; không bao giờ được đổi
  updated_batch   TEXT NOT NULL,                 -- mã lô nạp GẦN NHẤT đã ghi closing_balance
  PRIMARY KEY (account_id, balance_date)         -- khoá: mỗi tài khoản một dòng mỗi ngày
);

INSERT INTO daily_balances (account_id, balance_date, closing_balance, created_batch, updated_batch) VALUES
  (2001, '2026-11-24', 15200000, 'B20261124', 'B20261124'),
  (2002, '2026-11-24',   830000, 'B20261124', 'B20261124'),
  (2003, '2026-11-24', 50000000, 'B20261124', 'B20261124');

-- Bảng balance_feed: mỗi dòng là một dòng của file số dư lô B20261125 (file đã duy nhất theo account_id + balance_date).
CREATE TABLE balance_feed (
  feed_row_id     INTEGER PRIMARY KEY,  -- số thứ tự dòng trong file
  account_id      INTEGER NOT NULL,     -- tài khoản
  balance_date    TEXT NOT NULL,        -- ngày chốt số dư, 'YYYY-MM-DD'
  closing_balance INTEGER NOT NULL,     -- số dư cuối ngày, VND
  batch_id        TEXT NOT NULL         -- mã lô của file, ở đây luôn là 'B20261125'
);

INSERT INTO balance_feed (feed_row_id, account_id, balance_date, closing_balance, batch_id) VALUES
  (1, 2002, '2026-11-24',   835000, 'B20261125'),
  (2, 2001, '2026-11-25', 14700000, 'B20261125'),
  (3, 2002, '2026-11-25',   790000, 'B20261125'),
  (4, 2003, '2026-11-25', 50000000, 'B20261125'),
  (5, 2004, '2026-11-25',  2300000, 'B20261125');

-- Bảng transactions: mỗi dòng là một giao dịch tháng 11/2026 trong BẢN SAO dùng làm báo cáo (không phải sổ cái gốc).
CREATE TABLE transactions (
  txn_id     INTEGER PRIMARY KEY,               -- mã giao dịch
  account_id INTEGER NOT NULL,                  -- tài khoản phát sinh giao dịch
  txn_ts     TEXT NOT NULL,                     -- thời điểm giao dịch, 'YYYY-MM-DD HH:MM:SS'
  txn_type   TEXT NOT NULL,                     -- loại: 'deposit', 'withdrawal', 'transfer_in', 'transfer_out', 'fee'
  amount     INTEGER NOT NULL CHECK (amount > 0), -- số tiền, VND, luôn dương
  channel    TEXT NOT NULL,                     -- kênh: 'branch', 'atm', 'mobile', 'internet'
  status     TEXT NOT NULL                      -- trạng thái ở hệ nguồn: 'posted', 'pending', 'reversed'
);

INSERT INTO transactions (txn_id, account_id, txn_ts, txn_type, amount, channel, status) VALUES
  (5001, 2001, '2026-11-02 09:15:00', 'fee',             11000, 'internet', 'posted'),
  (5002, 2002, '2026-11-03 10:20:00', 'deposit',       2000000, 'branch',   'posted'),
  (5003, 2001, '2026-11-05 14:00:00', 'fee',             11000, 'internet', 'posted'),
  (5004, 2004, '2026-11-07 08:30:00', 'withdrawal',     500000, 'atm',      'posted'),
  (5005, 2007, '2026-11-10 19:45:00', 'fee',             22000, 'mobile',   'posted'),
  (5006, 2003, '2026-11-12 11:00:00', 'transfer_out',  3000000, 'mobile',   'posted'),
  (5007, 2006, '2026-11-15 16:10:00', 'fee',             11000, 'atm',      'posted'),
  (5008, 2009, '2026-11-18 09:00:00', 'deposit',      10000000, 'branch',   'posted'),
  (5009, 2002, '2026-11-20 13:30:00', 'fee',             11000, 'internet', 'posted'),
  (5010, 2007, '2026-11-22 20:05:00', 'withdrawal',     200000, 'atm',      'pending');

-- Bảng reversals: mỗi dòng là một yêu cầu đảo một giao dịch gốc (một giao dịch có thể bị gửi yêu cầu nhiều lần).
CREATE TABLE reversals (
  reversal_id     INTEGER PRIMARY KEY,  -- mã yêu cầu đảo
  txn_id          INTEGER NOT NULL,     -- giao dịch gốc bị yêu cầu đảo (transactions.txn_id)
  requested_at    TEXT NOT NULL,        -- thời điểm gửi yêu cầu, 'YYYY-MM-DD HH:MM:SS'
  approval_status TEXT NOT NULL         -- 'approved' = đã duyệt, giao dịch gốc bị huỷ; 'rejected' = bị từ chối, giao dịch gốc vẫn hiệu lực
);

INSERT INTO reversals (reversal_id, txn_id, requested_at, approval_status) VALUES
  (1, 5003, '2026-11-06 08:00:00', 'approved'),
  (2, 5005, '2026-11-11 09:30:00', 'rejected'),
  (3, 5007, '2026-11-16 10:00:00', 'approved'),
  (4, 5009, '2026-11-21 15:00:00', 'approved'),
  (5, 5003, '2026-11-06 08:05:00', 'approved');

-- ============================================================================
-- Bài 1 (INSERT nhiều dòng với column list, DEFAULT và INSERT OR IGNORE):
-- Tình huống: Nạp lô khách mở mới ngày 2026-11-25 bằng MỘT câu INSERT nhiều dòng; dòng nào
-- vi phạm UNIQUE(email) thì bỏ qua, các dòng còn lại vẫn phải vào bảng.
-- Bảng: customers
-- Cột kết quả (đúng thứ tự): customer_id, full_name, segment, email
-- Điều kiện: chỉ các khách có customer_id >= 109.
-- Sắp xếp: customer_id tăng dần.
-- Lưu ý: script gồm 1 câu INSERT (liệt kê cột tường minh, KHÔNG liệt kê segment để nhận
-- DEFAULT) rồi câu SELECT cuối. Cả ba khách có joined_on = '2026-11-25'. Dữ liệu lô:
--   - 109, Liam O'Connor, Hà Nội, liam.oconnor@example.com (trong SQL viết 'Liam O''Connor')
--   - 110, Ngô Thanh Phương, Đà Nẵng, binh.tran@example.com (email này đã thuộc về khách 102)
--   - 111, Trịnh Gia Quân, TP.HCM, chưa có email (NULL)
-- ============================================================================


-- ============================================================================
-- Bài 2 (UPDATE theo primary key và đối chiếu changes()):
-- Tình huống: Ticket yêu cầu nâng hạng 'premier' cho ba khách 102, 106 và 116. Bạn chạy một
-- câu UPDATE theo khoá chính rồi đọc changes() để đối chiếu với con số 3 của ticket.
-- Bảng: customers
-- Cột kết quả (đúng thứ tự):
--   - changed_rows = changes(), số dòng mà câu UPDATE vừa chạy đã sửa
--   - premier_customers = tổng số khách có segment = 'premier' sau khi UPDATE
-- Điều kiện: UPDATE chỉ chạm các khách có customer_id thuộc danh sách của ticket.
-- Lưu ý: script gồm (tuỳ chọn) SELECT preview, đúng MỘT câu UPDATE, rồi NGAY SAU đó câu SELECT
-- cuối (không chèn INSERT/UPDATE/DELETE nào ở giữa, vì changes() chỉ nhớ câu DML gần nhất).
-- Kết quả có 1 dòng. Tự hỏi: changed_rows khác 3 thì bạn sẽ làm gì với ticket?
-- ============================================================================


-- ============================================================================
-- Bài 3 (Upsert INSERT ... SELECT ... ON CONFLICT DO UPDATE, idempotent):
-- Tình huống: Nạp file số dư lô B20261125 (bảng balance_feed) vào daily_balances. File vừa có
-- số dư mới của ngày 2026-11-25, vừa có bản sửa ngày 2026-11-24 cho tài khoản 2002. Lệnh nạp
-- phải chạy lại được nhiều lần mà kết quả không đổi.
-- Bảng: daily_balances, balance_feed
-- Cột kết quả (đúng thứ tự): account_id, balance_date, closing_balance, created_batch, updated_batch
-- Điều kiện: liệt kê mọi dòng của daily_balances sau khi nạp, với luật ghi:
--   - dòng chưa có (account_id + balance_date mới): created_batch và updated_batch đều bằng batch_id của feed;
--   - dòng đã có: chỉ ghi đè closing_balance và updated_batch; created_batch giữ nguyên.
-- Sắp xếp: account_id tăng dần, rồi balance_date tăng dần.
-- Lưu ý: dùng một câu INSERT ... SELECT ... ON CONFLICT (account_id, balance_date) DO UPDATE;
-- câu SELECT bên trong cần có mệnh đề WHERE (ít nhất là WHERE true). Không dùng INSERT OR
-- REPLACE. Hãy chạy lệnh nạp HAI lần trước câu SELECT cuối: kết quả phải giống chạy một lần.
-- ============================================================================


-- ============================================================================
-- Bài 4 (Kiểm tra lookup trước khi UPDATE ... FROM):
-- Tình huống: Trước khi áp lãi suất từ rate_lookup, bạn kiểm tra xem mỗi tài khoản đang mở có
-- khớp ĐÚNG MỘT mức lãi suất đã hiệu lực hay không. Khớp 0 dòng hoặc từ 2 dòng trở lên là rủi ro.
-- Bảng: accounts, rate_lookup
-- Cột kết quả (đúng thứ tự):
--   - account_id
--   - product
--   - match_count = số dòng rate_lookup cùng product và có effective_on <= '2026-11-25'
--     (tài khoản không khớp dòng nào thì match_count = 0)
-- Điều kiện:
--   1) chỉ tài khoản đang mở (closed_on IS NULL);
--   2) chỉ giữ tài khoản có match_count khác 1.
-- Sắp xếp: account_id tăng dần.
-- Lưu ý: đây là câu SELECT kiểm tra, không sửa dữ liệu. Tài khoản khớp 0 dòng vẫn phải hiện ra.
-- ============================================================================


-- ============================================================================
-- Bài 5 (Sửa UPDATE ... FROM bị lookup không duy nhất):
-- Tình huống: Áp lãi suất đang hiệu lực ngày 2026-11-25 cho các tài khoản đang mở. Mức đang
-- hiệu lực của một product là dòng rate_lookup có effective_on lớn nhất trong số các dòng có
-- effective_on <= '2026-11-25'.
-- Bảng: accounts, rate_lookup
-- Cột kết quả (đúng thứ tự): account_id, product, closed_on, rate_bp
-- Điều kiện:
--   1) chỉ cập nhật tài khoản đang mở (closed_on IS NULL); tài khoản đã đóng giữ rate_bp cũ;
--   2) product chưa có mức nào hiệu lực tới 2026-11-25 thì giữ rate_bp cũ (không được thành NULL);
--   3) câu SELECT cuối liệt kê TẤT CẢ tài khoản.
-- Sắp xếp: account_id tăng dần.
-- Lưu ý: script gồm 1 câu UPDATE rồi câu SELECT cuối. Câu query nháp dưới đây cho kết quả không
-- xác định và còn sai nghiệp vụ, đừng dùng nguyên văn.
-- Câu query nháp:
--
--   UPDATE accounts
--   SET rate_bp = r.rate_bp
--   FROM rate_lookup AS r
--   WHERE accounts.product = r.product;
-- ============================================================================


-- ============================================================================
-- Bài 6 (DELETE với EXISTS tương quan, debug câu nháp):
-- Tình huống: Xoá khỏi bản sao báo cáo (transactions) các giao dịch đã có yêu cầu đảo ĐƯỢC
-- DUYỆT trong reversals. Câu nháp của đồng nghiệp bên dưới sai: chạy nó sẽ xoá sạch bảng.
-- Bảng: transactions, reversals
-- Cột kết quả (đúng thứ tự): txn_id, account_id, txn_type, amount
-- Điều kiện:
--   1) xoá giao dịch có ít nhất một dòng reversals cùng txn_id và approval_status = 'approved';
--   2) yêu cầu 'rejected' không làm xoá giao dịch; giao dịch có hai yêu cầu duyệt trùng nhau
--      vẫn chỉ là một giao dịch bị xoá;
--   3) câu SELECT cuối liệt kê các giao dịch CÒN LẠI.
-- Sắp xếp: txn_id tăng dần.
-- Lưu ý: script gồm SELECT preview (khuyến nghị, cùng điều kiện với DELETE), 1 câu DELETE, rồi
-- câu SELECT cuối. Số giao dịch bị xoá đúng phải là 3.
-- Câu query nháp:
--
--   DELETE FROM transactions
--   WHERE EXISTS (SELECT 1 FROM reversals WHERE approval_status = 'approved');
-- ============================================================================
