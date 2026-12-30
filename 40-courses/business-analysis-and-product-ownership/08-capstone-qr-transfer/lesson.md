---
title: "Capstone: chuyển tiền bằng QR từ discovery đến backlog sẵn sàng release"
type: lesson
domain: project-management
tags: [capstone, fintech, qr-transfer, discovery, requirements, moscow, rice, idempotency, openapi, product-metrics]
status: growing
confidence: high
lang: vi
created: 2026-12-30
updated: 2026-12-30
sources:
  - "The Scrum Guide 2020: https://scrumguides.org/scrum-guide.html"
  - "IIBA Requirements Infograph: https://www.iiba.org/contentassets/38e412c7b77d456297d953de5bf5ca61/requirement-types-infograph.pdf"
  - "OMG BPMN 2.0.2 specification: https://www.omg.org/spec/BPMN/2.0.2/About-BPMN"
  - "INVEST in good stories and SMART tasks: https://xp123.com/articles/invest-in-good-stories-and-smart-tasks/"
  - "Cucumber Gherkin reference: https://cucumber.io/docs/gherkin/reference/"
  - "Jeff Patton User Story Mapping: https://www.jpattonassociates.com/story-mapping/"
  - "Agile Business Consortium MoSCoW: https://www.agilebusiness.org/resource/moscow-prioritization-template/"
  - "Intercom RICE prioritization: https://www.intercom.com/blog/rice-simple-prioritization-for-product-managers/"
  - "OpenAPI Specification: https://spec.openapis.org/oas/latest.html"
  - "Stripe Idempotent Requests: https://docs.stripe.com/api/idempotent_requests"
  - "Amplitude North Star Playbook: https://amplitude.com/books/north-star"
related:
  - ../../../10-knowledge/project-management/business-analysis-and-product-ownership.md
  - ../../../10-knowledge/project-management/raci-matrix.md
  - ../01-roles-requirement-types/lesson.md
---
## Mục tiêu bài học

Sau bài capstone này, bạn có thể:

- Đi trọn quy trình từ một câu yêu cầu mơ hồ ("Cho phép chuyển tiền bằng QR") đến backlog sẵn sàng release, xác định đúng thứ tự tạo artifact và điểm chặn tối thiểu trước khi dev bắt đầu.
- Phân loại các yêu cầu đặc thù của ví điện tử (hạn mức, OTP, giao dịch treo, đối soát cuối ngày, audit log, đào tạo CSKH) theo khung IIBA và gán đúng người có quyền quyết định giữa business, compliance và hệ thống.
- Áp dụng kết hợp vertical slicing, Story Mapping, INVEST, Gherkin, OpenAPI contract và `Idempotency-Key` để khóa hết rủi ro mất tiền hoặc lệch sổ cái trước khi code.
- Cắt scope dưới áp lực deadline cố định bằng cổng rủi ro kết hợp MoSCoW (60/20/20) và RICE, chứng minh rõ vì sao có những hạng mục tuyệt đối không được cắt dù bị ép tiến độ.
- Thiết kế checklist sẵn sàng release (Definition of Done, NFR gate, transition items, rollback criteria) và cây chỉ số đo lường sau launch 30 ngày theo North Star Framework.

Case xuyên suốt: **VZ Wallet** (ví điện tử giả lập) nhận một câu yêu cầu ngắn từ stakeholder: *"Cho phép chuyển tiền bằng QR"*. Mọi con số hạn mức, ngưỡng OTP, thời gian giữ lệnh và quy mô người dùng trong bài đều là **giả định của case VZ Wallet**, không trích dẫn quy định pháp lý thực tế nào.

## Lý thuyết

### 1. Từ một câu yêu cầu mơ hồ đến release: chuỗi artifact và Dev Ready Gate

Trong dự án fintech, đi thẳng từ một câu yêu cầu sang viết ticket UI/API là cách nhanh nhất để sinh ra giao dịch treo, trừ tiền hai lần hoặc phải làm lại sát ngày ra mắt. Chuỗi công việc chuẩn nối toàn bộ các mảng của vai trò BA/PO theo đúng thứ tự phụ thuộc:

