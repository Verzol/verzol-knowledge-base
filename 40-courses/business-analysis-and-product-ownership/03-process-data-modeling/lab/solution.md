# Lời giải Lab 03: Mô hình hóa quy trình và dữ liệu (VZ Wallet)

Các bài 3 và 6 có thể trình bày khác nhau về tên thuộc tính hoặc câu chữ. Lời giải dưới đây là chuẩn tham khảo sát với lý thuyết bài học.

## Bài 1: Chọn đúng mô hình cho từng câu hỏi

| # | Mô hình phù hợp nhất | Lý do |
|---|---|---|
| 1 | `State diagram` | Câu hỏi về chuyển trạng thái hợp lệ hay bị cấm (`failed -> success`) của một bản ghi giao dịch. BPMN hay sequence không khóa rõ ma trận chuyển trạng thái hợp lệ/cấm |
| 2 | `BPMN` | Quy trình nghiệp vụ đầu-cuối có yếu tố thời gian (SLA 24 giờ) và bàn giao trách nhiệm giữa hệ thống tự động và bộ phận Ops |
| 3 | `Sequence diagram` | Câu hỏi trực tiếp về thứ tự gọi giữa các hệ thống và tính đồng bộ/bất đồng bộ trên đường đi thời gian |
| 4 | `Use case` | Kịch bản tương tác người dùng và luồng ngoại lệ (sai OTP 3 lần) kèm điều kiện sau (postcondition) bằng ngôn ngữ dễ đọc cho PO/QA |
| 5 | `Conceptual data model` | Câu hỏi về cấu trúc thực thể, khóa liên kết và cách lưu bút toán để giữ audit trail khi đối soát |
| 6 | `Use case` | Nhánh thay thế (alternative flow) của hành vi người dùng và postcondition khi hủy giao dịch |

## Bài 2: Bắt lỗi trong mô tả BPMN chuyển tiền P2P

Năm lỗi (thực tế có 6 chi tiết sai, gom gọn thành 5 nhóm lỗi chính):

| # | Lỗi trong bản nháp | Hậu quả nếu dev làm theo | Cách sửa |
|---|---|---|---|
| 1 | **Đặt sai Pool/Lane:** để `Partner Bank Gateway` cùng lane với `Mobile App`, `Wallet Core`, `Ops` (và không tách lane nội bộ) | Không phân biệt được trách nhiệm của từng vai trò nội bộ và dễ nhầm ranh giới đối tác bên ngoài | Trong `Pool 1: VZ Wallet`, tách lane rõ (`Mobile App`, `Wallet Core`, `Ops`). Đặt `Partner Bank` thành một Pool riêng biệt (`Pool 2`) |
| 2 | **Dùng sai Parallel Gateway (`+`) khi tách theo điều kiện số tiền** (và kết hợp nhầm với Exclusive join) | Ký hiệu `+` kích hoạt cả hai nhánh cùng lúc (vừa yêu cầu OTP vừa bỏ qua OTP), và khi đi qua Exclusive join (`X`) pass-through ở bước 3, lệnh `Gửi lệnh sang Partner Bank` sẽ bị chạy lặp hai lần | Đổi gateway tách ở bước 2 thành **Exclusive Gateway (`X`)**. Hợp nhánh ở bước 3 vẫn là **Exclusive Gateway (`X`)** (pass-through) |
| 3 | **Thiếu điều kiện biên `amount = 1.000.000 VND` và thiếu default flow** | Nhánh A là `> 1.000.000`, nhánh B là `< 1.000.000`. Đúng 1.000.000 VND không khớp nhánh nào, workflow engine báo incident/dừng luồng | Sửa nhánh A thành `amount > 1.000.000 VND` và đánh dấu nhánh B (`amount <= 1.000.000 VND`) là **default flow** |
| 4 | **Vẽ Sequence flow nét liền xuyên qua ranh giới hai Pool** | Ngụ ý VZ Wallet điều khiển trực tiếp quy trình nội bộ của Partner Bank, sai chuẩn BPMN 2.0.2 | Đổi thành **Message flow (nét đứt)** giữa hai pool (`Gửi yêu cầu chuyển tiền` và `Nhận phản hồi/webhook`) |
| 5 | **Đặt sai Exclusive Gateway (`X`) khi tách 2 việc bắt buộc chạy song song** (gửi push và ghi audit log), rồi lại hợp bằng Parallel Join (`+`) | Khi chạy, `X` chỉ chọn **một** trong hai nhánh (mất audit log hoặc mất push). Đến `+` join, hệ thống chờ mãi nhánh kia không bao giờ tới -> **deadlock** | Đổi gateway tách ở bước 5 thành **Parallel Gateway (`+`)** để cả hai nhánh chạy đồng thời, giữ **Parallel Gateway (`+`)** ở bước 6 để chờ cả hai xong |

