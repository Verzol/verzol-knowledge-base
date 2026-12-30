---
title: "Backlog và ưu tiên: story map, slicing, MoSCoW, RICE và change request"
type: lesson
domain: project-management
tags: [business-analysis, product-owner, backlog, user-story-mapping, vertical-slicing, moscow, rice, change-request, scrum, fintech]
status: growing
confidence: high
lang: vi
created: 2026-12-30
updated: 2026-12-30
sources:
  - "Jeff Patton, User Story Mapping: https://www.jpattonassociates.com/story-mapping/"
  - "Intercom, RICE: Simple prioritization for product managers: https://www.intercom.com/blog/rice-simple-prioritization-for-product-managers/"
  - "Agile Business Consortium, MoSCoW Prioritisation (DSDM): https://www.agilebusiness.org/resource/moscow-prioritization-template/"
  - "The Scrum Guide 2020 (The Sprint, Sprint Backlog, Sprint Goal): https://scrumguides.org/scrum-guide.html"
related:
  - ../../../10-knowledge/project-management/business-analysis-and-product-ownership.md
  - ../../../50-resources/jeff-patton-user-story-mapping.md
  - ../../../50-resources/intercom-rice-prioritization.md
  - ../../../50-resources/agile-business-consortium-moscow-prioritization.md
---
## Mục tiêu bài học

Sau bài này, bạn có thể:

- Dựng một User Story Map cơ bản (backbone, ribs, walking skeleton, release slices) để thay thế góc nhìn phẳng của Product Backlog.
- Giải thích vì sao chia story theo tầng kỹ thuật (horizontal slicing: UI, API, DB) làm chậm việc ra giá trị, và biết cách chuyển sang vertical slicing theo luồng người dùng.
- Phân biệt câu hỏi mà MoSCoW (DSDM) và RICE (Intercom) trả lời, áp dụng đúng thang đo chuẩn và nhận ra sai lệch khi Reach hoặc Confidence chỉ là phỏng đoán.
- Thực hiện impact analysis có cấu trúc cho change request đến giữa sprint theo rào chắn của Scrum Guide 2020 (bảo vệ Sprint Goal).

Case xuyên suốt khóa học: **VZ Wallet**, một ví điện tử giả lập chuẩn bị ra mắt bản nâng cấp chuyển tiền P2P và QR. Product Backlog đang nhận nhiều yêu cầu cạnh tranh từ Marketing, Risk, CSKH và Growth.

## Lý thuyết

### 1. User Story Map: thoát khỏi "danh sách phẳng"

Một Product Backlog thông thường chỉ là danh sách một chiều xếp từ trên xuống. Jeff Patton nhận xét danh sách phẳng làm mất bức tranh tổng thể (big picture), giống như một **túi lá rụng mất ngữ cảnh (*a bag of context-free mulch*)** hay một danh sách việc làm phẳng: bạn biết việc nào làm trước, nhưng dễ giao nhiều tính năng rời rạc mà người dùng vẫn chưa hoàn thành được hành trình của họ.

**User Story Mapping** biến danh sách phẳng thành bản đồ hai chiều:

| Thành phần | Chiều trên bản đồ | Ý nghĩa |
|---|---|---|
| Backbone (xương sống) | Ngang, trái sang phải | Chuỗi hoạt động (user activities) và tác vụ (user tasks) theo trình tự kể lại hành trình người dùng. Không xếp ưu tiên từ trái sang phải. |
| Ribs (chi tiết, biến thể) | Dọc, dưới mỗi tác vụ | Các story nhỏ, nhánh phụ, ngoại lệ và chi tiết giao diện. Xếp ưu tiên từ trên xuống: quan trọng nhất nằm sát backbone. |
| Walking skeleton | Lát ngang mỏng nhất trên cùng | Phiên bản tối thiểu chạy xuyên suốt từ đầu đến cuối hành trình người dùng (khái niệm Jeff Patton mượn từ Alistair Cockburn) để kiểm chứng luồng lõi và kiến trúc sớm. |
| Release slices | Các đường cắt ngang | Mỗi lát gom story quanh một mục tiêu giá trị (target outcome) cụ thể: Release 1 (MVP), Release 2, Release 3. |

