-- Lab 06: API và dữ liệu cho BA — kiểm tra payload, idempotency và đối soát dashboard (VZ Wallet)
--
-- Bối cảnh: Bạn là Business Analyst của ví điện tử giả lập VZ Wallet. Sau khi ra mắt API chuyển tiền
-- POST /v1/transfers và kênh mới qr_v2, CSKH báo có khách bị trừ tiền hai lần còn vận hành báo số trên
-- dashboard_daily_kpi lệch hẳn so với sổ cái wallet_ledger. Bạn dùng 4 bảng dữ liệu giả lập dưới đây
-- (channel_mapping, api_transfer_events, wallet_ledger, dashboard_daily_kpi) để kiểm tra log API và
-- khoanh vùng nguyên nhân lệch số. Ngày nghiệp vụ tính theo giờ Việt Nam (UTC+7).
--
-- Chạy trên web lab, hoặc trên máy:
--   sqlite3 vz_lab06.db < exercise.sql   rồi mở: sqlite3 vz_lab06.db
-- Lab dùng SQLite (julianday, date(..., '+7 hours')). Không dùng 'now' hay ngày hiện tại.

DROP TABLE IF EXISTS dashboard_daily_kpi;
DROP TABLE IF EXISTS wallet_ledger;
DROP TABLE IF EXISTS api_transfer_events;
DROP TABLE IF EXISTS channel_mapping;

-- Bảng channel_mapping: mỗi dòng là một quy tắc ánh xạ mã kênh gốc sang nhóm kênh báo cáo; giữ cả quy tắc cũ đã ngừng.
CREATE TABLE channel_mapping (
  mapping_id     INTEGER PRIMARY KEY,  -- mã dòng ánh xạ
  channel_code   TEXT NOT NULL,        -- mã kênh gốc trên API/sổ cái: 'p2p_app', 'qr_static', 'bank_napas' (chưa có 'qr_v2')
  report_group   TEXT NOT NULL,        -- nhóm kênh hiển thị trên báo cáo: 'legacy_p2p', 'in_app_p2p', 'merchant_qr', 'interbank'
  is_active      INTEGER NOT NULL,     -- hiệu lực: 1 = đang dùng, 0 = quy tắc cũ đã ngừng (JOIN quên lọc sẽ bị fan-out)
  effective_from TEXT NOT NULL         -- ngày bắt đầu hiệu lực, dạng 'YYYY-MM-DD'
);

INSERT INTO channel_mapping (mapping_id, channel_code, report_group, is_active, effective_from) VALUES
  (1, 'p2p_app',    'legacy_p2p',  0, '2025-01-01'),
  (2, 'p2p_app',    'in_app_p2p',  1, '2026-01-01'),
  (3, 'qr_static',  'merchant_qr', 1, '2026-01-01'),
  (4, 'bank_napas', 'interbank',   1, '2026-01-01');

-- Bảng api_transfer_events: mỗi dòng là một lần cổng API nhận request POST /v1/transfers (kể cả retry); thời gian lưu UTC.
CREATE TABLE api_transfer_events (
  event_id        INTEGER PRIMARY KEY,  -- mã log request tại API gateway
  transfer_ref    TEXT NOT NULL,        -- mã giao dịch logic (retry thiếu key sẽ sinh ref mới)
  idempotency_key TEXT,                 -- giá trị header Idempotency-Key; NULL = client không gửi header
  sender_id       TEXT NOT NULL,        -- mã ví người gửi
  receiver_id     TEXT NOT NULL,        -- mã ví hoặc đối tác nhận
  amount_vnd      INTEGER NOT NULL,     -- số tiền chuyển, đơn vị VND (luôn dương)
  currency        TEXT,                 -- mã tiền tệ, kỳ vọng 'VND'; NULL = thiếu field bắt buộc
  channel_code    TEXT NOT NULL,        -- mã kênh: 'p2p_app', 'qr_static', 'qr_v2', 'bank_napas'
  api_status      TEXT NOT NULL,        -- trạng thái API: 'SUCCEEDED', 'PENDING', 'FAILED', 'TIMEOUT', hoặc enum lạ từ đối tác
  error_code      TEXT,                 -- mã lỗi chuẩn; bắt buộc khác NULL khi api_status IN ('FAILED', 'TIMEOUT'), NULL ở trường hợp còn lại
  created_at      TEXT,                 -- thời điểm tạo event (UTC), 'YYYY-MM-DD HH:MM:SS'; NULL = log thiếu timestamp
  updated_at      TEXT                  -- thời điểm cập nhật gần nhất (UTC), 'YYYY-MM-DD HH:MM:SS'; NULL = log thiếu timestamp
);

