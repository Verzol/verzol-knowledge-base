-- Lab 03: Lời giải chi tiết (chạy tiếp sau khi đã nạp bảng và dữ liệu từ exercise.sql).

-- ============================================================================
-- Bài 1. Kết quả mong đợi: 9 dòng theo đúng thứ tự:
--   5001 | 1  | Minh Tran | BOOK-ENG-A1  | 300000
--   5001 | 2  | Minh Tran | BOOK-ENG-A2  | 300000
--   5001 | 3  | Minh Tran | PEN-SET      | 200000
--   5003 | 5  | Minh Tran | PHONE-CASE   | 150000
--   5003 | 6  | Minh Tran | USB-CABLE    | 100000
--   5005 | 8  | Thao Vu   | TV-55        | 5000000
--   5005 | 9  | Thao Vu   | WALL-MOUNT   | 500000
--   5007 | 11 | Thao Vu   | COFFEE-BEAN  | 120000
--   5010 | 15 | Nam Bui   | IELTS-COURSE | 1000000
-- Giải thích:
-- - 3 khách premium (201, 204, 207) có 5 đơn nhưng kết quả có 9 dòng: sau JOIN 1:N
--   với order_items, grain là dòng hàng. "Minh Tran" lặp 5 lần là đúng, không phải lỗi.
-- - Nếu sau đó ai đó SUM một cột cấp đơn (ví dụ phí cố định của đơn) trên kết quả
--   này, giá trị sẽ bị nhân theo số dòng hàng: luôn hỏi "một dòng là gì" trước khi SUM.
-- ============================================================================
SELECT o.order_id,
       oi.item_id,
       c.full_name,
       oi.sku,
       oi.item_amount
FROM customers c
JOIN orders o       ON o.customer_id = c.customer_id
JOIN order_items oi ON oi.order_id = o.order_id
WHERE c.segment = 'premium'
ORDER BY o.order_id ASC, oi.item_id ASC;

-- ============================================================================
-- Bài 2. Kết quả mong đợi: 8 dòng:
--   201 | Minh Tran | 2 | 2026-10-02
--   202 | Lan Pham  | 1 | 2026-10-01
--   203 | Huy Le    | 0 | NULL
--   204 | Thao Vu   | 2 | 2026-10-04
--   205 | Khoa Do   | 0 | NULL
--   206 | Mai Hoang | 1 | 2026-10-04
--   207 | Nam Bui   | 1 | 2026-10-05
--   208 | Linh Dang | 0 | NULL
-- Giải thích bẫy:
-- - Nếu viết `WHERE o.status = 'settled'` thay vì đặt ở ON: dòng NULL-extended của 208
--   và các dòng đơn 'pending'/'cancelled' của 203, 205 bị loại, chỉ còn 5 dòng
--   (LEFT JOIN thành INNER JOIN).
-- - Nếu viết `WHERE o.status = 'settled' OR o.order_id IS NULL`: còn 6 dòng. Giữ được
--   208 (chưa có đơn) nhưng vẫn mất 203 và 205, vì dòng của họ đã khớp với đơn
--   'pending' / 'cancelled' chứ không phải dòng NULL-extended.
-- - Nếu dùng COUNT(*) thay vì COUNT(o.order_id): 203, 205, 208 ra 1 thay vì 0, vì
--   COUNT(*) đếm luôn dòng NULL-extended.
-- ============================================================================
SELECT c.customer_id,
       c.full_name,
       COUNT(o.order_id) AS settled_orders,
       MAX(o.order_date) AS last_settled_on
FROM customers c
LEFT JOIN orders o
  ON o.customer_id = c.customer_id
 AND o.status = 'settled'
GROUP BY c.customer_id, c.full_name
ORDER BY c.customer_id ASC;