Khi mới khám phá sản phẩm, nguyên tắc của Jeff Patton là đi **"mile wide and an inch deep"**: vẽ hết chiều rộng hành trình người dùng trước, chưa đào sâu chi tiết kỹ thuật ở bước đầu. Nhờ đó team phát hiện sớm lỗ hổng trong luồng và cắt bản phát hành đầu tiên một cách có chủ đích.

### 2. Horizontal slicing và vertical slicing

Hai cách chia nhỏ story dẫn tới hai tốc độ giao giá trị rất khác nhau:

![Horizontal versus vertical slicing in VZ Wallet](../../../assets/business-analysis-and-product-ownership-05-vertical-vs-horizontal-slicing.png)
<!-- alt: Horizontal versus vertical slicing in VZ Wallet. Horizontal slicing splits work by technical layers (DB, API, UI) across three sprints so users get no value until Sprint 3. Vertical slicing cuts thin end-to-end user flows spanning UI, API, and DB so usable value ships after every slice. -->

| Tiêu chí | Horizontal slicing (theo tầng kỹ thuật) | Vertical slicing (theo luồng người dùng) |
|---|---|---|
| Cách chia | Tách thành DB schema, API endpoint, màn hình UI riêng từng sprint | Tách thành từng luồng nghiệp vụ mỏng đi xuyên qua UI + API + DB |
| Thời điểm có giá trị dùng được | Chờ xong tầng cuối (thường là cuối release) | Ngay sau mỗi lát (mỗi sprint đều demo và dùng thử được) |
| Phản hồi và kiểm chứng | Chậm: chỉ phát hiện lỗi luồng hoặc hiểu sai yêu cầu khi tích hợp cuối | Sớm: Sprint Review có phần mềm chạy thật để lấy phản hồi người dùng |
| Rủi ro tích hợp và tiến độ | Cao: trễ 1 tầng kéo toàn bộ tính năng không ra mắt được | Thấp hơn: nếu cắt scope, các lát đã xong vẫn chạy trọn vẹn |

**Vì sao horizontal slicing làm chậm việc ra giá trị:**

- Một bảng DB hoặc một API chưa kết nối UI không giải quyết được vấn đề nào cho người dùng hay CSKH. Không thể đo kết quả hay chạy UAT trên luồng thật.
- Phụ thuộc chéo (dependency) khóa chặt tiến độ: dev backend chờ chốt format với mobile, QA không test được end-to-end cho tới sprint cuối.
- Nếu deadline đến sớm hoặc có change request chen vào, team có "80% code xong" ở từng tầng nhưng **0% tính năng release được**.

Lưu ý: vertical slice vẫn có thể **bắt đầu rất mỏng** (ví dụ chưa hỗ trợ chọn danh bạ, chưa có ảnh biên lai đẹp), miễn là người dùng đi hết được một luồng hoàn chỉnh và tạo ra giá trị thật. Với các tác vụ nền tảng kỹ thuật bắt buộc (spike, hạ tầng bảo mật), hãy tách rõ mục tiêu kiểm chứng thay vì ngụy trang nó thành user story.

### 3. MoSCoW và RICE: hai công cụ trả lời hai câu hỏi khác nhau

Hai khung ưu tiên này bổ trợ nhau chứ không thay thế nhau:

| Khía cạnh | MoSCoW (DSDM) | RICE (Intercom) |
|---|---|---|
| Câu hỏi chính | **Cái nào bắt buộc phải có** để bản phát hành này hợp lệ và sống sót trong deadline cố định? | Trong các ý tưởng khả thi, **ý tưởng nào tạo giá trị trên mỗi đơn vị công sức cao nhất** để làm trước? |
| Bản chất | Phân loại theo mức độ thiết yếu so với thời hạn (timebox) | Chấm điểm định lượng tương đối để xếp hạng |
| Điểm mạnh | Bảo vệ phạm vi tối thiểu, ép stakeholder thương lượng rõ cái gì bỏ được | Giảm tranh cãi cảm tính ("ai nói to hơn thì thắng"), dễ so sánh nhiều ý tưởng |
| Điểm mù | Không xếp thứ tự bên trong cùng nhóm (5 cái Should thì làm cái nào trước?) | Dễ bỏ sót mục bắt buộc pháp lý hoặc dependency có số người chạm ít |

#### MoSCoW theo Agile Business Consortium (DSDM)

- **Must Have (M):** Không thể thương lượng. Trong DSDM, MUST được giải nghĩa là **Minimum Usable SubseT**. Phép thử đơn giản: *nếu thiếu mục này thì chuyện gì xảy ra?* Nếu câu trả lời là phạm luật, không an toàn, triển khai vô nghĩa hoặc phải hủy dự án, nó mới là Must.
- **Should Have (S):** Quan trọng nhưng chưa sống còn ngay ngày ra mắt; nếu bỏ sẽ đau và thường cần cách xử lý tạm (workaround), nhưng sản phẩm vẫn vận hành được.
- **Could Have (C):** Mong muốn có (nice-to-have), ít ảnh hưởng nếu thiếu. Đây là **vùng đệm dự phòng (contingency buffer)** chính khi thời gian hụt.
- **Won't Have (this time) (W):** Đồng thuận không làm trong bản phát hành hiện tại, ghi nhận lại để đánh giá ở chu kỳ sau.

Quy tắc phân bổ **nỗ lực (effort, không phải số lượng item)** theo DSDM của Agile Business Consortium: **Must Have tối đa khoảng 60%** tổng effort, **Could Have khoảng 20%** làm buffer dự phòng, phần còn lại (khoảng **20%**) cho Should Have. Khi team gán 85-90% effort vào Must Have ("lạm phát Must"), dự án mất hoàn toàn khả năng chống đỡ rủi ro và thường xuyên trượt deadline.

#### RICE theo Intercom

Công thức chính xác:

`RICE Score = (Reach * Impact * Confidence) / Effort`

| Yếu tố | Ý nghĩa | Thang đo theo Intercom |
|---|---|---|
| Reach | Số người dùng hoặc khách hàng bị ảnh hưởng trong một khoảng thời gian cố định (thường theo quý) | Con số thực tế (ví dụ 5,000 user/quý), không dùng thang 1-5 tùy ý. **Không trộn** `user/tháng` và `user/quý` trong cùng một bảng |
| Impact | Mức độ tác động lên từng người dùng đơn lẻ | `3` = Massive, `2` = High, `1` = Medium, `0.5` = Low, `0.25` = Minimal |
| Confidence | Độ chắc chắn về ước lượng Reach và Impact (kiềm chế sự lạc quan quá mức) | `100%` = High, `80%` = Medium, `50%` = Low. Dưới `50%` là "total moonshot" |
| Effort | Tổng công sức của cả team (product, design, engineering) | Thường tính theo **person-months** (tháng-người), ước lượng thô theo số nguyên với mức sàn `0.5` cho việc dưới 1 tháng (theo Intercom), thống nhất đơn vị cho toàn bảng |

**Khi Reach hoặc Confidence chỉ là đoán, RICE sai như thế nào:**

