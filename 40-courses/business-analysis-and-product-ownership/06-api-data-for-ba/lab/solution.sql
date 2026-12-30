-- Lab 06: Lời giải chi tiết (chạy tiếp sau khi đã nạp bảng và dữ liệu từ exercise.sql).

-- ============================================================================
-- Bài 1. Kết quả mong đợi: 7 dòng (ORDER BY event_id)
--   5  | TR-1004 | SUCCEEDED | 0 | 1 | 0 | 0 | 0
--   6  | TR-1005 | SUCCEEDED | 0 | 1 | 0 | 0 | 0
--   7  | TR-1006 | SUCCEEDED | 1 | 0 | 0 | 0 | 0
--   8  | TR-1007 | FAILED    | 0 | 0 | 1 | 0 | 0
--   9  | TR-1008 | SUCCEEDED | 0 | 0 | 0 | 0 | 1
--   13 | TR-1012 | SUCCEEDED | 0 | 0 | 0 | 1 | 1
--   15 | TR-1014 | TIMEOUT   | 0 | 1 | 1 | 0 | 0
-- Giải thích bẫy:
-- - Kiểm tra thiếu error_code chỉ áp dụng khi api_status IN ('FAILED', 'TIMEOUT'); nếu chỉ viết error_code IS NULL thì sẽ gắn cờ sai cho toàn bộ giao dịch SUCCEEDED và PENDING.
-- - EV 5, 6, 15 thiếu idempotency_key -> trực tiếp gây rủi ro trừ tiền hai lần (xem Bài 2).
-- - EV 13 thiếu cả created_at và updated_at dù bút toán TR-1012 vẫn ghi được vào wallet_ledger: không có timestamp thì log API không thể dùng để phân ngày hay đo SLA.
-- ============================================================================
SELECT event_id,
       transfer_ref,
       api_status,
       CASE WHEN currency IS NULL THEN 1 ELSE 0 END AS missing_currency,
       CASE WHEN idempotency_key IS NULL THEN 1 ELSE 0 END AS missing_idempotency_key,
       CASE WHEN api_status IN ('FAILED', 'TIMEOUT') AND error_code IS NULL THEN 1 ELSE 0 END AS missing_error_code,
       CASE WHEN created_at IS NULL THEN 1 ELSE 0 END AS missing_created_at,
       CASE WHEN updated_at IS NULL THEN 1 ELSE 0 END AS missing_updated_at
FROM api_transfer_events
WHERE currency IS NULL
   OR idempotency_key IS NULL
   OR (api_status IN ('FAILED', 'TIMEOUT') AND error_code IS NULL)
   OR created_at IS NULL
   OR updated_at IS NULL
ORDER BY event_id;

-- ============================================================================
-- Bài 2. Kết quả mong đợi: 2 dòng (ORDER BY first_event_id, second_event_id)
--   3 | 4 | TR-1003 | TR-1003 | U05 | M01 | 150000 | 45 | SAFE_RETRY_WITH_KEY
--   5 | 6 | TR-1004 | TR-1005 | U06 | U07 | 300000 | 80 | SUSPECT_DUPLICATE_NO_KEY
-- Giải thích bẫy:
-- - Nếu chỉ GROUP BY (sender_id, receiver_id, amount_vnd) HAVING COUNT(*) > 1 mà bỏ qua cửa sổ thời gian, EV 14 (U06 -> U07, 300000, cách 4,5 giờ, có key riêng ik-1013) sẽ bị báo nhầm là trùng lặp.
-- - Nếu không kiểm tra idempotency_key, cặp EV 3 & 4 (TR-1003 retry an toàn sau timeout với ik-1003, sổ cái chỉ có 1 dòng) sẽ bị gom chung với cặp EV 5 & 6 (TR-1004 & TR-1005 thiếu key, sổ cái bị ghi 2 dòng -> trừ tiền 2 lần).
-- - Cẩn thận với NULL: trong SQL, NULL = NULL ra NULL (không true), nên phải kiểm tra IS NOT NULL rõ ràng ở nhánh SAFE_RETRY_WITH_KEY.
-- - Lưu ý dialect: julianday() là hàm của SQLite; trên PostgreSQL dùng EXTRACT(EPOCH FROM (b.created_at::timestamp - a.created_at::timestamp)).
-- ============================================================================
SELECT a.event_id AS first_event_id,
       b.event_id AS second_event_id,
       a.transfer_ref AS first_ref,
       b.transfer_ref AS second_ref,
       a.sender_id,
       a.receiver_id,
       a.amount_vnd,
       CAST(ROUND((julianday(b.created_at) - julianday(a.created_at)) * 86400) AS INTEGER) AS gap_seconds,
       CASE
         WHEN a.idempotency_key IS NOT NULL AND a.idempotency_key = b.idempotency_key
           THEN 'SAFE_RETRY_WITH_KEY'
         WHEN a.idempotency_key IS NULL OR b.idempotency_key IS NULL
           THEN 'SUSPECT_DUPLICATE_NO_KEY'
         ELSE 'DISTINCT_KEY_CHECK'
       END AS retry_type
