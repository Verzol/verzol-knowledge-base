---
title: "Mô hình hóa quy trình và dữ liệu: BPMN, use case, sequence, state"
type: lesson
domain: project-management
tags: [business-analysis, bpmn, process-modeling, use-case, sequence-diagram, state-machine, data-modeling, fintech]
status: growing
confidence: high
lang: vi
created: 2026-12-30
updated: 2026-12-30
sources:
  - "OMG BPMN 2.0.2 specification (ISO/IEC 19510): https://www.omg.org/spec/BPMN/2.0.2/About-BPMN"
  - "IIBA BABOK Guide v3, Chapter 10 Techniques (10.35, 10.42, 10.44, 10.47): https://www.iiba.org/career-resources/a-business-analysis-professionals-foundation-for-success/babok/"
  - "OMG UML 2.5.1 specification (Chapter 14 StateMachines, Chapter 17 Interactions): https://www.omg.org/spec/UML/2.5.1"
  - "Camunda 8 BPMN 2.0 documentation (Exclusive and Parallel Gateways): https://docs.camunda.io/docs/components/modeler/bpmn/"
related:
  - ../../../10-knowledge/project-management/business-analysis-and-product-ownership.md
  - ../../../50-resources/omg-bpmn-2-0-2-specification.md
  - ../../../50-resources/iiba-babok-guide.md
---
## Mục tiêu bài học

Sau bài này, bạn có thể:

- Phân biệt đúng bốn loại mô hình (BPMN, use case, sequence diagram, state diagram) và chọn đúng loại cho từng câu hỏi của stakeholder hoặc dev.
- Đọc và bắt lỗi các thành phần BPMN 2.0.2 hay vẽ sai: pool, lane, sequence flow, message flow, và đặc biệt là exclusive gateway (XOR) so với parallel gateway (AND).
- Viết đặc tả use case gọn và đọc được sequence diagram cho một luồng chuyển tiền có tích hợp đối tác, bao gồm cả nhánh timeout.
- Thiết kế bảng chuyển trạng thái (state transition table) cho giao dịch, giải thích vì sao trạng thái `unknown`/`timeout` hay bị quên và hậu quả nguy hiểm nếu coi timeout là `failed`.
- Phác thảo mô hình dữ liệu khái niệm (conceptual data model) tối thiểu cho giao dịch chuyển tiền mà không mất dấu vết kiểm toán (audit trail).

Bài này tiếp tục dùng case xuyên suốt **VZ Wallet** (ví điện tử giả lập) với tính năng chuyển tiền P2P gọi qua cổng ngân hàng đối tác (partner bank gateway), có xác thực OTP và đối soát khi timeout.

## Lý thuyết

### 1. Bốn loại mô hình: mỗi loại trả lời một câu hỏi riêng

Theo BABOK Guide v3 (chương 10: Techniques), bốn kỹ thuật mô hình hóa hay đi cùng nhau gồm **Process Modelling** (mục 10.35), **Sequence Diagrams** (mục 10.42), **State Modelling** (mục 10.44), và **Use Cases and Scenarios** (mục 10.47). Khi chỉ dùng một loại hình vẽ cho mọi thứ, bạn sẽ thiếu thông tin quan trọng mà không nhận ra.

