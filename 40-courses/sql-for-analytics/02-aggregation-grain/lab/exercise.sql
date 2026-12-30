-- Lab 02: Aggregation: GROUP BY, HAVING, Table Grain và Conditional Aggregates
--
-- Bối cảnh: Bạn là data analyst của một cổng thanh toán số, đang làm báo cáo tuần
-- cho 4 merchant (10 BrightStep English, 20 UrbanMart Retail, 30 SkyLine Travel,
-- 40 MetroPower Billing). Dữ liệu giả lập, đã ẩn danh. Cả 6 bài chỉ dùng bảng
-- payment_orders (16 đơn, mã 2001 đến 2016, mỗi dòng là một đơn). Hãy xem toàn bộ
-- dữ liệu trước khi làm: SELECT * FROM payment_orders;
--
-- Chạy được trên SQLite 3.30+ (cần mệnh đề FILTER), PostgreSQL và DuckDB:
--   SQLite:     sqlite3 lab02.db < exercise.sql
--   PostgreSQL: psql -d <db> -f exercise.sql
--   DuckDB:     duckdb lab02.duckdb < exercise.sql
-- Mỗi bài viết đúng một câu SELECT; tự làm trước khi đối chiếu với solution.sql.

DROP TABLE IF EXISTS payment_orders;

-- Bảng payment_orders: mỗi dòng là một đơn thanh toán đi qua cổng (grain: 1 dòng = 1 đơn).
CREATE TABLE payment_orders (
  order_id        INTEGER     PRIMARY KEY,  -- mã đơn, 2001 đến 2016, không trùng
  customer_id     INTEGER     NOT NULL,     -- mã khách hàng trả tiền (501 đến 508); một khách có thể có nhiều đơn
  merchant_id     INTEGER     NOT NULL,     -- merchant nhận tiền: 10, 20, 30 hoặc 40
  channel         VARCHAR(20) NOT NULL,     -- kênh: 'app', 'web' hoặc 'qr_pos' (quét QR tại quầy)
  status          VARCHAR(20),              -- 'settled' đã thanh toán, 'pending' đang chờ, 'refunded' đã hoàn tiền, 'cancelled' đã huỷ; NULL nếu cổng chưa nhận được trạng thái
  gross_amount    INTEGER     NOT NULL,     -- giá trị đơn trước giảm giá (VND)
  discount_amount INTEGER,                  -- số tiền được giảm (VND); NULL nghĩa là đơn không dùng khuyến mãi, tức giảm 0 VND
  csat_score      INTEGER,                  -- điểm hài lòng của khách, từ 1 đến 5; NULL nghĩa là khách chưa đánh giá (không phải 0 điểm)
  created_at      TIMESTAMP   NOT NULL      -- thời điểm tạo đơn
);

INSERT INTO payment_orders (
  order_id, customer_id, merchant_id, channel, status,
  gross_amount, discount_amount, csat_score, created_at
) VALUES
  (2001, 501, 10, 'app',    'settled',   2000000, 200000, 5,    '2026-10-01 08:00:00'),
  (2002, 502, 10, 'web',    'settled',   1000000, NULL,   NULL, '2026-10-01 09:30:00'),
  (2003, 501, 10, 'app',    'refunded',   500000, NULL,   2,    '2026-10-02 10:00:00'),
  (2004, 503, 10, 'qr_pos', 'pending',    800000, 0,      NULL, '2026-10-03 11:00:00'),
  (2005, 504, 20, 'qr_pos', 'settled',    300000, NULL,   4,    '2026-10-01 12:00:00'),
  (2006, 504, 20, 'qr_pos', 'settled',    200000, NULL,   5,    '2026-10-02 12:30:00'),
  (2007, 505, 20, 'app',    'settled',    600000, 100000, 3,    '2026-10-02 13:00:00'),
  (2008, 502, 20, 'web',    'cancelled',  400000, NULL,   NULL, '2026-10-03 14:00:00'),
  (2009, 506, 20, 'app',    NULL,         700000, NULL,   NULL, '2026-10-03 15:00:00'),
  (2010, 503, 30, 'web',    'settled',   5000000, 500000, 4,    '2026-10-01 16:00:00'),
  (2011, 507, 30, 'app',    'refunded',  3000000, 300000, 1,    '2026-10-02 17:00:00'),
  (2012, 503, 30, 'web',    'settled',   2500000, 100000, NULL, '2026-10-03 18:00:00'),
  (2013, 508, 40, 'app',    'settled',    900000, NULL,   NULL, '2026-10-01 19:00:00'),
  (2014, 508, 40, 'app',    'pending',    900000, NULL,   NULL, '2026-10-02 20:00:00'),
  (2015, 505, 40, 'web',    'cancelled', 1200000, NULL,   NULL, '2026-10-03 21:00:00'),
  (2016, 501, 40, 'qr_pos', 'settled',    400000, 40000,  5,    '2026-10-03 22:00:00');

