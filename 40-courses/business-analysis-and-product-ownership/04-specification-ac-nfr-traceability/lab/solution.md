# Lời giải Lab 04: Đặc tả, AC, NFR và traceability

Các bài 1, 2, 4, 5, 6 có nhiều cách diễn đạt hợp lệ. Lời giải dưới đây là bản mẫu chặt chẽ theo lý thuyết bài học; câu trả lời khác vẫn đúng nếu đầy đủ logic và kiểm chứng được.

## Bài 1: Kiểm tra 5 user story theo INVEST

| # | Vi phạm chính | Lý do | Cách viết lại gợi ý |
|---|---|---|---|
| 1 | **V** (Valuable), phần nào **I** (Independent) | Tạo bảng và index là task kỹ thuật, không tự mang lại giá trị đo được cho người dùng hoặc CSKH | Đưa thành task kỹ thuật nằm dưới story mang giá trị, ví dụ: "Là người dùng, tôi muốn xem lịch sử 50 giao dịch chuyển tiền gần nhất để xác nhận tiền đã đi" |
| 2 | **S** (Small), **E** (Estimable), **I** (Independent) | Gộp quá nhiều năng lực (P2P, nạp, rút, hóa đơn, báo cáo) thành một epic khổng lồ, không thể làm xong trong một sprint và khó ước lượng chính xác | Tách thành các story độc lập theo lát cắt nhỏ: (a) chuyển tiền P2P bằng số điện thoại, (b) nạp tiền từ ngân hàng liên kết, (c) xem lịch sử giao dịch theo tháng |
| 3 | **T** (Testable), **E** (Estimable) | "Đẹp, mượt, chuyên nghiệp" là cảm tính, mỗi người hiểu một khác, không viết được test đạt/không đạt | Tách thành AC cụ thể hoặc tiêu chuẩn UI/design system, ví dụ: "Là người dùng, tôi muốn xác nhận chuyển tiền trên một màn hình tóm tắt rõ người nhận, số tiền và phí để tránh chuyển nhầm" kèm AC hiển thị tên đã che, tổng tiền và nút Hủy/Xác nhận |
| 4 | **N** (Negotiable - khóa công nghệ sớm), **E** (Estimable), **T** (Testable) | Chưa rõ dữ liệu đầu vào, ngưỡng chặn hay cách đo hiệu quả; ép giải pháp "AI mới nhất" trước khi làm rõ vấn đề | Viết lại theo nhu cầu và để mở giải pháp: "Là Risk analyst, tôi muốn hệ thống gắn cờ hoặc chặn giao dịch có dấu hiệu bất thường theo bộ quy tắc rủi ro để giảm gian lận" (có thể bắt đầu bằng rule engine rồi nâng cấp dần) |
| 5 | **N** (Negotiable), **I** (Independent) | Khóa chặt chi tiết UI (màu cam, 280px, Roboto 16px) vào story và tạo phụ thuộc ngược vô lý giữa nhập số tiền và xác nhận OTP | Bỏ thông số layout sang file thiết kế Figma/design system; viết thành story độc lập: "Là người dùng, tôi muốn nhập OTP để hoàn tất giao dịch vượt hạn mức nhanh" (dùng dữ liệu mock/contract để làm song song với màn hình nhập số tiền) |

## Bài 2: Viết lại AC mơ hồ sang Given/When/Then

### 1. Đặc tả Gherkin gợi ý

