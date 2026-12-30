-- Lab 10 (Capstone): Lời giải (chạy sau exercise.sql).
-- Mỗi bài được chấm trên một bản dữ liệu mới, đồng thời chạy tuần tự cả file sau exercise.sql
-- vẫn cho đúng kết quả mong đợi.
-- Các dòng kết quả mong đợi được liệt kê theo đúng thứ tự ORDER BY của lời giải.

PRAGMA foreign_keys = ON;

-- ============================================================================
-- Bài 1. Kết quả mong đợi: 12 dòng
--   1  | PAY-001 | 201 | 2000000   | integer | 2026-10-01 | ok
--   2  | PAY-002 | 201 | 500000    | integer | 2026-10-02 | ok
--   3  | PAY-003 | 203 | 1500000   | integer | 03/10/2026 | cleanable_format
--   4  | PAY-004 | 203 | 1,200,000 | text    | 2026-10-04 | cleanable_format
--   5  | PAY-005 | 204 | N/A       | text    | 2026-10-05 | bad_amount_format
--   6  | PAY-006 | 204 | NULL      | null    | 2026-10-05 | null_amount
--   7  | PAY-007 | 202 | -300000   | integer | 2026-10-06 | non_positive_amount
--   8  | PAY-008 | 202 | 0         | integer | 2026-10-06 | non_positive_amount
--   9  | PAY-009 | 999 | 800000    | integer | 2026-10-07 | orphan_account
--   10 | PAY-001 | 201 | 2000000   | integer | 2026-10-01 | duplicate_key
--   11 | PAY-010 | 204 | 700000    | integer | 2026-02-30 | invalid_date
--   12 | PAY-011 | 204 | 900000    | integer | 2026-10-08 | ok
-- Giải thích bẫy:
-- - Dòng 2 ('500000') được SQLite type affinity tự đổi sang storage class integer khi INSERT vào
--   cột amount INTEGER, nên typeof(amount) = 'integer' và issue_code = 'ok'.
-- - Dòng 4 ('1,200,000') và dòng 5 ('N/A') không phải số hợp lệ nên SQLite giữ lại dưới dạng text.
-- - Dòng 11 ('2026-02-30') khớp GLOB nhưng date('2026-02-30') trả về '2026-03-02' <> '2026-02-30',
--   nhờ vậy bị chặn đúng là invalid_date.
-- ============================================================================
WITH prepared AS (
  SELECT
    s.staging_id,
    s.idempotency_key,
    s.account_id,
    s.direction,
    s.amount,
    typeof(s.amount) AS amount_type,
    s.txn_date,
    CASE
      WHEN s.idempotency_key IS NOT NULL
           AND EXISTS (
             SELECT 1
             FROM raw_payments_staging s2
             WHERE s2.idempotency_key = s.idempotency_key
               AND s2.staging_id < s.staging_id
           ) THEN 1
      ELSE 0
    END AS is_duplicate,
    CASE
      WHEN s.account_id IS NOT NULL
           AND EXISTS (SELECT 1 FROM accounts a WHERE a.account_id = s.account_id) THEN 1
      ELSE 0
    END AS account_exists,
    CASE
      WHEN typeof(s.amount) = 'integer' THEN s.amount
      WHEN typeof(s.amount) = 'text'
           AND length(replace(trim(s.amount), ',', '')) > 0
           AND replace(trim(s.amount), ',', '') NOT GLOB '*[^0-9]*'
        THEN CAST(replace(trim(s.amount), ',', '') AS INTEGER)
      ELSE NULL
    END AS clean_amount,
    CASE
      WHEN s.txn_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]' THEN s.txn_date
      WHEN s.txn_date GLOB '[0-9][0-9]/[0-9][0-9]/[0-9][0-9][0-9][0-9]'
        THEN substr(s.txn_date, 7, 4) || '-' || substr(s.txn_date, 4, 2) || '-' || substr(s.txn_date, 1, 2)
      ELSE NULL
    END AS iso_date
  FROM raw_payments_staging s
)
SELECT
  staging_id,
  idempotency_key,
  account_id,
  amount,
  amount_type,
  txn_date,
  CASE
    WHEN is_duplicate = 1 THEN 'duplicate_key'
    WHEN account_exists = 0 THEN 'orphan_account'
    WHEN direction IS NULL OR direction NOT IN ('credit', 'debit') THEN 'bad_direction'
    WHEN amount IS NULL THEN 'null_amount'
    WHEN clean_amount IS NULL THEN 'bad_amount_format'
    WHEN clean_amount <= 0 THEN 'non_positive_amount'
    WHEN iso_date IS NULL OR date(iso_date) IS NOT iso_date THEN 'invalid_date'
    WHEN amount_type = 'text' OR txn_date GLOB '[0-9][0-9]/[0-9][0-9]/[0-9][0-9][0-9][0-9]' THEN 'cleanable_format'
    ELSE 'ok'
  END AS issue_code