![QR transfer discovery to release artifact pipeline](../../../assets/business-analysis-and-product-ownership-08-qr-discovery-to-release.png)
<!-- alt: Ordered pipeline turning a vague QR transfer request into release-ready work. Framing, requirement ownership, flow and state modeling, story slicing with acceptance criteria, and API/data contract form the minimum viable ready gate before development starts, followed by scope cut, sprint build with Definition of Done, transition rollout, and 30-day metrics review. -->

Bảng dưới chỉ rõ artifact nào bắt buộc phải có trước khi dev bắt đầu (**Minimum Viable Ready Gate**), artifact nào hoàn thiện song song trong lúc build:

| Bước | Artifact | Câu hỏi chính nó trả lời | Thiếu thì chuyện gì xảy ra khi dev bắt đầu? |
|---|---|---|---|
| 1 | Discovery & Framing Brief (mục tiêu, scope, out-of-scope, rủi ro, RACI) | Vì sao làm, làm cho ai, không làm gì? | Dev làm sai bài toán (ví dụ: build cả QR liên ngân hàng khi bản đầu chỉ cần nội bộ VZ Wallet). |
| 2 | Bảng phân loại requirement (IIBA) & Decision Owners | Yêu cầu nào là quy định bắt buộc, yêu cầu nào là lựa chọn kinh doanh, ai chốt? | Tranh cãi giữa sprint (Risk đòi OTP, Marketing đòi bỏ OTP), không ai có quyền quyết định. |
| 3 | Flow (BPMN / Sequence) & State Transition Table | Luồng chính, nhánh lỗi và mọi trạng thái giao dịch (gồm `PENDING_UNKNOWN`) đi thế nào? | **Chặn dev start.** Mỗi dev tự xử lý timeout và lỗi theo một kiểu, sinh trừ tiền trùng. |
| 4 | Story Map, vertical-sliced INVEST stories & Gherkin AC | Cắt MVP ra sao, kiểm thế nào để biết xong? | **Chặn dev start.** Dev chia task theo tầng kỹ thuật (UI/API/DB riêng), tester không viết được test. |
| 5 | API Contract (OpenAPI) + Data/Reconciliation Rules | Request/response đủ field chưa, idempotency và bất biến đối soát là gì? | **Chặn dev start.** Frontend/backend lệch contract, thiếu field tiền tệ, mã lỗi, `trace_id`, UTC timestamp. |
| 6 | Bảng cắt scope (MoSCoW + RICE) | Deadline cố định thì giữ gì, dời gì, bỏ gì? | Ôm toàn bộ scope, quá tải sprint và buộc phải cắt vội các bước an toàn vào phút cuối. |
| 7 | Definition of Done, Transition Checklist & Rollout Plan | Bao giờ được coi là release-ready? CSKH và Ops đã sẵn sàng chưa? | Code xong nhưng ngày go-live không có runbook xử lý giao dịch treo, không có nút tắt khẩn cấp. |
| 8 | Metric Tree (North Star, Input, Guardrail) & 30-day Triggers | Ra mắt xong đo gì để biết thành công hay phải dừng? | Ship đúng hạn, đủ AC nhưng không biết người dùng có dùng hay đang rớt mạnh ở bước OTP. |

Lưu ý về Scrum: theo **Scrum Guide 2020**, Scrum **không** bắt buộc khái niệm *Definition of Ready* như một cam kết chính thức; cam kết của Increment là **Definition of Done** (DoD), còn cam kết của Product Backlog là **Product Goal**. *Minimum Viable Ready Gate* ở đây là **thỏa thuận làm việc (working agreement)** của team để các hạng mục ở đầu backlog đủ rõ trước khi dev cam kết trong Sprint Planning.

Xem lại cách phân vai BA/PO/PM và bốn loại requirement IIBA ở [Lesson 01](../01-roles-requirement-types/lesson.md).

### 2. Business, compliance hay hệ thống: ai quyết định từng loại?

Theo IIBA Requirements Infograph, bốn loại requirement là business (WHY), stakeholder (WHAT), solution (HOW, gồm functional và non-functional) và transition (CHANGE). Khi áp vào ví điện tử, cùng một bài toán thực tế thường bị hỏi theo một trục khác: **bắt buộc vì kinh doanh, vì compliance/rủi ro, hay vì ràng buộc hệ thống**. Tách rõ hai trục giúp biết ai có quyền thay đổi khi bị ép tiến độ.