-- ============================================================================
-- Bài 3. Kết quả mong đợi: 3 dòng:
--   5003 | 201 | web    | 2026-10-02
--   5007 | 204 | qr_pos | 2026-10-04
--   5010 | 207 | web    | 2026-10-05
-- Giải thích bẫy:
-- - Điều kiện s.status = 'delivered' phải nằm ở ON: chỉ kiện 'delivered' mới được
--   khớp. Đơn nào không có kiện 'delivered' sẽ nhận đúng một dòng NULL-extended, và
--   `WHERE s.shipment_id IS NULL` (cố ý đặt ở WHERE vì phải chạy SAU khi ghép) giữ
--   lại đúng những dòng đó. o.status = 'settled' là cột bảng trái nên nằm ở WHERE.
-- - Nếu viết `WHERE s.status = 'delivered' AND s.shipment_id IS NULL`: 0 dòng, vì hai
--   điều kiện mâu thuẫn nhau trên cùng một dòng.
-- - Nếu chỉ join theo order_id rồi lọc `WHERE o.status = 'settled'
--   AND (s.status <> 'delivered' OR s.shipment_id IS NULL)`: ra 5 dòng
--   (5003, 5005, 5007, 5008, 5010). Đơn 5005 (kiện 76 'returned') và 5008 (kiện 78
--   'in_transit') bị kéo nhầm vào, dù cả hai đã có một kiện 'delivered'. Điều kiện
--   theo từng dòng kiện không trả lời được câu hỏi "không tồn tại kiện nào".
-- - Viết tương đương bằng NOT EXISTS (SELECT 1 FROM shipments s
--   WHERE s.order_id = o.order_id AND s.status = 'delivered') cũng đúng.
-- ============================================================================
SELECT o.order_id,
       o.customer_id,
       o.channel,
       o.order_date
FROM orders o
LEFT JOIN shipments s
  ON s.order_id = o.order_id
 AND s.status = 'delivered'
WHERE o.status = 'settled'
  AND s.shipment_id IS NULL
ORDER BY o.order_id ASC;

-- ============================================================================
-- Bài 4. Kết quả mong đợi: 7 dòng:
--   5001 | 800000  | 3 | 2
--   5002 | 2000000 | 1 | 1
--   5003 | 250000  | 2 | 1
--   5005 | 5500000 | 2 | 2
--   5007 | 120000  | 1 | 0
--   5008 | 2700000 | 2 | 2
--   5010 | 1000000 | 1 | 0
-- Kiểm chứng cardinality trước khi viết:
-- - `SELECT order_id, COUNT(*) FROM shipments GROUP BY order_id HAVING COUNT(*) > 1`
--   trả về 3 dòng: 5001 | 2, 5005 | 2, 5008 | 2.
-- - Cùng probe trên order_items trả về 4 dòng: 5001 | 3, 5003 | 2, 5005 | 2, 5008 | 2.
-- - Cả hai bảng đều là phía N của orders và không liên quan với nhau, nên join trực
--   tiếp cả hai sẽ sinh n x m dòng cho các đơn 5001, 5005, 5008.
-- Kiểm tra đối soát: tổng items_total = 12370000 = SUM(item_amount) của mọi dòng
-- hàng thuộc đơn 'settled' trong bảng order_items.
-- Giải thích bẫy:
-- - Câu ngây thơ `JOIN order_items ... LEFT JOIN shipments ... GROUP BY o.order_id`
--   sinh n x m dòng cho mỗi đơn: 5001 ra 1600000 | 6 | 6, 5005 ra 11000000 | 4 | 4,
--   5008 ra 5400000 | 4 | 4, còn 5003 ra 250000 | 2 | 2 (shipment_count sai).
-- - "Sửa" bằng SUM(DISTINCT oi.item_amount) cho 5001 ra 500000 (hai cuốn sách cùng
--   giá 300000 bị gộp), vẫn sai. COUNT(DISTINCT oi.item_id) và
--   COUNT(DISTINCT s.shipment_id) thì đúng vì đếm khoá, nhưng không cứu được SUM.
-- - Cách đúng: tiền tổng hợp từng nhánh về một dòng mỗi order_id, rồi join 1:1.
--   COALESCE cần cho 5007 và 5010 (không có kiện nào, LEFT JOIN cho NULL).
-- ============================================================================
SELECT o.order_id,
       i.items_total,
       i.item_count,
       COALESCE(s.shipment_count, 0) AS shipment_count
FROM orders o
LEFT JOIN (
  SELECT order_id,
         SUM(item_amount) AS items_total,
         COUNT(*)         AS item_count
  FROM order_items
  GROUP BY order_id
) AS i
  ON i.order_id = o.order_id
LEFT JOIN (
  SELECT order_id,
         COUNT(*) AS shipment_count
  FROM shipments
  GROUP BY order_id
) AS s
  ON s.order_id = o.order_id
