# Lab 07: Product metrics và roadmap

Bối cảnh: VZ Wallet (ví điện tử giả lập) vừa chạy tính năng chuyển tiền P2P và QR mới được 6 tuần. Gần đây, Ban điều hành khen "lượt tải app đạt đỉnh quý" nhưng số giao dịch thành công đi ngang. Marketing đề xuất **bỏ xác thực OTP cho mọi giao dịch dưới 2 triệu đồng** để tăng tốc chuyển đổi. PO giao cho bạn (BA kiêm hỗ trợ Product) rà soát lại hệ chỉ số, roadmap quý tới, phân tích funnel và viết memo phản hồi đề xuất trên.

Làm từng bài trên giấy hoặc trong file nháp. Chỉ mở [solution.md](solution.md) sau khi bạn đã tự hoàn thành.

## Bài 1: Phân loại 8 metric của VZ Wallet

Phân loại mỗi chỉ số sau vào đúng **một** nhóm: **Vanity**, **Output**, **Input**, **North Star**, hoặc **Guardrail**. Kèm 1 câu giải thích ngắn cho từng dòng.

1. Tổng lượt tải ứng dụng VZ Wallet cộng dồn từ ngày ra mắt.
2. Số story liên quan đến chuyển tiền QR được deploy lên production trong Sprint 12.
3. Số người dùng hoàn tất thành công ít nhất 1 giao dịch chuyển tiền/thanh toán mỗi tuần (Weekly Transacting Users, WTU).
4. Tỷ lệ giao dịch gian lận hoặc khiếu nại hoàn tiền (fraud/chargeback rate).
5. Thời gian trung bình từ lúc mở màn OTP đến khi nhận SMS từ nhà mạng (p95, giây).
6. Tỷ lệ người dùng mới hoàn tất giao dịch P2P hoặc QR đầu tiên trong vòng 7 ngày sau khi đăng ký.
7. Số chiến dịch push notification đã gửi trong tháng 10.
8. Tỷ lệ giao dịch chuyển tiền bị lỗi hệ thống hoặc kẹt ở trạng thái `timeout/unknown`.

## Bài 2: Thiết kế cây North Star Metric cho VZ Wallet

Dựa trên khung **Amplitude North Star Playbook** cho sản phẩm thuộc nhóm Transaction Game:

- Xác định **1 North Star Metric (NSM)** cụ thể cho VZ Wallet (ghi rõ đối tượng, hành động cốt lõi, chu kỳ thời gian và điều kiện tính là "thành công").
- Thiết kế **4 Input Metrics** phủ đủ 4 chiều: **Breadth**, **Depth**, **Frequency**, **Efficiency**.
- Đặt **2 Guardrail Metrics** bảo vệ rủi ro gian lận và độ tin cậy giao dịch (có thể nêu ngưỡng cảnh báo hợp lý giả định cho case).
- Với mỗi chỉ số, ghi rõ: **công thức tính**, **chu kỳ theo dõi** và **nhóm sở hữu chính (owner)**.

## Bài 3: Viết lại roadmap từ output sang outcome

Dưới đây là 4 dòng trong roadmap quý tới được viết theo kiểu **output**:

1. "Ra mắt tính năng chuyển tiền bằng QR trong Q1."
2. "Gửi 5 chiến dịch push notification mỗi tháng để nhắc người dùng chuyển tiền."
3. "Thiết kế lại giao diện màn hình nhập OTP."
4. "Thêm nút mời bạn bè nhận voucher 20.000 VND."

Hãy viết lại cả 4 mục thành roadmap item theo kiểu **outcome**. Mỗi mục phải ghi đủ 5 thông tin:

- **Problem:** vấn đề người dùng hoặc kinh doanh cần giải quyết.
- **Target metric & baseline:** chỉ số mục tiêu và mốc giả định hiện tại (ghi rõ "giả định").
- **Hypothesis:** vì sao chúng ta tin hướng làm này tạo ra thay đổi.
- **Experiment / Scope:** bước thử nhỏ đầu tiên trước khi làm lớn.
- **Stop / Pivot criteria:** điều kiện cụ thể để dừng hoặc đổi hướng nếu không đạt.

## Bài 4: Chẩn đoán funnel chuyển tiền 5 bước

Dữ liệu funnel chuyển tiền P2P của VZ Wallet trong 1 tuần (20.000 phiên bắt đầu):

| Bước | Sự kiện | Số phiên |
|---|---|---:|
| 1 | `home_transfer_clicked` (Bấm Chuyển tiền ở trang chủ) | 20.000 |
| 2 | `recipient_entered` (Nhập/chọn xong người nhận) | 16.000 |
| 3 | `amount_submitted` (Nhập số tiền và nhấn Tiếp tục) | 12.000 |
| 4 | `otp_screen_viewed` (Vào màn hình xác thực OTP) | 11.400 |
| 5 | `transfer_succeeded` (Chuyển tiền thành công) | 6.840 |

