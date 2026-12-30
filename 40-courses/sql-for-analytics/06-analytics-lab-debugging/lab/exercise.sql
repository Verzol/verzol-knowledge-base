-- Lab 06: Hands-on Analytics Lab - Deduplication, SCD Type 2, Cohorts và Query Debugging
--
-- Bối cảnh: Bạn là analytics engineer của một cổng thanh toán số. Webhook đối tác đẩy
-- sự kiện thanh toán vào raw_payment_events, có bản giao lặp và version cũ đến muộn;
-- lịch sử segment khách nằm ở customer_segment_history (SCD Type 2), ngày đăng ký ở
-- customers. Cả 6 bài dùng ba bảng này. Tiền tính bằng VND, dữ liệu giả lập và ẩn danh.
--
-- Chạy trên SQLite 3.25+ (cần window functions), ví dụ: sqlite3 lab06.db < exercise.sql
-- Lab dùng date() / strftime() của SQLite. Trên PostgreSQL thay bằng date_trunc(),
-- generate_series() và phép cộng interval.
-- Quy ước thời gian: mọi cột thời gian là TEXT dạng 'YYYY-MM-DD HH:MM:SS', nên so sánh
-- chuỗi cũng chính là so sánh thời gian. Không cột nào chứa NULL.
-- Mỗi bài là MỘT câu lệnh SELECT (có thể mở đầu bằng WITH hoặc WITH RECURSIVE).
-- Hãy xem dữ liệu trước khi làm: SELECT * FROM raw_payment_events ORDER BY ingest_id;

DROP TABLE IF EXISTS raw_payment_events;
DROP TABLE IF EXISTS customer_segment_history;
DROP TABLE IF EXISTS customers;

-- Bảng customers: mỗi dòng là một khách hàng đăng ký ví thanh toán.
CREATE TABLE customers (
  customer_id    INTEGER PRIMARY KEY,  -- mã khách hàng: 201 đến 208
  signup_at      TEXT    NOT NULL,     -- thời điểm đăng ký 'YYYY-MM-DD HH:MM:SS'; quyết định cohort tháng
  signup_channel TEXT    NOT NULL      -- kênh đăng ký: 'app' hoặc 'web'
);

-- Bảng customer_segment_history: mỗi dòng là một version segment của một khách (SCD Type 2).
CREATE TABLE customer_segment_history (
  customer_sk INTEGER PRIMARY KEY,  -- surrogate key của version, 1 đến 12
  customer_id INTEGER NOT NULL,     -- mã khách hàng, tham chiếu customers.customer_id
  segment     TEXT    NOT NULL,     -- phân khúc: 'mass', 'affluent' hoặc 'priority'
  valid_from  TEXT    NOT NULL,     -- bắt đầu hiệu lực, THUỘC khoảng (khoảng nửa mở [valid_from, valid_to))
  valid_to    TEXT    NOT NULL,     -- hết hiệu lực, KHÔNG thuộc khoảng; '9999-12-31 00:00:00' nghĩa là đang hiệu lực
  is_current  INTEGER NOT NULL      -- 1 nếu là version hiện hành hôm nay, 0 nếu là version cũ
);

-- Bảng raw_payment_events: mỗi dòng là MỘT LẦN GIAO một version của một thanh toán từ webhook.
CREATE TABLE raw_payment_events (
  ingest_id   INTEGER PRIMARY KEY,  -- mã bản giao, duy nhất, tăng dần theo thứ tự nạp vào kho
  event_id    TEXT    NOT NULL,     -- mã thanh toán nghiệp vụ 'PAY-01' đến 'PAY-17'; có thể lặp lại giữa các bản giao
  customer_id INTEGER NOT NULL,     -- khách trả tiền, tham chiếu customers.customer_id
  status      TEXT    NOT NULL,     -- trạng thái của version này: 'authorized', 'settled', 'failed' hoặc 'refunded'
  amount_vnd  INTEGER NOT NULL,     -- số tiền thanh toán (VND) theo version này
  event_time  TEXT    NOT NULL,     -- thời điểm khách tạo thanh toán; GIỐNG NHAU ở mọi version của cùng event_id
  updated_at  TEXT    NOT NULL,     -- thời điểm hệ nguồn tạo version này; version mới hơn có updated_at lớn hơn
  ingested_at TEXT    NOT NULL      -- thời điểm bản giao được nạp vào kho; bản retry có thể đến muộn
);

