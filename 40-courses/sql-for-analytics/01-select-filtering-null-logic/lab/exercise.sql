-- Lab 01: SELECT, Filtering, Logical Order và NULL Logic
-- Bộ dữ liệu phân tích cổng thanh toán số giả lập (đã ẩn danh hoàn toàn).
-- Tương thích 100% với SQLite 3, PostgreSQL và DuckDB:
--   SQLite:     sqlite3 lab01.db < exercise.sql
--   PostgreSQL: psql -d <db> -f exercise.sql
--   DuckDB:     duckdb lab01.duckdb < exercise.sql
-- Hãy tự viết câu lệnh SQL dưới mỗi đề bài trước khi đối chiếu với solution.sql.

DROP TABLE IF EXISTS payment_orders;
DROP TABLE IF EXISTS merchants;

CREATE TABLE merchants (
  merchant_id   INTEGER PRIMARY KEY,
  merchant_code VARCHAR(20)  NOT NULL UNIQUE,
  merchant_name VARCHAR(100) NOT NULL,
  category      VARCHAR(30)  NOT NULL,
  onboarded_on  DATE         NOT NULL
);

CREATE TABLE payment_orders (
  order_id        INTEGER     PRIMARY KEY,
  customer_id     INTEGER     NOT NULL,
  merchant_id     INTEGER     NOT NULL REFERENCES merchants (merchant_id),
  channel         VARCHAR(20) NOT NULL,
  promo_code      VARCHAR(30),
  status          VARCHAR(20),
  gross_amount    INTEGER     NOT NULL,
  discount_amount INTEGER,
  fee_bps         INTEGER     NOT NULL,
  created_at      TIMESTAMP   NOT NULL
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
-- Lấy order_id, customer_id, channel, created_at và cột doanh thu ròng
-- net_amount = gross_amount - COALESCE(discount_amount, 0) của các đơn có
-- status thuộc ('settled', 'pending').
-- Sắp xếp theo created_at mới nhất trước; nếu trùng thời điểm created_at thì
-- ưu tiên order_id lớn hơn đứng trước. Cắt lấy đúng 4 dòng đầu tiên (trang 1).
-- ============================================================================


-- ============================================================================
-- Bài 2 (Bẫy NULL khi lọc khác <> và độ ưu tiên AND / OR):
-- Đội vận hành cần đối soát các đơn hàng trên hai kênh 'web' và 'qr_pos' mà
-- KHÔNG ở trạng thái hoàn tiền (status khác 'refunded'), đồng thời PHẢI GIỮ LẠI
-- các đơn chưa có trạng thái (status IS NULL) trên hai kênh đó.
-- Lấy order_id, channel, status, gross_amount, sắp xếp theo order_id tăng dần.
-- ============================================================================


-- ============================================================================
-- Bài 3 (Lan truyền NULL trong số học & Logical Order giữa WHERE và ORDER BY):
-- Với mọi đơn hàng có doanh thu trước phí từ 1,500,000 VND trở lên, hãy lấy:
--   - order_id
--   - gross_amount
--   - discount_amount
--   - net_before_fee = gross_amount - COALESCE(discount_amount, 0)
--   - discount_pct   = tỷ lệ phần trăm giảm giá trên gross_amount (ví dụ 12.5)
-- Yêu cầu viết chuẩn SQL khả chuyển (chạy được trên PostgreSQL, không gọi alias
-- trong WHERE). Sắp xếp theo net_before_fee giảm dần, rồi order_id tăng dần.
-- ============================================================================


-- ============================================================================
-- Bài 4 (Bẫy Integer Division & thứ tự nhánh / ELSE trong CASE WHEN):
-- Với các đơn hàng thuộc merchant_id IN (10, 30, 50), hãy lấy:
--   - order_id, merchant_id, gross_amount
--   - fee_pct     = tỷ lệ phần trăm phí cổng thanh toán (biết 100 bps = 1.0%)
--   - gateway_fee = số tiền phí thu được = (gross_amount * fee_bps) / 10000.0
--   - deal_tier   = phân bậc theo gross_amount:
--       + từ 3,000,000 trở lên:           'enterprise'
--       + từ 1,000,000 đến dưới 3,000,000: 'growth'
--       + dưới 1,000,000:                 'starter'
-- Sắp xếp theo order_id tăng dần.
-- ============================================================================


-- ============================================================================
-- Bài 5 (Bẫy biên thời gian TIMESTAMP và ký tự đại diện _ trong LIKE):
-- Lấy order_id, promo_code, gross_amount, created_at của các đơn hàng thoả
-- ĐỒNG THỜI hai điều kiện:
--   1) Phát sinh trong hai ngày 2026-10-01 và 2026-10-02 (từ 00:00:00 ngày
--      2026-10-01 đến hết ngày 2026-10-02, KHÔNG lấy sang 00:00:00 ngày 03/10).
--   2) Có promo_code bắt đầu bằng đúng tiền tố 'VIP_' (chữ VIP kèm dấu gạch
--      dưới thật '_', không lấy mã như 'VIPX2026').
-- Sắp xếp theo order_id tăng dần.
-- ============================================================================


-- ============================================================================
-- Bài 6 (Debug câu query báo cáo KPI bị hỏng):
-- Ban kiểm soát nội bộ cần danh sách các đơn phát sinh trong hai ngày
-- 2026-10-02 và 2026-10-03, KHÔNG bị huỷ (status khác 'cancelled', giữ cả đơn
-- có status IS NULL), có doanh thu ròng net_amount > 0, kèm cột review_flag:
--   - 'manual_check' nếu status IS NULL hoặc net_amount >= 3,000,000
--   - 'normal' cho các trường hợp còn lại.
-- Sắp xếp theo net_amount giảm dần, nếu bằng nhau thì order_id tăng dần.
--
-- Một câu query nháp đang mắc nhiều lỗi logic và cú pháp chuẩn SQL như sau:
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
-- Hãy viết lại câu query hoàn chỉnh đã sửa sạch toàn bộ các lỗi trên.
-- ============================================================================