Dữ liệu tách thêm tại bước 4 sang bước 5 theo nhà mạng:

- **Nhóm A (nhà mạng X):** 3.800 phiên vào màn OTP -> 1.140 phiên thành công.
- **Nhóm B (các nhà mạng khác):** 7.600 phiên vào màn OTP -> 5.700 phiên thành công.

Yêu cầu tính toán và trả lời:

1. Lập bảng đầy đủ gồm: **Step CVR (%)**, **Cumulative CVR (%)**, **Drop-off count**, **Step drop-off (%)**, và **Tỷ trọng rơi trên tổng thất thoát (%)**.
2. Kiểm tra lại tổng số phiên rơi ở cả 4 bước chuyển tiếp để bảo đảm không sai số.
3. Tính **Step CVR** và số phiên rơi của **Nhóm A** và **Nhóm B** ở bước 4 sang bước 5.
4. So sánh 2 kịch bản (giữ nguyên các bước còn lại):
   - **Kịch bản 1:** Kéo Step CVR bước 4 sang bước 5 của riêng Nhóm A lên bằng mức của Nhóm B.
   - **Kịch bản 2:** Kéo Step CVR bước 1 sang bước 2 từ 80% lên 90%.
   Kịch bản nào mang lại nhiều giao dịch thành công hơn mỗi tuần? Tính chính xác số giao dịch tăng thêm và CVR tích lũy mới của từng kịch bản.

## Bài 5: Thiết kế giả thuyết và kiểm tra an toàn cho OTP drop-off

Giả sử bạn chưa có dữ liệu tách nhà mạng ở Bài 4 (tức mới chỉ thấy toàn phễu rơi mạnh ở bước 4 sang bước 5). Hãy lập bảng **5 giả thuyết cạnh tranh** thuộc 5 nhóm nguyên nhân sau:

1. UX copy gây hiểu lầm hoặc hiển thị thiếu thông tin (ví dụ: lo sợ bị trừ phí/chuyển nhầm).
2. Độ trễ gửi SMS OTP của nhà mạng.
3. Timeout OTP đặt quá ngắn.
4. Kỳ vọng sai của người dùng về phí hoặc hạn mức.
5. Vấn đề auto-fill / nhập OTP trên thiết bị (iOS/Android).

Với mỗi giả thuyết, ghi rõ:

- **Bằng chứng cần thu thập** (log, SQL, tracking, hoặc phỏng vấn nhanh - **không** được tắt bảo mật trên production).
- **Dấu hiệu bác bỏ giả thuyết** (kết quả nào sẽ chứng minh đây không phải nguyên nhân chính).
- **Thứ tự ưu tiên kiểm tra** (1 đến 5) và lý do.

## Bài 6: Viết memo phản hồi đề xuất bỏ OTP dưới 2 triệu đồng

Marketing gửi email cho Ban điều hành: *"Funnel đang rơi 40% ở bước OTP. Đề xuất tắt OTP cho mọi giao dịch dưới 2 triệu đồng ngay tuần sau để tăng doanh số chuyển tiền."*

Hãy viết một bản **recommendation memo** ngắn gọn (tối đa 1 trang, trình bày rõ mục) gửi PO, Risk, Legal và Marketing gồm đủ 6 phần:

1. **Bối cảnh và tóm tắt dữ liệu:** dẫn lại bằng chứng funnel (có thể dùng số liệu Bài 4) để thấy nguyên nhân thật nằm ở đâu.
2. **Vì sao không nên tắt OTP diện rộng ngay:** nêu ít nhất 3 nhóm rủi ro (compliance/pháp lý, gian lận/account takeover, bồi hoàn/uy tín). Lưu ý tách rõ quy định bắt buộc (sinh trắc học cho ngưỡng >10 triệu/lần hoặc >20 triệu/ngày theo khung quy định NHNN hiện hành tại Việt Nam, cần Legal xác nhận) với khẩu vị rủi ro nội bộ.
3. **Các guardrail bắt buộc nếu thay đổi bất kỳ luồng xác thực nào:** (ví dụ: tỷ lệ gian lận, số khiếu nại chiếm đoạt tài khoản, tỷ lệ giao dịch lỗi).
4. **Phương án thay thế an toàn hơn:** nêu ít nhất 3 lựa chọn (sửa kỹ thuật/nhà mạng trước, Smart/Soft OTP trong app, step-up authentication hoặc A/B pilot có giới hạn sau khi được duyệt).
5. **Ai quyết định phần nào (decision owner):** làm rõ vai trò của PO, Risk/Fraud, Legal/Compliance, Engineering và Marketing.
6. **Bước tiếp theo và tiêu chí dừng/rollback:** kế hoạch 2 tuần đầu với mốc kiểm tra rõ ràng.