| Hạng mục (case VZ Wallet) | Loại IIBA | Nguồn ràng buộc | Ai đề xuất / làm (R) | Ai quyết định cuối (A) | Có được tự nới ở sprint? |
|---|---|---|---|---|---|
| Hạn mức chuyển QR/ngày theo hạng ví *(giả định VZ Wallet)* | Functional (policy rule) | Business + Compliance (Risk) | BA + Product | Head of Risk / Compliance (cho trần tối đa), PO (cho gói dưới trần) | Không tự hạ tiêu chuẩn kiểm soát; chỉ điều chỉnh trong trần đã duyệt |
| Xác thực OTP step-up khi vượt ngưỡng rủi ro *(giả định VZ Wallet)* | Functional + NFR (bảo mật) | Compliance / Risk | Risk + Security | Compliance / Risk (mức an toàn tối thiểu); PO không tự bỏ | **Không** (PO chỉ được bàn giải pháp thay thế tương đương về bảo mật) |
| Xử lý giao dịch treo (`PENDING_UNKNOWN`) & timeout recovery | Functional + NFR (độ tin cậy) | Hệ thống + Ops | BA + Tech Lead | Tech Lead (cơ chế retry/state); tách dòng riêng cho Head of Ops (SLA tra soát) và PO (copy UI)* | **Không** cắt vì trực tiếp gây mất tiền/khiếu nại |
| Đối soát cuối ngày (EOD reconciliation) | Functional + NFR (toàn vẹn dữ liệu) | Compliance / Tài chính + Ops | BA + Finance/Ops + DE | Finance / Chief Accountant (quy tắc khớp sổ) | **Không** cắt |
| Parse payload QR, kiểm tra chữ ký & hết hạn | Functional | Hệ thống + Bảo mật | BA + Backend Dev | Tech Lead (Security được C) | **Không** bỏ kiểm tra hết hạn/toàn vẹn |
| Quyền truy cập camera & thông báo lỗi thân thiện | Functional | Trải nghiệm người dùng (Business) | UX + Mobile Dev | PO | Điều chỉnh câu chữ/UI được |
| Đào tạo CSKH & runbook xử lý khiếu nại | Transition | Vận hành (Ops) | BA (nội dung) + PM (lịch) | Head of Ops / CSKH | **Không** go-live khi chưa sẵn sàng |
| Lưu audit log giao dịch *(thời hạn giả định VZ Wallet)* | NFR (kiểm toán) | Compliance / Kiểm toán | Security + Backend Dev | Compliance / Legal | **Không** cắt |

Quy tắc bảng [RACI matrix](../../../10-knowledge/project-management/raci-matrix.md): mỗi quyết định có **đúng một chữ A**. Khi Marketing muốn giảm bước để tăng conversion còn Risk đòi thêm OTP, BA không đứng ra phán xử bằng cảm tính. BA gom **dữ liệu hai phía** (tỷ lệ rơi ở bước OTP hiện tại, giá trị giao dịch trung bình, tổn thất gian lận ước tính và phương án thay thế cùng mức bảo mật) rồi đưa lên đúng người giữ quyền A và sponsor chốt.

### 3. State modeling và bộ đôi khóa an toàn: API contract + Idempotency

Một giao dịch chuyển tiền qua mạng **không bao giờ** chỉ có hai trạng thái `SUCCESS` và `FAILED`. Khi ví điện tử gọi dịch vụ hạch toán lõi (ledger) và gặp timeout mạng, ví **không biết** lệnh đã được ghi sổ hay chưa. Nếu code gộp timeout vào `FAILED` và hiển thị "Thất bại, vui lòng thử lại":

1. Khách hàng bấm chuyển lại.
2. Nếu không có khóa chống trùng, khách hàng có thể bị **trừ tiền hai lần**.
3. Nếu hệ thống ghi nhận `FAILED` nhưng lõi đã trừ tiền, báo cáo đối soát cuối ngày lập tức **lệch sổ**.

Bốn quy tắc bắt buộc khi BA review OpenAPI contract (`spec.openapis.org`, lưu ý bản 3.1/3.2 dùng JSON Schema Draft 2020-12: khi cho phép giá trị `null`, dùng `type: ["string", "null"]` hoặc `oneOf`/`anyOf` với `{ type: "null" }` thay cho `nullable: true` cũ):

