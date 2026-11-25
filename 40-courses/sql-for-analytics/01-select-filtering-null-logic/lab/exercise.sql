-- Lab 01: SELECT, Filtering, Logical Order và NULL Logic
--
-- Bối cảnh: Bạn là data analyst của một cổng thanh toán số. Cổng xử lý đơn thanh
-- toán cho 5 merchant (đơn vị bán hàng) qua ba kênh: app, web và qr_pos (quét QR
-- tại quầy). Tiền tính bằng VND. Dữ liệu giả lập, đã ẩn danh hoàn toàn.
-- Cả 6 bài chỉ dùng bảng payment_orders (12 đơn, mã 1001 đến 1012). Hãy xem toàn
-- bộ dữ liệu trước khi làm: SELECT * FROM payment_orders;
--
-- Chạy được trên SQLite 3, PostgreSQL và DuckDB:
--   SQLite:     sqlite3 lab01.db < exercise.sql
--   PostgreSQL: psql -d <db> -f exercise.sql
--   DuckDB:     duckdb lab01.duckdb < exercise.sql
-- Tự viết câu lệnh SQL dưới mỗi đề bài trước khi đối chiếu với solution.sql.

DROP TABLE IF EXISTS payment_orders;
DROP TABLE IF EXISTS merchants;

-- Bảng merchants: mỗi dòng là một merchant đang dùng cổng thanh toán.
CREATE TABLE merchants (
  merchant_id   INTEGER PRIMARY KEY,           -- mã merchant: 10, 20, 30, 40, 50
  merchant_code VARCHAR(20)  NOT NULL UNIQUE,  -- mã viết tắt, ví dụ 'MCH-EDU'
  merchant_name VARCHAR(100) NOT NULL,         -- tên merchant
  category      VARCHAR(30)  NOT NULL,         -- ngành: education, retail, travel, utilities, software
  onboarded_on  DATE         NOT NULL          -- ngày bắt đầu dùng cổng thanh toán
);

-- Bảng payment_orders: mỗi dòng là một đơn thanh toán đi qua cổng.
CREATE TABLE payment_orders (
  order_id        INTEGER     PRIMARY KEY,     -- mã đơn, 1001 đến 1012
  customer_id     INTEGER     NOT NULL,        -- mã khách hàng trả tiền
  merchant_id     INTEGER     NOT NULL REFERENCES merchants (merchant_id), -- merchant nhận tiền
  channel         VARCHAR(20) NOT NULL,        -- kênh: 'app', 'web' hoặc 'qr_pos'
  promo_code      VARCHAR(30),                 -- mã khuyến mãi; NULL nếu đơn không dùng mã
  status          VARCHAR(20),                 -- 'settled' đã thanh toán, 'pending' đang chờ, 'refunded' đã hoàn tiền, 'cancelled' đã huỷ; NULL nếu chưa ghi nhận trạng thái
  gross_amount    INTEGER     NOT NULL,        -- giá trị đơn trước giảm giá (VND)
  discount_amount INTEGER,                     -- số tiền được giảm (VND); NULL nếu không có thông tin giảm giá
  fee_bps         INTEGER     NOT NULL,        -- phí cổng thanh toán theo basis points: 100 bps = 1%
  created_at      TIMESTAMP   NOT NULL         -- thời điểm tạo đơn
);

INSERT INTO merchants (merchant_id, merchant_code, merchant_name, category, onboarded_on) VALUES
  (10, 'MCH-EDU', 'BrightStep English', 'education', '2025-03-15'),
  (20, 'MCH-RET', 'UrbanMart Retail',   'retail',    '2025-06-01'),
  (30, 'MCH-TRV', 'SkyLine Travel',     'travel',    '2025-09-10'),
  (40, 'MCH-UTL', 'MetroPower Billing', 'utilities', '2026-01-20'),
  (50, 'MCH-SUB', 'CloudBox SaaS',      'software',  '2026-04-05');

