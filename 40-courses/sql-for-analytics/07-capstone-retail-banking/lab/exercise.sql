-- Lab 07 (Capstone): Phân tích ngân hàng bán lẻ
--
-- Bối cảnh: Bạn vừa vào nhóm phân tích dữ liệu của một ngân hàng bán lẻ có 6 chi nhánh.
-- Ban điều hành cần một bộ số liệu đáng tin cho kỳ chốt ngày 2026-09-30: chất lượng dữ
-- liệu, đối soát số dư với hệ thống core banking, KPI huy động theo chi nhánh, hành vi
-- và giữ chân khách hàng, nợ quá hạn của danh mục cho vay, giao dịch bất thường, và một
-- bảng tổng hợp cho ban điều hành. Dữ liệu thô có lỗi thật: giao dịch bị nạp trùng, hồ sơ
-- khách hàng trùng, phân khúc ghi không thống nhất, số dư core lệch với sổ giao dịch.
-- Mọi số liệu tính đến hết ngày 2026-09-30 (ngày chốt). Có 7 bảng; bấm từng bảng để xem
-- cột và dữ liệu. Dữ liệu được sinh tự động theo quy tắc cố định, hoàn toàn giả lập.
--
-- Chạy trên SQLite 3.25 trở lên vì cần window function: web lab, hoặc sqlite3 capstone.db < exercise.sql.
-- Phần sinh dữ liệu dùng hàm ngày của SQLite, nên file này không chạy nguyên vẹn trên
-- PostgreSQL; các câu trả lời của bạn thì nên viết theo SQL chuẩn khi có thể.
-- Làm lần lượt 16 bài theo 6 phần A đến F. Mỗi bài là một câu lệnh SELECT (được dùng WITH).

DROP TABLE IF EXISTS core_balances;
DROP TABLE IF EXISTS loan_installments;
DROP TABLE IF EXISTS loans;
DROP TABLE IF EXISTS transactions;
DROP TABLE IF EXISTS accounts;
DROP TABLE IF EXISTS customers;
DROP TABLE IF EXISTS branches;

-- Bảng branches: mỗi dòng là một chi nhánh.
CREATE TABLE branches (
  branch_id   INTEGER PRIMARY KEY,   -- mã chi nhánh, 1 đến 6
  branch_code VARCHAR(10) NOT NULL,  -- mã viết tắt, ví dụ 'HN-TT'
  branch_name VARCHAR(60) NOT NULL,  -- tên chi nhánh
  region      VARCHAR(10) NOT NULL   -- miền: 'North', 'Central' hoặc 'South'
);

-- Bảng customers: mỗi dòng là một hồ sơ khách hàng. Một người có thể bị tạo trùng hồ sơ (cùng cif_hash).
CREATE TABLE customers (
  customer_id    INTEGER PRIMARY KEY,  -- mã hồ sơ khách hàng
  cif_hash       VARCHAR(12) NOT NULL, -- mã định danh khách hàng đã băm; hai hồ sơ cùng cif_hash là cùng một người
  birth_year     INTEGER NOT NULL,     -- năm sinh
  segment        VARCHAR(20),          -- phân khúc: 'mass', 'affluent', 'sme'; dữ liệu thô có thể sai hoa thường, thừa khoảng trắng hoặc NULL
  home_branch_id INTEGER NOT NULL REFERENCES branches (branch_id), -- chi nhánh quản lý khách hàng
  joined_on      DATE NOT NULL         -- ngày mở hồ sơ
);

-- Bảng accounts: mỗi dòng là một tài khoản tiền gửi của một khách hàng.
CREATE TABLE accounts (
  account_id  INTEGER PRIMARY KEY,   -- mã tài khoản
  customer_id INTEGER NOT NULL REFERENCES customers (customer_id), -- chủ tài khoản
  product     VARCHAR(20) NOT NULL,  -- loại: 'current' (thanh toán), 'savings' (tiết kiệm không kỳ hạn), 'term_deposit' (tiền gửi có kỳ hạn)
  currency    CHAR(3) NOT NULL,      -- loại tiền: 'VND' hoặc 'USD'
  opened_on   DATE NOT NULL,         -- ngày mở tài khoản
  closed_on   DATE                   -- ngày đóng tài khoản; NULL nếu còn mở
);

-- Bảng transactions: mỗi dòng là một bản ghi giao dịch nạp vào kho dữ liệu. Một giao dịch (txn_ref) có thể bị nạp nhiều lần.
CREATE TABLE transactions (
  txn_id      INTEGER PRIMARY KEY,   -- mã bản ghi trong kho dữ liệu (không phải mã giao dịch)
  txn_ref     VARCHAR(12) NOT NULL,  -- mã giao dịch gốc từ core banking; bản ghi cùng txn_ref là cùng một giao dịch
  account_id  INTEGER NOT NULL REFERENCES accounts (account_id), -- tài khoản phát sinh
  txn_ts      TIMESTAMP NOT NULL,    -- thời điểm giao dịch, dạng 'YYYY-MM-DD HH:MM:SS'
  txn_type    VARCHAR(20) NOT NULL,  -- tiền vào: 'deposit', 'transfer_in', 'interest'; tiền ra: 'withdrawal', 'transfer_out', 'fee'
  amount      NUMERIC(18, 2) NOT NULL, -- số tiền, luôn dương, theo currency của tài khoản
  channel     VARCHAR(20),           -- kênh: 'mobile', 'atm', 'counter', 'internet'; NULL với giao dịch hệ thống ('fee', 'interest')
  status      VARCHAR(10) NOT NULL,  -- 'posted' (đã hạch toán) hoặc 'reversed' (đã huỷ, không tính)
  ingested_at TIMESTAMP NOT NULL     -- thời điểm bản ghi được nạp vào kho; bản nạp sau cùng của một txn_ref là bản đúng
);

-- Bảng core_balances: số dư cuối ngày chốt do hệ thống core banking xuất ra, mỗi dòng một tài khoản.
CREATE TABLE core_balances (
  account_id   INTEGER NOT NULL,       -- mã tài khoản theo core banking
  as_of_date   DATE NOT NULL,          -- ngày chốt số dư, luôn là '2026-09-30'
  core_balance NUMERIC(18, 2) NOT NULL -- số dư theo core banking, theo currency của tài khoản
);

-- Bảng loans: mỗi dòng là một khoản vay đã giải ngân.
CREATE TABLE loans (
  loan_id      INTEGER PRIMARY KEY,  -- mã khoản vay
  customer_id  INTEGER NOT NULL REFERENCES customers (customer_id), -- người vay
  product      VARCHAR(20) NOT NULL, -- loại vay: 'personal' (tiêu dùng), 'auto' (mua xe), 'mortgage' (mua nhà)
  principal    INTEGER NOT NULL,     -- số tiền gốc giải ngân (VND)
  term_months  INTEGER NOT NULL,     -- kỳ hạn vay (tháng); mỗi tháng một kỳ trả nợ
  disbursed_on DATE NOT NULL         -- ngày giải ngân
);

