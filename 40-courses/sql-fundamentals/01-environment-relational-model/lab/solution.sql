-- Lab 01: Lời giải (chạy sau khi đã nạp bảng và dữ liệu từ exercise.sql).
-- Mỗi khối là một bài; web lab chấm result set cuối cùng của từng khối.

-- ============================================================================
-- Bài 1. Kết quả mong đợi: 3 dòng theo đúng thứ tự:
--   1003 | current | 8750000 | NULL
--   1004 | term_deposit | 200000000 | NULL
--   1005 | savings | 0 | 2025-08-31
-- Giải thích:
-- - Grain của accounts là "một dòng là một tài khoản", nên một khách hàng có bao nhiêu
--   tài khoản thì xuất hiện bấy nhiêu dòng. COUNT(*) trên accounts đếm tài khoản,
--   không đếm khách hàng.
-- - Tài khoản 1005 đã đóng (closed_on khác NULL) vẫn là một dòng của bảng; đề bài
--   yêu cầu lấy cả tài khoản đã đóng nên không lọc closed_on.
-- ============================================================================
SELECT account_id, product, balance, closed_on
FROM accounts
WHERE customer_id = 102
ORDER BY account_id;

-- ============================================================================
-- Bài 2. Kết quả mong đợi: 1 dòng:
--   8 | 6 | 2 | 11610000
-- Giải thích:
-- - txn_id 5016 và 5017 xuất hiện hai lần (một lần từ core_20261108.csv, một lần từ
--   core_20261108_retry.csv), nên 8 dòng chỉ ứng với 6 giao dịch: grain đã vỡ.
-- - total_amount bị thổi phồng 2500000 + 800000 = 3300000 so với tổng đúng 8310000.
-- - Bảng không có PRIMARY KEY nên SQLite nhận dòng trùng mà không báo gì: SQL không
--   tự gán định danh duy nhất cho dòng. Đây là lý do phải chốt grain rồi khai báo khoá.
-- ============================================================================
SELECT COUNT(*)                          AS row_count,
       COUNT(DISTINCT txn_id)            AS distinct_txn_ids,
       COUNT(*) - COUNT(DISTINCT txn_id) AS duplicate_rows,
       SUM(amount)                       AS total_amount
FROM txn_import;

-- ============================================================================
-- Bài 3. Kết quả mong đợi: 2 dòng theo đúng thứ tự:
--   2026-11-02 | 26350
--   2026-11-03 | 26380
-- Giải thích:
-- - DROP TABLE IF EXISTS giúp chạy lại được trên file .db; nếu thiếu, lần chạy thứ hai
--   gặp lỗi "table fx_rates already exists".
-- - Grain "một loại tiền trong một ngày" nghĩa là rate_date một mình hay currency một
--   mình đều lặp lại; chỉ cặp (rate_date, currency) là phân biệt được các dòng.
-- - Nếu viết WHERE currency = "USD" thì vẫn ra đúng 2 dòng, nhưng chỉ vì may mắn không
--   có cột nào tên USD (quirk double-quoted string). Dùng nháy đơn.
-- ============================================================================
DROP TABLE IF EXISTS fx_rates;
CREATE TABLE fx_rates (
  rate_date TEXT,
  currency  TEXT,
  rate_vnd  INTEGER
);
INSERT INTO fx_rates (rate_date, currency, rate_vnd) VALUES
  ('2026-11-02', 'USD', 26350),
  ('2026-11-02', 'EUR', 30410),
  ('2026-11-03', 'USD', 26380),
  ('2026-11-03', 'EUR', 30395);
SELECT rate_date, rate_vnd
FROM fx_rates
WHERE currency = 'USD'
ORDER BY rate_date;

-- ============================================================================
-- Bài 4. Kết quả mong đợi: 4 dòng theo đúng thứ tự:
--   5003 | transfer_out | 2000000
--   5005 | withdrawal | 500000
--   5007 | fee | 22000
--   5012 | transfer_in | 1200000
-- Giải thích bẫy:
-- - Câu nháp cũng ra 4 dòng, nhưng cột thứ ba là chuỗi 'amout' trên mọi dòng. Không có
--   cột nào tên amout, nên SQLite (build mặc định, như Python và sql.js) coi "amout" là
--   string literal thay vì báo lỗi: quirk "Double-quoted String Literals Are Accepted".
-- - Bỏ nháy (amout) thì SQLite báo "no such column: amout"; PostgreSQL thì báo
--   column "amout" does not exist ngay cả khi có nháy kép.
-- - Sửa: gõ đúng tên cột amount, không cần nháy.
-- ============================================================================
SELECT txn_id, txn_type, amount
FROM transactions
WHERE account_id = 1003
ORDER BY txn_id;

-- ============================================================================
-- Bài 5. Kết quả mong đợi: 2 dòng theo đúng thứ tự:
--   5007 | 1003 | 22000
--   5010 | 1007 | 11000
-- Giải thích bẫy:
-- - Trong câu nháp, "fee" KHỚP với cột thật transactions.fee nên nó là identifier, không
--   phải chuỗi. Điều kiện trở thành "txn_type bằng giá trị cột fee", tức so chữ
--   ('deposit', 'fee', ...) với số (0, 11000, 5500): không dòng nào bằng nhau, ra 0 dòng.
-- - Cùng thói quen đó, WHERE status = "posted" lại ra đúng 9 dòng chỉ vì chưa có cột
--   nào tên posted. Một thói quen, hai kết quả khác nhau, không lần nào báo lỗi.
-- - Sửa: chuỗi luôn dùng nháy đơn, 'fee'.
-- ============================================================================
SELECT txn_id, account_id, amount
FROM transactions
WHERE txn_type = 'fee'
ORDER BY txn_id;

-- ============================================================================
-- Bài 6. Kết quả mong đợi: 2 dòng theo đúng thứ tự:
--   5005 | 500000
--   5009 | 10000000
-- Giải thích bẫy:
-- - Câu nháp "SELECT txn_id amount" thiếu dấu phẩy, nên amount được hiểu là alias của
--   txn_id (giống txn_id AS amount): kết quả chỉ có 1 cột tên amount chứa 5005 và 5009.
--   Không có lỗi vì AS là tuỳ chọn khi đặt alias.
-- - Cách tự kiểm tra: đếm số cột của kết quả so với số cột đề bài yêu cầu.
-- ============================================================================
SELECT txn_id, amount
FROM transactions
WHERE status = 'pending'
ORDER BY txn_id;
