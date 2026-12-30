-- Lab 07 (Capstone): lời giải. Chạy sau exercise.sql (cần bảng và dữ liệu đã sinh).
-- Mỗi bài là một câu lệnh; kết quả mong đợi ghi ở đầu bài đã được chạy kiểm chứng trên SQLite.
-- Bản ghi giao dịch sạch dùng chung một khuôn CTE:
--   WITH clean AS (SELECT * FROM (SELECT t.*, ROW_NUMBER() OVER (PARTITION BY t.txn_ref
--        ORDER BY t.ingested_at DESC) AS rn FROM transactions t) AS d WHERE rn = 1 AND status = 'posted')
-- Subquery trong FROM luôn có alias (AS d): PostgreSQL 15 trở về trước bắt buộc điều này.

-- ============================================================================
-- Bài 1 (Profiling: đếm dòng mọi bảng bằng UNION ALL). Kết quả mong đợi: 7 dòng, cột table_name, row_count.
--   accounts | 852
--   branches | 6
--   core_balances | 851
--   customers | 486
--   loan_installments | 1621
--   loans | 135
--   transactions | 9976
-- Giải thích bẫy:
-- Dùng UNION ALL, không dùng UNION: UNION loại các dòng trùng nhau, nên hai bảng
-- có cùng số dòng vẫn an toàn ở đây chỉ vì table_name khác nhau; thói quen đúng là UNION ALL.
-- ORDER BY đặt một lần ở cuối và áp dụng cho cả tập kết quả đã ghép.
-- ============================================================================
SELECT 'accounts' AS table_name, COUNT(*) AS row_count FROM accounts
UNION ALL SELECT 'branches', COUNT(*) FROM branches
UNION ALL SELECT 'core_balances', COUNT(*) FROM core_balances
UNION ALL SELECT 'customers', COUNT(*) FROM customers
UNION ALL SELECT 'loan_installments', COUNT(*) FROM loan_installments
UNION ALL SELECT 'loans', COUNT(*) FROM loans
UNION ALL SELECT 'transactions', COUNT(*) FROM transactions
ORDER BY table_name;

-- ============================================================================
-- Bài 2 (Giao dịch bị nạp trùng). Kết quả mong đợi: 49 dòng, cột txn_ref, copies, first_ingested_at, last_ingested_at, amount_changed.
--   TX0000199 | 2 | 2025-08-21 09:49:20 | 2025-08-21 11:49:20 | 0
--   TX0000398 | 2 | 2025-12-20 15:51:15 | 2025-12-20 17:51:15 | 0
--   TX0000597 | 2 | 2026-08-26 19:02:04 | 2026-08-26 21:02:04 | 0
--   TX0000796 | 2 | 2025-06-01 17:12:15 | 2025-06-01 19:12:15 | 0
--   TX0000995 | 2 | 2025-05-08 12:35:41 | 2025-05-08 14:35:41 | 0
--   TX0001194 | 2 | 2026-06-20 19:57:08 | 2026-06-20 21:57:08 | 0
--   ...
--   TX0010746 | 2 | 2026-09-27 09:31:10 | 2026-09-27 11:31:10 | 0   (dòng cuối)
-- Giải thích bẫy:
-- Grain của transactions là một lần nạp, không phải một giao dịch: đếm COUNT(*) trên
-- bảng thô sẽ đếm dư. Điều kiện trên số bản ghi phải nằm ở HAVING vì WHERE chạy trước GROUP BY.
-- amount_changed = 1 cho biết bản nạp lại mang số tiền đã sửa: bản sau cùng mới là bản đúng.
-- ============================================================================
SELECT txn_ref,
       COUNT(*) AS copies,
       MIN(ingested_at) AS first_ingested_at,
       MAX(ingested_at) AS last_ingested_at,
       CASE WHEN MIN(amount) <> MAX(amount) THEN 1 ELSE 0 END AS amount_changed
FROM transactions
GROUP BY txn_ref
HAVING COUNT(*) > 1
ORDER BY txn_ref;

-- ============================================================================
-- Bài 3 (Hồ sơ khách hàng trùng). Kết quả mong đợi: 6 dòng, cột cif_hash, keep_customer_id, duplicate_customer_id, profiles.
--   CIF100629 | 17 | 901 | 2
--   CIF102146 | 58 | 902 | 2
--   CIF104921 | 133 | 903 | 2
--   CIF107437 | 201 | 904 | 2
--   CIF112728 | 344 | 905 | 2
--   CIF115170 | 410 | 906 | 2
-- Giải thích bẫy:
-- Đếm khách hàng bằng COUNT(*) trên customers sẽ đếm một người hai lần. Hồ sơ trùng
-- ở đây không có tài khoản, nên các phép đếm đi qua accounts không bị ảnh hưởng, nhưng phép
-- đếm trực tiếp trên customers (Bài 16) thì có.
-- ============================================================================
SELECT cif_hash,
       MIN(customer_id) AS keep_customer_id,
       MAX(customer_id) AS duplicate_customer_id,
       COUNT(*) AS profiles