| Mô hình | Câu hỏi chính nó trả lời | Đối tượng đọc chính | Câu hỏi nó KHÔNG trả lời tốt |
|---|---|---|---|
| **BPMN** (process diagram) | Quy trình nghiệp vụ đầu-cuối (end-to-end) đi qua những bước nào, ai chịu trách nhiệm bước nào (pool/lane), rẽ nhánh hay chạy song song ở đâu? | Business, vận hành, CSKH, BA, dev | Payload API gọi giữa các service trông ra sao? Danh sách đầy đủ các chuyển trạng thái hợp lệ của một bản ghi? |
| **Use case** | Actor (người dùng/hệ thống ngoài) muốn đạt mục tiêu gì qua hệ thống, luồng chính và các ngoại lệ theo ngôn ngữ người dùng là gì? | PO, BA, QA, stakeholder nghiệp vụ | Hai bên nội bộ gọi nhau theo thứ tự thời gian nào? Song song hay chờ nhau ở tầng hệ thống? |
| **Sequence diagram** (UML 2.5.1, ch. 17) | Thành phần nào (lifeline) gọi thành phần nào, theo đúng thứ tự thời gian từ trên xuống dưới, đồng bộ (synchronous) hay bất đồng bộ (asynchronous)? | Dev, architect, QA tích hợp, partner tech | Vận hành thủ công ngoài hệ thống làm gì (như CSKH gọi lại khách hàng)? Tổng thể vòng đời nghiệp vụ? |
| **State diagram** (UML 2.5.1, ch. 14) | Một thực thể (ví dụ bản ghi giao dịch `Transfer`) có những trạng thái rời rạc nào, sự kiện/điều kiện nào cho phép chuyển trạng thái, và chuyển nào bị cấm? | Dev backend, QA, vận hành, đối soát | Bước giao diện người dùng (UI) nào thu thập dữ liệu? Thứ tự gọi 5 microservice để tạo ra sự kiện đó? |

Ghi nhớ nhanh:

- Nếu stakeholder hỏi "ai xử lý bước duyệt giao dịch treo?": mở **BPMN**.
- Nếu QA hỏi "người dùng làm sai OTP 3 lần thì thấy gì?": mở **use case** (alternative/exception flow).
- Nếu dev hỏi "Wallet Core trả kết quả trước rồi mới bắn webhook hay chờ Partner Bank xong mới trả?": mở **sequence diagram**.
- Nếu đối soát hỏi "giao dịch đang `failed` mà ngân hàng báo đã trừ tiền thì có cập nhật thẳng sang `success` không?": mở **state diagram**.

Không có mô hình nào "tốt nhất". Một tính năng tài chính như chuyển tiền P2P thường cần **kết hợp**: BPMN cho quy trình, use case cho phạm vi và ngoại lệ người dùng, sequence cho tích hợp kỹ thuật, state cho vòng đời dữ liệu, và mô hình dữ liệu khái niệm để không sót bảng hay audit log.

### 2. BPMN 2.0.2: swimlane, loại mũi tên và hai gateway dễ nhầm

**BPMN** (Business Process Model and Notation) 2.0.2 của OMG là tiêu chuẩn quốc tế tương đương **ISO/IEC 19510**, hỗ trợ ba dạng sơ đồ chính: Process, Collaboration và Choreography. Trong công việc BA hằng ngày, bạn dùng nhiều nhất là **Process** và **Collaboration** (có nhiều pool trao đổi thông điệp).

#### Pool, Lane, Sequence Flow và Message Flow

| Thành phần | Ý nghĩa | Quy tắc bắt buộc |
|---|---|---|
| **Pool** | Một bên tham gia độc lập (participant), ví dụ: "VZ Wallet", "Partner Bank", "Customer" | Mỗi pool chứa một quy trình riêng biệt |
| **Lane** | Bộ phận/vai trò nội bộ **bên trong** một pool, ví dụ: trong pool VZ Wallet có lane `Mobile App`, `Wallet Core`, `Ops/Reconciliation` | Không dùng lane để chứa đối tác bên ngoài độc lập |
| **Sequence flow** (nét liền, đầu mũi tên đặc) | Thứ tự thực hiện công việc **trong cùng một pool** | **Không được cắt qua ranh giới pool** |
| **Message flow** (nét đứt, vòng tròn đầu, mũi tên rỗng cuối) | Thông điệp trao đổi **giữa hai pool khác nhau** | Chỉ đi xuyên giữa các pool, không nối hai thành phần bất kỳ trong cùng một pool (kể cả khác lane) và không nối vào gateway |

Lỗi rất hay gặp: vẽ **sequence flow nét liền** nối thẳng từ task của VZ Wallet sang task của Partner Bank. Cách vẽ đó ám chỉ VZ Wallet điều khiển trực tiếp quy trình nội bộ của ngân hàng đối tác, sai về cả kỹ thuật lẫn trách nhiệm.

#### Exclusive Gateway (XOR) và Parallel Gateway (AND)

