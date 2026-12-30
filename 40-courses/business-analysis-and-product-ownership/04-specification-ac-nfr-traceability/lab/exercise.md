# Lab 04: Đặc tả, AC, NFR và traceability

Bối cảnh: VZ Wallet đang chuẩn bị xây tính năng chuyển tiền P2P bằng số điện thoại trên hệ thống mới. Quy tắc nghiệp vụ hiện tại của bản thiết kế ban đầu:

- Chuyển tiền nhanh qua số điện thoại người nhận; hiển thị tên người nhận đã che một phần trước khi xác nhận.
- Hạn mức chuyển nhanh **không cần OTP**: tối đa **5.000.000 VND / ngày lịch** (00:00 đến 23:59 giờ Việt Nam). Giao dịch vượt ngưỡng này bắt buộc xác thực OTP.
- Hạn mức tổng chuyển tiền trong ngày phụ thuộc hạng tài khoản (hạng Cơ bản: 20.000.000 VND/ngày).
- Core ledger phải ghi nhận audit log đầy đủ; nếu core ledger không phản hồi trong 10 giây thì giao dịch chuyển sang trạng thái chờ đối soát.
- SLA mục tiêu: 95% giao dịch hoàn tất phản hồi trong 3 giây ở giờ cao điểm.

Làm từng bài trên giấy hoặc file nháp. Chỉ mở [solution.md](solution.md) sau khi đã hoàn thành.

## Bài 1: Kiểm tra 5 user story theo INVEST

Năm backlog item dưới đây đang nằm chờ trước buổi sprint planning. Với mỗi item:

- Chỉ ra những chữ nào trong **INVEST** (Independent, Negotiable, Valuable, Estimable, Small, Testable) bị vi phạm, kèm lý do ngắn.
- Viết lại thành user story (hoặc tách thành 2 đến 3 story nhỏ) đạt INVEST hơn.

1. "Là developer, tôi muốn tạo bảng `transactions` và đánh index theo `sender_id` trên PostgreSQL để truy vấn nhanh."
2. "Là người dùng, tôi muốn chuyển tiền P2P, nạp tiền, rút tiền, thanh toán hóa đơn và xem báo cáo chi tiêu tháng để quản lý tài chính trọn gói."
3. "Là người dùng, tôi muốn màn hình chuyển tiền thật đẹp, mượt và chuyên nghiệp để cảm thấy yên tâm."
4. "Là người dùng, tôi muốn hệ thống dùng mô hình AI chống gian lận mới nhất để bảo vệ ví."
5. "Là người dùng, tôi muốn nút xác nhận OTP màu cam nằm chính giữa đáy màn hình, rộng 280px, font Roboto 16px, sau khi xong Story xác nhận giao dịch thì mới làm được Story nhập số tiền."

## Bài 2: Viết lại AC mơ hồ sang Given/When/Then

Một story trong sprint có AC ban đầu như sau:

> "Chuyển tiền bằng số điện thoại nhanh, kiểm tra hạn mức và số dư đúng, có OTP khi cần, báo lỗi rõ ràng."

Yêu cầu:

1. Viết lại AC thành đặc tả Gherkin dùng `Feature`, `Background`, ít nhất 1 `Rule`, và tối thiểu **5 kịch bản** bao phủ:
   - Happy path (chuyển tiền thành công dưới ngưỡng không OTP).
   - Boundary case (ngay sát ngưỡng 5.000.000 VND và vượt 1 VND). Nên dùng `Scenario Outline` + `Examples`.
   - Negative case (số dư không đủ hoặc số điện thoại chưa đăng ký ví).
   - Timeout case (core ledger không phản hồi trong 10 giây).
2. Chỉ ra ít nhất **3 điều** mà bộ Gherkin bạn vừa viết **không** giải quyết được, và nêu cách team cần xử lý riêng cho từng điều đó.

## Bài 3: Đặt đúng chỗ cho 6 NFR

Xếp 6 yêu cầu phi chức năng dưới đây vào đúng một trong ba nơi:
- **(A) Story AC** (gắn vào một story cụ thể)
- **(B) Definition of Done** (áp dụng cho mọi Increment mỗi sprint)
- **(C) Tài liệu NFR riêng** (baseline kiến trúc có liên kết tới kế hoạch test và release gate)

Giải thích ngắn lý do chọn, và nêu rủi ro nếu đặt nhầm chỗ.

1. Khóa tạm thời thao tác chuyển tiền trong 30 phút sau khi người dùng nhập sai OTP 5 lần liên tiếp trong vòng 10 phút.
2. Mọi API mới xử lý dữ liệu khách hàng phải kiểm tra token phân quyền, không ghi mật khẩu/OTP vào log kỹ thuật và vượt qua bộ kiểm thử tự động.
3. Hệ thống chuyển tiền xử lý được 200 giao dịch/giây (TPS) ở giờ cao điểm với P95 thời gian phản hồi <= 3 giây và tỷ lệ lỗi hệ thống < 0,5%.
4. Mọi bản ghi giao dịch trong audit log phải được lưu giữ nguyên vẹn (chỉ ghi thêm, không cho sửa/xóa) tối thiểu 5 năm để phục vụ kiểm toán và tra soát.
5. Khi chuyển tiền bằng số điện thoại, tên người nhận hiển thị trên màn hình xác nhận phải che bớt họ và tên đệm (chỉ để lộ chữ cái đầu và tên gọi cuối, hoặc quy tắc che đã duyệt).
6. Ứng dụng di động phải hỗ trợ Android 10 trở lên và iOS 15 trở lên, kiểm thử trên ma trận thiết bị chuẩn trước mỗi bản phát hành.