## Bài 3: Đặc tả Use Case gọn cho chuyển tiền P2P

- **Use case name:** Chuyển tiền P2P qua VZ Wallet
- **Goal:** Người gửi chuyển tiền từ ví VZ Wallet của mình sang tài khoản người nhận thông qua Partner Bank một cách an toàn và có thể truy vết.
- **Primary actor:** Người gửi (Sender).
- **Secondary actors:** Partner Bank, Dịch vụ OTP, Notification Service.
- **Preconditions:**
  1. Người gửi đã đăng nhập và phiên đăng nhập còn hiệu lực.
  2. Ví người gửi ở trạng thái hoạt động (không bị khóa).
- **Trigger:** Người gửi nhập số tiền, chọn người nhận và nhấn "Xác nhận chuyển tiền".
- **Main success scenario:**
  1. Người gửi gửi yêu cầu chuyển tiền (số tiền, người nhận, lời nhắn) kèm `idempotency_key`.
  2. Hệ thống kiểm tra số dư khả dụng, hạn mức ngày và thông tin người nhận hợp lệ.
  3. Với giao dịch `> 1.000.000 VND`, hệ thống yêu cầu và xác thực thành công mã OTP.
  4. Hệ thống tạo bản ghi `Transfer` ở trạng thái `pending`, tạo bút toán `hold` tương ứng số tiền.
  5. Hệ thống gửi yêu cầu chuyển tiền kèm `idempotency_key` tới Partner Bank.
  6. Partner Bank trả phản hồi `settled` (thành công).
  7. Hệ thống cập nhật `Transfer` sang `success`, ghi bút toán `debit` chốt tiền (và giải tỏa hold logic), phát event gửi thông báo đẩy cho người gửi.
  8. Hệ thống hiển thị biên lai thành công kèm mã giao dịch.
- **Alternative & Exception flows:**
  - **2a (Không đủ số dư hoặc vượt hạn mức):** Hệ thống từ chối ngay, không tạo `hold`, chuyển `Transfer` (nếu đã tạo ở `initiated`) sang `failed` và hiển thị lý do cụ thể. Kết thúc use case.
  - **3a (Số tiền <= 1.000.000 VND):** Bỏ qua bước OTP, tiếp tục sang bước 4.
  - **3b (Nhập sai OTP 3 lần liên tiếp):** Hệ thống khóa tạm tính năng chuyển tiền trong 15 phút, đánh dấu `initiated -> failed`, không tạo `hold`, hiển thị thời gian mở lại. Kết thúc use case.
  - **6a (Partner Bank timeout hoặc lỗi 5xx):** Hệ thống chuyển `Transfer` từ `pending` sang `unknown`, **giữ nguyên `hold`**, thông báo người dùng "Giao dịch đang được kiểm tra, vui lòng không chuyển lại". Đưa giao dịch vào danh sách chờ webhook/reconciliation job. Khi đối soát trả `settled`, đi tiếp bước 7; khi trả `not executed`, cập nhật `unknown -> failed` và ghi bút toán `release`.
- **Postconditions:**
  - **Success postcondition:** `Transfer` ở trạng thái `success`; `LedgerEntry` có bút toán chốt giao dịch bất biến; thông báo đã được xếp hàng gửi (queued).
  - **Failure / Timeout postcondition:** Nếu `failed`, không có tiền bị trừ (mọi `hold` đã được `release`). Nếu `unknown`, `hold` được giữ nguyên an toàn, không tạo giao dịch trùng, và hệ thống có đủ dữ liệu (`idempotency_key`, `partner_ref`) để job đối soát giải quyết.

## Bài 4: Sắp xếp và sửa Sequence Diagram có xử lý timeout

### 1. Thứ tự chuẩn và loại thông điệp

