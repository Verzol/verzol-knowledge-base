-- Lab 05: Lời giải chi tiết (chạy tiếp sau khi đã nạp bảng và dữ liệu từ exercise.sql).
-- Mỗi bài là một câu lệnh duy nhất; mọi câu đều chạy được trên SQLite 3.25+
-- (chỉ dùng window function, mệnh đề WINDOW và frame ROWS / RANGE UNBOUNDED).

-- ============================================================================
-- Bài 1. Kết quả mong đợi: 7 dòng:
--   7013 | 201 | 2026-08-20 |  6000000 | 5000000 | 3 | 15980000
--   7014 | 201 | 2026-10-08 |  2000000 | 5000000 | 3 | 15980000
--   7015 | 201 | 2026-10-08 | -3000000 | 5000000 | 3 | 15980000
--   7016 | 202 | 2026-08-25 |  4000000 | 7980000 | 3 | 15980000
--   7017 | 202 | 2026-10-15 |  4000000 | 7980000 | 3 | 15980000
--   7018 | 202 | 2026-10-30 |   -20000 | 7980000 | 3 | 15980000
--   7019 | 203 | 2026-10-11 |  3000000 | 3000000 | 1 | 15980000
-- Giải thích:
-- - OVER (PARTITION BY account_id) không có ORDER BY nên frame là toàn partition:
--   mọi dòng của cùng tài khoản nhận cùng một tổng. Grain vẫn là một giao dịch.
-- - OVER () là một partition duy nhất gồm các dòng CÒN LẠI SAU WHERE, nên
--   branch_net là tổng của HCM01 (15,980,000), không phải tổng toàn ngân hàng
--   (37,960,000). Window function chạy sau WHERE.
-- - Nếu dùng GROUP BY account_id thì chỉ còn 3 dòng và mất chi tiết giao dịch.
-- ============================================================================
SELECT t.txn_id,
       t.account_id,
       t.txn_date,
       t.amount,
       SUM(t.amount) OVER (PARTITION BY t.account_id) AS account_net,
       COUNT(*)      OVER (PARTITION BY t.account_id) AS account_txn_count,
       SUM(t.amount) OVER ()                          AS branch_net
FROM account_txns t
JOIN accounts a ON a.account_id = t.account_id
WHERE a.branch_code = 'HCM01'
ORDER BY t.txn_id;

-- ============================================================================
-- Bài 2. Kết quả mong đợi: 6 dòng:
--   7001 | 2026-08-03 | deposit    | 10000000 | 10000000 | 10000000
--   7002 | 2026-08-15 | withdrawal | -2000000 |  8000000 |  8000000
--   7003 | 2026-09-05 | deposit    |  3000000 | 11000000 |  9480000
--   7004 | 2026-09-05 | withdrawal | -1500000 |  9500000 |  9480000
--   7005 | 2026-09-05 | fee        |   -20000 |  9480000 |  9480000
--   7006 | 2026-10-02 | withdrawal | -4000000 |  5480000 |  5480000
-- Giải thích bẫy:
-- - Ba giao dịch 7003, 7004, 7005 cùng ngày 2026-09-05 là peers khi cửa sổ chỉ
--   ORDER BY txn_date. Frame mặc định RANGE BETWEEN UNBOUNDED PRECEDING AND
--   CURRENT ROW kéo cả ba vào, nên cả ba dòng hiện 9,480,000 (số dư cuối ngày).
-- - Nếu viết running_balance là SUM(amount) OVER (ORDER BY txn_date) (quên ROWS và
--   tie-breaker), cột này trùng với day_end_balance và sao kê sai ở 7003, 7004.
-- - Ngược lại, nếu thêm txn_id vào ORDER BY của day_end_balance, peers biến mất và
--   cột đó lại thành running balance, mất ý nghĩa "cuối ngày".
-- ============================================================================
SELECT txn_id,
       txn_date,
       txn_type,
       amount,
       SUM(amount) OVER (
         ORDER BY txn_date, txn_id
         ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
       ) AS running_balance,
       SUM(amount) OVER (
         ORDER BY txn_date
         RANGE BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
       ) AS day_end_balance
FROM account_txns
WHERE account_id = 101
ORDER BY txn_date, txn_id;