INSERT INTO api_transfer_events (
  event_id, transfer_ref, idempotency_key, sender_id, receiver_id,
  amount_vnd, currency, channel_code, api_status, error_code, created_at, updated_at
) VALUES
  ( 1, 'TR-1001', 'ik-1001', 'U01', 'U02',  200000, 'VND', 'p2p_app',    'SUCCEEDED',         NULL,              '2026-03-14 18:30:00', '2026-03-14 18:30:02'),
  ( 2, 'TR-1002', 'ik-1002', 'U03', 'U04',  500000, 'VND', 'p2p_app',    'SUCCEEDED',         NULL,              '2026-03-15 02:10:00', '2026-03-15 02:10:02'),
  ( 3, 'TR-1003', 'ik-1003', 'U05', 'M01',  150000, 'VND', 'qr_static',  'TIMEOUT',           'GATEWAY_TIMEOUT', '2026-03-15 03:00:00', '2026-03-15 03:00:30'),
  ( 4, 'TR-1003', 'ik-1003', 'U05', 'M01',  150000, 'VND', 'qr_static',  'SUCCEEDED',         NULL,              '2026-03-15 03:00:45', '2026-03-15 03:00:47'),
  ( 5, 'TR-1004', NULL,      'U06', 'U07',  300000, 'VND', 'p2p_app',    'SUCCEEDED',         NULL,              '2026-03-15 05:00:00', '2026-03-15 05:00:02'),
  ( 6, 'TR-1005', NULL,      'U06', 'U07',  300000, 'VND', 'p2p_app',    'SUCCEEDED',         NULL,              '2026-03-15 05:01:20', '2026-03-15 05:01:22'),
  ( 7, 'TR-1006', 'ik-1006', 'U08', 'M02',  400000, NULL,  'qr_static',  'SUCCEEDED',         NULL,              '2026-03-15 06:15:00', '2026-03-15 06:15:02'),
  ( 8, 'TR-1007', 'ik-1007', 'U09', 'B01', 1000000, 'VND', 'bank_napas', 'FAILED',            NULL,              '2026-03-15 07:00:00', '2026-03-15 07:00:03'),
  ( 9, 'TR-1008', 'ik-1008', 'U10', 'M03',  250000, 'VND', 'qr_v2',      'SUCCEEDED',         NULL,              '2026-03-15 08:20:00', NULL),
  (10, 'TR-1009', 'ik-1009', 'U11', 'B02',  600000, 'VND', 'bank_napas', 'PENDING',           NULL,              '2026-03-15 09:00:00', '2026-03-15 09:00:01'),
  (11, 'TR-1010', 'ik-1010', 'U12', 'B03',  700000, 'VND', 'bank_napas', 'CANCELLED_BY_BANK', 'BANK_CANCEL',     '2026-03-15 10:00:00', '2026-03-15 10:05:00'),
  (12, 'TR-1011', 'ik-1011', 'U01', 'U03',  100000, 'VND', 'p2p_app',    'SUCCEEDED',         NULL,              '2026-03-15 17:15:00', '2026-03-15 17:15:02'),
  (13, 'TR-1012', 'ik-1012', 'U04', 'M01',  350000, 'VND', 'qr_v2',      'SUCCEEDED',         NULL,              NULL,                  NULL),
  (14, 'TR-1013', 'ik-1013', 'U06', 'U07',  300000, 'VND', 'p2p_app',    'SUCCEEDED',         NULL,              '2026-03-15 09:30:00', '2026-03-15 09:30:02'),
  (15, 'TR-1014', NULL,      'U02', 'M02',  180000, 'VND', 'qr_static',  'TIMEOUT',           NULL,              '2026-03-16 01:00:00', '2026-03-16 01:00:30');

