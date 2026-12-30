-- Lab 08: Lời giải chi tiết (chạy tiếp sau khi đã nạp bảng và dữ liệu từ exercise.sql).

-- ============================================================================
-- Bài 1. Kết quả mong đợi: 1 dòng
--   3 | 3.5 | -3 | 123 | 0 | 1
-- Giải thích từng cột:
-- - int_div = 7 / 2: cả hai toán hạng là integer nên chia số nguyên, cắt phần lẻ về phía 0, ra 3.
-- - real_div = 7 / 2.0: có một toán hạng REAL nên tính số thực, ra 3.5. Đây là cột duy nhất đúng về mặt số học.
-- - neg_div = -7 / 2: cắt về phía 0 nên ra -3, không phải -4 (floor như // của Python).
-- - cast_prefix = CAST('123abc' AS INTEGER): lấy tiền tố số dài nhất '123', bỏ phần còn lại, ra 123.
-- - cast_text = CAST('abc' AS INTEGER): không có tiền tố số nào nên ra 0, không báo lỗi.
-- - cast_comma = CAST('1,500,000' AS INTEGER): ví dụ thêm, tiền tố số dừng ở dấu phẩy nên ra 1.
-- Cột nào làm báo cáo sai mà không lỗi:
-- - int_div: 3 thay vì 3.5; trong một tỷ lệ, 100 * 3 / 8 ra 37 thay vì 37.5, còn 3 / 8 * 100 ra 0.
-- - cast_prefix: 123 trông như một số hợp lệ dù chuỗi gốc là rác, nên lọt vào tổng hoặc mẫu số.
-- - cast_text: 0 thay vì báo lỗi, làm tổng thấp đi hoặc mẫu số bằng 0 một cách âm thầm.
-- - neg_div: sai nếu người viết báo cáo mong đợi floor (-4), ví dụ khi chia số dư âm thành kỳ.
-- - cast_comma: 1 thay vì 1500000, tổng tiền nhỏ đi hàng triệu lần.
-- Trên PostgreSQL, cả ba cột CAST báo lỗi invalid input syntax for type integer và cả query thất bại.
-- ============================================================================
SELECT 7 / 2                        AS int_div,
       7 / 2.0                      AS real_div,
       -7 / 2                       AS neg_div,
       CAST('123abc' AS INTEGER)    AS cast_prefix,
       CAST('abc' AS INTEGER)       AS cast_text,
       CAST('1,500,000' AS INTEGER) AS cast_comma;

-- ============================================================================
-- Bài 2. Kết quả mong đợi: 3 dòng
--   2026-01 | 4 | 14222000
--   2026-02 | 4 | 30522000
--   2026-03 | 6 | 48544000
-- Thứ tự: txn_month tăng dần (bài có ORDER BY nên thứ tự dòng được chấm).
-- Kiểm tra: 4 + 4 + 6 = 14 = 16 giao dịch trừ giao dịch 12 (pending) và 15 (reversed).
-- Giải thích bẫy:
-- - Lọc tháng 1 bằng txn_ts BETWEEN '2026-01-01' AND '2026-01-31' sẽ loại giao dịch 3 lúc '2026-01-31 23:59:59', vì chuỗi dài hơn cùng tiền tố thì lớn hơn '2026-01-31'; tháng 1 chỉ còn 3 giao dịch.
-- - strftime('%Y-%m', txn_ts) không có vấn đề này.
-- - substr(txn_ts, 1, 7) cho cùng kết quả vì cả cột cùng một định dạng ISO; với cột lẫn định dạng (xem Bài 4) cả hai cách đều sai.
-- ============================================================================
SELECT strftime('%Y-%m', txn_ts) AS txn_month,
       COUNT(*)                  AS posted_count,
       SUM(amount)               AS posted_volume
FROM transactions
WHERE status = 'posted'
GROUP BY txn_month
ORDER BY txn_month;

-- ============================================================================
-- Bài 3. Kết quả mong đợi: 6 dòng
--   1001 | 2025-11-15 | 2026-03-31 | 136 | 2025-11-30
--   1002 | 2026-01-31 | 2026-03-31 | 59 | 2026-01-31
--   1003 | 2025-12-01 | 2026-03-01 | 90 | 2025-12-31
--   1004 | 2026-02-10 | 2026-03-20 | 38 | 2026-02-28
--   1005 | 2026-03-05 | 2026-03-31 | 26 | 2026-03-31
--   1006 | 2024-02-29 | 2026-03-31 | 761 | 2024-02-29
-- Thứ tự: account_id tăng dần.
-- Giải thích bẫy:
-- - Thiếu COALESCE thì julianday(NULL) ra NULL, nên days_open của 4 tài khoản đang mở (1001, 1002, 1005, 1006) thành NULL mà không có lỗi.
-- - julianday(...) - julianday(...) trả REAL (ví dụ 136.0); CAST AS INTEGER cho số nguyên. Ở đây cả hai đầu đều là ngày không có giờ nên hiệu số luôn là số nguyên chính xác.
-- - Viết date(opened_on, '+1 month', '-1 day') là sai: với 1002, '2026-01-31' +1 month thành '2026-03-03' (31/02 được chuẩn hoá), trừ 1 ngày ra '2026-03-02'.
-- - Phải về đầu tháng trước: 'start of month', '+1 month', '-1 day'. Tài khoản 1006 cho 2024-02-29 vì 2024 là năm nhuận.
-- ============================================================================
SELECT account_id,
       opened_on,
       COALESCE(closed_on, '2026-03-31') AS end_date,
       CAST(julianday(COALESCE(closed_on, '2026-03-31')) - julianday(opened_on) AS INTEGER) AS days_open,
       date(opened_on, 'start of month', '+1 month', '-1 day') AS opening_month_end
FROM accounts
ORDER BY account_id;

-- ============================================================================
-- Bài 4. Kết quả mong đợi: 6 dòng
--   1 | 2026-03-05 | 2026-03-05
--   2 | 05/03/2026 | 2026-03-05
--   11 | 12/03/2026 | 2026-03-12
--   6 | 15/03/2026 | 2026-03-15
--   5 | 2026-03-31 | 2026-03-31
--   10 | 31/03/2026 | 2026-03-31
-- Thứ tự: clean_date tăng dần, cùng clean_date thì row_id tăng dần.
-- Giải thích bẫy:
-- - WHERE txn_date >= '2026-03-01' AND txn_date < '2026-04-01' chỉ trả 2 dòng (1 và 5): so sánh chuỗi từng ký tự, '05/03/2026' < '2026...' vì '0' < '2'; '31/03/2026' và '2026-3-7' lại lớn hơn '2026-04-01'.
-- - WHERE date(txn_date) BETWEEN '2026-03-01' AND '2026-03-31' cũng chỉ trả dòng 1 và 5: date('05/03/2026') ra NULL vì SQLite chỉ đọc các định dạng ISO được liệt kê.
-- - Dòng 9 ('2026-3-7') không khớp hình dạng nào nên clean_date là NULL và không vào kết quả; trong pipeline thật, đếm riêng các dòng clean_date IS NULL để hỏi lại đối tác.
-- - Lọc ở query ngoài vì alias clean_date chỉ có sau khi SELECT con đã tính xong.
-- - Giới hạn của date(): nó chỉ trả NULL cho hình dạng không đọc được và tháng/ngày ngoài khoảng 1-12/1-31. Một dòng '30/02/2026' sẽ thành date('2026-02-30') = '2026-03-02' và lọt vào tháng 3. Dữ liệu lab không có dòng như vậy; pipeline thật nên thêm điều kiện date(x, '+0 days') = x (xem Ví dụ 3 trong lesson).
-- ============================================================================
SELECT row_id,
       txn_date,
       clean_date
FROM (
  SELECT row_id,
         txn_date,
         CASE
           WHEN txn_date LIKE '____-__-__' THEN date(txn_date)
           WHEN txn_date LIKE '__/__/____'
             THEN date(substr(txn_date, 7, 4) || '-' || substr(txn_date, 4, 2) || '-' || substr(txn_date, 1, 2))
           ELSE NULL
         END AS clean_date
  FROM raw_transfers
) AS c
WHERE clean_date >= '2026-03-01'
  AND clean_date <  '2026-04-01'
ORDER BY clean_date, row_id;

-- ============================================================================
-- Bài 5. Kết quả mong đợi: 4 dòng
--   large | 2 | 125000000
--   medium | 3 | 14500000
--   small | 4 | 2529999
--   unknown | 2 | NULL
-- Thứ tự: size_band tăng dần theo bảng chữ cái.
-- Kiểm tra: 2 + 3 + 4 + 2 = 11 = số dòng của raw_transfers.
-- Giải thích bẫy:
-- - Bỏ nhánh IS NULL và để ELSE 'large': hai dòng amount NULL (5 và 10) có mọi so sánh ra NULL, không true, nên rơi xuống ELSE. Kết quả: large | 4 | 125000000.
-- - total_amount của nhóm large vẫn y như cũ vì SUM bỏ qua NULL, chỉ txn_count lệch, nên rất khó phát hiện bằng mắt.
-- - Sai thứ tự (WHEN amount >= 1000000 THEN 'medium' WHEN amount >= 50000000 THEN 'large' ELSE 'small') cho medium | 5 | 139500000 và small | 6 | 2529999 (gồm cả 2 dòng NULL); nhánh 'large' không bao giờ được chạm tới.
-- - Biên: 1000000 (dòng 7) là medium, 999999 (dòng 8) là small, 50000000 (dòng 6) là large.
-- ============================================================================
SELECT CASE
         WHEN amount IS NULL     THEN 'unknown'
         WHEN amount < 1000000   THEN 'small'
         WHEN amount < 50000000  THEN 'medium'
         ELSE 'large'
       END         AS size_band,
       COUNT(*)    AS txn_count,
       SUM(amount) AS total_amount
FROM raw_transfers
GROUP BY size_band
ORDER BY size_band;

-- ============================================================================
-- Bài 6. Kết quả mong đợi: 6 dòng
--   1001 | 5000000 | 22000 | 0.44
--   1002 | 20000000 | 22000 | 0.11
--   1003 | 3000000 | 0 | 0.0
--   1004 | 0 | 11000 | NULL
--   1005 | 45000000 | 22000 | 0.05
--   1006 | 8000000 | 11000 | 0.14
-- Thứ tự: account_id tăng dần.
-- Giải thích bẫy:
-- - 100 * fee_total / deposit_total (hoặc fee_total / deposit_total * 100) là phép chia số nguyên: mọi tài khoản ra 0, báo cáo nói "phí bằng 0%" mà không có lỗi.
-- - 1004 không có giao dịch nộp tiền nên deposit_total = 0. SQLite tự trả NULL khi chia cho 0, nhưng PostgreSQL báo division by zero và cả query thất bại; NULLIF(deposit_total, 0) làm câu này chạy đúng trên cả hai.
-- - SUM(CASE ... ELSE 0 END) cho 0 thay vì NULL khi tài khoản không có giao dịch loại đó.
-- - Giao dịch 12 (pending) và 15 (reversed) bị loại bởi WHERE.
-- - Trên PostgreSQL, 100.0 là numeric nên ROUND(numeric, 2) hợp lệ và in ra 0.44, 0.00, ...
-- ============================================================================
SELECT account_id,
       deposit_total,
       fee_total,
       ROUND(100.0 * fee_total / NULLIF(deposit_total, 0), 2) AS fee_pct
FROM (
  SELECT account_id,
         SUM(CASE WHEN txn_type = 'deposit' THEN amount ELSE 0 END) AS deposit_total,
         SUM(CASE WHEN txn_type = 'fee'     THEN amount ELSE 0 END) AS fee_total
  FROM transactions
  WHERE status = 'posted'
  GROUP BY account_id
) AS t
ORDER BY account_id;
