# Lab 03: Mô hình hóa quy trình và dữ liệu (VZ Wallet)

Bối cảnh: VZ Wallet đang xây dựng lại tính năng chuyển tiền P2P qua cổng ngân hàng đối tác (**Partner Bank**). Tính năng có xác thực OTP khi số tiền > 1.000.000 VND, gửi thông báo đẩy (push notification), ghi nhật ký kiểm toán (audit log), nhận webhook từ đối tác, và chạy job đối soát khi giao dịch bị timeout.

Làm từng bài ra giấy hoặc file nháp. Chỉ mở [solution.md](solution.md) sau khi bạn đã tự hoàn thành.

## Bài 1: Chọn đúng mô hình cho từng câu hỏi

Với mỗi câu hỏi dưới đây từ stakeholder hoặc dev, chọn **một** mô hình phù hợp nhất trong danh sách: `BPMN`, `Use case`, `Sequence diagram`, `State diagram`, `Conceptual data model`. Giải thích ngắn gọn vì sao mô hình đó hợp hơn các mô hình còn lại.

1. "Nếu Partner Bank trả về lỗi `504 Timeout` rồi 10 phút sau gửi webhook báo đã quyết toán, giao dịch có được phép nhảy từ `failed` sang `success` không?"
2. "Trong quy trình xử lý giao dịch treo kéo dài quá 24 giờ, khi nào hệ thống tự động dừng và chuyển sang bộ phận Vận hành (Ops) liên hệ Partner Bank?"
3. "Khi `API Gateway` gửi yêu cầu chuyển tiền xuống `Wallet Core`, `Wallet Core` trả phản hồi ngay hay chờ `Partner Bank` xử lý xong? Thông báo đẩy chạy đồng bộ hay bất đồng bộ?"
4. "Một khách hàng mới mở app muốn biết: nếu họ nhập sai OTP 3 lần thì màn hình hiển thị gì và có bị trừ tiền tạm giữ chưa?"
5. "Cuối tháng kế toán cần đối chiếu lại số dư của ví X. Chúng ta cần những bảng nào và lưu bút toán thế nào để không bị mất lịch sử khi có hoàn tiền?"
6. "Người dùng chuyển tiền cho một số điện thoại chưa đăng ký ví: có cần vẽ thành luồng rẽ nhánh trong kịch bản người dùng kèm postcondition khi hủy không?"

## Bài 2: Bắt lỗi trong mô tả BPMN chuyển tiền P2P

Dưới đây là bản nháp mô tả một sơ đồ BPMN Collaboration cho luồng chuyển tiền P2P của VZ Wallet. Bản nháp này có **5 lỗi thiết kế BPMN**. Hãy chỉ ra đủ 5 lỗi, giải thích hậu quả nếu dev làm theo, và nêu cách sửa.

> **Bản nháp BPMN:**
> - **Pool 1: VZ Wallet** (chỉ có 1 lane duy nhất chứa cả Mobile App, Wallet Core, Ops, và Partner Bank Gateway).
> 1. Bắt đầu -> `Người dùng nhập lệnh chuyển tiền`.
> 2. Đi tới **Parallel Gateway (`+`)** để kiểm tra số tiền:
>    - Nhánh A (`amount > 1.000.000 VND`): `Xác thực OTP`.
>    - Nhánh B (`amount < 1.000.000 VND`): `Bỏ qua OTP`.
> 3. Hai nhánh nhập vào **Exclusive Gateway (`X`)**, rồi đi tới task `Gửi lệnh sang Partner Bank`.
> 4. Vẽ **mũi tên nét liền (sequence flow)** nối trực tiếp từ `Gửi lệnh sang Partner Bank` sang task `Hạch toán chuyển tiền` nằm trong **Pool 2: Partner Bank**.
> 5. Sau khi hạch toán, ở VZ Wallet vẽ **Exclusive Gateway (`X`)** với 2 nhánh: `Gửi push notification` và `Ghi audit log`.
> 6. Hai nhánh đó nhập vào **Parallel Gateway (`+`)** rồi đi tới sự kiện kết thúc `Hoàn tất`.

Gợi ý kiểm tra: đừng bỏ sót điều kiện biên (`amount = 1.000.000 VND`), loại gateway split/join, pool/lane, và loại mũi tên.

## Bài 3: Viết đặc tả Use Case gọn cho chuyển tiền P2P

Viết một bản **use case specification** gọn cho use case `Chuyển tiền P2P qua VZ Wallet` gồm đủ 7 mục:

1. **Goal** (1 câu).
2. **Primary actor & Secondary actors**.
3. **Preconditions** (ít nhất 2 điều kiện).
4. **Trigger**.
5. **Main success scenario** (6 đến 8 bước đánh số, từ lúc người dùng bấm chuyển tiền đến lúc hiển thị kết quả thành công).
6. **Alternative & Exception flows** (viết ít nhất 3 nhánh đánh số bám theo bước rẽ nhánh: ví dụ sai OTP 3 lần, không đủ số dư/vượt hạn mức, và Partner Bank bị timeout).
7. **Postconditions**: tách rõ **Success postcondition** và **Failure / Timeout postcondition**.

