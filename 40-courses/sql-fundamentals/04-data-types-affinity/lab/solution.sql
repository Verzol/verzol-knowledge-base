-- Lab 04: lời giải. Chạy sau exercise.sql (cần bảng và dữ liệu mẫu).
-- Mỗi khối dưới đây được chấm riêng trên một bản sao mới của dữ liệu mẫu.

-- ============================================================================
-- Bài 1. Kết quả mong đợi: 8 dòng theo đúng thứ tự:
--   1 | 1500000   | integer | text
--   2 | 250000    | integer | text
--   3 | N/A       | text    | text
--   4 | 1200000   | integer | integer
--   5 | 75000.5   | real    | text
--   6 | NULL      | null    | text
--   7 | 1,500,000 | text    | text
--   8 | 980000    | integer | text
-- Giải thích:
-- - Cột amount INTEGER chỉ đổi literal số đúng dạng: '250000' -> 250000, '1200000.0' -> 1200000
--   (số thực biểu diễn chính xác được bằng số nguyên thì thành INTEGER).
-- - '75000.5' là literal số thực nhưng có phần lẻ, nên thành REAL (cột INTEGER không cắt phần lẻ).
-- - 'N/A' và '1,500,000' không phải literal số, nên giữ nguyên TEXT và không có lỗi nào.
-- - txn_date khai báo DATE nên có affinity NUMERIC: '20261003' là literal số nguyên đúng dạng
--   nên thành INTEGER 20261003; '2026-10-01' không phải số nên vẫn là TEXT.
-- ============================================================================
SELECT import_id,
       amount,
       typeof(amount)   AS amount_type,
       typeof(txn_date) AS date_type
FROM raw_txn_import
ORDER BY import_id;

-- ============================================================================
-- Bài 2. Kết quả mong đợi: 8 dòng theo đúng thứ tự:
--   6 | NULL      | null
--   5 | 75000.5   | real
--   2 | 250000    | integer
--   8 | 980000    | integer
--   4 | 1200000   | integer
--   1 | 1500000   | integer
--   7 | 1,500,000 | text
--   3 | N/A       | text
-- Giải thích:
-- - NULL đứng đầu; INTEGER và REAL xếp chung theo giá trị số; mọi TEXT đứng sau mọi số và xếp
--   theo byte ('1' có mã 0x31 nhỏ hơn 'N' 0x4E). Không có chuyển đổi kiểu nào trước khi sắp xếp.
-- - Bẫy: "giao dịch lớn nhất" theo ORDER BY amount DESC LIMIT 1 (hoặc MAX(amount)) là 'N/A',
--   không phải 1500000. Còn '1,500,000' (thực chất 1,5 triệu) bị xếp sau mọi số.
-- ============================================================================
SELECT import_id,
       amount,
       typeof(amount) AS amount_type
FROM raw_txn_import
ORDER BY amount, import_id;

-- ============================================================================
-- Bài 3. Kết quả mong đợi: 2 dòng theo đúng thứ tự:
--   otp_valid_seconds    | 120 | integer
--   session_idle_seconds | 120 | text
-- Giải thích bẫy:
-- - setting_value không khai báo kiểu nên có affinity BLOB; literal 120 và '120' không có affinity.
--   Luật so sánh 4.2: NUMERIC chỉ được áp cho vế kia khi một vế có affinity INTEGER/REAL/NUMERIC,
--   TEXT chỉ được áp khi một vế có affinity TEXT và vế kia không có affinity. Không luật nào khớp,
--   nên so sánh nguyên trạng, và TEXT '120' không bao giờ bằng INTEGER 120.
-- - WHERE setting_value = 120 chỉ ra 1 dòng (otp_valid_seconds).
-- - WHERE setting_value = '120' cũng chỉ ra 1 dòng (session_idle_seconds).
-- - WHERE CAST(setting_value AS INTEGER) = 120 ra 4 dòng, sai: ngoài hai dòng đúng còn khớp nhầm
--   fx_buffer_pct (CAST(120.9 AS INTEGER) cắt về 120) và legacy_probe_code (CAST('120abc' AS INTEGER)
--   lấy phần số nguyên ở đầu chuỗi là 120). otp_lockout_seconds '1200' thì không khớp cách nào.
-- - Có thể viết tương đương: WHERE setting_value IN (120, '120').
-- ============================================================================
SELECT setting_key,
       setting_value,
       typeof(setting_value) AS value_type