- **`Idempotency-Key` header** (tham chiếu tài liệu Stripe Idempotent Requests):
  - Chỉ áp dụng cho request **`POST`** (`GET` và `DELETE` vốn idempotent nên ở Stripe API v1 header này bị bỏ qua). Khóa duy nhất do client sinh cho mỗi ý định chuyển tiền (khuyến nghị UUID v4, độ dài tối đa 255 ký tự, không nhồi dữ liệu nhạy cảm như số điện thoại/email vào khóa).
  - Trong cửa sổ lưu giữ (Stripe API v1 tự động xóa khóa cũ sau ít nhất 24 giờ; VZ Wallet cần ghi rõ thời hạn lưu trong hợp đồng API), gửi lại cùng khóa + cùng tham số sẽ trả về đúng kết quả gốc thay vì trừ tiền lần hai. Nếu hai request cùng khóa chạy **đồng thời (concurrent in-flight)**, server trả lỗi xung đột (`409` / khóa đang xử lý) thay vì chạy song song.
  - Gửi lại cùng khóa nhưng **khác tham số** (ví dụ đổi số tiền) phải trả lỗi từ chối, không được đoán hay sửa lệnh cũ.
  - Quá cửa sổ lưu giữ, hệ thống coi khóa đó là request mới; do đó quy trình đối soát/hết hạn QR cũng phải khớp cửa sổ này.
- **Tiền tệ và số tiền chính xác**: luôn truyền cặp `amount` (số nguyên theo đơn vị nhỏ nhất - minor unit; với VND là số nguyên đồng, tuyệt đối không dùng số thực float) và `currency` (mã ISO-4217 như `"VND"`), kèm `fee_amount` rõ ràng.
- **Thời gian chuẩn UTC**: mọi trường thời gian (`qr_expires_at`, `created_at`, `updated_at`) dùng ISO-8601 UTC có hậu tố `Z` (ví dụ `2026-12-30T08:15:30Z`) để tránh lệch múi giờ khi đối soát.
- **Truy vết và mã lỗi chuẩn hóa**: mọi response trả về `trace_id`, `status` (enum cố định có `PENDING_UNKNOWN`) và `error_code` máy đọc được (không chỉ có câu chữ tiếng Việt để UI hiển thị).

### 4. Vertical slicing, INVEST và Gherkin để backlog chạy được thật

Thay vì chia backlog theo tầng kỹ thuật (`UI màn hình QR`, `API transfer`, `DB bảng giao dịch`) khiến phải xong cả ba mới có thứ chạy thử được, dùng **Story Mapping** (Jeff Patton) để vẽ hành trình ngang của người dùng từ trái sang phải, sau đó cắt **lát dọc (vertical slice)** đi qua đủ UI + API + DB cho luồng tối giản ở Release 1.

Mỗi story đạt **INVEST** (Bill Wake: Independent, Negotiable, Valuable, Estimable, Small, Testable) cần đi kèm **Acceptance Criteria** dạng Gherkin (`Given`/`When`/`Then`, `And`/`But`, có thể gom quy tắc bằng `Rule` hoặc lặp bảng dữ liệu bằng `Scenario Outline` với `Examples`). Nhớ hai giới hạn của Gherkin: nó kiểm rất tốt **luồng hành vi và quy tắc biên**, nhưng **không thay thế** được NFR (tải, bảo mật, SLA), state diagram hay hợp đồng OpenAPI.

### 5. Cắt scope dưới deadline cố định: cổng rủi ro + MoSCoW + RICE

Khi deadline cố định (6 tuần) mà scope ước tính 8 tuần (dôi 2 tuần), sai lầm phổ biến nhất là cắt đều mỗi thứ một chút hoặc bỏ phần "vô hình" như đối soát, idempotency, audit log.

![Risk-gated MoSCoW scope cut flow for a fixed 6-week launch](../../../assets/business-analysis-and-product-ownership-08-qr-scope-cut-matrix.png)
<!-- alt: Decision flow showing how candidate QR transfer features are evaluated under a fixed 6-week deadline with 2 weeks of overage. Ledger, safety, and compliance items are locked as non-negotiable core before applying MoSCoW effort limits (60 percent Must, 20 percent Should, 20 percent Could) and RICE plus workaround checks to separate Release 1, Release 2, and Kill. -->

