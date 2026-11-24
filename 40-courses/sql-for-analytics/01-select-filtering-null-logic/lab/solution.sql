-- Lab 01: Lời giải chi tiết (chạy tiếp sau khi đã nạp bảng và dữ liệu từ exercise.sql).

-- ============================================================================
-- Bài 1. Kết quả mong đợi: 4 dòng theo đúng thứ tự:
--   1011 | 504 | app | 2026-10-04 08:30:00 | 400000
--   1008 | 506 | app | 2026-10-03 00:00:00 | 3400000
--   1007 | 502 | web | 2026-10-02 23:50:00 | 570000
--   1004 | 501 | web | 2026-10-01 14:30:00 | 1600000
-- Giải thích bẫy:
-- - Đơn 1003 và 1004 cùng có created_at = '2026-10-01 14:30:00' và điểm cắt
--   LIMIT 4 rơi đúng vào giữa cặp hoà này. Nếu thiếu tie-breaker `order_id DESC`,
--   dòng thứ 4 có thể nhảy ngẫu nhiên giữa 1004 (1600000) và 1003 (2800000).
-- - Nếu thiếu COALESCE(discount_amount, 0), net_amount của 1004 sẽ thành NULL.
-- ============================================================================
SELECT order_id,
       customer_id,
       channel,
       created_at,
       gross_amount - COALESCE(discount_amount, 0) AS net_amount
FROM payment_orders
WHERE status IN ('settled', 'pending')
ORDER BY created_at DESC, order_id DESC
LIMIT 4;

-- ============================================================================
-- Bài 2. Kết quả mong đợi: 5 dòng:
--   1002 | web    | settled   | 800000
--   1004 | web    | pending   | 1600000
--   1007 | web    | settled   | 600000
--   1009 | qr_pos | cancelled | 300000
--   1010 | web    | NULL      | 2400000
-- Giải thích bẫy:
-- - Nếu chỉ viết `AND status <> 'refunded'`, đơn 1010 (status IS NULL) cho kết
--   quả UNKNOWN và bị rơi mất (chỉ còn 4 dòng).
-- - Nếu viết `WHERE channel IN ('web', 'qr_pos') AND status <> 'refunded' OR status IS NULL`
--   (thiếu ngoặc tròn quanh OR), toán tử AND gắn trước làm đơn 1006 ở kênh 'app'
--   (status IS NULL) bị kéo nhầm vào kết quả (thành 6 dòng).
-- - Có thể viết tương đương bằng: `AND status IS DISTINCT FROM 'refunded'`.
-- ============================================================================
SELECT order_id,
       channel,
       status,
       gross_amount
FROM payment_orders
WHERE channel IN ('web', 'qr_pos')
  AND (status <> 'refunded' OR status IS NULL)
ORDER BY order_id ASC;

-- ============================================================================
-- Bài 3. Kết quả mong đợi: 5 dòng:
--   1008 | 4000000 | 600000 | 3400000 | 15.0
--   1003 | 3200000 | 400000 | 2800000 | 12.5
--   1010 | 2400000 | 180000 | 2220000 | 7.5
--   1001 | 2000000 | 200000 | 1800000 | 10.0
--   1004 | 1600000 | NULL   | 1600000 | 0.0
-- Giải thích bẫy:
-- - Đơn 1004 có gross_amount = 1600000 và discount_amount IS NULL. Nếu quên
--   COALESCE trong WHERE (`gross_amount - discount_amount >= 1500000`), biểu thức
--   ra UNKNOWN và làm mất đơn 1004.
-- - Nếu nhân `100` (số nguyên) thay vì `100.0`, trên PostgreSQL và SQLite phép chia
--   nguyên sẽ cắt cụt 12.5 -> 12 (đơn 1003) và 7.5 -> 7 (đơn 1010).
-- - Không dùng alias `net_before_fee` trong WHERE vì WHERE chạy trước SELECT
--   (sẽ lỗi trên PostgreSQL), nhưng dùng tốt trong ORDER BY.
-- ============================================================================
SELECT order_id,
       gross_amount,
       discount_amount,
       gross_amount - COALESCE(discount_amount, 0) AS net_before_fee,
       COALESCE(discount_amount, 0) * 100.0 / gross_amount AS discount_pct
FROM payment_orders
WHERE gross_amount - COALESCE(discount_amount, 0) >= 1500000
ORDER BY net_before_fee DESC, order_id ASC;

