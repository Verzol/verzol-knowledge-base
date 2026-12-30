# Lab 08 (Capstone): Chuyển tiền bằng QR trong VZ Wallet

Bối cảnh: **VZ Wallet** là một ví điện tử giả lập. Ban điều hành vừa gửi xuống một câu yêu cầu duy nhất: *"Cho phép chuyển tiền bằng QR"*. Công ty muốn ra mắt tính năng này trong **6 tuần cố định** (năng lực team hiện tại ước tính đúng **6.0 tuần effort**, quy đổi theo person-weeks cho một release). Trong team có: PO, BA, PM, Tech Lead, Mobile/Backend Dev, QA, và các bên liên quan gồm Ban điều hành, Risk/Compliance, Security, Finance/Ops, CSKH, Marketing.

Lưu ý: toàn bộ số liệu hạn mức, ngưỡng OTP, thời gian giữ lệnh, số người dùng và effort dưới đây là **giả định của case VZ Wallet**, không phải quy định pháp lý thực tế.

Làm từng bài trên giấy hoặc file nháp trước khi mở [solution.md](solution.md).

## Bài 1: Discovery và Framing từ một câu yêu cầu

Từ câu duy nhất *"Cho phép chuyển tiền bằng QR"*, hãy lập **Discovery & Framing Brief** ngắn gọn gồm:

1. Viết lại thành **Business Goal** (đo được, không chứa yếu tố giải pháp ở cấp mục tiêu), **In-Scope** (Release 1), **Out-of-Scope** (để rõ ràng không trôi scope) và **3 rủi ro lớn nhất**.
2. Điền bảng **RACI** cho 5 đầu việc chính dưới đây (mỗi dòng có **đúng một A**):
   - Chốt phạm vi MVP Release 1
   - Duyệt trần hạn mức và điều kiện OTP step-up
   - Thiết kế API contract và cơ chế `Idempotency-Key`
   - Chốt quy tắc đối soát cuối ngày (EOD reconciliation)
   - Kế hoạch đào tạo CSKH và lịch go-live
3. Liệt kê **8 câu hỏi Discovery quan trọng nhất** bạn phải hỏi stakeholder trước khi vẽ thiết kế màn hình (nêu rõ hỏi ai và câu trả lời làm thay đổi quyết định nào).

## Bài 2: Phân loại Requirement và Decision Owners

Cho 8 hạng mục của tính năng chuyển tiền bằng QR (giả định của VZ Wallet):

1. Hạn mức chuyển QR tối đa mỗi ngày theo hạng ví (ví dụ hạng cơ bản khác hạng đã định danh).
2. Bắt buộc xác thực OTP step-up khi giao dịch vượt ngưỡng rủi ro hoặc chuyển cho người nhận mới.
3. Tự động xử lý giao dịch treo (`PENDING_UNKNOWN`) khi gọi hệ thống lõi bị timeout và đối chiếu trạng thái.
4. Đối soát cuối ngày (EOD reconciliation) giữa bảng lệnh QR, sổ cái nội bộ và báo cáo kế toán.
5. Giải mã payload QR, kiểm tra chữ ký/mã tham chiếu và từ chối mã QR đã hết hạn.
6. Xin quyền truy cập camera của điện thoại và hướng dẫn người dùng bật lại nếu đã từ chối.
7. Đào tạo đội ngũ CSKH hiện tại về quy trình tra cứu mã giao dịch QR và xử lý khiếu nại trước go-live.
8. Lưu audit log bất biến cho mỗi giao dịch QR theo thời hạn lưu trữ nội bộ giả định của công ty.

Yêu cầu:

- Xếp mỗi hạng mục vào **loại requirement theo IIBA** (`B`, `S`, `F`, `NF` hoặc `T`).
- Xếp nguồn ràng buộc chính (`Business`, `Compliance/Risk`, hay `Hệ thống/Ops`) và chỉ ra **1 người/bộ phận giữ quyền quyết định cuối (A)**.
- Trả lời ngắn: nếu Marketing đề xuất bỏ mục 2 (OTP) để giảm rớt funnel, bạn chuẩn bị thông tin gì trước cuộc họp giữa Marketing và Risk?

## Bài 3: Luồng End-to-End và State Modeling

