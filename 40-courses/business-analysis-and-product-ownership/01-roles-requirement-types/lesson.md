---
title: "Vai trò BA, PO, PM và các loại requirement"
type: lesson
domain: project-management
tags: [business-analysis, product-owner, scrum, requirements, requirement-types, non-functional-requirement, transition-requirement]
status: growing
confidence: high
lang: vi
created: 2026-12-07
updated: 2026-12-07
sources:
  - "The Scrum Guide 2020, mục Scrum Team, Product Owner, Product Backlog: https://scrumguides.org/scrum-guide.html"
  - "IIBA, Requirements Infograph (2021), dựa trên BABOK Guide v3 mục 2.5 Requirements and Designs: https://www.iiba.org/contentassets/38e412c7b77d456297d953de5bf5ca61/requirement-types-infograph.pdf"
related:
  - ../../../10-knowledge/project-management/business-analysis-and-product-ownership.md
  - ../../../10-knowledge/project-management/raci-matrix.md
  - ../../../50-resources/the-scrum-guide-2020.md
  - ../../../50-resources/iiba-requirement-types-infographic.md
  - ../../../50-resources/iiba-babok-guide.md
---

## Mục tiêu bài học

Sau bài này, bạn có thể:

- Nói đúng Scrum Guide 2020 giao cho Product Owner những gì, và phân biệt phần đó với phần việc BA và PM thường làm trong thực tế.
- Chỉ ra phần việc nào bị rơi khi team có PO nhưng không ai làm phân tích yêu cầu.
- Phân loại một yêu cầu thành business, stakeholder, solution (functional / non-functional) hoặc transition requirement, và phát hiện yêu cầu đang "giấu" một giải pháp.
- Quyết định khi nào dự án cần BRD/SRS đầy đủ, khi nào chỉ cần Product Backlog, và khi nào cần cả hai.

Case xuyên suốt khóa học: **VZ Wallet**, một ví điện tử giả lập. VZ Wallet đang có tính năng chuyển tiền P2P (người dùng chuyển cho nhau) chạy trên hệ thống cũ, và sắp làm lại tính năng này trên hệ thống mới.

## Lý thuyết

### 1. Scrum Guide 2020 nói gì về Product Owner

Scrum Guide 2020 chỉ có ba accountability trong Scrum Team: **Developers**, **Product Owner** và **Scrum Master**. Scrum Team không có sub-team hay cấp bậc bên trong. Guide **không có** vai trò Business Analyst, Tester hay Project Manager.

Về Product Owner, Guide nói:

| Điểm | Nội dung theo Scrum Guide 2020 |
|---|---|
| Accountable cho gì | Tối đa hóa giá trị của sản phẩm do Scrum Team làm ra |
| Product Backlog management | Xây dựng và truyền đạt rõ Product Goal; tạo và truyền đạt rõ các Product Backlog item; sắp thứ tự (ordering) các item; bảo đảm Product Backlog minh bạch, ai cũng thấy và hiểu |
| Ủy quyền | PO có thể tự làm các việc trên hoặc giao cho người khác, nhưng **PO vẫn là người chịu trách nhiệm cuối (accountable)** |
| Số người | PO là một người, không phải một ủy ban (committee) |
| Product Backlog | Danh sách có thứ tự, luôn thay đổi (emergent), là nguồn công việc duy nhất của Scrum Team |

Hệ quả thực tế: khi một BA viết Product Backlog item, BA đang làm phần việc PO **ủy quyền**. PO có thể giao cả việc sắp thứ tự backlog cho người khác làm, nhưng vẫn là người chịu trách nhiệm cuối (accountable) cho việc đó và cho giá trị sản phẩm.

Vậy BA nằm ở đâu trong Scrum? Guide không nói tên BA, nên tùy cách team áp dụng. Nếu BA làm việc để tạo ra Increment trong sprint (phân tích, đặc tả, kiểm thử cùng team), BA được tính là một trong các Developers, vì Scrum Team không có sub-team. Nếu BA chủ yếu hỗ trợ việc quản lý Product Backlog, BA đang làm phần việc PO ủy quyền.

### 2. BA, PO, PM trong thực tế

Phần dưới đây là cách chia việc **phổ biến trong ngành**, không phải nội dung của Scrum Guide. Mỗi công ty chia một khác.