## Bài 4: Biến NFR mơ hồ thành NFR đo được

Bốn câu NFR dưới đây được stakeholder gửi sang nhưng **không thể kiểm thử**. Với mỗi câu, hãy viết lại sao cho cụ thể, đo được (có đối tượng, chỉ số/ngưỡng, điều kiện áp dụng và phương pháp kiểm chứng):

1. "Hệ thống chuyển tiền phải phản hồi nhanh ngay cả lúc đông khách."
2. "Dữ liệu giao dịch phải bảo mật tuyệt đối."
3. "Khi có sự cố mất điện trung tâm dữ liệu, hệ thống phải khôi phục sớm để không mất tiền của khách."
4. "Audit log phải ghi đầy đủ để CSKH dễ tra cứu khi có khiếu nại."

Ghi chú: nếu một con số bạn tự giả định (ví dụ ngưỡng giây hoặc số năm), hãy ghi rõ đó là "giả định cần chốt với Risk/Tech" chứ không xem như số liệu đã duyệt.

## Bài 5: Dựng Requirements Traceability Matrix (RTM) thu nhỏ

Dựa trên danh sách requirement đã có của VZ Wallet:

- **B1**: Tăng 30% số người dùng hoạt động hằng tháng có giao dịch chuyển tiền P2P trong 12 tháng.
- **B2**: Giảm 20% số cuộc gọi khiếu nại về chuyển nhầm và giao dịch treo trong năm nay.
- **S1**: Người dùng muốn chuyển tiền mà không cần biết số tài khoản người nhận. (từ B1)
- **S2**: Bộ phận Risk muốn kiểm soát rủi ro gian lận ở các giao dịch chuyển tiền. (từ B1, B2)
- **S3**: CSKH cần tra trạng thái một giao dịch trong vòng 1 phút khi khách gọi khiếu nại. (từ B2)
- **F1**: Tra cứu tên người nhận theo số điện thoại và hiển thị tên đã che một phần. (từ S1)
- **F2**: Chặn chuyển nhanh không OTP khi tổng tiền trong ngày lịch vượt 5.000.000 VND; yêu cầu OTP. (từ S2)
- **F3**: Hiển thị trạng thái giao dịch treo (`pending_verification`) khi core ledger timeout 10 giây và chặn thao tác bấm gửi lại ngay. (từ S2, S3)
- **F4**: Tặng huy hiệu "Cao thủ chuyển tiền" khi đạt 10 giao dịch. (không có B/S nào)
- **NF1**: Ghi audit log bất biến cho mọi giao dịch và lưu 5 năm. (từ S2, S3)

Yêu cầu:

1. Lập bảng RTM với các cột: `B/S -> F/NF -> Story ID -> AC ID -> API / Màn hình -> Test Case -> Tài liệu vận hành / UAT`. (Tự đặt mã gọn, ví dụ `US-01`, `AC-01`, `TC-01` cho phần chưa có; có thể để trống ô nào thực sự bị thiếu.)
2. Chỉ ra:
   - Requirement nào là **orphan** (không truy ngược được về mục tiêu B/S nào)?
   - Requirement nào đang thiếu kiểm thử hoặc thiếu giải pháp phục vụ S3?

## Bài 6: Phân tích ảnh hưởng (Impact Analysis) cho Change Request muộn

Khi team đã code xong sprint 2 và chuẩn bị chạy UAT, bộ phận Risk gửi một Change Request (CR) khẩn:

> **CR-04:** Giảm hạn mức chuyển tiền nhanh không cần OTP từ **5.000.000 VND xuống 2.000.000 VND**, đồng thời đổi cách tính từ **ngày lịch (00:00 đến 23:59)** sang **24 giờ trượt (rolling 24 hours tính ngược từ thời điểm giao dịch)**.

Dùng bảng RTM bạn vừa dựng ở Bài 5 để trả lời 4 câu hỏi:

1. Những phần tử nào bị ảnh hưởng ở từng tầng: `F/NF`, `Story`, `AC`, `API/DB/Màn hình`, `Test Case / UAT`, và `Tài liệu vận hành / CSKH / Thông báo người dùng`?
2. Chi tiết kỹ thuật và dữ liệu nào cần kiểm tra thêm khi đổi từ "ngày lịch" sang "24 giờ trượt" (nhất là biên thời gian, giao dịch `pending_verification`, và chuyển đổi người dùng đang ở giữa chu kỳ)?
3. Thay đổi này có tác động ngược chiều tới mục tiêu `B1` hay `S1` không? PO cần cân nhắc đánh đổi gì trước khi chấp nhận đưa vào bản release này hay lùi sang bản sau?
4. Liệt kê 3 câu hỏi mở bạn cần gửi lại cho Risk/Tech/CSKH để chốt trước khi estimate CR-04.
