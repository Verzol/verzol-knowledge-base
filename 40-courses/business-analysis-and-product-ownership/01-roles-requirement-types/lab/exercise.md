# Lab 01: Vai trò và các loại requirement

Bối cảnh: VZ Wallet là một ví điện tử giả lập. Tính năng chuyển tiền P2P (người dùng chuyển cho nhau) hiện chạy trên một hệ thống cũ, hay bị khách khiếu nại chuyển nhầm và chậm. Công ty muốn ra mắt tính năng chuyển tiền mới trên hệ thống mới trong 6 tháng tới. Các bên liên quan gồm: Ban điều hành, người dùng cá nhân, bộ phận Chăm sóc khách hàng (CSKH), bộ phận Quản lý rủi ro (Risk), bộ phận Vận hành, và một đối tác vendor xây phần lõi giao dịch. Team sản phẩm gồm 1 Product Owner, 1 Business Analyst, 1 Project Manager, 6 Developers và 2 Testers.

Ký hiệu loại requirement dùng trong lab: B = business, S = stakeholder, F = solution functional, NF = solution non-functional, T = transition.

Làm từng bài trên giấy hoặc trong một file nháp. Chỉ mở [solution.md](solution.md) khi đã làm xong.

## Bài 1: Phân loại requirement

Ghi loại (B, S, F, NF hoặc T) cho từng câu sau:

1. Tăng 30% số người dùng hoạt động hằng tháng có ít nhất một giao dịch chuyển tiền trong 12 tháng.
2. Là người dùng, tôi muốn chuyển tiền cho bạn bè mà không cần biết số tài khoản của họ.
3. Hệ thống tra cứu số điện thoại người nhận và hiển thị tên đã che một phần trước khi người gửi xác nhận.
4. 95% giao dịch chuyển tiền trả kết quả trong vòng 3 giây ở giờ cao điểm.
5. Chuyển số dư ví của toàn bộ người dùng từ hệ thống cũ sang hệ thống mới trước ngày ra mắt, đối chiếu tổng số dư khớp 100%.
6. Nhân viên CSKH cần tra được trạng thái một giao dịch trong vòng 1 phút khi khách gọi khiếu nại.
7. Ứng dụng phải chạy được trên Android 10 trở lên và iOS 15 trở lên.
8. Đào tạo nhân viên CSKH hiện tại về quy trình xử lý giao dịch treo theo cách mới trước go-live.
9. Hệ thống chặn giao dịch khi tổng tiền chuyển trong ngày vượt hạn mức của hạng tài khoản.
10. Giảm 20% số cuộc gọi khiếu nại về chuyển tiền nhầm trong năm nay.

## Bài 2: Giải pháp đội lốt nhu cầu

Ba câu dưới đây được gửi lên như business hoặc stakeholder requirement, nhưng đều chứa yếu tố giải pháp. Với mỗi câu:

- Chỉ ra phần nào là giải pháp.
- Viết lại thành nhu cầu thật (không chứa giải pháp).
- Nêu ít nhất một giải pháp khác cũng đáp ứng nhu cầu đó.

1. (Người dùng) Tôi muốn có nút "Quét QR" màu xanh ngay ở màn hình chính.
2. (Ban điều hành) Xây lại ứng dụng bằng framework mới để tăng doanh thu từ chuyển tiền.
3. (Risk) Mọi giao dịch chuyển tiền đều phải nhập OTP 6 số gửi qua SMS.

## Bài 3: Tìm requirement bị sót

Danh sách requirement ban đầu của tính năng chuyển tiền chỉ có các câu 1, 2, 3, 6 và 9 của Bài 1.

- Danh sách này đang thiếu hẳn những loại nào?
- Viết thêm 2 non-functional requirement và 2 transition requirement mới (không lấy lại câu 4, 5, 7, 8 của Bài 1). Mỗi câu phải kiểm được (có con số, mốc hoặc điều kiện rõ).
- Với mỗi câu bạn viết, nêu một hậu quả cụ thể nếu nó bị bỏ sót.

