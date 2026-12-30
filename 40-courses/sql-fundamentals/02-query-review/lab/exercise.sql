-- Lab 02: Ôn nhanh truy vấn: SELECT, aggregate, JOIN, subquery
--
-- Bối cảnh: Bạn là analyst mới của một ngân hàng bán lẻ (dữ liệu giả lập, đã ẩn danh)
-- và cần trả lời nhanh 6 câu hỏi của phòng kinh doanh và CRM. Dữ liệu gồm 4 bảng:
-- branches (4 chi nhánh), customers (8 khách hàng), accounts (13 tài khoản) và
-- transactions (18 giao dịch trong tháng 10/2026). Mỗi bài ghi rõ bảng cần dùng.
--
-- Chạy trên SQLite 3.49+ (Python sqlite3, sqlite3 CLI hoặc web lab sql.js):
--   sqlite3 lab02.db < exercise.sql
-- Mỗi bài viết đúng một câu SELECT; tự làm trước khi đối chiếu với solution.sql.
-- Lời giải cũng chạy được trên PostgreSQL.

DROP TABLE IF EXISTS transactions;
DROP TABLE IF EXISTS accounts;
DROP TABLE IF EXISTS customers;
DROP TABLE IF EXISTS branches;

-- Bảng branches: mỗi dòng là một chi nhánh của ngân hàng.
CREATE TABLE branches (
  branch_id   INTEGER PRIMARY KEY,  -- mã chi nhánh, 1 đến 4
  branch_code TEXT    NOT NULL,     -- mã ngắn của chi nhánh: 'HN01', 'HN02', 'HCM01' hoặc 'DN01'
  city        TEXT    NOT NULL      -- thành phố đặt chi nhánh
);

-- Bảng customers: mỗi dòng là một khách hàng.
CREATE TABLE customers (
  customer_id INTEGER PRIMARY KEY,  -- mã khách hàng, 101 đến 108
  full_name   TEXT    NOT NULL,     -- họ tên giả lập, viết không dấu
  segment     TEXT    NOT NULL,     -- 'retail' (khách thường) hoặc 'premier' (khách ưu tiên)
  city        TEXT    NOT NULL,     -- thành phố khách đăng ký
  email       TEXT,                 -- email liên hệ; NULL nghĩa là khách chưa cung cấp email
  joined_on   TEXT    NOT NULL      -- ngày trở thành khách hàng, dạng 'YYYY-MM-DD'
);

-- Bảng accounts: mỗi dòng là một tài khoản; một khách hàng có thể có nhiều tài khoản hoặc không có tài khoản nào.
CREATE TABLE accounts (
  account_id  INTEGER PRIMARY KEY,                               -- mã tài khoản, 1001 đến 1013
  customer_id INTEGER NOT NULL REFERENCES customers (customer_id), -- chủ tài khoản (customers.customer_id)
  branch_id   INTEGER NOT NULL REFERENCES branches (branch_id),    -- chi nhánh quản lý tài khoản (branches.branch_id)
  product     TEXT    NOT NULL,                                  -- 'current' (thanh toán), 'savings' (tiết kiệm) hoặc 'term_deposit' (tiền gửi có kỳ hạn)
  balance     INTEGER NOT NULL,                                  -- số dư hiện tại, đơn vị VND (số nguyên); tài khoản đã đóng có số dư 0
  opened_on   TEXT    NOT NULL,                                  -- ngày mở tài khoản, dạng 'YYYY-MM-DD'
  closed_on   TEXT                                               -- ngày đóng tài khoản, dạng 'YYYY-MM-DD'; NULL nghĩa là tài khoản còn mở
);

