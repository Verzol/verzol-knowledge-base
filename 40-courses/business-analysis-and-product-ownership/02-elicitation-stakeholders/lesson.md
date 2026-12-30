---
title: "Elicitation và quản lý stakeholder"
type: lesson
domain: project-management
tags: [business-analysis, elicitation, stakeholder-management, raci, interview, workshop, decision-brief, product-owner]
status: growing
confidence: high
lang: vi
created: 2026-12-30
updated: 2026-12-30
sources:
  - "IIBA BABOK Guide (Elicitation and Collaboration knowledge area summary): https://www.iiba.org/career-resources/a-business-analysis-professionals-foundation-for-success/babok/"
  - "The Scrum Guide 2020 (Product Owner, Product Backlog, Sprint Review): https://scrumguides.org/scrum-guide.html"
related:
  - ../../../10-knowledge/project-management/business-analysis-and-product-ownership.md
  - ../../../10-knowledge/project-management/raci-matrix.md
  - ../../../50-resources/iiba-babok-guide.md
  - ../../../50-resources/the-scrum-guide-2020.md
---
## Mục tiêu bài học

Sau bài này, bạn có thể:

- Chọn đúng kỹ thuật elicitation (interview, workshop, observation, document analysis, survey) theo bối cảnh của **VZ Wallet**, và giải thích khi nào interview tốt hơn workshop (cũng như ngược lại).
- Phân biệt câu hỏi dẫn tới solution với câu hỏi đào ra need, và áp dụng kỹ thuật hỏi tiếp (open-ended questions, 5 Whys) để bóc tách nhu cầu thật đằng sau yêu cầu kiểu "tôi muốn nút X".
- Dùng bản đồ Power/Interest và [RACI matrix](../../../10-knowledge/project-management/raci-matrix.md) kết hợp nguyên tắc của Scrum Guide 2020 để xác định ai có quyền quyết định khi Risk và Marketing xung đột (ví dụ bài toán OTP vs giảm bước).
- Soạn một Decision Brief đủ thông tin (dữ liệu nền, ràng buộc cứng, phương án, đánh đổi, chỉ số theo dõi, đề xuất) để các bên tranh luận trên cùng một cơ sở.
- Áp dụng bộ tiêu chí sẵn sàng (elicitation readiness checklist) để quyết định đã đủ điều kiện viết đặc tả hay còn khoảng trống cần quay lại hỏi tiếp.

Case xuyên suốt khóa học: **VZ Wallet**, một ví điện tử giả lập. Ngoài tính năng chuyển tiền P2P hiện tại, đội sản phẩm sắp triển khai **chuyển tiền bằng QR**. Các bên liên quan (stakeholders) gồm: Ban điều hành / Sponsor, người dùng cá nhân, CSKH, Risk/Compliance, Operations (Vận hành), Marketing, và Tech/Vendor lõi giao dịch.

## Lý thuyết

### 1. Elicitation và Collaboration theo IIBA BABOK Guide

Trong *IIBA BABOK Guide* (chương 4), vùng kiến thức **Elicitation and Collaboration** không chỉ là "ngồi họp ghi yêu cầu". Theo mô tả công khai của IIBA (across the Knowledge Area and Chapter 4 task summaries), vùng kiến thức này gồm năm đầu việc (tasks) được thực hiện lặp đi lặp lại / liên tục (iterative, ongoing):

| Task (BABOK Guide) | Mục tiêu chính |
|---|---|
| Prepare for Elicitation | Xác định mục tiêu, chọn kỹ thuật, chuẩn bị tài liệu nền và lịch làm việc trước khi gặp stakeholder |
| Conduct Elicitation | Khai thác thông tin từ stakeholder hoặc tài liệu bằng kỹ thuật phù hợp |
| Confirm Elicitation Results | Kiểm tra thông tin vừa thu thập có chính xác, nhất quán và các bên có hiểu giống nhau không |
| Communicate Business Analysis Information | Truyền đạt thông tin phân tích đúng người, đúng lúc, đúng định dạng |
| Manage Stakeholder Collaboration | Khuyến khích stakeholder hợp tác hướng tới mục tiêu chung, giữ cam kết và mức độ tham gia (thực tế thường đi kèm tháo gỡ vướng mắc/xung đột) |

