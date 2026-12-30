# Lab 02: Elicitation và quản lý stakeholder

Bối cảnh: **VZ Wallet** đang cải tiến luồng chuyển tiền P2P và chuẩn bị làm tính năng **chuyển tiền bằng QR**. Các bên liên quan (stakeholders) gồm: Ban điều hành / Sponsor, người dùng cá nhân, CSKH, Risk/Compliance, Operations (Vận hành), Marketing, và Tech/Vendor lõi giao dịch. Team sản phẩm có 1 Product Owner (PO), 1 Business Analyst (BA), 1 Project Manager (PM), Developers và Testers.

Tất cả số liệu dưới đây là giả định cho bài học, không dùng dữ liệu khách hàng thật. Làm lần lượt từng bài vào nháp hoặc file riêng; chỉ mở [solution.md](solution.md) sau khi tự hoàn thành.

## Bài 1: Chọn kỹ thuật elicitation theo tình huống

Với mỗi tình huống dưới đây của VZ Wallet, chọn **một kỹ thuật chính** (trong 5 kỹ thuật: `Interview`, `Workshop`, `Observation`, `Document Analysis`, `Survey`) và **một lý do ngắn**. Nếu có một kỹ thuật "nghe cũng hợp nhưng dễ hỏng", ghi thêm cảnh báo đó.

1. Bạn mới nhận dự án QR transfer. Trước khi gặp bất kỳ ai, bạn cần nắm lại các quy định nội bộ về hạn mức, báo cáo giao dịch treo hiện có và danh sách mã lỗi từ vendor lõi giao dịch.
2. Đội CSKH báo nhân viên trực ca thường phải "lách" qua 3 màn hình và ghi tay vào file riêng để tra cứu giao dịch chuyển nhầm, nhưng khi hỏi trong buổi họp họ chỉ nói "thao tác bình thường".
3. Marketing muốn khảo sát 5.000 người dùng đang dùng P2P xem lý do chính khiến họ chưa thử chuyển bằng QR là ngại quét sai, không thấy tiện hay chưa có nhu cầu.
4. Một nhân viên Risk cũ (nay chuyển sang vị trí trưởng nhóm tuân thủ) nắm rõ lịch sử 2 vụ gian lận nhạy cảm năm ngoái mà công ty không muốn bàn công khai trước đông người.
5. CSKH, Risk, Operations và Tech/Vendor đều đã được hỏi riêng; giờ cần thống nhất một quy trình duy nhất xử lý giao dịch QR bị timeout/treo tiền giữa lúc trừ tiền và cộng tiền.
6. Ban điều hành (Sponsor) chỉ rảnh đúng 20 phút vào cuối tuần để chốt mục tiêu kinh doanh và khẩu vị rủi ro của dự án QR transfer.
7. Trước khi ra mắt tính năng mới, bạn muốn kiểm chứng xem thông tin ghi chép sau cuộc phỏng vấn với Risk về hạn mức chuyển tiền có khớp với văn bản chính sách hiện hành không.
8. Bạn cần hiểu những tình huống lỗi thực tế khi người dùng quét mã QR bị mờ hoặc màn hình chói sáng tại cửa hàng nhỏ.

## Bài 2: Bóc tách giải pháp ra nhu cầu gốc

Năm câu nói dưới đây là yêu cầu kiểu "solution-first" mà stakeholder gửi cho BA. Với mỗi câu:

- Chỉ ra phần là **solution** (hoặc giả định chưa kiểm chứng).
- Viết **3 câu hỏi mở** (open-ended, không dẫn dắt đáp án, tránh hỏi kiểu "có muốn X không?") để đào ra nhu cầu gốc.
- Dự đoán **nhu cầu thật (need)** và ghi **ràng buộc tiềm ẩn** cần kiểm tra nếu có.

1. (Marketing) "Cho em cái nút tròn màu cam 'Quét QR' nổi bật ở chính giữa thanh dưới cùng, bỏ luôn màn hình xác nhận tên người nhận cho nhanh."
2. (CSKH) "Anh/chị làm giúp em nút xuất báo cáo Excel 25 cột từ lịch sử giao dịch P2P mỗi sáng."
3. (Risk) "Toàn bộ giao dịch chuyển tiền QR, dù 10.000 đồng, đều phải nhập OTP 6 số qua SMS."
4. (Operations) "Hệ thống mới cần gửi tin nhắn Zalo tự động cho đội trực mỗi khi có giao dịch lỗi."
5. (Tech/Vendor) "Bên mình dựng sẵn webhook rồi, phía app cứ gọi thẳng API transfer là xong, khỏi cần màn hình chờ."