WHERE o.status = 'settled'
ORDER BY o.order_id ASC;

-- ============================================================================
-- Bài 5. Kết quả mong đợi: 4 dòng:
--   201 | Minh Tran
--   202 | Lan Pham
--   204 | Thao Vu
--   207 | Nam Bui
-- Giải thích bẫy:
-- - Khách có đơn 'settled': 201, 202, 204, 206, 207. Bỏ 206 (có trong blacklist) còn
--   4 khách. 205 cũng bị chặn nhưng vốn đã không có đơn 'settled'.
-- - Nếu viết `customer_id NOT IN (SELECT customer_id FROM blacklist)`: 0 dòng. Entry 3
--   có customer_id NULL nên với mọi khách không bị chặn, biểu thức có vế
--   `x <> NULL` = UNKNOWN, cả biểu thức không bao giờ TRUE.
-- - Nếu thay EXISTS bằng `JOIN orders o ON ... AND o.status = 'settled'` mà không
--   GROUP BY / DISTINCT: 201 và 204 xuất hiện 2 lần (6 dòng), vì JOIN không phải
--   semi-join.
-- - Cách vá NOT IN hợp lệ: `NOT IN (SELECT customer_id FROM blacklist
--   WHERE customer_id IS NOT NULL)`, nhưng NOT EXISTS rõ ý và bền vững hơn.
-- ============================================================================
SELECT c.customer_id,
       c.full_name
FROM customers c
WHERE EXISTS (
        SELECT 1
        FROM orders o
        WHERE o.customer_id = c.customer_id
          AND o.status = 'settled'
      )
  AND NOT EXISTS (
        SELECT 1
        FROM blacklist b
        WHERE b.customer_id = c.customer_id
      )
ORDER BY c.customer_id ASC;

-- ============================================================================
-- Bài 6. Kết quả mong đợi: 4 dòng:
--   Can Tho     | 1 | 1 | 2700000
--   Da Nang     | 1 | 0 | 0
--   Ha Noi      | 3 | 3 | 2050000
--   Ho Chi Minh | 3 | 3 | 7620000
-- Kiểm tra đối soát: 2700000 + 0 + 2050000 + 7620000 = 12370000, khớp với tổng
-- items_total ở Bài 4. Tổng customer_count = 8 = số dòng của bảng customers.
-- Câu query nháp chỉ ra 3 dòng sai:
--   Can Tho     | 2 | 2 | 2700000
--   Ha Noi      | 6 | 6 | 2050000
--   Ho Chi Minh | 4 | 4 | 7620000
-- Các lỗi đã sửa:
-- 1) `WHERE o.status = 'settled'` lọc bảng phải sau khi ghép, biến LEFT JOIN thành
--    INNER JOIN: mất Da Nang (khách 203 chỉ có đơn 'pending') và mất các khách chưa
--    có đơn settled (205, 208). Chuyển điều kiện lên ON của orders.
-- 2) COUNT(c.customer_id) và COUNT(o.order_id) đếm theo số dòng hàng (grain sau
--    chuỗi customers -> orders -> order_items là dòng hàng). Dùng COUNT(DISTINCT ...)
--    trên khoá là hợp lệ ở đây vì ta đang ĐẾM khoá.
-- 3) SUM(oi.item_amount) ở mức lá không bị thổi phồng vì đây là một chuỗi 1:N thẳng
--    (mỗi dòng hàng chỉ xuất hiện một lần), nhưng phải bọc COALESCE(..., 0) để
--    Da Nang ra 0 thay vì NULL.
-- Cách tương đương: tiền tổng hợp đơn settled theo customer_id trong một subquery
-- rồi LEFT JOIN vào customers, cũng cho cùng 4 dòng.
-- ============================================================================
SELECT c.city,
       COUNT(DISTINCT c.customer_id)     AS customer_count,
       COUNT(DISTINCT o.order_id)        AS settled_orders,
       COALESCE(SUM(oi.item_amount), 0)  AS settled_items_total
FROM customers c
LEFT JOIN orders o
  ON o.customer_id = c.customer_id
 AND o.status = 'settled'
LEFT JOIN order_items oi
  ON oi.order_id = o.order_id
GROUP BY c.city
ORDER BY c.city ASC;