-- Bảng loan_installments: mỗi dòng là một kỳ trả nợ gốc đã đến hạn (đến hạn trước hoặc đúng ngày chốt).
CREATE TABLE loan_installments (
  loan_id        INTEGER NOT NULL REFERENCES loans (loan_id), -- khoản vay
  installment_no INTEGER NOT NULL,   -- kỳ thứ mấy, bắt đầu từ 1
  due_date       DATE NOT NULL,      -- ngày đến hạn trả
  due_amount     INTEGER NOT NULL,   -- số tiền gốc phải trả kỳ này (VND); lab bỏ qua tiền lãi
  paid_on        DATE,               -- ngày khách trả; NULL nếu đến ngày chốt vẫn chưa trả
  paid_amount    INTEGER,            -- số tiền đã trả; NULL nếu chưa trả
  PRIMARY KEY (loan_id, installment_no)
);

-- ---------------------------------------------------------------------------
-- Sinh dữ liệu (không cần đọc phần này để làm bài). Các bảng tạm _seq, _profile,
-- _acc chỉ dùng để sinh dữ liệu và bị xoá ở cuối.
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS _seq;
DROP TABLE IF EXISTS _profile;
DROP TABLE IF EXISTS _acc;
CREATE TABLE _seq (n INTEGER PRIMARY KEY);
WITH RECURSIVE s(n) AS (SELECT 1 UNION ALL SELECT n + 1 FROM s WHERE n < 9000)
INSERT INTO _seq (n) SELECT n FROM s;

INSERT INTO branches (branch_id, branch_code, branch_name, region) VALUES
  (1, 'HN-TT',  'Ha Noi - Trung tam',      'North'),
  (2, 'HN-TX',  'Ha Noi - Tay',            'North'),
  (3, 'HP',     'Hai Phong',               'North'),
  (4, 'DN',     'Da Nang',                 'Central'),
  (5, 'HCM-TT', 'Ho Chi Minh - Trung tam', 'South'),
  (6, 'CT',     'Can Tho',                 'South');

INSERT INTO customers (customer_id, cif_hash, birth_year, segment, home_branch_id, joined_on)
SELECT n,
       'CIF' || printf('%06d', 100000 + n * 37),
       1960 + ((((((n) * 48271 + 104736) % 2147483647) * (((n) * 48271 + 104736) % 2147483647)) % 2147483647 + 1) * 16807 % 2147483647) % 43,
       CASE WHEN ((((((n) * 48271 + 209465) % 2147483647) * (((n) * 48271 + 209465) % 2147483647)) % 2147483647 + 2) * 16807 % 2147483647) % 100 < 70 THEN 'mass'
            WHEN ((((((n) * 48271 + 209465) % 2147483647) * (((n) * 48271 + 209465) % 2147483647)) % 2147483647 + 2) * 16807 % 2147483647) % 100 < 90 THEN 'affluent'
            ELSE 'sme' END,
       CASE WHEN ((((((n) * 48271 + 314194) % 2147483647) * (((n) * 48271 + 314194) % 2147483647)) % 2147483647 + 3) * 16807 % 2147483647) % 100 < 24 THEN 1
            WHEN ((((((n) * 48271 + 314194) % 2147483647) * (((n) * 48271 + 314194) % 2147483647)) % 2147483647 + 3) * 16807 % 2147483647) % 100 < 40 THEN 2
            WHEN ((((((n) * 48271 + 314194) % 2147483647) * (((n) * 48271 + 314194) % 2147483647)) % 2147483647 + 3) * 16807 % 2147483647) % 100 < 50 THEN 3
            WHEN ((((((n) * 48271 + 314194) % 2147483647) * (((n) * 48271 + 314194) % 2147483647)) % 2147483647 + 3) * 16807 % 2147483647) % 100 < 62 THEN 4
            WHEN ((((((n) * 48271 + 314194) % 2147483647) * (((n) * 48271 + 314194) % 2147483647)) % 2147483647 + 3) * 16807 % 2147483647) % 100 < 90 THEN 5
            ELSE 6 END,
       date('2024-01-01', '+' || (((((((n) * 48271 + 418923) % 2147483647) * (((n) * 48271 + 418923) % 2147483647)) % 2147483647 + 4) * 16807 % 2147483647) % 900) || ' days')
FROM _seq WHERE n <= 480;

-- Hồ sơ riêng của mỗi khách: đến ngày nào thì ngừng giao dịch, và nhóm rủi ro khi vay.
CREATE TABLE _profile AS
SELECT customer_id,
       date(joined_on, '+' || (45 + ((((((customer_id) * 48271 + 523652) % 2147483647) * (((customer_id) * 48271 + 523652) % 2147483647)) % 2147483647 + 5) * 16807 % 2147483647) % 840) || ' days') AS active_until,
       ((((((customer_id) * 48271 + 3246606) % 2147483647) * (((customer_id) * 48271 + 3246606) % 2147483647)) % 2147483647 + 31) * 16807 % 2147483647) % 100 AS risk_roll
FROM customers;

-- Tài khoản thanh toán: mọi khách hàng; tiết kiệm: khoảng 55%; có kỳ hạn: khoảng 20%.
INSERT INTO accounts (account_id, customer_id, product, currency, opened_on, closed_on)
SELECT 100000 + customer_id, customer_id, 'current', 'VND', joined_on, NULL FROM customers
UNION ALL
SELECT 200000 + customer_id, customer_id, 'savings',
       CASE WHEN ((((((customer_id) * 48271 + 837839) % 2147483647) * (((customer_id) * 48271 + 837839) % 2147483647)) % 2147483647 + 8) * 16807 % 2147483647) % 100 < 6 THEN 'USD' ELSE 'VND' END,
       date(joined_on, '+' || (((((((customer_id) * 48271 + 733110) % 2147483647) * (((customer_id) * 48271 + 733110) % 2147483647)) % 2147483647 + 7) * 16807 % 2147483647) % 120) || ' days'), NULL
FROM customers WHERE ((((((customer_id) * 48271 + 628381) % 2147483647) * (((customer_id) * 48271 + 628381) % 2147483647)) % 2147483647 + 6) * 16807 % 2147483647) % 100 < 55
  AND date(joined_on, '+' || (((((((customer_id) * 48271 + 733110) % 2147483647) * (((customer_id) * 48271 + 733110) % 2147483647)) % 2147483647 + 7) * 16807 % 2147483647) % 120) || ' days') <= '2026-09-30'
UNION ALL
SELECT 300000 + customer_id, customer_id, 'term_deposit', 'VND',
       date(joined_on, '+' || (30 + ((((((customer_id) * 48271 + 942568) % 2147483647) * (((customer_id) * 48271 + 942568) % 2147483647)) % 2147483647 + 9) * 16807 % 2147483647) % 270) || ' days'), NULL
