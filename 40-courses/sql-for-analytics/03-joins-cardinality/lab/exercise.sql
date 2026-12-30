-- Lab 03: Multi-table JOINs, Cardinality (1:1, 1:N) và Semi/Anti-Joins
--
-- Bối cảnh: Bạn là data analyst của một cổng thanh toán có sàn thương mại điện tử đi
-- kèm. Mỗi đơn (orders) của khách (customers) gồm nhiều dòng hàng (order_items) và có
-- thể được giao thành nhiều kiện (shipments); bộ phận rủi ro giữ danh sách chặn
-- (blacklist). Tiền tính bằng VND. Dữ liệu giả lập, đã ẩn danh. Cả 5 bảng đều được
-- dùng ở ít nhất một bài.
--
-- Chạy được trên SQLite 3, PostgreSQL và DuckDB:
--   SQLite:     sqlite3 lab03.db < exercise.sql
--   PostgreSQL: psql -d <db> -f exercise.sql
--   DuckDB:     duckdb lab03.duckdb < exercise.sql
-- Tự viết câu lệnh SQL dưới mỗi đề bài trước khi đối chiếu với solution.sql.
-- Mỗi bài chỉ cần MỘT câu lệnh SELECT.

DROP TABLE IF EXISTS blacklist;
DROP TABLE IF EXISTS shipments;
DROP TABLE IF EXISTS order_items;
DROP TABLE IF EXISTS orders;
DROP TABLE IF EXISTS customers;

-- Bảng customers: mỗi dòng là một khách hàng đã mở ví trên cổng thanh toán.
CREATE TABLE customers (
  customer_id INTEGER      PRIMARY KEY,      -- mã khách, 201 đến 208
  full_name   VARCHAR(100) NOT NULL,         -- tên khách (giả lập)
  segment     VARCHAR(20)  NOT NULL,         -- hạng khách: 'retail' hoặc 'premium'
  city        VARCHAR(50)  NOT NULL          -- thành phố: 'Ha Noi', 'Ho Chi Minh', 'Da Nang', 'Can Tho'
);

-- Bảng orders: mỗi dòng là một đơn thanh toán của một khách (quan hệ customers 1:N orders).
CREATE TABLE orders (
  order_id    INTEGER     PRIMARY KEY,       -- mã đơn, 5001 đến 5010
  customer_id INTEGER     NOT NULL REFERENCES customers (customer_id), -- khách đặt đơn
  order_date  DATE        NOT NULL,          -- ngày tạo đơn
  channel     VARCHAR(20) NOT NULL,          -- kênh: 'app', 'web' hoặc 'qr_pos' (quét QR tại quầy)
  status      VARCHAR(20) NOT NULL           -- 'settled' đã thanh toán, 'pending' đang chờ, 'cancelled' đã huỷ, 'refunded' đã hoàn tiền
);

-- Bảng order_items: mỗi dòng là một dòng hàng trong một đơn (quan hệ orders 1:N order_items).
CREATE TABLE order_items (
  item_id     INTEGER     PRIMARY KEY,       -- mã dòng hàng, 1 đến 15
  order_id    INTEGER     NOT NULL REFERENCES orders (order_id), -- đơn chứa dòng hàng
  sku         VARCHAR(30) NOT NULL,          -- mã sản phẩm
  item_amount INTEGER     NOT NULL           -- thành tiền của dòng hàng (VND)
);

-- Bảng shipments: mỗi dòng là một kiện giao của một đơn (quan hệ orders 1:N shipments, độc lập với order_items).
CREATE TABLE shipments (
  shipment_id INTEGER     PRIMARY KEY,       -- mã kiện, 71 đến 79
  order_id    INTEGER     NOT NULL REFERENCES orders (order_id), -- đơn được giao
  carrier     VARCHAR(30) NOT NULL,          -- đơn vị vận chuyển: 'FastShip' hoặc 'CityPost'
  status      VARCHAR(20) NOT NULL,          -- 'delivered' đã giao, 'in_transit' đang giao, 'returned' bị hoàn về
  shipped_on  DATE        NOT NULL           -- ngày bàn giao kiện cho đơn vị vận chuyển
);

-- Bảng blacklist: mỗi dòng là một entry trong danh sách chặn của bộ phận rủi ro.
CREATE TABLE blacklist (
  entry_id    INTEGER     PRIMARY KEY,       -- mã entry, 1 đến 4
  customer_id INTEGER,                       -- khách bị chặn; NULL nếu entry chưa gắn được với khách nào (ví dụ trùng tên trong danh sách sanctions)
  list_source VARCHAR(20) NOT NULL,          -- nguồn: 'fraud_team' hoặc 'sanctions'
  listed_on   DATE        NOT NULL           -- ngày đưa vào danh sách
);

