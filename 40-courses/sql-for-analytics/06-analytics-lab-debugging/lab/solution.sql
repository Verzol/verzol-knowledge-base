-- Lab 06: Lời giải chi tiết (chạy tiếp sau khi đã nạp bảng và dữ liệu từ exercise.sql).
-- Luật khử trùng dùng chung cho mọi bài:
--   ROW_NUMBER() OVER (PARTITION BY event_id ORDER BY updated_at DESC, ingest_id DESC) = 1,
--   và chỉ lọc status SAU khi đã chọn rn = 1.

-- ============================================================================
-- Bài 1. Kết quả mong đợi: 6 dòng theo đúng thứ tự:
--   PAY-01 | 2 | 2 | 0
--   PAY-02 | 2 | 1 | 1
--   PAY-06 | 2 | 2 | 0
--   PAY-09 | 3 | 2 | 1
--   PAY-10 | 2 | 2 | 0
--   PAY-11 | 2 | 1 | 1
-- Giải thích:
-- - Bảng thô có 24 dòng nhưng chỉ 17 event_id: 7 dòng thừa (1+1+1+2+1+1).
-- - same_version_extra > 0 (PAY-02, PAY-09, PAY-11) đánh dấu chỗ có bản giao trùng
--   updated_at: ở đó ORDER BY updated_at DESC là chưa đủ, phải có tie-breaker.
-- - Điều kiện delivery_count > 1 phải đặt ở HAVING (sau GROUP BY), không đặt ở WHERE.
-- ============================================================================
SELECT event_id,
       COUNT(*)                              AS delivery_count,
       COUNT(DISTINCT updated_at)            AS version_count,
       COUNT(*) - COUNT(DISTINCT updated_at) AS same_version_extra
FROM raw_payment_events
GROUP BY event_id
HAVING COUNT(*) > 1
ORDER BY event_id;

-- ============================================================================
-- Bài 2. Kết quả mong đợi: 17 dòng theo đúng thứ tự:
--   PAY-01 | 201 | settled  |  500000 | 2026-08-06 09:00:00 |  2
--   PAY-02 | 202 | settled  |  300000 | 2026-08-25 14:00:00 |  4
--   PAY-03 | 203 | settled  |  200000 | 2026-08-31 23:50:00 |  5
--   PAY-04 | 204 | settled  | 1000000 | 2026-09-03 10:00:00 |  6
--   PAY-05 | 201 | settled  |  450000 | 2026-09-10 11:00:00 |  7
--   PAY-06 | 205 | failed   |  800000 | 2026-09-20 16:00:00 |  9
--   PAY-07 | 204 | settled  |  100000 | 2026-09-29 20:00:00 | 10
--   PAY-08 | 207 | settled  |  150000 | 2026-10-04 19:00:00 | 11
--   PAY-09 | 203 | settled  |  250000 | 2026-10-05 08:30:00 | 13
--   PAY-10 | 207 | refunded |  500000 | 2026-10-06 10:00:00 | 18
--   PAY-11 | 204 | settled  |  950000 | 2026-10-07 13:00:00 | 17
--   PAY-12 | 202 | failed   |  400000 | 2026-10-09 10:00:00 | 19
--   PAY-13 | 201 | settled  |  700000 | 2026-10-15 00:00:00 | 20
--   PAY-14 | 205 | settled  |  600000 | 2026-10-20 00:00:00 | 21
--   PAY-15 | 204 | settled  |  300000 | 2026-11-02 09:00:00 | 22
--   PAY-16 | 207 | settled  |  200000 | 2026-11-03 12:00:00 | 23
--   PAY-17 | 202 | settled  |  350000 | 2026-11-05 15:00:00 | 24
-- Giải thích bẫy:
-- - ORDER BY ingested_at DESC chọn bản đến sau cùng: PAY-09 sẽ lấy ingest 14 (retry
--   của version 'authorized' cũ, đến lúc 09:30) thay vì ingest 13 'settled'.
-- - Chỉ ORDER BY updated_at DESC: PAY-11 có hai bản cùng updated_at 13:05:00, hoà
--   nhau trên khoá sắp xếp nên không có thứ tự được cam kết; rn = 1 có thể là
--   900000 hoặc 950000 (mất tính idempotent).
--   ingest_id DESC khoá cứng lựa chọn là ingest 17 (950000).
-- ============================================================================
WITH ranked AS (
  SELECT ingest_id, event_id, customer_id, status, amount_vnd, event_time,
         ROW_NUMBER() OVER (
           PARTITION BY event_id
           ORDER BY updated_at DESC, ingest_id DESC
         ) AS rn
  FROM raw_payment_events
)
SELECT event_id, customer_id, status, amount_vnd, event_time, ingest_id
FROM ranked
WHERE rn = 1
ORDER BY event_id;