Lưu ý: nội dung chi tiết bên trong từng mục của *BABOK Guide* thuộc tài liệu bản quyền thành viên IIBA, nên bài này chỉ viện dẫn tên các task/kỹ thuật được công bố rộng rãi. Các công cụ thực hành cụ thể ở mục 2 đến mục 5 (như 5 Whys, Power/Interest Grid, Decision Brief, Exit Criteria) là **thực hành phổ biến trong ngành**.

Điểm hay bị bỏ qua nhất là **Confirm Elicitation Results**. Nhiều BA dừng ngay sau khi ghi biên bản cuộc họp, rồi viết đặc tả luôn. Khi thông tin chưa được đối chiếu với quy định, log hệ thống và các bên liên quan khác, mâu thuẫn sẽ chỉ lộ ra khi dev đã code xong.

### 2. Chọn kỹ thuật elicitation: interview, workshop và các kỹ thuật bổ trợ

Không có một kỹ thuật nào giải quyết mọi tình huống. Trước khi đặt lịch họp, luôn nên đọc trước tài liệu sẵn có (**Document Analysis**: chính sách nội bộ, hợp đồng vendor, báo cáo khiếu nại CSKH, log lỗi, đặc tả hệ thống cũ) để khỏi hỏi những câu tài liệu đã trả lời.

![Elicitation technique selection flow](../../../assets/business-analysis-and-product-ownership-02-elicitation-selection.png)
<!-- alt: Decision flow to choose an elicitation technique. Start by defining goals and doing document analysis on policies, logs, and legacy specs. If input is needed from many dispersed users, run a survey. If there is cross-team conflict or a need for shared alignment, facilitate a workshop. If the topic is sensitive, executive-level, or requires deep SME probing, run a 1-on-1 interview. Otherwise, use observation to watch real workflows and hidden exceptions. All paths finish by confirming elicitation results. -->

So sánh năm kỹ thuật phổ biến:

| Kỹ thuật | Dùng tốt nhất khi | Rủi ro / Hạn chế |
|---|---|---|
| **Interview** (1-1 hoặc nhóm rất nhỏ) | Chủ đề nhạy cảm (gian lận, xung đột nội bộ, đánh giá quy trình cũ); cần đào sâu chuyên môn một SME (Subject Matter Expert); làm việc với lãnh đạo bận rộn | Chậm nếu phải hỏi nhiều người; dễ tạo ra góc nhìn phiến diện và các bản yêu cầu mâu thuẫn nhau giữa các phòng ban |
| **Workshop** (nhiều bên cùng lúc, có người điều phối) | Cần đồng thuận nhanh giữa nhiều nhóm; phát hiện và xử lý xung đột ngay tại chỗ; cùng vẽ luồng công việc đầu cuối (end-to-end) | Dễ bị người có chức vụ lớn hoặc giọng nói to lấn át (HiPPO); nhóm đông khó đi sâu chi tiết kỹ thuật; tốn thời gian nếu thiếu agenda và người giữ nhịp |
| **Observation** (quan sát thực tế) | Người dùng hoặc CSKH làm việc theo thói quen, khó nhớ hoặc bỏ sót ngoại lệ khi tự kể lại; cần thấy thao tác thật và workaround (cách làm tắt) | Người được quan sát có thể làm "chuẩn chỉnh" hơn bình thường (hiệu ứng bị theo dõi); khó quan sát các lỗi hiếm gặp trong một buổi ngắn |
| **Document Analysis** | Chuẩn bị trước khi phỏng vấn/workshop; kiểm tra ràng buộc pháp lý, chính sách, API cũ, lịch sử ticket khiếu nại | Tài liệu cũ có thể lỗi thời, không khớp với cách vận hành thật |
| **Survey / Questionnaire** | Cần tín hiệu định lượng từ số đông người dùng phân tán (ví dụ tỷ lệ người dùng gặp lỗi OTP chậm theo nhà mạng) | Khó đào sâu chữ "tại sao"; câu hỏi viết kém dẫn tới dữ liệu thiên lệch |