## Bài 3: Bản đồ Power/Interest và bảng RACI cho xung đột OTP

Phần A: Xếp 7 nhóm stakeholder của VZ Wallet vào 4 ô của **Power/Interest Grid** trong bối cảnh riêng của **quyết định cơ chế xác thực (OTP) cho chuyển tiền P2P và QR**. Ghi kèm chiến lược tương tác (1 câu/nhóm):

- Ban điều hành / Sponsor
- Risk / Compliance
- Marketing
- Product Owner (lưu ý xét theo Scrum Guide 2020)
- CSKH
- Operations (Vận hành)
- Người dùng cá nhân (End Users)
- *(Bổ sung nếu muốn kiểm tra kỹ)* Tech / Vendor lõi giao dịch

Phần B: Điền bảng RACI cho 5 việc dưới đây (dùng các vai: `Sponsor`, `PO`, `BA`, `Risk`, `Marketing`, `Tech`, `CSKH`). Ràng buộc: **mỗi dòng có đúng một `A`**, ít nhất một `R`, hạn chế biến mọi người thành `C`.

| Việc / Quyết định | Sponsor | PO | BA | Risk | Marketing | Tech | CSKH |
|---|---|---|---|---|---|---|---|
| 1. Xác định ngưỡng rủi ro và yêu cầu xác thực bắt buộc tối thiểu theo chính sách | | | | | | | |
| 2. Soạn Decision Brief tổng hợp dữ liệu drop-off, chi phí SMS và rủi ro gian lận | | | | | | | |
| 3. Chọn phương án sản phẩm (SMS OTP / in-app OTP / sinh trắc học / step-up) trong vùng tuân thủ | | | | | | | |
| 4. Duyệt ngoại lệ nếu muốn nới lỏng dưới ngưỡng chính sách Risk hiện hành | | | | | | | |
| 5. Chuẩn bị hướng dẫn xử lý khiếu nại khi khách không nhận được OTP hoặc xác thực lỗi | | | | | | | |

Trả lời thêm: Nếu ai đó điền cả `PO = A` và `Risk = A` ở dòng 3, chuyện gì xảy ra khi họp?

## Bài 4: Soạn Decision Brief cho bài toán Risk vs Marketing

Dùng các số liệu giả định sau của VZ Wallet:

- Số giao dịch P2P/QR chạm tới bước xác thực OTP: `200,000` giao dịch/tháng.
- Giá trị trung bình toàn danh mục (chưa tách riêng nhóm nhỏ/lớn): `500,000 VND`/giao dịch (tương đương tổng GMV thử giao dịch khoảng `100 tỷ VND`/tháng).
- Cơ cấu số lượng giao dịch: `80%` (`160,000` giao dịch/tháng) là giao dịch giá trị nhỏ `< 1,000,000 VND` trên thiết bị quen; `20%` (`40,000` giao dịch/tháng) là giao dịch `>= 1,000,000 VND`, thiết bị mới hoặc người nhận lạ.
- Hiện trạng (bắt buộc SMS OTP cho mọi giao dịch):
  - Tỷ lệ bỏ ngang ở bước OTP: `18%` (`36,000` giao dịch/tháng không hoàn tất). Khảo sát sơ bộ ghi nhận: khoảng `6%` do SMS tới chậm > 30 giây hoặc không tới, khoảng `8%` do ngại chuyển app/nhập mã, khoảng `4%` chưa rõ nguyên nhân.
  - Chi phí SMS OTP: `300 VND`/tin, trung bình `1.15` tin/giao dịch do khách bấm gửi lại → `345 VND`/giao dịch (tổng `69 triệu VND`/tháng).
  - Tỷ lệ tổn thất gian lận (fraud loss) hiện tại trên GMV hoàn tất (`82 tỷ VND`/tháng): `0.02%` (khoảng `16.4 triệu VND`/tháng).
- Ràng buộc giả định của case VZ Wallet: chính sách Compliance nội bộ bắt buộc xác thực mạnh (OTP hoặc sinh trắc học đã liên kết thiết bị) cho mọi giao dịch `>= 1,000,000 VND`, giao dịch từ thiết bị mới, hoặc tổng chuyển trong ngày `> 5,000,000 VND`.

Yêu cầu: Soạn một **Decision Brief ngắn** gồm đủ 6 mục:

