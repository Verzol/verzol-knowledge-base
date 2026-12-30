-- Lab 03: Lời giải chi tiết. Mỗi bài chạy trên một database mới đã nạp exercise.sql.
-- Mỗi bài là một script; câu SELECT cuối cùng là kết quả được chấm.

-- ============================================================================
-- Bài 1. Kết quả mong đợi: 1 dòng
--   8 | 8 | 8 | 6 | 5
-- Giải thích:
-- - customer_id và national_id đều có 8 giá trị khác nhau trên 8 dòng, không NULL:
--   cả hai là candidate key. customer_id (surrogate) được chọn làm PK, national_id
--   (natural) được giữ bằng UNIQUE.
-- - email không phải candidate key: 2 dòng NULL (202, 205) và 6 email chỉ có 5 giá
--   trị khác nhau, vì 204 và 206 dùng chung 'family.pham@example.com'.
-- - Bẫy: COUNT(*) đếm mọi dòng, còn COUNT(email) và COUNT(DISTINCT email) bỏ qua
--   NULL. Nhìn mỗi distinct_email = 5 mà không so với total_rows = 8 thì dễ bỏ sót
--   NULL.
-- ============================================================================
SELECT COUNT(*)                    AS total_rows,
       COUNT(DISTINCT customer_id) AS distinct_customer_id,
       COUNT(DISTINCT national_id) AS distinct_national_id,
       COUNT(email)                AS email_filled,
       COUNT(DISTINCT email)       AS distinct_email
FROM customers;

-- ============================================================================
-- Bài 2. Kết quả mong đợi: 2 dòng
--   accounts | 1010 | customers | 199
--   transactions | 9001 | accounts | 999
-- Giải thích:
-- - Thứ tự dòng: theo đúng thứ tự trên (ORDER BY child_table, child_key).
-- - Connection mới có foreign_keys = 0, nên INSERT giao dịch 9001 trỏ tới tài khoản
--   999 chạy thành công, không có lỗi hay cảnh báo nào.
-- - Tài khoản 1010 là orphan có sẵn: khách 199 không có trong customers (dữ liệu cũ
--   nạp khi foreign key OFF). Giao dịch 11 của 1010 KHÔNG vi phạm, vì tài khoản
--   1010 có tồn tại.
-- - PRAGMA foreign_key_check; báo đúng 2 vi phạm này (cột table, rowid, parent,
--   fkid). rowid ở đây chính là account_id / txn_id vì cả hai là INTEGER PRIMARY KEY.
-- Giải thích bẫy:
-- - Nếu bỏ điều kiện "child key IS NOT NULL", anti-join accounts -> branches báo thêm
--   dòng accounts | 1008 | branches | NULL (3 dòng). Tài khoản 1008 mở online,
--   branch_id NULL là hợp lệ: foreign key NULL không cần dòng cha.
-- - Nếu dùng INNER JOIN thay vì LEFT JOIN ... IS NULL, kết quả ra 0 dòng: inner join
--   chỉ giữ những dòng ĐÃ khớp cha.
-- ============================================================================
INSERT INTO transactions (txn_id, account_id, txn_ts, txn_type, amount, channel, status)
VALUES (9001, 999, '2026-11-01 10:00:00', 'deposit', 2000000, 'atm', 'posted');

SELECT 'accounts'  AS child_table,
       a.account_id AS child_key,
       'customers' AS parent_table,
       a.customer_id AS missing_key
FROM accounts AS a
LEFT JOIN customers AS c ON c.customer_id = a.customer_id
WHERE a.customer_id IS NOT NULL
  AND c.customer_id IS NULL
UNION ALL
SELECT 'accounts', a.account_id, 'branches', a.branch_id
FROM accounts AS a
LEFT JOIN branches AS b ON b.branch_id = a.branch_id
WHERE a.branch_id IS NOT NULL
  AND b.branch_id IS NULL
UNION ALL
SELECT 'transactions', t.txn_id, 'accounts', t.account_id
FROM transactions AS t
LEFT JOIN accounts AS a ON a.account_id = t.account_id
WHERE t.account_id IS NOT NULL
  AND a.account_id IS NULL
UNION ALL
SELECT 'account_alerts', al.alert_id, 'accounts', al.account_id
FROM account_alerts AS al
LEFT JOIN accounts AS a ON a.account_id = al.account_id
WHERE al.account_id IS NOT NULL
  AND a.account_id IS NULL
ORDER BY child_table, child_key;