FROM customers
GROUP BY cif_hash
HAVING COUNT(*) > 1
ORDER BY cif_hash;

-- ============================================================================
-- Bài 4 (Chuẩn hoá phân khúc khách hàng). Kết quả mong đợi: 7 dòng, cột raw_segment, clean_segment, customers.
--   affluent | affluent | 96
--   AFFLUENT | affluent | 3
--   mass | mass | 329
--   Mass  | mass | 7
--   sme | sme | 43
--    sme | sme | 2
--   NULL | unknown | 6
-- Giải thích bẫy:
-- LOWER(NULL) và TRIM(NULL) vẫn là NULL, nên cần COALESCE ở đâu đó để ra 'unknown':
-- COALESCE(LOWER(TRIM(segment)), 'unknown') hay LOWER(TRIM(COALESCE(segment, 'unknown'))) đều đúng.
-- GROUP BY segment gom mọi NULL vào một nhóm.
-- ============================================================================
SELECT segment AS raw_segment,
       COALESCE(LOWER(TRIM(segment)), 'unknown') AS clean_segment,
       COUNT(*) AS customers
FROM customers
GROUP BY segment
ORDER BY clean_segment, customers DESC;

-- ============================================================================
-- Bài 5 (Khử trùng giao dịch và kiểm tra grain). Kết quả mong đợi: 6 dòng, cột txn_type, raw_records, clean_txns, clean_amount.
--   deposit | 4640 | 4544 | 126381500000
--   fee | 346 | 334 | 5500000
--   interest | 670 | 655 | 170010000
--   transfer_in | 1154 | 1129 | 8773750000
--   transfer_out | 1262 | 1232 | 6387800000
--   withdrawal | 1743 | 1698 | 3734300000
-- Giải thích bẫy:
-- Thứ tự quan trọng: chọn bản mới nhất của mỗi txn_ref TRƯỚC, rồi mới lọc status.
-- Nếu lọc status = 'posted' trước rồi mới lấy bản mới nhất, một giao dịch có bản sau cùng là
-- 'reversed' sẽ quay về bản 'posted' cũ và bị tính nhầm.
-- ROW_NUMBER() OVER (PARTITION BY txn_ref ORDER BY ingested_at DESC) = 1 phải lọc qua CTE
-- vì WHERE chạy trước window function.
-- ============================================================================
WITH latest AS (
  SELECT t.*,
         ROW_NUMBER() OVER (PARTITION BY t.txn_ref ORDER BY t.ingested_at DESC) AS rn
  FROM transactions t
  JOIN accounts a ON a.account_id = t.account_id
  WHERE a.currency = 'VND'
)
SELECT txn_type,
       COUNT(*) AS raw_records,
       SUM(CASE WHEN rn = 1 AND status = 'posted' THEN 1 ELSE 0 END) AS clean_txns,
       SUM(CASE WHEN rn = 1 AND status = 'posted' THEN amount ELSE 0 END) AS clean_amount
FROM latest
GROUP BY txn_type
ORDER BY txn_type;

-- ============================================================================
-- Bài 6 (Đối soát số dư với core banking). Kết quả mong đợi: 8 dòng, cột account_id, ledger_balance, core_balance, difference, issue.
--   100042 | 50750000 | 51250000 | 500000 | mismatch
--   100088 | 106800000 | NULL | NULL | missing_in_core
--   100317 | 173217000 | 171967000 | -1250000 | mismatch
--   100456 | 130139000 | 130128000 | -11000 | mismatch
--   199999 | NULL | 3500000 | NULL | missing_in_ledger
--   200050 | 13577 | 13577.5 | 0.5 | mismatch
--   200078 | 266290000 | 286290000 | 20000000 | mismatch
--   300081 | 50000000 | NULL | NULL | missing_in_core
-- Giải thích bẫy:
-- Cần so hai chiều. LEFT JOIN từ accounts chỉ bắt được tài khoản thiếu trong core; chiều
-- ngược lại cần NOT EXISTS (hoặc LEFT JOIN đảo chiều) rồi ghép bằng UNION ALL.
-- So số thập phân bằng ngưỡng ABS(...) >= 0.01 thay vì <>, vì tổng số thực có thể lệch
-- ở chữ số rất nhỏ. Tài khoản USD lệch 0.50 là ví dụ cần bắt được.
-- ============================================================================
WITH clean AS (
  SELECT * FROM (
    SELECT t.*, ROW_NUMBER() OVER (PARTITION BY t.txn_ref ORDER BY t.ingested_at DESC) AS rn
    FROM transactions t
  ) AS d
  WHERE rn = 1 AND status = 'posted'
),
ledger AS (
  SELECT a.account_id,
         COALESCE(SUM(CASE WHEN c.txn_type IN ('deposit', 'transfer_in', 'interest') THEN c.amount
                           ELSE -c.amount END), 0) AS ledger_balance
  FROM accounts a
  LEFT JOIN clean c ON c.account_id = a.account_id
  GROUP BY a.account_id
)
SELECT l.account_id, l.ledger_balance, b.core_balance,
       b.core_balance - l.ledger_balance AS difference,
       CASE WHEN b.account_id IS NULL THEN 'missing_in_core' ELSE 'mismatch' END AS issue