FROM prepared
ORDER BY staging_id;

-- ============================================================================
-- Bài 2. Kết quả mong đợi: 5 dòng
--   PAY-001 | 201 | credit | 2000000 | 2026-10-01 | branch   | posted
--   PAY-002 | 201 | debit  | 500000  | 2026-10-02 | atm      | posted
--   PAY-003 | 203 | credit | 1500000 | 2026-10-03 | internet | posted
--   PAY-004 | 203 | debit  | 1200000 | 2026-10-04 | mobile   | posted
--   PAY-011 | 204 | credit | 900000  | 2026-10-08 | mobile   | posted
-- Giải thích bẫy:
-- - Dùng INSERT ... SELECT ... WHERE ... ON CONFLICT (idempotency_key) DO NOTHING: lần chạy thứ
--   hai đụng UNIQUE(idempotency_key) và bỏ qua lặng lẽ, giữ nguyên 5 dòng ban đầu.
-- - Nếu dùng INSERT OR REPLACE thì dòng cũ bị xóa rồi chèn lại, mất entry_id gốc và lịch sử audit.
-- - Nếu bỏ mệnh đề WHERE trước ON CONFLICT, SQLite có thể hiểu nhầm cú pháp ON của JOIN.
-- ============================================================================
DROP TABLE IF EXISTS ledger_load;

CREATE TABLE ledger_load (
  entry_id        INTEGER PRIMARY KEY,
  idempotency_key TEXT NOT NULL UNIQUE CHECK (length(trim(idempotency_key)) > 0),
  account_id      INTEGER NOT NULL REFERENCES accounts(account_id),
  direction       TEXT NOT NULL CHECK (direction IN ('credit', 'debit')),
  amount          INTEGER NOT NULL CHECK (amount > 0),
  txn_date        TEXT NOT NULL
                  CHECK (txn_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'
                         AND date(txn_date) IS txn_date),
  channel         TEXT NOT NULL CHECK (channel IN ('branch', 'atm', 'mobile', 'internet')),
  status          TEXT NOT NULL DEFAULT 'posted' CHECK (status IN ('posted', 'reversed'))
) STRICT;

CREATE INDEX idx_ledger_load_account_date ON ledger_load(account_id, txn_date);

-- Lần nạp 1
WITH prepared AS (
  SELECT
    s.staging_id,
    s.idempotency_key,
    s.account_id,
    s.direction,
    s.amount,
    typeof(s.amount) AS amount_type,
    s.txn_date,
    s.channel,
    CASE
      WHEN s.idempotency_key IS NOT NULL
           AND EXISTS (
             SELECT 1
             FROM raw_payments_staging s2
             WHERE s2.idempotency_key = s.idempotency_key
               AND s2.staging_id < s.staging_id
           ) THEN 1
      ELSE 0
    END AS is_duplicate,
    CASE
      WHEN s.account_id IS NOT NULL
           AND EXISTS (SELECT 1 FROM accounts a WHERE a.account_id = s.account_id) THEN 1
      ELSE 0
    END AS account_exists,
    CASE
      WHEN typeof(s.amount) = 'integer' THEN s.amount
      WHEN typeof(s.amount) = 'text'
           AND length(replace(trim(s.amount), ',', '')) > 0
           AND replace(trim(s.amount), ',', '') NOT GLOB '*[^0-9]*'
        THEN CAST(replace(trim(s.amount), ',', '') AS INTEGER)
      ELSE NULL
    END AS clean_amount,
    CASE
      WHEN s.txn_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]' THEN s.txn_date
      WHEN s.txn_date GLOB '[0-9][0-9]/[0-9][0-9]/[0-9][0-9][0-9][0-9]'
        THEN substr(s.txn_date, 7, 4) || '-' || substr(s.txn_date, 4, 2) || '-' || substr(s.txn_date, 1, 2)
      ELSE NULL
    END AS iso_date
  FROM raw_payments_staging s
)
INSERT INTO ledger_load (idempotency_key, account_id, direction, amount, txn_date, channel, status)
SELECT idempotency_key, account_id, direction, clean_amount, iso_date, channel, 'posted'
FROM prepared
WHERE is_duplicate = 0
  AND account_exists = 1
  AND direction IN ('credit', 'debit')
  AND amount IS NOT NULL
  AND clean_amount > 0
  AND iso_date IS NOT NULL
  AND date(iso_date) = iso_date