-- Bảng transactions: mỗi dòng là một giao dịch trên một tài khoản.
CREATE TABLE transactions (
  txn_id     INTEGER PRIMARY KEY,                              -- mã giao dịch, 1 đến 18
  account_id INTEGER NOT NULL REFERENCES accounts (account_id), -- tài khoản phát sinh giao dịch (accounts.account_id)
  txn_ts     TEXT    NOT NULL,                                 -- thời điểm giao dịch, dạng 'YYYY-MM-DD HH:MM:SS'
  txn_type   TEXT    NOT NULL,                                 -- 'deposit', 'withdrawal', 'transfer_in', 'transfer_out' hoặc 'fee'
  amount     INTEGER NOT NULL,                                 -- số tiền, đơn vị VND, luôn lớn hơn 0 (chiều tiền xem ở txn_type)
  channel    TEXT    NOT NULL,                                 -- kênh: 'branch' (tại quầy), 'atm', 'mobile' hoặc 'internet'
  status     TEXT    NOT NULL                                  -- 'posted' đã hạch toán, 'pending' đang chờ, 'reversed' đã huỷ ngược
);

INSERT INTO branches (branch_id, branch_code, city) VALUES
  (1, 'HN01',  'Ha Noi'),
  (2, 'HN02',  'Ha Noi'),
  (3, 'HCM01', 'Ho Chi Minh'),
  (4, 'DN01',  'Da Nang');

INSERT INTO customers (customer_id, full_name, segment, city, email, joined_on) VALUES
  (101, 'Nguyen Van An',   'retail',  'Ha Noi',      'an.nguyen@example.com',    '2023-02-14'),
  (102, 'Tran Thi Binh',   'premier', 'Ho Chi Minh', 'binh.tran@example.com',    '2022-11-03'),
  (103, 'Le Hoang Cuong',  'retail',  'Da Nang',     NULL,                       '2024-05-20'),
  (104, 'Pham Thu Dung',   'premier', 'Ha Noi',      'dung.pham@example.com',    '2021-07-09'),
  (105, 'Hoang Minh Duc',  'retail',  'Ho Chi Minh', NULL,                       '2025-01-15'),
  (106, 'Vu Thi Hoa',      'retail',  'Ha Noi',      'hoa.vu@example.com',       '2025-08-01'),
  (107, 'Dang Quoc Khanh', 'retail',  'Da Nang',     'khanh.dang@example.com',   '2026-03-10'),
  (108, 'Bui Ngoc Lan',    'premier', 'Ho Chi Minh', NULL,                       '2026-06-22');

INSERT INTO accounts (account_id, customer_id, branch_id, product, balance, opened_on, closed_on) VALUES
  (1001, 101, 1, 'current',       15000000, '2023-02-14', NULL),
  (1002, 101, 1, 'savings',       50000000, '2023-06-01', NULL),
  (1003, 102, 3, 'current',      120000000, '2022-11-03', NULL),
  (1004, 102, 3, 'term_deposit', 500000000, '2023-01-10', NULL),
  (1005, 102, 1, 'savings',              0, '2023-04-01', '2025-04-01'),
  (1006, 103, 4, 'current',        3500000, '2024-05-20', NULL),
  (1007, 104, 2, 'current',       42000000, '2021-07-09', NULL),
  (1008, 104, 1, 'savings',       80000000, '2022-03-15', NULL),
  (1009, 104, 2, 'term_deposit',         0, '2022-07-09', '2025-07-09'),
  (1010, 105, 3, 'current',        8000000, '2025-01-15', NULL),
  (1011, 105, 3, 'savings',              0, '2025-02-01', '2026-02-01'),
  (1012, 106, 2, 'current',        1200000, '2025-08-01', NULL),
  (1013, 108, 3, 'savings',              0, '2026-07-01', '2026-09-30');