-- ============================================================================
-- Bài 3. Kết quả mong đợi: 3 dòng theo đúng thứ tự:
--   affluent | 3 | 2250000
--   mass     | 1 |  150000
--   priority | 1 |  250000
-- (5 thanh toán, tổng 2650000: PAY-08 mass, PAY-09 priority, PAY-11 affluent,
--  PAY-13 affluent, PAY-14 affluent.)
-- Giải thích bẫy:
-- - Join bằng BETWEEN: PAY-13 (đúng 2026-10-15 00:00:00) và PAY-14 (đúng
--   2026-10-20 00:00:00) khớp cả version cũ 'mass' lẫn version mới 'affluent'
--   -> mass | 3 | 1450000, tổng thành 7 dòng và 3950000.
-- - Lấy segment bằng is_current = 1: khách 204 hôm nay là 'priority' (đổi ngày
--   2026-11-01) nên PAY-11 bị gán sai -> affluent | 2 | 1300000, priority | 2 | 1200000.
-- - Lọc status = 'settled' TRƯỚC khi xếp hạng: PAY-10 (đã 'refunded') làm version
--   'settled' cũ hồi sinh -> mass | 2 | 650000.
-- - Điều kiện tháng viết dạng khoảng nửa mở trên cột trần, không bọc strftime().
-- ============================================================================
WITH ranked AS (
  SELECT event_id, customer_id, status, amount_vnd, event_time,
         ROW_NUMBER() OVER (
           PARTITION BY event_id
           ORDER BY updated_at DESC, ingest_id DESC
         ) AS rn
  FROM raw_payment_events
),
oct_settled AS (
  SELECT event_id, customer_id, amount_vnd, event_time
  FROM ranked
  WHERE rn = 1
    AND status = 'settled'
    AND event_time >= '2026-10-01 00:00:00'
    AND event_time <  '2026-11-01 00:00:00'
)
SELECT h.segment,
       COUNT(*)          AS settled_events,
       SUM(o.amount_vnd) AS settled_amount
FROM oct_settled AS o
JOIN customer_segment_history AS h
  ON h.customer_id = o.customer_id
 AND o.event_time >= h.valid_from
 AND o.event_time <  h.valid_to
GROUP BY h.segment
ORDER BY h.segment;

-- ============================================================================
-- Bài 4. Kết quả mong đợi: 5 dòng theo đúng thứ tự:
--   1 | dedup_one_row_per_event     |      17 |      17 | PASS
--   2 | scd_no_overlapping_versions |       0 |       0 | PASS
--   3 | oct_halfopen_join_row_count |       5 |       5 | PASS
--   4 | oct_halfopen_join_amount    | 2650000 | 2650000 | PASS
--   5 | oct_between_join_row_count  |       5 |       7 | FAIL
-- Giải thích:
-- - Check 2 dùng điều kiện giao nhau của khoảng nửa mở với dấu < chặt: version cũ
--   kết thúc đúng lúc version mới bắt đầu (valid_to = valid_from) KHÔNG bị tính là
--   chồng lấn. Nếu tư duy theo khoảng đóng (BETWEEN), mọi cặp kề nhau đều "chạm".
-- - Check 3 và 4 cùng PASS chứng minh join N:1 không nhân bản và không làm rơi dòng.
-- - Check 5 FAIL (7 so với 5) là bằng chứng định lượng cho bẫy BETWEEN ở mốc biên.
-- - Chỉ so số dòng là chưa đủ: một lỗi vừa nhân bản dòng vừa làm rơi dòng có thể giữ
--   nguyên số dòng, nên luôn so thêm tổng tiền (check 4).
-- ============================================================================
WITH ranked AS (
  SELECT event_id, customer_id, status, amount_vnd, event_time,
         ROW_NUMBER() OVER (
           PARTITION BY event_id
           ORDER BY updated_at DESC, ingest_id DESC
         ) AS rn
  FROM raw_payment_events
),
latest AS (
  SELECT event_id, customer_id, status, amount_vnd, event_time
  FROM ranked
  WHERE rn = 1
),
oct_settled AS (
  SELECT event_id, customer_id, amount_vnd, event_time
  FROM latest
  WHERE status = 'settled'
    AND event_time >= '2026-10-01 00:00:00'
    AND event_time <  '2026-11-01 00:00:00'
),
joined_halfopen AS (
  SELECT o.event_id, o.amount_vnd, h.segment
  FROM oct_settled AS o
  JOIN customer_segment_history AS h
    ON h.customer_id = o.customer_id
   AND o.event_time >= h.valid_from
   AND o.event_time <  h.valid_to
),
joined_between AS (
  SELECT o.event_id, o.amount_vnd, h.segment
  FROM oct_settled AS o
  JOIN customer_segment_history AS h
    ON h.customer_id = o.customer_id
   AND o.event_time BETWEEN h.valid_from AND h.valid_to
),
checks AS (
  SELECT 1 AS check_id,
         'dedup_one_row_per_event' AS check_name,
         (SELECT COUNT(DISTINCT event_id) FROM raw_payment_events) AS expected_value,
         (SELECT COUNT(*) FROM latest) AS actual_value
  UNION ALL
  SELECT 2,
         'scd_no_overlapping_versions',
         0,
         (SELECT COUNT(*)
          FROM customer_segment_history AS a
          JOIN customer_segment_history AS b
            ON a.customer_id = b.customer_id
           AND a.customer_sk < b.customer_sk
           AND a.valid_from < b.valid_to
           AND b.valid_from < a.valid_to)
  UNION ALL
  SELECT 3,
         'oct_halfopen_join_row_count',
         (SELECT COUNT(*) FROM oct_settled),
         (SELECT COUNT(*) FROM joined_halfopen)
  UNION ALL
  SELECT 4,
         'oct_halfopen_join_amount',
         (SELECT SUM(amount_vnd) FROM oct_settled),
         (SELECT SUM(amount_vnd) FROM joined_halfopen)
  UNION ALL
  SELECT 5,
         'oct_between_join_row_count',
         (SELECT COUNT(*) FROM oct_settled),
         (SELECT COUNT(*) FROM joined_between)
)
SELECT check_id,
       check_name,
       expected_value,
       actual_value,
       CASE WHEN expected_value = actual_value THEN 'PASS' ELSE 'FAIL' END AS check_status