FROM ledger l
LEFT JOIN core_balances b ON b.account_id = l.account_id
WHERE b.account_id IS NULL OR ABS(b.core_balance - l.ledger_balance) >= 0.01
UNION ALL
SELECT b.account_id, NULL, b.core_balance, NULL, 'missing_in_ledger'
FROM core_balances b
WHERE NOT EXISTS (SELECT 1 FROM accounts a WHERE a.account_id = b.account_id)
ORDER BY account_id;

-- ============================================================================
-- Bài 7 (KPI huy động theo chi nhánh, quý 3/2026). Kết quả mong đợi: 6 dòng, cột branch_code, active_customers, deposit_amount, avg_deposit_per_active.
--   HCM-TT | 72 | 5397000000 | 74958333
--   HN-TT | 65 | 4642000000 | 71415385
--   HN-TX | 41 | 3046500000 | 74304878
--   DN | 30 | 2549000000 | 84966667
--   CT | 31 | 2167000000 | 69903226
--   HP | 17 | 822500000 | 48382353
-- Giải thích bẫy:
-- Lọc thời gian bằng khoảng nửa mở txn_ts >= '2026-07-01' AND txn_ts < '2026-10-01';
-- BETWEEN '2026-07-01' AND '2026-09-30' làm mất mọi giao dịch sau 00:00:00 ngày 30/09.
-- Đếm active_customers bằng COUNT(DISTINCT customer_id), không phải số giao dịch.
-- Chia cho số nguyên trong SQLite cắt mất phần lẻ: nhân 1.0 trước khi chia.
-- ============================================================================
WITH clean AS (
  SELECT * FROM (
    SELECT t.*, ROW_NUMBER() OVER (PARTITION BY t.txn_ref ORDER BY t.ingested_at DESC) AS rn
    FROM transactions t
  ) AS d
  WHERE rn = 1 AND status = 'posted'
),
q3 AS (
  SELECT cu.home_branch_id AS branch_id,
         COUNT(DISTINCT CASE WHEN c.txn_type NOT IN ('fee', 'interest') THEN a.customer_id END) AS active_customers,
         SUM(CASE WHEN c.txn_type = 'deposit' THEN c.amount ELSE 0 END) AS deposit_amount
  FROM clean c
  JOIN accounts a ON a.account_id = c.account_id
  JOIN customers cu ON cu.customer_id = a.customer_id
  WHERE a.currency = 'VND'
    AND c.txn_ts >= '2026-07-01' AND c.txn_ts < '2026-10-01'
  GROUP BY cu.home_branch_id
)
SELECT b.branch_code,
       COALESCE(q.active_customers, 0) AS active_customers,
       COALESCE(q.deposit_amount, 0) AS deposit_amount,
       CASE WHEN COALESCE(q.active_customers, 0) = 0 THEN NULL
            ELSE ROUND(q.deposit_amount * 1.0 / q.active_customers, 0) END AS avg_deposit_per_active
FROM branches b
LEFT JOIN q3 q ON q.branch_id = b.branch_id
ORDER BY deposit_amount DESC, b.branch_code;