-- ============================================================================
-- Bài 1 (Đổi grain với GROUP BY: COUNT(*), COUNT(DISTINCT) và SUM):
-- Tình huống: Trưởng nhóm cần bảng tổng quan "mỗi merchant một dòng" để biết quy
-- mô từng merchant trong tuần.
-- Bảng: payment_orders
-- Cột kết quả (đúng thứ tự):
--   - merchant_id
--   - order_count = số đơn của merchant (mọi trạng thái, kể cả status NULL)
--   - customer_count = số khách hàng khác nhau đã tạo đơn ở merchant đó
--   - total_gross = tổng gross_amount của mọi đơn
-- Điều kiện: không lọc, lấy toàn bộ 16 đơn.
-- Sắp xếp: merchant_id tăng dần.
-- Lưu ý: kết quả có grain "1 dòng = 1 merchant"; tự kiểm tra tổng order_count
-- của các dòng phải bằng 16.
-- ============================================================================


-- ============================================================================
-- Bài 2 (COUNT(col), AVG và NULL: khi nào cần COALESCE):
-- Tình huống: Đội chăm sóc khách hàng muốn biết mức độ ghi nhận dữ liệu, điểm hài
-- lòng và mức giảm giá trung bình của từng merchant.
-- Bảng: payment_orders
-- Cột kết quả (đúng thứ tự):
--   - merchant_id
--   - order_count = số đơn của merchant (mọi trạng thái)
--   - status_recorded = số đơn đã có status (status khác NULL)
--   - rated_orders = số đơn khách đã chấm điểm (csat_score khác NULL)
--   - avg_csat = điểm hài lòng trung bình, CHỈ tính trên các đơn đã được chấm
--     điểm (csat_score NULL là chưa đánh giá, không được coi là 0 điểm); không làm tròn
--   - avg_discount = số tiền giảm trung bình trên MỖI đơn của merchant, trong đó
--     đơn có discount_amount NULL được tính là giảm 0 VND; không làm tròn
--     (kết quả là số thực, ví dụ 50000.0)
-- Điều kiện: không lọc, lấy toàn bộ 16 đơn.
-- Sắp xếp: merchant_id tăng dần.
-- ============================================================================


-- ============================================================================
-- Bài 3 (WHERE lọc dòng, HAVING lọc nhóm):
-- Tình huống: Ban tài chính chỉ quan tâm doanh thu đã thanh toán và muốn danh
-- sách merchant có doanh thu ròng settled vượt ngưỡng 1,200,000 VND.
-- Bảng: payment_orders
-- Cột kết quả (đúng thứ tự):
--   - merchant_id
--   - settled_orders = số đơn có status 'settled' của merchant
--   - net_settled = tổng (gross_amount - COALESCE(discount_amount, 0)) của các
--     đơn 'settled'
-- Điều kiện:
--   1) Chỉ tính các đơn có status = 'settled'.
--   2) Chỉ giữ merchant có net_settled lớn hơn hẳn 1,200,000 (không lấy bằng).
-- Sắp xếp: net_settled giảm dần.
-- Lưu ý: viết điều kiện lọc nhóm bằng biểu thức aggregate, không dùng alias
-- net_settled trong HAVING, để chạy được cả trên PostgreSQL.
-- ============================================================================