| Vai trò | Câu hỏi chính | Việc thường làm |
|---|---|---|
| Product Owner | Làm gì tiếp theo để sản phẩm có giá trị nhất? | Product Goal, sắp thứ tự backlog, chọn đánh đổi (trade-off) scope, đại diện stakeholder ở Sprint Review |
| Business Analyst | Yêu cầu này có đúng, đủ, rõ và kiểm được không? | Elicitation, phân tích luồng và ngoại lệ, đặc tả, acceptance criteria, traceability, transition requirement, trả lời câu hỏi nghiệp vụ của dev và tester |
| Project Manager | Có giao được đúng phạm vi, thời gian, chi phí, rủi ro đã cam kết không? | Kế hoạch, ngân sách, hợp đồng, rủi ro, báo cáo, phối hợp nhiều team và đối tác |

**Điều gì vỡ khi có PO nhưng không ai làm phân tích:**

- **Thiếu ngoại lệ và trạng thái lỗi.** Story chỉ có happy path. Ví dụ chuyển tiền bị timeout không có ai mô tả, nên mỗi dev xử lý một kiểu.
- **Thiếu non-functional và transition requirement.** Hai loại này không xuất hiện tự nhiên khi hỏi người dùng muốn gì (xem mục 3).
- **PO thành nút cổ chai.** Dev phải chờ PO trả lời từng câu hỏi nghiệp vụ, hoặc tự đoán.
- **Mất truy vết.** Khi có change request, không ai trả lời được ngay story nào, màn hình nào, test case nào bị ảnh hưởng.

Một người có thể giữ nhiều vai, ví dụ PO kiêm BA trong team nhỏ. Điều quan trọng là mọi phần việc ở trên đều **có người nhận**. Bảng [RACI matrix](../../../10-knowledge/project-management/raci-matrix.md) là cách ghi rõ ai làm (R) và ai chịu trách nhiệm cuối (A).

### 3. Bốn loại requirement theo IIBA

Tài liệu Requirements Infograph do IIBA xuất bản (một thành viên cộng đồng đóng góp, dựa trên BABOK Guide v3 mục 2.5 Requirements and Designs) chia requirement thành bốn loại. Mỗi loại gắn với một từ khóa:

| Loại | Từ khóa | Mô tả (diễn đạt lại từ IIBA) | Thường do ai viết |
|---|---|---|---|
| Business requirement | WHY | Mục tiêu, kết quả giải thích vì sao có thay đổi này. Viết ở mức chiến lược, ít về số lượng, không chứa yếu tố giải pháp | Thường **không** phải BA. IIBA không nói cụ thể ai; thực tế hay là lãnh đạo hoặc nhà tài trợ (sponsor) |
| Stakeholder requirement | WHAT | Nhu cầu của một nhóm stakeholder cần được đáp ứng để đạt business requirement. Là cầu nối giữa business và solution. Có thể mâu thuẫn nhau, BA phải tìm điểm thỏa hiệp. Không chứa yếu tố giải pháp | Thường do BA viết, hay viết dạng giống user story |
| Solution requirement | HOW | Năng lực (capability) và chất lượng (quality) của giải pháp đáp ứng stakeholder requirement, đủ chi tiết để xây dựng. Chia hai nhóm: **functional** (hành vi và thông tin giải pháp quản lý) và **non-functional** (điều kiện giải pháp phải giữ được hiệu quả, hoặc chất lượng giải pháp phải có) | Solution / system / functional analyst, hoặc BA đảm nhận vai đó |
| Transition requirement | CHANGE | Năng lực và điều kiện cần để chuyển từ trạng thái hiện tại sang trạng thái tương lai, và **không còn cần khi thay đổi hoàn tất**. Ví dụ: chuyển đổi dữ liệu, đào tạo, duy trì hoạt động liên tục (business continuity) | BA và/hoặc solution analyst |

![Four requirement types and how they derive](../../../assets/business-analysis-and-product-ownership-01-requirement-types.png)
<!-- alt: Four requirement types and how they derive, in the usual reading: business to stakeholder to solution. Business requirements state why a change happens. Stakeholder requirements state what stakeholders need to reach that goal. Solution requirements state how the solution meets those needs and split into functional and non-functional requirements. Transition requirements cover the temporary work to move from the current state to the future state, such as data migration and staff training, and are no longer needed after the change. -->

