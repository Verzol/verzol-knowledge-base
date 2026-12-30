-- Lab 04: Lời giải chi tiết (chạy tiếp sau khi đã nạp bảng và dữ liệu từ exercise.sql).
-- Mỗi bài là một câu lệnh duy nhất; kết quả của SELECT cuối cùng là đáp án.

-- ============================================================================
-- Bài 1. Kết quả mong đợi: 4 dòng theo đúng thứ tự:
--   T001 | 10 | 1500000 | 1300000.0
--   T002 | 10 | 1500000 | 1300000.0
--   T005 | 20 | 1200000 |  900000.0
--   T007 | 30 | 4800000 | 3700000.0
-- Giải thích:
-- - Trung bình 'captured' theo merchant: 10 -> (1500000 + 1500000 + 900000) / 3 = 1300000;
--   20 -> (640000 + 1200000 + 860000) / 3 = 900000; 30 -> 3700000; 40 -> 410000.
-- - Merchant 40 không có dòng nào vì T009 và T010 đều bằng đúng trung bình (không lớn hơn).
-- - Bẫy: nếu tính AVG trên mọi giao dịch (quên lọc 'captured' trong CTE), giao dịch
--   failed T006 (350000) kéo trung bình merchant 20 xuống 762500 và T011 (860000) bị
--   lấy nhầm, thành 5 dòng.
-- - Cách viết correlated subquery tương đương phải lặp lại cùng subquery ở SELECT và WHERE:
--     SELECT t.txn_id, t.merchant_id, t.amount,
--            (SELECT AVG(x.amount) FROM gateway_txns x
--             WHERE x.merchant_id = t.merchant_id AND x.status = 'captured') AS merchant_avg_amount
--     FROM gateway_txns t
--     WHERE t.status = 'captured'
--       AND t.amount > (SELECT AVG(x.amount) FROM gateway_txns x
--                       WHERE x.merchant_id = t.merchant_id AND x.status = 'captured')
--     ORDER BY t.merchant_id, t.txn_id;
--   CTE dưới đây chỉ viết logic trung bình một lần; engine có thể inline nó (CTE chỉ
--   được tham chiếu một lần), nhưng đây là phép gom nhóm theo merchant nên không bị
--   tính lại theo từng dòng ngoài như correlated subquery.
-- ============================================================================
WITH merchant_avg AS (          -- grain: 1 dòng / merchant
  SELECT merchant_id,
         AVG(amount) AS merchant_avg_amount
  FROM gateway_txns
  WHERE status = 'captured'
  GROUP BY merchant_id
)
SELECT t.txn_id,
       t.merchant_id,
       t.amount,
       a.merchant_avg_amount
FROM gateway_txns t
JOIN merchant_avg a ON a.merchant_id = t.merchant_id
WHERE t.status = 'captured'
  AND t.amount > a.merchant_avg_amount
ORDER BY t.merchant_id, t.txn_id;

-- ============================================================================
-- Bài 2. Kết quả mong đợi: 5 dòng:
--   10 | BrightStep English | 3900000 |       0 | 3900000
--   20 | UrbanMart Retail   | 2700000 |  440000 | 2260000
--   30 | SkyLine Travel     | 7400000 | 3400000 | 4000000
--   40 | MetroPower Billing |  820000 |       0 |  820000
--   50 | CloudBox SaaS      |       0 |       0 |       0
-- Giải thích bẫy:
-- - Query ngây thơ: merchant_accounts LEFT JOIN gateway_txns (captured) LEFT JOIN refunds
--   rồi SUM. T004 có 2 dòng refund nên xuất hiện 2 lần: captured_amount của merchant 20
--   thành 640000 * 2 + 1200000 + 860000 = 3340000 (dư 640000), net_amount thành 2900000.
-- - Thiếu COALESCE: merchant 10, 40, 50 có refunded_amount NULL và net_amount NULL.
-- - Dùng INNER JOIN: mất merchant 50 (không có giao dịch).
-- - Cách sửa: mỗi bảng con được GROUP BY về grain 1 dòng / merchant trong CTE riêng,
--   nên các phép LEFT JOIN sau đó là 1:1 và không thể nhân bản dòng.
-- ============================================================================
WITH captured AS (              -- grain: 1 dòng / merchant
  SELECT merchant_id,
         SUM(amount) AS captured_amount
  FROM gateway_txns
  WHERE status = 'captured'
  GROUP BY merchant_id
),
refunded AS (                   -- grain: 1 dòng / merchant
  SELECT t.merchant_id,
         SUM(r.refund_amount) AS refunded_amount
  FROM refunds r
  JOIN gateway_txns t ON t.txn_id = r.txn_id
  GROUP BY t.merchant_id
)
SELECT m.merchant_id,
       m.merchant_name,
       COALESCE(c.captured_amount, 0) AS captured_amount,
       COALESCE(f.refunded_amount, 0) AS refunded_amount,
       COALESCE(c.captured_amount, 0) - COALESCE(f.refunded_amount, 0) AS net_amount