- Reach và Confidence nằm trên tử số theo phép **nhân**. Thổi phồng cả hai (ví dụ đoán Reach gấp đôi và tự tin `100%` thay vì `50%`) làm điểm RICE bị **phóng đại gấp 4 lần** dù giá trị thật không đổi.
- Hiệu ứng "giả khách quan" (false precision): một con số như `10,000` trông có vẻ khoa học hơn `8,000`, nhưng nếu đầu vào là phỏng đoán thì điểm RICE chỉ đang hợp thức hóa cảm tính.
- **Lưu ý quan trọng từ Intercom:** Điểm RICE không phải luật cứng. Có những hạng mục điểm thấp vẫn phải làm trước vì là **dependency** cho dự án khác hoặc là **table stakes** (điều kiện tối thiểu để giữ khách hàng hoặc đáp ứng pháp lý). Trong fintech, các mục tuân thủ (compliance), an toàn giao dịch và audit log phải được sàng qua **MoSCoW** trước khi dùng **RICE** để xếp hạng phần còn lại.

### 4. Change request đến giữa sprint: Impact analysis và rào chắn Scrum Guide 2020

Khi có yêu cầu thay đổi (change request, CR) chen vào giữa sprint, PO không quyết định bằng cảm tính "sếp nhờ thì nhận" hay "đang sprint thì từ chối hết". Trước hết cần nhớ ba quy tắc trong **Scrum Guide 2020**:

1. **Làm rõ và thương lượng lại:** Phạm vi có thể được làm rõ và thương lượng lại giữa Developers và Product Owner khi team học thêm thông tin mới trong sprint.
2. **Rào chắn cứng:** Không được thực hiện thay đổi nào **làm nguy hại (endanger) đến Sprint Goal**, và **chất lượng không được giảm** (*Quality does not decrease*).
3. **Hủy sprint:** Chỉ **Product Owner** mới có quyền hủy sprint, và chỉ khi **Sprint Goal trở nên lỗi thời (obsolete)** do thay đổi thị trường, nghiệp vụ hoặc công nghệ.

![Mid-sprint change request triage flow](../../../assets/business-analysis-and-product-ownership-05-change-request-triage.png)
<!-- alt: Mid-sprint change request triage flow. A mid-sprint change request starts with impact analysis covering Sprint Goal, effort, dependencies, and risk. Under Scrum Guide 2020, only the Product Owner can cancel a Sprint if the Sprint Goal becomes obsolete. Otherwise, changes must not endanger the Sprint Goal: fit within capacity, swap an equal non-goal item, or defer to the Product Backlog. -->

Đọc biểu đồ theo các nhánh: trước khi nhận hay từ chối CR, PO cùng BA và Developers thực hiện **impact analysis** trên 5 nhóm thông tin:

| Hạng mục impact analysis | Câu hỏi kiểm tra |
|---|---|
| Sprint Goal | CR có làm Sprint Goal lỗi thời không, hay có đe dọa khả năng đạt Sprint Goal hiện tại không? |
| Effort và capacity | Cần bao nhiêu công dev, design, QA, review để làm xong CR theo đúng Definition of Done? Có chỗ trống trong sprint hay không? |
| Scope đánh đổi (swap) | Nếu nhét vào sprint, item nào không gắn chặt với Sprint Goal sẽ bị bỏ ra để nhường chỗ có công sức tương đương? |
| Truy vết và dependency | CR ảnh hưởng tới story, API, schema dữ liệu, báo cáo, test case hay đối tác bên ngoài nào? (Kết hợp traceability ở bài 4.) |
| Rủi ro và chi phí trễ (cost of delay) | Nếu dời sang sprint sau, thiệt hại thực sự (pháp lý, gian lận, tài chính, uy tín) là gì so với rủi ro làm vỡ sprint hiện tại? |

Sau khi có đủ 5 câu trả lời, **PO cùng Developers** thống nhất một trong ba hướng xử lý phạm vi: **nhận thêm** (khi không đe dọa Sprint Goal và còn capacity), **thương lượng đổi ngang (swap)** với item giá trị thấp hơn không ảnh hưởng Sprint Goal, hoặc **dời vào Product Backlog** để xếp ưu tiên cho sprint sau. Trường hợp thứ tư là **hủy sprint** — chỉ duy nhất **Product Owner** có quyền quyết định khi Sprint Goal đã thực sự lỗi thời.