-- ============================================================================
-- Bài 8 (Tỷ trọng kênh giao dịch theo tháng (pivot)). Kết quả mong đợi: 9 dòng, cột month, total_txns, mobile_pct, atm_pct, counter_pct, internet_pct.
--   2026-01 | 390 | 51.3 | 12.6 | 23.6 | 12.6
--   2026-02 | 338 | 50.9 | 15.1 | 21.9 | 12.1
--   2026-03 | 429 | 52 | 13.1 | 22.4 | 12.6
--   2026-04 | 435 | 57.2 | 12.6 | 18.4 | 11.7
--   2026-05 | 500 | 48.8 | 17.4 | 21.2 | 12.6
--   2026-06 | 468 | 54.7 | 14.7 | 18.8 | 11.8
--   ...
--   2026-09 | 487 | 56.1 | 15.4 | 10.9 | 17.7   (dòng cuối)
-- Giải thích bẫy:
-- Conditional aggregation quét bảng một lần: SUM(CASE WHEN channel = 'mobile' THEN 1 ELSE 0 END).
-- Viết 100.0 thay vì 100: SQLite chia số nguyên thì cắt phần lẻ (100 * SUM / COUNT ra 51 thay vì
-- 51.3, còn SUM / COUNT * 100 ra 0).
-- Giao dịch 'fee' và 'interest' có channel NULL; nếu không loại, bốn tỷ lệ cộng lại không đủ 100.
-- ============================================================================
WITH clean AS (
  SELECT * FROM (
    SELECT t.*, ROW_NUMBER() OVER (PARTITION BY t.txn_ref ORDER BY t.ingested_at DESC) AS rn
    FROM transactions t
  ) AS d
  WHERE rn = 1 AND status = 'posted'
)
SELECT substr(txn_ts, 1, 7) AS month,
       COUNT(*) AS total_txns,
       ROUND(100.0 * SUM(CASE WHEN channel = 'mobile'   THEN 1 ELSE 0 END) / COUNT(*), 1) AS mobile_pct,
       ROUND(100.0 * SUM(CASE WHEN channel = 'atm'      THEN 1 ELSE 0 END) / COUNT(*), 1) AS atm_pct,
       ROUND(100.0 * SUM(CASE WHEN channel = 'counter'  THEN 1 ELSE 0 END) / COUNT(*), 1) AS counter_pct,
       ROUND(100.0 * SUM(CASE WHEN channel = 'internet' THEN 1 ELSE 0 END) / COUNT(*), 1) AS internet_pct
FROM clean
WHERE txn_type NOT IN ('fee', 'interest')
  AND txn_ts >= '2026-01-01' AND txn_ts < '2026-10-01'
GROUP BY substr(txn_ts, 1, 7)
ORDER BY month;

-- ============================================================================
-- Bài 9 (Top 3 khách hàng theo dòng tiền vào ở mỗi chi nhánh). Kết quả mong đợi: 18 dòng, cột branch_code, customer_id, inflow_q3, rnk.
--   CT | 153 | 341250000 | 1
--   CT | 405 | 224750000 | 2
--   CT | 204 | 194750000 | 3
--   DN | 350 | 723500000 | 1
--   DN | 383 | 180500000 | 2
--   DN | 247 | 169500000 | 3
--   ...
--   HP | 205 | 111000000 | 3   (dòng cuối)
-- Giải thích bẫy:
-- Không lọc rnk <= 3 ở WHERE cùng tầng với window function được: tính hạng trong một CTE
-- rồi lọc ở tầng ngoài. Tổng hợp theo khách hàng trước (GROUP BY), xếp hạng sau.
-- ============================================================================
WITH clean AS (
  SELECT * FROM (
    SELECT t.*, ROW_NUMBER() OVER (PARTITION BY t.txn_ref ORDER BY t.ingested_at DESC) AS rn
    FROM transactions t
  ) AS d
  WHERE rn = 1 AND status = 'posted'
),
inflow AS (
  SELECT cu.home_branch_id AS branch_id, a.customer_id, SUM(c.amount) AS inflow_q3
  FROM clean c
  JOIN accounts a ON a.account_id = c.account_id
  JOIN customers cu ON cu.customer_id = a.customer_id
  WHERE a.currency = 'VND'
    AND c.txn_type IN ('deposit', 'transfer_in')
    AND c.txn_ts >= '2026-07-01' AND c.txn_ts < '2026-10-01'
  GROUP BY cu.home_branch_id, a.customer_id
),
ranked AS (
  SELECT i.*, DENSE_RANK() OVER (PARTITION BY branch_id ORDER BY inflow_q3 DESC) AS rnk
  FROM inflow i
)
SELECT b.branch_code, r.customer_id, r.inflow_q3, r.rnk
FROM ranked r
JOIN branches b ON b.branch_id = r.branch_id
WHERE r.rnk <= 3
ORDER BY b.branch_code, r.rnk, r.customer_id;