-- Bảng wallet_ledger: mỗi dòng là một bút toán trong sổ cái lõi (nguồn sự thật). Thời gian lưu UTC.
CREATE TABLE wallet_ledger (
  ledger_id     INTEGER PRIMARY KEY,   -- mã bút toán sổ cái
  transfer_ref  TEXT NOT NULL UNIQUE,  -- mã giao dịch logic từ cổng API (mỗi bút toán 1 ref)
  sender_id     TEXT NOT NULL,         -- mã ví người gửi
  receiver_id   TEXT NOT NULL,         -- mã ví hoặc đối tác nhận
  amount_vnd    INTEGER NOT NULL,      -- số tiền VND, luôn dương
  channel_code  TEXT NOT NULL,         -- mã kênh gốc: 'p2p_app', 'qr_static', 'bank_napas', 'qr_v2'
  status        TEXT NOT NULL,         -- trạng thái sổ cái: 'posted' (đã hạch toán), 'pending' (treo), 'reversed' (đã hoàn), 'failed' (thất bại)
  posted_at_utc TEXT NOT NULL          -- thời điểm ghi sổ (UTC), 'YYYY-MM-DD HH:MM:SS'
);

INSERT INTO wallet_ledger (
  ledger_id, transfer_ref, sender_id, receiver_id, amount_vnd, channel_code, status, posted_at_utc
) VALUES
  ( 1, 'TR-1001', 'U01', 'U02',  200000, 'p2p_app',    'posted',   '2026-03-14 18:30:02'),
  ( 2, 'TR-1002', 'U03', 'U04',  500000, 'p2p_app',    'posted',   '2026-03-15 02:10:02'),
  ( 3, 'TR-1003', 'U05', 'M01',  150000, 'qr_static',  'posted',   '2026-03-15 03:00:47'),
  ( 4, 'TR-1004', 'U06', 'U07',  300000, 'p2p_app',    'posted',   '2026-03-15 05:00:02'),
  ( 5, 'TR-1005', 'U06', 'U07',  300000, 'p2p_app',    'posted',   '2026-03-15 05:01:22'),
  ( 6, 'TR-1006', 'U08', 'M02',  400000, 'qr_static',  'posted',   '2026-03-15 06:15:02'),
  ( 7, 'TR-1007', 'U09', 'B01', 1000000, 'bank_napas', 'failed',   '2026-03-15 07:00:03'),
  ( 8, 'TR-1008', 'U10', 'M03',  250000, 'qr_v2',      'posted',   '2026-03-15 08:20:02'),
  ( 9, 'TR-1009', 'U11', 'B02',  600000, 'bank_napas', 'pending',  '2026-03-15 09:00:01'),
  (10, 'TR-1010', 'U12', 'B03',  700000, 'bank_napas', 'reversed', '2026-03-15 10:05:00'),
  (11, 'TR-1013', 'U06', 'U07',  300000, 'p2p_app',    'posted',   '2026-03-15 09:30:02'),
  (12, 'TR-1011', 'U01', 'U03',  100000, 'p2p_app',    'posted',   '2026-03-15 17:15:02'),
  (13, 'TR-1012', 'U04', 'M01',  350000, 'qr_v2',      'posted',   '2026-03-16 02:00:00');