FROM app_settings
WHERE setting_value = 120
   OR setting_value = '120'
ORDER BY setting_key;

-- ============================================================================
-- Bài 4. Kết quả mong đợi: 4 dòng theo đúng thứ tự:
--   1 | 0.29 |  29 |  28 |  29
--   3 | 4.35 | 435 | 434 | 435
--   4 | 0.57 |  57 |  56 |  57
--   5 | 1.15 | 115 | 114 | 115
-- Giải thích bẫy:
-- - REAL là binary64 xấp xỉ: 0.29 * 100 = 28.999999999999996, 4.35 * 100 = 434.99999999999994,
--   0.57 * 100 = 56.99999999999999, 1.15 * 100 = 114.99999999999999.
-- - CAST(REAL AS INTEGER) cắt về phía 0, nên mỗi dòng mất 1 cent. 12.00, 2.50, 0.75, 7.50 không lệch
--   vì là các giá trị biểu diễn chính xác trong binary64.
-- - Cộng cả bảng: SUM(naive_cents) = 2907 trong khi SUM(amount_cents) = 2911, lệch 4 cent.
-- - ROUND trước khi CAST vá được bước đổi đơn vị, nhưng cách sửa gốc là lưu minor units (amount_cents)
--   ngay từ nguồn và chỉ định dạng x.yy khi hiển thị.
-- ============================================================================
SELECT payment_id,
       amount_usd,
       amount_cents,
       CAST(amount_usd * 100 AS INTEGER)        AS naive_cents,
       CAST(ROUND(amount_usd * 100) AS INTEGER) AS fixed_cents
FROM usd_card_payments
WHERE CAST(amount_usd * 100 AS INTEGER) <> amount_cents
ORDER BY payment_id;

-- ============================================================================
-- Bài 5. Kết quả mong đợi: 3 dòng theo đúng thứ tự:
--   loose  | 1 | 250000 | integer | 123    | integer
--   strict | 1 | 250000 | integer | 000123 | text
--   strict | 2 | 90000  | integer | 123    | text
-- Giải thích bẫy:
-- - Cả hai bảng đều đổi '250000' và '90000' thành INTEGER: STRICT vẫn chuyển đổi theo affinity khi
--   việc chuyển đổi không mất thông tin.
-- - Ở bảng thường, tên kiểu ANY rơi vào luật 5 nên có affinity NUMERIC: '000123' bị đổi thành 123,
--   và '123' cũng thành 123. Câu INSERT OR IGNORE thứ hai vi phạm UNIQUE(partner_ref), nên dòng
--   ref_id = 2 bị bỏ qua lặng lẽ, không có lỗi (changes() bằng 0): bảng thường mất một đối tác.
-- - Ở bảng STRICT, cột ANY giữ nguyên giá trị nhận được: TEXT '000123' và TEXT '123' là hai giá trị
--   khác nhau, không vi phạm UNIQUE, nên cả hai dòng được ghi. OR IGNORE ở đây chỉ xử lý vi phạm UNIQUE
--   (ON CONFLICT hoạt động như ở bảng thường), không liên quan tới lỗi datatype.
-- - Với mã tham chiếu, cách thiết kế đúng nhất vẫn là khai báo TEXT (ở cả hai loại bảng).
-- ============================================================================
DROP TABLE IF EXISTS partner_ref_loose;
DROP TABLE IF EXISTS partner_ref_strict;

