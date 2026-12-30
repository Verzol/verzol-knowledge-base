# Lời giải Lab 01: Vai trò và các loại requirement

Các bài 4 và 5 không có một đáp án duy nhất. Lời giải dưới đây là cách làm hợp lý nhất theo bài học; đáp án khác vẫn đúng nếu lý do chặt chẽ.

## Bài 1: Phân loại requirement

| Câu | Loại | Lý do |
|---|---|---|
| 1 | B | Mục tiêu kinh doanh, nói vì sao làm, không chứa giải pháp |
| 2 | S | Nhu cầu của nhóm người dùng. Câu không chọn cách nhận diện người nhận (số điện thoại, QR...), đó là việc của solution requirement |
| 3 | F | Hành vi và thông tin hệ thống phải xử lý |
| 4 | NF | Chất lượng (thời gian phản hồi) dưới một điều kiện (giờ cao điểm) |
| 5 | T | Chỉ cần trong lúc chuyển từ hệ thống cũ sang hệ thống mới, xong là hết |
| 6 | S | Nhu cầu của nhóm CSKH. Chưa nói hệ thống làm thế nào |
| 7 | NF | Điều kiện môi trường mà giải pháp phải chạy được. Có tài liệu xếp loại này vào ràng buộc (constraint); xếp NF theo định nghĩa của IIBA là hợp lý |
| 8 | T | Đào tạo nhân viên hiện tại để chuyển sang cách làm mới. IIBA xếp loại này vào transition |
| 9 | F | Quy tắc nghiệp vụ hệ thống phải thực hiện |
| 10 | B | Kết quả kinh doanh đo được |

Lỗi hay gặp:

- Xếp câu 6 vào F. Câu này nói nhóm CSKH cần gì, chưa nói màn hình hay chức năng nào. Một solution requirement suy ra từ nó có thể là "Màn hình tra cứu giao dịch theo mã giao dịch hoặc số điện thoại".
- Xếp câu 8 vào F hoặc NF. Nếu là đào tạo nhân viên mới vào làm **sau** go-live thì mới thuộc solution requirement.
- Xếp câu 1 vào S vì có chữ "người dùng". Câu 1 là mục tiêu của công ty, không phải nhu cầu của người dùng.

## Bài 2: Giải pháp đội lốt nhu cầu

| Câu | Phần là giải pháp | Nhu cầu thật | Giải pháp khác |
|---|---|---|---|
| 1 | Nút, màu xanh, vị trí màn hình chính, công nghệ QR | Người dùng muốn bắt đầu chuyển tiền thật nhanh khi đang đứng trước người nhận, không phải nhập thông tin | Chạm hai điện thoại, chọn từ danh bạ gần đây, phím tắt trên màn hình khóa |
| 2 | "Xây lại ứng dụng bằng framework mới" | Tăng doanh thu từ chuyển tiền. Cần hỏi tiếp: doanh thu đang thấp vì đâu (ít người dùng, phí, tỷ lệ bỏ giữa chừng)? | Giảm số bước chuyển tiền, chương trình ưu đãi phí, sửa lỗi đang làm người dùng bỏ ngang |
| 3 | OTP 6 số, gửi qua SMS, áp cho mọi giao dịch | Xác thực đúng chủ tài khoản đang thực hiện giao dịch, ở mức an toàn mà quy định và khẩu vị rủi ro yêu cầu | Xác thực sinh trắc học trên thiết bị đã đăng ký, OTP trong ứng dụng, xác thực theo mức rủi ro (giao dịch nhỏ với người nhận quen thì bớt bước) |

Điểm cần nhớ: câu 3 có thể có ràng buộc quy định thật. Khi đó BA ghi ràng buộc đó là một requirement riêng, có nguồn trích dẫn, chứ không bỏ đi. Việc của BA là tách "điều bắt buộc" khỏi "cách làm mà người yêu cầu nghĩ tới đầu tiên".

## Bài 3: Tìm requirement bị sót

Danh sách 1, 2, 3, 6, 9 có B, S, F nhưng **thiếu hẳn NF và T**.

Ví dụ câu trả lời tốt:

| Loại | Requirement | Hậu quả nếu sót |
|---|---|---|
| NF | Hệ thống xử lý được 200 giao dịch chuyển tiền mỗi giây mà thời gian phản hồi vẫn đạt mục tiêu | Ngày có chương trình khuyến mãi, hệ thống quá tải, giao dịch treo hàng loạt |
| NF | Mọi giao dịch chuyển tiền được ghi log đủ để truy lại người thực hiện, thời gian, số tiền, kết quả, lưu tối thiểu theo thời hạn công ty quy định | Không trả lời được khiếu nại hoặc yêu cầu kiểm tra, không chứng minh được giao dịch |
| T | Chạy song song hệ thống cũ và mới 2 tuần, đối chiếu giao dịch hằng ngày trước khi tắt hệ thống cũ | Lỗi đối soát chỉ lộ ra sau khi đã tắt hệ thống cũ, không còn đường lùi |
| T | Gửi thông báo cho toàn bộ người dùng hiện tại về thay đổi trong cách chuyển tiền ít nhất 7 ngày trước go-live | Người dùng bối rối, cuộc gọi CSKH tăng vọt trong tuần đầu |