ORDER BY staging_id
ON CONFLICT (idempotency_key) DO NOTHING;

-- Lần nạp 2 (chứng minh tính idempotent: changes() = 0, vẫn đúng 5 dòng)
WITH prepared AS (
  SELECT
    s.staging_id,
    s.idempotency_key,
    s.account_id,
    s.direction,
    s.amount,
    typeof(s.amount) AS amount_type,
    s.txn_date,
    s.channel,
    CASE
      WHEN s.idempotency_key IS NOT NULL
           AND EXISTS (
             SELECT 1
             FROM raw_payments_staging s2
             WHERE s2.idempotency_key = s.idempotency_key
               AND s2.staging_id < s.staging_id
           ) THEN 1
      ELSE 0
    END AS is_duplicate,
    CASE
      WHEN s.account_id IS NOT NULL
           AND EXISTS (SELECT 1 FROM accounts a WHERE a.account_id = s.account_id) THEN 1
      ELSE 0
    END AS account_exists,
    CASE
      WHEN typeof(s.amount) = 'integer' THEN s.amount
      WHEN typeof(s.amount) = 'text'
           AND length(replace(trim(s.amount), ',', '')) > 0
           AND replace(trim(s.amount), ',', '') NOT GLOB '*[^0-9]*'
        THEN CAST(replace(trim(s.amount), ',', '') AS INTEGER)
      ELSE NULL
    END AS clean_amount,
    CASE
      WHEN s.txn_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]' THEN s.txn_date
      WHEN s.txn_date GLOB '[0-9][0-9]/[0-9][0-9]/[0-9][0-9][0-9][0-9]'
        THEN substr(s.txn_date, 7, 4) || '-' || substr(s.txn_date, 4, 2) || '-' || substr(s.txn_date, 1, 2)
      ELSE NULL
    END AS iso_date
  FROM raw_payments_staging s
)
INSERT INTO ledger_load (idempotency_key, account_id, direction, amount, txn_date, channel, status)
SELECT idempotency_key, account_id, direction, clean_amount, iso_date, channel, 'posted'
FROM prepared
WHERE is_duplicate = 0
  AND account_exists = 1
  AND direction IN ('credit', 'debit')
  AND amount IS NOT NULL
  AND clean_amount > 0
  AND iso_date IS NOT NULL
  AND date(iso_date) = iso_date
ORDER BY staging_id
ON CONFLICT (idempotency_key) DO NOTHING;

SELECT idempotency_key, account_id, direction, amount, txn_date, channel, status
FROM ledger_load
ORDER BY idempotency_key;