INSERT INTO customers (customer_id, full_name, segment, city) VALUES
  (201, 'Minh Tran', 'premium', 'Ha Noi'),
  (202, 'Lan Pham',  'retail',  'Ho Chi Minh'),
  (203, 'Huy Le',    'retail',  'Da Nang'),
  (204, 'Thao Vu',   'premium', 'Ho Chi Minh'),
  (205, 'Khoa Do',   'retail',  'Ha Noi'),
  (206, 'Mai Hoang', 'retail',  'Can Tho'),
  (207, 'Nam Bui',   'premium', 'Ha Noi'),
  (208, 'Linh Dang', 'retail',  'Ho Chi Minh');

INSERT INTO orders (order_id, customer_id, order_date, channel, status) VALUES
  (5001, 201, '2026-10-01', 'app',    'settled'),
  (5002, 202, '2026-10-01', 'web',    'settled'),
  (5003, 201, '2026-10-02', 'web',    'settled'),
  (5004, 203, '2026-10-02', 'app',    'pending'),
  (5005, 204, '2026-10-03', 'app',    'settled'),
  (5006, 205, '2026-10-03', 'web',    'cancelled'),
  (5007, 204, '2026-10-04', 'qr_pos', 'settled'),
  (5008, 206, '2026-10-04', 'app',    'settled'),
  (5009, 202, '2026-10-05', 'web',    'refunded'),
  (5010, 207, '2026-10-05', 'web',    'settled');

INSERT INTO order_items (item_id, order_id, sku, item_amount) VALUES
  (1,  5001, 'BOOK-ENG-A1',  300000),
  (2,  5001, 'BOOK-ENG-A2',  300000),
  (3,  5001, 'PEN-SET',      200000),
  (4,  5002, 'PHONE-X',     2000000),
  (5,  5003, 'PHONE-CASE',   150000),
  (6,  5003, 'USB-CABLE',    100000),
  (7,  5004, 'DESK-LAMP',    600000),
  (8,  5005, 'TV-55',       5000000),
  (9,  5005, 'WALL-MOUNT',   500000),
  (10, 5006, 'RUN-SHOE',     900000),
  (11, 5007, 'COFFEE-BEAN',  120000),
  (12, 5008, 'OFFICE-DESK', 1500000),
  (13, 5008, 'OFFICE-CHAIR',1200000),
  (14, 5009, 'SMART-WATCH', 3000000),
  (15, 5010, 'IELTS-COURSE',1000000);

INSERT INTO shipments (shipment_id, order_id, carrier, status, shipped_on) VALUES
  (71, 5001, 'FastShip', 'delivered',  '2026-10-02'),
  (72, 5001, 'CityPost', 'delivered',  '2026-10-03'),
  (73, 5002, 'FastShip', 'delivered',  '2026-10-02'),
  (74, 5003, 'CityPost', 'in_transit', '2026-10-03'),
  (75, 5005, 'FastShip', 'delivered',  '2026-10-04'),
  (76, 5005, 'FastShip', 'returned',   '2026-10-05'),
  (77, 5008, 'CityPost', 'delivered',  '2026-10-05'),
  (78, 5008, 'FastShip', 'in_transit', '2026-10-06'),
  (79, 5009, 'CityPost', 'returned',   '2026-10-06');

INSERT INTO blacklist (entry_id, customer_id, list_source, listed_on) VALUES
  (1, 205,  'fraud_team', '2026-09-15'),
  (2, 209,  'sanctions',  '2026-09-20'),
  (3, NULL, 'sanctions',  '2026-09-28'),
  (4, 206,  'fraud_team', '2026-10-01');

-- ============================================================================
-- Bài 1 (INNER JOIN ba bảng và grain của kết quả):
-- Tình huống: Đội chăm sóc khách VIP muốn xem từng dòng hàng mà khách hạng premium đã đặt.
-- Bảng: customers, orders, order_items
-- Cột kết quả (đúng thứ tự): order_id, item_id, full_name, sku, item_amount
-- Điều kiện: customers.segment = 'premium'; lấy đơn ở mọi trạng thái.
-- Sắp xếp: order_id tăng dần, rồi item_id tăng dần.
-- Lưu ý: mỗi dòng kết quả là MỘT dòng hàng (grain của order_items), không phải một đơn.
-- ============================================================================


-- ============================================================================
-- Bài 2 (LEFT JOIN: đặt điều kiện bảng phải ở ON và đếm đúng sau LEFT JOIN):
-- Tình huống: Báo cáo CRM cần MỌI khách hàng, kèm số đơn đã thanh toán và ngày của
-- đơn thanh toán gần nhất, kể cả khách chưa có đơn thanh toán nào.
-- Bảng: customers, orders
-- Cột kết quả (đúng thứ tự):
--   - customer_id, full_name
--   - settled_orders = số đơn có status 'settled' của khách; 0 nếu không có đơn nào như vậy
--   - last_settled_on = order_date lớn nhất trong các đơn 'settled' của khách; NULL nếu không có
-- Điều kiện: đủ cả 8 khách trong bảng customers, mỗi khách đúng một dòng.
-- Sắp xếp: customer_id tăng dần.
-- ============================================================================