-- ============================================================================
-- Bài 10 (Cohort giữ chân khách hàng theo quý). Kết quả mong đợi: 6 dòng, cột cohort, customers, retained_q1_pct, retained_q2_pct, retained_q4_pct.
--   2024-Q1 | 51 | 94.1 | 72.5 | 43.1
--   2024-Q2 | 44 | 90.9 | 84.1 | 50
--   2024-Q3 | 40 | 95 | 85 | 65
--   2024-Q4 | 45 | 95.6 | 75.6 | 60
--   2025-Q1 | 42 | 92.9 | 90.5 | 66.7
--   2025-Q2 | 53 | 96.2 | 83 | 56.6
-- Giải thích bẫy:
-- Đổi quý thành số để cộng được: năm * 4 + (tháng - 1) / 3. Quý '2024-Q4' cộng 1 phải ra
-- '2025-Q1', điều mà phép cộng chuỗi không làm được.
-- Mẫu số là toàn bộ cohort: dùng LEFT JOIN từ cohort sang hoạt động và COUNT(DISTINCT ...)
-- có điều kiện; INNER JOIN sẽ làm mất khách không hoạt động và đẩy tỷ lệ lên.
-- ============================================================================
WITH clean AS (
  SELECT * FROM (
    SELECT t.*, ROW_NUMBER() OVER (PARTITION BY t.txn_ref ORDER BY t.ingested_at DESC) AS rn
    FROM transactions t
  ) AS d
  WHERE rn = 1 AND status = 'posted'
),
cohort AS (
  SELECT customer_id,
         CAST(substr(joined_on, 1, 4) AS INTEGER) * 4 + (CAST(substr(joined_on, 6, 2) AS INTEGER) - 1) / 3 AS cq,
         substr(joined_on, 1, 4) || '-Q' || ((CAST(substr(joined_on, 6, 2) AS INTEGER) - 1) / 3 + 1) AS cohort
  FROM customers
  WHERE customer_id IN (SELECT MIN(customer_id) FROM customers GROUP BY cif_hash)
    AND joined_on < '2025-07-01'
),
activity AS (
  SELECT DISTINCT a.customer_id,
         CAST(substr(c.txn_ts, 1, 4) AS INTEGER) * 4 + (CAST(substr(c.txn_ts, 6, 2) AS INTEGER) - 1) / 3 AS aq
  FROM clean c
  JOIN accounts a ON a.account_id = c.account_id
  WHERE c.txn_type NOT IN ('fee', 'interest')
)
SELECT co.cohort,
       COUNT(DISTINCT co.customer_id) AS customers,
       ROUND(100.0 * COUNT(DISTINCT CASE WHEN ac.aq = co.cq + 1 THEN co.customer_id END) / COUNT(DISTINCT co.customer_id), 1) AS retained_q1_pct,
       ROUND(100.0 * COUNT(DISTINCT CASE WHEN ac.aq = co.cq + 2 THEN co.customer_id END) / COUNT(DISTINCT co.customer_id), 1) AS retained_q2_pct,
       ROUND(100.0 * COUNT(DISTINCT CASE WHEN ac.aq = co.cq + 4 THEN co.customer_id END) / COUNT(DISTINCT co.customer_id), 1) AS retained_q4_pct
FROM cohort co
LEFT JOIN activity ac ON ac.customer_id = co.customer_id
GROUP BY co.cohort
ORDER BY co.cohort;

-- ============================================================================
-- Bài 11 (Tăng trưởng huy động theo tháng với LAG). Kết quả mong đợi: 12 dòng, cột month, deposit_amount, prev_month_amount, mom_growth_pct.
--   2025-10 | 4925500000 | 4903000000 | 0.5
--   2025-11 | 5283500000 | 4925500000 | 7.3
--   2025-12 | 5199000000 | 5283500000 | -1.6
--   2026-01 | 6353000000 | 5199000000 | 22.2
--   2026-02 | 5088500000 | 6353000000 | -19.9
--   2026-03 | 6192500000 | 5088500000 | 21.7
--   ...
--   2026-09 | 7089500000 | 6303000000 | 12.5   (dòng cuối)
-- Giải thích bẫy:
-- Nếu lọc month >= '2025-10' trước khi tính LAG, tháng 2025-10 không còn tháng trước để
-- nhìn lại và prev_month_amount thành NULL. Tính LAG trên toàn chuỗi trong CTE, lọc ở tầng ngoài.
-- ============================================================================
WITH clean AS (
  SELECT * FROM (
    SELECT t.*, ROW_NUMBER() OVER (PARTITION BY t.txn_ref ORDER BY t.ingested_at DESC) AS rn
    FROM transactions t
  ) AS d
  WHERE rn = 1 AND status = 'posted'
),
monthly AS (
  SELECT substr(c.txn_ts, 1, 7) AS month, SUM(c.amount) AS deposit_amount
  FROM clean c
  JOIN accounts a ON a.account_id = c.account_id
  WHERE a.currency = 'VND' AND c.txn_type = 'deposit'
  GROUP BY substr(c.txn_ts, 1, 7)
),
with_prev AS (
  SELECT month, deposit_amount,
         LAG(deposit_amount) OVER (ORDER BY month) AS prev_month_amount
  FROM monthly
)
SELECT month, deposit_amount, prev_month_amount,
       ROUND(100.0 * (deposit_amount - prev_month_amount) / prev_month_amount, 1) AS mom_growth_pct
FROM with_prev
WHERE month >= '2025-10'
ORDER BY month;

