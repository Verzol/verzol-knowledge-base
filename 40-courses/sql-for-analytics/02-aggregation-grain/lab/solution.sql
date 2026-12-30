-- Lab 02: Lời giải chi tiết (chạy tiếp sau khi đã nạp bảng và dữ liệu từ exercise.sql).

-- ============================================================================
-- Bài 1. Kết quả mong đợi: 4 dòng theo đúng thứ tự:
--   10 | 4 | 3 | 4300000
--   20 | 5 | 4 | 2200000
--   30 | 3 | 2 | 10500000
--   40 | 4 | 3 | 3400000
-- Kiểm tra grain: 4 + 5 + 3 + 4 = 16 = số dòng của payment_orders.
-- Giải thích:
-- - COUNT(*) đếm đơn (mỗi dòng là một đơn); COUNT(DISTINCT customer_id) đếm khách.
--   Merchant 20 có 5 đơn nhưng chỉ 4 khách vì khách 504 có 2 đơn (2005, 2006).
-- - Nếu dùng COUNT(customer_id) thay vì COUNT(DISTINCT customer_id), customer_count
--   sẽ bằng order_count (4, 5, 3, 4), tức là đếm đơn chứ không đếm khách.
-- ============================================================================
SELECT merchant_id,
       COUNT(*)                    AS order_count,
       COUNT(DISTINCT customer_id) AS customer_count,
       SUM(gross_amount)           AS total_gross
FROM payment_orders
GROUP BY merchant_id
ORDER BY merchant_id ASC;

-- ============================================================================
-- Bài 2. Kết quả mong đợi: 4 dòng theo đúng thứ tự:
--   10 | 4 | 4 | 2 | 3.5 | 50000.0
--   20 | 5 | 4 | 3 | 4.0 | 20000.0
--   30 | 3 | 3 | 2 | 2.5 | 300000.0
--   40 | 4 | 4 | 1 | 5.0 | 10000.0
-- Giải thích bẫy:
-- - status_recorded của merchant 20 là 4 (không phải 5) vì đơn 2009 có status NULL:
--   COUNT(status) bỏ qua NULL, còn COUNT(*) thì không.
-- - avg_csat dùng AVG(csat_score) trần: AVG chỉ chia cho số đơn đã chấm điểm. Nếu
--   viết AVG(COALESCE(csat_score, 0)), khách chưa đánh giá bị coi là 0 điểm và ra
--   sai: 1.75, 2.4, 1.666..., 1.25.
-- - avg_discount phải dùng AVG(COALESCE(discount_amount, 0)) vì NULL ở cột này nghĩa
--   là giảm 0 VND và câu hỏi là "trung bình trên MỖI đơn". Nếu viết AVG(discount_amount)
--   trần, mẫu số chỉ gồm đơn có giá trị và ra sai: 100000.0, 100000.0, 300000.0,
--   40000.0. Merchant 30 trùng kết quả chỉ vì cả 3 đơn đều có discount_amount.
-- - Trên PostgreSQL, AVG(integer) trả về numeric nên hiển thị nhiều chữ số thập phân
--   hơn (ví dụ 3.5000000000000000), giá trị không đổi.
-- ============================================================================
SELECT merchant_id,
       COUNT(*)                         AS order_count,
       COUNT(status)                    AS status_recorded,
       COUNT(csat_score)                AS rated_orders,
       AVG(csat_score)                  AS avg_csat,
       AVG(COALESCE(discount_amount, 0)) AS avg_discount
FROM payment_orders
GROUP BY merchant_id
ORDER BY merchant_id ASC;