FROM api_transfer_events a
JOIN api_transfer_events b
  ON a.event_id < b.event_id
 AND a.sender_id = b.sender_id
 AND a.receiver_id = b.receiver_id
 AND a.amount_vnd = b.amount_vnd
WHERE a.created_at IS NOT NULL
  AND b.created_at IS NOT NULL
  AND CAST(ROUND((julianday(b.created_at) - julianday(a.created_at)) * 86400) AS INTEGER) BETWEEN 0 AND 300
ORDER BY first_event_id, second_event_id;

-- ============================================================================
-- Bài 3. Kết quả mong đợi: 3 dòng (ORDER BY event_id)
--   3  | TR-1003 | TIMEOUT           | pending  | posted   | STATUS_MISMATCH
--   11 | TR-1010 | CANCELLED_BY_BANK | UNMAPPED | reversed | UNMAPPED_API_STATUS
--   15 | TR-1014 | TIMEOUT           | pending  | NULL     | MISSING_IN_LEDGER
-- Giải thích bẫy:
-- - Dùng INNER JOIN thay vì LEFT JOIN sẽ âm thầm làm biến mất EV 15 (TR-1014) — đúng giao dịch bị timeout treo mà chưa có bút toán sổ cái cần đối soát với đối tác.
-- - Kiểm tra thứ tự nhánh CASE rất quan trọng: nếu đặt l.status IS NULL trước hoặc để expected_ledger_status = l.status trước khi chặn 'UNMAPPED', enum lạ có thể bị gắn sai nhãn.
-- - EV 3 (TR-1003) là ví dụ điển hình về cảnh báo giả khi đối chiếu mọi event lịch sử: lần 1 bị TIMEOUT, lần 2 (EV 4) retry cùng ik-1003 đã SUCCEEDED nên sổ cái ghi posted là đúng.
-- - EV 11 (CANCELLED_BY_BANK) cho thấy lỗi lệch enum thật: đối tác gửi mã mới ngoài OpenAPI spec.
-- ============================================================================
WITH checked AS (
  SELECT e.event_id,
         e.transfer_ref,
         e.api_status,
         CASE e.api_status
           WHEN 'SUCCEEDED' THEN 'posted'
           WHEN 'PENDING'   THEN 'pending'
           WHEN 'FAILED'    THEN 'failed'
           WHEN 'TIMEOUT'   THEN 'pending'
           ELSE 'UNMAPPED'
         END AS expected_ledger_status,
         l.status AS ledger_status,
         l.transfer_ref AS ledger_ref
  FROM api_transfer_events e
  LEFT JOIN wallet_ledger l
    ON e.transfer_ref = l.transfer_ref
)
SELECT event_id,
       transfer_ref,
       api_status,
       expected_ledger_status,
       ledger_status,
       CASE
         WHEN expected_ledger_status = 'UNMAPPED' THEN 'UNMAPPED_API_STATUS'
         WHEN ledger_ref IS NULL THEN 'MISSING_IN_LEDGER'
         WHEN expected_ledger_status = ledger_status THEN 'OK'
         ELSE 'STATUS_MISMATCH'
       END AS mapping_check
FROM checked
WHERE CASE
        WHEN expected_ledger_status = 'UNMAPPED' THEN 'UNMAPPED_API_STATUS'
        WHEN ledger_ref IS NULL THEN 'MISSING_IN_LEDGER'
        WHEN expected_ledger_status = ledger_status THEN 'OK'
        ELSE 'STATUS_MISMATCH'
      END != 'OK'
ORDER BY event_id;