INSERT INTO customers (customer_id, signup_at, signup_channel) VALUES
  (201, '2026-08-05 10:00:00', 'app'),
  (202, '2026-08-20 15:30:00', 'web'),
  (203, '2026-08-31 23:40:00', 'app'),
  (204, '2026-09-02 09:00:00', 'web'),
  (205, '2026-09-15 12:00:00', 'app'),
  (206, '2026-09-28 18:00:00', 'web'),
  (207, '2026-10-03 08:00:00', 'app'),
  (208, '2026-10-19 20:00:00', 'web');

INSERT INTO customer_segment_history (customer_sk, customer_id, segment, valid_from, valid_to, is_current) VALUES
  ( 1, 201, 'mass',     '2026-08-05 10:00:00', '2026-10-15 00:00:00', 0),
  ( 2, 201, 'affluent', '2026-10-15 00:00:00', '9999-12-31 00:00:00', 1),
  ( 3, 202, 'mass',     '2026-08-20 15:30:00', '9999-12-31 00:00:00', 1),
  ( 4, 203, 'mass',     '2026-08-31 23:40:00', '2026-10-01 00:00:00', 0),
  ( 5, 203, 'priority', '2026-10-01 00:00:00', '9999-12-31 00:00:00', 1),
  ( 6, 204, 'affluent', '2026-09-02 09:00:00', '2026-11-01 00:00:00', 0),
  ( 7, 204, 'priority', '2026-11-01 00:00:00', '9999-12-31 00:00:00', 1),
  ( 8, 205, 'mass',     '2026-09-15 12:00:00', '2026-10-20 00:00:00', 0),
  ( 9, 205, 'affluent', '2026-10-20 00:00:00', '9999-12-31 00:00:00', 1),
  (10, 206, 'mass',     '2026-09-28 18:00:00', '9999-12-31 00:00:00', 1),
  (11, 207, 'mass',     '2026-10-03 08:00:00', '9999-12-31 00:00:00', 1),
  (12, 208, 'mass',     '2026-10-19 20:00:00', '9999-12-31 00:00:00', 1);