-- ============================================================================
-- Bài 3. Kết quả mong đợi: 1 dòng
--   12 | 5 | 7 | 4400000 | 1700000 | 6100000 | 2700000 | 0
-- Giải thích:
-- - staged_rows = 12, valid_rows = 5 (dòng 1, 2, 3, 4, 12), rejected_rows = 7 (dòng 5..11).
-- - credit: 2000000 + 1500000 + 900000 = 4400000; debit: 500000 + 1200000 = 1700000.
-- - gross = 6100000, net = 2700000, count_diff = 12 - (5 + 7) = 0.
-- ============================================================================
WITH prepared AS (
  SELECT
    s.staging_id,
    s.direction,
    s.amount,
    CASE
      WHEN s.idempotency_key IS NOT NULL
           AND EXISTS (
             SELECT 1
             FROM raw_payments_staging s2
             WHERE s2.idempotency_key = s.idempotency_key
               AND s2.staging_id < s.staging_id
           ) THEN 1
      ELSE 0
    END AS is_duplicate,
    CASE
      WHEN s.account_id IS NOT NULL
           AND EXISTS (SELECT 1 FROM accounts a WHERE a.account_id = s.account_id) THEN 1
      ELSE 0
    END AS account_exists,
    CASE
      WHEN typeof(s.amount) = 'integer' THEN s.amount
      WHEN typeof(s.amount) = 'text'
           AND length(replace(trim(s.amount), ',', '')) > 0
           AND replace(trim(s.amount), ',', '') NOT GLOB '*[^0-9]*'
        THEN CAST(replace(trim(s.amount), ',', '') AS INTEGER)
      ELSE NULL
    END AS clean_amount,
    CASE
      WHEN s.txn_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]' THEN s.txn_date
      WHEN s.txn_date GLOB '[0-9][0-9]/[0-9][0-9]/[0-9][0-9][0-9][0-9]'
        THEN substr(s.txn_date, 7, 4) || '-' || substr(s.txn_date, 4, 2) || '-' || substr(s.txn_date, 1, 2)
      ELSE NULL
    END AS iso_date
  FROM raw_payments_staging s
),
classified AS (
  SELECT
    direction,
    clean_amount,
    CASE
      WHEN is_duplicate = 0
           AND account_exists = 1
           AND direction IN ('credit', 'debit')
           AND amount IS NOT NULL
           AND clean_amount > 0
           AND iso_date IS NOT NULL
           AND date(iso_date) = iso_date
        THEN 1
      ELSE 0
    END AS is_valid
  FROM prepared
)
SELECT
  COUNT(*) AS staged_rows,
  SUM(CASE WHEN is_valid = 1 THEN 1 ELSE 0 END) AS valid_rows,
  SUM(CASE WHEN is_valid = 0 THEN 1 ELSE 0 END) AS rejected_rows,
  SUM(CASE WHEN is_valid = 1 AND direction = 'credit' THEN clean_amount ELSE 0 END) AS valid_credit_vnd,
  SUM(CASE WHEN is_valid = 1 AND direction = 'debit'  THEN clean_amount ELSE 0 END) AS valid_debit_vnd,
  SUM(CASE WHEN is_valid = 1 THEN clean_amount ELSE 0 END) AS valid_gross_vnd,
  SUM(CASE
        WHEN is_valid = 1 AND direction = 'credit' THEN clean_amount
        WHEN is_valid = 1 AND direction = 'debit'  THEN -clean_amount
        ELSE 0
      END) AS valid_net_vnd,
  COUNT(*)
    - (SUM(CASE WHEN is_valid = 1 THEN 1 ELSE 0 END)
       + SUM(CASE WHEN is_valid = 0 THEN 1 ELSE 0 END)) AS count_diff
FROM classified;

-- ============================================================================
-- Bài 4. Kết quả mong đợi: 4 dòng
--   3 | K-302-A | 302 | debit  | 300000 | posted   | duplicate_key
--   5 | K-303-B | 303 | debit  | 200000 | reversed | reversed_excluded
--   7 | K-999-A | 999 | credit | 600000 | posted   | orphan_account
--   8 | K-304-B | 304 | refund | 100000 | posted   | invalid_direction
-- Giải thích bẫy:
-- - Một query đối chiếu ngây thơ bỏ sót bộ lọc status = 'posted' sẽ kéo dòng 5 vào tính toán.
-- - Một biểu thức CASE WHEN direction = 'credit' THEN amount ELSE -amount END sẽ âm thầm trừ
--   dòng 8 ('refund') như một khoản debit.
-- ============================================================================
WITH flagged AS (
  SELECT
    t.txn_id,
    t.idempotency_key,
    t.account_id,
    t.direction,
    t.amount,
    t.status,
    CASE
      WHEN t.idempotency_key IS NOT NULL
           AND EXISTS (
             SELECT 1
             FROM transactions_broken t2
             WHERE t2.idempotency_key = t.idempotency_key
               AND t2.txn_id < t.txn_id
           ) THEN 'duplicate_key'
      WHEN a.account_id IS NULL THEN 'orphan_account'
      WHEN t.direction NOT IN ('credit', 'debit') THEN 'invalid_direction'
      WHEN t.status <> 'posted' THEN 'reversed_excluded'
      ELSE NULL
    END AS issue_type
  FROM transactions_broken t
  LEFT JOIN accounts_broken a ON a.account_id = t.account_id
)
SELECT txn_id, idempotency_key, account_id, direction, amount, status, issue_type
FROM flagged
WHERE issue_type IS NOT NULL
ORDER BY txn_id;