Cả hai đều có hình thoi (diamond), nhưng hành vi rẽ nhánh (**diverging/splitting**) và hợp nhánh (**converging/joining**) trái ngược hoàn toàn.

![BPMN Exclusive Gateway (XOR) vs Parallel Gateway (AND)](../../../assets/business-analysis-and-product-ownership-03-gateway-xor-vs-and.png)
<!-- alt: Side-by-side comparison of BPMN Exclusive Gateway (XOR) and Parallel Gateway (AND). On the left, an XOR split checks whether the transfer amount exceeds 1M VND and sends the flow down exactly one path (Verify OTP or Skip OTP default); the XOR join acts as a pass-through and forwards whichever branch arrives without waiting. On the right, an AND split forks the flow into both Send push alert and Write audit log concurrently with no conditions; the AND join waits until all incoming branches arrive before moving to Complete step. -->

| Tiêu chí | Exclusive Gateway (XOR, ký hiệu `X` hoặc để trống) | Parallel Gateway (AND, ký hiệu `+`) |
|---|---|---|
| Khi **tách nhánh** (diverging) | Đánh giá điều kiện trên các nhánh ra và chọn **đúng một** nhánh | Kích hoạt **tất cả** nhánh ra đồng thời, **không** đánh giá điều kiện |
| Nhánh mặc định (default flow) | Nên đánh dấu một nhánh không có điều kiện làm default flow. Theo tài liệu Camunda 8, nếu không có điều kiện nào khớp **và** không có default flow, engine sẽ báo lỗi (incident) | Không có nhánh mặc định vì mọi nhánh đều chạy |
| Khi **hợp nhánh** (converging) | **Đi thẳng qua (pass-through)**, không chờ các nhánh khác | **Đồng bộ (synchronize)**: chờ **tất cả** nhánh vào đều tới nơi mới đi tiếp |

**Vẽ nhầm thì dev hiểu sai luồng ra sao?**

1. **Dùng AND khi tách cho điều kiện loại trừ (ví dụ `Amount > 1M` và `Amount <= 1M`):** Dev đọc theo ký hiệu `+` sẽ kích hoạt cả hai nhánh cùng lúc (vừa bắt nhập OTP vừa bỏ qua OTP).
2. **Dùng AND khi hợp cho hai nhánh đến từ XOR:** Vì chỉ có một nhánh từng chạy, AND join sẽ chờ mãi nhánh kia không bao giờ tới. Quy trình bị treo vĩnh viễn (**deadlock**).
3. **Dùng XOR khi tách cho hai việc bắt buộc chạy song song (ví dụ gửi push notification và ghi audit log):** Dev sẽ tưởng chỉ làm một trong hai việc, làm rơi audit log hoặc quên thông báo.
4. **Dùng XOR khi hợp sau AND split:** Nhánh nhanh hơn đi qua ngay lập tức mà không chờ nhánh kia xong, dẫn tới bước tiếp theo chạy sớm hoặc chạy lặp hai lần (ví dụ đánh dấu giao dịch hoàn tất khi bút toán sổ cái còn chưa ghi xong).

### 3. Use case specification gọn

Biểu đồ use case (hình người que và hình oval) chỉ là mục lục. Giá trị thật nằm ở **use case specification** (đặc tả bằng chữ) với 7 mục gọn:

1. **Use case name & Goal:** Động từ + tân ngữ, nêu rõ mục tiêu người dùng (ví dụ: "Chuyển tiền P2P").
2. **Primary actor & Secondary actors:** Ai khởi tạo (người dùng gửi tiền), hệ thống/vai trò nào tham gia hỗ trợ (Partner Bank, dịch vụ OTP).
3. **Preconditions:** Điều kiện phải đúng **trước khi** use case bắt đầu (ví dụ: người dùng đã đăng nhập, ví đang hoạt động không bị khóa).
4. **Trigger:** Sự kiện khởi động use case (người dùng nhấn "Chuyển tiền").
5. **Main success scenario (happy path):** Các bước đánh số `1, 2, 3...`, mỗi bước một chủ thể và một hành động rõ ràng.
6. **Alternative & Exception flows:** Đánh số bám theo bước rẽ nhánh (`3a`, `5a`, `5b`), ghi rõ điều kiện rẽ, hành động xử lý, và bước quay lại hoặc kết thúc.
7. **Postconditions:** Tách rõ **Success postcondition** (dữ liệu phải đúng khi thành công) và **Minimal guarantee / Failure postcondition** (dữ liệu phải an toàn ra sao khi thất bại hoặc timeout).