-- ============================================================================
-- Bài 4. Kết quả mong đợi: 7 dòng:
--   1001 | 10 | 2000000 | 1.5  | 30000.0 | growth
--   1003 | 10 | 3200000 | 1.5  | 48000.0 | enterprise
--   1004 | 30 | 1600000 | 2.25 | 36000.0 | growth
--   1007 | 50 |  600000 | 1.5  |  9000.0 | starter
--   1008 | 30 | 4000000 | 2.25 | 90000.0 | enterprise
--   1010 | 10 | 2400000 | 1.5  | 36000.0 | growth
--   1011 | 50 |  400000 | 1.25 |  5000.0 | starter
-- Giải thích bẫy:
-- - Chia cho `100.0` và `10000.0` để tránh integer division trên PostgreSQL/SQLite.
-- - Trong CASE WHEN, nhánh `>= 3000000` ('enterprise') bắt buộc đặt trước
--   `>= 1000000` ('growth'). Nếu đảo ngược, đơn 1003 và 1008 bị gắn nhầm thành
--   'growth'. Nhánh `ELSE 'starter'` ngăn các đơn < 1M (1007, 1011) bị thành NULL.
-- ============================================================================
SELECT order_id,
       merchant_id,
       gross_amount,
       fee_bps / 100.0 AS fee_pct,
       (gross_amount * fee_bps) / 10000.0 AS gateway_fee,
       CASE
         WHEN gross_amount >= 3000000 THEN 'enterprise'
         WHEN gross_amount >= 1000000 THEN 'growth'
         ELSE 'starter'
       END AS deal_tier
FROM payment_orders
WHERE merchant_id IN (10, 30, 50)
ORDER BY order_id ASC;

-- ============================================================================
-- Bài 5. Kết quả mong đợi: 2 dòng:
--   1003 | VIP_2026 | 3200000 | 2026-10-01 14:30:00
--   1007 | VIP_2026 |  600000 | 2026-10-02 23:50:00
-- Giải thích 3 bẫy nếu viết ngây thơ:
-- 1) Nếu dùng `BETWEEN '2026-10-01' AND '2026-10-02'`, đơn 1007 lúc 23:50:00
--    ngày 02/10 bị loại (chỉ còn 1 dòng 1003).
-- 2) Nếu dùng `BETWEEN '2026-10-01 00:00:00' AND '2026-10-03 00:00:00'`, đơn
--    1008 lúc đúng 00:00:00 ngày 03/10 (cũng có mã 'VIP_2026') bị lọt vào!
-- 3) Nếu viết `promo_code LIKE 'VIP_%'` không có ESCAPE, dấu `_` khớp mọi ký tự
--    đơn nên kéo nhầm cả đơn 1004 có mã 'VIPX2026'.
-- ============================================================================
SELECT order_id,
       promo_code,
       gross_amount,
       created_at
FROM payment_orders
WHERE created_at >= '2026-10-01 00:00:00'
  AND created_at <  '2026-10-03 00:00:00'
  AND promo_code LIKE 'VIP!_%' ESCAPE '!'
ORDER BY order_id ASC;

-- ============================================================================
-- Bài 6. Kết quả mong đợi: 5 dòng:
--   1008 | settled  | 3400000 | manual_check
--   1010 | NULL     | 2220000 | manual_check
--   1006 | NULL     | 1200000 | manual_check
--   1007 | settled  |  570000 | normal
--   1005 | refunded |  500000 | normal
-- Đủ 6 lỗi đã được sửa so với câu query nháp:
-- 1) Thay alias `net_amount > 0` trong WHERE bằng biểu thức gốc để không lỗi
--    logical order trên PostgreSQL / chuẩn SQL.
-- 2) Đổi `BETWEEN '2026-10-02' AND '2026-10-03'` sang khoảng nửa mở
--    `>= '2026-10-02 00:00:00' AND < '2026-10-04 00:00:00'` để không mất các
--    đơn ban ngày của 2026-10-03 (như đơn 1010 lúc 16:40:00).
-- 3) Đổi `status <> 'cancelled'` thành `(status <> 'cancelled' OR status IS NULL)`
--    để không đánh rơi hai đơn cần kiểm tra tay 1006 và 1010 (status IS NULL).
-- 4) Bọc `COALESCE(discount_amount, 0)` ở mọi phép trừ để đơn 1006 (discount NULL)
--    không bị biến net_amount thành NULL.
-- 5) Trong CASE WHEN, sửa `status = NULL` (luôn ra UNKNOWN) thành `status IS NULL`
--    và bổ sung `ELSE 'normal'`.
-- 6) Bổ sung tie-breaker `, order_id ASC` vào ORDER BY.
-- ============================================================================
SELECT order_id,
       status,
       gross_amount - COALESCE(discount_amount, 0) AS net_amount,
       CASE
         WHEN status IS NULL
           OR gross_amount - COALESCE(discount_amount, 0) >= 3000000 THEN 'manual_check'
         ELSE 'normal'
       END AS review_flag
FROM payment_orders
WHERE created_at >= '2026-10-02 00:00:00'
  AND created_at <  '2026-10-04 00:00:00'
  AND (status <> 'cancelled' OR status IS NULL)
  AND gross_amount - COALESCE(discount_amount, 0) > 0
ORDER BY net_amount DESC, order_id ASC;