**Khi nào interview tốt hơn workshop (và ngược lại)?**

- Chọn **interview trước** khi: các bên chưa hiểu rõ vấn đề giống nhau, có yếu tố nhạy cảm/chính trị nội bộ (chẳng hạn CSKH ngại nói trước sếp rằng quy trình đối soát hiện tại đang phải chép tay sang Excel), hoặc bạn cần nắm chắc ràng buộc từ một cá nhân giữ chuyên môn sâu (Risk, Legal).
- Chọn **workshop** khi: bạn đã nắm bối cảnh cơ bản của từng bên và cần **đặt họ vào cùng một phòng để giải quyết mâu thuẫn hoặc chốt quy tắc chung** (ví dụ chốt luồng giao dịch treo giữa CSKH, Ops, Risk và Tech). Workshop biến các cuộc tranh luận qua email kéo dài thành một buổi ra quyết định có cấu trúc.

Trong thực tế, hai kỹ thuật thường đi cặp: **Document Analysis -> Interview ngắn để đào sâu -> Workshop để chốt đồng thuận -> Confirm Results bằng biên bản và review**.

### 3. Vì sao hỏi "anh/chị muốn gì?" thường ra solution chứ không ra need

Trong buổi làm việc, người dùng và stakeholder hiếm khi nói ở mức nhu cầu gốc (root need). Họ thường nhảy thẳng sang **solution** vì ba lý do thực tế:

1. **Tâm lý neo vào thứ quen thuộc:** Họ chỉ mô tả được giải pháp mà họ từng thấy ở app khác hoặc quy trình cũ ("cho tôi nút Quét QR giống app ngân hàng X", "thêm OTP SMS 6 số").
2. **Nhầm triệu chứng với nguyên nhân:** Thấy tỷ lệ rớt đơn cao ở bước OTP, stakeholder nói ngay "bỏ OTP đi", mà chưa kiểm tra xem khách bỏ vì phải nhớ mã hay vì SMS tới trễ 40 giây.
3. **Nói chuyện bằng ngôn ngữ tính năng cho nhanh:** Stakeholder nghĩ nếu mô tả sẵn màn hình hoặc nút bấm thì team làm sẽ "khỏi hiểu sai".

Hệ quả nếu BA ghi nguyên câu "muốn có giải pháp X" vào đặc tả: team mất cơ hội tìm phương án rẻ hơn hoặc ít rủi ro hơn, và vẫn có thể **làm đúng cái họ nói nhưng không giải quyết được vấn đề**.

**Cách hỏi để lột từ solution về need (thực hành phổ biến: Open-ended questions + 5 Whys / Laddering):**

- Tránh câu hỏi đóng hoặc dẫn dắt ("Anh/chị có muốn dùng sinh trắc học thay OTP không?"). Câu hỏi dẫn dắt làm người nghe gật đầu cho nhanh.
- Hỏi về **tình huống hiện tại, tần suất và hậu quả**: "Lần gần nhất việc này gặp trục trặc là khi nào? Anh/chị đã phải xử lý ra sao? Nếu không giải quyết thì điều tệ nhất xảy ra là gì?"
- Dùng chuỗi **hỏi tiếp "vì sao / để làm gì"** (không lặp lại chữ "tại sao?" như tra khảo):

