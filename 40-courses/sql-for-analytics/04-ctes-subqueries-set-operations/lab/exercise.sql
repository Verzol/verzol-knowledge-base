-- Lab 04: Subqueries, CTEs (WITH) và Set Operations (UNION ALL, EXCEPT)
--
-- Bối cảnh: Bạn là data analyst của nhóm đối soát (reconciliation) tại một cổng thanh
-- toán số. Sổ cái của cổng ghi giao dịch (gateway_txns) và hoàn tiền (refunds); ngân hàng
-- gửi về file quyết toán (bank_settlements) cho 5 merchant (merchant_accounts). Bạn cần
-- tổng hợp nhiều bước bằng CTE và tìm chênh lệch giữa hai nguồn bằng EXCEPT.
--
-- Quy ước dữ liệu: tiền tính bằng VND (số nguyên). Ngân hàng quyết toán nguyên số tiền
-- của từng giao dịch thành công; hoàn tiền và phí KHÔNG nằm trong file quyết toán.
-- Dữ liệu giả lập, đã ẩn danh hoàn toàn. Hãy xem dữ liệu trước khi làm, ví dụ:
--   SELECT * FROM gateway_txns;
--   SELECT * FROM bank_settlements;
--
-- Mỗi bài viết bằng MỘT câu lệnh (một WITH ... SELECT được tính là một câu lệnh);
-- kết quả của SELECT cuối cùng là đáp án. Không dùng CREATE TEMP TABLE.
-- Chạy được trên SQLite 3, PostgreSQL và DuckDB:
--   SQLite:     sqlite3 lab04.db < exercise.sql
--   PostgreSQL: psql -d <db> -f exercise.sql
--   DuckDB:     duckdb lab04.duckdb < exercise.sql
-- Tự viết câu lệnh SQL dưới mỗi đề bài trước khi đối chiếu với solution.sql.

DROP TABLE IF EXISTS bank_settlements;
DROP TABLE IF EXISTS refunds;
DROP TABLE IF EXISTS gateway_txns;
DROP TABLE IF EXISTS merchant_accounts;

-- Bảng merchant_accounts: mỗi dòng là một merchant có tài khoản trên cổng thanh toán.
CREATE TABLE merchant_accounts (
  merchant_id   INTEGER      PRIMARY KEY,  -- mã merchant: 10, 20, 30, 40, 50
  merchant_name VARCHAR(100) NOT NULL,     -- tên merchant
  category      VARCHAR(30)  NOT NULL      -- ngành: 'education', 'retail', 'travel', 'utilities', 'software'
);

-- Bảng gateway_txns: mỗi dòng là một giao dịch thanh toán được cổng ghi vào sổ cái.
CREATE TABLE gateway_txns (
  txn_id      VARCHAR(10) PRIMARY KEY,     -- mã giao dịch của cổng, 'T001' đến 'T011'
  merchant_id INTEGER     NOT NULL REFERENCES merchant_accounts (merchant_id), -- merchant nhận tiền
  txn_date    DATE        NOT NULL,        -- ngày giao dịch (YYYY-MM-DD)
  amount      INTEGER     NOT NULL,        -- số tiền giao dịch (VND)
  status      VARCHAR(20) NOT NULL         -- 'captured' đã thu tiền thành công, 'failed' thất bại (không thu tiền)
);

-- Bảng refunds: mỗi dòng là MỘT lần hoàn tiền; một giao dịch có thể được hoàn nhiều lần (hoàn từng phần).
CREATE TABLE refunds (
  refund_id     INTEGER     PRIMARY KEY,   -- mã lần hoàn tiền, 1 đến 5
  txn_id        VARCHAR(10) NOT NULL REFERENCES gateway_txns (txn_id), -- giao dịch gốc được hoàn
  refund_amount INTEGER     NOT NULL,      -- số tiền hoàn của lần này (VND, số dương)
  refunded_on   DATE        NOT NULL       -- ngày hoàn tiền (YYYY-MM-DD)
);