FROM merchant_accounts m
LEFT JOIN captured c ON c.merchant_id = m.merchant_id
LEFT JOIN refunded f ON f.merchant_id = m.merchant_id
ORDER BY m.merchant_id;

-- ============================================================================
-- Bài 3. Kết quả mong đợi: 5 dòng:
--   2026-11-02 | 4 |  8440000
--   2026-11-03 | 3 |  2510000
--   2026-11-04 | 3 |  3870000
--   2026-11-05 | 3 |  -440000
--   2026-11-06 | 2 | -3400000
-- Kiểm chứng chéo: tổng net_amount = 10980000, đúng bằng tổng net_amount của Bài 2.
-- Giải thích bẫy:
-- - Nếu dùng UNION thay cho UNION ALL, dòng (10, '2026-11-02', 'payment', 1500000) của
--   T002 trùng nguyên dòng với T001 và bị xoá: ngày 2026-11-02 còn 3 | 6940000.
-- - Một trong hai dòng (20, '2026-11-05', 'refund', -120000) của T004 cũng bị xoá:
--   ngày 2026-11-05 còn 2 | -320000. Hai sai số ngược chiều làm lỗi khó phát hiện.
-- - Quên lọc 'captured' sẽ kéo nhầm T006 (failed) vào ngày 2026-11-03.
-- ============================================================================
WITH movements AS (             -- grain: 1 dòng / chuyển động tiền
  SELECT merchant_id,
         txn_date AS movement_date,
         'payment' AS movement_type,
         amount
  FROM gateway_txns
  WHERE status = 'captured'
  UNION ALL
  SELECT t.merchant_id,
         r.refunded_on,
         'refund',
         -r.refund_amount
  FROM refunds r
  JOIN gateway_txns t ON t.txn_id = r.txn_id
)
SELECT movement_date,
       COUNT(*) AS movement_count,
       SUM(amount) AS net_amount
FROM movements
GROUP BY movement_date
ORDER BY movement_date;