1. `App` ->> `API Gateway` (**sync**): `POST /transfers` (kèm `idempotency_key`) - `(D)`
2. `API Gateway` ->> `Wallet Core` (**sync**): forward request sau khi xác thực JWT - `(F)`
3. `Wallet Core` ->> `Wallet Core` (**internal sync**): kiểm tra số dư/hạn mức, lưu `Transfer(status=pending)` và ghi `LedgerEntry(hold)` - `(E)`
4. `Wallet Core` ->> `Partner Bank` (**sync, có timeout**): gửi lệnh chuyển tiền kèm `idempotency_key` - `(C)`
5. Khối **`alt`** xử lý phản hồi từ `Partner Bank` - `(A)`:
   - `[Partner Bank returns 200 OK / settled]`:
     - `Wallet Core`: cập nhật `pending -> success`, ghi `LedgerEntry(debit)`.
     - `Wallet Core` -) `Notification Service` (**async** event/queue): phát sự kiện `transfer.succeeded` - `(H)` (không đứng chờ gửi push!).
     - `Wallet Core` -->> `API Gateway` -->> `App` (**return**): trả `200 OK (status=success)` - `(G)`.
     - `Notification Service` -) `App` (**async**): đẩy push notification - `(B)`.
   - `[Partner Bank returns 4xx / explicit reject]`:
     - `Wallet Core`: cập nhật `pending -> failed`, ghi `LedgerEntry(release)`.
     - `Wallet Core` -->> `API Gateway` -->> `App` (**return**): trả lỗi rõ (`status=failed`).
   - `[504 Timeout / network drop / 5xx]`:
     - `Wallet Core`: cập nhật `pending -> unknown`, **giữ nguyên `hold`**.
     - `Wallet Core` -->> `API Gateway` -->> `App` (**return**): trả `202 Accepted (status=unknown, message="Đang kiểm tra với ngân hàng, không gửi lại lệnh mới")` - `(G)`.
     - *(Bất đồng bộ sau đó)*: `Partner Bank` gọi webhook callback hoặc `ReconciliationJob` chạy `GET /status?idempotency_key=...` để chốt `unknown -> success` hoặc `unknown -> failed`.

### 2. Hai lỗi đã sửa so với đề bài

- **Sửa lỗi sync/async của Notification:** Tách việc gửi push thành **async** (đẩy vào message queue) để việc nhà cung cấp push chậm không làm nghẽn API chuyển tiền.
- **Bổ sung khối `alt` cho `504 Timeout`:** Tránh hiểu nhầm chỉ có `200 OK` hoặc coi timeout là `failed`.

```mermaid
sequenceDiagram
  actor App
  participant GW as API Gateway
  participant WC as Wallet Core
  participant PB as Partner Bank
  participant NS as Notification

  App->>GW: POST /transfers (idempotency_key)
  GW->>WC: Forward transfer request
  WC->>WC: Save pending + hold entry
  WC->>PB: Execute transfer (idempotency_key)
  alt 200 OK (settled)
    PB-->>WC: settled
    WC->>WC: Update success + debit entry
    WC-)NS: Async event: transfer.succeeded
    WC-->>GW: 200 OK (success)
    GW-->>App: 200 OK (success)
    NS-)App: Push notification
  else 4xx Rejected
    PB-->>WC: Explicit reject
    WC->>WC: Update failed + release hold
    WC-->>GW: 422 / 400 (failed)
    GW-->>App: Transfer rejected
  else 504 Timeout or 5xx
    PB--xWC: Timeout / no response
    WC->>WC: Update unknown (keep hold)
    WC-->>GW: 202 Accepted (unknown)
    GW-->>App: 202 Accepted (pending check)
  end
```

## Bài 5: Hoàn thiện bảng chuyển trạng thái giao dịch

| # | Từ trạng thái | Sang trạng thái | Hợp lệ? | Điều kiện kích hoạt / Lý do cấm |
|---|---|---|---|---|
| 1 | `initiated` | `pending` | Có | Đã qua kiểm tra số dư, hạn mức, OTP; đã ghi `hold` và gửi lệnh sang Partner Bank |
| 2 | `initiated` | `failed` | Có | Không đủ số dư, vượt hạn mức, sai OTP quá số lần, hoặc người dùng hủy trước khi gửi lệnh |
| 3 | `pending` | `unknown` | Có | Lời gọi Partner Bank bị timeout, rớt kết nối, hoặc trả lỗi 5xx/mã không rõ kết quả |
| 4 | `pending` | `success` | Có | Partner Bank trả xác nhận đã quyết toán (`settled`) |
| 5 | `pending` | `failed` | Có | Partner Bank từ chối rõ ràng (ví dụ tài khoản đích không hợp lệ, ngân hàng từ chối) -> ghi `release` |
| 6 | `unknown` | `success` | Có | Webhook đến trễ hoặc `ReconciliationJob` (status inquiry) xác nhận Partner Bank đã quyết toán |
| 7 | `unknown` | `failed` | Có | Webhook hoặc `ReconciliationJob` xác nhận Partner Bank chắc chắn chưa thực hiện / đã từ chối -> ghi `release` |
| 8 | `failed` | `success` | **Không** | `failed` là trạng thái kết thúc (terminal); tiền hold có thể đã được nhả cho khách. Nếu webhook muộn báo `settled`, phải tạo cảnh báo đối soát và xử lý bằng nghiệp vụ ngoại lệ, tuyệt đối không âm thầm lật trạng thái |
| 9 | `success` | `pending` | **Không** | Không được quay ngược vòng đời của giao dịch đã quyết toán; có nguy cơ trừ tiền lần hai |
| 10 | `success` | `reversed` | Có | Phát sinh hoàn tiền, khiếu nại được duyệt, hoặc ngân hàng trả ngược -> ghi bút toán `reversal` đối ứng (credit) |