FROM customers WHERE ((((((customer_id) * 48271 + 1047297) % 2147483647) * (((customer_id) * 48271 + 1047297) % 2147483647)) % 2147483647 + 10) * 16807 % 2147483647) % 100 < 20
  AND date(joined_on, '+' || (30 + ((((((customer_id) * 48271 + 942568) % 2147483647) * (((customer_id) * 48271 + 942568) % 2147483647)) % 2147483647 + 9) * 16807 % 2147483647) % 270) || ' days') <= '2026-09-30';

-- Khách đã rời đi trước 2026-06-30: khoảng 40% trong số đó đóng hết tài khoản.
UPDATE accounts
SET closed_on = (SELECT p.active_until FROM _profile p WHERE p.customer_id = accounts.customer_id)
WHERE customer_id IN (
  SELECT customer_id FROM _profile
  WHERE active_until < '2026-06-30' AND ((((((customer_id) * 48271 + 1152026) % 2147483647) * (((customer_id) * 48271 + 1152026) % 2147483647)) % 2147483647 + 11) * 16807 % 2147483647) % 100 < 40
) AND opened_on < (SELECT p.active_until FROM _profile p WHERE p.customer_id = accounts.customer_id);

CREATE TABLE _acc AS
SELECT row_number() OVER (ORDER BY a.account_id) AS rn,
       a.account_id, a.product, a.currency, a.opened_on,
       CAST(julianday(MIN(p.active_until, COALESCE(a.closed_on, '2026-09-30'), '2026-09-30'))
            - julianday(a.opened_on) AS INTEGER) AS window_days
FROM accounts a
JOIN _profile p ON p.customer_id = a.customer_id
WHERE a.product IN ('current', 'savings')
  AND julianday(MIN(p.active_until, COALESCE(a.closed_on, '2026-09-30'), '2026-09-30')) - julianday(a.opened_on) >= 1;

INSERT INTO transactions (txn_id, txn_ref, account_id, txn_ts, txn_type, amount, channel, status, ingested_at)
SELECT t.n, 'TX' || printf('%07d', t.n), t.account_id, t.txn_ts, t.txn_type,
       CASE WHEN t.currency = 'USD' THEN
              CASE t.txn_type WHEN 'fee' THEN 1.00 WHEN 'interest' THEN (((((((t.n) * 48271 + 4293896) % 2147483647) * (((t.n) * 48271 + 4293896) % 2147483647)) % 2147483647 + 41) * 16807 % 2147483647) % 30 + 1) * 0.50
                   ELSE (((((((t.n) * 48271 + 4293896) % 2147483647) * (((t.n) * 48271 + 4293896) % 2147483647)) % 2147483647 + 41) * 16807 % 2147483647) % 40 + 1) * 25.00 END
            ELSE
              CASE t.txn_type
                WHEN 'deposit'      THEN (((((((t.n) * 48271 + 4293896) % 2147483647) * (((t.n) * 48271 + 4293896) % 2147483647)) % 2147483647 + 41) * 16807 % 2147483647) % 96 + 5) * 500000
                WHEN 'transfer_in'  THEN (((((((t.n) * 48271 + 4293896) % 2147483647) * (((t.n) * 48271 + 4293896) % 2147483647)) % 2147483647 + 41) * 16807 % 2147483647) % 60 + 1) * 250000
                WHEN 'withdrawal'   THEN (((((((t.n) * 48271 + 4293896) % 2147483647) * (((t.n) * 48271 + 4293896) % 2147483647)) % 2147483647 + 41) * 16807 % 2147483647) % 40 + 1) * 100000
                WHEN 'transfer_out' THEN (((((((t.n) * 48271 + 4293896) % 2147483647) * (((t.n) * 48271 + 4293896) % 2147483647)) % 2147483647 + 41) * 16807 % 2147483647) % 50 + 1) * 200000
                WHEN 'fee'          THEN CASE WHEN ((((((t.n) * 48271 + 4398625) % 2147483647) * (((t.n) * 48271 + 4398625) % 2147483647)) % 2147483647 + 42) * 16807 % 2147483647) % 2 = 0 THEN 11000 ELSE 22000 END
                ELSE (((((((t.n) * 48271 + 4293896) % 2147483647) * (((t.n) * 48271 + 4293896) % 2147483647)) % 2147483647 + 41) * 16807 % 2147483647) % 50 + 1) * 10000
              END
       END,
       CASE WHEN t.txn_type IN ('fee', 'interest') THEN NULL
            WHEN ((((((t.n) * 48271 + 4503354) % 2147483647) * (((t.n) * 48271 + 4503354) % 2147483647)) % 2147483647 + 43) * 16807 % 2147483647) % 100 < 55 THEN 'mobile'
            WHEN ((((((t.n) * 48271 + 4503354) % 2147483647) * (((t.n) * 48271 + 4503354) % 2147483647)) % 2147483647 + 43) * 16807 % 2147483647) % 100 < 72 THEN 'atm'
            WHEN ((((((t.n) * 48271 + 4503354) % 2147483647) * (((t.n) * 48271 + 4503354) % 2147483647)) % 2147483647 + 43) * 16807 % 2147483647) % 100 < 87 THEN 'counter'
            ELSE 'internet' END,
       CASE WHEN ((((((t.n) * 48271 + 4608083) % 2147483647) * (((t.n) * 48271 + 4608083) % 2147483647)) % 2147483647 + 44) * 16807 % 2147483647) % 100 < 2 THEN 'reversed' ELSE 'posted' END,
       datetime(t.txn_ts, '+' || (((((((t.n) * 48271 + 4712812) % 2147483647) * (((t.n) * 48271 + 4712812) % 2147483647)) % 2147483647 + 45) * 16807 % 2147483647) % 180 + 1) || ' seconds')