-- Bảng bank_settlements: mỗi dòng là một dòng trong file quyết toán ngân hàng gửi về.
CREATE TABLE bank_settlements (
  settle_line_id INTEGER     PRIMARY KEY,  -- số thứ tự dòng trong file quyết toán, 1 đến 11
  txn_ref        VARCHAR(10),              -- mã giao dịch của cổng mà ngân hàng ghi kèm; NULL nếu ngân hàng không ghi được mã tham chiếu
  merchant_id    INTEGER     NOT NULL,     -- merchant được quyết toán
  value_date     DATE        NOT NULL,     -- ngày tiền về tài khoản merchant (YYYY-MM-DD)
  settled_amount INTEGER     NOT NULL      -- số tiền ngân hàng quyết toán (VND)
);

INSERT INTO merchant_accounts (merchant_id, merchant_name, category) VALUES
  (10, 'BrightStep English', 'education'),
  (20, 'UrbanMart Retail',   'retail'),
  (30, 'SkyLine Travel',     'travel'),
  (40, 'MetroPower Billing', 'utilities'),
  (50, 'CloudBox SaaS',      'software');

INSERT INTO gateway_txns (txn_id, merchant_id, txn_date, amount, status) VALUES
  ('T001', 10, '2026-11-02', 1500000, 'captured'),
  ('T002', 10, '2026-11-02', 1500000, 'captured'),
  ('T003', 10, '2026-11-03',  900000, 'captured'),
  ('T004', 20, '2026-11-02',  640000, 'captured'),
  ('T005', 20, '2026-11-03', 1200000, 'captured'),
  ('T006', 20, '2026-11-03',  350000, 'failed'),
  ('T007', 30, '2026-11-02', 4800000, 'captured'),
  ('T008', 30, '2026-11-04', 2600000, 'captured'),
  ('T009', 40, '2026-11-03',  410000, 'captured'),
  ('T010', 40, '2026-11-04',  410000, 'captured'),
  ('T011', 20, '2026-11-04',  860000, 'captured');

INSERT INTO refunds (refund_id, txn_id, refund_amount, refunded_on) VALUES
  (1, 'T004',  120000, '2026-11-05'),
  (2, 'T004',  120000, '2026-11-05'),
  (3, 'T005',  200000, '2026-11-05'),
  (4, 'T007',  800000, '2026-11-06'),
  (5, 'T008', 2600000, '2026-11-06');

INSERT INTO bank_settlements (settle_line_id, txn_ref, merchant_id, value_date, settled_amount) VALUES
  (1,  'T001', 10, '2026-11-03', 1500000),
  (2,  'T002', 10, '2026-11-03', 1500000),
  (3,  'T003', 10, '2026-11-04',  900000),
  (4,  'T004', 20, '2026-11-03',  640000),
  (5,  'T005', 20, '2026-11-04', 1020000),
  (6,  'T007', 30, '2026-11-03', 4800000),
  (7,  'T007', 30, '2026-11-03', 4800000),
  (8,  'T008', 30, '2026-11-05', 2600000),
  (9,  'T009', 40, '2026-11-04',  410000),
  (10, NULL,   40, '2026-11-05',  410000),
  (11, 'T011', 20, '2026-11-05',  860000);

-- ============================================================================
-- Bài 1 (Correlated subquery hay CTE + JOIN):
-- Tình huống: Đội rủi ro muốn xem các giao dịch thành công có số tiền lớn hơn mức
-- trung bình của chính merchant đó.
-- Bảng: gateway_txns
-- Cột kết quả (đúng thứ tự): txn_id, merchant_id, amount, merchant_avg_amount
--   - merchant_avg_amount = AVG(amount) của các giao dịch 'captured' cùng merchant_id.
-- Điều kiện:
--   1) Chỉ xét giao dịch có status = 'captured' (cả ở dòng kết quả lẫn khi tính trung bình).
--   2) amount lớn hơn hẳn (>) merchant_avg_amount; bằng trung bình thì không lấy.
-- Sắp xếp: merchant_id tăng dần, rồi txn_id tăng dần.
-- Lưu ý: dùng AVG để tính trung bình. Có thể viết bằng correlated subquery, nhưng
-- thử viết bằng một CTE tính trung bình theo merchant rồi JOIN lại.
-- ============================================================================