-- ============================================================================
-- Bài 3. Kết quả mong đợi: 6 dòng:
--   HCM01 | 201 |  8000000 | 1 | 1 | 1
--   HCM01 | 202 |  8000000 | 2 | 1 | 1
--   HCM01 | 203 |  3000000 | 3 | 3 | 2
--   HN01  | 101 | 13000000 | 1 | 1 | 1
--   HN01  | 102 | 10000000 | 2 | 2 | 2
--   HN01  | 103 |  8000000 | 3 | 3 | 3
-- Giải thích:
-- - 201 và 202 cùng nạp 8,000,000: ROW_NUMBER vẫn tách 1 và 2 (nhờ tie-breaker
--   account_id), RANK cho cả hai hạng 1 rồi nhảy sang 3 (có khoảng trống),
--   DENSE_RANK cho 1, 1, 2 (không khoảng trống).
-- - Nếu thêm account_id vào ORDER BY của RANK / DENSE_RANK thì không còn hoà và
--   cả hai cột sẽ giống ROW_NUMBER (sai yêu cầu).
-- - Aggregate được tính trong CTE trước (grain một tài khoản), sau đó mới xếp hạng.
--   'HCM01' đứng trước 'HN01' vì 'C' < 'N' khi so sánh chuỗi.
-- ============================================================================
WITH deposits AS (
  SELECT a.branch_code,
         t.account_id,
         SUM(t.amount) AS total_deposit
  FROM account_txns t
  JOIN accounts a ON a.account_id = t.account_id
  WHERE t.txn_type = 'deposit'
  GROUP BY a.branch_code, t.account_id
)
SELECT branch_code,
       account_id,
       total_deposit,
       ROW_NUMBER() OVER (PARTITION BY branch_code ORDER BY total_deposit DESC, account_id ASC) AS row_num,
       RANK()       OVER (PARTITION BY branch_code ORDER BY total_deposit DESC)                 AS rnk,
       DENSE_RANK() OVER (PARTITION BY branch_code ORDER BY total_deposit DESC)                 AS dense_rnk
FROM deposits
ORDER BY branch_code, row_num;

-- ============================================================================
-- Bài 4. Kết quả mong đợi: 6 dòng:
--   101 | 7006 | 2026-10-02 | withdrawal | -4000000 | 5480000
--   102 | 7010 | 2026-10-20 | deposit    |  2000000 | 9000000
--   103 | 7012 | 2026-10-05 | withdrawal |  -500000 | 7500000
--   201 | 7015 | 2026-10-08 | withdrawal | -3000000 | 5000000
--   202 | 7018 | 2026-10-30 | fee        |   -20000 | 7980000
--   203 | 7019 | 2026-10-11 | deposit    |  3000000 | 3000000
-- Giải thích bẫy:
-- - Viết ROW_NUMBER() OVER (...) = 1 trong WHERE sẽ báo lỗi vì window function
--   chạy sau WHERE; phải tính rn trong CTE rồi lọc ở query ngoài.
-- - Nếu dùng RANK() OVER (PARTITION BY account_id ORDER BY txn_date DESC) thì
--   102 (7009, 7010 cùng 2026-10-20) và 201 (7014, 7015 cùng 2026-10-08) mỗi tài
--   khoản ra 2 dòng: tổng 8 dòng thay vì 6.
-- - current_balance được tính trong CÙNG CTE, trước khi lọc rn = 1. Nếu lọc trước
--   rồi mới SUM, mỗi tài khoản chỉ còn một giao dịch và "số dư" thành amount của
--   giao dịch cuối (ví dụ 101 ra -4,000,000).
-- ============================================================================
WITH ranked AS (
  SELECT account_id,
         txn_id,
         txn_date,
         txn_type,
         amount,
         SUM(amount) OVER (PARTITION BY account_id) AS current_balance,
         ROW_NUMBER() OVER (
           PARTITION BY account_id
           ORDER BY txn_date DESC, txn_id DESC
         ) AS rn
  FROM account_txns
)
SELECT account_id,
       txn_id,
       txn_date,
       txn_type,
       amount,
       current_balance
FROM ranked
WHERE rn = 1
ORDER BY account_id;