-- Bảng dashboard_daily_kpi: mỗi dòng là số tổng hợp theo ngày và nhóm kênh hiển thị trên dashboard vận hành (đang bị lỗi ETL).
CREATE TABLE dashboard_daily_kpi (
  kpi_date     TEXT NOT NULL,     -- ngày báo cáo hiển thị trên dashboard, dạng 'YYYY-MM-DD'
  report_group TEXT NOT NULL,     -- nhóm kênh báo cáo: 'legacy_p2p', 'in_app_p2p', 'merchant_qr', 'interbank'
  txn_count    INTEGER NOT NULL,  -- số giao dịch tổng hợp trên dashboard
  total_vnd    INTEGER NOT NULL,  -- tổng giá trị VND hiển thị trên dashboard
  PRIMARY KEY (kpi_date, report_group)
);

INSERT INTO dashboard_daily_kpi (kpi_date, report_group, txn_count, total_vnd) VALUES
  ('2026-03-14', 'legacy_p2p',  1,  200000),
  ('2026-03-14', 'in_app_p2p',  1,  200000),
  ('2026-03-15', 'legacy_p2p',  5, 1500000),
  ('2026-03-15', 'in_app_p2p',  5, 1500000),
  ('2026-03-15', 'merchant_qr', 2,  550000),
  ('2026-03-15', 'interbank',   2, 1300000);

-- Bài 1 (Kiểm tra field thiếu trong log API):
-- Tình huống: Trước khi gửi yêu cầu sửa API spec cho đội backend, bạn quét log api_transfer_events để liệt kê mọi dòng thiếu ít nhất một trường bắt buộc hoặc trường audit.
-- Bảng: api_transfer_events
-- Cột kết quả (đúng thứ tự):
--   - event_id
--   - transfer_ref
--   - api_status
--   - missing_currency = 1 nếu currency IS NULL, ngược lại 0
--   - missing_idempotency_key = 1 nếu idempotency_key IS NULL, ngược lại 0
--   - missing_error_code = 1 nếu api_status IN ('FAILED', 'TIMEOUT') AND error_code IS NULL, ngược lại 0
--   - missing_created_at = 1 nếu created_at IS NULL, ngược lại 0
--   - missing_updated_at = 1 nếu updated_at IS NULL, ngược lại 0
-- Điều kiện: chỉ giữ các dòng có ít nhất một cột missing_* bằng 1.
-- Sắp xếp: event_id tăng dần.


-- Bài 2 (Phát hiện giao dịch trùng do retry thiếu Idempotency-Key):
-- Tình huống: Tìm mọi cặp request trong api_transfer_events có khả năng là retry (cùng người gửi, người nhận, số tiền trong vòng 5 phút) và phân biệt retry an toàn có chung idempotency_key với retry nguy hiểm thiếu key.
-- Bảng: api_transfer_events
-- Cột kết quả (đúng thứ tự):
--   - first_event_id = event_id của dòng trước (a.event_id)
--   - second_event_id = event_id của dòng sau (b.event_id)
--   - first_ref = a.transfer_ref
--   - second_ref = b.transfer_ref
--   - sender_id = a.sender_id
--   - receiver_id = a.receiver_id
--   - amount_vnd = a.amount_vnd
--   - gap_seconds = số giây chênh lệch giữa b.created_at và a.created_at, kiểu INTEGER (dùng CAST(ROUND((julianday(b.created_at) - julianday(a.created_at)) * 86400) AS INTEGER))
--   - retry_type = 'SAFE_RETRY_WITH_KEY' nếu cả hai idempotency_key khác NULL và bằng nhau; 'SUSPECT_DUPLICATE_NO_KEY' nếu ít nhất một bên idempotency_key IS NULL; ngược lại 'DISTINCT_KEY_CHECK'
-- Điều kiện:
--   1) Tự nối api_transfer_events a và b với a.event_id < b.event_id
--   2) Cùng sender_id, receiver_id, amount_vnd
--   3) Cả a.created_at và b.created_at đều khác NULL
--   4) Thời gian cách nhau từ 0 đến 300 giây (gồm cả hai đầu, tính trên gap_seconds hoặc julianday)
-- Sắp xếp: first_event_id tăng dần, sau đó second_event_id tăng dần.