```gherkin
Feature: P2P money transfer by phone number

  Background:
    Given user "An" has an active verified wallet
    And "An" has a daily total transfer limit of 20000000 VND
    And recipient "Binh" has an active wallet registered to phone "0900000111"

  Rule: No-OTP fast transfer applies up to 5000000 VND per calendar day

    Scenario: Successful fast transfer within balance and no-OTP limit
      Given "An" has balance 8000000 VND and transferred 1000000 VND today
      When "An" confirms a transfer of 1500000 VND to "0900000111"
      Then the transfer succeeds immediately without OTP
      And "An" balance becomes 6500000 VND
      And "Binh" balance increases by 1500000 VND

    Scenario Outline: Boundary check around 5000000 VND daily no-OTP limit
      Given "An" has balance 10000000 VND and transferred <used_today> VND today
      When "An" submits a transfer of <amount> VND to "0900000111"
      Then the system should <expected_result>

      Examples:
        | used_today | amount  | expected_result                                      |
        | 3000000    | 2000000 | execute transfer without OTP                         |
        | 3000000    | 2000001 | require OTP verification before executing transfer   |

  Rule: Invalid transfers are rejected before debiting funds

    Scenario: Insufficient wallet balance
      Given "An" has balance 500000 VND and transferred 0 VND today
      When "An" submits a transfer of 600000 VND to "0900000111"
      Then the transfer is rejected with reason "insufficient_balance"
      And "An" balance remains 500000 VND

    Scenario: Unregistered recipient phone number
      Given "An" has balance 5000000 VND
      When "An" looks up phone number "0999999999" which has no wallet
      Then the system displays a message that the phone number is not registered
      And the confirm transfer action is disabled

  Rule: Core ledger timeout moves the transaction into safe pending state

    Scenario: Core ledger times out after 10 seconds
      Given "An" has balance 5000000 VND and transferred 0 VND today
      When "An" confirms a transfer of 1000000 VND to "0900000111"
      And the core ledger does not return a final result within 10 seconds
      Then the transaction is recorded with status "pending_verification"
      And the system displays a message advising "An" not to submit a duplicate transfer
```

### 2. Những điều Gherkin KHÔNG giải quyết được

1. **Đúng mục tiêu kinh doanh:** Gherkin mô tả rất rõ luật 5 triệu VND nhưng không trả lời được con số 5 triệu có tối ưu giữa tỷ lệ hoàn tất giao dịch và rủi ro gian lận hay không (cần phân tích dữ liệu, ý kiến Risk và Product metrics).
2. **Chất lượng UX và khả năng sử dụng:** Gherkin không kiểm được màn hình có dễ đọc, chữ cảnh báo có đủ nổi bật hay người lớn tuổi có thao tác nhầm không (cần bản thiết kế UI/Figma và usability testing).
3. **Hiệu năng và khả năng chịu tải cấp hệ thống:** Kịch bản timeout kiểm tra luồng chức năng khi một giao dịch chậm, nhưng không chứng minh hệ thống chịu được 200 giao dịch/giây với P95 <= 3 giây (cần tài liệu NFR và load test riêng).
4. **Chi tiết pháp lý hoặc vận hành nội bộ:** Ai có quyền đối soát và hoàn tiền cho `pending_verification` trong bao lâu cần quy trình SOP riêng, không thể chỉ nhồi vào `.feature` file.

## Bài 3: Đặt đúng chỗ cho 6 NFR

| # | Nơi đặt | Lý do | Rủi ro nếu đặt nhầm chỗ |
|---|---|---|---|
| 1 | **(A) Story AC** | Chỉ áp dụng cho luồng xác thực OTP, có thể test trực tiếp bằng bộ test chức năng trong story OTP | Để trong tài liệu NFR riêng dễ bị bỏ quên khi dev chỉ nhìn ticket OTP |
| 2 | **(B) Definition of Done** | Chuẩn bảo mật và chất lượng lặp lại trên **mọi** API/Increment mới, không thuộc riêng một tính năng | Nếu chép vào từng story AC sẽ bị trùng lặp và dễ quên ở story mới |
| 3 | **(C) Tài liệu NFR riêng** (+ link test plan & release gate) | Chỉ tiêu tải và độ trễ cấp hệ thống, cần môi trường staging và công cụ load test riêng | Nhồi vào từng story khiến không story nào tự xác minh được trong sprint; bỏ quên không link release gate khiến sập ở giờ cao điểm |
| 4 | **(C) Tài liệu NFR riêng** (+ liên kết kiểm tra kiến trúc/DB và DoD kiểm schema log) | Chính sách lưu trữ 5 năm và tính bất biến là ràng buộc tuân thủ/kiến trúc cấp nền tảng (có thể kèm 1 dòng DoD: giao dịch mới phải gọi audit service chuẩn) | Chỉ ghi một câu ở story đầu tiên khiến các loại giao dịch sau (nạp, hoàn) ghi log sai hoặc cho phép lệnh `UPDATE`/`DELETE` |
| 5 | **(A) Story AC** | Quy tắc che tên gắn trực tiếp với màn hình xác nhận chuyển tiền bằng số điện thoại | Để ở DoD sẽ quá đặc thù, làm phình DoD cho các story không hề hiển thị tên người nhận |
| 6 | **(C) Tài liệu NFR riêng** (ma trận tương thích) gắn vào Release Gate | Cần kiểm thử trên nhiều thiết bị thật/giả lập trước release; một số đội cũng có thể đưa phần kiểm thử hồi quy nhanh vào cổng release (release checklist) | Nhét vào từng story sẽ làm chậm nhịp sprint; không gắn release gate sẽ phát hành bản lỗi trên Android 10/iOS 15 |