1. Bối cảnh và vấn đề (có số liệu).
2. Ràng buộc cứng (phân biệt điều bắt buộc và giả định chưa chắc).
3. Nhu cầu gốc của Risk và Marketing.
4. Bảng so sánh **3 phương án**:
   - Phương án A: Giữ SMS OTP bắt buộc cho mọi giao dịch.
   - Phương án B: Bỏ OTP cho mọi giao dịch P2P và QR.
   - Phương án C: Xác thực theo mức rủi ro (risk-based step-up auth): nhóm `20%` rủi ro cao bắt buộc xác thực mạnh; nhóm `80%` rủi ro thấp trên thiết bị tin cậy dùng xác thực nhẹ hơn (hoặc in-app/sinh trắc học) theo đúng khung Compliance cho phép.
   Các cột cần có: Tuân thủ chính sách, Chi phí SMS/tháng (tự tính lại cho phương án C), Rủi ro gian lận, Tác động UX/drop-off, Công sức kỹ thuật.
5. Đề xuất của bạn + chỉ số cần đo sau pilot (kèm điều kiện dừng/quay lại nếu xấu đi).
6. Người có thẩm quyền duyệt (`A`) và 2 câu hỏi dữ liệu còn thiếu cần kiểm tra trước khi chốt chính thức.

## Bài 5: Thiết kế agenda workshop 60 phút và quy tắc xử lý xung đột

Bạn cần tổ chức một **workshop 60 phút** để chốt phương án xác thực và luồng ngoại lệ cơ bản cho **chuyển tiền bằng QR**. Thành phần tham dự: PO, BA (bạn là người điều phối - facilitator), Risk/Compliance, Marketing, CSKH, Operations, và đại diện Tech/Vendor.

Yêu cầu:

1. Viết **bài chuẩn bị trước họp (pre-read)** gửi trước ít nhất 24 giờ (3-4 gạch đầu dòng cụ thể).
2. Chia **agenda 60 phút** thành các khung thời gian (tổng đúng 60 phút), mỗi khung ghi: mục tiêu, ai chủ trì/nói chính, đầu ra (output).
3. Viết **4 quy tắc làm việc (ground rules)** ngắn gọn để tránh cãi vã cảm tính hoặc bị người lớn tiếng lấn át.
4. Viết **cách bạn xử lý trực tiếp tại chỗ** cho tình huống phát sinh: đến phút 35, đại diện Risk và Marketing tranh luận vòng vo về chuyện "OTP chậm có phải lỗi khách hay không", trong khi một sếp ghé ngang nói *"Thôi cứ làm giống app đối thủ đi cho lẹ"*.

## Bài 6: Đánh giá elicitation đã đủ để viết đặc tả chưa?

Dưới đây là một ghi chú discovery lộn xộn sau 2 buổi họp về tính năng **chuyển tiền bằng QR** của VZ Wallet:

> 1. Marketing muốn nút tròn màu cam "Quét QR" ở góc dưới màn hình để tăng lượng giao dịch QR.
> 2. QR chuyển tiền sẽ miễn phí hoàn toàn cho người dùng (Sponsor có nhắc miệng ở hành lang là "chắc miễn phí để hút khách", chưa ai xác nhận với Finance).
> 3. Hạn mức chuyển QR/ngày: chắc giống chuyển P2P, sẽ hỏi lại anh Nam bên Risk sau.
> 4. Khi quét xong, ứng dụng phải tải nhanh và chạy ổn định vào giờ cao điểm.
> 5. Tech lead báo bên vendor hình như đã hỗ trợ chuẩn QR động rồi, chưa ai mở tài liệu API hay chạy thử.
> 6. CSKH yêu cầu tra được trạng thái giao dịch QR trong vòng 24 giờ gần nhất; nhưng ghi chú họp Operations lại nói hệ thống log chi tiết chỉ giữ lại 1 giờ cho giao dịch lỗi.
> 7. Chưa bàn chuyện người dùng quét mã QR bị hết hạn, mã QR bị chỉnh sửa số tiền, hoặc quét mã của ví/ngân hàng khác.
> 8. Không có ghi chép nào về việc thông báo cho khách, đối soát cuối ngày của Operations hay đào tạo CSKH khi ra mắt.

Yêu cầu:

1. Chấm trạng thái **Go / No-Go** cho việc bắt đầu viết đặc tả chi tiết (specification).
2. Với **từng dòng 1 đến 8**, chỉ rõ nó vi phạm tiêu chí sẵn sàng (readiness criterion) nào.
3. Chọn **3 khoảng trống chặn (blocking gaps)** nguy hiểm nhất phải đóng trước tiên; với mỗi gap ghi: hỏi ai, dùng kỹ thuật nào, và đầu ra cần nhận được để coi là xong.
