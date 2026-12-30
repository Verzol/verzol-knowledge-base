# Lab 05: Backlog và ưu tiên (story map, slicing, MoSCoW, RICE, change request)

Bối cảnh: **VZ Wallet** chuẩn bị phát hành **Release 1 (MVP)** cho tính năng chuyển tiền P2P và quét mã QR. Team có 2 tuần (10 ngày làm việc) cho sprint hiện tại và nhận nhiều yêu cầu cạnh tranh từ Marketing, Risk, CSKH và Growth.

Quy ước: làm từng bài ra giấy hoặc file nháp trước. Chỉ mở [solution.md](solution.md) sau khi bạn đã tự hoàn thành tất cả các bài.

## Bài 1: Dựng User Story Map và cắt Release 1 (MVP) vs Release 2

Cho 9 nhu cầu/tính năng rời rạc đang nằm lẫn trong Product Backlog phẳng của tính năng chuyển tiền P2P/QR:

1. Chọn người nhận bằng số điện thoại.
2. Quét mã QR chuẩn để điền sẵn người nhận và số tiền.
3. Gợi ý 3 người nhận gần nhất.
4. Nhập số tiền và lời nhắn chuyển tiền.
5. Kiểm tra số dư và hạn mức ngày trước khi cho phép gửi.
6. Xác nhận giao dịch bằng PIN/OTP.
7. Chia sẻ ảnh biên lai đẹp qua mạng xã hội.
8. Xem màn hình kết quả và lịch sử giao dịch kèm trạng thái.
9. Thiết lập lịch chuyển tiền tự động hằng tháng.

Yêu cầu:

- Xếp các mục trên vào **backbone** gồm 4 hoạt động (user activities) từ trái sang phải theo trình tự hành trình người dùng.
- Chỉ ra lát cắt **Release 1 (MVP / walking skeleton)** tối thiểu đủ để người dùng hoàn tất một giao dịch an toàn từ đầu đến cuối, và lát cắt **Release 2** (cải tiến và giữ chân người dùng).
- Giải thích ngắn: nếu một trong 4 hoạt động thiếu hẳn item ở Release 1 thì người dùng gặp vấn đề gì?

## Bài 2: Chuyển horizontal slice thành vertical slice

Team kỹ thuật đề xuất chia backlog Sprint tới cho luồng **chuyển tiền bằng QR** thành 4 story sau:

- S1: "Thiết kế và tạo bảng DB lưu mã QR và thông tin giao dịch."
- S2: "Xây API giải mã QR và API kiểm tra số dư ví."
- S3: "Xây màn hình mở camera quét QR và màn hình xác nhận."
- S4: "Viết script tích hợp UI với API và kiểm thử toàn luồng."

Yêu cầu:

- Giải thích 2 rủi ro cụ thể nếu team giữ cách chia horizontal slicing này.
- Viết lại thành **3 vertical slices** độc lập theo luồng giá trị người dùng (mỗi slice nêu rõ phần UI, API, DB tối thiểu nằm gọn bên trong và kết quả người dùng demo được cuối slice).

## Bài 3: Phân loại MoSCoW dưới deadline cố định (20 person-days)

Quỹ công sức cố định của **Release 1** là **20 person-days (PD)**. Tổng 8 yêu cầu gửi lên tốn **26 PD**, và các bên ban đầu đang đẩy **18 PD (90%)** vào nhóm Must Have:

| ID | Hạng mục | Bộ phận đề xuất | Effort (PD) | Xếp loại ban đầu |
|---|---|---|---:|---|
| F1 | Chuyển tiền bằng số điện thoại (luồng cơ bản + kiểm tra số dư) | Growth | 5 | Must |
| F2 | Quét mã QR chuẩn để điền người nhận và số tiền | Growth | 4 | Must |
| F3 | Kiểm soát hạn mức ngày và ghi audit log giao dịch tối thiểu | Risk | 3 | Must |
| F4 | Thông báo đẩy cho người gửi và người nhận sau giao dịch | CSKH | 2 | Must |
| F5 | Trang tra cứu nhanh trạng thái giao dịch cho CSKH | CSKH | 2 | Must |
| F6 | Gợi ý 3 người nhận gần nhất trên màn hình chuyển tiền | Growth | 2 | Must |
| F7 | Chia sẻ biên lai giao dịch dạng ảnh qua mạng xã hội | Marketing | 2 | Should |
| F8 | Chương trình hoàn tiền ngẫu nhiên (cashback) khi quét QR | Marketing | 6 | Won't |

Yêu cầu:

- Đánh giá rủi ro của bảng xếp loại ban đầu dựa trên hướng dẫn effort của DSDM (Agile Business Consortium).
- Phân loại lại cả 8 mục vào `M`, `S`, `C`, `W` sao cho tổng effort cam kết (`M + S + C`) bằng đúng `20 PD`, và tỷ lệ effort `M / S / C` sát chuẩn **60% / 20% / 20%**.
- Với mỗi mục bạn hạ từ `Must` xuống `Should` hoặc `Could`, ghi rõ cách xử lý tạm (workaround) hoặc lý do Release 1 vẫn vận hành hợp lệ khi thiếu mục đó.

