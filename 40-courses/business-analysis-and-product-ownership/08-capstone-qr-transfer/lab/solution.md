# Lời giải Lab 08 (Capstone): Chuyển tiền bằng QR trong VZ Wallet

Đây là lời giải mẫu nhất quán theo case giả định **VZ Wallet**. Nhiều bài mở (Bài 1, 4, 6, 7, 8) có thể có cách diễn đạt khác miễn chặt chẽ về mặt logic, ranh giới trách nhiệm và an toàn sổ cái.

## Bài 1: Discovery và Framing từ một câu yêu cầu

### 1. Discovery & Framing Brief

- **Business Goal (giả định VZ Wallet):** Trong 90 ngày đầu sau launch, tăng tỷ lệ người dùng hoạt động hằng tháng thực hiện chuyển tiền P2P thành công từ số baseline hiện tại thêm 15% và giảm thời gian thao tác trung bình mỗi giao dịch chuyển tiền P2P nội bộ so với nhập số điện thoại thủ công. *(Không nhắc tên công nghệ cụ thể trong mục tiêu kinh doanh ở cấp chiến lược).*
- **In-Scope (Release 1 - 6 tuần):** Chuyển tiền P2P nội bộ giữa hai ví VZ Wallet bằng quét mã QR tĩnh hoặc động qua camera; hiển thị tên người nhận (che một phần), kiểm tra hạn mức/OTP step-up theo chính sách giả định, chống trùng bằng `Idempotency-Key`, xử lý `PENDING_UNKNOWN`, audit log và đối soát EOD, runbook CSKH.
- **Out-of-Scope (Release 1):** Quét QR liên ngân hàng / cross-merchant đa mạng, thanh toán thẻ tín dụng qua QR, chia hóa đơn nhóm, tùy biến giao diện khung QR, hoàn tiền tự động một chạm trên app.
- **3 rủi ro lớn nhất:**
  1. *Trừ tiền hai lần / lệch sổ cái:* timeout mạng khi hạch toán lõi mà thiếu `Idempotency-Key` hoặc thiếu trạng thái `PENDING_UNKNOWN`.
  2. *Gian lận / chuyển nhầm:* mã QR bị sửa số tiền hoặc khách chuyển nhầm người nhận do thiếu bước hiển thị tên xác nhận và kiểm soát OTP.
  3. *Trễ deadline do scope creep:* stakeholder đòi ghép QR liên ngân hàng phụ thuộc đối tác ngoài vào cùng 6 tuần cố định.

### 2. Bảng RACI (mỗi dòng đúng một A)

| Đầu việc | PO | BA | PM | Risk / Compliance | Tech Lead | Finance / Ops |
|---|---|---|---|---|---|---|
| Chốt phạm vi MVP Release 1 | A | R | C | C | C | I |
| Duyệt trần hạn mức và điều kiện OTP step-up | C | R | I | A | C | I |
| Thiết kế API contract & `Idempotency-Key` | I | C | I | C | A/R | I |
| Chốt quy tắc đối soát cuối ngày (EOD) | I | R | I | C | C | A |
| Kế hoạch đào tạo CSKH và lịch go-live | I | R (nội dung) | A | I | I | C |

### 3. Top 8 câu hỏi Discovery

| # | Câu hỏi | Hỏi ai | Thay đổi quyết định gì? |
|---|---|---|---|
| 1 | Bản 1 chỉ phục vụ P2P nội bộ ví hay bắt buộc quét QR ngân hàng khác? | Sponsor / PO | Quyết định kiến trúc tích hợp và có khả thi trong 6 tuần không |
| 2 | Mục tiêu thật sự là tăng tần suất chuyển tiền, giảm thao tác sai, hay mở rộng thanh toán quầy? | Sponsor / Marketing | Quyết định North Star Metric và story nào vào MVP |
| 3 | Định dạng mã QR nào đang dùng / cần hỗ trợ (tĩnh không kèm tiền, động có kèm tiền, có hạn dùng không)? | Tech Lead / Security | Quyết định luồng parse, xác thực chữ ký và xử lý hết hạn |
| 4 | Chính sách hạn mức theo hạng ví và ngưỡng kích hoạt OTP step-up hiện hành của VZ Wallet là gì? | Risk / Compliance | Quyết định rule kiểm tra trước hạch toán và bước `AWAITING_OTP` |
| 5 | Hệ thống lõi hạch toán có hỗ trợ `Idempotency-Key` sẵn không, hay phải thêm tầng kiểm soát? | Tech Lead | Ước lượng effort lõi và thiết kế retry an toàn |
| 6 | SLA tra soát giao dịch treo (`PENDING_UNKNOWN`) và giờ chốt sổ đối soát cuối ngày (cut-off UTC) là lúc nào? | Finance / Ops | Xác định cơ chế job quét bù, rule EOD và SLA thông báo khách |
| 7 | Khiếu nại QR sai người nhận / lừa đảo xử lý thế nào (CSKH cần xem field nào)? | CSKH | Quyết định trường dữ liệu audit/tra cứu tối thiểu cho bản 1 |
| 8 | Có ràng buộc kiểm toán hoặc lưu trữ log tối thiểu bao lâu trước khi được go-live? | Compliance / Legal | Xác định NFR Gate bắt buộc trước release |