-- ============================================================================
-- Bài 4. Kết quả mong đợi: 3 dòng (ORDER BY biz_date)
--   2026-03-14 |  2 |  400000 | 0 |       0 |  2 |  400000
--   2026-03-15 | 14 | 4850000 | 8 | 2400000 |  6 | 2450000
--   2026-03-16 |  0 |       0 | 2 |  450000 | -2 | -450000
-- Kiểm tra tổng toàn kỳ:
--   Dashboard: 2 + 14 + 0 = 16 dòng | 400000 + 4850000 + 0 = 5250000 VND
--   Ledger posted: 0 + 8 + 2 = 10 dòng | 0 + 2400000 + 450000 = 2850000 VND
--   Tổng chênh (dash - ledger): +6 dòng | +2400000 VND
-- Giải thích bẫy:
-- - Nếu LEFT JOIN từ dashboard_daily_kpi sang wallet_ledger, ngày 2026-03-16 bị rơi mất (trên dashboard không có dòng nào cho ngày đó vì qr_v2 bị drop và TR-1011 bị cắt theo ngày UTC).
-- - Phải UNION danh sách ngày của cả hai nguồn trước rồi mới LEFT JOIN (mô phỏng FULL OUTER JOIN chạy được trên mọi phiên bản SQLite và PostgreSQL).
-- - Lưu ý dialect: date(posted_at_utc, '+7 hours') là cú pháp SQLite; trên PostgreSQL dùng (posted_at_utc::timestamp AT TIME ZONE 'UTC' AT TIME ZONE 'Asia/Ho_Chi_Minh')::date.
-- ============================================================================
WITH dash AS (
  SELECT kpi_date AS biz_date,
         SUM(txn_count) AS dash_txn_count,
         SUM(total_vnd) AS dash_total_vnd
  FROM dashboard_daily_kpi
  GROUP BY kpi_date
),
ledger AS (
  SELECT date(posted_at_utc, '+7 hours') AS biz_date,
         COUNT(*) AS ledger_posted_count,
         SUM(amount_vnd) AS ledger_posted_vnd
  FROM wallet_ledger
  WHERE status = 'posted'
  GROUP BY date(posted_at_utc, '+7 hours')
),
all_dates AS (
  SELECT biz_date FROM dash
  UNION
  SELECT biz_date FROM ledger
)
SELECT d.biz_date,
       COALESCE(da.dash_txn_count, 0) AS dash_txn_count,
       COALESCE(da.dash_total_vnd, 0) AS dash_total_vnd,
       COALESCE(le.ledger_posted_count, 0) AS ledger_posted_count,
       COALESCE(le.ledger_posted_vnd, 0) AS ledger_posted_vnd,
       COALESCE(da.dash_txn_count, 0) - COALESCE(le.ledger_posted_count, 0) AS diff_count,
       COALESCE(da.dash_total_vnd, 0) - COALESCE(le.ledger_posted_vnd, 0) AS diff_vnd
FROM all_dates d
LEFT JOIN dash da ON d.biz_date = da.biz_date
LEFT JOIN ledger le ON d.biz_date = le.biz_date
ORDER BY d.biz_date;

-- ============================================================================
-- Bài 5. Kết quả mong đợi: 4 dòng (ORDER BY issue_type)
--   1_tz_utc_vs_vn      | 2 |  300000
--   2_non_posted_status | 2 | 1300000
--   3_unmapped_channel  | 2 |  600000
--   4_join_fanout_dup   | 6 | 1700000
-- Cầu đối soát (khớp 100% tổng chênh Bài 4):
--   Số dòng:  +2 (non_posted) - 2 (unmapped) + 6 (fanout) = +6 dòng
--   Số tiền:  +1300000 - 600000 + 1700000 = +2400000 VND
--   (1_tz_utc_vs_vn = 300000 VND chỉ dịch chuyển ngày: TR-1001 200k sang 03-14, TR-1011 100k sang 03-15, net toàn kỳ = 0)
-- Lưu ý nghiệp vụ quan trọng:
--   Dù sửa xong cả 4 lỗi ETL để dashboard = ledger = 2850000 VND, trong đó VẪN còn TR-1005 (300000 VND) do retry thiếu Idempotency-Key ở Bài 2!
--   Vì vậy luôn phải đối soát thêm giữa api_transfer_events và wallet_ledger.
-- ============================================================================
SELECT '1_tz_utc_vs_vn' AS issue_type,
       COUNT(*) AS affected_rows,
       COALESCE(SUM(amount_vnd), 0) AS impact_vnd
FROM wallet_ledger
WHERE status = 'posted'
  AND date(posted_at_utc) != date(posted_at_utc, '+7 hours')

UNION ALL

SELECT '2_non_posted_status' AS issue_type,
       COUNT(*) AS affected_rows,
       COALESCE(SUM(amount_vnd), 0) AS impact_vnd
FROM wallet_ledger
WHERE status IN ('pending', 'reversed')

UNION ALL

SELECT '3_unmapped_channel' AS issue_type,
       COUNT(*) AS affected_rows,
       COALESCE(SUM(l.amount_vnd), 0) AS impact_vnd
FROM wallet_ledger l
LEFT JOIN channel_mapping cm
  ON l.channel_code = cm.channel_code
 AND cm.is_active = 1
WHERE l.status = 'posted'
  AND cm.mapping_id IS NULL

UNION ALL

SELECT '4_join_fanout_dup' AS issue_type,
       COUNT(*) AS affected_rows,
       COALESCE(SUM(extra_vnd), 0) AS impact_vnd