FROM checks
ORDER BY check_id;

-- ============================================================================
-- Bài 5. Kết quả mong đợi: 9 dòng theo đúng thứ tự:
--   2026-08 | 3 | 0 | 3 | 100.0
--   2026-08 | 3 | 1 | 1 |  33.3
--   2026-08 | 3 | 2 | 2 |  66.7
--   2026-08 | 3 | 3 | 1 |  33.3
--   2026-09 | 3 | 0 | 1 |  33.3
--   2026-09 | 3 | 1 | 2 |  66.7
--   2026-09 | 3 | 2 | 1 |  33.3
--   2026-10 | 2 | 0 | 1 |  50.0
--   2026-10 | 2 | 1 | 1 |  50.0
-- Giải thích bẫy:
-- - Mẫu số lấy từ khách đã hoạt động ở tháng 0 (thay vì toàn bộ customers): cohort
--   2026-09 còn size 1 (mất khách 206) nên offset 1 thành 200.0; cohort 2026-10 còn
--   size 1 (mất khách 208) nên retention thành 100.0.
-- - Đếm COUNT(*) số thanh toán thay vì COUNT(DISTINCT customer_id): cohort 2026-09
--   offset 0 thành 2 (khách 204 có PAY-04 và PAY-07) -> 66.7.
-- - Khử trùng theo ingested_at DESC: PAY-09 thành 'authorized' nên khách 203 mất
--   hoạt động tháng 10 -> cohort 2026-08 offset 2 chỉ còn 1 (33.3).
-- - Khách 203 đăng ký 2026-08-31 23:40:00 và thanh toán 23:50:00 cùng ngày: thuộc
--   cohort 2026-08, offset 0. Offset tính theo tháng lịch, không chia số ngày cho 30.
-- ============================================================================
WITH ranked AS (
  SELECT event_id, customer_id, status, event_time,
         ROW_NUMBER() OVER (
           PARTITION BY event_id
           ORDER BY updated_at DESC, ingest_id DESC
         ) AS rn
  FROM raw_payment_events
),
activity AS (
  SELECT DISTINCT
         customer_id,
         CAST(strftime('%Y', event_time) AS INTEGER) * 12
           + CAST(strftime('%m', event_time) AS INTEGER) AS activity_month_idx
  FROM ranked
  WHERE rn = 1
    AND status = 'settled'
),
cohorts AS (
  SELECT customer_id,
         strftime('%Y-%m', signup_at) AS cohort_month,
         CAST(strftime('%Y', signup_at) AS INTEGER) * 12
           + CAST(strftime('%m', signup_at) AS INTEGER) AS cohort_month_idx
  FROM customers
),
cohort_sizes AS (
  SELECT cohort_month, COUNT(*) AS cohort_size
  FROM cohorts
  GROUP BY cohort_month
),
cohort_activity AS (
  SELECT c.cohort_month,
         a.activity_month_idx - c.cohort_month_idx AS month_offset,
         c.customer_id
  FROM cohorts AS c
  JOIN activity AS a
    ON a.customer_id = c.customer_id
),
cohort_counts AS (
  SELECT cohort_month,
         month_offset,
         COUNT(DISTINCT customer_id) AS active_customers
  FROM cohort_activity
  GROUP BY cohort_month, month_offset
)
SELECT cc.cohort_month,
       s.cohort_size,
       cc.month_offset,
       cc.active_customers,
       ROUND(100.0 * cc.active_customers / s.cohort_size, 1) AS retention_pct