-- ============================================================================
-- Bài 2 (Pre-aggregation trong CTE để chặn fan-out):
-- Tình huống: Báo cáo doanh thu ròng theo merchant cho ban điều hành, gồm cả merchant
-- chưa phát sinh giao dịch.
-- Bảng: merchant_accounts, gateway_txns, refunds
-- Cột kết quả (đúng thứ tự):
--   - merchant_id, merchant_name
--   - captured_amount = tổng amount của giao dịch 'captured' của merchant (0 nếu không có)
--   - refunded_amount = tổng refund_amount của mọi lần hoàn tiền thuộc giao dịch của
--     merchant (0 nếu không có)
--   - net_amount = captured_amount - refunded_amount
-- Điều kiện: lấy đủ cả 5 merchant trong merchant_accounts, kể cả merchant không có
-- giao dịch hay hoàn tiền nào.
-- Sắp xếp: merchant_id tăng dần.
-- Lưu ý: giao dịch T004 có HAI lần hoàn tiền. Nếu nối thẳng gateway_txns với refunds
-- rồi mới SUM, tiền của T004 bị cộng hai lần.
-- ============================================================================


-- ============================================================================
-- Bài 3 (UNION ALL và bẫy UNION gộp mất dòng hợp lệ):
-- Tình huống: Kế toán cần dòng tiền ròng theo ngày, gộp tiền thu (dương) và tiền hoàn
-- (âm) thành một sổ cái chuyển động tiền.
-- Bảng: gateway_txns, refunds
-- Cột kết quả (đúng thứ tự):
--   - movement_date = txn_date với tiền thu, refunded_on với tiền hoàn
--   - movement_count = số chuyển động tiền trong ngày (mỗi giao dịch 'captured' là 1,
--     mỗi lần hoàn tiền là 1)
--   - net_amount = tổng tiền trong ngày, tiền thu tính dương (+amount), tiền hoàn tính
--     âm (-refund_amount)
-- Điều kiện: tiền thu chỉ lấy giao dịch status = 'captured'; tiền hoàn lấy mọi dòng
-- trong refunds.
-- Sắp xếp: movement_date tăng dần.
-- Lưu ý: gợi ý dựng một CTE movements với các cột merchant_id, movement_date,
-- movement_type ('payment' hoặc 'refund'), amount. Hai giao dịch T001 và T002 giống
-- hệt nhau trên các cột này, hai lần hoàn tiền của T004 cũng vậy: không được làm mất dòng nào.
-- ============================================================================


-- ============================================================================
-- Bài 4 (Đối soát hai chiều bằng EXCEPT):
-- Tình huống: Lập báo cáo chênh lệch giữa sổ cái của cổng và file quyết toán ngân hàng,
-- so sánh theo từng dòng (mã tham chiếu, merchant, số tiền).
-- Bảng: gateway_txns, bank_settlements
-- Cột kết quả (đúng thứ tự):
--   - side = 'missing_in_bank' cho dòng có ở gateway mà không có ở ngân hàng;
--     'missing_in_gateway' cho dòng có ở ngân hàng mà không có ở gateway
--   - txn_ref = txn_id (phía gateway) hoặc txn_ref (phía ngân hàng), giữ nguyên NULL
--   - merchant_id
--   - amount = amount (phía gateway) hoặc settled_amount (phía ngân hàng)
-- Điều kiện:
--   1) Phía gateway chỉ lấy giao dịch status = 'captured'.
--   2) Hai dòng được coi là khớp khi trùng CẢ BA giá trị (txn_ref, merchant_id, amount);
--      lệch số tiền cũng là chênh lệch.
--   3) Dòng ngân hàng có txn_ref NULL vẫn phải xuất hiện nếu không khớp.
-- Sắp xếp: side tăng dần, rồi merchant_id tăng dần, rồi amount tăng dần.
-- Lưu ý: thử nghĩ xem vì sao "txn_id NOT IN (SELECT txn_ref FROM bank_settlements)"
-- lại trả về 0 dòng trên bộ dữ liệu này.
-- ============================================================================