## Bài 2: Phân loại Requirement và Decision Owners

| # | Hạng mục | Loại IIBA | Nguồn ràng buộc chính | Ai quyết định cuối (A) |
|---|---|---|---|---|
| 1 | Hạn mức chuyển QR/ngày theo hạng ví | F | Compliance/Risk (trần) + Business (gói dưới trần) | Head of Risk / Compliance (trần) |
| 2 | OTP step-up vượt ngưỡng rủi ro | F + NF (bảo mật) | Compliance/Risk | Head of Risk / Compliance |
| 3 | Xử lý `PENDING_UNKNOWN` / timeout recovery | F + NF (độ tin cậy) | Hệ thống/Ops | Tech Lead (cơ chế) / Head of Ops (SLA)* |
| 4 | Đối soát cuối ngày (EOD) | F + NF (toàn vẹn dữ liệu) | Compliance/Tài chính + Ops | Finance / Chief Accountant |
| 5 | Giải mã QR, kiểm chữ ký & hạn dùng | F | Hệ thống/Bảo mật | Tech Lead (Security được C) |
| 6 | Quyền camera & hướng dẫn bật lại | F | Business (UX) | PO |
| 7 | Đào tạo CSKH trước go-live | T | Ops | Head of Ops / CSKH |
| 8 | Audit log bất biến theo thời hạn lưu | NF (kiểm toán) | Compliance/Kiểm toán | Compliance / Legal |

*\*Ghi chú RACI:* tách rõ 2 dòng nhỏ nếu cần: dòng *cơ chế retry/state* do Tech Lead giữ A, dòng *SLA thông báo & tra soát tay* do Head of Ops giữ A. Không gán hai A trên cùng một đầu việc.

**Chuẩn bị trước cuộc họp Marketing vs Risk về bỏ OTP:**
- Không đứng về bên nào bằng cảm tính. Đưa ra 4 dữ liệu: (1) tỷ lệ rớt hiện tại đúng ở bước OTP của luồng chuyển tiền P2P cũ, (2) phân bố giá trị giao dịch và tỷ lệ giao dịch nhỏ với người nhận quen, (3) ước tính thiệt hại gian lận/chargeback nếu hạ rào, (4) phương án thay thế đảm bảo **mức an toàn tương đương** (ví dụ risk-based step-up hoặc sinh trắc học đã liên kết thiết bị, **nếu** Risk/Compliance chấp thuận). Quyền chốt A vẫn thuộc Compliance/Risk.

## Bài 3: Luồng End-to-End và State Modeling

### 1. Bảng chuyển trạng thái (State Transition Table)