## Bài 4: Tính điểm RICE và kiểm tra độ nhạy

Dùng công thức Intercom: `RICE = (Reach * Impact * Confidence) / Effort`.
Đơn vị: `Reach` = số người dùng bị ảnh hưởng mỗi **quý**, `Effort` = **person-months**.

| ID | Hạng mục | Reach | Impact | Confidence | Effort |
|---|---|---:|---:|---:|---:|
| A | Gợi ý 3 người nhận gần nhất | 12,000 | 1 | 80% | 1 |
| B | Biên lai giao dịch dạng ảnh để chia sẻ MXH | 8,000 | 1 | 50% | 2 |
| C | Nút "Chuyển lại" trong lịch sử giao dịch | 6,000 | 2 | 100% | 1.5 |
| D | Xác thực sinh trắc học cho giao dịch > 2 triệu VND (quy định tuân thủ mới) | 4,000 | 0.5 | 100% | 2.5 |
| E | Chuyển tiền định kỳ hằng tháng | 5,000 | 2 | 50% | 2 |

Yêu cầu:

1. Tính chính xác điểm RICE cho từng hạng mục A, B, C, D, E và xếp thứ tự từ cao xuống thấp.
2. **Kiểm tra độ nhạy 1 (Confidence):** Nếu đội ngũ lạc quan quá mức đổi `Confidence` của **B** và **E** từ `50%` lên `100%` (giữ nguyên các số khác), điểm mới của B và E là bao nhiêu? Thứ hạng thay đổi thế nào?
3. **Kiểm tra độ nhạy 2 (Reach + Confidence):** Nếu Marketing phỏng đoán `Reach` của **B** là `20,000` (thay vì `8,000`) và giữ `Confidence = 100%`, điểm mới của B là bao nhiêu và điều đó tạo ra quyết định sai gì?

## Bài 5: Hòa giải xung đột khi MoSCoW là Must nhưng RICE thấp

Nhìn lại bảng điểm ở Bài 4: hạng mục **D (Xác thực sinh trắc học cho giao dịch > 2 triệu VND)** đứng cuối bảng về điểm RICE, nhưng bộ phận Risk và Pháp chế phân loại D là **Must Have** trước thời hạn quy định.

Yêu cầu:

- Nêu 2 lý do vì sao điểm RICE của D thấp dù D lại là ưu tiên cao nhất.
- Trình bày cách bạn giải thích cho Growth (nhóm đang muốn làm A và C trước dựa trên điểm RICE) để hai bên thống nhất thứ tự thực hiện. Gắn lập luận với khuyến nghị của Intercom và phép thử MoSCoW của DSDM.

## Bài 6: Phân tích ảnh hưởng cho Change Request giữa sprint

Tình huống: **Sprint Goal** hiện tại là *"Người dùng thực hiện thành công chuyển tiền P2P cơ bản an toàn và ghi nhận đầy đủ lịch sử giao dịch"*. Sprint kéo dài **10 ngày làm việc**. Vào **ngày thứ 4**, bộ phận Risk gửi yêu cầu khẩn cấp:

> "Đổi quy tắc hạn mức chuyển tiền ngày từ **theo ngày lịch (00:00 - 23:59)** sang **24 giờ trượt (rolling 24 hours)**, áp dụng ngay trong sprint này để ngăn một kịch bản lách hạn mức vừa phát hiện (chuyển sát 23:55 và 00:05)."

Dữ liệu đội phát triển báo về:
- Đổi logic và truy vấn tổng giao dịch 24 giờ trượt tốn **2.5 person-days** (gồm sửa DB query, API kiểm tra hạn mức, test biên múi giờ).
- Trong sprint đang có hạng mục **"Cập nhật biểu tượng gợi ý danh bạ trên màn hình nhập số điện thoại"** tốn **2.5 person-days** chưa bắt đầu (không nằm trực tiếp trong đường tới hạn của Sprint Goal).
- Quy định pháp lý không bắt buộc đổi trong tuần này, nhưng Risk ước tính rủi ro lách hạn mức có thể gây thiệt hại gian lận cao nếu kéo dài quá 1 tháng.

Yêu cầu:

1. Điền bảng **impact analysis** đủ 5 khía cạnh: Sprint Goal, Effort và capacity, Scope đánh đổi (swap), Truy vết và dependency, Rủi ro và chi phí trễ.
2. Chọn 1 trong 4 quyết định theo Scrum Guide 2020: (a) nhận thêm không bỏ gì, (b) thương lượng swap ngang với item khác, (c) dời sang Product Backlog cho sprint sau, (d) hủy sprint. Giải thích vì sao quyết định bạn chọn tốt hơn 3 lựa chọn còn lại.