-- ============================================================================
-- Bài 3 (Anti-join bằng LEFT JOIN ... IS NULL, cố ý dùng WHERE với bảng phải):
-- Tình huống: Đội vận hành cần danh sách đơn đã thanh toán nhưng CHƯA có kiện nào
-- được giao thành công, để chủ động liên hệ khách.
-- Bảng: orders, shipments
-- Cột kết quả (đúng thứ tự): order_id, customer_id, channel, order_date
-- Điều kiện:
--   1) orders.status = 'settled'.
--   2) Đơn KHÔNG có shipment nào với shipments.status = 'delivered'. Đơn chưa có
--      shipment nào cũng tính là chưa giao thành công.
--   3) Mỗi đơn xuất hiện đúng một lần.
-- Sắp xếp: order_id tăng dần.
-- Lưu ý: đơn có một kiện 'delivered' và một kiện khác 'returned' hoặc 'in_transit'
-- vẫn là ĐÃ giao thành công, không được xuất hiện.
-- ============================================================================


-- ============================================================================
-- Bài 4 (Join fan-out với hai bảng con 1:N độc lập):
-- Tình huống: Kế toán cần đối soát từng đơn đã thanh toán: tổng tiền hàng, số dòng
-- hàng và số kiện giao.
-- Bảng: orders, order_items, shipments
-- Cột kết quả (đúng thứ tự):
--   - order_id
--   - items_total = SUM(item_amount) của các dòng hàng thuộc đơn (VND)
--   - item_count = số dòng hàng của đơn
--   - shipment_count = số kiện giao của đơn; 0 nếu đơn chưa có kiện nào
-- Điều kiện: orders.status = 'settled'; mỗi đơn đúng một dòng.
-- Sắp xếp: order_id tăng dần.
-- Lưu ý:
--   - Trước khi viết, hãy kiểm chứng cardinality: chạy thử
--     SELECT order_id, COUNT(*) FROM shipments GROUP BY order_id HAVING COUNT(*) > 1
--     (và tương tự trên order_items). Có dòng trả về nghĩa là bảng đó là phía N.
--   - Tự kiểm tra lại: đơn 5001 có 3 dòng hàng tổng 800000 và 2 kiện. Nếu bạn ra
--     1600000 là đã dính fan-out. Dùng DISTINCT không phải cách sửa đúng.
--   - Câu lệnh cuối cùng bạn chạy phải là câu trả lời của bài.
-- ============================================================================


-- ============================================================================
-- Bài 5 (Semi-join và anti-join an toàn với NULL):
-- Tình huống: Marketing muốn gửi ưu đãi cho khách đã có ít nhất một đơn thanh toán
-- và không nằm trong danh sách chặn.
-- Bảng: customers, orders, blacklist
-- Cột kết quả (đúng thứ tự): customer_id, full_name
-- Điều kiện:
--   1) Khách có ít nhất một đơn với orders.status = 'settled'; mỗi khách chỉ xuất
--      hiện MỘT lần dù có nhiều đơn.
--   2) customer_id của khách không xuất hiện trong blacklist.customer_id.
-- Sắp xếp: customer_id tăng dần.
-- Lưu ý: blacklist có một entry với customer_id NULL (chưa gắn được khách). Entry này
-- không được làm mất khách hợp lệ nào. Hãy thử cả NOT IN để thấy điều gì xảy ra.
-- ============================================================================


-- ============================================================================
-- Bài 6 (Debug báo cáo theo thành phố bị sai):
-- Tình huống: Ban giám đốc cần báo cáo theo thành phố. Một câu query nháp đã có sẵn
-- nhưng cho kết quả sai: thiếu thành phố và số đếm bị thổi phồng. Hãy viết lại.
-- Bảng: customers, orders, order_items
-- Cột kết quả (đúng thứ tự):
--   - city
--   - customer_count = số khách của thành phố (tính cả khách chưa có đơn nào)
--   - settled_orders = số đơn có status 'settled' của các khách thuộc thành phố; 0 nếu không có
--   - settled_items_total = tổng item_amount của các đơn 'settled' đó (VND); 0 nếu không có
-- Điều kiện: đủ cả 4 thành phố có trong bảng customers, mỗi thành phố đúng một dòng.
-- Sắp xếp: city tăng dần.
-- Câu query nháp:
--
-- SELECT c.city,
--        COUNT(c.customer_id) AS customer_count,
--        COUNT(o.order_id)    AS settled_orders,
--        SUM(oi.item_amount)  AS settled_items_total
-- FROM customers c
-- LEFT JOIN orders o       ON o.customer_id = c.customer_id
-- LEFT JOIN order_items oi ON oi.order_id = o.order_id
-- WHERE o.status = 'settled'
-- GROUP BY c.city
-- ORDER BY c.city;
--
-- Hãy viết lại câu query hoàn chỉnh, sửa hết các lỗi.
-- ============================================================================