| Trạng thái hiện tại | Trigger / Sự kiện | Điều kiện | Trạng thái kế tiếp | Hành động UI / Hệ thống / Ops |
|---|---|---|---|---|
| *(mới)* | Quét QR & gọi quote | QR hợp lệ, chưa hết hạn, chữ ký đúng | `INITIATED` | Hiển thị tên người nhận (che 1 phần), số tiền, phí |
| `INITIATED` | User bấm Xác nhận | Số dư đủ, trong hạn mức, cần OTP step-up | `AWAITING_OTP` | Tạo `otp_challenge_id`, gửi OTP |
| `INITIATED` | User bấm Xác nhận | Số dư đủ, trong hạn mức, không cần OTP | `SUBMITTED` | Sinh `Idempotency-Key`, gọi lõi hạch toán |
| `AWAITING_OTP` | User nhập đúng OTP | Challenge chưa hết hạn, chưa quá số lần sai | `SUBMITTED` | Sinh `Idempotency-Key`, gọi lõi hạch toán |
| `AWAITING_OTP` | Hủy / hết hạn / sai OTP quá số lần | - | `FAILED` | Không trừ tiền; ghi lý do lỗi `OTP_*` |
| `SUBMITTED` | Lõi trả xác nhận thành công | - | `SUCCEEDED` | Lưu bút toán, gửi push cho hai bên, cho phép xem biên lai |
| `SUBMITTED` | Lõi trả từ chối rõ ràng (nghiệp vụ) | Chắc chắn lõi chưa trừ tiền | `FAILED` | Hiển thị lý do cụ thể (`INSUFFICIENT_BALANCE`, `LIMIT_EXCEEDED`) |
| `SUBMITTED` | Mạng timeout / HTTP 5xx mơ hồ | Không biết lõi đã trừ chưa | `PENDING_UNKNOWN` | **Không báo thất bại**, hiển thị "Đang xử lý", khóa nút tạo lệnh mới trùng, xếp hàng job polling/reconcile |
| `PENDING_UNKNOWN` | Job truy vấn lõi thấy đã ghi nợ | Khớp `transfer_id` / `Idempotency-Key` | `SUCCEEDED` | Cập nhật trạng thái, gửi push xác nhận |
| `PENDING_UNKNOWN` | Job truy vấn lõi xác nhận không có lệnh sau SLA | Đã đối soát chắc chắn | `FAILED` | Đóng lệnh, thông báo khách thực hiện lại an toàn |
| `SUCCEEDED` / `PENDING_UNKNOWN` | Đối soát EOD phát hiện sai lệch | Có ngoại lệ sổ cái được Finance duyệt | `REVERSED_OR_ADJUSTED` | Tạo bút toán đảo/điều chỉnh có audit log, không xóa/sửa đè bản ghi gốc |

### 2. Năm edge case

1. **QR đã hết hạn:** chặn ngay ở bước parse/quote trước khi tới `INITIATED`; trả `error_code: QR_EXPIRED`, hiển thị nút "Quét lại mã mới".
2. **Số tiền bị sửa đổi (`tampered amount`):** kiểm tra lại chữ ký/hash phía server và so khớp `amount` với `quote_id` gốc ở bước submit; nếu lệch thì từ chối (`QR_SIGNATURE_INVALID` hoặc `QUOTE_AMOUNT_MISMATCH`), ghi cảnh báo bảo mật.
3. **Số dư ví không đủ:** kiểm tra trước ở bước submit và khóa kiểm tra lại nguyên tử (atomic) trong lõi; trả `FAILED` kèm `INSUFFICIENT_BALANCE`, không tạo bút toán nợ âm.
4. **Từ chối quyền camera:** hiển thị màn hướng dẫn rõ ràng kèm nút mở cài đặt ứng dụng và đường dẫn quay về chuyển tiền bằng số điện thoại (fallback để không mất giao dịch).
5. **Timeout retry:** giữ nguyên `Idempotency-Key` của lần bấm đó ở trạng thái `PENDING_UNKNOWN`, chặn tạo lệnh mới bằng khóa mới cho tới khi truy vấn xong. Nếu client gửi lại cùng khóa trong cửa sổ giữ khóa (ví dụ 24h theo mô hình Stripe API v1), backend trả đúng bản ghi cũ, tuyệt đối không trừ lần hai.

## Bài 4: Vertical Slice, Story Map và Backlog sẵn sàng

### 1. Story Map (tóm tắt theo 5 hoạt động ngang)