-- ============================================================================
-- Bài 12 (Khách hàng giá trị cao đang ngủ đông). Kết quả mong đợi: 25 dòng, cột customer_id, branch_code, last_txn_date, days_inactive, open_accounts, open_balance_vnd.
--   305 | HN-TT | 2025-10-11 | 354 | 2 | 384950000
--   23 | DN | 2025-10-13 | 352 | 2 | 365720000
--   230 | CT | 2025-10-20 | 345 | 3 | 387440000
--   133 | HN-TT | 2025-10-24 | 341 | 2 | 362189000
--   314 | HN-TX | 2025-11-20 | 314 | 2 | 448919000
--   303 | HN-TT | 2025-12-21 | 283 | 2 | 375030000
--   ...
--   401 | CT | 2026-06-29 | 93 | 2 | 395120000   (dòng cuối)
-- Giải thích bẫy:
-- Số dư và ngày hoạt động có grain khác nhau (theo tài khoản còn mở và theo mọi tài khoản):
-- tính hai CTE riêng rồi mới JOIN theo customer_id, tránh gộp chung một GROUP BY.
-- Khoản nộp tiền lúc mở tài khoản cũng là giao dịch chủ động.
-- ============================================================================
WITH clean AS (
  SELECT * FROM (
    SELECT t.*, ROW_NUMBER() OVER (PARTITION BY t.txn_ref ORDER BY t.ingested_at DESC) AS rn
    FROM transactions t
  ) AS d
  WHERE rn = 1 AND status = 'posted'
),
open_balance AS (
  SELECT a.customer_id,
         COUNT(DISTINCT a.account_id) AS open_accounts,
         COALESCE(SUM(CASE WHEN c.txn_type IN ('deposit', 'transfer_in', 'interest') THEN c.amount
                           ELSE -c.amount END), 0) AS open_balance_vnd
  FROM accounts a
  LEFT JOIN clean c ON c.account_id = a.account_id
  WHERE a.closed_on IS NULL AND a.currency = 'VND'
  GROUP BY a.customer_id
),
last_activity AS (
  SELECT a.customer_id, MAX(date(c.txn_ts)) AS last_txn_date
  FROM clean c
  JOIN accounts a ON a.account_id = c.account_id
  WHERE c.txn_type NOT IN ('fee', 'interest')
  GROUP BY a.customer_id
)
SELECT o.customer_id, b.branch_code, la.last_txn_date,
       CAST(julianday('2026-09-30') - julianday(la.last_txn_date) AS INTEGER) AS days_inactive,
       o.open_accounts, o.open_balance_vnd
FROM open_balance o
JOIN last_activity la ON la.customer_id = o.customer_id
JOIN customers cu ON cu.customer_id = o.customer_id
JOIN branches b ON b.branch_id = cu.home_branch_id
WHERE julianday('2026-09-30') - julianday(la.last_txn_date) BETWEEN 91 AND 365
  AND o.open_balance_vnd >= 300000000
ORDER BY days_inactive DESC, o.customer_id;

-- ============================================================================
-- Bài 13 (Số ngày quá hạn (DPD) của từng khoản vay). Kết quả mong đợi: 18 dòng, cột loan_id, customer_id, product, oldest_unpaid_due, dpd, dpd_bucket.
--   5182 | 182 | personal | 2025-03-25 | 554 | 90+
--   5075 | 75 | personal | 2025-06-02 | 485 | 90+
--   5129 | 129 | auto | 2025-08-26 | 400 | 90+
--   5105 | 105 | personal | 2025-08-29 | 397 | 90+
--   5084 | 84 | mortgage | 2025-11-05 | 329 | 90+
--   5312 | 312 | personal | 2026-01-02 | 271 | 90+
--   ...
--   5283 | 283 | personal | 2026-09-23 | 7 | 1-30   (dòng cuối)
-- Giải thích bẫy:
-- DPD tính từ kỳ chưa trả CŨ NHẤT (MIN(due_date)), không phải kỳ gần nhất.
-- Một kỳ đã trả trễ nhưng trả trước ngày chốt thì không còn quá hạn.
-- Thứ tự nhánh CASE phải đi từ nhỏ đến lớn (<= 30, <= 60, <= 90, còn lại '90+').
-- ============================================================================
WITH oldest_unpaid AS (
  SELECT loan_id, MIN(due_date) AS oldest_unpaid_due
  FROM loan_installments
  WHERE paid_on IS NULL AND due_date <= '2026-09-30'
  GROUP BY loan_id
),
dpd AS (
  SELECT l.loan_id, l.customer_id, l.product, o.oldest_unpaid_due,
         CAST(julianday('2026-09-30') - julianday(o.oldest_unpaid_due) AS INTEGER) AS dpd
  FROM loans l
  JOIN oldest_unpaid o ON o.loan_id = l.loan_id
)
SELECT loan_id, customer_id, product, oldest_unpaid_due, dpd,
       CASE WHEN dpd <= 30 THEN '1-30'
            WHEN dpd <= 60 THEN '31-60'
            WHEN dpd <= 90 THEN '61-90'
            ELSE '90+' END AS dpd_bucket