INSERT INTO payment_orders (
  order_id, customer_id, merchant_id, channel, promo_code,
  status, gross_amount, discount_amount, fee_bps, created_at
) VALUES
  (1001, 501, 10, 'app',    'WELCOME10', 'settled',   2000000, 200000, 150, '2026-09-30 22:10:00'),
  (1002, 502, 20, 'web',    NULL,        'settled',    800000, NULL,   125, '2026-10-01 09:15:00'),
  (1003, 503, 10, 'app',    'VIP_2026',  'settled',   3200000, 400000, 150, '2026-10-01 14:30:00'),
  (1004, 501, 30, 'web',    'VIPX2026',  'pending',   1600000, NULL,   225, '2026-10-01 14:30:00'),
  (1005, 504, 20, 'qr_pos', NULL,        'refunded',   500000, 0,       75, '2026-10-02 10:20:00'),
  (1006, 505, 40, 'app',    NULL,        NULL,        1200000, NULL,    50, '2026-10-02 18:45:00'),
  (1007, 502, 50, 'web',    'VIP_2026',  'settled',    600000, 30000,  150, '2026-10-02 23:50:00'),
  (1008, 506, 30, 'app',    'VIP_2026',  'settled',   4000000, 600000, 225, '2026-10-03 00:00:00'),
  (1009, 503, 40, 'qr_pos', NULL,        'cancelled',  300000, NULL,     0, '2026-10-03 11:05:00'),
  (1010, 507, 10, 'web',    'FLASH50',   NULL,        2400000, 180000, 150, '2026-10-03 16:40:00'),
  (1011, 504, 50, 'app',    NULL,        'settled',    400000, 0,      125, '2026-10-04 08:30:00'),
  (1012, 505, 20, 'qr_pos', 'VIP_FALL',  'refunded',  1000000, 125000,  75, '2026-10-04 19:00:00');

-- ============================================================================
-- Bài 1 (Chiếu cột tính toán & phân trang tất định có Tie-Breaker):
-- Tình huống: Màn hình "Đơn gần nhất" cần hiện 4 đơn mới nhất đã thanh toán
-- hoặc đang chờ, kèm số tiền thực thu của mỗi đơn.
-- Bảng: payment_orders
-- Cột kết quả (đúng thứ tự): order_id, customer_id, channel, created_at, net_amount
--   - net_amount = gross_amount - COALESCE(discount_amount, 0), tức là đơn có
--     discount_amount NULL được coi như không giảm giá.
-- Điều kiện: status là 'settled' hoặc 'pending'.
-- Sắp xếp: created_at mới nhất trước; nếu trùng created_at thì order_id lớn hơn đứng trước.
-- Giới hạn: chỉ lấy 4 dòng đầu tiên (trang 1).
-- ============================================================================


-- ============================================================================
-- Bài 2 (Bẫy NULL khi lọc khác <> và độ ưu tiên AND / OR):
-- Tình huống: Đội vận hành đối soát các đơn trên hai kênh 'web' và 'qr_pos',
-- trừ những đơn đã hoàn tiền.
-- Bảng: payment_orders
-- Cột kết quả (đúng thứ tự): order_id, channel, status, gross_amount
-- Điều kiện:
--   - channel là 'web' hoặc 'qr_pos'.
--   - status khác 'refunded'. Đơn chưa có trạng thái (status IS NULL) trên hai
--     kênh này PHẢI được giữ lại.
-- Sắp xếp: order_id tăng dần.
-- ============================================================================


-- ============================================================================
-- Bài 3 (Lan truyền NULL trong số học & Logical Order giữa WHERE và ORDER BY):
-- Tình huống: Báo cáo các đơn giá trị lớn và mỗi đơn được giảm giá bao nhiêu phần trăm.
-- Bảng: payment_orders
-- Cột kết quả (đúng thứ tự):
--   - order_id
--   - gross_amount
--   - discount_amount (giữ nguyên giá trị gốc, kể cả NULL)
--   - net_before_fee = gross_amount - COALESCE(discount_amount, 0)
--   - discount_pct = phần trăm giảm giá trên gross_amount, giữ phần thập phân
--     (ví dụ 12.5 nghĩa là 12.5%; đơn không có giảm giá thì là 0)
-- Điều kiện: net_before_fee từ 1,500,000 trở lên.
-- Sắp xếp: net_before_fee giảm dần, rồi order_id tăng dần.
-- Lưu ý: viết SQL chuẩn chạy được cả trên PostgreSQL, tức là không dùng alias của
-- SELECT bên trong WHERE.
-- ============================================================================