INSERT INTO raw_payment_events (ingest_id, event_id, customer_id, status, amount_vnd, event_time, updated_at, ingested_at) VALUES
  ( 1, 'PAY-01', 201, 'authorized',  500000, '2026-08-06 09:00:00', '2026-08-06 09:00:05', '2026-08-06 09:01:00'),
  ( 2, 'PAY-01', 201, 'settled',     500000, '2026-08-06 09:00:00', '2026-08-06 09:10:00', '2026-08-06 09:11:00'),
  ( 3, 'PAY-02', 202, 'settled',     300000, '2026-08-25 14:00:00', '2026-08-25 14:05:00', '2026-08-25 14:06:00'),
  ( 4, 'PAY-02', 202, 'settled',     300000, '2026-08-25 14:00:00', '2026-08-25 14:05:00', '2026-08-25 14:20:00'),
  ( 5, 'PAY-03', 203, 'settled',     200000, '2026-08-31 23:50:00', '2026-08-31 23:55:00', '2026-09-01 00:02:00'),
  ( 6, 'PAY-04', 204, 'settled',    1000000, '2026-09-03 10:00:00', '2026-09-03 10:04:00', '2026-09-03 10:05:00'),
  ( 7, 'PAY-05', 201, 'settled',     450000, '2026-09-10 11:00:00', '2026-09-10 11:03:00', '2026-09-10 11:04:00'),
  ( 8, 'PAY-06', 205, 'authorized',  800000, '2026-09-20 16:00:00', '2026-09-20 16:00:10', '2026-09-20 16:01:00'),
  ( 9, 'PAY-06', 205, 'failed',      800000, '2026-09-20 16:00:00', '2026-09-20 16:02:00', '2026-09-20 16:03:00'),
  (10, 'PAY-07', 204, 'settled',     100000, '2026-09-29 20:00:00', '2026-09-29 20:02:00', '2026-09-29 20:03:00'),
  (11, 'PAY-08', 207, 'settled',     150000, '2026-10-04 19:00:00', '2026-10-04 19:01:00', '2026-10-04 19:02:00'),
  (12, 'PAY-09', 203, 'authorized',  250000, '2026-10-05 08:30:00', '2026-10-05 08:30:05', '2026-10-05 08:31:00'),
  (13, 'PAY-09', 203, 'settled',     250000, '2026-10-05 08:30:00', '2026-10-05 08:40:00', '2026-10-05 08:41:00'),
  (14, 'PAY-09', 203, 'authorized',  250000, '2026-10-05 08:30:00', '2026-10-05 08:30:05', '2026-10-05 09:30:00'),
  (15, 'PAY-10', 207, 'settled',     500000, '2026-10-06 10:00:00', '2026-10-06 10:01:00', '2026-10-06 10:02:00'),
  (16, 'PAY-11', 204, 'settled',     900000, '2026-10-07 13:00:00', '2026-10-07 13:05:00', '2026-10-07 13:06:00'),
  (17, 'PAY-11', 204, 'settled',     950000, '2026-10-07 13:00:00', '2026-10-07 13:05:00', '2026-10-07 15:00:00'),
  (18, 'PAY-10', 207, 'refunded',    500000, '2026-10-06 10:00:00', '2026-10-08 09:00:00', '2026-10-08 09:01:00'),
  (19, 'PAY-12', 202, 'failed',      400000, '2026-10-09 10:00:00', '2026-10-09 10:00:30', '2026-10-09 10:01:00'),
  (20, 'PAY-13', 201, 'settled',     700000, '2026-10-15 00:00:00', '2026-10-15 00:01:00', '2026-10-15 00:02:00'),
  (21, 'PAY-14', 205, 'settled',     600000, '2026-10-20 00:00:00', '2026-10-20 00:02:00', '2026-10-20 00:03:00'),
  (22, 'PAY-15', 204, 'settled',     300000, '2026-11-02 09:00:00', '2026-11-02 09:01:00', '2026-11-02 09:02:00'),
  (23, 'PAY-16', 207, 'settled',     200000, '2026-11-03 12:00:00', '2026-11-03 12:02:00', '2026-11-03 12:03:00'),
  (24, 'PAY-17', 202, 'settled',     350000, '2026-11-05 15:00:00', '2026-11-05 15:01:00', '2026-11-05 15:02:00');

-- ============================================================================
-- Bài 1 (Phát hiện bản giao lặp - kiểm tra grain của bảng thô):
-- Tình huống: Trước khi khử trùng, đội data muốn biết event_id nào bị giao nhiều lần,
-- và trong số đó bao nhiêu bản là giao lặp trùng đúng version (cùng updated_at).
-- Bảng: raw_payment_events
-- Cột kết quả (đúng thứ tự):
--   - event_id
--   - delivery_count = số dòng (số lần giao) của event_id đó
--   - version_count = số giá trị updated_at khác nhau của event_id đó
--   - same_version_extra = delivery_count - version_count
-- Điều kiện: chỉ giữ các event_id có delivery_count > 1.
-- Sắp xếp: event_id tăng dần.
-- ============================================================================