FROM (
  SELECT s.n, a.account_id, a.currency,
         date(a.opened_on, '+' || (((((((s.n) * 48271 + 2199316) % 2147483647) * (((s.n) * 48271 + 2199316) % 2147483647)) % 2147483647 + 21) * 16807 % 2147483647) % a.window_days) || ' days') || ' ' ||
           printf('%02d:%02d:%02d', 7 + ((((((s.n) * 48271 + 2304045) % 2147483647) * (((s.n) * 48271 + 2304045) % 2147483647)) % 2147483647 + 22) * 16807 % 2147483647) % 15, ((((((s.n) * 48271 + 2408774) % 2147483647) * (((s.n) * 48271 + 2408774) % 2147483647)) % 2147483647 + 23) * 16807 % 2147483647) % 60, ((((((s.n) * 48271 + 2513503) % 2147483647) * (((s.n) * 48271 + 2513503) % 2147483647)) % 2147483647 + 24) * 16807 % 2147483647) % 60) AS txn_ts,
         CASE WHEN a.product = 'current' THEN
                CASE WHEN ((((((s.n) * 48271 + 2618232) % 2147483647) * (((s.n) * 48271 + 2618232) % 2147483647)) % 2147483647 + 25) * 16807 % 2147483647) % 100 < 38 THEN 'deposit'
                     WHEN ((((((s.n) * 48271 + 2618232) % 2147483647) * (((s.n) * 48271 + 2618232) % 2147483647)) % 2147483647 + 25) * 16807 % 2147483647) % 100 < 50 THEN 'transfer_in'
                     WHEN ((((((s.n) * 48271 + 2618232) % 2147483647) * (((s.n) * 48271 + 2618232) % 2147483647)) % 2147483647 + 25) * 16807 % 2147483647) % 100 < 72 THEN 'withdrawal'
                     WHEN ((((((s.n) * 48271 + 2618232) % 2147483647) * (((s.n) * 48271 + 2618232) % 2147483647)) % 2147483647 + 25) * 16807 % 2147483647) % 100 < 94 THEN 'transfer_out'
                     ELSE 'fee' END
              ELSE
                CASE WHEN ((((((s.n) * 48271 + 2618232) % 2147483647) * (((s.n) * 48271 + 2618232) % 2147483647)) % 2147483647 + 25) * 16807 % 2147483647) % 100 < 50 THEN 'deposit'
                     WHEN ((((((s.n) * 48271 + 2618232) % 2147483647) * (((s.n) * 48271 + 2618232) % 2147483647)) % 2147483647 + 25) * 16807 % 2147483647) % 100 < 65 THEN 'transfer_in'
                     WHEN ((((((s.n) * 48271 + 2618232) % 2147483647) * (((s.n) * 48271 + 2618232) % 2147483647)) % 2147483647 + 25) * 16807 % 2147483647) % 100 < 80 THEN 'withdrawal'
                     ELSE 'interest' END
         END AS txn_type
  FROM _seq s
  JOIN _acc a ON a.rn = ((((((s.n) * 48271 + 2094587) % 2147483647) * (((s.n) * 48271 + 2094587) % 2147483647)) % 2147483647 + 20) * 16807 % 2147483647) % (SELECT COUNT(*) FROM _acc) + 1
  WHERE s.n <= 9000
) t;

-- Khoản nộp tiền lúc mở tài khoản (tại quầy, 09:30 ngày mở).
INSERT INTO transactions (txn_id, txn_ref, account_id, txn_ts, txn_type, amount, channel, status, ingested_at)
SELECT 10000 + row_number() OVER (ORDER BY account_id),
       'TX' || printf('%07d', 10000 + row_number() OVER (ORDER BY account_id)),
       account_id, opened_on || ' 09:30:00', 'deposit',
       CASE WHEN currency = 'USD' THEN (((((((account_id) * 48271 + 4817541) % 2147483647) * (((account_id) * 48271 + 4817541) % 2147483647)) % 2147483647 + 46) * 16807 % 2147483647) % 20 + 1) * 500.00
            WHEN product = 'term_deposit' THEN (((((((account_id) * 48271 + 4817541) % 2147483647) * (((account_id) * 48271 + 4817541) % 2147483647)) % 2147483647 + 46) * 16807 % 2147483647) % 20 + 1) * 10000000
            ELSE (((((((account_id) * 48271 + 4817541) % 2147483647) * (((account_id) * 48271 + 4817541) % 2147483647)) % 2147483647 + 46) * 16807 % 2147483647) % 10 + 1) * 5000000 END,
       'counter', 'posted', opened_on || ' 09:31:10'
FROM accounts;

-- Ngày chốt cũng là ngày trả lương: một nhóm khách nhận lương vào tài khoản thanh toán
-- trong giờ làm việc ngày 2026-09-30. Lọc thời gian bằng BETWEEN ... AND '2026-09-30' sẽ làm mất các dòng này.
INSERT INTO transactions (txn_id, txn_ref, account_id, txn_ts, txn_type, amount, channel, status, ingested_at)
SELECT 40000 + row_number() OVER (ORDER BY a.account_id),
       'TX' || printf('%07d', 40000 + row_number() OVER (ORDER BY a.account_id)),
       a.account_id,
       '2026-09-30 ' || printf('%02d:%02d:%02d', 9 + ((((((a.account_id) * 48271 + 4922270) % 2147483647) * (((a.account_id) * 48271 + 4922270) % 2147483647)) % 2147483647 + 47) * 16807 % 2147483647) % 8, ((((((a.account_id) * 48271 + 5026999) % 2147483647) * (((a.account_id) * 48271 + 5026999) % 2147483647)) % 2147483647 + 48) * 16807 % 2147483647) % 60, ((((((a.account_id) * 48271 + 5131728) % 2147483647) * (((a.account_id) * 48271 + 5131728) % 2147483647)) % 2147483647 + 49) * 16807 % 2147483647) % 60),
       'deposit',
       (((((((a.account_id) * 48271 + 5236457) % 2147483647) * (((a.account_id) * 48271 + 5236457) % 2147483647)) % 2147483647 + 50) * 16807 % 2147483647) % 20 + 8) * 1000000,
       CASE WHEN ((((((a.account_id) * 48271 + 5341186) % 2147483647) * (((a.account_id) * 48271 + 5341186) % 2147483647)) % 2147483647 + 51) * 16807 % 2147483647) % 3 = 0 THEN 'internet' ELSE 'mobile' END,
       'posted',
       datetime('2026-09-30 ' || printf('%02d:%02d:%02d', 9 + ((((((a.account_id) * 48271 + 4922270) % 2147483647) * (((a.account_id) * 48271 + 4922270) % 2147483647)) % 2147483647 + 47) * 16807 % 2147483647) % 8, ((((((a.account_id) * 48271 + 5026999) % 2147483647) * (((a.account_id) * 48271 + 5026999) % 2147483647)) % 2147483647 + 48) * 16807 % 2147483647) % 60, ((((((a.account_id) * 48271 + 5131728) % 2147483647) * (((a.account_id) * 48271 + 5131728) % 2147483647)) % 2147483647 + 49) * 16807 % 2147483647) % 60), '+90 seconds')
FROM accounts a
WHERE a.product = 'current' AND a.currency = 'VND' AND a.closed_on IS NULL
  AND a.opened_on < '2026-09-30' AND a.customer_id % 6 = 0;

-- Lỗi nạp trùng: khoảng 40 giao dịch được nạp thêm lần nữa 2 giờ sau.
-- Một số bản nạp lại có số tiền đã được core sửa (bản sau cùng là bản đúng).
INSERT INTO transactions (txn_id, txn_ref, account_id, txn_ts, txn_type, amount, channel, status, ingested_at)
SELECT 20000 + txn_id, txn_ref, account_id, txn_ts, txn_type,
       CASE WHEN txn_id % 7 = 0 AND txn_type IN ('deposit', 'withdrawal') AND account_id < 200000
            THEN amount + 100000 ELSE amount END,
       channel, status, datetime(ingested_at, '+2 hours')
FROM transactions WHERE txn_id % 199 = 0;