## Bài 4: Biến NFR mơ hồ thành NFR đo được

Lưu ý: các con số trong ngoặc vuông là **giả định cần chốt với Risk/Tech/Product**, không tự coi là con số đã duyệt.

| # | Câu gốc mơ hồ | Phiên bản đo được | Cách kiểm chứng |
|---|---|---|---|
| 1 | "Phản hồi nhanh lúc đông khách" | Ở mức tải 200 giao dịch chuyển tiền/giây liên tục trong 30 phút giờ cao điểm, thời gian phản hồi P95 <= 3 giây và P99 <= 5 giây `[cần chốt P99]`, tỷ lệ lỗi 5xx < 0,5% | Chạy load test (k6/JMeter) trên môi trường staging tương đương production, đo từ API gateway |
| 2 | "Bảo mật tuyệt đối" | Mọi kết nối truyền dữ liệu giao dịch bắt buộc mã hóa TLS 1.2 trở lên (ưu tiên TLS 1.3); dữ liệu nhạy cảm lưu trữ mã hóa AES-256 `[chốt chuẩn với Security]`; không có lỗ hổng mức High/Critical chưa xử lý; không lưu OTP/PIN dạng văn bản thuần trong log | Automated security scan (SAST/DAST), rà soát cấu hình hạ tầng, kiểm tra mẫu log và penetration test trước go-live |
| 3 | "Khôi phục sớm, không mất tiền khi mất điện DC" | Mục tiêu điểm khôi phục **RPO = 0** cho dữ liệu sổ cái giao dịch (không mất giao dịch đã xác nhận) và mục tiêu thời gian khôi phục **RTO <= 30 phút** `[giả định cần chốt]` khi chuyển sang vùng dự phòng (DR) | Diễn tập failover định kỳ (DR drill), đối chiếu tổng số dư trước và sau khi chuyển đổi khớp 100% |
| 4 | "Audit log đầy đủ để CSKH dễ tra cứu" | 100% giao dịch (thành công, thất bại, `pending_verification`) ghi đủ các trường: `txn_id`, `sender_id`, `receiver_id`, `amount`, `status`, `error_code`, `created_at` (UTC), `client_ip`, `device_id`; bản ghi bất biến (append-only) lưu tối thiểu 5 năm; CSKH tìm được theo `txn_id` hoặc số điện thoại trong vòng <= 3 giây (P95) | Integration test xác nhận đủ trường cho mọi trạng thái; kiểm tra phân quyền DB chặn `UPDATE`/`DELETE`; đo thời gian truy vấn của màn hình CSKH |

## Bài 5: Dựng Requirements Traceability Matrix (RTM) thu nhỏ

### 1. Bảng RTM mẫu