-- ============================================================================
-- Bài 5 (Bắt dòng quyết toán trùng: giả lập EXCEPT ALL trên SQLite):
-- Tình huống: Ngân hàng có thể quyết toán trùng một giao dịch. EXCEPT ở Bài 4 không
-- thấy lỗi này vì nó khử trùng lặp. Hãy liệt kê mọi khoá mà ngân hàng có NHIỀU dòng
-- hơn gateway.
-- Bảng: gateway_txns, bank_settlements
-- Cột kết quả (đúng thứ tự):
--   - txn_ref, merchant_id, amount: khoá so khớp lấy từ phía ngân hàng
--     (txn_ref, merchant_id, settled_amount AS amount)
--   - bank_lines = số dòng ngân hàng có đúng khoá đó
--   - gateway_lines = số giao dịch 'captured' của gateway có đúng khoá đó
--     (txn_id = txn_ref, cùng merchant_id, cùng amount); 0 nếu không có
--   - extra_lines = bank_lines - gateway_lines
-- Điều kiện: chỉ giữ khoá có extra_lines > 0.
-- Sắp xếp: merchant_id tăng dần, rồi amount tăng dần.
-- Lưu ý: SQLite không hỗ trợ EXCEPT ALL. Hãy đếm COUNT(*) theo khoá ở từng nguồn trong
-- CTE rồi so hai bản đếm. Dòng có txn_ref NULL phải được giữ lại.
-- ============================================================================


-- ============================================================================
-- Bài 6 (Debug báo cáo đối soát theo merchant bị chasm trap):
-- Tình huống: Báo cáo tổng hợp đối soát theo merchant đang cho số liệu phình to và
-- thiếu merchant. Hãy viết lại cho đúng yêu cầu.
-- Bảng: merchant_accounts, gateway_txns, bank_settlements
-- Cột kết quả (đúng thứ tự):
--   - merchant_id, merchant_name
--   - gateway_captured = tổng amount của giao dịch 'captured' của merchant (0 nếu không có)
--   - bank_settled = tổng settled_amount của mọi dòng quyết toán của merchant (0 nếu không có)
--   - settlement_gap = gateway_captured - bank_settled
--   - recon_status:
--       + 'no_activity' nếu gateway_captured = 0 và bank_settled = 0
--       + 'matched' nếu gateway_captured = bank_settled (và không thuộc trường hợp trên)
--       + 'investigate' cho các trường hợp còn lại
-- Điều kiện: lấy đủ cả 5 merchant trong merchant_accounts.
-- Sắp xếp: merchant_id tăng dần.
-- Lưu ý: so sánh kết quả của merchant 40 với Bài 4: tổng khớp không có nghĩa là
-- từng dòng khớp.
-- Câu query nháp: đang mắc nhiều lỗi (nhân bản dòng, lọc trạng thái, thiếu merchant,
-- CASE WHEN), xem bên dưới.
--
-- SELECT m.merchant_id,
--        m.merchant_name,
--        SUM(t.amount) AS gateway_captured,
--        SUM(b.settled_amount) AS bank_settled,
--        SUM(t.amount) - SUM(b.settled_amount) AS settlement_gap,
--        CASE WHEN SUM(t.amount) = SUM(b.settled_amount) THEN 'matched'
--             ELSE 'investigate' END AS recon_status
-- FROM merchant_accounts m
-- JOIN gateway_txns t     ON t.merchant_id = m.merchant_id
-- JOIN bank_settlements b ON b.merchant_id = m.merchant_id
-- GROUP BY m.merchant_id, m.merchant_name
-- ORDER BY m.merchant_id;
--
-- Hãy viết lại câu query hoàn chỉnh, sửa hết các lỗi trên.
-- ============================================================================