Hai công cụ trả lời hai câu hỏi khác nhau:

- **MoSCoW** (Agile Business Consortium / DSDM): trả lời *"Release này có sống nổi không nếu thiếu hạng mục này?"*. Nguyên tắc phân bổ effort để tránh vỡ tiến độ: **Must Have <= 60%** tổng effort, **Should Have ~20%**, **Could Have ~20%** (đóng vai trò vùng đệm cắt đầu tiên khi trễ), **Won't Have this time** không tính vào effort của release hiện tại.
- **RICE** (Intercom): trả lời *"Trong các hạng mục cùng tầng Should/Could, làm cái nào đáng công hơn?"*. Công thức: `RICE = (Reach * Impact * Confidence) / Effort`. Impact chọn trong thang `{3, 2, 1, 0.5, 0.25}`; Confidence chọn `{100%, 80%, 50%}` (dưới 50% là đoán mò). Lưu ý: giữ **cùng đơn vị Effort** trong một bảng so sánh (gốc Intercom dùng person-months; khi cắt scope ngắn hạn có thể dùng person-weeks nhưng không trộn hai đơn vị).

**Cạm bẫy của RICE:** một tính năng có điểm RICE cao hơn nhưng phụ thuộc đối tác bên ngoài và `Confidence = 50%` vẫn phải đẩy sang Release 2 nếu thời hạn 6 tuần cố định. Điểm số là **bằng chứng hỗ trợ thảo luận**, không phải máy ra quyết định mù.

### 6. Pre-release readiness và hệ chỉ số sau launch 30 ngày

Trước khi mở traffic thật cho người dùng, tính năng chuyển tiền QR phải đi qua **4 cổng sẵn sàng release** (tương ứng Lab Bài 7):

| Cổng | Nội dung tối thiểu cần kiểm chứng |
|---|---|
| **Definition of Done (DoD)** | Test tự động xanh (bao gồm happy path, biên hạn mức, `Idempotency-Key` retry, `PENDING_UNKNOWN`), code review đạt chuẩn, không còn bug nghiêm trọng mở |
| **NFR Gate** | Đạt ngưỡng hiệu năng/SLA ở giờ cao điểm, kiểm tra bảo mật (chống sửa payload QR, không lộ PII/OTP trong log), audit log bất biến, cảnh báo quan sát (alerting) đã bật |
| **Transition Checklist** | Hoàn tất chạy thử đối soát EOD ở staging, phát hành runbook và đào tạo xong đội CSKH/Ops trước ngày go-live |
| **Staged Rollout & Rollback** | Bật dần qua feature flag (`nội bộ -> 5% -> 25% -> 100%`, chỉ tăng mốc sau khi 1 kỳ đối soát EOD sạch), kèm tiêu chí rollback ngay nếu phát sinh giao dịch trùng, lệch sổ cái hoặc vượt ngưỡng lỗi |

Sau khi launch, theo **Amplitude North Star Playbook**, một **North Star Metric** đo giá trị thật mà khách hàng nhận được (dẫn dắt tăng trưởng bền vững, không phải vanity metric như lượt tải app). Cây **Input Metrics** thường rà theo 4 chiều để tránh điểm mù:

- **Breadth (độ rộng):** bao nhiêu người dùng đủ điều kiện đã bắt đầu chạm tới giá trị.
- **Depth (độ sâu):** mỗi người dùng nhận được bao nhiêu giá trị (ví dụ tỷ trọng giao dịch QR so với tổng chuyển tiền).
- **Frequency (tần suất):** họ quay lại thực hiện bao nhiêu lần trong tuần/tháng.
- **Efficiency (độ mượt):** họ hoàn tất giao dịch nhanh, ít lỗi và ít ma sát đến mức nào.

Đi kèm luôn phải có **Guardrail Metrics** (các chỉ số an toàn không được xấu đi khi tối ưu chuyển đổi: tỷ lệ giao dịch trùng, tỷ lệ lệch đối soát, tỷ lệ `PENDING_UNKNOWN` quá SLA, tỷ lệ khiếu nại gian lận). Nếu bỏ qua guardrail, team có thể tăng conversion giả tạo bằng cách nới bảo mật.

## Ví dụ