-- Giao dịch rút tiền bất thường: 5 tài khoản thanh toán còn mở, rút lớn lúc nửa đêm ở ATM.
INSERT INTO transactions (txn_id, txn_ref, account_id, txn_ts, txn_type, amount, channel, status, ingested_at)
SELECT 30000 + k, 'TX' || printf('%07d', 30000 + k), account_id, ts, 'withdrawal',
       (k * 3 + 33) * 1000000, 'atm', 'posted', datetime(ts, '+40 seconds')
FROM (
  SELECT row_number() OVER (ORDER BY w.cnt DESC, w.account_id) AS k, w.account_id,
         date(w.last_ts, '+' || row_number() OVER (ORDER BY w.cnt DESC, w.account_id) || ' days')
           || ' 02:1' || row_number() OVER (ORDER BY w.cnt DESC, w.account_id) || ':05' AS ts
  FROM (
    SELECT t.account_id, COUNT(*) AS cnt, MAX(t.txn_ts) AS last_ts
    FROM transactions t JOIN accounts a ON a.account_id = t.account_id
    WHERE t.txn_type = 'withdrawal' AND a.product = 'current' AND a.closed_on IS NULL
      AND t.txn_ts < '2026-09-01'
    GROUP BY t.account_id
  ) w
  ORDER BY w.cnt DESC, w.account_id
  LIMIT 5
);

-- Hồ sơ trùng: 6 khách hàng được mở hồ sơ lần hai (cùng cif_hash), không có tài khoản.
INSERT INTO customers (customer_id, cif_hash, birth_year, segment, home_branch_id, joined_on)
SELECT 900 + row_number() OVER (ORDER BY customer_id), cif_hash, birth_year, segment, home_branch_id,
       date(joined_on, '+200 days')
FROM customers WHERE customer_id IN (17, 58, 133, 201, 344, 410);

-- Phân khúc ghi không thống nhất.
UPDATE customers SET segment = 'Mass '    WHERE customer_id IN (SELECT customer_id FROM customers WHERE segment = 'mass' ORDER BY customer_id LIMIT 7 OFFSET 3);
UPDATE customers SET segment = 'AFFLUENT' WHERE customer_id IN (SELECT customer_id FROM customers WHERE segment = 'affluent' ORDER BY customer_id LIMIT 4 OFFSET 2);
UPDATE customers SET segment = ' sme'     WHERE customer_id IN (SELECT customer_id FROM customers WHERE segment = 'sme' ORDER BY customer_id LIMIT 2 OFFSET 1);
UPDATE customers SET segment = NULL       WHERE customer_id IN (SELECT customer_id FROM customers WHERE customer_id <= 480 ORDER BY ((((((customer_id) * 48271 + 1256755) % 2147483647) * (((customer_id) * 48271 + 1256755) % 2147483647)) % 2147483647 + 12) * 16807 % 2147483647) LIMIT 6);

-- Số dư core banking: tính từ sổ giao dịch sạch, rồi cài 5 tài khoản lệch, 2 tài khoản thiếu
-- và 1 dòng của tài khoản không tồn tại.
INSERT INTO core_balances (account_id, as_of_date, core_balance)
SELECT a.account_id, '2026-09-30',
       COALESCE(SUM(CASE WHEN t.txn_type IN ('deposit', 'transfer_in', 'interest') THEN t.amount ELSE -t.amount END), 0)
FROM accounts a
LEFT JOIN (
  SELECT * FROM (
    SELECT x.*, row_number() OVER (PARTITION BY x.txn_ref ORDER BY x.ingested_at DESC) AS rn
    FROM transactions x
  ) WHERE rn = 1 AND status = 'posted'
) t ON t.account_id = a.account_id
GROUP BY a.account_id;
UPDATE core_balances SET core_balance = core_balance + 500000   WHERE account_id = 100042;
UPDATE core_balances SET core_balance = core_balance - 1250000  WHERE account_id = 100317;
UPDATE core_balances SET core_balance = core_balance + 20000000
  WHERE account_id = (SELECT account_id FROM accounts WHERE product = 'savings' AND currency = 'VND' ORDER BY account_id LIMIT 1 OFFSET 40);
UPDATE core_balances SET core_balance = core_balance + 0.5
  WHERE account_id = (SELECT account_id FROM accounts WHERE currency = 'USD' ORDER BY account_id LIMIT 1 OFFSET 2);
UPDATE core_balances SET core_balance = core_balance - 11000    WHERE account_id = 100456;
DELETE FROM core_balances WHERE account_id = 100088
  OR account_id = (SELECT account_id FROM accounts WHERE product = 'term_deposit' ORDER BY account_id LIMIT 1 OFFSET 15);
INSERT INTO core_balances (account_id, as_of_date, core_balance) VALUES (199999, '2026-09-30', 3500000);

-- Khoản vay: khoảng 1/3 khách hàng.
INSERT INTO loans (loan_id, customer_id, product, principal, term_months, disbursed_on)
SELECT 5000 + c.customer_id, c.customer_id, x.product,
       CASE x.product
         WHEN 'personal' THEN (((((((c.customer_id) * 48271 + 3456064) % 2147483647) * (((c.customer_id) * 48271 + 3456064) % 2147483647)) % 2147483647 + 33) * 16807 % 2147483647) % 9 + 1) * 10000000
         WHEN 'auto'     THEN (((((((c.customer_id) * 48271 + 3456064) % 2147483647) * (((c.customer_id) * 48271 + 3456064) % 2147483647)) % 2147483647 + 33) * 16807 % 2147483647) % 7 + 3) * 100000000
         ELSE                 (((((((c.customer_id) * 48271 + 3456064) % 2147483647) * (((c.customer_id) * 48271 + 3456064) % 2147483647)) % 2147483647 + 33) * 16807 % 2147483647) % 5 + 1) * 500000000 END,
       CASE x.product
         WHEN 'personal' THEN 12 * (((((((c.customer_id) * 48271 + 3560793) % 2147483647) * (((c.customer_id) * 48271 + 3560793) % 2147483647)) % 2147483647 + 34) * 16807 % 2147483647) % 3 + 1)
         WHEN 'auto'     THEN 12 * (((((((c.customer_id) * 48271 + 3560793) % 2147483647) * (((c.customer_id) * 48271 + 3560793) % 2147483647)) % 2147483647 + 34) * 16807 % 2147483647) % 3 + 3)
         ELSE                 60 * (((((((c.customer_id) * 48271 + 3560793) % 2147483647) * (((c.customer_id) * 48271 + 3560793) % 2147483647)) % 2147483647 + 34) * 16807 % 2147483647) % 3 + 2) END,
       date(c.joined_on, '+' || (30 + ((((((c.customer_id) * 48271 + 3665522) % 2147483647) * (((c.customer_id) * 48271 + 3665522) % 2147483647)) % 2147483647 + 35) * 16807 % 2147483647) % 420) || ' days')