-- ============================================================================
-- Bài 3. Kết quả mong đợi: 3 dòng theo đúng thứ tự:
--   30 | 2 | 6900000
--   10 | 2 | 2800000
--   40 | 2 | 1260000
-- Merchant 20 (3 đơn settled, net_settled = 1000000) bị HAVING loại.
-- Giải thích bẫy:
-- - Viết `WHERE SUM(...) > 1200000` báo lỗi trên mọi engine (SQLite: misuse of
--   aggregate) vì WHERE chạy trước khi có nhóm.
-- - Nếu bỏ `WHERE status = 'settled'` và chỉ dùng HAVING, SUM cộng cả đơn pending,
--   refunded, cancelled, NULL: ra 4 dòng sai (30 | 3 | 9600000, 10 | 4 | 4100000,
--   40 | 4 | 3360000, 20 | 5 | 2100000), merchant 20 bị kéo nhầm vào.
-- - Nếu quên COALESCE: SUM(gross_amount - discount_amount) bỏ qua các đơn có
--   discount NULL (hiệu số là NULL). Merchant 40 chỉ còn 360000 và biến mất khỏi kết
--   quả; merchant 10 bị báo thiếu thành 1800000.
-- ============================================================================
SELECT merchant_id,
       COUNT(*)                                           AS settled_orders,
       SUM(gross_amount - COALESCE(discount_amount, 0))   AS net_settled
FROM payment_orders
WHERE status = 'settled'
GROUP BY merchant_id
HAVING SUM(gross_amount - COALESCE(discount_amount, 0)) > 1200000
ORDER BY net_settled DESC;

-- ============================================================================
-- Bài 4. Kết quả mong đợi: 3 dòng theo đúng thứ tự:
--   app    | 7 | 3 | 2 | 0 | 2 | 3200000
--   qr_pos | 4 | 3 | 0 | 0 | 1 | 860000
--   web    | 5 | 3 | 0 | 2 | 0 | 7900000
-- Bất biến: app 3+2+0+2 = 7, qr_pos 3+0+0+1 = 4, web 3+0+2+0 = 5.
-- Giải thích bẫy:
-- - Viết `COUNT(CASE WHEN status = 'refunded' THEN 1 ELSE 0 END)` đếm mọi dòng (vì 0
--   không phải NULL) và ra 7, 4, 5. Với COUNT thì bỏ ELSE, với SUM thì dùng ELSE 0.
-- - Viết unresolved bằng `status NOT IN ('settled', 'refunded', 'cancelled')` làm
--   rơi đơn 2009 (status NULL, kênh app): app chỉ còn 1, bất biến 3+2+0+1 = 6 khác 7.
-- - Quên COALESCE trong settled_net làm các đơn settled không có discount (2002,
--   2005, 2006, 2013) bị SUM bỏ qua: app ra 2300000, qr_pos ra 360000, web ra 6900000.
-- - Tương đương khả chuyển khi engine không có FILTER:
--   COUNT(CASE WHEN status = 'settled' THEN 1 END) AS settled_orders, ...
-- ============================================================================
SELECT channel,
       COUNT(*)                                                   AS total_orders,
       COUNT(*) FILTER (WHERE status = 'settled')                 AS settled_orders,
       COUNT(*) FILTER (WHERE status = 'refunded')                AS refunded_orders,
       COUNT(*) FILTER (WHERE status = 'cancelled')               AS cancelled_orders,
       COUNT(*) FILTER (WHERE status = 'pending' OR status IS NULL) AS unresolved_orders,
       SUM(CASE
             WHEN status = 'settled' THEN gross_amount - COALESCE(discount_amount, 0)
             ELSE 0
           END)                                                   AS settled_net
FROM payment_orders
GROUP BY channel
ORDER BY channel ASC;