Mục hay bị bỏ sót nhất là **failure postcondition**: nếu bước gọi Partner Bank lỗi, tiền của người gửi đang giữ (hold) hay đã nhả (release), và bản ghi giao dịch ở trạng thái nào?

### 4. Sequence diagram cho luồng tích hợp hệ thống

Sequence diagram (UML 2.5.1, chương 17) đọc theo hai trục:

- **Trục ngang:** Các **lifeline** (actor, service, hệ thống ngoài). Nên xếp từ trái sang phải theo chiều request đi sâu dần: `App` -> `API Gateway` -> `Wallet Core` -> `Partner Bank` -> `Notification`.
- **Trục dọc:** Thời gian trôi từ trên xuống dưới.

Ba quy ước cần đọc chuẩn để không hiểu sai thiết kế:

- **Synchronous call** (mũi tên nét liền, đầu đặc): bên gọi **chờ** phản hồi (return arrow nét đứt) rồi mới làm bước tiếp.
- **Asynchronous message / event** (nét liền, đầu mũi tên mở): bên gọi **không chờ** xử lý xong (ví dụ đẩy message vào queue hoặc gửi push notification, webhook callback từ Partner Bank gọi ngược lại sau vài giây/phút). Khác với mũi tên phản hồi (return/reply arrow) vẽ nét đứt.
- **Combined fragment (`alt`, `opt`, `loop`):**
  - `alt`: các nhánh loại trừ nhau (ví dụ `[Bank returns 200 OK]` / `[Bank returns 4xx rejected]` / `[Timeout or 5xx]`).
  - `opt`: nhánh tùy chọn (ví dụ `[Amount > 1M]` thì gọi xác thực OTP).
  - `loop`: lặp lại (ví dụ reconciliation job quét mỗi 5 phút với các giao dịch `unknown`).

Trong đặc tả fintech, một sequence diagram chỉ có đường đi vui vẻ mà không có khối `alt` cho **timeout / duplicate callback** thì chưa đủ để dev code.

### 5. State diagram và cái bẫy `unknown` (timeout)

State diagram theo dõi vòng đời của **một bản ghi giao dịch** (ví dụ `Transfer`). Khác với BPMN vẽ cả công việc người lẫn máy, state diagram trả lời câu hỏi sắc lạnh hơn: *ở thời điểm hiện tại, giao dịch này được phép chuyển sang trạng thái nào tiếp theo?*

![VZ Wallet P2P Transfer State Machine](../../../assets/business-analysis-and-product-ownership-03-transaction-state-machine.png)
<!-- alt: State machine for a VZ Wallet P2P transfer showing six states: initiated, pending, unknown timeout, success, failed, and reversed. From initiated, validation or OTP failure moves to failed while OTP success moves to pending. From pending, bank confirmation moves to success, explicit bank rejection moves to failed, and timeout or 5xx moves to unknown. From unknown, reconciliation or webhook moves the transfer to success if settled or to failed if not executed. From success, a refund or dispute moves the transfer to reversed. -->

Sáu trạng thái chuẩn cho chuyển tiền P2P tại VZ Wallet:

| Trạng thái | Ý nghĩa nghiệp vụ | Tiền đang ở đâu? | Trạng thái tiếp theo hợp lệ |
|---|---|---|---|
| `initiated` | Người dùng mới tạo lệnh, đang kiểm tra số dư, hạn mức, OTP; chưa gửi sang ngân hàng | Chưa trừ, chưa giữ | `pending`, `failed` |
| `pending` | Đã kiểm tra xong, đã giữ tiền (hold) nội bộ, đã gắn `idempotency_key` và đang gọi Partner Bank | Đang tạm giữ (hold) | `success`, `failed`, `unknown` |
| `unknown` | Gọi Partner Bank bị timeout, rớt mạng hoặc nhận lỗi 5xx. **Chưa biết tiền đã sang bên kia hay chưa** | **Tiếp tục giữ (hold)**, không tự ý nhả | `success`, `failed` (chỉ qua webhook hoặc đối soát/status inquiry) |
| `success` | Partner Bank đã xác nhận quyết toán (settled) | Đã trừ người gửi, đã chuyển | `reversed` |
| `failed` | Chắc chắn giao dịch **không** được thực hiện (lỗi trước khi gửi, ngân hàng từ chối rõ, hoặc đối soát xác nhận không tồn tại) | Đã nhả hold (hoặc không có hold) | *(trạng thái kết thúc - terminal)* |
| `reversed` | Giao dịch trước đó đã `success` nhưng sau đó bị hoàn tiền/khiếu nại/bị ngân hàng trả ngược | Đã ghi bút toán hoàn (credit) đối ứng | *(trạng thái kết thúc - terminal)* |

**Trạng thái nào hay bị quên nhất, và vì sao nó nguy hiểm?**

Trạng thái **`unknown` (timeout)** là trạng thái hay bị quên nhất vì cả stakeholder lẫn dev mới hay tư duy nhị phân "thành công hoặc thất bại".

Sự thật trong hệ thống phân tán: **Timeout không phải là thất bại.** Timeout chỉ có nghĩa là *"chúng ta không nhận được câu trả lời kịp lúc"*. Partner Bank có thể đã nhận lệnh và chuyển tiền xong rồi, chỉ có gói tin phản hồi bị đứt giữa đường.

Nếu quên trạng thái `unknown` và gán timeout thành `failed`, hai thảm họa xảy ra:

1. **Chuyển tiền hai lần (double charge):** Hệ thống nhả tiền và báo lỗi cho người dùng. Người dùng bấm chuyển lại với một mã giao dịch mới. Cả hai lệnh đều chạy ở Partner Bank, người gửi bị trừ hai lần.
2. **Mất tiền / lệch sổ cái:** Hệ thống nhả tiền hold cho người gửi ngay khi timeout, dù Partner Bank thực tế đã ghi có cho người nhận. Do đó đối soát cuối ngày phát hiện hụt tiền và CSKH không có trạng thái chuẩn để giải thích cho khách.

Quy tắc sống còn khi thiết kế state diagram cho giao dịch:

- **Không bao giờ** cho phép chuyển `failed -> success` hay `success -> pending`. Nếu một bản ghi `failed` bỗng nhận được webhook "đã quyết toán" do race condition (đối tác trả lời trễ), hệ thống phải tạo **cảnh báo đối soát/ngoại lệ** và xử lý qua quy trình rõ ràng, không âm thầm lật trạng thái cũ.
- **Không ghi đè lịch sử:** luôn lưu log mọi lần chuyển trạng thái kèm thời điểm, nguồn kích hoạt (`sync_api`, `webhook`, `reconciliation_job`, `ops_manual`).
- Mọi lệnh gọi retry sang Partner Bank phải mang cùng **`idempotency_key`** (chi tiết kỹ thuật sẽ học sâu ở Bài 06) hoặc chuyển thành **status inquiry** (truy vấn trạng thái) thay vì gửi lệnh tạo giao dịch mới.

### 6. Mô hình dữ liệu khái niệm (conceptual data model) tối thiểu

BA không cần chọn kiểu index hay tối ưu SQL, nhưng BA **phải** biết các thực thể cốt lõi để không làm mất dấu vết kiểm toán (audit trail).

Sai lầm phổ biến nhất của tài liệu nghiệp vụ mới là mô tả: *"Khi chuyển tiền, trừ cột `balance` của người gửi và cộng cột `balance` của người nhận"*. Cách nghĩ này làm mất hoàn toàn lịch sử: khi có lệch số dư 500.000 VND, không ai chứng minh được sai do giao dịch nào.

Mô hình khái niệm tối thiểu cho VZ Wallet chuyển tiền P2P:

| Thực thể (Entity) | Một dòng đại diện cho gì? | Mối quan hệ chính | Lưu ý kiểm toán |
|---|---|---|---|
| `Wallet` | Một ví của người dùng | `1 Wallet` có `0..N Transfer` (gửi/nhận) và `0..N LedgerEntry` | Số dư hiển thị chỉ là ảnh chụp (snapshot) hoặc tổng hợp từ `LedgerEntry` |
| `Transfer` | Một ý định chuyển tiền P2P (có `idempotency_key`, `amount`, `status`, `partner_ref`) | `1 Transfer` sinh ra `0..N LedgerEntry` và có thể nhận `0..N WebhookEvent` | Có ràng buộc duy nhất (unique) cho `idempotency_key` |
| `LedgerEntry` | Một dòng bút toán **bất biến (append-only)**: ghi nợ (`debit`), ghi có (`credit`), giữ (`hold`), nhả (`release`), hoặc hoàn (`reversal`) | Thuộc về `1 Wallet` và liên kết `1 Transfer` | **Không bao giờ `UPDATE` hoặc `DELETE`**. Sửa sai bằng cách ghi bút toán mới đối ứng |
| `WebhookEvent` | Một sự kiện thô (raw callback) nhận từ Partner Bank | Gắn vào `0..1 Transfer` (qua `partner_ref` hoặc `transfer_id`) | Có thể nhận trùng hoặc đến sai thứ tự, nên cần lưu `event_id` duy nhất và `payload` gốc |
| `ReconciliationJob` | Một lần chạy job đối soát (định kỳ hoặc cuối ngày) | Quét và ghi kết quả đối chiếu với `0..N Transfer` đang `unknown` hoặc lệch trạng thái | Lưu mốc thời gian chạy, nguồn đối chiếu, số lượng khớp/lệch |

## Ví dụ

### Ví dụ 1: Cùng một giao dịch chuyển 1.500.000 VND nhìn qua 4 mô hình

Tình huống: Minh chuyển 1.500.000 VND cho Lan qua VZ Wallet (vượt ngưỡng 1.000.000 VND nên phải xác thực OTP).

| Mô hình | Thông tin nổi bật nhất nó bắt được |
|---|---|
| BPMN | Tách rõ 2 pool (`VZ Wallet` và `Partner Bank`) giao tiếp bằng message flow nét đứt; nếu đối soát treo quá 24 giờ thì chuyển sang lane `Ops` xử lý thủ công |
| Use case | Bước `3a`: Minh nhập sai OTP 3 lần thì khóa tạm chức năng chuyển tiền 15 phút; failure postcondition đảm bảo chưa tạo hold tiền |
| Sequence diagram | `Wallet Core` ghi hold và trả `202 Accepted` cho `API Gateway`, sau đó mới chờ webhook `transfer.settled` từ `Partner Bank` nếu lời gọi đầu vượt 3 giây |
| State diagram | Khi Partner Bank trả `504 Gateway Timeout`, `Transfer` chuyển `pending -> unknown` (không chuyển sang `failed`), khóa nút "Thử lại tạo lệnh mới" |

### Ví dụ 2: Bẫy vẽ nhầm Exclusive Gateway thành Parallel Gateway

- **Thiết kế lỗi:** Sau bước `Kiểm tra số tiền`, BA vẽ ký hiệu `+` (Parallel) tách thành 2 nhánh `Số tiền > 1M: Xác thực OTP` và `Số tiền <= 1M: Bỏ qua OTP`, rồi gom lại bằng ký hiệu `X` (Exclusive).
- **Hậu quả khi dev code theo hình:** Ký hiệu `+` nói "chạy cả hai nhánh bất kể điều kiện", nên hệ thống sẽ vừa gửi OTP vừa đẩy luồng bỏ qua OTP chạy thẳng sang bước chuyển tiền.
- **Cách sửa:** Đổi cả split lẫn join thành **Exclusive Gateway (`X`)**. Gắn điều kiện rõ trên nhánh ra (`amount > 1_000_000`), và đánh dấu nhánh `amount <= 1_000_000` là **default flow** để không bao giờ rơi vào trạng thái không có nhánh khớp.