**Nếu bỏ hẳn trạng thái `unknown`:** Khi timeout, hệ thống có xu hướng gán `failed` và nhả hold. Khách hàng tưởng chưa chuyển được nên bấm chuyển lại bằng mã giao dịch mới. Nếu lệnh cũ thực chất đã chạy thành công ở Partner Bank, khách bị **trừ tiền hai lần (double charge)** hoặc công ty bị **mất tiền** (đã nhả hold nhưng bên nhận vẫn nhận được tiền).

## Bài 6: Phác thảo mô hình dữ liệu khái niệm (conceptual data model)

### 1. Hai rủi ro của thiết kế 2 bảng ghi đè `balance`

1. **Mất audit trail (dấu vết kiểm toán):** `UPDATE Wallet SET balance = balance - amount` xóa mất số dư trước đó và không để lại danh sách bút toán (`hold`, `release`, `debit`, `reversal`). Khi phát hiện số dư lệch, kế toán và dev không biết giao dịch nào sai.
2. **Không chống trùng và không lưu bằng chứng đối soát:** Không có `idempotency_key` duy nhất để chặn retry trùng, không lưu payload gốc của webhook từ đối tác, và không có lịch sử các lần chạy job đối soát để chứng minh vì sao một giao dịch `unknown` được chốt thành `success` hoặc `failed`.

### 2. Năm thực thể khái niệm tối thiểu

| Thực thể | Thuộc tính chính | Quan hệ & bản số |
|---|---|---|
| `Wallet` | `wallet_id` (PK), `user_id`, `currency`, `status`, `cached_balance` (snapshot tham chiếu) | `1 Wallet` - `0..N Transfer` (gửi/nhận); `1 Wallet` - `0..N LedgerEntry` |
| `Transfer` | `transfer_id` (PK), `idempotency_key` (**UNIQUE**), `from_wallet_id` (FK), `to_wallet_id` (FK), `amount`, `status`, `partner_ref`, `created_at` | `1 Transfer` - `0..N LedgerEntry`; `1 Transfer` - `0..N WebhookEvent`; `0..N Transfer` được kiểm tra bởi `0..N ReconciliationJob` |
| `LedgerEntry` | `entry_id` (PK), `wallet_id` (FK), `transfer_id` (FK), `entry_type` (`hold`, `release`, `debit`, `credit`, `reversal`), `amount`, `direction` (`DR`/`CR`), `created_at` | Thuộc về đúng `1 Wallet` và `1 Transfer` (bất biến, append-only) |
| `WebhookEvent` | `webhook_id` (PK), `provider_event_id` (**UNIQUE**), `partner_ref`, `transfer_id` (nullable FK), `raw_payload`, `received_at`, `processed_status` | Gắn với `0..1 Transfer` (có thể null tạm thời nếu webhook đến trước khi ánh xạ được `partner_ref`) |
| `ReconciliationJob` | `job_id` (PK), `started_at`, `finished_at`, `source_file_or_api`, `checked_count`, `mismatch_count`, `status` | Tham chiếu/đối soát `0..N Transfer` (thường ghi qua bảng kết quả đối soát nếu cần chi tiết từng dòng lệch) |

### 3. Xử lý `LedgerEntry` khi giao dịch chuyển từ `success` sang `reversed`

**Tuyệt đối không `UPDATE` hoặc `DELETE` dòng `LedgerEntry` cũ.** Hệ thống giữ nguyên bút toán gốc (`debit` / `credit`) để bảo toàn lịch sử đúng tại thời điểm giao dịch xảy ra, và **thêm mới (insert) một bút toán đối ứng** mang `entry_type = reversal` (ví dụ ghi có lại cho ví người gửi, kèm tham chiếu về cùng `transfer_id` và lý do hoàn tiền). Nhờ vậy tổng các bút toán luôn khớp với số dư thực tế ở mọi mốc thời gian.