### Ví dụ 1: Draft `POST /v1/qr-transfers` bị thiếu field vs bản đã khóa hợp đồng

**Bản nháp thiếu an toàn (dev hay gửi lên trong buổi review sớm):**

```json
{
  "from_wallet": "W1001",
  "qr_string": "VZWALLET|W2045|150000",
  "amount": 150000.0,
  "timestamp": "30/12/2026 15:15:30"
}
```

**Bốn lỗ hổng chết người:** không có `Idempotency-Key` header (retry timeout sẽ trừ tiền đôi), `amount` dùng số thực và thiếu `currency`/`fee_amount`, không có `qr_expires_at` hay chữ ký/mã tham chiếu để chống sửa số tiền (`tampered amount`), `timestamp` không có múi giờ UTC.

**Bản đã bổ sung cho Release 1 của VZ Wallet:**

- Header bắt buộc: `Idempotency-Key: 9b1deb4d-3b7d-4bad-9bdd-2b0d7b3dcb6d` (UUID v4, <= 255 ký tự, không chứa PII).
- Request body (giả định payload đã được bước `POST /v1/qr-transfers/quote` giải mã và xác thực trước đó):

```json
{
  "quote_id": "qt_01JG8X9K2M",
  "from_wallet_id": "W1001",
  "to_wallet_id": "W2045",
  "amount": 150000,
  "currency": "VND",
  "fee_amount": 0,
  "qr_expires_at": "2026-12-30T08:20:00Z",
  "otp_challenge_id": null,
  "client_created_at": "2026-12-30T08:15:30Z"
}
```

- Response chuẩn khi gặp timeout với hệ thống lõi (HTTP `202 Accepted` thay vì `500` mơ hồ):

```json
{
  "transfer_id": "tr_01JG8X9P4R",
  "status": "PENDING_UNKNOWN",
  "error_code": "LEDGER_TIMEOUT_RECONCILING",
  "trace_id": "trace-7c3e9a21",
  "next_poll_after_seconds": 5,
  "created_at": "2026-12-30T08:15:31Z"
}
```

*Ghi chú OpenAPI 3.1/3.2:* trường `otp_challenge_id` khi cho phép giá trị `null` nên khai báo `type: ["string", "null"]` (hoặc `oneOf`/`anyOf` với `{ type: "null" }`) theo JSON Schema Draft 2020-12.

### Ví dụ 2: Bẫy cắt scope khi deadline còn 6 tuần nhưng backlog 8 tuần

Giả định năng lực đội VZ Wallet trong 6 tuần là **6.0 tuần effort** (person-weeks), nhưng tổng backlog ước tính **8.0 tuần** (dôi 2.0 tuần).

Một stakeholder đề nghị: *"Khách rất thích QR liên ngân hàng (1.5 tuần). Tạm bỏ idempotency + timeout recovery (0.9 tuần) và đối soát cuối ngày tự động + audit log (0.6 tuần) đi, ghép lại vừa khít 1.5 tuần, bản sau làm bù!"*

- **Tại sao đề xuất này phá sản:** con số `0.9 + 0.6 = 1.5` tuần khớp nhau trên bảng kế hoạch, nhưng bỏ hai hạng mục an toàn sổ cái biến mọi sự cố rớt mạng thành nguy cơ **trừ tiền hai lần** và **không thể đối soát khi lệch tiền**. Còn QR liên ngân hàng lại phụ thuộc đối tác ngoài (Confidence 50%), dễ trượt thêm deadline.
- **Cách xử lý đúng:** giữ nguyên lõi an toàn (Must = `3.6` tuần, đúng 60% năng lực 6.0 tuần), giữ các phần UX tăng giá trị không rủi ro đối tác (Should `1.2` + Could `1.2` = `2.4` tuần), và chuyển QR liên ngân hàng (`1.5` tuần) sang Release 2 kèm bỏ khung QR lễ hội (`0.5` tuần). Tổng R1 = `6.0` tuần, phần dời/bỏ = `2.0` tuần.

### Ví dụ 3: Một story nhìn tưởng "giống giao dịch thường" nhưng sai bét ở Gherkin