-- ============================================================================
-- Bài 2 (Khử trùng tất định bằng ROW_NUMBER và tie-breaker):
-- Tình huống: Dựng bảng "phiên bản mới nhất" của mỗi thanh toán: đúng một dòng cho
-- mỗi event_id, chạy lại bao nhiêu lần cũng phải ra cùng kết quả.
-- Bảng: raw_payment_events
-- Cột kết quả (đúng thứ tự):
--   - event_id = mã thanh toán (lấy từ bản giao được chọn)
--   - customer_id = mã khách trả tiền (lấy từ bản giao được chọn)
--   - status = trạng thái của bản giao được chọn
--   - amount_vnd = số tiền (VND) của bản giao được chọn
--   - event_time = thời điểm tạo thanh toán (lấy từ bản giao được chọn)
--   - ingest_id = mã của bản giao được chọn
-- Điều kiện: với mỗi event_id chọn đúng 1 bản giao theo luật:
--   1) Bản có updated_at lớn nhất thắng (version mới nhất ở hệ nguồn); KHÔNG dựa
--      vào ingested_at, vì bản retry của version cũ có thể đến muộn.
--   2) Nếu nhiều bản trùng updated_at lớn nhất, chọn bản có ingest_id lớn hơn (bản
--      phát lại sau, đã được hệ nguồn sửa số tiền).
--   3) Giữ mọi status, kể cả 'failed' và 'refunded'.
-- Sắp xếp: event_id tăng dần.
-- Lưu ý: SQLite không có QUALIFY và không cho dùng window function trong WHERE:
-- tính ROW_NUMBER() trong một CTE rồi lọc rn = 1 ở query bên ngoài.
-- ============================================================================


-- ============================================================================
-- Bài 3 (Point-in-time join với SCD Type 2):
-- Tình huống: Báo cáo doanh thu tháng 10/2026 theo segment của khách TẠI THỜI ĐIỂM
-- thanh toán (không phải segment hôm nay).
-- Bảng: raw_payment_events, customer_segment_history
-- Cột kết quả (đúng thứ tự):
--   - segment
--   - settled_events = số thanh toán thuộc segment đó
--   - settled_amount = tổng amount_vnd của các thanh toán đó (VND)
-- Điều kiện:
--   1) Chỉ dùng phiên bản mới nhất của mỗi event_id (luật của Bài 2), rồi MỚI lọc
--      status = 'settled' trên phiên bản đó.
--   2) event_time từ '2026-10-01 00:00:00' (gồm) đến trước '2026-11-01 00:00:00'.
--   3) Segment là version lịch sử của cùng customer_id thoả
--      valid_from <= event_time < valid_to (khoảng nửa mở).
-- Sắp xếp: segment tăng dần.
-- Lưu ý: không dùng is_current để lấy segment. Có thanh toán xảy ra đúng mốc đổi
-- segment, hãy kiểm tra kỹ điều kiện biên.
-- ============================================================================


-- ============================================================================
-- Bài 4 (Kiểm tra bất biến trước khi tin số liệu):
-- Tình huống: Trước khi gửi báo cáo của Bài 3, viết một câu query in ra bảng kiểm
-- tra; mỗi dòng là một bất biến kèm kết quả PASS / FAIL.
-- Bảng: raw_payment_events, customer_segment_history
-- Cột kết quả (đúng thứ tự):
--   - check_id = số nguyên từ 1 đến 5 như danh sách bên dưới
--   - check_name = đúng chuỗi tên như danh sách bên dưới
--   - expected_value = giá trị kỳ vọng (số nguyên)
--   - actual_value = giá trị đo được (số nguyên)
--   - check_status = 'PASS' nếu expected_value = actual_value, ngược lại 'FAIL'
-- Điều kiện: đúng 5 dòng:
--   1) 'dedup_one_row_per_event': expected = số event_id khác nhau trong bảng thô;
--      actual = số dòng của bảng phiên bản mới nhất (kết quả Bài 2).
--   2) 'scd_no_overlapping_versions': expected = 0; actual = số cặp version a, b của
--      cùng customer_id, a.customer_sk < b.customer_sk, có khoảng giao nhau:
--      a.valid_from < b.valid_to AND b.valid_from < a.valid_to.
--   3) 'oct_halfopen_join_row_count': expected = số thanh toán settled tháng 10 (tập
--      đầu vào của Bài 3, trước khi join); actual = số dòng sau join nửa mở của Bài 3.
--   4) 'oct_halfopen_join_amount': như 3) nhưng so tổng amount_vnd thay cho số dòng.
--   5) 'oct_between_join_row_count': expected như 3); actual = số dòng nếu join bằng
--      event_time BETWEEN valid_from AND valid_to.
-- Sắp xếp: check_id tăng dần.
-- Lưu ý: check 5 cố ý chạy lại câu join sai để thấy bất biến bị vỡ. Dùng UNION ALL
-- để ghép các dòng kiểm tra.
-- ============================================================================