CREATE TABLE partner_ref_loose (
  ref_id      INTEGER PRIMARY KEY,
  amount      INTEGER,
  partner_ref ANY UNIQUE
);

CREATE TABLE partner_ref_strict (
  ref_id      INTEGER PRIMARY KEY,
  amount      INTEGER,
  partner_ref ANY UNIQUE
) STRICT;

INSERT OR IGNORE INTO partner_ref_loose  (ref_id, amount, partner_ref) VALUES (1, '250000', '000123');
INSERT OR IGNORE INTO partner_ref_loose  (ref_id, amount, partner_ref) VALUES (2, '90000', '123');
INSERT OR IGNORE INTO partner_ref_strict (ref_id, amount, partner_ref) VALUES (1, '250000', '000123');
INSERT OR IGNORE INTO partner_ref_strict (ref_id, amount, partner_ref) VALUES (2, '90000', '123');

SELECT 'loose'             AS table_kind,
       ref_id,
       amount,
       typeof(amount)      AS amount_type,
       partner_ref,
       typeof(partner_ref) AS ref_type
FROM partner_ref_loose
UNION ALL
SELECT 'strict',
       ref_id,
       amount,
       typeof(amount),
       partner_ref,
       typeof(partner_ref)
FROM partner_ref_strict
ORDER BY table_kind, ref_id;

-- ============================================================================
-- Bài 6. Kết quả mong đợi: 1 dòng:
--   8 | 3 | 5 | 2730000
-- (Nạp các dòng 1, 2, 8: 1500000 + 250000 + 980000 = 2730000.)
-- Giải thích bẫy:
-- - Không lọc: INSERT INTO txn_clean SELECT ... FROM raw_txn_import dừng với lỗi
--   "cannot store TEXT value in INTEGER column txn_clean.amount" (tại dòng 'N/A') và toàn bộ câu
--   lệnh bị hoàn tác (không dòng nào được nạp).
-- - Thêm OR IGNORE cũng không cứu được, theo hành vi quan sát được trên SQLite 3.49 (Ví dụ 6 của bài
--   học): lỗi datatype vẫn làm câu lệnh dừng. Trang ON CONFLICT chỉ nói mệnh đề này dùng cho UNIQUE,
--   NOT NULL, PRIMARY KEY và không nhắc tới lỗi datatype, nên đừng dựa vào OR IGNORE ở đây.
-- - Chỉ lọc typeof(amount) = 'integer' thì dòng 4 lọt vào: STRICT chuyển INTEGER 20261003 thành
--   TEXT '20261003' mà không báo lỗi, vì STRICT kiểm tra kiểu chứ không kiểm tra định dạng ngày.
--   Kết quả khi đó là 8 | 4 | 4 | 3930000, sai so với yêu cầu.
-- - rejected_rows = 5 là con số phải được báo cáo lại cho đối tác (dòng 3, 4, 5, 6, 7).
-- ============================================================================
DROP TABLE IF EXISTS txn_clean;

CREATE TABLE txn_clean (
  import_id  INTEGER PRIMARY KEY,
  account_id INTEGER NOT NULL,
  amount     INTEGER NOT NULL,
  txn_date   TEXT NOT NULL
) STRICT;

INSERT INTO txn_clean (import_id, account_id, amount, txn_date)
SELECT import_id, account_id, amount, txn_date
FROM raw_txn_import
WHERE typeof(amount) = 'integer'
  AND typeof(txn_date) = 'text';

SELECT (SELECT COUNT(*) FROM raw_txn_import)                                   AS staged_rows,
       (SELECT COUNT(*) FROM txn_clean)                                        AS loaded_rows,
       (SELECT COUNT(*) FROM raw_txn_import) - (SELECT COUNT(*) FROM txn_clean) AS rejected_rows,
       (SELECT SUM(amount) FROM txn_clean)                                     AS loaded_amount;