### Ví dụ 3: Bẫy coi Timeout là Failed và cách sửa

- **Cách làm sai:**
  1. `Wallet Core` gửi lệnh 500.000 VND sang `Partner Bank`.
  2. Mạng chập chờn, `Wallet Core` không nhận phản hồi sau 5 giây.
  3. `Wallet Core` set `status = failed`, nhả tiền hold, báo app "Chuyển tiền thất bại, vui lòng thử lại".
  4. Người dùng bấm chuyển lại -> app tạo `transfer_id` mới -> `Partner Bank` xử lý thành công cả hai -> người dùng mất **1.000.000 VND**.
- **Cách làm đúng:**
  1. `Wallet Core` lưu `Transfer` với `status = pending`, ghi bút toán `hold` và gắn `idempotency_key` duy nhất.
  2. Sau 5 giây timeout, `Wallet Core` chuyển `pending -> unknown`, **giữ nguyên `hold`**, báo app: "Giao dịch đang được kiểm tra với ngân hàng. Vui lòng không chuyển lại lúc này."
  3. `ReconciliationJob` (hoặc webhook đến trễ) gọi status inquiry bằng `idempotency_key`. Nếu Partner Bank trả "settled", cập nhật `unknown -> success` và chốt bút toán `debit`. Nếu Partner Bank trả "not found/rejected", cập nhật `unknown -> failed` và ghi bút toán `release` để trả tiền lại cho người gửi.

## Lab

Lab dạng văn bản gồm 6 bài tăng dần độ khó trên case **VZ Wallet**. Hãy tự làm hết từng bài rồi mới mở lời giải.

- Đề bài: [lab/exercise.md](lab/exercise.md)
- Lời giải: [lab/solution.md](lab/solution.md) (chỉ mở sau khi tự làm)
- Quiz: `python scripts/quiz.py 40-courses/business-analysis-and-product-ownership/03-process-data-modeling/quiz.yml`

## Tóm tắt

- Bốn mô hình trả lời bốn câu hỏi khác nhau: **BPMN** (quy trình đầu-cuối và ai làm), **Use case** (mục tiêu actor và luồng ngoại lệ người dùng), **Sequence** (thứ tự gọi thông điệp giữa các hệ thống), **State** (vòng đời và chuyển trạng thái hợp lệ của dữ liệu).
- Trong BPMN 2.0.2: `sequence flow` (nét liền) chỉ đi trong cùng một pool; giao tiếp giữa hai pool độc lập phải dùng `message flow` (nét đứt).
- **Exclusive Gateway (XOR)** chọn đúng một nhánh khi tách (nên có default flow) và đi thẳng qua khi hợp; **Parallel Gateway (AND)** chạy mọi nhánh khi tách và chờ đủ mọi nhánh khi hợp. Nhầm hai loại này gây lỗi logic nghiêm trọng hoặc deadlock.
- **Timeout không phải là `failed`.** Luôn có trạng thái `unknown`, giữ tiền hold, chặn retry mù với mã giao dịch mới, và chốt trạng thái qua webhook hoặc đối soát (reconciliation).
- Không thiết kế chuyển tiền theo kiểu ghi đè một cột `balance` duy nhất; luôn tách `Transfer` và `LedgerEntry` bất biến (append-only) để bảo toàn audit trail.

## Tự đúc kết vào hub note

Mở [hub note](../../../10-knowledge/project-management/business-analysis-and-product-ownership.md), mục **3. Mô hình hóa quy trình và dữ liệu: BPMN, use case, sequence, state**, và tự trả lời bằng lời của bạn (không chép lại bài học):

- Lấy một giao dịch thực tế bạn từng làm hoặc từng dùng: BPMN, sequence diagram và state diagram mỗi loại trả lời điều gì mà hai loại kia không trả lời được?
- Exclusive gateway khác parallel gateway ở cả đầu tách lẫn đầu hợp thế nào? Kể một lỗi thật hoặc tình huống cụ thể nếu vẽ nhầm.
- Vì sao trạng thái `unknown`/`timeout` hay bị quên, và thiết kế thế nào để tránh chuyển tiền hai lần?