-- ============================================================================
-- Bài 5. Kết quả mong đợi: 4 dòng
--   301 | 1000000 | 1500000 |  500000 | 1500000 |       0 | matched
--   302 | 2000000 | 1700000 | -600000 | 1400000 |  300000 | mismatch
--   303 |  500000 |  900000 |  400000 |  900000 |       0 | matched
--   304 | 1500000 | 1500000 |  250000 | 1750000 | -250000 | mismatch
-- Giải thích bẫy:
-- - Chênh lệch toàn cục chỉ là +50000 (5600000 - 5550000), che giấu hai lỗi lớn ngược dấu:
--   302 thừa dòng debit trùng (+300000) và 304 chưa cộng balance cho K-304-A (-250000).
-- - Phải đặt điều kiện status = 'posted' và direction IN ('credit', 'debit') ngay ở bảng con
--   hoặc trong mệnh đề ON của LEFT JOIN; nếu đặt ở WHERE thì tài khoản có 0 giao dịch hợp lệ
--   sẽ bị mất khỏi kết quả.
-- ============================================================================
SELECT
  a.account_id,
  a.opening_balance,
  a.balance AS recorded_balance,
  COALESCE(SUM(
    CASE
      WHEN t.direction = 'credit' THEN t.amount
      WHEN t.direction = 'debit'  THEN -t.amount
      ELSE 0
    END
  ), 0) AS posted_net_vnd,
  a.opening_balance + COALESCE(SUM(
    CASE
      WHEN t.direction = 'credit' THEN t.amount
      WHEN t.direction = 'debit'  THEN -t.amount
      ELSE 0
    END
  ), 0) AS expected_balance,
  a.balance - (a.opening_balance + COALESCE(SUM(
    CASE
      WHEN t.direction = 'credit' THEN t.amount
      WHEN t.direction = 'debit'  THEN -t.amount
      ELSE 0
    END
  ), 0)) AS diff_vnd,
  CASE
    WHEN a.balance = a.opening_balance + COALESCE(SUM(
      CASE
        WHEN t.direction = 'credit' THEN t.amount
        WHEN t.direction = 'debit'  THEN -t.amount
        ELSE 0
      END
    ), 0) THEN 'matched'
    ELSE 'mismatch'
  END AS reconcile_status
FROM accounts_broken a
LEFT JOIN transactions_broken t
  ON t.account_id = a.account_id
 AND t.status = 'posted'
 AND t.direction IN ('credit', 'debit')
GROUP BY a.account_id, a.opening_balance, a.balance
ORDER BY a.account_id;

-- ============================================================================
-- Bài 6. Kết quả mong đợi: 4 dòng
--   branch   | 4 | 1 | 3 | 75.0 | 2000000 | critical
--   atm      | 2 | 1 | 1 | 50.0 |  500000 | warning
--   internet | 2 | 1 | 1 | 50.0 | 1500000 | warning
--   mobile   | 4 | 2 | 2 | 50.0 | 2100000 | warning
-- Giải thích bẫy:
-- - Chia số nguyên rejected_rows / total_rows * 100 sẽ trả về 0 cho cả 4 kênh mà không báo lỗi.
-- - Dùng 100.0 * rejected_rows / NULLIF(total_rows, 0) vừa ép REAL trước khi chia vừa tránh lỗi
--   division by zero trên PostgreSQL nếu xuất hiện kênh total_rows = 0.
-- - Đặt WHEN reject_rate_pct IS NULL THEN 'no_data' ở nhánh đầu trong CASE để NULL không rơi
--   xuống nhánh ELSE 'clean'.
-- ============================================================================
DROP VIEW IF EXISTS v_channel_quality;