| Câu hỏi dễ ra solution | Câu hỏi đào ra need |
|---|---|
| "Anh/chị muốn thêm tính năng gì ở màn hình chuyển tiền?" | "Khi chuyển tiền cho người đứng ngay trước mặt, bước nào hiện làm khách hàng chậm hoặc hay nhầm nhất?" |
| "Bên Risk muốn bắt buộc OTP 6 số cho tất cả giao dịch đúng không?" | "Rủi ro gian lận cụ thể nào khiến bên Risk cần bước xác thực này, và rủi ro đó khác nhau thế nào giữa giao dịch 50 nghìn và 10 triệu?" |
| "CSKH muốn xuất báo cáo Excel 20 cột phải không?" | "Khi khách gọi báo đã trừ tiền mà người nhận chưa thấy, anh/chị cần những thông tin nào trong 60 giây đầu để trả lời?" |

Lưu ý: sau khi đào ra need, **không vứt bỏ giải pháp của stakeholder một cách thô bạo**. Hãy ghi giải pháp họ nhắc tới vào cột "Ý tưởng tham khảo / ràng buộc cần kiểm tra" để họ thấy được lắng nghe, trong khi tách riêng dòng nhu cầu gốc (need).

### 4. Phân quyền quyết định khi stakeholder xung đột: Power/Interest, RACI và Scrum Guide 2020

Một tình huống kinh điển ở ví điện tử: **Risk muốn thêm OTP để giảm gian lận, Marketing muốn bớt bước để tăng tỷ lệ chuyển đổi**. Nếu BA chỉ làm người chuyển lời qua lại, xung đột sẽ kéo dài không hồi kết.

![Resolving stakeholder conflict on OTP vs friction](../../../assets/business-analysis-and-product-ownership-02-conflict-decision-flow.png)
<!-- alt: Conflict resolution flow starting with Risk adding OTP versus Marketing cutting steps. First separate root needs (verify identity versus reduce friction), then check hard constraints such as regulation and risk limits. Next map authority using the Power/Interest Grid and a RACI table with exactly one Accountable owner. Build a Decision Brief with options, data, risks, and trade-offs, consult all relevant teams, route the decision to the single Accountable owner (looping back if more data is needed), log the approved decision with backlog updates and audit trail, and finally measure pilot outcomes for drop-off and fraud loss. -->

Để biết **ai có quyền quyết định**, kết hợp ba công cụ:

#### a) Bản đồ Power/Interest Grid (Mendelow's Matrix)

Phân nhóm stakeholder theo hai trục: **Power** (quyền chặn, cấp ngân sách, đổi hướng dự án) và **Interest** (mức độ quan tâm, chịu tác động trực tiếp hằng ngày):

| Nhóm | Đặc điểm | Cách làm việc |
|---|---|---|
| **High Power, High Interest** (Manage Closely) | Người quyết định chính, sponsor, trưởng bộ phận trực tiếp chịu KPI (ví dụ: Head of Risk/Compliance ở quyết định gian lận, PO) | Tham gia sát, trao đổi hai chiều thường xuyên, duyệt các trade-off lớn |
| **High Power, Low Interest** (Keep Satisfied) | Lãnh đạo cấp cao ít xem chi tiết hằng ngày nhưng có quyền phủ quyết (ví dụ: Executive/Sponsor, Pháp chế cấp tập đoàn) | Cập nhật ngắn gọn theo mốc, báo sớm nếu chạm ngưỡng rủi ro hoặc ngân sách |
| **Low Power, High Interest** (Keep Informed) | Nhóm chịu tác động trực tiếp nhưng không tự ký chính sách (ví dụ: CSKH, Operations, người dùng cá nhân) | Hỏi thông tin thực tế, cập nhật rõ thay đổi trước go-live để tránh bất ngờ |
| **Low Power, Low Interest** (Monitor) | Nhóm ít bị ảnh hưởng | Thông báo định kỳ ở mức tối thiểu |

Lưu ý: **vị trí trên bản đồ thay đổi theo từng quyết định và từng giai đoạn dự án**. Với tính năng chuyển QR, Tech/Vendor có thể ở mức ảnh hưởng vừa ở giai đoạn hỏi nhu cầu, nhưng rất cao khi chạm giới hạn API lõi.