-- ============================================================================
-- Bài 3. Kết quả mong đợi: 2 dòng
--   9101 | 1003
--   9103 | 1006
-- Thứ tự dòng: theo đúng thứ tự trên (ORDER BY txn_id).
-- Script nháp nạp cả 4 dòng (9101, 9102, 9103, 9104) vì hai lỗi:
-- 1) PRAGMA foreign_keys = ON nằm SAU BEGIN: trong transaction, lệnh này là no-op
--    và không báo lỗi, nên foreign key vẫn OFF và 9102 (tài khoản 1777) lọt vào.
-- 2) Dù foreign key có bật, dòng 9104 (account_id NULL) vẫn hợp lệ với foreign key,
--    vì child key NULL không cần dòng cha; cột lại không có NOT NULL.
-- Giải thích bẫy:
-- - Chỉ chuyển PRAGMA lên trước BEGIN mà giữ nguyên INSERT ... SELECT *: câu INSERT
--   báo "FOREIGN KEY constraint failed" ở dòng 9102 và toàn bộ câu lệnh bị huỷ,
--   không dòng nào vào bảng.
-- - Đổi thành INSERT OR IGNORE cũng vẫn báo đúng lỗi đó: với foreign key, IGNORE
--   hoạt động như ABORT.
-- - Lọc bằng WHERE EXISTS loại được cả dòng sai tài khoản lẫn dòng NULL (vì
--   NULL = x là UNKNOWN, nên EXISTS ra FALSE). Foreign key ON vẫn nên bật, để làm
--   lớp bảo vệ thứ hai.
-- ============================================================================
PRAGMA foreign_keys = ON;

BEGIN;
INSERT INTO transactions (txn_id, account_id, txn_ts, txn_type, amount, channel, status)
SELECT s.txn_id, s.account_id, s.txn_ts, s.txn_type, s.amount, s.channel, s.status
FROM txn_staging AS s
WHERE EXISTS (
        SELECT 1
        FROM accounts AS a
        WHERE a.account_id = s.account_id
      );
COMMIT;

SELECT t.txn_id,
       t.account_id
FROM transactions AS t
WHERE t.txn_id IN (SELECT txn_id FROM txn_staging)
ORDER BY t.txn_id;

-- ============================================================================
-- Bài 4. Kết quả mong đợi: 1 dòng
--   9 | 5 | 0 | 3
-- Giải thích:
-- - DELETE tài khoản 1009: account_alerts khai báo ON DELETE CASCADE, nên alert 5 và 6
--   bị xoá theo. 7 - 2 = 5 alert còn lại, 0 orphan. transactions dùng NO ACTION
--   nhưng 1009 không có giao dịch nào, nên không có lỗi.
-- - DELETE chi nhánh 5: accounts.branch_id khai báo ON DELETE SET NULL, nên 1005 và
--   1007 nhận branch_id NULL. Cộng với 1008 vốn đã NULL là 3.
-- Giải thích bẫy:
-- - Quên PRAGMA foreign_keys = ON (hoặc đặt nó sau BEGIN): hai câu DELETE vẫn chạy,
--   nhưng không action nào được thực thi. Kết quả 9 | 7 | 2 | 1: alert 5 và 6 thành
--   orphan, còn 1005 và 1007 vẫn trỏ tới branch_id 5 không tồn tại.
-- - Nếu thử xoá một tài khoản có giao dịch (ví dụ 1001) khi foreign key ON, câu
--   DELETE báo "FOREIGN KEY constraint failed" (NO ACTION ở transactions), và cả các
--   alert lẽ ra bị CASCADE cũng được giữ lại, vì toàn bộ câu lệnh bị huỷ.
-- ============================================================================
PRAGMA foreign_keys = ON;

DELETE FROM accounts WHERE account_id = 1009;
DELETE FROM branches WHERE branch_id = 5;

SELECT (SELECT COUNT(*) FROM accounts)                         AS accounts_left,
       (SELECT COUNT(*) FROM account_alerts)                   AS alerts_left,
       (SELECT COUNT(*)
          FROM account_alerts AS al
         WHERE NOT EXISTS (SELECT 1
                             FROM accounts AS a
                            WHERE a.account_id = al.account_id)) AS orphan_alerts,
       (SELECT COUNT(*) FROM accounts WHERE branch_id IS NULL) AS accounts_without_branch;

-- ============================================================================
-- Bài 5. Kết quả mong đợi: 2 dòng
--   202 | 2
--   205 | 2
-- Giải thích:
-- - Thứ tự dòng: theo đúng thứ tự trên (ORDER BY customer_id).
-- - 202: update anomaly kinh điển. Tên được sửa thành 'Tran Thi Bich' trên tài khoản
--   3004 nhưng tài khoản 3003 vẫn là 'Tran Thi Binh'.
-- - 205: email được bổ sung khi mở tài khoản 3010 nhưng không được cập nhật vào 3009
--   (vẫn NULL). SELECT DISTINCT coi NULL và 'em.vo@example.com' là khác nhau, nên khách
--   205 cũng ra 2 dòng và cũng làm INSERT vào customers_3nf báo lỗi PK.
-- Giải thích bẫy:
-- - HAVING COUNT(DISTINCT customer_name) > 1 chỉ tìm ra 202 (1 dòng).
-- - Thêm OR COUNT(DISTINCT customer_email) > 1 vẫn chỉ ra 202: COUNT(DISTINCT) bỏ
--   qua NULL, nên khách 205 có distinct email = 1, còn 202 có 0.
-- - Đếm số tổ hợp sau SELECT DISTINCT (hoặc GROUP BY customer_id, customer_name,
--   customer_email) dùng đúng quy tắc so sánh mà câu INSERT lỗi đã dùng, nên không
--   bỏ sót khách nào.
-- ============================================================================
SELECT v.customer_id,
       COUNT(*) AS version_count