FROM customers c
JOIN (
  SELECT customer_id,
         CASE WHEN ((((((customer_id) * 48271 + 3351335) % 2147483647) * (((customer_id) * 48271 + 3351335) % 2147483647)) % 2147483647 + 32) * 16807 % 2147483647) % 100 < 55 THEN 'personal'
              WHEN ((((((customer_id) * 48271 + 3351335) % 2147483647) * (((customer_id) * 48271 + 3351335) % 2147483647)) % 2147483647 + 32) * 16807 % 2147483647) % 100 < 80 THEN 'auto'
              ELSE 'mortgage' END AS product
  FROM customers
) x ON x.customer_id = c.customer_id
WHERE c.customer_id <= 480
  AND ((((((c.customer_id) * 48271 + 3141877) % 2147483647) * (((c.customer_id) * 48271 + 3141877) % 2147483647)) % 2147483647 + 30) * 16807 % 2147483647) % 100 < 33
  AND date(c.joined_on, '+' || (30 + ((((((c.customer_id) * 48271 + 3665522) % 2147483647) * (((c.customer_id) * 48271 + 3665522) % 2147483647)) % 2147483647 + 35) * 16807 % 2147483647) % 420) || ' days') <= '2026-08-31';

-- Lịch trả nợ: 78% khách trả đúng hạn, 12% thỉnh thoảng trả trễ, 10% ngừng trả từ một kỳ nào đó.
INSERT INTO loan_installments (loan_id, installment_no, due_date, due_amount, paid_on, paid_amount)
SELECT loan_id, k, due_date, due_amount, paid_on, CASE WHEN paid_on IS NULL THEN NULL ELSE due_amount END
FROM (
  SELECT l.loan_id, s.n AS k,
         date(l.disbursed_on, '+' || s.n || ' months') AS due_date,
         l.principal / l.term_months AS due_amount,
         CASE
           WHEN p.risk_roll >= 90 AND s.n >= 2 + ((((((l.loan_id) * 48271 + 3770251) % 2147483647) * (((l.loan_id) * 48271 + 3770251) % 2147483647)) % 2147483647 + 36) * 16807 % 2147483647) % 8 THEN NULL
           WHEN p.risk_roll >= 78 AND ((((((l.loan_id * 1000 + s.n) * 48271 + 3874980) % 2147483647) * (((l.loan_id * 1000 + s.n) * 48271 + 3874980) % 2147483647)) % 2147483647 + 37) * 16807 % 2147483647) % 100 < 30 THEN
             CASE WHEN date(l.disbursed_on, '+' || s.n || ' months', '+' || (5 + ((((((l.loan_id * 1000 + s.n) * 48271 + 3979709) % 2147483647) * (((l.loan_id * 1000 + s.n) * 48271 + 3979709) % 2147483647)) % 2147483647 + 38) * 16807 % 2147483647) % 40) || ' days') <= '2026-09-30'
                  THEN date(l.disbursed_on, '+' || s.n || ' months', '+' || (5 + ((((((l.loan_id * 1000 + s.n) * 48271 + 3979709) % 2147483647) * (((l.loan_id * 1000 + s.n) * 48271 + 3979709) % 2147483647)) % 2147483647 + 38) * 16807 % 2147483647) % 40) || ' days')
                  ELSE NULL END
           ELSE date(l.disbursed_on, '+' || s.n || ' months', '-' || (((((((l.loan_id * 1000 + s.n) * 48271 + 4084438) % 2147483647) * (((l.loan_id * 1000 + s.n) * 48271 + 4084438) % 2147483647)) % 2147483647 + 39) * 16807 % 2147483647) % 5) || ' days')
         END AS paid_on
  FROM loans l
  JOIN _profile p ON p.customer_id = l.customer_id
  JOIN _seq s ON s.n <= l.term_months
  WHERE date(l.disbursed_on, '+' || s.n || ' months') <= '2026-09-30'
);

DROP TABLE _acc;
DROP TABLE _profile;
DROP TABLE _seq;

-- ============================================================================
-- Bài 1 (Profiling: đếm dòng mọi bảng bằng UNION ALL):
-- Tình huống: Ngày đầu nhận dữ liệu, bạn ghi lại kích thước từng bảng để làm mốc đối chiếu.
-- Bảng: accounts, branches, core_balances, customers, loan_installments, loans, transactions
-- Cột kết quả (đúng thứ tự): table_name, row_count
--   - table_name = tên bảng, viết thường đúng như tên trong database
--   - row_count = số dòng của bảng đó
-- Sắp xếp: table_name từ A đến Z.
-- ============================================================================


-- ============================================================================
-- Bài 2 (Giao dịch bị nạp trùng):
-- Tình huống: Đội kỹ thuật nghi job nạp dữ liệu chạy lại hai lần. Cần danh sách giao dịch bị
-- nạp nhiều hơn một bản.
-- Bảng: transactions
-- Cột kết quả (đúng thứ tự):
--   - txn_ref
--   - copies = số bản ghi của txn_ref đó
--   - first_ingested_at = ingested_at nhỏ nhất
--   - last_ingested_at = ingested_at lớn nhất
--   - amount_changed = 1 nếu các bản ghi của txn_ref có amount khác nhau, ngược lại 0
-- Điều kiện: chỉ các txn_ref có từ 2 bản ghi trở lên.
-- Sắp xếp: txn_ref tăng dần.
-- ============================================================================


-- ============================================================================
-- Bài 3 (Hồ sơ khách hàng trùng):
-- Tình huống: Một người có thể bị mở hồ sơ hai lần. Hai hồ sơ cùng cif_hash là cùng một người;
-- quy ước giữ hồ sơ có customer_id nhỏ hơn.
-- Bảng: customers
-- Cột kết quả (đúng thứ tự):
--   - cif_hash
--   - keep_customer_id = customer_id nhỏ nhất của cif_hash (hồ sơ giữ lại)
--   - duplicate_customer_id = customer_id lớn nhất của cif_hash (hồ sơ trùng)
--   - profiles = số hồ sơ của cif_hash
-- Điều kiện: chỉ các cif_hash có từ 2 hồ sơ trở lên.
-- Sắp xếp: cif_hash tăng dần.
-- Lưu ý: từ Bài 10 trở đi, "khách hàng thực" là các hồ sơ được giữ lại theo quy ước này.
-- ============================================================================


-- ============================================================================
-- Bài 4 (Chuẩn hoá phân khúc khách hàng):
-- Tình huống: Báo cáo theo phân khúc đang ra nhiều nhóm lạ vì segment bị ghi lộn xộn. Lập bảng
-- ánh xạ từ giá trị thô sang giá trị chuẩn.
-- Bảng: customers
-- Cột kết quả (đúng thứ tự):
--   - raw_segment = segment nguyên gốc (giữ cả NULL, khoảng trắng, hoa thường)
--   - clean_segment = segment bỏ khoảng trắng hai đầu và viết thường; NULL thành 'unknown'
--   - customers = số hồ sơ có giá trị raw_segment đó
-- Điều kiện: tính trên mọi hồ sơ trong customers.
-- Sắp xếp: clean_segment từ A đến Z, rồi customers giảm dần.
-- ============================================================================