-- ============================================================================
-- Bài 4. Kết quả mong đợi: 4 dòng:
--   missing_in_bank    | T005 | 20 | 1200000
--   missing_in_bank    | T010 | 40 |  410000
--   missing_in_gateway | T005 | 20 | 1020000
--   missing_in_gateway | NULL | 40 |  410000
-- Giải thích bẫy:
-- - "WHERE txn_id NOT IN (SELECT txn_ref FROM bank_settlements)" trả 0 dòng: subquery
--   chứa một txn_ref NULL nên mọi phép NOT IN với giá trị không tìm thấy cho UNKNOWN.
-- - NOT EXISTS / LEFT JOIN ... IS NULL theo txn_id chỉ thấy T010; bỏ sót T005 vì mã
--   tham chiếu vẫn có, chỉ lệch số tiền (1200000 so với 1020000).
-- - EXCEPT so sánh nguyên dòng (txn_ref, merchant_id, amount) theo ngữ nghĩa tập hợp
--   (kiểu IS NOT DISTINCT FROM), không dùng phép so sánh <> ba giá trị như NOT IN, nên
--   dòng có txn_ref NULL không bị bỏ qua và không biến thành UNKNOWN. Dòng NULL của
--   merchant 40 hiện ra vì không có dòng gateway nào bằng nó; các NULL chỉ được coi là
--   bằng nhau khi cùng một dòng chứa NULL có mặt ở cả hai vế. EXCEPT vì vậy vừa bắt lệch
--   số tiền vừa giữ được dòng NULL.
-- - Chỉ làm một chiều (gateway EXCEPT bank) sẽ bỏ sót 2 dòng thừa phía ngân hàng.
-- - Lưu ý: T007 bị quyết toán HAI lần nhưng không xuất hiện ở đây, vì EXCEPT khử
--   trùng lặp. Bài 5 xử lý điểm mù này.
-- - Quên lọc 'captured' sẽ thêm dòng missing_in_bank | T006 | 20 | 350000.
-- ============================================================================
WITH gw AS (                    -- grain: 1 dòng / giao dịch captured
  SELECT txn_id AS txn_ref, merchant_id, amount
  FROM gateway_txns
  WHERE status = 'captured'
),
bk AS (                         -- grain: 1 dòng / dòng quyết toán
  SELECT txn_ref, merchant_id, settled_amount AS amount
  FROM bank_settlements
),
missing_in_bank AS (
  SELECT txn_ref, merchant_id, amount FROM gw
  EXCEPT
  SELECT txn_ref, merchant_id, amount FROM bk
),
missing_in_gateway AS (
  SELECT txn_ref, merchant_id, amount FROM bk
  EXCEPT
  SELECT txn_ref, merchant_id, amount FROM gw
)
SELECT 'missing_in_bank' AS side, txn_ref, merchant_id, amount
FROM missing_in_bank
UNION ALL
SELECT 'missing_in_gateway', txn_ref, merchant_id, amount
FROM missing_in_gateway
ORDER BY side, merchant_id, amount;

-- ============================================================================
-- Bài 5. Kết quả mong đợi: 3 dòng:
--   T005 | 20 | 1020000 | 1 | 0 | 1
--   T007 | 30 | 4800000 | 2 | 1 | 1
--   NULL | 40 |  410000 | 1 | 0 | 1
-- Giải thích:
-- - Đây đúng là kết quả của PostgreSQL:
--     SELECT txn_ref, merchant_id, settled_amount FROM bank_settlements
--     EXCEPT ALL
--     SELECT txn_id, merchant_id, amount FROM gateway_txns WHERE status = 'captured';
--   (một dòng xuất hiện m lần bên trái, n lần bên phải sẽ ra max(m - n, 0) lần).
--   SQLite không có EXCEPT ALL nên ta đếm COUNT(*) theo khoá rồi lấy hiệu m - n.
-- - T007: ngân hàng 2 dòng, gateway 1 giao dịch -> extra_lines = 1 (quyết toán trùng
--   4800000 VND). EXCEPT thường ở Bài 4 không thấy dòng này.
-- Giải thích bẫy:
-- - Dùng INNER JOIN thay LEFT JOIN: mất T005 (1020000) và dòng NULL vì không có khoá
--   tương ứng phía gateway, chỉ còn 1 dòng T007.
-- - Chỉ nối theo txn_ref (bỏ merchant_id, amount): dòng T005 1020000 ghép được với
--   T005 1200000 của gateway nên extra_lines = 0 và bị lọc mất.
-- - Quên COALESCE(gw.gateway_lines, 0): extra_lines của T005 và dòng NULL thành NULL,
--   điều kiện > 0 cho UNKNOWN và hai dòng này bị loại.
-- - Khi GROUP BY, các txn_ref NULL được gom vào cùng một nhóm, nên dòng NULL vẫn được đếm.
-- ============================================================================
WITH gw AS (                    -- grain: 1 dòng / khoá so khớp phía gateway
  SELECT txn_id AS txn_ref,
         merchant_id,
         amount,
         COUNT(*) AS gateway_lines
  FROM gateway_txns
  WHERE status = 'captured'
  GROUP BY txn_id, merchant_id, amount
),
bk AS (                         -- grain: 1 dòng / khoá so khớp phía ngân hàng
  SELECT txn_ref,
         merchant_id,
         settled_amount AS amount,
         COUNT(*) AS bank_lines
  FROM bank_settlements
  GROUP BY txn_ref, merchant_id, settled_amount
)
SELECT bk.txn_ref,
       bk.merchant_id,
       bk.amount,
       bk.bank_lines,
       COALESCE(gw.gateway_lines, 0) AS gateway_lines,
       bk.bank_lines - COALESCE(gw.gateway_lines, 0) AS extra_lines