FROM dpd
WHERE dpd > 0
ORDER BY dpd DESC, loan_id;

-- ============================================================================
-- Bài 14 (Chất lượng danh mục cho vay theo sản phẩm (PAR30)). Kết quả mong đợi: 3 dòng, cột product, loans, outstanding_principal, par30_outstanding, par30_pct.
--   auto | 33 | 15983194591 | 960416670 | 6.01
--   mortgage | 24 | 32786111233 | 2881944454 | 8.79
--   personal | 78 | 2026389270 | 303333350 | 14.97
-- Giải thích bẫy:
-- JOIN thẳng loans với loan_installments rồi SUM(principal) sẽ cộng principal một lần cho
-- mỗi kỳ trả nợ (fan-out 1:N). Tổng hợp loan_installments theo loan_id trong CTE trước, rồi
-- mới JOIN về loans (pre-aggregation).
-- Khoản vay chưa có kỳ nào quá hạn vẫn phải nằm trong mẫu số: dùng LEFT JOIN và COALESCE(dpd, 0).
-- ============================================================================
WITH paid AS (
  SELECT loan_id, COALESCE(SUM(paid_amount), 0) AS paid_amount
  FROM loan_installments
  GROUP BY loan_id
),
dpd AS (
  SELECT loan_id,
         CAST(julianday('2026-09-30') - julianday(MIN(due_date)) AS INTEGER) AS dpd
  FROM loan_installments
  WHERE paid_on IS NULL AND due_date <= '2026-09-30'
  GROUP BY loan_id
),
book AS (
  SELECT l.loan_id, l.product,
         l.principal - COALESCE(p.paid_amount, 0) AS outstanding,
         COALESCE(d.dpd, 0) AS dpd
  FROM loans l
  LEFT JOIN paid p ON p.loan_id = l.loan_id
  LEFT JOIN dpd d ON d.loan_id = l.loan_id
)
SELECT product,
       COUNT(*) AS loans,
       SUM(outstanding) AS outstanding_principal,
       SUM(CASE WHEN dpd > 30 THEN outstanding ELSE 0 END) AS par30_outstanding,
       ROUND(100.0 * SUM(CASE WHEN dpd > 30 THEN outstanding ELSE 0 END) / SUM(outstanding), 2) AS par30_pct
FROM book
GROUP BY product
ORDER BY product;

-- ============================================================================
-- Bài 15 (Phát hiện rút tiền bất thường bằng window frame). Kết quả mong đợi: 5 dòng, cột txn_ref, account_id, txn_ts, amount, avg_prev5.
--   TX0030005 | 100232 | 2025-12-01 02:15:05 | 48000000 | 1920000
--   TX0030004 | 100162 | 2025-12-24 02:14:05 | 45000000 | 1960000
--   TX0030002 | 100034 | 2026-08-04 02:12:05 | 39000000 | 1040000
--   TX0030001 | 100051 | 2026-08-21 02:11:05 | 36000000 | 1900000
--   TX0030003 | 100152 | 2026-09-03 02:13:05 | 42000000 | 1260000
-- Giải thích bẫy:
-- Frame phải là ROWS BETWEEN 5 PRECEDING AND 1 PRECEDING: frame mặc định (có ORDER BY) tính
-- cả dòng hiện tại, làm khoản rút lớn tự kéo trung bình của chính nó lên.
-- Đếm số lần rút trước đó bằng COUNT(*) với frame UNBOUNDED PRECEDING AND 1 PRECEDING.
-- Lọc trên kết quả window function phải đặt ở tầng ngoài CTE.
-- ============================================================================
WITH clean AS (
  SELECT * FROM (
    SELECT t.*, ROW_NUMBER() OVER (PARTITION BY t.txn_ref ORDER BY t.ingested_at DESC) AS rn
    FROM transactions t
  ) AS d
  WHERE rn = 1 AND status = 'posted'
),
w AS (
  SELECT c.txn_ref, c.account_id, c.txn_ts, c.amount,
         AVG(c.amount) OVER (PARTITION BY c.account_id ORDER BY c.txn_ts, c.txn_ref
                             ROWS BETWEEN 5 PRECEDING AND 1 PRECEDING) AS avg_prev5,
         COUNT(*) OVER (PARTITION BY c.account_id ORDER BY c.txn_ts, c.txn_ref
                        ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING) AS prior_withdrawals
  FROM clean c
  JOIN accounts a ON a.account_id = c.account_id
  WHERE c.txn_type = 'withdrawal' AND a.currency = 'VND'
)
SELECT txn_ref, account_id, txn_ts, amount, ROUND(avg_prev5, 0) AS avg_prev5
FROM w
WHERE prior_withdrawals >= 5 AND amount >= 5 * avg_prev5
ORDER BY txn_ts, txn_ref;