| 1. Khởi tạo & Quét | 2. Kiểm tra & Xác nhận | 3. Xác thực & Chuyển | 4. Kết quả & Lịch sử | 5. Hỗ trợ & Đối soát |
|---|---|---|---|---|
| **R1 MVP:** Quét QR tĩnh/động nội bộ bằng camera; xử lý từ chối camera | **R1 MVP:** Parse & validate chữ ký/hạn QR; hiện tên người nhận (che 1 phần) + số tiền + phí | **R1 MVP:** Check hạn mức + OTP step-up; gọi hạch toán kèm `Idempotency-Key` | **R1 MVP:** Biên lai `SUCCEEDED`, thông báo lỗi rõ, màn "Đang xử lý" cho `PENDING_UNKNOWN`, lịch sử giao dịch | **R1 MVP:** Audit log bất biến, đối soát EOD cơ bản, màn tra cứu tối thiểu + runbook CSKH |
| **R2:** Chọn ảnh QR từ thư viện; tạo QR cá nhân có sẵn số tiền; gợi ý gần đây | **R2:** Quét QR liên ngân hàng (sau hợp đồng đối tác) | **R2:** Risk-based adaptive auth bằng sinh trắc học đã liên kết | **R2:** Lưu/chia sẻ ảnh QR đẹp, xuất sao kê PDF | **R2:** Công cụ tự động hòa giải ngoại lệ & dashboard real-time Ops |

### 2. Sáu User Story đạt INVEST (Release 1)

1. Là người gửi, tôi muốn quét mã QR nội bộ của người nhận và kiểm tra tên (che một phần), số tiền, phí trước khi xác nhận, để tránh chuyển nhầm người hoặc sai tiền.
2. Là hệ thống kiểm soát rủi ro, tôi muốn yêu cầu xác thực OTP step-up khi giao dịch QR vượt ngưỡng rủi ro hoặc người nhận mới và chặn khi vượt hạn mức ngày, để bảo vệ tài khoản người dùng.
3. Là người gửi, tôi muốn khi mạng bị timeout và app gửi lại lệnh với cùng khóa chống trùng thì tôi không bao giờ bị trừ tiền hai lần và luôn thấy đúng trạng thái `PENDING_UNKNOWN`, để yên tâm khi chuyển tiền.
4. Là người gửi và người nhận, tôi muốn nhận thông báo và xem lại lịch sử giao dịch QR kèm mã tham chiếu ngay sau khi giao dịch hoàn tất, để đối chứng nhanh khi cần.
5. Là nhân viên CSKH, tôi muốn tra cứu được trạng thái chi tiết, `trace_id` và mốc thời gian UTC của một giao dịch QR theo mã giao dịch, để trả lời khiếu nại khách hàng trong SLA.
6. Là chuyên viên Finance/Ops, tôi muốn hệ thống xuất báo cáo đối soát cuối ngày và cảnh báo mọi bản ghi lệch giữa lệnh QR và sổ cái (kèm audit log bất biến), để chốt sổ chính xác hằng ngày.

*(Lưu ý kiểm tra INVEST: mỗi story đều cắt dọc mang lại giá trị cho một đối tượng rõ, ước lượng được, nhỏ đủ vừa sprint và kiểm được bằng AC.)*

### 3. Acceptance Criteria dạng Gherkin cho story cốt lõi

```gherkin
Feature: Chuyển tiền QR nội bộ VZ Wallet

  Rule: Happy path - giao dịch hợp lệ dưới ngưỡng OTP
    Scenario: Chuyển thành công trong hạn mức ngày
      Given ví người gửi "W1001" có số dư 500000 VND và còn đủ hạn mức ngày
      And mã QR động của ví "W2045" có số tiền 150000 VND, chưa hết hạn, chữ ký hợp lệ
      And giao dịch không thuộc diện yêu cầu OTP step-up
      When người gửi xác nhận với Idempotency-Key "uuid-001"
      Then hệ thống trả HTTP 200 với status "SUCCEEDED" và có transfer_id
      And số dư ví "W1001" còn 350000 VND và ví "W2045" tăng 150000 VND
      And audit log lưu sự kiện kèm trace_id và thời gian UTC

  Rule: Negative/Boundary - chặn mã QR hết hạn hoặc vượt hạn mức
    Scenario Outline: Từ chối lệnh trước khi ghi nợ
      Given ví "W1001" có số dư 500000 VND, mã QR có trạng thái <qr_state> và tổng đã chuyển trong ngày là <used_today> VND
      And hạn mức ngày giả định của hạng ví là 2000000 VND
      When người gửi yêu cầu chuyển <amount> VND
      Then hệ thống từ chối với HTTP <http_code> và error_code "<err_code>"
      And số dư ví "W1001" không thay đổi

      Examples:
        | qr_state | used_today | amount  | http_code | err_code       |
        | expired  | 0          | 150000  | 422       | QR_EXPIRED     |
        | valid    | 1900000    | 150000  | 422       | LIMIT_EXCEEDED |

  Rule: An toàn mạng - timeout và retry idempotent
    Scenario: Lỗi timeout trả PENDING_UNKNOWN và retry cùng khóa không trừ tiền đôi
      Given ví "W1001" có số dư 500000 VND
      When client gửi lệnh 150000 VND tới "W2045" với Idempotency-Key "uuid-002" nhưng lõi timeout
      Then hệ thống trả HTTP 202 với status "PENDING_UNKNOWN" và error_code "LEDGER_TIMEOUT_RECONCILING"
      When client gửi lại request y hệt với Idempotency-Key "uuid-002" trong vòng 24 giờ
      Then hệ thống trả cùng transfer_id và không phát sinh lệnh ghi nợ thứ hai
```