| B | S | F/NF | Story ID | AC ID | API / Màn hình | Test Case | Tài liệu vận hành / UAT |
|---|---|---|---|---|---|---|---|
| B1 | S1 | F1 | US-01 (Tra cứu & xác nhận) | AC-01 (Tên che đúng quy tắc, chặn SĐT chưa đăng ký) | `GET /wallets/lookup`, MH nhập SĐT & xác nhận | TC-01 (đã đăng ký), TC-02 (chưa đăng ký) | UAT-01, Hướng dẫn người dùng |
| B1, B2 | S2 | F2 | US-02 (Hạn mức & OTP) | AC-02 (Ngưỡng 5M/ngày lịch, biên 5.000.000 vs 5.000.001, khóa sai OTP 5 lần) | `POST /transfers`, `POST /otp/verify`, `limit_service` | TC-03 (dưới/bằng 5M), TC-04 (vượt 5M), TC-05 (sai OTP 5 lần) | UAT-02, FAQ hạn mức CSKH |
| B1, B2 | S2, S3 | F3 | US-03 (Xử lý timeout) | AC-03 (Timeout 10s -> `pending_verification`, chặn gửi lại) | `POST /transfers`, MH kết quả giao dịch, job đối soát | TC-06 (mock timeout 10s), TC-07 (bấm retry) | UAT-03, SOP xử lý giao dịch treo CSKH |
| *(trống)* | *(trống)* | **F4** | US-04 (Huy hiệu) | AC-04 | `badge_service` | *(chưa có)* | *(không)* |
| B1, B2 | S2, S3 | NF1 | Áp dụng chéo (US-01..03) + DoD | NFR-LOG-01 (đủ trường, bất biến, 5 năm) | `audit_log_service`, DB append-only | TC-08 (kiểm đủ trường & chặn sửa/xóa) | Checklist kiểm toán, Release gate |
| B2 | S3 | *(thiếu F)* | *(chưa có story tra cứu cho CSKH)* | *(trống)* | *(thiếu MH/API tra cứu CSKH)* | *(trống)* | SOP tra cứu 1 phút (chưa có công cụ) |

### 2. Phân tích lỗ hổng

- **Requirement orphan (mồ côi):** **F4** ("Cao thủ chuyển tiền") không nối về B1, B2 hay S1..S3 nào. Không nên tự động đưa vào sprint: cần hỏi người đề xuất xem nó gắn mục tiêu giữ chân người dùng nào (nếu có thì bổ sung B/S tương ứng), nếu không thì đưa về PO xem xét loại bỏ để tránh gold plating.
- **Lỗ hổng che phủ S3:** **S3** (CSKH tra trạng thái trong 1 phút) mới có log ở tầng dữ liệu (NF1) và trạng thái ở phía người dùng (F3), nhưng **chưa có functional requirement / story riêng cho màn hình hoặc API tra cứu giao dịch nội bộ của CSKH**. Nếu go-live như vậy, CSKH phải nhờ team kỹ thuật truy vấn DB tay, không đạt SLA 1 phút.

## Bài 6: Phân tích ảnh hưởng (Impact Analysis) cho CR-04

### 1. Ảnh hưởng theo từng tầng từ RTM

| Tầng | Phần tử bị ảnh hưởng bởi CR-04 |
|---|---|
| `F/NF` | **F2** (thay đổi cả ngưỡng tiền lẫn cách tính cửa sổ thời gian). Có thể ảnh hưởng **NF hiệu năng** vì truy vấn tổng giao dịch trong 24 giờ trượt nặng hơn một bộ đếm theo ngày lịch |
| `Story` | **US-02** (hạn mức & OTP); kiểm tra lại **US-03** (timeout có tính tạm vào cửa sổ 24 giờ trượt hay không) |
| `AC` | **AC-02**: cập nhật bảng `Examples` trong `Scenario Outline` sang biên 2.000.000 và 2.000.001 VND, bổ sung kịch bản tính trượt qua mốc nửa đêm (ví dụ: 1.500.000 lúc 22:00 hôm qua + 600.000 lúc 08:00 hôm nay = 2.100.000 -> bắt OTP) |
| `API / DB / Màn hình` | `limit_service` (công thức truy vấn theo `created_at >= now - 24h` thay vì theo ngày, xem lại index DB/cache), `POST /transfers` (điều kiện trả mã yêu cầu OTP), thông báo giải thích hạn mức trên màn hình chuyển tiền, cấu hình tham số (nên tách ra config thay vì hardcode) |
| `Test Case / UAT` | Sửa và chạy lại **TC-03, TC-04**, thêm test case qua mốc 00:00 và đúng biên 24h00m01s; chạy lại **UAT-02** và test hồi quy **US-03**; chạy lại kiểm tra hiệu năng nếu đổi truy vấn DB |
| `Tài liệu vận hành / CSKH` | Cập nhật FAQ hạn mức CSKH, script trả lời khiếu nại ("sao qua 0h vẫn bị hỏi OTP"), thông báo trong app/email cho người dùng hiện tại trước ngày áp dụng (transition requirement) |

