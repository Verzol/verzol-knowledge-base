# Lời giải Lab 05: Backlog và ưu tiên

## Bài 1: Dựng User Story Map và cắt Release 1 (MVP) vs Release 2

**1. Backbone gồm 4 hoạt động (trái sang phải theo hành trình người dùng):**

| Hoạt động | 1. Chọn người nhận | 2. Nhập và kiểm tra giao dịch | 3. Xác thực giao dịch | 4. Theo dõi kết quả và mở rộng |
|---|---|---|---|---|
| **Release 1 (MVP / Walking skeleton)** | (1) Chọn người nhận bằng số điện thoại; (2) Quét mã QR chuẩn điền sẵn thông tin | (4) Nhập số tiền và lời nhắn; (5) Kiểm tra số dư và hạn mức ngày | (6) Xác nhận bằng PIN/OTP | (8) Xem màn hình kết quả và lịch sử giao dịch kèm trạng thái |
| **Release 2 (Cải tiến & giữ chân)** | (3) Gợi ý 3 người nhận gần nhất | (9) Chuyển tiền định kỳ hằng tháng | - | (7) Chia sẻ ảnh biên lai đẹp qua MXH |

**2. Giải thích:** Nếu thiếu item ở bất kỳ hoạt động nào trong 4 hoạt động của Release 1, hành trình người dùng sẽ đứt gãy (ví dụ: không có bước 3 xác thực thì vi phạm an toàn tài chính và không được phép phát hành; không có bước 4 theo dõi thì người dùng không biết tiền đã đi hay chưa, gây bùng nổ khiếu nại CSKH). Lưu ý: mục (9) "chuyển tiền định kỳ" cũng có thể gắn ở hoạt động 2 hoặc 4 tùy góc nhìn nghiệp vụ, miễn rõ là tính năng lặp lại cho Release 2 chứ không chặn walking skeleton.

## Bài 2: Chuyển horizontal slice thành vertical slice

**1. Hai rủi ro khi giữ horizontal slicing (S1 -> S4):**

- **Không có giá trị dùng được cho tới khi xong S4:** Nếu Sprint hết giờ ở cuối S3 hoặc lỗi tích hợp bùng phát ở S4, người dùng và stakeholder không nhận được bất kỳ luồng QR nào chạy được.
- **Phát hiện lỗi nghiệp vụ và tích hợp rất muộn:** Việc chỉ nối UI với API ở S4 khiến team chỉ nhận ra thiếu field (ví dụ tên người nhận che một phần hoặc xử lý mã QR lỗi) vào phút chót, tốn công sửa lại cả DB lẫn API.

**2. Viết lại thành 3 vertical slices (mỗi slice đi xuyên UI + API + DB tối thiểu):**

- **Slice 1 (Walking skeleton - Quét QR nội bộ thành công):** Cho phép người dùng quét mã QR tĩnh của ví VZ Wallet, hiển thị tên người nhận (che một phần) và số tiền, bấm xác nhận chuyển tiền thành công. Gồm bảng giao dịch tối thiểu, API decode + chuyển tiền lõi, và màn hình quét + xác nhận cơ bản. Demo cuối slice: quét 1 mã thật trên máy test và trừ/cộng tiền thành công.
- **Slice 2 (Kiểm tra lỗi và hạn mức khi quét QR):** Xử lý mã QR sai định dạng/hết hạn, kiểm tra số dư không đủ và hạn mức ngày, cho phép chuyển sang nhập tay nếu quét lỗi. Mở rộng validation ở API, lưu mã lỗi/trạng thái trong DB và hiển thị thông báo rõ trên UI. Demo cuối slice: quét mã lỗi và vượt hạn mức đều bị chặn gọn gàng.
- **Slice 3 (Hiển thị biên lai và lịch sử giao dịch QR):** Lưu nguồn giao dịch (`QR`) và hiển thị nhãn QR rõ ràng trong lịch sử giao dịch kèm màn hình kết quả chi tiết. Demo cuối slice: người dùng tra lại được đúng giao dịch vừa quét và thấy trạng thái thành công/thất bại.

## Bài 3: Phân loại MoSCoW dưới deadline cố định (20 person-days)

**1. Rủi ro của bảng xếp loại ban đầu:**
Theo hướng dẫn DSDM của Agile Business Consortium, nhóm Must Have không nên vượt quá **60% tổng effort** (`12 PD` trên quỹ `20 PD`). Bảng ban đầu xếp tới **18 PD (90%)** vào Must Have, không còn vùng đệm dự phòng (contingency buffer). Chỉ cần 1 tính năng lõi phát sinh 2-3 ngày là toàn bộ Release 1 trễ hạn hoặc giao thiếu chức năng an toàn.