-- ============================================================================
-- Bài 5 (Khử trùng giao dịch và kiểm tra grain):
-- Tình huống: Trước khi tính KPI, bạn dựng lớp giao dịch sạch và so số bản ghi thô với số giao
-- dịch sạch theo từng loại.
-- Bảng: transactions, accounts
-- Cột kết quả (đúng thứ tự):
--   - txn_type
--   - raw_records = số bản ghi thô (kể cả bản trùng và bản 'reversed')
--   - clean_txns = số giao dịch sạch
--   - clean_amount = tổng amount của giao dịch sạch
-- Điều kiện: chỉ giao dịch trên tài khoản có currency là 'VND'. Giao dịch sạch: với mỗi txn_ref
-- chỉ giữ bản ghi có ingested_at lớn nhất, sau đó chỉ giữ bản có status = 'posted'.
-- Sắp xếp: txn_type từ A đến Z.
-- ============================================================================


-- ============================================================================
-- Bài 6 (Đối soát số dư với core banking):
-- Tình huống: Kiểm toán nội bộ yêu cầu chứng minh số dư tính từ sổ giao dịch khớp với core
-- banking tại ngày chốt, và liệt kê mọi chênh lệch.
-- Bảng: accounts, transactions, core_balances
-- Cột kết quả (đúng thứ tự):
--   - account_id
--   - ledger_balance = tổng tiền vào trừ tổng tiền ra của giao dịch sạch trên tài khoản (tiền
--     vào: 'deposit', 'transfer_in', 'interest'; còn lại là tiền ra); NULL nếu tài khoản không
--     có trong accounts
--   - core_balance = số dư trong core_balances; NULL nếu core không có tài khoản này
--   - difference = core_balance - ledger_balance; NULL nếu thiếu một trong hai
--   - issue = 'mismatch' (có cả hai nhưng lệch), 'missing_in_core' (có trong accounts, không có
--     trong core_balances), 'missing_in_ledger' (có trong core_balances, không có trong
--     accounts)
-- Điều kiện: coi là lệch khi giá trị tuyệt đối của difference từ 0.01 trở lên. Giao dịch sạch
-- như Bài 5, tính trên mọi loại tiền.
-- Sắp xếp: account_id tăng dần.
-- ============================================================================


-- ============================================================================
-- Bài 7 (KPI huy động theo chi nhánh, quý 3/2026):
-- Tình huống: Ban điều hành muốn so sánh hiệu quả huy động của 6 chi nhánh trong quý 3/2026
-- (2026-07-01 đến hết 2026-09-30).
-- Bảng: branches, customers, accounts, transactions
-- Cột kết quả (đúng thứ tự):
--   - branch_code
--   - active_customers = số khách hàng khác nhau có ít nhất một giao dịch chủ động trong quý
--     (giao dịch chủ động: mọi txn_type trừ 'fee' và 'interest')
--   - deposit_amount = tổng amount của giao dịch 'deposit' trong quý; 0 nếu không có
--   - avg_deposit_per_active = deposit_amount chia active_customers, làm tròn đến đơn vị; NULL
--     nếu không có khách hoạt động
-- Điều kiện: giao dịch sạch, chỉ tài khoản 'VND'. Khách hàng thuộc chi nhánh theo
-- home_branch_id. Phải có đủ 6 chi nhánh.
-- Sắp xếp: deposit_amount giảm dần, rồi branch_code từ A đến Z.
-- ============================================================================


-- ============================================================================
-- Bài 8 (Tỷ trọng kênh giao dịch theo tháng (pivot)):
-- Tình huống: Khối ngân hàng số theo dõi khách hàng chuyển dần sang mobile. Cần bảng xoay cột:
-- mỗi tháng một dòng, mỗi kênh một cột.
-- Bảng: transactions
-- Cột kết quả (đúng thứ tự):
--   - month = 'YYYY-MM' của txn_ts
--   - total_txns = số giao dịch chủ động trong tháng
--   - mobile_pct, atm_pct, counter_pct, internet_pct = phần trăm số giao dịch của từng kênh
--     trên total_txns, làm tròn 1 chữ số thập phân (ví dụ 51.3)
-- Điều kiện: giao dịch sạch, chủ động (trừ 'fee' và 'interest'), từ 2026-01-01 đến hết
-- 2026-09-30, mọi loại tiền.
-- Sắp xếp: month tăng dần.
-- ============================================================================


-- ============================================================================
-- Bài 9 (Top 3 khách hàng theo dòng tiền vào ở mỗi chi nhánh):
-- Tình huống: Mỗi giám đốc chi nhánh nhận danh sách 3 khách hàng có dòng tiền vào lớn nhất quý
-- 3/2026 để chăm sóc riêng.
-- Bảng: branches, customers, accounts, transactions
-- Cột kết quả (đúng thứ tự):
--   - branch_code
--   - customer_id
--   - inflow_q3 = tổng amount của giao dịch 'deposit' và 'transfer_in' trong quý 3/2026
--   - rnk = thứ hạng theo inflow_q3 giảm dần trong chi nhánh, dùng DENSE_RANK (bằng nhau thì
--     cùng hạng)
-- Điều kiện: giao dịch sạch, chỉ tài khoản 'VND', từ 2026-07-01 đến hết 2026-09-30; chỉ giữ rnk
-- từ 1 đến 3.
-- Sắp xếp: branch_code từ A đến Z, rồi rnk tăng dần, rồi customer_id tăng dần.
-- ============================================================================


-- ============================================================================
-- Bài 10 (Cohort giữ chân khách hàng theo quý):
-- Tình huống: Ban điều hành hỏi khách mở hồ sơ ở mỗi quý còn giao dịch bao lâu. Lập bảng cohort
-- theo quý mở hồ sơ.
-- Bảng: customers, accounts, transactions
-- Cột kết quả (đúng thứ tự):
--   - cohort = quý mở hồ sơ, dạng 'YYYY-Qn' (ví dụ '2024-Q1')
--   - customers = số khách hàng thực trong cohort
--   - retained_q1_pct = phần trăm khách của cohort có giao dịch chủ động trong quý ngay sau quý
--     mở hồ sơ, làm tròn 1 chữ số thập phân
--   - retained_q2_pct = như trên nhưng ở quý thứ 2 sau quý mở hồ sơ
--   - retained_q4_pct = như trên nhưng ở quý thứ 4 sau quý mở hồ sơ
-- Điều kiện: chỉ khách hàng thực (Bài 3) mở hồ sơ trước 2025-07-01, để cohort nào cũng đủ 4 quý
-- quan sát. Giao dịch sạch, chủ động, mọi loại tiền.
-- Sắp xếp: cohort tăng dần.
-- ============================================================================