-- Bài 3 (Kiểm tra field mapping trạng thái API và sổ cái):
-- Tình huống: Đối chiếu trạng thái từng event trong api_transfer_events với trạng thái thực tế trong wallet_ledger theo quy tắc chuẩn (SUCCEEDED -> posted, PENDING -> pending, FAILED -> failed, TIMEOUT -> pending) để bắt enum lạ, bút toán bị thiếu hoặc lệch trạng thái.
-- Bảng: api_transfer_events, wallet_ledger
-- Cột kết quả (đúng thứ tự):
--   - event_id
--   - transfer_ref = e.transfer_ref
--   - api_status = e.api_status
--   - expected_ledger_status = 'posted' cho SUCCEEDED, 'pending' cho PENDING hoặc TIMEOUT, 'failed' cho FAILED, ngược lại 'UNMAPPED'
--   - ledger_status = l.status (NULL nếu không có dòng trong wallet_ledger)
--   - mapping_check = quy tắc theo đúng thứ tự:
--     - 'UNMAPPED_API_STATUS' nếu expected_ledger_status = 'UNMAPPED'
--     - 'MISSING_IN_LEDGER' nếu l.transfer_ref IS NULL
--     - 'OK' nếu expected_ledger_status = l.status
--     - 'STATUS_MISMATCH' cho trường hợp còn lại
-- Điều kiện: chỉ giữ các dòng có mapping_check != 'OK'.
-- Sắp xếp: event_id tăng dần.
-- Lưu ý: Dùng LEFT JOIN từ api_transfer_events sang wallet_ledger theo transfer_ref để không bỏ sót dòng bị mất ở sổ cái.


-- Bài 4 (Đối chiếu Dashboard vs Sổ cái — Bước 1: chênh lệch tổng theo ngày VN):
-- Tình huống: Lập bảng đối chiếu số giao dịch và tổng giá trị VND giữa dashboard_daily_kpi và wallet_ledger (chỉ tính status = 'posted') theo ngày nghiệp vụ Việt Nam (UTC+7).
-- Bảng: dashboard_daily_kpi, wallet_ledger
-- Cột kết quả (đúng thứ tự):
--   - biz_date = ngày nghiệp vụ 'YYYY-MM-DD' (từ UNION mọi kpi_date của dashboard_daily_kpi và date(posted_at_utc, '+7 hours') của các dòng posted trong wallet_ledger)
--   - dash_txn_count = tổng txn_count của dashboard trong ngày (0 nếu không có)
--   - dash_total_vnd = tổng total_vnd của dashboard trong ngày (0 nếu không có)
--   - ledger_posted_count = số dòng status = 'posted' trong sổ cái theo ngày VN (0 nếu không có)
--   - ledger_posted_vnd = tổng amount_vnd của các dòng posted đó (0 nếu không có)
--   - diff_count = dash_txn_count - ledger_posted_count
--   - diff_vnd = dash_total_vnd - ledger_posted_vnd
-- Điều kiện: mọi biz_date xuất hiện ở ít nhất một trong hai bảng.
-- Sắp xếp: biz_date tăng dần.