**2. Phân loại lại để đạt chuẩn 60% / 20% / 20% trên tổng 20 PD:**

| Nhóm | ID | Hạng mục | Effort (PD) | Tổng nhóm | Tỷ lệ trên 20 PD | Workaround / lý do |
|---|---|---|---:|---:|---:|---|
| **M (Must)** | F1, F2, F3 | P2P SĐT (5) + Quét QR (4) + Hạn mức & audit log (3) | 5 + 4 + 3 | **12 PD** | **60%** | Không có 3 mục này thì không đủ luồng lõi hoặc vi phạm an toàn/kiểm toán |
| **S (Should)** | F4, F5 | Thông báo đẩy (2) + Trang tra cứu nhanh CSKH (2) | 2 + 2 | **4 PD** | **20%** | Thiếu F4: người dùng tạm xem kết quả/lịch sử trong app. Thiếu F5: CSKH tạm tra cứu qua công cụ truy vấn nội bộ/DB trong giai đoạn pilot |
| **C (Could)** | F6, F7 | Gợi ý 3 người gần nhất (2) + Chia sẻ biên lai ảnh (2) | 2 + 2 | **4 PD** | **20%** | Vùng đệm dự phòng: nếu Sprint trễ, cắt F6 hoặc F7 trước mà không ảnh hưởng cốt lõi |
| **W (Won't this time)** | F8 | Cashback gamification (6) | 6 (ngoài quỹ) | **0 PD cam kết** | **0%** | Chuyển sang release sau để đo hành vi chuyển tiền tự nhiên trước |

Kiểm tra cộng tổng: `12 + 4 + 4 = 20 PD` (`60% + 20% + 20% = 100%`).

## Bài 4: Tính điểm RICE và kiểm tra độ nhạy

Công thức: `RICE = (Reach * Impact * Confidence) / Effort`.

**1. Điểm RICE gốc và thứ hạng:**

| Hạng | ID | Phép tính | Điểm RICE |
|---:|---|---|---:|
| 1 | A | `(12,000 * 1 * 0.8) / 1 = 9,600 / 1` | **9,600** |
| 2 | C | `(6,000 * 2 * 1.0) / 1.5 = 12,000 / 1.5` | **8,000** |
| 3 | E | `(5,000 * 2 * 0.5) / 2 = 5,000 / 2` | **2,500** |
| 4 | B | `(8,000 * 1 * 0.5) / 2 = 4,000 / 2` | **2,000** |
| 5 | D | `(4,000 * 0.5 * 1.0) / 2.5 = 2,000 / 2.5` | **800** |

**2. Kiểm tra độ nhạy 1 (chỉ nâng Confidence của B và E từ 50% lên 100%):**
- Điểm mới của **B**: `(8,000 * 1 * 1.0) / 2 = 4,000` (tăng gấp đôi từ `2,000`).
- Điểm mới của **E**: `(5,000 * 2 * 1.0) / 2 = 5,000` (tăng gấp đôi từ `2,500`).
- Thứ hạng: A (`9,600`) -> C (`8,000`) -> E (`5,000`) -> B (`4,000`) -> D (`800`). Hai ý tưởng chưa có bằng chứng đột nhiên thu hẹp đáng kể khoảng cách với A và C.

**3. Kiểm tra độ nhạy 2 (nâng Reach của B lên 20,000 và giữ Confidence = 100%):**
- Điểm mới của **B**: `(20,000 * 1 * 1.0) / 2 = 10,000` (gấp **5 lần** điểm thật `2,000`).
- Sai lầm quyết định: **B nhảy từ hạng 4 lên hạng 1**, vượt cả **A (`9,600`)** lẫn **C (`8,000`)** vốn có dữ liệu chắc chắn hơn. Team bị dẫn dắt làm tính năng chia sẻ ảnh biên lai chưa kiểm chứng thay vì cải thiện tốc độ chuyển lại cho người dùng thật.

## Bài 5: Hòa giải xung đột khi MoSCoW là Must nhưng RICE thấp

**1. Hai lý do RICE của D thấp (`800`) dù ưu tiên thực tế rất cao:**
- **Reach nhỏ nhưng hậu quả pháp lý lớn:** Chỉ 4,000 user/quý có giao dịch trên 2 triệu VND, trong khi công thức RICE nhân trực tiếp theo số user nên các mục phục vụ số đông luôn áp đảo.
- **Impact được chấm theo góc nhìn tiện lợi người dùng (`0.5`), không phản ánh rủi ro tuân thủ/phạt pháp lý.** Effort lại lớn (`2.5` person-months) nên mẫu số kéo điểm xuống thấp nhất.

**2. Cách trao đổi với Growth để thống nhất thứ tự:**
- Trích dẫn đúng khuyến nghị của Intercom: *"RICE scores shouldn't be used as a hard and fast rule."* Một hạng mục có thể phải làm trước thứ tự điểm số khi nó là **dependency** hoặc điều kiện bắt buộc để vận hành (**table stakes** / tuân thủ).
- Áp dụng phép thử **MoSCoW (DSDM)**: *nếu thiếu D đến hạn quy định thì chuyện gì xảy ra?* VZ Wallet có thể phải tạm khóa chuyển tiền > 2 triệu VND hoặc bị phạt pháp lý. Vì vậy **D là Must Have**.
- Kết luận rõ hai bước: (1) khóa **D** vào lộ trình tuân thủ trước để bảo vệ quyền vận hành sản phẩm, (2) dùng điểm **RICE** để xếp hạng phần công sức còn lại cho Growth (**A: `9,600` làm trước C: `8,000`**, hoãn B và E cho tới khi có dữ liệu thực nghiệm).

## Bài 6: Phân tích ảnh hưởng cho Change Request giữa sprint

**1. Bảng impact analysis:**

| Khía cạnh | Phân tích cho CR "Hạn mức 24 giờ trượt" |
|---|---|
| Sprint Goal | CR **củng cố** Sprint Goal ("chuyển tiền P2P cơ bản an toàn") chứ không làm Sprint Goal lỗi thời. |
| Effort và capacity | Cần `2.5 PD` (sửa query DB, API kiểm tra hạn mức, test biên múi giờ). Sprint hiện đã kín kế hoạch, không tự nhiên dư `2.5 PD`. |
| Scope đánh đổi (swap) | Item *"Cập nhật biểu tượng gợi ý danh bạ"* tốn đúng `2.5 PD`, chưa bắt đầu và không nằm trên đường tới hạn của Sprint Goal. |
| Truy vết và dependency | Ảnh hưởng API kiểm tra hạn mức, query tính tổng giao dịch theo timestamp UTC, test case biên `23:55 -> 00:05`, tài liệu hướng dẫn CSKH và thông báo lỗi cho người dùng (lưu ý hiệu năng query trên bảng giao dịch). |
| Rủi ro và chi phí trễ | Quy định chưa bắt buộc ngay tuần này, nhưng lỗ hổng lách hạn mức có thể gây thất thoát gian lận thật ngay khi mở chuyển tiền nếu chậm vá. |

**2. Quyết định đề xuất: (b) Thương lượng swap ngang với item không gắn chặt Sprint Goal.**
- **Vì sao chọn (b):** Phù hợp đúng nguyên tắc Scrum Guide 2020 (*thương lượng lại phạm vi Sprint Backlog giữa Developers và PO mà không làm nguy hại Sprint Goal*). Sprint vẫn giữ đúng mục tiêu giao dịch P2P an toàn và đóng được lỗ hổng rủi ro gian lận trước khi ra mắt.
- **Vì sao không chọn (a) nhận thêm không bỏ gì:** Nhét thêm `2.5 PD` vào sprint đã kín sẽ gây quá tải, ép cắt QA/review và **làm nguy hại Sprint Goal**.
- **Vì sao không chọn (c) dời sang sprint sau:** Hoàn toàn có thể cân nhắc nếu team đánh giá chưa mở traffic thật trong sprint này; tuy nhiên vì có sẵn một item `2.5 PD` chưa làm và không phục vụ mục tiêu cốt lõi, hoán đổi ngay giúp giảm rủi ro gian lận sớm hơn mà không phải lùi mốc phát hành.
- **Vì sao không chọn (d) hủy sprint:** Theo Scrum Guide 2020, chỉ hủy sprint khi **Sprint Goal trở nên lỗi thời**. Ở đây Sprint Goal vẫn còn nguyên giá trị; hủy sprint sẽ lãng phí toàn bộ kế hoạch của team.

**Điểm bẫy hay gặp:** Nếu PO tự ý ra lệnh swap mà không bàn với Developers (về độ phức tạp test múi giờ và rủi ro hiệu năng query), team có thể vỡ tiến độ. Theo Scrum Guide 2020, scope swap phải là sự **thương lượng giữa PO và Developers**.