-- ============================================================================
-- Bài 11 (Tăng trưởng huy động theo tháng với LAG):
-- Tình huống: Báo cáo tháng cần so tổng tiền nộp mỗi tháng với tháng trước, trong 12 tháng gần
-- nhất.
-- Bảng: accounts, transactions
-- Cột kết quả (đúng thứ tự):
--   - month = 'YYYY-MM'
--   - deposit_amount = tổng amount của giao dịch 'deposit' trong tháng
--   - prev_month_amount = deposit_amount của tháng liền trước
--   - mom_growth_pct = (deposit_amount - prev_month_amount) / prev_month_amount * 100, làm tròn
--     1 chữ số thập phân
-- Điều kiện: giao dịch sạch, chỉ tài khoản 'VND'; chỉ hiện các tháng từ 2025-10 đến 2026-09 (12
-- dòng). Tháng 2025-10 vẫn phải có prev_month_amount.
-- Sắp xếp: month tăng dần.
-- ============================================================================


-- ============================================================================
-- Bài 12 (Khách hàng giá trị cao đang ngủ đông):
-- Tình huống: Bộ phận chăm sóc khách hàng muốn gọi lại những khách còn nhiều tiền gửi nhưng đã
-- ngừng giao dịch từ 3 tháng đến 1 năm.
-- Bảng: branches, customers, accounts, transactions
-- Cột kết quả (đúng thứ tự):
--   - customer_id
--   - branch_code = chi nhánh quản lý (home_branch_id)
--   - last_txn_date = ngày (YYYY-MM-DD) của giao dịch chủ động gần nhất, trên mọi tài khoản của
--     khách
--   - days_inactive = số ngày từ last_txn_date đến ngày chốt 2026-09-30
--   - open_accounts = số tài khoản 'VND' còn mở (closed_on là NULL)
--   - open_balance_vnd = tổng số dư (tính như ledger_balance ở Bài 6) của các tài khoản 'VND'
--     còn mở
-- Điều kiện: days_inactive từ 91 đến 365, và open_balance_vnd từ 300,000,000 trở lên. Giao dịch
-- sạch.
-- Sắp xếp: days_inactive giảm dần, rồi customer_id tăng dần.
-- ============================================================================


-- ============================================================================
-- Bài 13 (Số ngày quá hạn (DPD) của từng khoản vay):
-- Tình huống: Phòng quản lý rủi ro cần danh sách khoản vay đang quá hạn tại ngày chốt, kèm nhóm
-- quá hạn.
-- Bảng: loans, loan_installments
-- Cột kết quả (đúng thứ tự):
--   - loan_id, customer_id, product
--   - oldest_unpaid_due = due_date sớm nhất trong các kỳ chưa trả (paid_on là NULL) và đã đến
--     hạn trước hoặc đúng ngày chốt
--   - dpd = số ngày từ oldest_unpaid_due đến 2026-09-30 (days past due)
--   - dpd_bucket = '1-30' (dpd từ 1 đến 30), '31-60', '61-90' (gồm cả dpd = 90) hoặc '90+' (dpd
--     từ 91 trở lên)
-- Điều kiện: chỉ khoản vay có dpd lớn hơn 0.
-- Sắp xếp: dpd giảm dần, rồi loan_id tăng dần.
-- Lưu ý: quy ước DPD và các nhóm ở đây là quy ước của bài lab, không phải quy định phân loại nợ
-- của một cơ quan quản lý cụ thể.
-- ============================================================================


-- ============================================================================
-- Bài 14 (Chất lượng danh mục cho vay theo sản phẩm (PAR30)):
-- Tình huống: Hội đồng tín dụng xem dư nợ và tỷ lệ dư nợ có rủi ro (PAR30) của từng sản phẩm
-- vay.
-- Bảng: loans, loan_installments
-- Cột kết quả (đúng thứ tự):
--   - product
--   - loans = số khoản vay
--   - outstanding_principal = tổng dư nợ gốc; dư nợ gốc mỗi khoản = principal trừ tổng
--     paid_amount (coi NULL là 0)
--   - par30_outstanding = tổng dư nợ gốc của các khoản có dpd lớn hơn 30 (dpd như Bài 13, khoản
--     không quá hạn có dpd = 0)
--   - par30_pct = par30_outstanding / outstanding_principal * 100, làm tròn 2 chữ số thập phân
-- Điều kiện: mọi khoản vay trong loans.
-- Sắp xếp: product từ A đến Z.
-- ============================================================================


-- ============================================================================
-- Bài 15 (Phát hiện rút tiền bất thường bằng window frame):
-- Tình huống: Bộ phận chống gian lận muốn rà các lần rút tiền lớn bất thường so với thói quen
-- của chính tài khoản đó.
-- Bảng: accounts, transactions
-- Cột kết quả (đúng thứ tự):
--   - txn_ref, account_id, txn_ts, amount
--   - avg_prev5 = trung bình amount của 5 lần rút liền trước trên cùng tài khoản (không tính
--     lần hiện tại), làm tròn đến đơn vị
-- Điều kiện:
--   - Chỉ giao dịch sạch có txn_type là 'withdrawal' trên tài khoản 'VND'.
--   - Thứ tự các lần rút trong một tài khoản: txn_ts tăng dần, trùng thì txn_ref tăng dần.
--   - Tài khoản phải có ít nhất 5 lần rút trước lần đang xét.
--   - amount từ 5 lần avg_prev5 trở lên (so với giá trị chưa làm tròn).
-- Sắp xếp: txn_ts tăng dần, rồi txn_ref tăng dần.
-- ============================================================================


-- ============================================================================
-- Bài 16 (Bảng tổng hợp cho ban điều hành):
-- Tình huống: Kết thúc dự án bằng một bảng duy nhất, mỗi chi nhánh một dòng, gom các chỉ số
-- chính của kỳ chốt.
-- Bảng: branches, customers, accounts, transactions, loans, loan_installments
-- Cột kết quả (đúng thứ tự):
--   - branch_code
--   - customers = số khách hàng thực (Bài 3) có home_branch_id là chi nhánh
--   - active_customers_q3 = số khách hàng có giao dịch chủ động trong quý 3/2026 (mọi loại
--     tiền)
--   - open_accounts = số tài khoản 'VND' còn mở
--   - deposit_balance_vnd = tổng số dư (như Bài 6) của các tài khoản 'VND' còn mở
--   - loans_outstanding = tổng dư nợ gốc (như Bài 14) của khoản vay có người vay thuộc chi
--     nhánh
--   - par30_pct = PAR30 của chi nhánh như Bài 14, làm tròn 2 chữ số thập phân
-- Điều kiện: giao dịch sạch. Khách hàng, tài khoản và khoản vay thuộc chi nhánh theo
-- home_branch_id của khách hàng. Đủ 6 chi nhánh; chỉ số không có dữ liệu thì là 0.
-- Sắp xếp: theo branch_id tăng dần (branch_id không cần có trong kết quả).
-- ============================================================================