## Ví dụ

### Ví dụ 1: Sửa bẫy horizontal slicing cho tính năng chuyển tiền QR của VZ Wallet

Yêu cầu từ Growth: "Cho phép người dùng quét mã QR để chuyển tiền."

- **Cách làm sai (horizontal slicing):**
  - Sprint 1: Tạo bảng `qr_transactions` và bảng `qr_templates`.
  - Sprint 2: Viết API decode QR và API tạo giao dịch.
  - Sprint 3: Làm màn hình camera quét QR và màn hình xác nhận.
  - Vấn đề: Hết Sprint 2, lãnh đạo và người dùng thử nghiệm vẫn chưa quét được một mã QR nào. Khi Sprint 3 test thực tế mới phát hiện API chưa trả về tên người nhận đã che một phần.
- **Cách làm đúng (vertical slicing trên Story Map):**
  - Lát 1 (walking skeleton): Quét mã QR tĩnh của ví VZ Wallet nội bộ, điền sẵn người nhận và số tiền, xác nhận chuyển tiền thành công (làm tối thiểu UI + API + DB).
  - Lát 2: Xử lý mã QR lỗi hoặc hết hạn, hiển thị thông báo rõ ràng và cho phép nhập tay.
  - Lát 3: Cho phép người dùng lưu ảnh biên lai và gửi thông báo đẩy cho cả hai bên.
  - Kết quả: Hết Lát 1, team demo được luồng chuyển tiền QR thật và phát hiện sớm lỗ hổng hiển thị tên người nhận.

### Ví dụ 2: So sánh RICE khi đoán mò và bẫy điểm RICE thấp với mục tuân thủ

Đơn vị trong bảng: Reach = số user/tháng, Effort = person-months.

| Hạng mục | Reach | Impact | Confidence | Effort | RICE Score | MoSCoW |
|---|---:|---:|---:|---:|---:|---|
| A. Quét QR chuyển tiền cơ bản (Growth) | 10,000 | 2 | 80% (0.8) | 2 | **8,000** | Must |
| B. Banner hoàn tiền (Marketing, **bản đoán lạc quan**) | 20,000 | 2 | 100% (1.0) | 0.5 | **80,000** | Could |
| B'. Banner hoàn tiền (**bản hiệu chỉnh theo dữ liệu thật**) | 3,000 | 0.5 | 50% (0.5) | 0.5 | **1,500** | Could |
| C. Audit log giao dịch bắt buộc (Risk / Compliance) | 200 | 1 | 100% (1.0) | 1 | **200** | **Must** |

Hai cái bẫy lộ rõ:

- **Bẫy 1 (đoán Reach, Impact, Confidence):** Ở bản đoán B (`20000 * 2 * 1.0 / 0.5 = 80,000`), banner khuyến mãi trông cao gấp 10 lần tính năng lõi Quét QR (`8,000`). Khi kiểm tra log thật, chỉ 3,000 user đủ điều kiện thấy banner, tác động nhỏ (`0.5`) và chưa kiểm chứng (`50%`), điểm tụt xuống `3000 * 0.5 * 0.5 / 0.5 = 1,500`, tức bị thổi phồng hơn **53 lần** (`80,000 / 1,500 = 53.33`).
- **Bẫy 2 (dùng RICE bỏ rơi Compliance):** Mục C chỉ chạm 200 người dùng nội bộ/kiểm toán viên nên RICE chỉ đạt `200`, đứng cuối bảng. Nếu máy móc lấy top điểm RICE, VZ Wallet sẽ thiếu audit log và không được phép go-live. Cách đúng: dùng MoSCoW khóa chặt C vào nhóm Must trước, sau đó mới dùng RICE xếp hạng các tính năng cạnh tranh ở nhóm Should/Could.