- **Cách viết kém:** `Given tôi quét QR -> When tôi bấm Chuyển -> Then chuyển tiền thành công.` (Không kiểm chứng được khi nào trừ tiền, khi nào chặn, retry thế nào).
- **Cách viết kiểm được (Rule + Scenario ngắn):**

```gherkin
Rule: Retry sau timeout không được trừ tiền hai lần
  Scenario: Client gửi lại cùng Idempotency-Key trong cửa sổ 24 giờ
    Given ví "W1001" có số dư 500000 VND
    And lệnh chuyển 150000 VND tới "W2045" với Idempotency-Key "k-uuid-1" đã thành công
    When client gửi lại request y hệt với Idempotency-Key "k-uuid-1"
    Then hệ thống trả về kết quả giao dịch gốc với cùng transfer_id
    And số dư ví "W1001" vẫn là 350000 VND (không trừ thêm)
```

## Lab

Lab dạng văn bản gồm **8 bài tập capstone** đi trọn case **VZ Wallet** từ một câu yêu cầu *"Cho phép chuyển tiền bằng QR"* tới backlog sẵn sàng release, API check, scope cut memo và kế hoạch đo lường 30 ngày.

- Đề bài: [lab/exercise.md](lab/exercise.md)
- Lời giải mẫu: [lab/solution.md](lab/solution.md) (chỉ mở sau khi tự làm xong)
- Quiz: `python scripts/quiz.py 40-courses/business-analysis-and-product-ownership/08-capstone-qr-transfer/quiz.yml`

## Tóm tắt

- Đừng đi thẳng từ một câu yêu cầu sang ticket code. Thứ tự tối thiểu trước khi dev bắt đầu (*Minimum Viable Ready Gate*): Framing & Discovery -> Phân loại requirement & Decision Owners -> Flow/State model (gồm `PENDING_UNKNOWN`) -> Story Map/INVEST/Gherkin -> OpenAPI contract & quy tắc đối soát.
- Mọi quy tắc hạn mức, OTP, giao dịch treo, đối soát cuối ngày, audit log và đào tạo CSKH đều phải gắn rõ cả loại IIBA lẫn **một người giữ quyền A** giữa business, compliance/risk và hệ thống.
- Trong ví điện tử, `PENDING_UNKNOWN`, `Idempotency-Key` (cùng cửa sổ giữ khóa và kiểm tra lệch tham số), tiền tệ số nguyên (minor unit) + `currency`, UTC ISO-8601 và bất biến đối soát là **cổng an toàn không được cắt**.
- Khi cắt scope theo deadline cố định, dùng **cổng rủi ro + MoSCoW** (Must <= 60%, Should ~20%, Could ~20%, Won't tách khỏi effort release) trước, rồi mới dùng **RICE** để xếp hạng trong cùng tầng; điểm RICE cao nhưng phụ thuộc đối tác rủi ro cao vẫn có thể phải dời sang Release 2.
- Theo Scrum Guide 2020, cam kết chất lượng của Increment là Definition of Done (không phải Definition of Ready bắt buộc); với fintech, DoD phải đi kèm NFR gate, transition checklist (CSKH runbook, EOD ops check), feature flag và tiêu chí rollback.
- Sau launch, theo dõi đồng thời North Star Metric, Input Metrics (Breadth, Depth, Frequency, Efficiency) và **Guardrail Metrics** để quyết định scale, iterate hay pause/rollback.

## Tự đúc kết vào hub note

Mở [hub note](../../../10-knowledge/project-management/business-analysis-and-product-ownership.md), mục **### 8. Capstone**, và tự trả lời bằng lời của bạn (không chép lại bài):

- Từ một câu yêu cầu "cho phép chuyển tiền bằng QR", bạn sẽ chọn làm những artifact nào trước tiên theo thứ tự nào? Nếu dự án bị ép thời gian, thiếu artifact nào bạn sẽ kiên quyết chặn dev chưa bắt đầu?
- Với hạn mức, OTP, giao dịch treo và đối soát cuối ngày: bạn tự phân biệt phần nào thuộc business, compliance hay hệ thống, và ai nên giữ quyền A cho từng phần?
- Hãy nhớ lại một lần team của bạn phải cắt scope sát ngày release: nếu áp dụng cổng rủi ro + MoSCoW (60/20/20) + RICE như bài này, bạn sẽ chứng minh lựa chọn giữ/bỏ khác đi ra sao?
