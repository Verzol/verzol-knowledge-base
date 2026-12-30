-- Lab 05: Window Functions và Framing (OVER, PARTITION BY, ROWS vs RANGE)
--
-- Bối cảnh: Bạn là data analyst của khối ngân hàng bán lẻ. Ngân hàng theo dõi
-- 6 tài khoản thanh toán ở hai chi nhánh HN01 và HCM01, với 19 giao dịch từ
-- tháng 8 đến tháng 10/2026 (dữ liệu giả lập, đã ẩn danh). Các bài dùng bảng
-- account_txns (giao dịch) và accounts (tài khoản, để biết chi nhánh).
--
-- Viết cho SQLite 3.25+ (có window function và mệnh đề WINDOW; bản 3.49 có sẵn
-- trong Python). Chỉ cần 3.28+ nếu bạn tự dùng GROUPS, EXCLUDE hoặc RANGE có
-- offset, lab không dùng tới. Cũng chạy trên PostgreSQL và DuckDB, trừ hàm tách
-- tháng ở Bài 5 (xem Lưu ý của bài đó).
--   SQLite:     sqlite3 lab05.db < exercise.sql
-- Xem dữ liệu trước khi làm: SELECT * FROM account_txns ORDER BY txn_id;
-- Mỗi bài chỉ cần MỘT câu lệnh SQL (có thể bắt đầu bằng WITH). SQLite KHÔNG có
-- QUALIFY: muốn lọc theo kết quả window function, hãy bọc trong CTE.

DROP TABLE IF EXISTS account_txns;
DROP TABLE IF EXISTS accounts;

-- Bảng accounts: mỗi dòng là một tài khoản thanh toán của khách hàng cá nhân.
CREATE TABLE accounts (
  account_id  INTEGER PRIMARY KEY,         -- mã tài khoản: 101, 102, 103 (HN01) và 201, 202, 203 (HCM01)
  branch_code VARCHAR(10) NOT NULL,        -- chi nhánh mở tài khoản: 'HN01' hoặc 'HCM01'
  segment     VARCHAR(20) NOT NULL,        -- phân khúc khách hàng: 'retail' hoặc 'priority'
  opened_on   DATE        NOT NULL         -- ngày mở tài khoản, dạng 'YYYY-MM-DD'
);

-- Bảng account_txns: mỗi dòng là một giao dịch đã hạch toán vào một tài khoản.
CREATE TABLE account_txns (
  txn_id     INTEGER     PRIMARY KEY,      -- mã giao dịch, 7001 đến 7019, tăng dần theo thứ tự hạch toán
  account_id INTEGER     NOT NULL REFERENCES accounts (account_id), -- tài khoản phát sinh giao dịch
  txn_date   DATE        NOT NULL,         -- ngày giao dịch 'YYYY-MM-DD'; một ngày có thể có nhiều giao dịch
  txn_type   VARCHAR(20) NOT NULL,         -- loại: 'deposit' (nạp tiền), 'withdrawal' (rút tiền), 'fee' (phí dịch vụ)
  amount     INTEGER     NOT NULL          -- số tiền VND có dấu: dương là tiền vào, âm là tiền ra; bảng không có NULL
);

INSERT INTO accounts (account_id, branch_code, segment, opened_on) VALUES
  (101, 'HN01',  'retail',   '2026-08-01'),
  (102, 'HN01',  'priority', '2026-08-05'),
  (103, 'HN01',  'retail',   '2026-08-28'),
  (201, 'HCM01', 'retail',   '2026-08-18'),
  (202, 'HCM01', 'priority', '2026-08-22'),
  (203, 'HCM01', 'retail',   '2026-10-09');

INSERT INTO account_txns (txn_id, account_id, txn_date, txn_type, amount) VALUES
  (7001, 101, '2026-08-03', 'deposit',    10000000),
  (7002, 101, '2026-08-15', 'withdrawal', -2000000),
  (7003, 101, '2026-09-05', 'deposit',     3000000),
  (7004, 101, '2026-09-05', 'withdrawal', -1500000),
  (7005, 101, '2026-09-05', 'fee',          -20000),
  (7006, 101, '2026-10-02', 'withdrawal', -4000000),
  (7007, 102, '2026-08-10', 'deposit',     5000000),
  (7008, 102, '2026-09-12', 'deposit',     3000000),
  (7009, 102, '2026-10-20', 'withdrawal', -1000000),
  (7010, 102, '2026-10-20', 'deposit',     2000000),
  (7011, 103, '2026-09-01', 'deposit',     8000000),
  (7012, 103, '2026-10-05', 'withdrawal',  -500000),
  (7013, 201, '2026-08-20', 'deposit',     6000000),
  (7014, 201, '2026-10-08', 'deposit',     2000000),
  (7015, 201, '2026-10-08', 'withdrawal', -3000000),
  (7016, 202, '2026-08-25', 'deposit',     4000000),
  (7017, 202, '2026-10-15', 'deposit',     4000000),
  (7018, 202, '2026-10-30', 'fee',          -20000),
  (7019, 203, '2026-10-11', 'deposit',     3000000);