## Bài 5: Kiểm tra API Contract và Data Readiness

### 1. Bảy lỗi / thiếu sót trong bản nháp

1. **Thiếu `Idempotency-Key` header:** retry khi timeout có nguy cơ trừ tiền hai lần (chưa có chính sách giữ khóa và chặn lệch tham số).
2. **`amount` dùng số thực (`150000.0`) và thiếu `currency`:** dễ sai lệch dấu phẩy động khi mở rộng đa tiền tệ; cần số nguyên minor unit + ISO-4217 (`"VND"`).
3. **Thiếu `fee_amount`:** không đối soát được chênh lệch giữa tổng trừ ví gửi và tổng cộng ví nhận.
4. **Thiếu `qr_expires_at` / `quote_id` đã xác thực phía server:** tin vào raw `qr_data` client gửi lên dễ bị sửa số tiền (`tampered amount`) hoặc replay mã hết hạn.
5. **`created_at` không dùng ISO-8601 UTC (`"30/12/2026 15:15:30"`):** mơ hồ định dạng ngày/tháng và lệch múi giờ khi đối soát.
6. **`status: "ok"` mơ hồ:** không dùng enum chuẩn (`INITIATED`, `AWAITING_OTP`, `SUBMITTED`, `SUCCEEDED`, `FAILED`, `PENDING_UNKNOWN`).
7. **Thiếu `error_code` máy đọc được và `trace_id`:** QA, CSKH và hệ thống quan sát khó khoanh vùng sự cố khi khách gọi khiếu nại. *(Thêm lưu ý OpenAPI 3.1/3.2: mọi field cho phép null như `otp_challenge_id` phải dùng `type: ["string", "null"]` theo JSON Schema Draft 2020-12).*

### 2. Mẫu Contract đã chuẩn hóa

- Header: `Idempotency-Key: 9b1deb4d-3b7d-4bad-9bdd-2b0d7b3dcb6d` (UUID v4, <= 255 ký tự, không chứa PII; giữ tối thiểu 24 giờ theo mẫu Stripe API v1; reuse cùng khóa nhưng khác payload phải trả lỗi từ chối).
- Request:

```json
{
  "quote_id": "qt_01JG8X9K2M",
  "from_wallet_id": "W1001",
  "to_wallet_id": "W2045",
  "amount": 150000,
  "currency": "VND",
  "fee_amount": 0,
  "qr_expires_at": "2026-12-30T08:20:00Z",
  "otp_challenge_id": null,
  "client_created_at": "2026-12-30T08:15:30Z"
}
```

- Response `SUCCEEDED` (`200 OK`):

```json
{
  "transfer_id": "tr_01JG8X9P4R",
  "status": "SUCCEEDED",
  "amount": 150000,
  "fee_amount": 0,
  "currency": "VND",
  "error_code": null,
  "trace_id": "trace-7c3e9a21",
  "created_at": "2026-12-30T08:15:31Z",
  "completed_at": "2026-12-30T08:15:32Z"
}
```

- Response `PENDING_UNKNOWN` (`202 Accepted`):

```json
{
  "transfer_id": "tr_01JG8X9P4R",
  "status": "PENDING_UNKNOWN",
  "error_code": "LEDGER_TIMEOUT_RECONCILING",
  "trace_id": "trace-7c3e9a21",
  "next_poll_after_seconds": 5,
  "created_at": "2026-12-30T08:15:31Z"
}
```

### 3. Ba bất biến đối soát EOD & kiểm tra SQL