Vẽ (dạng text/bảng) luồng chuyển tiền QR từ lúc quét đến đối soát cuối ngày: `Quét QR -> Parse & Validate -> Xác nhận người nhận -> Check hạn mức & Risk/OTP -> Hạch toán lõi -> Xử lý PENDING_UNKNOWN/Timeout -> Đối soát cuối ngày (EOD)`.

1. Lập **bảng chuyển trạng thái (State Transition Table)** với ít nhất các trạng thái: `INITIATED`, `AWAITING_OTP`, `SUBMITTED`, `SUCCEEDED`, `FAILED`, `PENDING_UNKNOWN`, `REVERSED_OR_ADJUSTED` (chỉ ra Trigger, Điều kiện chuyển, Trạng thái kế tiếp, và hành động UI/Ops).
2. Mô tả cách xử lý **5 edge case**:
   - QR đã hết hạn (`expired QR`)
   - Số tiền trong payload bị sửa đổi (`tampered amount`)
   - Số dư ví không đủ (`insufficient balance`)
   - Người dùng từ chối quyền camera (`camera denied`)
   - Mạng timeout ngay sau khi bấm Xác nhận và người dùng bấm thử lại (`timeout retry`)

## Bài 4: Vertical Slice, Story Map và Backlog sẵn sàng

1. Sắp xếp **Story Map** tối giản cho hành trình chuyển tiền QR (tối thiểu 5 bước ngang: Khởi tạo/Quét -> Kiểm tra & Xác nhận -> Xác thực & Chuyển -> Kết quả & Lịch sử -> Hỗ trợ & Đối soát), tách rõ **lát dọc MVP Release 1** và **Release 2**.
2. Viết **6 User Story** đạt tiêu chí **INVEST** cho Release 1 (phải có cả luồng người dùng, an toàn/chống trùng và vận hành/đối soát; không chia kiểu "UI screen", "API endpoint", "DB table").
3. Viết **Acceptance Criteria dạng Gherkin** (`Given`/`When`/`Then`) cho story cốt lõi *"Chuyển tiền QR nội bộ VZ Wallet"* bao phủ ít nhất:
   - 1 happy path
   - 1 negative/boundary case (ví dụ vượt hạn mức hoặc QR hết hạn)
   - 1 idempotent retry / `PENDING_UNKNOWN` case

## Bài 5: Kiểm tra API Contract và Data Readiness

Một dev gửi bản nháp contract cho endpoint `POST /v1/qr-transfers`:

```json
{
  "from_wallet": "W1001",
  "qr_data": "VZWALLET|W2045|150000",
  "amount": 150000.0,
  "status": "ok",
  "created_at": "30/12/2026 15:15:30"
}
```

1. Chỉ ra ít nhất **7 điểm thiếu hoặc sai** ở header/request/response (gợi ý kiểm tra: chống trùng, tiền tệ, hạn QR, phí, mã lỗi, truy vết, định dạng thời gian, số thực, nullability theo OpenAPI 3.1/3.2).
2. Viết lại mẫu Request header/body và Response JSON (cho cả `SUCCEEDED` và `PENDING_UNKNOWN`).
3. Nêu **3 bất biến đối soát cuối ngày (EOD reconciliation invariants)** mà dữ liệu phải luôn thỏa mãn, và phác thảo ý tưởng kiểm tra bằng SQL (liên hệ khóa `sql-fundamentals`).

## Bài 6: Cắt Scope dưới áp lực deadline cố định

Deadline ra mắt cố định là **6 tuần** (năng lực **6.0 person-weeks**). Backlog hiện tại ước tính **8.0 person-weeks** (dôi **2.0 tuần**). Dưới đây là 11 hạng mục kèm ước tính effort và các con số giả định:

| # | Hạng mục | Effort (tuần) | Ràng buộc an toàn / compliance? | Reach (user/quý) | Impact | Confidence |
|---|---|---|---|---|---|---|
| 1 | Quét QR tĩnh/động nội bộ P2P + validate hết hạn & chữ ký | 0.9 | Có (bảo mật QR) | - | - | - |
| 2 | Màn xác nhận tên người nhận (che 1 phần) + hạn mức + OTP step-up | 0.7 | Có (Risk/Compliance) | - | - | - |
| 3 | Hạch toán kèm `Idempotency-Key` + `PENDING_UNKNOWN` / timeout recovery | 0.9 | Có (Ledger/An toàn) | - | - | - |
| 4 | Audit log bất biến + script đối soát EOD + màn tra cứu tối thiểu CSKH | 0.6 | Có (Compliance/Ops) | - | - | - |
| 5 | Telemetry funnel + feature flag + CSKH runbook | 0.5 | Có (Release gate) | - | - | - |
| 6 | Tự tạo mã QR cá nhân kèm sẵn số tiền (dynamic QR) | 0.7 | Không | 40,000 | 2 | 80% |
| 7 | Lưu và chia sẻ ảnh mã QR qua ứng dụng nhắn tin | 0.5 | Không | 30,000 | 1 | 80% |
| 8 | Chọn ảnh QR từ thư viện ảnh (thay vì chỉ quét camera) | 0.7 | Không | 15,000 | 1 | 80% |
| 9 | Danh sách người nhận QR gần đây & gợi ý nhanh | 0.5 | Không | 18,000 | 0.5 | 50% |
| 10 | Chuyển QR liên ngân hàng (phụ thuộc hợp đồng & SLA đối tác ngoài) | 1.5 | Không (R1 chỉ P2P nội bộ) | 60,000 | 3 | 50% |
| 11 | Tùy biến khung/màu mã QR cá nhân theo chủ đề lễ hội | 0.5 | Không | 12,000 | 0.25 | 50% |

Yêu cầu:

1. Tính điểm **RICE** cho các hạng mục #6 đến #11 theo công thức `(Reach * Impact * Confidence) / Effort` (dùng cùng đơn vị `tuần`).
2. Phân loại toàn bộ 11 hạng mục vào **Must / Should / Could / Won't Have this time**, kiểm tra tỷ trọng effort theo nguyên tắc MoSCoW (`60% / 20% / 20%` trên `6.0` tuần).
3. Giải thích vì sao dù #10 có điểm RICE cao hơn #7, #8, #9, bạn vẫn đẩy #10 sang Release 2, và vì sao tuyệt đối **không được** cắt #3 và #4 (dù tổng effort của chúng đúng bằng `1.5` tuần = effort của #10).
4. Viết một **memo ngắn (6-10 dòng)** gửi stakeholder nội bộ bằng tiếng Việt để chốt phương án cắt scope và nêu rõ điều kiện đưa #10 vào Release 2.

## Bài 7: Checklist sẵn sàng Release và Kế hoạch Rollout

Lập kế hoạch sẵn sàng release cho tính năng QR transfer của VZ Wallet gồm 4 phần cụ thể (mỗi mục phải kiểm tra được, không viết chung chung kiểu "hệ thống chạy tốt"):

1. **Definition of Done (DoD)** cho từng story và cho toàn Increment.
2. **NFR Gate** (hiệu năng, bảo mật, idempotency, audit log, khả năng quan sát).
3. **Transition Checklist** (việc tạm thời cần làm trước/trong lúc chuyển sang tính năng mới cho CSKH, Ops, người dùng).
4. **Staged Rollout & Rollback Criteria** (tỷ lệ bật feature flag theo từng mốc và ít nhất 3 ngưỡng kích hoạt rollback ngay lập tức).

## Bài 8: Product Metrics và Kế hoạch đánh giá 30 ngày sau launch

Thiết kế bảng đo lường cho tính năng chuyển tiền bằng QR của VZ Wallet theo **North Star Framework** (Amplitude):

1. Chọn **1 North Star Metric** của ví điện tử (không chọn vanity metric như số lượt tải app hoặc số lần bấm nút mở camera) và chỉ ra tính năng QR đóng góp vào nó thế nào.
2. Xác định ít nhất **4 Input Metrics** phủ đủ 4 chiều **Breadth, Depth, Frequency, Efficiency**.
3. Xác định **4 Guardrail Metrics** bảo vệ an toàn tài chính và tuân thủ.
4. Viết bảng **30-day review triggers** quy định rõ ngưỡng nào thì **Scale (mở rộng 100%)**, ngưỡng nào thì **Iterate (giữ nguyên rollout để tối ưu)**, và ngưỡng nào thì **Pause / Rollback**.