-- ============================================================================
-- Bài 5. Kết quả mong đợi: 4 dòng theo đúng thứ tự:
--   30 | 2 | 1 | 3450000.0 | 6900000.0
--   10 | 2 | 2 | 1400000.0 | 1400000.0
--   40 | 2 | 2 |  630000.0 |  630000.0
--   20 | 3 | 2 |  333333.0 |  500000.0
-- Giải thích bẫy:
-- - Trung bình mỗi đơn (AVG) chia cho số đơn; trung bình mỗi khách chia cho số khách
--   khác nhau. Hai con số chỉ bằng nhau khi mỗi khách có đúng một đơn (merchant 10, 40).
--   Merchant 30: khách 503 có cả 2 đơn settled nên 6900000 / 1 = 6900000.0, gấp đôi
--   giá trị mỗi đơn.
-- - Nếu chia cho COUNT(customer_id) (thiếu DISTINCT) thì mẫu số vẫn là số đơn, nên
--   avg_net_per_customer trùng avg_net_per_order: merchant 30 ra 3450000.0 thay vì
--   6900000.0 và merchant 20 ra 333333.0 thay vì 500000.0. Thứ tự các merchant tình
--   cờ không đổi (30, 10, 40, 20), nhưng giá trị sai.
-- - Nhân `* 1.0` trước khi chia để tránh integer division trên SQLite và PostgreSQL
--   (ở dữ liệu này các phép chia tình cờ chia hết, nhưng dữ liệu thật thì không).
-- ============================================================================
SELECT merchant_id,
       COUNT(*)                                                     AS settled_orders,
       COUNT(DISTINCT customer_id)                                  AS paying_customers,
       ROUND(AVG(gross_amount - COALESCE(discount_amount, 0)), 0)   AS avg_net_per_order,
       ROUND(SUM(gross_amount - COALESCE(discount_amount, 0)) * 1.0
             / COUNT(DISTINCT customer_id), 0)                      AS avg_net_per_customer
FROM payment_orders
WHERE status = 'settled'
GROUP BY merchant_id
ORDER BY avg_net_per_customer DESC;

-- ============================================================================
-- Bài 6. Kết quả mong đợi: 3 dòng theo đúng thứ tự:
--   10 | 4 | 1 | 25.0
--   20 | 5 | 0 | 0.0
--   40 | 4 | 0 | 0.0
-- Merchant 30 (3 đơn, 1 hoàn tiền, 33.3%) bị HAVING loại vì chưa đủ 4 đơn.
-- Đủ 5 lỗi đã được sửa so với câu query nháp:
-- 1) `WHERE COUNT(*) >= 4`: aggregate không được dùng trong WHERE (SQLite báo
--    misuse of aggregate: COUNT()). Chuyển thành `HAVING COUNT(*) >= 4`.
-- 2) Cột `channel` là bare column (không nằm trong GROUP BY, không bọc aggregate):
--    PostgreSQL và DuckDB báo lỗi, SQLite trả về kênh của một đơn tuỳ ý. Bỏ cột này
--    để grain đúng là "1 dòng = 1 merchant".
-- 3) `COUNT(CASE ... THEN 1 ELSE 0 END)` đếm mọi dòng nên refunded_orders bằng
--    total_orders và tỷ lệ luôn 100. Bỏ `ELSE 0` (hoặc đổi sang SUM ... ELSE 0, hoặc
--    COUNT(*) FILTER (WHERE status = 'refunded')).
-- 4) `* 100 / COUNT(*)` là integer division trên SQLite/PostgreSQL (1 * 100 / 3 = 33).
--    Dùng `* 100.0` và ROUND(..., 1).
-- 5) Thiếu tie-breaker: merchant 20 và 40 cùng 0.0, phải thêm `merchant_id ASC`.
-- ============================================================================
SELECT merchant_id,
       COUNT(*)                                        AS total_orders,
       COUNT(CASE WHEN status = 'refunded' THEN 1 END) AS refunded_orders,
       ROUND(COUNT(CASE WHEN status = 'refunded' THEN 1 END) * 100.0
             / COUNT(*), 1)                            AS refund_rate_pct
FROM payment_orders
GROUP BY merchant_id
HAVING COUNT(*) >= 4
ORDER BY refund_rate_pct DESC, merchant_id ASC;