#### b) RACI matrix cho từng quyết định cụ thể

Xem lại ghi chú [RACI matrix](../../../10-knowledge/project-management/raci-matrix.md). Quy tắc sống còn khi giải quyết xung đột là **mỗi dòng quyết định có đúng một `A` (Accountable)**.

- Nếu ghi cả Risk và Marketing đều là `A` cho việc "chốt cơ chế OTP", không ai có quyền chốt cuối khi hai bên bất đồng.
- Với các quyết định về **chính sách rủi ro/pháp lý**, Risk/Compliance thường giữ vai trò `A` (hoặc đặt ra ràng buộc cứng không được vi phạm).
- Với các quyết định về **giá trị sản phẩm và thứ tự Product Backlog**, theo **Scrum Guide 2020**:
  - Product Owner là **một người, không phải một ủy ban** (one person, not a committee).
  - Bất kỳ ai muốn thay đổi Product Backlog đều phải thông qua việc đề xuất, cố gắng thuyết phục Product Owner (*trying to convince the Product Owner*).
  - Cả tổ chức phải tôn trọng quyết định của Product Owner; quyết định đó thể hiện minh bạch qua nội dung và thứ tự Product Backlog cũng như Increment được kiểm tra ở **Sprint Review**.

Tóm lại, trong xung đột Risk vs Marketing: **Risk không thể tự ý nhét story vào sprint, và Marketing cũng không thể tự ý gạch bỏ ràng buộc tuân thủ**. PO (`A` cho phạm vi sản phẩm và backlog) phải chọn phương án nằm **trong vùng hợp lệ** do ràng buộc pháp lý/Compliance và khẩu vị rủi ro của công ty (`A` là Risk/Compliance hoặc Sponsor nếu vượt ngưỡng rủi ro). Nếu PO muốn chấp nhận mức rủi ro cao hơn chính sách hiện hành, quyết định phải đưa lên cấp cao hơn có thẩm quyền (Sponsor/Ban điều hành) duyệt ngoại lệ bằng văn bản.

#### c) Đưa thông tin gì để hai bên thống nhất: Decision Brief

Tranh luận bằng cảm tính ("OTP phiền lắm", "bỏ ra mất tiền ráng chịu") không bao giờ xong. BA nên đưa một bản **Decision Brief** dài khoảng 1 trang gồm 6 mục:

| Mục | Nội dung bắt buộc | Bẫy hay gặp |
|---|---|---|
| 1. Bối cảnh và vấn đề | Nêu bằng số liệu thực tế (tỷ lệ rơi ở bước OTP, số vụ gian lận, số cuộc gọi CSKH) | Nói chung chung "nhiều khách than" |
| 2. Ràng buộc cứng | Quy định pháp lý, chính sách Compliance bắt buộc, giới hạn kỹ thuật vendor. Tách rõ **quy định bắt buộc** khỏi **thói quen nội bộ** | Gộp ý kiến cá nhân thành "luật bắt buộc" |
| 3. Nhu cầu gốc của mỗi bên | Viết trung lập: Risk cần xác thực đúng chủ tài khoản trong ngưỡng rủi ro cho phép; Marketing cần hoàn tất giao dịch nhanh, giảm bỏ ngang | Đặt tên thiên vị ("phương án của phe bảo thủ") |
| 4. Các phương án (thường 2-3) | Đừng chỉ đưa A vs B cực đoan. Luôn thêm phương án trung gian khả thi (ví dụ xác thực theo mức rủi ro - risk-based step-up) | Chỉ đưa phương án "chọn cả OTP" hoặc "bỏ hết OTP" |
| 5. Đánh đổi và rủi ro | So sánh từng phương án theo cùng tiêu chí: tuân thủ, rủi ro gian lận (tiền/uy tín), trải nghiệm (drop-off), chi phí vận hành (phí SMS), thời gian làm | Chỉ ghi ưu điểm cho phương án mình thích |
| 6. Đề xuất + chỉ số đo + người duyệt | Nêu rõ **đâu là số đo thật, đâu là giả định cần pilot**, metric theo dõi sau ra mắt, và ai là `A` ký chốt trước ngày nào | Kết thúc bằng "để các sếp tự bàn" mà không có đề xuất hoặc hạn chốt |