FROM (
  SELECT l.ledger_id,
         (COUNT(cm.mapping_id) - 1) * l.amount_vnd AS extra_vnd
  FROM wallet_ledger l
  JOIN channel_mapping cm
    ON l.channel_code = cm.channel_code
  WHERE l.status = 'posted'
  GROUP BY l.ledger_id, l.amount_vnd
  HAVING COUNT(cm.mapping_id) > 1
)
ORDER BY issue_type;

-- ============================================================================
-- Bài 6. Kết quả mong đợi: 5 dòng (ORDER BY report_group theo ASCII/BINARY mặc định của SQLite)
--   UNMAPPED    | 0 |       0 | 2 |  600000 | -600000 | -100.0 | CRITICAL_MISSING_IN_DASH
--   in_app_p2p  | 6 | 1700000 | 6 | 1700000 |       0 |    0.0 | MATCH
--   interbank   | 2 | 1300000 | 0 |       0 | 1300000 |   NULL | CRITICAL_NO_LEDGER_POSTED
--   legacy_p2p  | 6 | 1700000 | 0 |       0 | 1700000 |   NULL | CRITICAL_NO_LEDGER_POSTED
--   merchant_qr | 2 |  550000 | 2 |  550000 |       0 |    0.0 | MATCH
-- Giải thích bẫy:
-- - Trong SQLite BINARY collation mặc định, chữ in hoa ('U' = 85) đứng trước chữ thường ('i' = 105), nên 'UNMAPPED' xếp đầu tiên.
-- - Nếu viết 100 * diff_vnd / ledger_posted_vnd (không có .0), phép chia số nguyên có thể làm sai phần trăm trên cả SQLite và PostgreSQL.
-- - Nếu thiếu NULLIF(ledger_posted_vnd, 0), PostgreSQL báo lỗi division by zero ở interbank và legacy_p2p (nơi ledger_posted_vnd = 0) và cả báo cáo thất bại.
-- - Bảng này tách rõ 'in_app_p2p' khớp đúng 1700000 với sổ cái, còn 'legacy_p2p' lộ ra là nhóm rác +1700000 từ lỗi fan-out.
-- ============================================================================
WITH dash AS (
  SELECT report_group,
         SUM(txn_count) AS dash_txn_count,
         SUM(total_vnd) AS dash_total_vnd
  FROM dashboard_daily_kpi
  GROUP BY report_group
),
ledger AS (
  SELECT COALESCE(cm.report_group, 'UNMAPPED') AS report_group,
         COUNT(*) AS ledger_posted_count,
         SUM(l.amount_vnd) AS ledger_posted_vnd
  FROM wallet_ledger l
  LEFT JOIN channel_mapping cm
    ON l.channel_code = cm.channel_code
   AND cm.is_active = 1
  WHERE l.status = 'posted'
  GROUP BY COALESCE(cm.report_group, 'UNMAPPED')
),
all_groups AS (
  SELECT report_group FROM dash
  UNION
  SELECT report_group FROM ledger
),
combined AS (
  SELECT g.report_group,
         COALESCE(da.dash_txn_count, 0) AS dash_txn_count,
         COALESCE(da.dash_total_vnd, 0) AS dash_total_vnd,
         COALESCE(le.ledger_posted_count, 0) AS ledger_posted_count,
         COALESCE(le.ledger_posted_vnd, 0) AS ledger_posted_vnd,
         COALESCE(da.dash_total_vnd, 0) - COALESCE(le.ledger_posted_vnd, 0) AS diff_vnd,
         ROUND(
           100.0 * (COALESCE(da.dash_total_vnd, 0) - COALESCE(le.ledger_posted_vnd, 0))
           / NULLIF(COALESCE(le.ledger_posted_vnd, 0), 0),
           2
         ) AS diff_pct
  FROM all_groups g
  LEFT JOIN dash da ON g.report_group = da.report_group
  LEFT JOIN ledger le ON g.report_group = le.report_group
)
SELECT report_group,
       dash_txn_count,
       dash_total_vnd,
       ledger_posted_count,
       ledger_posted_vnd,
       diff_vnd,
       diff_pct,
       CASE
         WHEN diff_vnd = 0 THEN 'MATCH'
         WHEN ledger_posted_vnd = 0 AND dash_total_vnd > 0 THEN 'CRITICAL_NO_LEDGER_POSTED'
         WHEN dash_total_vnd = 0 AND ledger_posted_vnd > 0 THEN 'CRITICAL_MISSING_IN_DASH'
         WHEN ABS(diff_pct) >= 5.0 THEN 'HIGH'
         ELSE 'LOW'
       END AS severity
FROM combined
ORDER BY report_group;