-- ============================================================================
-- Bài 16 (Bảng tổng hợp cho ban điều hành). Kết quả mong đợi: 6 dòng, cột branch_code, customers, active_customers_q3, open_accounts, deposit_balance_vnd, loans_outstanding, par30_pct.
--   HN-TT | 123 | 65 | 179 | 25904795000 | 12265555687 | 4.6
--   HN-TX | 69 | 41 | 109 | 16006457000 | 11551389010 | 20.8
--   HP | 41 | 17 | 51 | 8267159000 | 5592916746 | 8.57
--   DN | 60 | 30 | 86 | 13900158000 | 4576805645 | 0.94
--   HCM-TT | 136 | 72 | 184 | 28112059000 | 14589583517 | 4.5
--   CT | 51 | 31 | 69 | 9881264000 | 2219444489 | 0
-- Giải thích bẫy:
-- Đây là bẫy fan-out lớn nhất của dự án: JOIN cùng lúc tài khoản, giao dịch và khoản vay
-- rồi SUM sẽ nhân bản số tiền. Mỗi chỉ số tính trong một CTE riêng ở grain chi nhánh, rồi
-- LEFT JOIN tất cả về branches.
-- Đối chiếu: tổng loans_outstanding của 6 chi nhánh phải bằng tổng outstanding_principal
-- ở Bài 14; tổng customers phải bằng số cif_hash khác nhau.
-- ============================================================================
WITH clean AS (
  SELECT * FROM (
    SELECT t.*, ROW_NUMBER() OVER (PARTITION BY t.txn_ref ORDER BY t.ingested_at DESC) AS rn
    FROM transactions t
  ) AS d
  WHERE rn = 1 AND status = 'posted'
),
real_customers AS (
  SELECT * FROM customers
  WHERE customer_id IN (SELECT MIN(customer_id) FROM customers GROUP BY cif_hash)
),
cust AS (
  SELECT home_branch_id AS branch_id, COUNT(*) AS customers
  FROM real_customers GROUP BY home_branch_id
),
deposits AS (
  SELECT cu.home_branch_id AS branch_id,
         COUNT(DISTINCT a.account_id) AS open_accounts,
         COALESCE(SUM(CASE WHEN c.txn_type IN ('deposit', 'transfer_in', 'interest') THEN c.amount
                           ELSE -c.amount END), 0) AS deposit_balance_vnd
  FROM accounts a
  JOIN customers cu ON cu.customer_id = a.customer_id
  LEFT JOIN clean c ON c.account_id = a.account_id
  WHERE a.closed_on IS NULL AND a.currency = 'VND'
  GROUP BY cu.home_branch_id
),
active AS (
  SELECT cu.home_branch_id AS branch_id, COUNT(DISTINCT a.customer_id) AS active_customers_q3
  FROM clean c
  JOIN accounts a ON a.account_id = c.account_id
  JOIN customers cu ON cu.customer_id = a.customer_id
  WHERE c.txn_type NOT IN ('fee', 'interest')
    AND c.txn_ts >= '2026-07-01' AND c.txn_ts < '2026-10-01'
  GROUP BY cu.home_branch_id
),
book AS (
  SELECT l.loan_id, cu.home_branch_id AS branch_id,
         l.principal - COALESCE((SELECT SUM(i.paid_amount) FROM loan_installments i WHERE i.loan_id = l.loan_id), 0) AS outstanding,
         COALESCE((SELECT CAST(julianday('2026-09-30') - julianday(MIN(i.due_date)) AS INTEGER)
                   FROM loan_installments i
                   WHERE i.loan_id = l.loan_id AND i.paid_on IS NULL AND i.due_date <= '2026-09-30'), 0) AS dpd
  FROM loans l
  JOIN customers cu ON cu.customer_id = l.customer_id
),
credit AS (
  SELECT branch_id,
         SUM(outstanding) AS loans_outstanding,
         ROUND(100.0 * SUM(CASE WHEN dpd > 30 THEN outstanding ELSE 0 END) / SUM(outstanding), 2) AS par30_pct
  FROM book GROUP BY branch_id
)
SELECT b.branch_code,
       COALESCE(cu.customers, 0) AS customers,
       COALESCE(ac.active_customers_q3, 0) AS active_customers_q3,
       COALESCE(d.open_accounts, 0) AS open_accounts,
       COALESCE(d.deposit_balance_vnd, 0) AS deposit_balance_vnd,
       COALESCE(cr.loans_outstanding, 0) AS loans_outstanding,
       COALESCE(cr.par30_pct, 0) AS par30_pct
FROM branches b
LEFT JOIN cust cu ON cu.branch_id = b.branch_id
LEFT JOIN active ac ON ac.branch_id = b.branch_id
LEFT JOIN deposits d ON d.branch_id = b.branch_id
LEFT JOIN credit cr ON cr.branch_id = b.branch_id
ORDER BY b.branch_id;