Ba điểm dễ nhầm:

- **Business và stakeholder requirement không được chứa giải pháp.** "Tôi muốn nút Quét QR ở màn hình chính" là một giải pháp đội lốt nhu cầu. Nhu cầu thật có thể là "bắt đầu chuyển tiền nhanh khi đứng trước người nhận". Nếu chốt giải pháp quá sớm, team mất cơ hội tìm cách tốt hơn.
- **Đào tạo có thể thuộc hai loại.** IIBA phân biệt: đào tạo người mới **sau khi** giải pháp đã chạy thường mô tả bằng solution requirement. Đào tạo nhân viên hiện tại để **chuyển** từ cách làm cũ sang cách làm mới là transition requirement.
- **Các loại liên kết với nhau.** IIBA ghi các loại requirement có quan hệ suy ra (derive) với nhau, và requirement có thể phụ thuộc nhau (vì cần thiết hoặc vì công sức). Cách đọc phổ biến là stakeholder requirement suy ra từ business requirement, solution requirement suy ra từ stakeholder requirement. Truy vết (traceability) giữa chúng giúp phân tích ảnh hưởng khi có thay đổi, và giúp ưu tiên.

**Loại hay bị sót nhất là transition và non-functional requirement.** Khi phỏng vấn người dùng, họ nói về việc họ muốn làm (stakeholder, functional). Họ hiếm khi nói "phải trả kết quả trong 3 giây" hay "phải chuyển số dư từ hệ thống cũ sang". Hậu quả thường thấy:

| Bị sót | Hậu quả |
|---|---|
| Non-functional (hiệu năng, bảo mật, khả dụng) | Tính năng chạy đúng ở môi trường test nhưng chậm hoặc sập ở giờ cao điểm. Sửa sau go-live tốn hơn nhiều |
| Transition (migration, đào tạo, chạy song song) | Ngày go-live số dư không khớp, CSKH không biết xử lý khiếu nại theo quy trình mới, phải lùi lịch |

### 4. BRD/SRS hay chỉ Product Backlog

Scrum Guide nói Product Backlog là nguồn công việc duy nhất của Scrum Team. Guide không cấm tài liệu khác, và cũng không quy định phải có BRD hay SRS. Chọn mức tài liệu là **quyết định theo bối cảnh**. Bảng dưới là các dấu hiệu thường dùng trong thực tế:

| Dấu hiệu | Nghiêng về BRD/SRS đầy đủ | Nghiêng về chỉ Product Backlog |
|---|---|---|
| Hợp đồng | Giá cố định, nghiệm thu theo tài liệu, có vendor bên ngoài | Team nội bộ, scope linh hoạt |
| Quy định, kiểm toán | Phải lưu bằng chứng yêu cầu đã được duyệt | Không có yêu cầu lưu vết chính thức |
| Tích hợp | Nhiều hệ thống, nhiều đối tác, mỗi bên cần đặc tả để làm song song | Ít tích hợp, một team làm trọn |
| Độ chắc chắn | Nghiệp vụ đã rõ, ít thay đổi | Đang thử giả thuyết, chưa biết người dùng có cần không |
| Người đọc | Nhiều bên ở xa nhau, cần ký duyệt | Team ngồi cạnh nhau, hỏi đáp trực tiếp hằng ngày |

Thực tế hay gặp nhất là **kết hợp**: Product Backlog vẫn là nơi sắp thứ tự công việc, còn các item lớn trỏ tới phần đặc tả chi tiết (luồng, quy tắc nghiệp vụ, đặc tả API). Viết BRD/SRS đầy đủ cho một tính năng đang thử nghiệm tốn công vì tài liệu sẽ lỗi thời trước khi dùng tới. Ngược lại, chỉ dùng story ngắn cho một dự án vendor giá cố định thì khi tranh chấp nghiệm thu sẽ không có căn cứ.

## Ví dụ

### Ví dụ 1: Bốn loại requirement cho tính năng chuyển tiền P2P của VZ Wallet