### 5. Dựa vào đâu để biết elicitation đã đủ và có thể bắt đầu viết đặc tả?

Elicitation không bao giờ "đủ 100%" ngay từ đầu vì luôn có thay đổi khi sản phẩm chạy thật. Câu hỏi đúng là: **đã đủ an toàn để chuyển sang viết đặc tả chi tiết (specification) mà không phải làm lại phần lõi hay chưa?**

Trong thực tế, BA và PO thường dùng một bộ tiêu chí sẵn sàng (**Elicitation Readiness / Exit Criteria**):

| Tiêu chí | Câu hỏi tự kiểm tra | Dấu hiệu CHƯA đủ (cần quay lại hỏi) |
|---|---|---|
| 1. Đủ stakeholder | Đã nói chuyện với cả nhóm dùng trực tiếp, nhóm vận hành/CSKH, nhóm kiểm soát (Risk/Compliance) và Tech/Vendor chưa? | Chỉ mới họp với Marketing và PO; chưa hỏi CSKH, Ops hay Risk |
| 2. Rõ mục tiêu và ranh giới | Business goal và phạm vi (in-scope / out-of-scope) đã chốt chưa? | Mọi người còn cãi nhau "bản đầu có hỗ trợ QR ngân hàng ngoài không?" |
| 3. Đã bóc tách need khỏi solution | Các yêu cầu chính có gắn với nhu cầu gốc và không giấu giải pháp vô căn cứ không? | Ghi chú đầy câu "thêm nút X, bảng Y" mà không rõ vì sao cần |
| 4. Không còn mâu thuẫn chưa xử lý | Các yêu cầu trái nhau giữa các bên đã được quyết hoặc có người chịu trách nhiệm giải quyết với hạn rõ chưa? | Một dòng ghi "miễn phí", dòng khác ghi "thu phí 1.000đ" |
| 5. Đủ luồng ngoại lệ, NFR và transition | Đã chạm tới timeout, lỗi, hạn mức, hiệu năng, bảo mật, audit log, đối soát, migration, đào tạo chưa? | Chỉ có happy path và toàn chữ mơ hồ ("nhanh", "ổn định") |
| 6. Đã xác nhận (Confirm Results) | Thông tin quan trọng đã được đối chiếu với tài liệu/chính sách và xác nhận lại bằng văn bản với đúng `A` chưa? | "Nghe anh A nói bên vendor hỗ trợ rồi", chưa có spec API hay email xác nhận |
| 7. Các ẩn số còn lại đã cô lập | Các câu hỏi mở (open questions / TBDs) còn lại có gắn tên người trả lời, hạn chốt và **không chặn** phần thiết kế lõi không? | Quá nhiều "TBD" ngay ở quy tắc tính phí, hạn mức hoặc trạng thái giao dịch |

Ghi nhớ thực tế: **không cần đợi hết sạch mọi câu hỏi nhỏ mới viết đặc tả**, nhưng không được viết đặc tả khi còn câu hỏi mở ở **ràng buộc cứng, quyền quyết định, quy tắc tiền bạc/trạng thái giao dịch hoặc mâu thuẫn trực tiếp chưa giải quyết**.

## Ví dụ

### Ví dụ 1: Chọn kỹ thuật cho hai bài toán khác nhau ở VZ Wallet