INSERT INTO transactions (txn_id, account_id, txn_ts, txn_type, amount, channel, status) VALUES
  (1,  1001, '2026-10-01 08:15:00', 'deposit',       5000000, 'branch',   'posted'),
  (2,  1001, '2026-10-02 12:30:00', 'withdrawal',    2000000, 'atm',      'posted'),
  (3,  1001, '2026-10-03 19:05:00', 'fee',             11000, 'internet', 'posted'),
  (4,  1002, '2026-10-01 09:00:00', 'transfer_in',  10000000, 'mobile',   'posted'),
  (5,  1003, '2026-10-01 10:20:00', 'transfer_out', 25000000, 'internet', 'posted'),
  (6,  1003, '2026-10-02 14:45:00', 'deposit',      40000000, 'branch',   'posted'),
  (7,  1003, '2026-10-04 08:00:00', 'withdrawal',    3000000, 'atm',      'reversed'),
  (8,  1006, '2026-10-02 11:10:00', 'deposit',       2000000, 'mobile',   'posted'),
  (9,  1006, '2026-10-05 16:30:00', 'withdrawal',     500000, 'atm',      'pending'),
  (10, 1007, '2026-10-01 07:50:00', 'transfer_out', 12000000, 'mobile',   'posted'),
  (11, 1007, '2026-10-03 13:15:00', 'transfer_in',   6000000, 'mobile',   'posted'),
  (12, 1008, '2026-10-04 10:00:00', 'deposit',      20000000, 'branch',   'posted'),
  (13, 1010, '2026-10-02 09:40:00', 'deposit',       3000000, 'atm',      'posted'),
  (14, 1010, '2026-10-03 21:00:00', 'transfer_out',  1500000, 'mobile',   'pending'),
  (15, 1010, '2026-10-05 08:30:00', 'fee',             11000, 'internet', 'posted'),
  (16, 1012, '2026-10-04 18:20:00', 'transfer_in',    800000, 'mobile',   'pending'),
  (17, 1002, '2026-10-05 10:10:00', 'transfer_out',  4000000, 'internet', 'posted'),
  (18, 1007, '2026-10-05 15:00:00', 'withdrawal',    5000000, 'branch',   'posted');

-- ============================================================================
-- Bài 1 (SELECT, WHERE nhiều điều kiện, ORDER BY, LIMIT):
-- Tình huống: Phòng kinh doanh muốn xem 3 tài khoản thanh toán hoặc tiết kiệm đang
-- mở có số dư lớn nhất để mời tham gia chương trình ưu đãi.
-- Bảng: accounts
-- Cột kết quả (đúng thứ tự):
--   - account_id
--   - customer_id
--   - product
--   - balance
-- Điều kiện:
--   1) product là 'current' hoặc 'savings' (không lấy 'term_deposit').
--   2) Tài khoản đang mở: closed_on là NULL.
-- Sắp xếp: balance giảm dần; nếu bằng nhau thì account_id tăng dần.
-- Giới hạn: 3 dòng đầu tiên.
-- Lưu ý: AND được tính trước OR; nếu dùng OR thì phải đặt trong ngoặc. Không dùng
-- closed_on = NULL.
-- ============================================================================


-- ============================================================================
-- Bài 2 (COUNT(*), COUNT(col), SUM, MAX, MIN trên toàn bảng):
-- Tình huống: Kiểm toán nội bộ cần một dòng tổng quan về toàn bộ danh mục tài khoản.
-- Bảng: accounts
-- Cột kết quả (đúng thứ tự):
--   - total_accounts = số tài khoản, mọi trạng thái
--   - closed_accounts = số tài khoản đã đóng (closed_on khác NULL)
--   - open_accounts = total_accounts - closed_accounts
--   - total_balance = tổng balance của mọi tài khoản (VND)
--   - max_balance = balance lớn nhất
--   - first_opened_on = ngày mở tài khoản sớm nhất (giá trị nhỏ nhất của opened_on)
-- Điều kiện: không lọc dòng; kết quả có đúng 1 dòng.
-- Sắp xếp: không cần (kết quả chỉ có 1 dòng).
-- Lưu ý: viết một câu SELECT, không GROUP BY, không WHERE; đếm tài khoản đã đóng bằng
-- hàm aggregate thay vì lọc.
-- ============================================================================


-- ============================================================================
-- Bài 3 (GROUP BY và HAVING):
-- Tình huống: CRM muốn tìm khách hàng đang giữ từ 2 tài khoản mở trở lên để mời
-- dùng gói tài khoản kết hợp.
-- Bảng: accounts
-- Cột kết quả (đúng thứ tự):
--   - customer_id
--   - open_accounts = số tài khoản đang mở của khách
--   - total_balance = tổng balance của các tài khoản đang mở của khách (VND)
-- Điều kiện:
--   1) Chỉ tính tài khoản đang mở (closed_on là NULL).
--   2) Chỉ giữ khách có open_accounts lớn hơn hoặc bằng 2.
-- Sắp xếp: total_balance giảm dần.
-- Lưu ý: điều kiện lọc nhóm viết bằng biểu thức aggregate trong HAVING (không dùng
-- alias open_accounts trong HAVING), để chạy được cả trên PostgreSQL.
-- ============================================================================