FROM bk
LEFT JOIN gw
  ON  gw.txn_ref     = bk.txn_ref
  AND gw.merchant_id = bk.merchant_id
  AND gw.amount      = bk.amount
WHERE bk.bank_lines - COALESCE(gw.gateway_lines, 0) > 0
ORDER BY bk.merchant_id, bk.amount;

-- ============================================================================
-- Bài 6. Kết quả mong đợi: 5 dòng:
--   10 | BrightStep English | 3900000 |  3900000 |        0 | matched
--   20 | UrbanMart Retail   | 2700000 |  2520000 |   180000 | investigate
--   30 | SkyLine Travel     | 7400000 | 12200000 | -4800000 | investigate
--   40 | MetroPower Billing |  820000 |   820000 |        0 | matched
--   50 | CloudBox SaaS      |       0 |        0 |        0 | no_activity
-- Đủ 4 lỗi đã được sửa so với câu query nháp:
-- 1) Chasm trap: merchant nối cùng lúc với hai bảng 1:N độc lập (giao dịch và dòng quyết
--    toán) nên mỗi merchant bị nhân thành (số giao dịch x số dòng quyết toán). Query nháp
--    ra 10 -> 11700000 / 11700000; 20 -> 9150000 / 10080000; 30 -> 22200000 / 24400000;
--    40 -> 1640000 / 1640000. Sửa bằng hai CTE tiền tổng hợp về grain 1 dòng / merchant.
-- 2) Thiếu điều kiện status = 'captured': giao dịch failed T006 (350000) bị cộng vào
--    merchant 20.
-- 3) INNER JOIN làm mất merchant 50 (không có giao dịch, không có quyết toán). Sửa bằng
--    LEFT JOIN từ merchant_accounts và COALESCE về 0.
-- 4) CASE WHEN thiếu nhánh 'no_activity'; nhánh này phải đứng TRƯỚC 'matched', vì với
--    merchant 50 điều kiện 0 = 0 cũng đúng.
-- Lưu ý: merchant 40 'matched' theo tổng, nhưng Bài 4 cho thấy T010 không có dòng quyết
-- toán và có một dòng ngân hàng thiếu mã tham chiếu: tổng khớp không chứng minh từng dòng khớp.
-- ============================================================================
WITH captured AS (              -- grain: 1 dòng / merchant
  SELECT merchant_id,
         SUM(amount) AS gateway_captured
  FROM gateway_txns
  WHERE status = 'captured'
  GROUP BY merchant_id
),
settled AS (                    -- grain: 1 dòng / merchant
  SELECT merchant_id,
         SUM(settled_amount) AS bank_settled
  FROM bank_settlements
  GROUP BY merchant_id
),
merchant_recon AS (             -- grain: 1 dòng / merchant
  SELECT m.merchant_id,
         m.merchant_name,
         COALESCE(c.gateway_captured, 0) AS gateway_captured,
         COALESCE(s.bank_settled, 0)     AS bank_settled
  FROM merchant_accounts m
  LEFT JOIN captured c ON c.merchant_id = m.merchant_id
  LEFT JOIN settled  s ON s.merchant_id = m.merchant_id
)
SELECT merchant_id,
       merchant_name,
       gateway_captured,
       bank_settled,
       gateway_captured - bank_settled AS settlement_gap,
       CASE
         WHEN gateway_captured = 0 AND bank_settled = 0 THEN 'no_activity'
         WHEN gateway_captured = bank_settled            THEN 'matched'
         ELSE 'investigate'
       END AS recon_status
FROM merchant_recon
ORDER BY merchant_id;