CREATE VIEW v_channel_quality AS
WITH prepared AS (
  SELECT
    s.channel,
    s.direction,
    s.amount,
    CASE
      WHEN s.idempotency_key IS NOT NULL
           AND EXISTS (
             SELECT 1
             FROM raw_payments_staging s2
             WHERE s2.idempotency_key = s.idempotency_key
               AND s2.staging_id < s.staging_id
           ) THEN 1
      ELSE 0
    END AS is_duplicate,
    CASE
      WHEN s.account_id IS NOT NULL
           AND EXISTS (SELECT 1 FROM accounts a WHERE a.account_id = s.account_id) THEN 1
      ELSE 0
    END AS account_exists,
    CASE
      WHEN typeof(s.amount) = 'integer' THEN s.amount
      WHEN typeof(s.amount) = 'text'
           AND length(replace(trim(s.amount), ',', '')) > 0
           AND replace(trim(s.amount), ',', '') NOT GLOB '*[^0-9]*'
        THEN CAST(replace(trim(s.amount), ',', '') AS INTEGER)
      ELSE NULL
    END AS clean_amount,
    CASE
      WHEN s.txn_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]' THEN s.txn_date
      WHEN s.txn_date GLOB '[0-9][0-9]/[0-9][0-9]/[0-9][0-9][0-9][0-9]'
        THEN substr(s.txn_date, 7, 4) || '-' || substr(s.txn_date, 4, 2) || '-' || substr(s.txn_date, 1, 2)
      ELSE NULL
    END AS iso_date
  FROM raw_payments_staging s
),
classified AS (
  SELECT
    channel,
    clean_amount,
    CASE
      WHEN is_duplicate = 0
           AND account_exists = 1
           AND direction IN ('credit', 'debit')
           AND amount IS NOT NULL
           AND clean_amount > 0
           AND iso_date IS NOT NULL
           AND date(iso_date) = iso_date
        THEN 1
      ELSE 0
    END AS is_valid
  FROM prepared
),
stats AS (
  SELECT
    channel,
    COUNT(*) AS total_rows,
    SUM(CASE WHEN is_valid = 1 THEN 1 ELSE 0 END) AS valid_rows,
    SUM(CASE WHEN is_valid = 0 THEN 1 ELSE 0 END) AS rejected_rows,
    ROUND(
      100.0 * SUM(CASE WHEN is_valid = 0 THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0),
      1
    ) AS reject_rate_pct,
    SUM(CASE WHEN is_valid = 1 THEN clean_amount ELSE 0 END) AS valid_amount_vnd
  FROM classified
  GROUP BY channel
)
SELECT
  channel,
  total_rows,
  valid_rows,
  rejected_rows,
  reject_rate_pct,
  valid_amount_vnd,
  CASE
    WHEN reject_rate_pct IS NULL THEN 'no_data'
    WHEN reject_rate_pct > 50.0  THEN 'critical'
    WHEN reject_rate_pct > 0.0   THEN 'warning'
    ELSE 'clean'
  END AS quality_tier
FROM stats;

SELECT
  channel,
  total_rows,
  valid_rows,
  rejected_rows,
  reject_rate_pct,
  valid_amount_vnd,
  quality_tier
FROM v_channel_quality
ORDER BY reject_rate_pct DESC, channel ASC;

-- ============================================================================
-- Bài 7. Kết quả mong đợi: 5 dòng
--   201 | active |  5000000 |  4000000 | -1000000 | 0
--   202 | active | 10000000 | 10000000 |        0 | 0
--   203 | active |  3000000 |  4000000 |  1000000 | 0
--   204 | active |  1000000 |  1000000 |        0 | 0
--   205 | closed |  2000000 |  2000000 |        0 | 0
-- Giải thích:
-- - TRF-001 (201 -> 203, 1000000): thành công, ghi đủ 2 chân bút toán (debit 201, credit 203).
-- - TRF-002 (204 -> 203, 1500000): bị chặn do insufficient_funds, không đổi số dư, không ghi chân.
-- - TRF-003 (205 -> 201, 500000): bị chặn do account_not_active, không đổi số dư, không ghi chân.
-- - Tổng balance trước và sau đều là 21000000 VND (bảo toàn tổng tiền).
-- ============================================================================
DROP TABLE IF EXISTS ledger_legs;
DROP TABLE IF EXISTS transfers;