-- ============================================================================
-- Bài 4 (LEFT JOIN và đếm cả khách không có tài khoản):
-- Tình huống: CRM cần danh sách MỌI khách hàng kèm số tài khoản đang mở, kể cả
-- khách chưa có tài khoản nào hoặc chỉ còn tài khoản đã đóng, để gọi điện kích hoạt lại.
-- Bảng: customers, accounts
-- Cột kết quả (đúng thứ tự):
--   - customer_id
--   - full_name
--   - open_accounts = số tài khoản đang mở (closed_on là NULL) của khách; 0 nếu không có
-- Điều kiện: lấy đủ cả 8 khách hàng, không bỏ khách nào.
-- Sắp xếp: customer_id tăng dần.
-- Lưu ý: vị trí đặt điều kiện closed_on IS NULL (ON hay WHERE) quyết định khách nào
-- bị mất, và COUNT(*) khác COUNT(<một cột của accounts>).
-- ============================================================================


-- ============================================================================
-- Bài 5 (IN với subquery và scalar subquery):
-- Tình huống: Chi nhánh có mã 'HN01' cần danh sách khách hàng (mỗi khách một dòng)
-- đang có ít nhất một tài khoản mở do chi nhánh này quản lý.
-- Bảng: customers, accounts, branches
-- Cột kết quả (đúng thứ tự):
--   - customer_id
--   - full_name
--   - segment
-- Điều kiện:
--   1) Tài khoản phải đang mở (closed_on là NULL).
--   2) Chi nhánh xác định theo branch_code = 'HN01'; không gõ cứng branch_id.
--   3) Mỗi khách chỉ xuất hiện một lần dù có nhiều tài khoản ở chi nhánh này.
-- Sắp xếp: customer_id tăng dần.
-- Lưu ý: gợi ý dùng customer_id IN (subquery trên accounts), trong đó branch_id lấy
-- bằng một scalar subquery trên branches. JOIN thẳng ba bảng sẽ lặp khách có hai
-- tài khoản ở HN01.
-- ============================================================================


-- ============================================================================
-- Bài 6 (Debug GROUP BY và bare column):
-- Tình huống: Ban chi nhánh cần tổng số dư đang mở của từng khách hàng tại từng chi
-- nhánh. Câu query nháp của đồng nghiệp trả về 0 dòng; sửa xong lỗi đó thì nó vẫn
-- gộp sai khách có tài khoản ở hai chi nhánh. Hãy viết lại cho đúng.
-- Bảng: accounts, branches
-- Cột kết quả (đúng thứ tự):
--   - customer_id
--   - branch_code
--   - account_count = số tài khoản đang mở của khách tại chi nhánh đó
--   - total_balance = tổng balance của các tài khoản đó (VND)
-- Điều kiện: chỉ tính tài khoản đang mở (closed_on là NULL).
-- Sắp xếp: customer_id tăng dần, rồi branch_code tăng dần.
-- Lưu ý: grain kết quả là "1 dòng = 1 khách hàng tại 1 chi nhánh"; tổng total_balance
-- của mọi dòng phải bằng 819700000. Viết sao cho chạy được cả trên PostgreSQL.
-- Câu query nháp:
--
-- SELECT a.customer_id,
--        b.branch_code,
--        COUNT(*)       AS account_count,
--        SUM(a.balance) AS total_balance
-- FROM accounts a
-- JOIN branches b ON b.branch_id = a.branch_id
-- WHERE a.closed_on = NULL
-- GROUP BY a.customer_id
-- ORDER BY a.customer_id;
--
-- Hãy viết lại câu query hoàn chỉnh, sửa hết các lỗi trên.
-- ============================================================================