-- ============================================================================
-- Bài 4 (Conditional aggregation: pivot trạng thái theo kênh trong một lần quét):
-- Tình huống: Đội vận hành cần một bảng "mỗi kênh một dòng", các trạng thái xoay
-- thành cột, để theo dõi đơn chưa chốt và doanh thu ròng đã thanh toán.
-- Bảng: payment_orders
-- Cột kết quả (đúng thứ tự):
--   - channel
--   - total_orders = số đơn của kênh (mọi trạng thái)
--   - settled_orders = số đơn status 'settled'
--   - refunded_orders = số đơn status 'refunded'
--   - cancelled_orders = số đơn status 'cancelled'
--   - unresolved_orders = số đơn chưa chốt: status 'pending' HOẶC status IS NULL
--   - settled_net = tổng (gross_amount - COALESCE(discount_amount, 0)) của các
--     đơn 'settled'; kênh không có đơn settled thì phải ra 0, không phải NULL
-- Điều kiện: không lọc dòng; chỉ dùng một câu SELECT với GROUP BY channel (không
-- UNION, không subquery).
-- Sắp xếp: channel tăng dần (theo bảng chữ cái).
-- Lưu ý: tự kiểm tra trên mỗi dòng: settled_orders + refunded_orders +
-- cancelled_orders + unresolved_orders phải bằng total_orders.
-- ============================================================================


-- ============================================================================
-- Bài 5 (Bẫy grain: trung bình trên mỗi đơn khác trung bình trên mỗi khách):
-- Tình huống: Marketing hỏi "mỗi khách hàng trả tiền chi trung bình bao nhiêu ở
-- từng merchant", trong khi báo cáo cũ chỉ có giá trị trung bình mỗi đơn.
-- Bảng: payment_orders
-- Cột kết quả (đúng thứ tự):
--   - merchant_id
--   - settled_orders = số đơn 'settled'
--   - paying_customers = số khách hàng khác nhau có ít nhất một đơn 'settled'
--   - avg_net_per_order = ROUND(trung bình của gross_amount - COALESCE(discount_amount, 0)
--     trên các đơn 'settled', 0)
--   - avg_net_per_customer = ROUND(tổng net của các đơn 'settled' / paying_customers, 0);
--     phép chia phải giữ phần thập phân trước khi làm tròn
-- Điều kiện: chỉ tính các đơn có status = 'settled'.
-- Sắp xếp: avg_net_per_customer giảm dần.
-- Lưu ý: ROUND(x, 0) trên SQLite trả về số thực, ví dụ 500000.0.
-- ============================================================================


-- ============================================================================
-- Bài 6 (Debug câu query báo cáo tỷ lệ hoàn tiền):
-- Tình huống: Một đồng nghiệp viết query báo cáo tỷ lệ hoàn tiền theo merchant
-- nhưng câu query lỗi hoặc ra số sai. Hãy viết lại đúng yêu cầu dưới đây.
-- Bảng: payment_orders
-- Cột kết quả (đúng thứ tự):
--   - merchant_id
--   - total_orders = số đơn của merchant (mọi trạng thái)
--   - refunded_orders = số đơn status 'refunded'
--   - refund_rate_pct = ROUND(refunded_orders * 100.0 / total_orders, 1), tức phần
--     trăm có 1 chữ số thập phân, ví dụ 25.0
-- Điều kiện: chỉ giữ merchant có total_orders từ 4 trở lên (đủ mẫu để so sánh);
-- total_orders tính trên mọi trạng thái nên KHÔNG lọc status ở WHERE.
-- Sắp xếp: refund_rate_pct giảm dần; nếu bằng nhau thì merchant_id tăng dần.
-- Lưu ý: kết quả có grain "1 dòng = 1 merchant", không có cột channel.
-- Câu query nháp: đang mắc nhiều lỗi về grain, aggregate và phép chia, xem bên dưới.
--
-- SELECT merchant_id,
--        channel,
--        COUNT(*) AS total_orders,
--        COUNT(CASE WHEN status = 'refunded' THEN 1 ELSE 0 END) AS refunded_orders,
--        COUNT(CASE WHEN status = 'refunded' THEN 1 ELSE 0 END) * 100 / COUNT(*) AS refund_rate_pct
-- FROM payment_orders
-- WHERE COUNT(*) >= 4
-- GROUP BY merchant_id
-- ORDER BY refund_rate_pct DESC;
--
-- Hãy viết lại câu query hoàn chỉnh, sửa hết các lỗi trên.
-- ============================================================================