CREATE TABLE transfers (
  transfer_id     TEXT PRIMARY KEY,
  from_account_id INTEGER NOT NULL REFERENCES accounts(account_id),
  to_account_id   INTEGER NOT NULL REFERENCES accounts(account_id),
  amount          INTEGER NOT NULL CHECK (amount > 0),
  status          TEXT NOT NULL CHECK (status IN ('posted', 'rejected')),
  reason          TEXT,
  CHECK (from_account_id <> to_account_id)
) STRICT;

CREATE TABLE ledger_legs (
  leg_id      INTEGER PRIMARY KEY,
  transfer_id TEXT NOT NULL REFERENCES transfers(transfer_id),
  account_id  INTEGER NOT NULL REFERENCES accounts(account_id),
  direction   TEXT NOT NULL CHECK (direction IN ('debit', 'credit')),
  amount      INTEGER NOT NULL CHECK (amount > 0),
  UNIQUE (transfer_id, direction)
) STRICT;

BEGIN IMMEDIATE;

-- TRF-001: 201 -> 203, 1000000 VND
INSERT INTO transfers (transfer_id, from_account_id, to_account_id, amount, status, reason)
SELECT
  'TRF-001',
  201,
  203,
  1000000,
  CASE
    WHEN a_from.status <> 'active' OR a_to.status <> 'active' THEN 'rejected'
    WHEN a_from.balance < 1000000 THEN 'rejected'
    ELSE 'posted'
  END,
  CASE
    WHEN a_from.status <> 'active' OR a_to.status <> 'active' THEN 'account_not_active'
    WHEN a_from.balance < 1000000 THEN 'insufficient_funds'
    ELSE NULL
  END
FROM accounts a_from
JOIN accounts a_to ON a_to.account_id = 203
WHERE a_from.account_id = 201;

UPDATE accounts
SET balance = balance - 1000000
WHERE account_id = 201
  AND EXISTS (SELECT 1 FROM transfers WHERE transfer_id = 'TRF-001' AND status = 'posted');

UPDATE accounts
SET balance = balance + 1000000
WHERE account_id = 203
  AND EXISTS (SELECT 1 FROM transfers WHERE transfer_id = 'TRF-001' AND status = 'posted');

INSERT INTO ledger_legs (transfer_id, account_id, direction, amount)
SELECT transfer_id, from_account_id, 'debit', amount
FROM transfers WHERE transfer_id = 'TRF-001' AND status = 'posted'
UNION ALL
SELECT transfer_id, to_account_id, 'credit', amount
FROM transfers WHERE transfer_id = 'TRF-001' AND status = 'posted';

-- TRF-002: 204 -> 203, 1500000 VND (vượt số dư 1000000 của 204)
INSERT INTO transfers (transfer_id, from_account_id, to_account_id, amount, status, reason)
SELECT
  'TRF-002',
  204,
  203,
  1500000,
  CASE
    WHEN a_from.status <> 'active' OR a_to.status <> 'active' THEN 'rejected'
    WHEN a_from.balance < 1500000 THEN 'rejected'
    ELSE 'posted'
  END,
  CASE
    WHEN a_from.status <> 'active' OR a_to.status <> 'active' THEN 'account_not_active'
    WHEN a_from.balance < 1500000 THEN 'insufficient_funds'
    ELSE NULL
  END
FROM accounts a_from
JOIN accounts a_to ON a_to.account_id = 203
WHERE a_from.account_id = 204;

UPDATE accounts
SET balance = balance - 1500000
WHERE account_id = 204
  AND EXISTS (SELECT 1 FROM transfers WHERE transfer_id = 'TRF-002' AND status = 'posted');

UPDATE accounts
SET balance = balance + 1500000
WHERE account_id = 203
  AND EXISTS (SELECT 1 FROM transfers WHERE transfer_id = 'TRF-002' AND status = 'posted');

INSERT INTO ledger_legs (transfer_id, account_id, direction, amount)
SELECT transfer_id, from_account_id, 'debit', amount
FROM transfers WHERE transfer_id = 'TRF-002' AND status = 'posted'
UNION ALL
SELECT transfer_id, to_account_id, 'credit', amount
FROM transfers WHERE transfer_id = 'TRF-002' AND status = 'posted';