- **Tình huống A:** Gần đây khách hàng hay gọi CSKH báo "bị trừ tiền mà bạn không nhận được". BA cần hiểu CSKH đang xử lý thực tế ra sao trước khi đề xuất tính năng QR.
  - **Sai:** Mở workshop 12 người gồm Marketing, Dev, CSKH, Sponsor để "hỏi CSKH muốn màn hình gì". Nhân viên trực tổng đài sẽ ngại kể những bước làm tắt, và cả phòng nhanh chóng nhảy sang vẽ nút bấm.
  - **Đúng:** Làm **Document Analysis** (đọc 30 ticket khiếu nại gần nhất để gom mẫu lỗi) -> **Observation** 2 giờ ngồi cạnh 2 nhân viên CSKH xem họ tra soát thật trên hệ thống -> **Interview** ngắn với trưởng ca để xác nhận các trường hợp hiếm (giao dịch treo qua đêm).
- **Tình huống B:** Sau khi có dữ liệu từ Tình huống A, CSKH muốn được phép "hoàn tiền ngay", Risk sợ hoàn tiền sai gây thất thoát, Ops cần quy trình đối soát cuối ngày khớp sổ.
  - **Đúng:** Tổ chức **Workshop 60 phút** có mặt đủ CSKH, Risk, Ops, Tech và PO. Vì cả ba bên đều đã được phỏng vấn trước đó và có số liệu nền, workshop tập trung thẳng vào chốt ngưỡng hoàn tiền tự động, bước duyệt và ngoại lệ.

### Ví dụ 2: Biến yêu cầu "giải pháp" thành cuộc trao đổi đúng bản chất

Câu stakeholder (Marketing) gửi qua chat: *"Em bỏ bước OTP ở luồng chuyển tiền P2P và QR mới đi, khách phàn nàn nhiều quá."*

- **Phản ứng kém (bẫy thường gặp):**
  - Cách 1: Ghi thẳng vào backlog: "Bỏ bước OTP khi chuyển tiền". Kết quả: Risk chặn lại sát ngày release, phải sửa lại toàn bộ luồng.
  - Cách 2: Hỏi câu đóng: "Vậy bên anh có đồng ý đổi sang sinh trắc học không?" khi chưa hiểu vì sao khách rơi.
- **Phản ứng tốt:**
  1. Kiểm tra dữ liệu trước: trong 36.000 giao dịch bỏ ngang ở bước OTP, bao nhiêu % do SMS tới chậm/không tới, bao nhiêu % do khách không muốn nhập mã?
  2. Hỏi mở với Marketing: *"Những trường hợp khách bỏ ngang rơi vào giao dịch mức tiền nào và trên thiết bị nào? Mục tiêu giảm bỏ ngang ở đây là bao nhiêu phần trăm?"*
  3. Hỏi mở với Risk: *"Rủi ro gian lận chính cần chặn bằng OTP là chiếm tài khoản, nhầm người nhận hay giao dịch giá trị lớn? Chính sách bắt buộc mức xác thực nào cho từng khung hạn mức?"*
  4. Từ đó lập Decision Brief so sánh: giữ SMS OTP mọi nơi / bỏ OTP hoàn toàn / xác thực theo mức rủi ro (step-up auth) kèm giả định cần pilot.

### Ví dụ 3: Bẫy "2 chữ A" khi xử lý xung đột

Một PM vẽ vội bảng trách nhiệm cho tính năng chuyển QR:

| Quyết định | PO | Risk | Marketing | BA |
|---|---|---|---|---|
| Chốt cơ chế xác thực (OTP / sinh trắc học) theo hạn mức | A | A | C | R |

Bẫy: có **hai chữ `A`**. Khi Risk yêu cầu OTP mọi giao dịch còn Marketing yêu cầu miễn OTP dưới 1 triệu, cuộc họp bế tắc vì cả hai bên đều cho mình có quyền chốt cuối.

Cách sửa: tách dòng quyết định đúng bản chất thẩm quyền:
- Dòng 1: *Xác định ngưỡng rủi ro và quy định xác thực bắt buộc tối thiểu* -> Risk/Compliance là `A`, PO là `C`, Marketing là `I`, BA là `R` (ghi nhận và trích dẫn chính sách).
- Dòng 2: *Chọn phương án sản phẩm và thứ tự triển khai trong vùng tuân thủ đó (ví dụ SMS OTP vs OTP trong app vs sinh trắc học)* -> **PO là `A`** (theo Scrum Guide 2020), Risk và Marketing và Tech là `C`, BA là `R` (soạn Decision Brief).