-- ============================================================================
-- Bài 5 (Monthly cohort retention):
-- Tình huống: Ban sản phẩm hỏi: trong mỗi cohort theo tháng đăng ký, bao nhiêu phần
-- trăm khách có thanh toán settled ở tháng thứ 0, 1, 2, ... sau khi đăng ký.
-- Bảng: customers, raw_payment_events
-- Cột kết quả (đúng thứ tự):
--   - cohort_month = tháng đăng ký dạng 'YYYY-MM' lấy từ signup_at
--   - cohort_size = số khách đăng ký trong cohort, đếm trên TẤT CẢ khách của bảng customers, kể cả khách chưa từng thanh toán
--   - month_offset = (năm * 12 + tháng) của event_time - (năm * 12 + tháng) của signup_at; 0 là cùng tháng
--   - active_customers = số khách KHÁC NHAU của cohort có ít nhất một thanh toán settled trong tháng đó
--   - retention_pct = ROUND(100.0 * active_customers / cohort_size, 1)
-- Điều kiện:
--   - Thanh toán lấy theo phiên bản mới nhất (luật Bài 2), rồi lọc status = 'settled'.
--   - Chỉ in các cặp (cohort_month, month_offset) có active_customers > 0.
-- Sắp xếp: cohort_month tăng dần, rồi month_offset tăng dần.
-- Lưu ý: một khách thanh toán nhiều lần trong một tháng vẫn chỉ tính là 1 khách.
-- ============================================================================


-- ============================================================================
-- Bài 6 (Debug rolling 7 ngày lịch):
-- Tình huống: Dashboard vận hành cần doanh thu settled theo ngày và tổng trượt 7 ngày
-- lịch cho 11 ngày đầu tháng 10/2026. Câu query nháp bên dưới cho số sai; hãy viết
-- lại cho đúng yêu cầu.
-- Bảng: raw_payment_events
-- Cột kết quả (đúng thứ tự):
--   - activity_date = ngày dạng 'YYYY-MM-DD'
--   - daily_amount = tổng amount_vnd của các thanh toán settled có event_time thuộc ngày đó; 0 nếu ngày đó không có thanh toán settled
--   - rolling_7d_amount = tổng daily_amount của chính ngày đó và 6 ngày lịch liền trước (với các ngày đầu tháng 10, cửa sổ lùi về cả cuối tháng 9)
-- Điều kiện:
--   - Đúng 1 dòng cho mỗi ngày từ '2026-10-01' đến '2026-10-11' (11 dòng), kể cả
--     ngày không có thanh toán.
--   - Thanh toán lấy theo phiên bản mới nhất (luật Bài 2), rồi mới lọc status = 'settled'.
-- Sắp xếp: activity_date tăng dần.
-- Lưu ý: ROWS BETWEEN 6 PRECEDING AND CURRENT ROW đếm 7 DÒNG, không phải 7 ngày.
-- Có thể sinh dãy ngày bằng WITH RECURSIVE và date(ngay, '+1 day').
-- Câu query nháp:
--
-- SELECT date(event_time) AS activity_date,
--        SUM(amount_vnd) AS daily_amount,
--        SUM(SUM(amount_vnd)) OVER (
--          ORDER BY date(event_time)
--          ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
--        ) AS rolling_7d_amount
-- FROM raw_payment_events
-- WHERE status = 'settled'
--   AND date(event_time) BETWEEN '2026-10-01' AND '2026-10-11'
-- GROUP BY date(event_time)
-- ORDER BY activity_date;
--
-- Hãy viết lại câu query hoàn chỉnh, sửa hết các lỗi của câu nháp.
-- ============================================================================