Một câu như "Hệ thống phải nhanh và an toàn" không đạt, vì không kiểm được.

## Bài 4: Ai làm, ai chịu trách nhiệm cuối

Scrum Guide chỉ quy định PO chịu trách nhiệm cuối cho Product Backlog management (dòng 1, 2, 4). A ở các dòng 3, 5, 6, 7, 8 là cách chia phổ biến, không phải quy định của Scrum Guide.

| Việc | R | A | Ghi chú |
|---|---|---|---|
| 1. Thứ tự Product Backlog | PO | PO | Scrum Guide giao việc ordering cho PO |
| 2. Acceptance criteria chi tiết | BA | PO | Viết Product Backlog item là việc PO có thể ủy quyền, nhưng PO vẫn chịu trách nhiệm cuối |
| 3. Luồng xử lý timeout | BA | PO | Phân tích ngoại lệ là việc điển hình của BA. A = PO vì luồng này là một phần của Product Backlog item (thực hành phổ biến) |
| 4. Product Goal | PO | PO | Scrum Guide giao cho PO xây dựng và truyền đạt Product Goal |
| 5. Ngân sách, tiến độ, rủi ro hợp đồng vendor | PM | PM | Cam kết dự án và hợp đồng nằm ngoài Scrum Guide; trong nhiều công ty A có thể là sponsor |
| 6. Phân tích ảnh hưởng khi đổi cách tính hạn mức | BA | PO | Thực hành phổ biến: BA chỉ ra story, quy tắc, test bị ảnh hưởng; PO quyết định nhận thay đổi và đặt nó vào đâu trong backlog |
| 7. Kế hoạch đào tạo CSKH | PM (lịch, nguồn lực), BA (nội dung) | PM | Đây là transition requirement: BA viết nội dung cần đào tạo, PM đưa vào kế hoạch go-live |
| 8. Trả lời câu hỏi quy tắc tính phí giữa sprint | BA | PO | Thực hành phổ biến. Nếu câu trả lời làm đổi scope, BA phải đưa về PO quyết định |

Lỗi hay gặp:

- Ghi A = BA cho việc 2. Theo Scrum Guide, PO có thể giao việc nhưng vẫn là người chịu trách nhiệm cuối cho Product Backlog item.
- Ghi R = PO cho mọi việc. PO sẽ thành nút cổ chai như ví dụ trong bài học.

## Bài 5: BRD/SRS hay chỉ Product Backlog

| Tình huống | Lựa chọn | Lý do |
|---|---|---|
| 1. Vendor, giá cố định, kiểm toán | (a) BRD/SRS đầy đủ kèm backlog | Nghiệm thu theo tài liệu đã ký nên tài liệu là căn cứ hợp đồng. Kiểm toán cần bằng chứng yêu cầu đã được duyệt |
| 2. Startup thử "chia hóa đơn nhóm" | (b) Chỉ Product Backlog | Đang thử giả thuyết, tài liệu dày sẽ lỗi thời trước khi dùng. Team ngồi chung, hỏi đáp trực tiếp được |
| 3. Nạp tiền với 3 đối tác | (c) Kết hợp | Team nội bộ làm theo backlog, nhưng phần tích hợp cần đặc tả chi tiết (API, ánh xạ field, mã lỗi) để 3 đối tác làm song song mà không lệch nhau |

Câu trả lời yếu: chọn (a) cho tình huống 2 "cho chắc", hoặc chọn (b) cho tình huống 1 "vì team làm Agile". Mức tài liệu đi theo bối cảnh, không đi theo phương pháp team đang dùng.

## Bài 6: Truy vết

1. **F4 không truy ngược được** về stakeholder hay business requirement nào. Trước khi đưa vào sprint, hỏi người đề xuất nó phục vụ nhu cầu nào. Nếu tìm được (ví dụ một nhu cầu giữ chân người dùng gắn với B1), thêm liên kết. Nếu không, đưa ra khỏi phạm vi hoặc để PO quyết định. Làm một requirement không có lý do là "mạ vàng" (gold plating): tốn công mà không đóng góp vào mục tiêu.
2. **S3 chưa có solution requirement nào.** Nếu go-live như vậy, CSKH không có công cụ tra giao dịch, thời gian xử lý khiếu nại tăng, và mục tiêu giảm cuộc gọi khiếu nại (nếu có) không đạt.
3. **Bỏ S1 thì F1 mất lý do tồn tại**, và đóng góp của nhánh S1 vào B1 mất theo. Cần báo cho PO: B1 có thể khó đạt hơn. Nên đề xuất cách khác đáp ứng lo ngại của Risk (ví dụ giữ S1 nhưng thêm bước hiển thị tên người nhận để xác nhận) thay vì bỏ hẳn.