1. **Cân bằng ghi sổ kép:** với mọi `transfer_id` ở trạng thái `SUCCEEDED`, trên toàn bộ sổ cái ghi sổ kép thì `SUM(debit) = SUM(credit)` (chênh lệch = `0`, trong đó `fee_amount` được ghi có vào tài khoản doanh thu phí); còn ở mức ví người dùng thì `sender_wallet_debit = recipient_wallet_credit + fee_amount`.
2. **Không trùng lặp `Idempotency-Key` đã hạch toán:** với mỗi `(from_wallet_id, idempotency_key)` trong cửa sổ lưu khóa (`WHERE idempotency_key IS NOT NULL` nếu bảng dùng chung với luồng cũ), chỉ có tối đa `1` bản ghi lệnh gốc trong bảng chuyển tiền (dùng `GROUP BY ... HAVING COUNT(*) > 1`).
3. **Không tồn đọng giao dịch mồ côi sau cut-off:** đếm số lệnh ở trạng thái `PENDING_UNKNOWN` có `created_at` cũ hơn ngưỡng SLA (cần trả về `0` hoặc mọi dòng còn lại phải nằm trong danh sách ticket ngoại lệ của Ops).

## Bài 6: Cắt Scope dưới áp lực deadline cố định

### 1. Tính điểm RICE (`Effort` thống nhất theo đơn vị tuần)

| # | Hạng mục | Reach | Impact | Confidence | Effort (tuần) | Điểm RICE |
|---|---|---|---|---|---|---|
| 6 | Tạo mã QR cá nhân kèm sẵn số tiền | 40,000 | 2 | 0.8 | 0.7 | **91,429** (`64,000 / 0.7`) |
| 10 | Chuyển QR liên ngân hàng (đối tác ngoài) | 60,000 | 3 | 0.5 | 1.5 | **60,000** (`90,000 / 1.5`) |
| 7 | Lưu và chia sẻ ảnh mã QR | 30,000 | 1 | 0.8 | 0.5 | **48,000** (`24,000 / 0.5`) |
| 8 | Chọn ảnh QR từ thư viện ảnh | 15,000 | 1 | 0.8 | 0.7 | **17,143** (`12,000 / 0.7`) |
| 9 | Người nhận QR gần đây & gợi ý nhanh | 18,000 | 0.5 | 0.5 | 0.5 | **9,000** (`4,500 / 0.5`) |
| 11 | Tùy biến khung/màu QR lễ hội | 12,000 | 0.25 | 0.5 | 0.5 | **3,000** (`1,500 / 0.5`) |

### 2. Phân loại MoSCoW trên năng lực `6.0` tuần (bỏ `2.0` tuần dôi)

| Tầng MoSCoW | Các hạng mục | Effort (tuần) | Tỷ trọng / 6.0 tuần | Chuẩn tham chiếu DSDM |
|---|---|---|---|---|
| **Must Have** | #1 (0.9) + #2 (0.7) + #3 (0.9) + #4 (0.6) + #5 (0.5) | **3.6** | **60.0%** | <= 60% |
| **Should Have** | #6 (0.7) + #7 (0.5) | **1.2** | **20.0%** | ~20% |
| **Could Have** | #8 (0.7) + #9 (0.5) | **1.2** | **20.0%** | ~20% (vùng đệm cắt đầu tiên) |
| **Won't Have this time** | #10 (1.5 - dời Release 2) + #11 (0.5 - Kill/backlog thấp) | **2.0** | *(ngoài effort R1)* | Không tính vào R1 |

Tổng R1 = `3.6 + 1.2 + 1.2 = 6.0` tuần; Tổng backlog gốc = `6.0 + 2.0 = 8.0` tuần.

### 3. Giải thích trade-off then chốt

- **Vì sao dời #10 dù điểm RICE `60,000` > #7 (`48,000`)?** RICE là điểm hỗ trợ, không tính trực tiếp *rủi ro phụ thuộc bên ngoài dưới deadline cứng*. #10 có Confidence thấp (50%) do chưa chốt hợp đồng/SLA đối tác ngân hàng, nếu nhét vào 6 tuần cố định sẽ làm vỡ cả toàn bộ release. #7 là nội bộ 100%, Confidence 80%, không tạo rủi ro kéo lùi ngày ra mắt.
- **Vì sao tuyệt đối không cắt #3 (0.9) và #4 (0.6) để đổi lấy #10 (1.5)?** Tổng `0.9 + 0.6 = 1.5` tuần chỉ bằng nhau trên bảng excel. Bỏ #3 gây nguy cơ trừ tiền hai lần mỗi khi rớt mạng; bỏ #4 làm mù sổ cái và mất bằng chứng kiểm toán. Một tính năng chuyển tiền không có idempotency và đối soát là **chưa đạt ngưỡng an toàn để mở cho người dùng thật**.