| Loại | Requirement |
|---|---|
| Business | Tăng tỷ lệ người dùng hoạt động hằng tháng có ít nhất một giao dịch chuyển tiền thêm 30% trong 12 tháng |
| Stakeholder (người dùng) | Là người dùng, tôi muốn chuyển tiền cho bạn bè mà không cần biết số tài khoản của họ |
| Stakeholder (CSKH) | Nhân viên CSKH cần tra được trạng thái một giao dịch trong vòng 1 phút khi khách gọi khiếu nại |
| Solution, functional | Hệ thống tra cứu số điện thoại người nhận và hiển thị tên đã che một phần trước khi người gửi xác nhận |
| Solution, functional | Hệ thống chặn giao dịch khi tổng tiền chuyển trong ngày vượt hạn mức của hạng tài khoản |
| Solution, non-functional | 95% giao dịch chuyển tiền trả kết quả trong vòng 3 giây ở giờ cao điểm |
| Transition | Chuyển số dư ví từ hệ thống cũ sang hệ thống mới trước ngày ra mắt, đối chiếu tổng số dư khớp 100% |
| Transition | Đào tạo nhân viên CSKH hiện tại về quy trình xử lý giao dịch treo theo cách mới trước go-live |

Để ý: không có dòng nào ở business hay stakeholder nhắc tới nút bấm, màn hình hay công nghệ. Việc dùng số điện thoại để tìm người nhận là một lựa chọn giải pháp, nên nó nằm ở dòng functional.

### Ví dụ 2: Cùng một backlog item, hai cách chia việc

Item: "Chuyển tiền bằng số điện thoại".

- **Có PO, không ai làm phân tích:** PO viết một câu user story, sắp thứ tự rồi đưa vào sprint. Dev hỏi: số điện thoại chưa đăng ký ví thì sao? Timeout thì trừ tiền chưa? Hạn mức tính theo ngày lịch hay 24 giờ? PO đang họp với stakeholder nên dev tự quyết. Tester viết test theo cách hiểu riêng.
- **PO và BA chia việc:** PO giữ thứ tự và quyết định scope (bản đầu chưa hỗ trợ người nhận chưa có ví). BA làm rõ luồng ngoại lệ, viết acceptance criteria, ghi non-functional requirement về thời gian phản hồi, và mở transition requirement về đào tạo CSKH. PO vẫn là người chịu trách nhiệm cuối cho item.

## Lab

Lab dạng văn bản: đọc bối cảnh, tự làm từng bài rồi mới mở lời giải.

- Đề bài: [lab/exercise.md](lab/exercise.md)
- Lời giải: [lab/solution.md](lab/solution.md) (chỉ mở sau khi tự làm)
- Quiz: `python scripts/quiz.py 40-courses/business-analysis-and-product-ownership/01-roles-requirement-types/quiz.yml`

## Tóm tắt

- Scrum Guide 2020 chỉ có Developers, Product Owner, Scrum Master. PO chịu trách nhiệm cuối về giá trị sản phẩm và Product Backlog management, có thể giao việc nhưng không giao trách nhiệm.
- BA và PM là vai trò ngoài Scrum Guide. Cách chia phổ biến: PO quyết định làm gì trước, BA bảo đảm yêu cầu đúng, đủ, rõ, PM lo cam kết về phạm vi, thời gian, chi phí, rủi ro.
- Theo IIBA, requirement có bốn loại: business (WHY), stakeholder (WHAT), solution (HOW, gồm functional và non-functional), transition (CHANGE, tạm thời).
- Business và stakeholder requirement không chứa giải pháp. Transition và non-functional requirement là hai loại hay bị sót nhất.
- BRD/SRS hay chỉ backlog là quyết định theo hợp đồng, quy định, mức tích hợp và độ chắc chắn. Thực tế thường kết hợp cả hai.

## Tự đúc kết vào hub note

Mở [hub note](../../../10-knowledge/project-management/business-analysis-and-product-ownership.md), phần chủ đề 1, và trả lời bằng lời của bạn (không chép lại bài này):

- Trong team của bạn hoặc một team bạn biết, ai đang giữ phần việc phân tích? Nếu không ai giữ, chuyện gì đã xảy ra?
- Lấy một tính năng bạn từng làm, viết mỗi loại requirement một câu. Loại nào bạn thấy khó viết nhất?
- Nêu một dự án nên có BRD/SRS và một dự án chỉ cần backlog, kèm lý do.