## Bài 4: Ai làm, ai chịu trách nhiệm cuối

Với mỗi việc dưới đây, ghi vai trò Responsible (R, người trực tiếp làm) và Accountable (A, người chịu trách nhiệm cuối) trong ba vai PO, BA, PM. Giả định team áp dụng Scrum Guide 2020 cho Product Backlog và chia việc theo cách phổ biến trong bài học.

| Việc | R | A |
|---|---|---|
| 1. Quyết định thứ tự các item trong Product Backlog | | |
| 2. Viết acceptance criteria chi tiết cho story "Chuyển tiền bằng số điện thoại" | | |
| 3. Mô tả luồng xử lý khi giao dịch bị timeout | | |
| 4. Chốt Product Goal cho quý tới | | |
| 5. Theo dõi ngân sách, tiến độ và rủi ro hợp đồng với vendor lõi giao dịch | | |
| 6. Phân tích ảnh hưởng khi Risk muốn đổi cách tính hạn mức từ ngày lịch sang 24 giờ trượt | | |
| 7. Lên kế hoạch đào tạo CSKH trước go-live | | |
| 8. Trả lời câu hỏi của dev về quy tắc tính phí giữa sprint | | |

Sau khi điền, trả lời: việc nào bạn thấy khó chia nhất, và vì sao?

## Bài 5: BRD/SRS hay chỉ Product Backlog

Với mỗi tình huống, chọn một trong ba mức: (a) BRD/SRS đầy đủ kèm backlog, (b) chỉ Product Backlog, (c) kết hợp: backlog kèm đặc tả chi tiết cho một số phần. Nêu 2 lý do cho mỗi lựa chọn.

1. Một ngân hàng thuê vendor bên ngoài xây cổng chuyển tiền cho khách hàng doanh nghiệp. Hợp đồng giá cố định, nghiệm thu theo tài liệu yêu cầu đã ký, và dự án phải qua kiểm toán nội bộ.
2. Một startup 6 người muốn thử tính năng "chia hóa đơn nhóm" trong 4 tuần để xem người dùng có cần không. Cả team ngồi chung một phòng.
3. VZ Wallet làm tính năng nạp tiền vào ví, kết nối với 3 đối tác bên ngoài: một ngân hàng liên kết, một cổng thanh toán và một nhà mạng. Team nội bộ làm theo Scrum, mỗi đối tác có team riêng làm song song.

## Bài 6: Truy vết

Cho danh sách requirement và liên kết (mũi tên đọc là "được suy ra từ"):

- B1: Tăng 30% người dùng có giao dịch chuyển tiền hằng tháng.
- S1: Người dùng muốn chuyển tiền mà không cần biết số tài khoản người nhận. (từ B1)
- S2: Người dùng muốn biết chắc tiền đã tới người nhận. (từ B1)
- S3: CSKH cần tra trạng thái giao dịch trong 1 phút. (từ B1)
- F1: Tra cứu tên người nhận theo số điện thoại. (từ S1)
- F2: Gửi thông báo đẩy cho cả người gửi và người nhận khi giao dịch thành công. (từ S2)
- F3: Hiển thị lịch sử giao dịch kèm trạng thái trong ứng dụng. (từ S2)
- F4: Hiển thị huy hiệu "Người chuyển tiền chăm chỉ" sau 10 giao dịch. (không có liên kết)

Câu hỏi:

1. Requirement nào không truy ngược được về requirement nào ở mức trên? Bạn làm gì với nó trước khi đưa vào sprint?
2. Requirement nào ở mức stakeholder chưa có solution requirement nào đáp ứng? Hậu quả nếu go-live như vậy?
3. Risk yêu cầu bỏ S1 vì lo ngại chuyển nhầm. Dựa vào truy vết, những requirement nào bị ảnh hưởng?