### 2. Chi tiết kỹ thuật và dữ liệu biên cần kiểm tra

- **Biên thời gian chính xác:** giao dịch trước đúng 24 giờ (ví dụ 10:00:00 hôm qua vs 10:00:00 hôm nay) có còn bị tính hay không (`>` hay `>=`)? Dùng đồng hồ server chuẩn UTC để tránh lệch múi giờ điện thoại người dùng.
- **Trạng thái giao dịch tính vào hạn mức:** giao dịch `success` chắc chắn tính; giao dịch `failed` không tính; nhưng giao dịch **`pending_verification`** có tạm giữ hạn mức trong 24 giờ trượt không để tránh lách OTP bằng cách bắn liên tục?
- **Chuyển đổi tại thời điểm go-live:** người dùng đã chuyển 4.000.000 VND không OTP trước thời điểm bật luật mới (trong vòng 24 giờ qua) sẽ bị yêu cầu OTP ngay cho giao dịch tiếp theo. Cần xác nhận chấp nhận hiệu lực ngay hay có thông báo trước.
- **Hiệu năng truy vấn / cache:** nếu hệ thống đang lưu Redis counter theo key `user_id:YYYY-MM-DD`, key đó không còn dùng được cho 24 giờ trượt; phải chuyển sang truy vấn theo cửa sổ thời gian hoặc lưu danh sách giao dịch trượt (sorted set/index `sender_id, created_at`).

### 3. Tác động ngược chiều tới B1, S1 và đánh đổi PO cần quyết định

- **Tác động ngược chiều:** giảm ngưỡng không OTP xuống 2 triệu và kéo dài cửa sổ lên 24 giờ trượt giúp tăng an toàn cho **S2** (Risk) và có thể giảm khiếu nại gian lận (**B2**), nhưng làm nhiều giao dịch thông thường phải nhập OTP hơn -> tăng ma sát, có thể làm giảm tỷ lệ hoàn tất chuyển tiền và ảnh hưởng mục tiêu tăng trưởng **B1** / trải nghiệm nhanh của **S1**.
- **Đánh đổi:** PO cần biết bao nhiêu phần trăm giao dịch P2P hiện tại nằm trong khoảng 2 triệu đến 5 triệu VND để ước lượng số người dùng bị ảnh hưởng. Vì CR đến sát UAT, PO phải chọn một trong hai hướng (kèm đánh đổi lịch và rủi ro): (a) lùi release để làm đủ và test lại UAT + hiệu năng, hoặc (b) giữ lịch release cũ với cấu hình 5 triệu và phát hành CR-04 ở bản kế tiếp (nếu Risk chấp nhận kiểm soát tạm thời), hoặc tách nhanh bước hạ ngưỡng từ 5 triệu xuống 2 triệu trước qua config rồi đổi cửa sổ 24 giờ trượt ở sprint sau.

### 4. Ba câu hỏi mở gửi Risk / Tech / CSKH

1. **(Gửi Risk)** Giao dịch `pending_verification` và giao dịch đã hoàn tiền (nếu có) có tính vào tổng hạn mức 24 giờ trượt không, và Risk có chấp nhận triển khai 2 bước (đổi config 2 triệu trước, đổi thuật toán 24 giờ trượt sau) nếu không kịp lịch release không?
2. **(Gửi Tech)** Hệ thống hiện tại tính hạn mức bằng truy vấn DB hay cache theo ngày lịch? Nếu chuyển sang cửa sổ trượt thì ảnh hưởng gì tới độ trễ P95 ở mức 200 TPS và mất bao lâu để sửa, test lại?
3. **(Gửi CSKH & Product)** Cần thông báo cho người dùng trước bao nhiêu ngày về việc đổi sang luật 24 giờ trượt, và bao nhiêu phần trăm giao dịch hiện tại đang nằm trong khoảng 2 triệu đến 5 triệu VND?