-- Bài 5 (Đối chiếu Dashboard vs Sổ cái — Bước 2: khoanh vùng 4 nguyên nhân gốc rễ):
-- Tình huống: Viết một truy vấn tổng hợp (dùng UNION ALL) đo lường số dòng và giá trị VND bị ảnh hưởng bởi từng lỗi ETL nghi ngờ trên wallet_ledger và channel_mapping.
-- Bảng: wallet_ledger, channel_mapping
-- Cột kết quả (đúng thứ tự):
--   - issue_type = đúng 4 nhãn sau:
--     - '1_tz_utc_vs_vn': dòng status = 'posted' có date(posted_at_utc) != date(posted_at_utc, '+7 hours')
--     - '2_non_posted_status': dòng có status IN ('pending', 'reversed') (bị lọt nếu ETL lọc status != 'failed')
--     - '3_unmapped_channel': dòng status = 'posted' không khớp dòng nào có is_active = 1 trong channel_mapping
--     - '4_join_fanout_dup': dòng status = 'posted' khớp nhiều hơn 1 dòng trong channel_mapping khi quên lọc is_active = 1
--   - affected_rows = số dòng ledger bị ảnh hưởng bởi từng lỗi
--   - impact_vnd = tổng giá trị VND tuyệt đối bị ảnh hưởng (riêng '4_join_fanout_dup' tính phần bị nhân thêm: (COUNT(cm.mapping_id) - 1) * l.amount_vnd)
-- Điều kiện: xuất đủ 4 dòng kết quả tương ứng 4 issue_type.
-- Sắp xếp: issue_type tăng dần.
-- Lưu ý: Với '1_tz_utc_vs_vn', đây là giá trị bị dịch chuyển giữa hai ngày (net toàn kỳ = 0). Kiểm tra xem '2_non_posted_status' + '4_join_fanout_dup' - '3_unmapped_channel' có khớp đúng tổng diff_vnd ở Bài 4 hay không.


-- Bài 6 (Báo cáo đối soát tổng hợp theo nhóm kênh với NULLIF và CASE):
-- Tình huống: Lập báo cáo tổng hợp chênh lệch theo từng report_group trên toàn kỳ để gửi đội data/product, có bảo vệ chia cho 0 và gắn nhãn mức độ nghiêm trọng.
-- Bảng: dashboard_daily_kpi, wallet_ledger, channel_mapping
-- Cột kết quả (đúng thứ tự):
--   - report_group = tên nhóm kênh từ UNION của dashboard_daily_kpi và sổ cái posted sau khi LEFT JOIN channel_mapping (điều kiện is_active = 1), dùng COALESCE(cm.report_group, 'UNMAPPED')
--   - dash_txn_count = tổng txn_count của dashboard cho nhóm đó (0 nếu không có)
--   - dash_total_vnd = tổng total_vnd của dashboard cho nhóm đó (0 nếu không có)
--   - ledger_posted_count = số dòng posted của sổ cái thuộc nhóm đó (0 nếu không có)
--   - ledger_posted_vnd = tổng amount_vnd posted của sổ cái thuộc nhóm đó (0 nếu không có)
--   - diff_vnd = dash_total_vnd - ledger_posted_vnd
--   - diff_pct = ROUND(100.0 * (dash_total_vnd - ledger_posted_vnd) / NULLIF(ledger_posted_vnd, 0), 2)
--   - severity = xét theo đúng thứ tự:
--     - 'MATCH' nếu diff_vnd = 0
--     - 'CRITICAL_NO_LEDGER_POSTED' nếu ledger_posted_vnd = 0 AND dash_total_vnd > 0
--     - 'CRITICAL_MISSING_IN_DASH' nếu dash_total_vnd = 0 AND ledger_posted_vnd > 0
--     - 'HIGH' nếu ABS(diff_pct) >= 5.0
--     - 'LOW' cho trường hợp còn lại
-- Điều kiện: chỉ tính dòng wallet_ledger có status = 'posted'; lấy mọi report_group xuất hiện ở ít nhất một trong hai phía.
-- Sắp xếp: report_group tăng dần (theo collation mặc định của SQLite).
-- Lưu ý: Câu truy vấn phải an toàn trên cả PostgreSQL (không báo lỗi division by zero khi ledger_posted_vnd = 0).