### 4. Memo gửi stakeholder nội bộ

> **Chủ đề:** Chốt phạm vi Release 1 (6 tuần) tính năng chuyển tiền bằng QR trên VZ Wallet
>
> Anh/chị thân mến,
>
> Tổng backlog đề xuất hiện là 8.0 tuần effort trong khi ngày ra mắt cố định là 6.0 tuần (dôi 2.0 tuần). Để giữ đúng tiến độ mà không đánh đổi an toàn tiền khách hàng, team sản phẩm đề xuất phương án **Must 3.6 tuần (60%) / Should 1.2 tuần (20%) / Could 1.2 tuần (20%)**:
>
> - **Giữ nguyên 100% ở R1:** luồng chuyển QR P2P nội bộ, kiểm soát hạn mức/OTP, `Idempotency-Key` & xử lý `PENDING_UNKNOWN`, audit log, đối soát EOD và runbook CSKH (3.6 tuần); kèm tạo QR cá nhân, chia sẻ ảnh (1.2 tuần) và vùng đệm Could chọn ảnh thư viện/gợi ý gần đây (1.2 tuần).
> - **Dời sang Release 2:** QR liên ngân hàng (1.5 tuần, RICE 60,000 nhưng Confidence chỉ 50% do phụ thuộc hợp đồng đối tác). Điều kiện kích hoạt R2: hợp đồng/SLA và sandbox đối tác sẵn sàng, cộng số liệu R1 đạt guardrail.
> - **Loại bỏ (Kill):** tùy biến khung QR lễ hội (0.5 tuần, RICE 3,000, không tạo giá trị lõi).
>
> Chúng ta không cắt idempotency hay đối soát để nhét thêm tính năng vì rủi ro trừ tiền đôi và lệch sổ cái vượt xa lợi ích ra mắt sớm. Nhờ anh/chị xác nhận chốt phương án này trong ngày để team khóa sprint.

## Bài 7: Checklist sẵn sàng Release và Kế hoạch Rollout

1. **Definition of Done (DoD):**
   - Tất cả Gherkin AC (happy path, boundary, `PENDING_UNKNOWN`/retry) có test tự động pass trên staging.
   - Code đã qua peer review, CI pass, không còn bug mức nghiêm trọng/cao mở.
   - OpenAPI spec cập nhật đúng với mã thực tế (kể cả schema lỗi và `error_code`).
   - Tài liệu log/dashboard và alert đã gắn đúng `trace_id`.
2. **NFR Gate:**
   - Hiệu năng: đạt ngưỡng tải mục tiêu của VZ Wallet trên môi trường staging (ví dụ p95 < ngưỡng quy định nội bộ khi mô phỏng giờ cao điểm).
   - Bảo mật: kiểm tra chữ ký/hạn QR, không ghi PII/OTP/token vào log, đã qua checklist kiểm thử bảo mật cơ bản.
   - Toàn vẹn & Khôi phục: bài test giả lập timeout giữa chừng xác nhận `0` trường hợp trừ tiền đôi khi retry cùng `Idempotency-Key`, đối soát EOD trên dữ liệu giả lập lệch `0` đồng.
3. **Transition Checklist:**
   - Hoàn thành đào tạo CSKH hiện tại và ban hành runbook tra cứu giao dịch treo (`PENDING_UNKNOWN`) + kịch bản trả lời khiếu nại.
   - Ops & Finance chạy thử một chu kỳ đối soát EOD giả lập và xác nhận kênh cảnh báo khi có ngoại lệ.
   - Chuẩn bị thông báo ngắn trong app cho người dùng về tính năng mới và nút fallback sang chuyển tiền bằng số điện thoại.