-- ============================================================================
-- Bài 4 (Bẫy Integer Division & thứ tự nhánh / ELSE trong CASE WHEN):
-- Tình huống: Tính phí cổng thanh toán và phân hạng đơn cho ba merchant 10, 30 và 50.
-- Bảng: payment_orders
-- Cột kết quả (đúng thứ tự):
--   - order_id, merchant_id, gross_amount
--   - fee_pct = phí tính theo phần trăm, giữ phần thập phân (100 bps = 1.0%,
--     ví dụ fee_bps 150 thành 1.5)
--   - gateway_fee = số tiền phí = gross_amount * fee_bps / 10000, giữ phần thập phân
--   - deal_tier = hạng đơn theo gross_amount:
--       + từ 3,000,000 trở lên: 'enterprise'
--       + từ 1,000,000 đến dưới 3,000,000: 'growth'
--       + dưới 1,000,000: 'starter'
-- Điều kiện: merchant_id là 10, 30 hoặc 50.
-- Sắp xếp: order_id tăng dần.
-- ============================================================================


-- ============================================================================
-- Bài 5 (Bẫy biên thời gian TIMESTAMP và ký tự đại diện _ trong LIKE):
-- Tình huống: Kiểm tra các đơn dùng mã khuyến mãi VIP trong hai ngày đầu chiến dịch.
-- Bảng: payment_orders
-- Cột kết quả (đúng thứ tự): order_id, promo_code, gross_amount, created_at
-- Điều kiện (thoả ĐỒNG THỜI cả hai):
--   1) created_at thuộc ngày 2026-10-01 hoặc 2026-10-02: từ 00:00:00 ngày 01/10
--      đến hết ngày 02/10, KHÔNG lấy đơn lúc 00:00:00 ngày 03/10.
--   2) promo_code bắt đầu bằng đúng tiền tố 'VIP_' (có dấu gạch dưới thật), không
--      lấy mã như 'VIPX2026'.
-- Sắp xếp: order_id tăng dần.
-- ============================================================================


-- ============================================================================
-- Bài 6 (Debug câu query báo cáo KPI bị hỏng):
-- Tình huống: Ban kiểm soát nội bộ cần danh sách đơn để rà soát. Một câu query
-- nháp đã có sẵn nhưng cho kết quả sai. Hãy viết lại cho đúng yêu cầu dưới đây.
-- Bảng: payment_orders
-- Cột kết quả (đúng thứ tự):
--   - order_id, status
--   - net_amount = gross_amount - COALESCE(discount_amount, 0)
--   - review_flag:
--       + 'manual_check' nếu status IS NULL hoặc net_amount từ 3,000,000 trở lên
--       + 'normal' cho các trường hợp còn lại
-- Điều kiện:
--   - created_at thuộc ngày 2026-10-02 hoặc 2026-10-03 (cả ngày).
--   - Đơn không bị huỷ: status khác 'cancelled', giữ cả đơn có status IS NULL.
--   - net_amount > 0.
-- Sắp xếp: net_amount giảm dần; nếu bằng nhau thì order_id tăng dần.
-- Câu query nháp: đang mắc nhiều lỗi logic và lỗi chuẩn SQL, xem bên dưới.
--
-- SELECT order_id,
--        status,
--        gross_amount - discount_amount AS net_amount,
--        CASE
--          WHEN status = NULL OR gross_amount - discount_amount >= 3000000 THEN 'manual_check'
--        END AS review_flag
-- FROM payment_orders
-- WHERE created_at BETWEEN '2026-10-02' AND '2026-10-03'
--   AND status <> 'cancelled'
--   AND net_amount > 0
-- ORDER BY net_amount DESC;
--
-- Hãy viết lại câu query hoàn chỉnh, sửa hết các lỗi trên.
-- ============================================================================