-- ============================================================================
-- Bài 1 (PARTITION BY giữ nguyên grain, WHERE chạy trước window):
-- Tình huống: Màn hình chi tiết giao dịch của chi nhánh HCM01 cần hiện từng giao
-- dịch kèm tổng ròng và số giao dịch của tài khoản đó, cùng tổng ròng cả chi nhánh.
-- Bảng: account_txns, accounts
-- Cột kết quả (đúng thứ tự):
--   - txn_id, account_id, txn_date, amount
--   - account_net = tổng amount của mọi giao dịch cùng account_id
--   - account_txn_count = số giao dịch của cùng account_id
--   - branch_net = tổng amount của mọi giao dịch trong kết quả (cả chi nhánh HCM01)
-- Điều kiện: chỉ giao dịch của các tài khoản có branch_code = 'HCM01'.
-- Sắp xếp: txn_id tăng dần.
-- Lưu ý: kết quả phải giữ đủ từng giao dịch (không gộp dòng bằng GROUP BY).
-- ============================================================================


-- ============================================================================
-- Bài 2 (Running balance: ROWS so với RANGE mặc định khi trùng ngày):
-- Tình huống: Sao kê tài khoản 101 cần hai con số trên mỗi dòng: số dư ngay sau
-- giao dịch đó, và số dư cuối ngày của ngày giao dịch đó.
-- Bảng: account_txns
-- Cột kết quả (đúng thứ tự):
--   - txn_id, txn_date, txn_type, amount
--   - running_balance = tổng amount từ giao dịch đầu tiên tới đúng giao dịch hiện
--     tại, xét theo thứ tự txn_date rồi txn_id (giao dịch cùng ngày cộng lần lượt)
--   - day_end_balance = tổng amount của mọi giao dịch có txn_date nhỏ hơn hoặc bằng
--     txn_date của dòng hiện tại (mọi dòng cùng ngày có cùng giá trị)
-- Điều kiện: account_id = 101.
-- Sắp xếp: txn_date tăng dần, rồi txn_id tăng dần.
-- Lưu ý: ngày 2026-09-05 có 3 giao dịch. Hãy viết frame tường minh cho
-- running_balance; day_end_balance có thể dùng frame mặc định của cửa sổ chỉ
-- ORDER BY txn_date.
-- ============================================================================


-- ============================================================================
-- Bài 3 (ROW_NUMBER, RANK, DENSE_RANK khi có giá trị hoà):
-- Tình huống: Ban bán lẻ xếp hạng tài khoản trong từng chi nhánh theo tổng tiền
-- nạp để chọn khách hàng nhận ưu đãi.
-- Bảng: account_txns, accounts
-- Cột kết quả (đúng thứ tự):
--   - branch_code, account_id
--   - total_deposit = tổng amount của các giao dịch txn_type = 'deposit' của tài khoản
--   - row_num = ROW_NUMBER trong chi nhánh, theo total_deposit giảm dần, hoà thì
--     account_id tăng dần
--   - rnk = RANK trong chi nhánh, theo total_deposit giảm dần (không thêm tie-breaker)
--   - dense_rnk = DENSE_RANK trong chi nhánh, theo total_deposit giảm dần (không thêm tie-breaker)
-- Điều kiện: chỉ tính giao dịch txn_type = 'deposit'; mỗi tài khoản một dòng.
-- Sắp xếp: branch_code tăng dần, rồi row_num tăng dần.
-- ============================================================================


-- ============================================================================
-- Bài 4 (Top-1 mỗi nhóm qua CTE, bẫy RANK khi trùng ngày):
-- Tình huống: Bộ phận chăm sóc khách hàng cần biết giao dịch gần nhất của từng tài
-- khoản và số dư hiện tại của tài khoản đó.
-- Bảng: account_txns
-- Cột kết quả (đúng thứ tự):
--   - account_id, txn_id, txn_date, txn_type, amount (của giao dịch gần nhất)
--   - current_balance = tổng amount của TẤT CẢ giao dịch của tài khoản
-- Điều kiện:
--   1) Mỗi tài khoản đúng MỘT dòng: giao dịch có txn_date lớn nhất; nếu nhiều giao
--      dịch cùng ngày lớn nhất thì lấy giao dịch có txn_id lớn nhất.
--   2) current_balance phải tính trên mọi giao dịch, không chỉ giao dịch gần nhất.
-- Sắp xếp: account_id tăng dần.
-- Lưu ý: SQLite không cho đặt window function trong WHERE và không có QUALIFY.
-- ============================================================================