Nếu Marketing muốn nới cả ngưỡng ở Dòng 1 (vượt chính sách Risk), vấn đề được đưa lên **Sponsor / Ban điều hành** làm `A` cho ngoại lệ khẩu vị rủi ro, kèm ghi nhận chấp nhận rủi ro bằng văn bản.

## Lab

Lab dạng văn bản (text lab) gồm 6 bài thực hành gắn với case **VZ Wallet**. Hãy tự làm hết từng bài trước khi mở lời giải:

- Đề bài: [lab/exercise.md](lab/exercise.md)
- Lời giải: [lab/solution.md](lab/solution.md) (chỉ mở sau khi tự làm)
- Quiz: `python scripts/quiz.py 40-courses/business-analysis-and-product-ownership/02-elicitation-stakeholders/quiz.yml`

## Tóm tắt

- Theo mô tả công khai của *IIBA BABOK Guide*, vùng kiến thức **Elicitation and Collaboration** gồm 5 task: Prepare, Conduct, Confirm Elicitation Results, Communicate, và Manage Stakeholder Collaboration. Bước *Confirm* là bước hay bị bỏ sót nhất.
- Chọn kỹ thuật theo bối cảnh: đọc tài liệu trước (Document Analysis); dùng **interview** khi nhạy cảm hoặc cần đào sâu SME/lãnh đạo; dùng **workshop** khi cần đồng thuận và gỡ xung đột nhiều bên; dùng **observation** khi thao tác thật khác lời kể; dùng **survey** khi cần tín hiệu định lượng diện rộng.
- Hỏi "anh/chị muốn gì" dễ ra solution vì stakeholder neo vào công cụ quen thuộc và hay nhầm triệu chứng với nguyên nhân. Dùng câu hỏi mở về tình huống, tần suất, hậu quả và 5 Whys để lột về need.
- Khi xung đột (Risk vs Marketing), dùng **Power/Interest Grid** và **RACI** (đúng **một `A`** mỗi dòng). Kết hợp Scrum Guide 2020: PO là một người duy nhất chịu trách nhiệm cho Product Backlog; ràng buộc pháp lý/Compliance cần tách dòng thẩm quyền riêng.
- Đưa **Decision Brief** đủ 6 phần (dữ liệu nền, ràng buộc cứng, nhu cầu gốc, phương án trung gian, đánh đổi/rủi ro, đề xuất + metric + người duyệt) để hai bên thống nhất dựa trên dữ liệu thay vì cảm tính.
- Chỉ bắt đầu viết đặc tả chi tiết khi đã đạt các tiêu chí sẵn sàng: đủ stakeholder, rõ phạm vi và người quyết, hết mâu thuẫn lõi, có NFR/transition/ngoại lệ cơ bản, và đã xác nhận thông tin quan trọng.

## Tự đúc kết vào hub note

Mở [hub note](../../../10-knowledge/project-management/business-analysis-and-product-ownership.md), phần chủ đề `### 2. Elicitation và stakeholder`, và trả lời ba câu hỏi hướng dẫn bằng lời của bạn (không chép lại bài học):

- Lấy một lần bạn họp hoặc phỏng vấn lấy yêu cầu trong công việc hoặc đồ án: kỹ thuật bạn dùng lúc đó có hợp không, và có câu "solution" nào bạn đã ghi thẳng thay vì hỏi ra "need"?
- Trong dự án bạn biết, khi hai phòng ban kéo về hai hướng ngược nhau, ai thật sự giữ chữ `A`, và thông tin nào còn thiếu khiến hai bên tranh luận mãi?
- Nếu ngày mai bạn dừng elicitation để viết đặc tả, ba mục kiểm tra nào trong checklist bạn thấy hay bị bỏ quên nhất ở môi trường của bạn?