FROM cohort_counts AS cc
JOIN cohort_sizes AS s
  ON s.cohort_month = cc.cohort_month
ORDER BY cc.cohort_month, cc.month_offset;

-- ============================================================================
-- Bài 6. Kết quả mong đợi: 11 dòng theo đúng thứ tự:
--   2026-10-01 |      0 |  100000
--   2026-10-02 |      0 |  100000
--   2026-10-03 |      0 |  100000
--   2026-10-04 | 150000 |  250000
--   2026-10-05 | 250000 |  500000
--   2026-10-06 |      0 |  400000
--   2026-10-07 | 950000 | 1350000
--   2026-10-08 |      0 | 1350000
--   2026-10-09 |      0 | 1350000
--   2026-10-10 |      0 | 1350000
--   2026-10-11 |      0 | 1200000
-- Câu nháp chỉ ra 4 dòng sai:
--   2026-10-04 |  150000 |  150000
--   2026-10-05 |  250000 |  400000
--   2026-10-06 |  500000 |  900000
--   2026-10-07 | 1850000 | 2750000
-- Các lỗi đã sửa:
-- 1) Đọc bảng thô không khử trùng: PAY-11 bị cộng cả hai bản giao (900000 + 950000).
-- 2) Lọc status = 'settled' trên bảng thô: version 'settled' cũ của PAY-10 (500000,
--    ngày 10-06) được tính dù version mới nhất là 'refunded'.
-- 3) Thiếu ngày không có giao dịch: cần date spine để có đủ 11 dòng.
-- 4) ROWS BETWEEN 6 PRECEDING trên các ngày thưa đếm 7 dòng chứ không phải 7 ngày;
--    và WHERE cắt mất cuối tháng 9 nên PAY-07 (100000, ngày 09-29) không vào rolling
--    của 10-01 đến 10-05. Sửa: tính window trên spine từ 2026-09-25 rồi lọc ở ngoài.
-- 5) date(event_time) BETWEEN ... cho kết quả đúng ở đây nhưng bọc hàm quanh cột
--    (non-sargable); viết lại thành khoảng nửa mở trên cột trần event_time. Lọc
--    event_time trước khi xếp hạng là an toàn vì event_time không đổi giữa các version.
-- ============================================================================
WITH RECURSIVE spine(activity_date) AS (
  SELECT '2026-09-25'
  UNION ALL
  SELECT date(activity_date, '+1 day')
  FROM spine
  WHERE activity_date < '2026-10-11'
),
ranked AS (
  SELECT event_id, status, amount_vnd, event_time,
         ROW_NUMBER() OVER (
           PARTITION BY event_id
           ORDER BY updated_at DESC, ingest_id DESC
         ) AS rn
  FROM raw_payment_events
  WHERE event_time >= '2026-09-25 00:00:00'
    AND event_time <  '2026-10-12 00:00:00'
),
daily AS (
  SELECT date(event_time) AS activity_date,
         SUM(amount_vnd)  AS daily_amount
  FROM ranked
  WHERE rn = 1
    AND status = 'settled'
  GROUP BY date(event_time)
),
filled AS (
  SELECT s.activity_date,
         COALESCE(d.daily_amount, 0) AS daily_amount
  FROM spine AS s
  LEFT JOIN daily AS d
    ON d.activity_date = s.activity_date
),
rolled AS (
  SELECT activity_date,
         daily_amount,
         SUM(daily_amount) OVER (
           ORDER BY activity_date
           ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
         ) AS rolling_7d_amount
  FROM filled
)
SELECT activity_date, daily_amount, rolling_7d_amount
FROM rolled
WHERE activity_date >= '2026-10-01'
ORDER BY activity_date;