### Ví dụ 3: Change request đến ngày 3 của sprint 10 ngày

Bối cảnh: Sprint Goal là "Người dùng hoàn tất chuyển tiền P2P cơ bản bằng số điện thoại". Ngày 3, CSKH gửi CR yêu cầu thêm nút "Xuất sao kê PDF theo tháng" ngay trong sprint vì tuần trước có 15 khách hàng hỏi.

- **Impact analysis nhanh:**
  - Sprint Goal: Không làm mục tiêu P2P lỗi thời và việc từ chối không làm hỏng mục tiêu này.
  - Effort: 3 person-days (bao gồm template PDF, kiểm tra phân quyền, QA).
  - Capacity / swap: Team không còn dư 3 ngày; nếu nhét vào phải bỏ màn hình xác nhận lỗi giao dịch (việc đang bảo vệ Sprint Goal).
  - Cost of delay: 15 khách/tuần có thể tạm xem lịch sử trên màn hình hoặc nhận CSV qua CSKH (workaround).
- **Quyết định của PO:** Không nhận vào sprint hiện tại, không hủy sprint. Đưa item "Xuất sao kê PDF" vào Product Backlog, kiểm tra dữ liệu Reach thực tế và xếp ưu tiên ở buổi refinement cho sprint sau.

## Lab

Lab dạng văn bản gồm 6 bài thực hành tăng dần trên bối cảnh **VZ Wallet**: tự làm từng bài trước khi mở lời giải.

- Đề bài: [lab/exercise.md](lab/exercise.md)
- Lời giải: [lab/solution.md](lab/solution.md) (chỉ mở sau khi tự làm)
- Quiz: `python scripts/quiz.py 40-courses/business-analysis-and-product-ownership/05-backlog-prioritization/quiz.yml`

## Tóm tắt

- User Story Map sắp backlog theo hai chiều (backbone ngang là hành trình người dùng, ribs dọc là ưu tiên chi tiết) để không đánh mất bức tranh lớn và giúp cắt walking skeleton / release slices hợp lý.
- Chia story theo tầng kỹ thuật (horizontal slicing) giữ giá trị ở cuối release và tăng rủi ro tích hợp. Vertical slicing cắt luồng người dùng mỏng xuyên qua UI + API + DB để ra giá trị và phản hồi sớm.
- MoSCoW trả lời "cái nào bắt buộc trong timebox?" (DSDM khuyến nghị Must tối đa khoảng 60% effort, Could khoảng 20% làm buffer). RICE trả lời "làm cái nào trước để tối ưu giá trị trên công sức?" (`(Reach * Impact * Confidence) / Effort`).
- Không lấy RICE làm luật cứng: phỏng đoán Reach hoặc Confidence làm điểm lệch theo cấp số nhân, và các mục compliance/dependency có điểm RICE thấp vẫn có thể là Must Have.
- Khi có change request giữa sprint, PO phải phân tích ảnh hưởng (Sprint Goal, effort, swap, dependency/traceability, chi phí trễ). Theo Scrum Guide 2020, không thay đổi nào được làm nguy hại Sprint Goal; chỉ PO được hủy sprint khi Sprint Goal lỗi thời.

## Tự đúc kết vào hub note

Mở [hub note](../../../10-knowledge/project-management/business-analysis-and-product-ownership.md), phần chủ đề 5, và trả lời ba câu hỏi sau bằng lời của bạn (không chép lại bài này):

- Vì sao chia story theo tầng kỹ thuật (UI, API, DB) thường làm chậm việc ra giá trị? Vertical slicing theo luồng người dùng khác ở đâu?
- MoSCoW và RICE trả lời hai câu hỏi khác nhau thế nào? Khi Reach hoặc Confidence chỉ là đoán thì RICE sai ra sao?
- Change request đến giữa sprint: trước khi nhận hay từ chối, PO cần impact analysis những gì?