-- ============================================================================
-- Bài 5. Kết quả mong đợi: 5 dòng:
--   HCM01 | 2026-08 | 10000000 | NULL    | NULL     | NULL      | 2026-10
--   HCM01 | 2026-10 |  5980000 | 2026-08 | 10000000 | -4020000  | NULL
--   HN01  | 2026-08 | 13000000 | NULL    | NULL     | NULL      | 2026-09
--   HN01  | 2026-09 | 12480000 | 2026-08 | 13000000 | -520000   | 2026-10
--   HN01  | 2026-10 | -3500000 | 2026-09 | 12480000 | -15980000 | NULL
-- Giải thích bẫy:
-- - HCM01 không có giao dịch nào trong tháng 2026-09 nên không có dòng tháng 9;
--   LAG lấy DÒNG đứng trước, vì vậy tháng 10 của HCM01 được so với tháng 8
--   (prev_txn_month = '2026-08'), và LEAD ở tháng 8 trả về '2026-10'. Muốn so
--   đúng tháng lịch phải tạo bảng lịch đủ mọi tháng rồi LEFT JOIN trước khi LAG.
-- - Dòng đầu mỗi chi nhánh: LAG trả NULL, và net_flow - NULL cũng là NULL
--   (lan truyền NULL), đúng yêu cầu. Dòng cuối mỗi chi nhánh: LEAD trả NULL.
-- - Thiếu PARTITION BY branch_code thì HN01 2026-08 sẽ bị so với HCM01 2026-10
--   (dòng liền trước trong thứ tự chung) - một phép so sánh vô nghĩa.
-- - Named WINDOW w giữ cho các hàm LAG / LEAD dùng chung đúng một định nghĩa cửa sổ.
-- ============================================================================
WITH monthly AS (
  SELECT a.branch_code,
         substr(t.txn_date, 1, 7) AS txn_month,
         SUM(t.amount)            AS net_flow
  FROM account_txns t
  JOIN accounts a ON a.account_id = t.account_id
  GROUP BY a.branch_code, substr(t.txn_date, 1, 7)
)
SELECT branch_code,
       txn_month,
       net_flow,
       LAG(txn_month)  OVER w           AS prev_txn_month,
       LAG(net_flow)   OVER w           AS prev_net_flow,
       net_flow - LAG(net_flow) OVER w  AS mom_change,
       LEAD(txn_month) OVER w           AS next_txn_month
FROM monthly
WINDOW w AS (PARTITION BY branch_code ORDER BY txn_month)
ORDER BY branch_code, txn_month;

-- ============================================================================
-- Bài 6. Kết quả mong đợi: 6 dòng:
--   101 | 6 | 2026-08-03 | 10000000 | 2026-10-02 | -4000000
--   102 | 4 | 2026-08-10 |  5000000 | 2026-10-20 |  2000000
--   103 | 2 | 2026-09-01 |  8000000 | 2026-10-05 |  -500000
--   201 | 3 | 2026-08-20 |  6000000 | 2026-10-08 | -3000000
--   202 | 3 | 2026-08-25 |  4000000 | 2026-10-30 |   -20000
--   203 | 1 | 2026-10-11 |  3000000 | 2026-10-11 |  3000000
-- Các lỗi đã sửa so với câu query nháp:
-- 1) WHERE ROW_NUMBER() ... = 1 báo lỗi (window function không được phép trong
--    WHERE). Sửa: tính rn trong CTE, lọc rn = 1 ở query ngoài.
-- 2) LAST_VALUE với frame mặc định (RANGE ... CURRENT ROW) chỉ nhìn tới peer cuối
--    của dòng hiện tại, nên trên dòng đầu tiên nó trả về chính ngày / số tiền đầu
--    tiên. Sửa: frame ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING.
-- 3) ORDER BY chỉ có txn_date: ngày cuối của 102 (7009, 7010) và 201 (7014, 7015)
--    có hai peers, nên "giao dịch cuối" không tất định. Sửa: thêm txn_id.
-- 4) COUNT(*) OVER (... ORDER BY txn_date) là đếm cộng dồn, ở dòng đầu ra 1. Sửa:
--    bỏ ORDER BY để frame là toàn partition.
-- 5) Thiếu ORDER BY cuối câu query: thêm ORDER BY account_id.
-- ============================================================================
WITH lifecycle AS (
  SELECT account_id,
         COUNT(*) OVER (PARTITION BY account_id) AS txn_count,
         FIRST_VALUE(txn_date) OVER w_all        AS first_txn_date,
         FIRST_VALUE(amount)   OVER w_all        AS opening_amount,
         LAST_VALUE(txn_date)  OVER w_all        AS last_txn_date,
         LAST_VALUE(amount)    OVER w_all        AS last_amount,
         ROW_NUMBER() OVER (PARTITION BY account_id ORDER BY txn_date, txn_id) AS rn
  FROM account_txns
  WINDOW w_all AS (
    PARTITION BY account_id
    ORDER BY txn_date, txn_id
    ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
  )
)
SELECT account_id,
       txn_count,
       first_txn_date,
       opening_amount,
       last_txn_date,
       last_amount
FROM lifecycle
WHERE rn = 1
ORDER BY account_id;