4. **Staged Rollout & Rollback Criteria:**
   - Bật feature flag theo nấc: `Nội bộ (dogfooding) -> 5% user -> 25% user -> 100% user` (giữ mỗi nấc qua ít nhất 1 chu kỳ đối soát EOD sạch).
   - **Ngưỡng kích hoạt rollback / tắt feature flag ngay lập tức (giả định VZ Wallet):**
     1. Phát hiện `>= 1` giao dịch bị trừ tiền hai lần hoặc lệch đối soát không giải thích được trong chu kỳ EOD.
     2. Tỷ lệ lỗi hệ thống 5xx hoặc `PENDING_UNKNOWN` kẹt quá SLA vượt ngưỡng `1%` trong 15 phút liên tiếp.
     3. Lỗi bảo mật liên quan tới sửa đổi payload QR hoặc vượt rào OTP step-up.

## Bài 8: Product Metrics và Kế hoạch đánh giá 30 ngày sau launch

### 1. North Star Metric & đóng góp của QR

- **North Star Metric (ví điện tử):** *Số giao dịch chuyển tiền / thanh toán hoàn tất thành công mỗi tháng trên mỗi người dùng hoạt động* (hoặc *Weekly Active Transacting Users hoàn tất >= 1 giao dịch thành công*). Đây là chỉ số phản ánh **giá trị thật**, khác với vanity metric như lượt tải app hay số lần mở camera.
- **Đóng góp của QR transfer:** giảm ma sát bắt đầu giao dịch khi đứng trước người nhận -> tăng tỷ lệ hoàn tất và tần suất chuyển tiền lặp lại.

### 2. Bốn Input Metrics (theo 4 chiều Amplitude)

| Chiều | Input Metric | Ý nghĩa hành động |
|---|---|---|
| **Breadth** (độ rộng) | % người dùng chuyển tiền P2P hoạt động thử quét QR thành công lần đầu | Đo mức độ tiếp nhận (adoption) của tính năng |
| **Depth** (độ sâu) | Tỷ trọng số giao dịch bằng QR trên tổng giao dịch chuyển tiền P2P của nhóm người dùng đã thử | Đo xem QR có thay thế thật thao tác thủ công hay chỉ dùng 1 lần cho biết |
| **Frequency** (tần suất) | Số giao dịch QR thành công trung bình/người dùng QR/tháng | Đo thói quen sử dụng lặp lại |
| **Efficiency** (độ mượt) | Tỷ lệ hoàn tất từ bước `Quét QR hợp lệ -> SUCCEEDED` và thời gian trung vị hoàn tất giao dịch | Phát hiện điểm rơi ở camera, parse QR hay bước OTP |

### 3. Bốn Guardrail Metrics

1. **Tỷ lệ giao dịch trừ tiền trùng (duplicate debit rate):** mục tiêu bắt buộc = `0%`.
2. **Độ lệch đối soát cuối ngày (EOD mismatch):** mục tiêu bắt buộc = `0` đồng không giải thích được.
3. **Tỷ lệ `PENDING_UNKNOWN` quá SLA tra soát:** giữ dưới ngưỡng nội bộ giả định (ví dụ `< 0.2%`).
4. **Tỷ lệ khiếu nại gian lận / chuyển nhầm trên 10,000 giao dịch QR:** không được cao hơn baseline của luồng P2P hiện tại.

### 4. Ngưỡng ra quyết định sau 30 ngày (giả định VZ Wallet)

| Trạng thái | Tín hiệu dữ liệu 30 ngày | Hành động |
|---|---|---|
| **Scale** | Mọi guardrail xanh (0 trùng, 0 lệch EOD); Breadth & Efficiency đạt mục tiêu; Depth/Frequency tăng qua 4 tuần liên tiếp | Mở rộng 100% người dùng và đưa hạng mục Should/R2 (như QR liên ngân hàng khi hợp đồng xong) vào roadmap |
| **Iterate** | Guardrail xanh, nhưng funnel rơi mạnh ở một bước cụ thể (ví dụ từ chối camera hoặc bước OTP) khiến Efficiency/Depth dưới mục tiêu | Giữ rollout, đào sâu dữ liệu từng bước + phỏng vấn nhanh người dùng rơi để sửa UX; tuyệt đối không tự ý gỡ OTP khi chưa qua Risk |
| **Pause / Rollback** | Vi phạm bất kỳ guardrail đỏ nào (phát hiện trừ tiền đôi, lệch đối soát, lỗ hổng bảo mật QR hoặc `PENDING_UNKNOWN` tăng vọt) | Tắt feature flag chuyển QR ngay (fallback về chuyển số điện thoại), đóng băng thay đổi mới, xử lý đối soát/hoàn tiền và post-mortem |