FROM (
  SELECT DISTINCT customer_id, customer_name, customer_email
  FROM accounts_wide
) AS v
GROUP BY v.customer_id
HAVING COUNT(*) > 1
ORDER BY v.customer_id;

-- ============================================================================
-- Bài 6. Kết quả mong đợi: 10 dòng
--   3001 | Nguyen Van An | an.nguyen@example.com | HN01 | 12 Ly Thai To, Hoan Kiem | 15000000
--   3002 | Nguyen Van An | an.nguyen@example.com | HN01 | 12 Ly Thai To, Hoan Kiem | 120000000
--   3003 | Tran Thi Bich | NULL | HN02 | 88 Xuan Thuy, Cau Giay | 4500000
--   3004 | Tran Thi Bich | NULL | HN02 | 88 Xuan Thuy, Cau Giay | 30000000
--   3005 | Le Hoang Cuong | cuong.le@example.com | DN01 | 45 Bach Dang, Hai Chau | 8200000
--   3006 | Le Hoang Cuong | cuong.le@example.com | DN01 | 45 Bach Dang, Hai Chau | 300000000
--   3007 | Le Hoang Cuong | cuong.le@example.com | HCM01 | 210 Nguyen Hue, Quan 1 | 50000000
--   3008 | Pham Minh Duc | duc.pham@example.com | HCM01 | 210 Nguyen Hue, Quan 1 | 2300000
--   3009 | Vo Thi Em | em.vo@example.com | HCM01 | 210 Nguyen Hue, Quan 1 | 900000
--   3010 | Vo Thi Em | em.vo@example.com | HCM01 | 210 Nguyen Hue, Quan 1 | 25000000
-- Thứ tự dòng: theo đúng thứ tự trên (ORDER BY account_id).
-- Kiểm tra đối soát: customers_3nf 5 dòng, branches_3nf 4 dòng, accounts_3nf 10 dòng.
-- JOIN lại ra 10 dòng = số dòng của accounts_wide, nên không mất và không nhân dòng.
-- Giải thích bẫy:
-- - Bỏ qua hai câu UPDATE: INSERT vào customers_3nf báo "UNIQUE constraint failed:
--   customers_3nf.customer_id" (lỗi của Bài 5).
-- - Nạp accounts_3nf trước customers_3nf / branches_3nf khi foreign key ON: báo
--   "FOREIGN KEY constraint failed". Bảng cha phải có dữ liệu trước.
-- - Đặt PRAGMA foreign_keys = ON sau một câu UPDATE trong cùng một transaction ngầm
--   (ví dụ Python ở chế độ mặc định) thì PRAGMA là no-op. Vì vậy PRAGMA được đặt
--   làm câu đầu tiên.
-- - Sau khi tách, đổi tên khách chỉ cần UPDATE đúng 1 dòng trong customers_3nf: update
--   anomaly của Bài 5 không còn chỗ để xảy ra.
-- ============================================================================
PRAGMA foreign_keys = ON;

UPDATE accounts_wide SET customer_name  = 'Tran Thi Bich'     WHERE customer_id = 202;
UPDATE accounts_wide SET customer_email = 'em.vo@example.com' WHERE customer_id = 205;

CREATE TABLE customers_3nf (
  customer_id INTEGER PRIMARY KEY,
  full_name   TEXT NOT NULL,
  email       TEXT
);
CREATE TABLE branches_3nf (
  branch_code TEXT PRIMARY KEY,
  city        TEXT NOT NULL,
  address     TEXT NOT NULL
);
CREATE TABLE accounts_3nf (
  account_id  INTEGER PRIMARY KEY,
  customer_id INTEGER NOT NULL REFERENCES customers_3nf (customer_id),
  branch_code TEXT    NOT NULL REFERENCES branches_3nf (branch_code),
  product     TEXT    NOT NULL,
  balance     INTEGER NOT NULL,
  opened_on   TEXT    NOT NULL
);

INSERT INTO customers_3nf (customer_id, full_name, email)
SELECT DISTINCT customer_id, customer_name, customer_email
FROM accounts_wide;

INSERT INTO branches_3nf (branch_code, city, address)
SELECT DISTINCT branch_code, branch_city, branch_address
FROM accounts_wide;

INSERT INTO accounts_3nf (account_id, customer_id, branch_code, product, balance, opened_on)
SELECT account_id, customer_id, branch_code, product, balance, opened_on
FROM accounts_wide;

SELECT a.account_id,
       c.full_name   AS customer_name,
       c.email       AS customer_email,
       b.branch_code,
       b.address     AS branch_address,
       a.balance
FROM accounts_3nf AS a
JOIN customers_3nf AS c ON c.customer_id = a.customer_id
JOIN branches_3nf  AS b ON b.branch_code = a.branch_code
ORDER BY a.account_id;