## Bài 4: Sắp xếp và sửa Sequence Diagram có xử lý timeout

Các thành phần (lifelines) theo thứ tự trái sang phải: `App`, `API Gateway`, `Wallet Core`, `Partner Bank`, `Notification Service`.

Dưới đây là danh sách các thông điệp đang bị **xếp lộn xộn** và **thiếu/sai 2 chi tiết quan trọng** (liên quan đến timeout và sync/async):

- (A) `Partner Bank` -> `Wallet Core`: trả về HTTP `200 OK (settled)` hoặc `504 Timeout` (hiện đang vẽ như chỉ có mỗi `200 OK`, chưa có nhánh timeout).
- (B) `Notification Service` -> `App`: gửi push notification (đang vẽ đồng bộ `Wallet Core` đứng chờ gửi push xong mới trả kết quả cho user).
- (C) `Wallet Core` -> `Partner Bank`: gửi lệnh chuyển tiền kèm `idempotency_key`.
- (D) `App` -> `API Gateway`: `POST /transfers` kèm `idempotency_key`.
- (E) `Wallet Core`: ghi `Transfer (status=pending)` và tạo bút toán `hold` trong DB.
- (F) `API Gateway` -> `Wallet Core`: chuyển tiếp yêu cầu (sau khi xác thực JWT).
- (G) `Wallet Core` -> `API Gateway` -> `App`: trả phản hồi trạng thái hiện tại (`success` hoặc `unknown`).
- (H) `Wallet Core` -> `Notification Service`: đẩy event thông báo (khi giao dịch `success`).

Yêu cầu:

1. Sắp xếp lại đúng thứ tự thực hiện từ trên xuống dưới (kể cả nội dung trong khối `alt` khi xử lý kết quả từ `Partner Bank`).
2. Chỉ rõ mũi tên nào là **synchronous** (đồng bộ) và mũi tên nào là **asynchronous** (bất đồng bộ).
3. Viết rõ logic nhánh **`[504 Timeout / network drop]`** trong khối `alt`, đảm bảo không báo nhầm thành `failed` và nêu rõ bước tiếp theo bằng webhook hoặc reconciliation job.

## Bài 5: Hoàn thiện bảng chuyển trạng thái giao dịch

VZ Wallet dùng 6 trạng thái: `initiated`, `pending`, `unknown`, `success`, `failed`, `reversed`.

Với mỗi cặp chuyển trạng thái dưới đây, điền **Hợp lệ?** (`Có` / `Không`), **Sự kiện / điều kiện kích hoạt** (nếu `Có`), hoặc **Lý do cấm & cách xử lý an toàn** (nếu `Không`):

| # | Từ trạng thái | Sang trạng thái | Hợp lệ? | Điều kiện kích hoạt / Lý do cấm |
|---|---|---|---|---|
| 1 | `initiated` | `pending` | | |
| 2 | `initiated` | `failed` | | |
| 3 | `pending` | `unknown` | | |
| 4 | `pending` | `success` | | |
| 5 | `pending` | `failed` | | |
| 6 | `unknown` | `success` | | |
| 7 | `unknown` | `failed` | | |
| 8 | `failed` | `success` | | |
| 9 | `success` | `pending` | | |
| 10 | `success` | `reversed` | | |

Sau bảng, trả lời thêm 1 câu: nếu Partner Bank bị timeout ở trạng thái `pending` và bạn bỏ hẳn trạng thái `unknown`, chuyện gì xảy ra với khách hàng?

## Bài 6: Phác thảo mô hình dữ liệu khái niệm (conceptual data model)

Một dev mới đề xuất thiết kế DB cho tính năng chuyển tiền chỉ với 2 bảng: `Wallet(wallet_id, user_id, balance)` và `Transfer(transfer_id, from_wallet, to_wallet, amount, status)`. Khi chuyển tiền, hệ thống chạy lệnh `UPDATE Wallet SET balance = balance - amount`.

1. Nêu **2 rủi ro kiểm toán / đối soát** cụ thể của thiết kế 2 bảng này.
2. Mở rộng mô hình gồm đúng 5 thực thể sau: `Wallet`, `Transfer`, `LedgerEntry`, `WebhookEvent`, `ReconciliationJob`. Với mỗi thực thể, liệt kê:
   - 3 đến 5 thuộc tính (attribute) quan trọng nhất (nhớ gắn `idempotency_key` hoặc khóa duy nhất ở đúng chỗ).
   - Mối quan hệ và bản số (cardinality: `1-N`, `0..1-N`...) với các thực thể khác.
3. Giải thích ngắn gọn: khi một giao dịch `success` bị hoàn tiền (`reversed`), bảng `LedgerEntry` xử lý thế nào (có `UPDATE` hay `DELETE` dòng cũ không)?