-- ============================================================================
-- Bài 5 (LAG và LEAD so sánh tháng trước / tháng sau, bẫy tháng bị khuyết):
-- Tình huống: Báo cáo dòng tiền ròng theo tháng của từng chi nhánh, so với tháng
-- có giao dịch liền trước, và ghi kèm tháng có giao dịch kế tiếp.
-- Bảng: account_txns, accounts
-- Cột kết quả (đúng thứ tự):
--   - branch_code
--   - txn_month = tháng giao dịch dạng 'YYYY-MM' (7 ký tự đầu của txn_date)
--   - net_flow = tổng amount của chi nhánh trong tháng đó
--   - prev_txn_month = txn_month của dòng tháng đứng TRƯỚC trong cùng chi nhánh
--     (LAG); NULL nếu là tháng đầu tiên của chi nhánh
--   - prev_net_flow = net_flow của dòng tháng đứng TRƯỚC trong cùng chi nhánh;
--     NULL nếu là tháng đầu tiên
--   - mom_change = net_flow - prev_net_flow; NULL nếu là tháng đầu tiên
--   - next_txn_month = txn_month của dòng tháng đứng SAU trong cùng chi nhánh
--     (LEAD); NULL nếu là tháng cuối cùng của chi nhánh
-- Điều kiện: dùng mọi giao dịch; mỗi cặp (branch_code, txn_month) một dòng.
-- Sắp xếp: branch_code tăng dần, rồi txn_month tăng dần.
-- Lưu ý:
--   - "Tháng liền trước / kế tiếp" ở đây là dòng tháng có giao dịch, không tự
--     sinh tháng trống. Quan sát prev_txn_month và next_txn_month của HCM01 để
--     thấy bẫy này.
--   - Tách tháng trên SQLite: substr(txn_date, 1, 7). PostgreSQL: to_char(txn_date,
--     'YYYY-MM'); DuckDB: strftime(txn_date, '%Y-%m').
-- ============================================================================


-- ============================================================================
-- Bài 6 (Debug FIRST_VALUE / LAST_VALUE và lọc theo window function):
-- Tình huống: Báo cáo vòng đời tài khoản cần, cho mỗi tài khoản, ngày và số tiền
-- của giao dịch đầu tiên và giao dịch cuối cùng. Câu query nháp dưới đây báo lỗi,
-- và kể cả khi bỏ dòng WHERE thì số liệu vẫn sai. Hãy viết lại cho đúng.
-- Bảng: account_txns
-- Cột kết quả (đúng thứ tự):
--   - account_id
--   - txn_count = tổng số giao dịch của tài khoản (không phải đếm cộng dồn)
--   - first_txn_date, opening_amount = txn_date và amount của giao dịch đầu tiên
--   - last_txn_date, last_amount = txn_date và amount của giao dịch cuối cùng
-- Điều kiện:
--   1) "Đầu tiên" và "cuối cùng" xét theo thứ tự txn_date rồi txn_id (giao dịch
--      cùng ngày thì txn_id nhỏ hơn xảy ra trước).
--   2) Mỗi tài khoản đúng MỘT dòng.
-- Sắp xếp: account_id tăng dần.
-- Câu query nháp:
--
-- SELECT account_id,
--        COUNT(*) OVER (PARTITION BY account_id ORDER BY txn_date) AS txn_count,
--        FIRST_VALUE(txn_date) OVER (PARTITION BY account_id ORDER BY txn_date) AS first_txn_date,
--        FIRST_VALUE(amount)   OVER (PARTITION BY account_id ORDER BY txn_date) AS opening_amount,
--        LAST_VALUE(txn_date)  OVER (PARTITION BY account_id ORDER BY txn_date) AS last_txn_date,
--        LAST_VALUE(amount)    OVER (PARTITION BY account_id ORDER BY txn_date) AS last_amount
-- FROM account_txns
-- WHERE ROW_NUMBER() OVER (PARTITION BY account_id ORDER BY txn_date) = 1;
--
-- Hãy viết lại câu query hoàn chỉnh, sửa hết các lỗi.
-- ============================================================================