-- TRF-003: 205 -> 201, 500000 VND (205 đang 'closed')
INSERT INTO transfers (transfer_id, from_account_id, to_account_id, amount, status, reason)
SELECT
  'TRF-003',
  205,
  201,
  500000,
  CASE
    WHEN a_from.status <> 'active' OR a_to.status <> 'active' THEN 'rejected'
    WHEN a_from.balance < 500000 THEN 'rejected'
    ELSE 'posted'
  END,
  CASE
    WHEN a_from.status <> 'active' OR a_to.status <> 'active' THEN 'account_not_active'
    WHEN a_from.balance < 500000 THEN 'insufficient_funds'
    ELSE NULL
  END
FROM accounts a_from
JOIN accounts a_to ON a_to.account_id = 201
WHERE a_from.account_id = 205;

UPDATE accounts
SET balance = balance - 500000
WHERE account_id = 205
  AND EXISTS (SELECT 1 FROM transfers WHERE transfer_id = 'TRF-003' AND status = 'posted');

UPDATE accounts
SET balance = balance + 500000
WHERE account_id = 201
  AND EXISTS (SELECT 1 FROM transfers WHERE transfer_id = 'TRF-003' AND status = 'posted');

INSERT INTO ledger_legs (transfer_id, account_id, direction, amount)
SELECT transfer_id, from_account_id, 'debit', amount
FROM transfers WHERE transfer_id = 'TRF-003' AND status = 'posted'
UNION ALL
SELECT transfer_id, to_account_id, 'credit', amount
FROM transfers WHERE transfer_id = 'TRF-003' AND status = 'posted';

COMMIT;

SELECT
  a.account_id,
  a.status,
  a.opening_balance,
  a.balance,
  COALESCE(SUM(
    CASE
      WHEN l.direction = 'credit' THEN l.amount
      WHEN l.direction = 'debit'  THEN -l.amount
      ELSE 0
    END
  ), 0) AS posted_transfer_net,
  a.balance - (a.opening_balance + COALESCE(SUM(
    CASE
      WHEN l.direction = 'credit' THEN l.amount
      WHEN l.direction = 'debit'  THEN -l.amount
      ELSE 0
    END
  ), 0)) AS diff_vnd
FROM accounts a
LEFT JOIN ledger_legs l ON l.account_id = a.account_id
GROUP BY a.account_id, a.status, a.opening_balance, a.balance
ORDER BY a.account_id;

-- ============================================================================
-- Bài 8. Kết quả mong đợi: 1 dòng
--   ok | 0 | 1 | 0 | 0 | 1 | 1 | 1
-- Giải thích:
-- - accounts_balance_delta = 0 cả khi chạy đơn lẻ lẫn sau Bài 7 vì chuyển tiền nội bộ bảo toàn
--   tổng tiền (21000000 VND).
-- - pragma_integrity_check() kiểm tra cấu trúc B-tree/index và các ràng buộc UNIQUE, CHECK, NOT NULL, KHÔNG kiểm tra khóa ngoại;
--   luôn phải kiểm tra thêm pragma_foreign_key_check() và pragma_foreign_keys().
-- ============================================================================
PRAGMA foreign_keys = ON;

SELECT
  (SELECT integrity_check FROM pragma_integrity_check() LIMIT 1) AS integrity_status,
  (SELECT COUNT(*) FROM pragma_foreign_key_check()) AS fk_violations,
  (SELECT foreign_keys FROM pragma_foreign_keys()) AS fk_enabled,
  (SELECT COUNT(*) FROM accounts WHERE balance < 0) AS negative_balance_accounts,
  (SELECT SUM(balance) - SUM(opening_balance) FROM accounts) AS accounts_balance_delta,
  (SELECT COUNT(*)
     FROM transactions_broken t
     LEFT JOIN accounts_broken a ON a.account_id = t.account_id
     WHERE a.account_id IS NULL) AS broken_orphan_txns,
  (SELECT COUNT(*)
     FROM (
       SELECT idempotency_key
       FROM transactions_broken
       WHERE idempotency_key IS NOT NULL
       GROUP BY idempotency_key
       HAVING COUNT(*) > 1
     )) AS broken_duplicate_keys,
  (SELECT COUNT(*)
     FROM transactions_broken
     WHERE direction NOT IN ('credit', 'debit')) AS broken_invalid_directions;
