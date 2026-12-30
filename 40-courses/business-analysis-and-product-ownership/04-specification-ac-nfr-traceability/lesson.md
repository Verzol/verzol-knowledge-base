---
title: "Đặc tả: user story, acceptance criteria, NFR và traceability"
type: lesson
domain: project-management
tags: [business-analysis, user-story, invest, acceptance-criteria, gherkin, non-functional-requirement, definition-of-done, traceability, change-request, fintech]
status: growing
confidence: high
lang: vi
created: 2026-12-30
updated: 2026-12-30
sources:
  - "Bill Wake, INVEST in Good Stories, and SMART Tasks (2003): https://xp123.com/articles/invest-in-good-stories-and-smart-tasks/"
  - "The Cucumber Open Source Project, Gherkin Reference: https://cucumber.io/docs/gherkin/reference/"
  - "Mountain Goat Software (Mike Cohn), User Stories: https://www.mountaingoatsoftware.com/agile/user-stories"
  - "The Scrum Guide 2020 (Increment, Definition of Done): https://scrumguides.org/scrum-guide.html"
related:
  - ../../../10-knowledge/project-management/business-analysis-and-product-ownership.md
  - ../01-roles-requirement-types/lesson.md
  - ../../../50-resources/invest-in-good-stories-and-smart-tasks.md
  - ../../../50-resources/cucumber-gherkin-reference.md
  - ../../../50-resources/mountain-goat-software-user-stories.md
---
## Mục tiêu bài học

Sau bài này, bạn có thể:

- Đánh giá một user story theo mô hình 3 Cs (Card, Conversation, Confirmation) và bộ tiêu chí INVEST của Bill Wake, rồi sửa các story bị viết thành task kỹ thuật hoặc quá lớn.
- Viết acceptance criteria (AC) kiểm thử được bằng cú pháp Gherkin (`Given`/`When`/`Then`, `Rule`, `Scenario Outline`), đồng thời nói rõ Gherkin giải quyết được gì và **không** giải quyết được gì.
- Giải thích chuyện gì xảy ra ở Sprint Review và UAT khi story đạt INVEST nhưng AC mơ hồ.
- Chọn đúng chỗ đặt non-functional requirement (NFR): Story AC, Definition of Done (DoD) hay tài liệu NFR riêng có liên kết, và chỉ ra cách nào dễ làm rơi NFR nhất.
- Dựng một Requirements Traceability Matrix (RTM) thu nhỏ và dùng nó để phân tích ảnh hưởng khi có change request đến muộn.

Bài này tiếp tục case **VZ Wallet** từ [Bài 01: Vai trò BA, PO, PM và các loại requirement](../01-roles-requirement-types/lesson.md): tính năng chuyển tiền P2P bằng số điện thoại, hạn mức ngày, OTP, audit log và SLA thời gian phản hồi.

## Lý thuyết

### 1. User story: 3 Cs và INVEST

Theo tài liệu User Stories của Mountain Goat Software (Mike Cohn), một user story thường được viết ngắn theo góc nhìn người dùng: "Là [vai trò], tôi muốn [mục tiêu], để [lý do/giá trị]". Câu chữ đó chỉ là phần **mở đầu**, không phải bản đặc tả đầy đủ.

Ron Jeffries (được Mike Cohn phổ biến rộng rãi) mô tả vòng đời của một user story bằng **3 Cs**:

| Thành phần | Ý nghĩa | Hay hiểu sai thành |
|---|---|---|
| Card | Thẻ giấy hoặc ticket ngắn trên backlog để ghi nhớ yêu cầu | Bản hợp đồng đặc tả cứng, không được sửa |
| Conversation | Cuộc trao đổi giữa PO, BA, developer, tester và stakeholder để làm rõ quy tắc, ngoại lệ | Bỏ qua vì nghĩ ticket đã ghi đủ |
| Confirmation | Tiêu chí xác nhận (acceptance criteria, Mike Cohn gọi là "conditions of satisfaction") để kiểm xem story đã làm đúng chưa | Kiểm qua loa bằng mắt ở cuối sprint |

Để kiểm tra một user story trước khi đưa vào sprint, Bill Wake (2003) đề xuất bộ tiêu chí **INVEST**. Cũng trong bài viết đó (viết trong bối cảnh iteration của XP, tương đương sprint trong Scrum), Bill Wake tách riêng **SMART** (Specific, Measurable, Achievable, Relevant, Time-boxed) cho các **task chi tiết** khi chia nhỏ story, không phải cho user story.

| Chữ | Tiêu chí | Ý nghĩa thực tế | Dấu hiệu vi phạm hay gặp |
|---|---|---|---|
| I | Independent | Hạn chế chồng chéo, có thể sắp thứ tự và làm gần như độc lập. Nếu phụ thuộc chặt, cân nhắc gộp lại hoặc cắt lại | "Story B chỉ test được sau khi xong Story A và C" |
| N | Negotiable | Không phải hợp đồng chi tiết cố định; còn chỗ để team trao đổi cách làm tốt hơn | Khóa cứng chi tiết nút, màu, tên bảng DB từ đầu |
| V | Valuable | Mang lại giá trị rõ ràng cho người dùng hoặc stakeholder | "Tạo bảng transactions trong PostgreSQL" (chỉ là task kỹ thuật) |
| E | Estimable | Team hiểu đủ rõ để ước lượng độ lớn | "Tích hợp chống gian lận AI" nhưng chưa biết đầu vào, tiêu chí chặn |
| S | Small | Đủ nhỏ để lập kế hoạch và hoàn thành trong một sprint | "Làm toàn bộ module chuyển tiền, nạp tiền và hoàn tiền" |
| T | Testable | Có thể viết kiểm thử để xác nhận đạt hay chưa | "Giao diện hiện đại, dễ dùng" |

Lưu ý: một story có thể viết đúng cấu trúc "Là... tôi muốn... để..." nhưng vẫn sai INVEST, ví dụ "Là developer, tôi muốn tạo API lưu lịch sử". Viết đúng mẫu câu không tự động biến task kỹ thuật thành giá trị cho người dùng.

### 2. Acceptance criteria mơ hồ và vai trò của Gherkin

**Chuyện gì xảy ra khi story đạt INVEST nhưng AC mơ hồ?**

Giả sử VZ Wallet có story đạt đủ INVEST: "Là người dùng, tôi muốn chuyển tiền qua số điện thoại để không phải nhớ số tài khoản". Nhưng AC chỉ ghi một dòng: *"Chuyển tiền nhanh, báo lỗi rõ ràng"*.

| Giai đoạn | Hậu quả thực tế |
|---|---|
| Trong sprint | Dev tự đặt ngưỡng "nhanh" (3 giây hay 10 giây) và tự bịa câu báo lỗi. Tester không biết kiểm tra trường hợp biên nào (số dư đúng bằng số tiền chuyển, vượt hạn mức đúng 1 đồng, timeout) |
| Sprint Review | Stakeholder xem demo và hỏi: "Sao số điện thoại chưa đăng ký ví lại báo 'Lỗi hệ thống'?" hoặc "Sao không hiển thị tên người nhận đã che?" PO bất ngờ vì tưởng team đã hiểu |
| UAT (User Acceptance Testing) | Bộ phận Risk và CSKH từ chối nghiệm thu vì thiếu xử lý giao dịch treo, thiếu quy tắc hạn mức, thiếu log tra soát. Story tưởng đã xong phải mở lại làm tiếp (rework) và kéo dài lịch release |

Đây là lý do phần **Confirmation** quyết định story có thật sự hoàn tất hay không.

**Cú pháp Gherkin (tài liệu chính thức Cucumber)**

Gherkin là ngôn ngữ dạng văn bản dùng để viết ví dụ hành vi có thể đọc chung giữa nghiệp vụ và kỹ thuật, đồng thời có thể tự động hóa thành kiểm thử. Các từ khóa cốt lõi:

| Từ khóa | Vai trò | Quy tắc đáng nhớ từ Cucumber |
|---|---|---|
| `Feature` | Tiêu đề và mô tả tính năng cấp cao | Mỗi file `.feature` chỉ có một `Feature` |
| `Rule` | Gom các kịch bản minh họa cùng một quy tắc nghiệp vụ | Có từ Gherkin 6, không bắt buộc nhưng rất hữu ích khi feature có nhiều quy tắc |
| `Background` | Các bước bối cảnh dùng chung | Tối đa 1 `Background` mỗi `Feature` hoặc `Rule`; dùng bước `Given`, chạy trước mỗi `Scenario` (kể cả `Scenario` bên trong `Rule`) và trước mỗi dòng `Examples` của `Scenario Outline` |
| `Scenario` (hoặc `Example`) | Một tình huống cụ thể minh họa quy tắc | Nên ngắn, tập trung vào một hành vi |
| `Scenario Outline` (hoặc `Scenario Template`) | Kịch bản mẫu có biến `<placeholder>` | Bắt buộc có ít nhất một bảng `Examples` (hoặc `Scenarios`) đi kèm |
| `Given` | Thiết lập trạng thái ban đầu (precondition) | Đặt hệ thống vào bối cảnh biết trước |
| `When` | Hành động hoặc sự kiện kích hoạt | Nên tập trung vào một hành động chính để kịch bản rõ ràng |
| `Then` | Kết quả quan sát được để kiểm chứng | Phải kiểm tra được bằng đầu ra, trạng thái, thông báo hoặc dữ liệu ghi nhận |
| `And` / `But` | Nối thêm bước cùng loại hoặc nêu ngoại lệ tương phản | Tránh lặp lại `Given`/`When`/`Then` liên tiếp |

**Gherkin giúp được gì, và KHÔNG giúp được gì?**

| Gherkin giúp được | Gherkin KHÔNG giúp được |
|---|---|
| Biến AC mơ hồ thành ví dụ cụ thể có đầu vào và kết quả rõ ràng | Chọn đúng mục tiêu kinh doanh (nếu làm sai nhu cầu, Gherkin vẫn mô tả rất rõ một tính năng vô ích) |
| Phơi bày sớm các trường hợp biên, âm tính và timeout trong buổi trao đổi (Conversation) | Đánh giá chất lượng trải nghiệm giao diện (UX polish, bố cục, độ dễ đọc, cảm giác mượt) |
| Tạo ngôn ngữ chung giữa BA, PO, dev và tester; làm đầu vào cho test tự động (BDD) | Kiểm chứng các NFR cấp hệ thống như chịu tải 200 giao dịch/giây, độ trễ P95 hay chống tấn công mạng |
| Giữ trọng tâm vào hành vi nghiệp vụ thay vì khóa chặt vào từng cú click giao diện | Thay thế hoàn toàn cuộc trò chuyện trực tiếp giữa stakeholder và team |

Cạm bẫy hay gặp: viết Gherkin theo kiểu liệt kê thao tác UI ("Given tôi mở app, When tôi nhấn nút ở góc phải, And tôi gõ vào ô thứ hai..."). Cách viết này dễ vỡ mỗi khi đổi giao diện và che mất quy tắc nghiệp vụ thật sự. Hãy giữ kịch bản theo **ý định và quy tắc nghiệp vụ**.

### 3. NFR nên đặt ở đâu: Story AC, Definition of Done hay tài liệu riêng?

Theo [Scrum Guide 2020](https://scrumguides.org/scrum-guide.html), **Definition of Done (DoD)** là bản mô tả chính thức trạng thái của Increment khi đáp ứng các chuẩn chất lượng mà sản phẩm đòi hỏi. Ngay khi một Product Backlog item đạt DoD, một Increment ra đời. Nếu một item **không đạt DoD**, nó **không được phát hành và thậm chí không được trình bày ở Sprint Review**, mà quay lại Product Backlog để xem xét sau. Nếu tổ chức đã có chuẩn DoD thì đó là mức tối thiểu; nếu nhiều Scrum Team cùng làm một sản phẩm thì phải thống nhất và tuân thủ chung một DoD.

Scrum Guide 2020 **không** định nghĩa thuật ngữ acceptance criteria. Trong thực hành phổ biến trong ngành, hai thứ này bổ sung cho nhau: AC kiểm hành vi riêng của từng item, còn DoD kiểm mức chất lượng chung cho mọi Increment.

Với non-functional requirement (NFR như hiệu năng, bảo mật, audit log, khả năng quan sát), thực hành phổ biến chia thành **ba nơi đặt**:

![Decision flow for placing NFRs](../../../assets/business-analysis-and-product-ownership-04-nfr-placement.png)
<!-- alt: Decision tree for placing a non-functional requirement. If the NFR applies only to one feature, put it in that Story AC. If it applies to every Increment, put it in Definition of Done. If it requires system-level verification such as load testing, security penetration testing, or failover testing, keep it in a dedicated NFR specification linked to a dedicated test plan and release gate; otherwise an unlinked NFR spec gets dropped silently. -->

| Nơi đặt | Nên chứa loại NFR nào | Ưu điểm | Nhược điểm / Rủi ro |
|---|---|---|---|
| **Story AC** | NFR chỉ gắn với một tính năng cụ thể (ví dụ: khóa OTP sau 5 lần nhập sai liên tiếp, ẩn một phần tên người nhận) | Dev và tester thấy ngay khi làm story, ít bị sót | Dễ lặp lại nếu chép tay vào 30 story; khó kiểm các chỉ tiêu tải cấp toàn hệ thống |
| **Definition of Done** | Chuẩn chất lượng lặp lại trên **mọi** Increment (ví dụ: mọi API mới có kiểm tra phân quyền, ghi audit log theo schema chuẩn, không lộ dữ liệu nhạy cảm trong log kỹ thuật, pass test tự động) | Tạo rào chắn tự động mỗi sprint; không ai phải nhớ chép lại từng story | Nếu nhồi quá nhiều tiêu chí nặng (như pentest thủ công), team không thể hoàn thành sprint đều đặn |
| **Tài liệu NFR riêng (baseline kiến trúc)** | Chỉ tiêu cấp toàn hệ thống cần môi trường hoặc công cụ kiểm thử riêng (ví dụ: 200 giao dịch/giây giờ cao điểm, P95 <= 3 giây, RPO/RTO khi sự cố, chính sách lưu trữ audit log 5 năm) | Một nguồn sự thật duy nhất cho kiến trúc, hiệu năng, bảo mật và kiểm toán | **Dễ bị rơi nhất nếu chỉ viết rồi cất riêng**, không gắn mã liên kết vào story, kế hoạch test và cổng release (release gate) |

**Cách nào dễ làm rơi NFR nhất?** Có hai kiểu thường đi cùng nhau:

1. **Để NFR trong tài liệu riêng mà không có liên kết hay cổng kiểm tra.** Sprint nào cũng chỉ nhìn backlog và DoD nên không ai nhớ mở file NFR ra xem cho tới tuần sát go-live.
2. **Viết NFR bằng tính từ mơ hồ.** Những câu như "hệ thống phải bảo mật, chịu tải tốt" không có ngưỡng đo, không có điều kiện tải và không có cách kiểm chứng, nên dev và tester không thể fail bài test.

Mẹo thực tế: mọi NFR quan trọng cần nêu đủ **đối tượng, chỉ số/ngưỡng, điều kiện áp dụng và cách kiểm chứng** (ví dụ: dùng load test kịch bản giờ cao điểm, truy vấn kiểm tra log, hay rà soát bảo mật).

### 4. Traceability matrix (RTM) và phân tích ảnh hưởng khi có change request muộn

Trong thực hành phổ biến trong ngành, **Requirements Traceability Matrix (RTM)** là bảng ánh xạ mối liên kết giữa các tầng từ mục tiêu kinh doanh xuống tới thiết kế, code và kiểm thử. Chuỗi truy vết điển hình cho VZ Wallet:

`B (Business) -> S (Stakeholder) -> F/NF (Requirement) -> Story -> AC -> API/Screen & Test Case -> UAT/CSKH`

![Traceability chain showing how a late change request fans out](../../../assets/business-analysis-and-product-ownership-04-rtm-impact-chain.png)
<!-- alt: Forward traceability chain from Business Goal to Stakeholder Need, Requirement, User Story, and Acceptance Criteria, fanning out to API/DB and Screen, Automated/QA Tests, UAT Scenarios, and CSKH Docs/SOP. A late Change Request changing a business rule triggers impact inspection across every linked downstream artifact. -->

Khi bộ phận Risk hoặc Compliance gửi một **change request (CR) đến muộn**, RTM trả lời được 5 nhóm câu hỏi:

| Nhóm câu hỏi | RTM giúp bạn trả lời cụ thể gì |
|---|---|
| Phạm vi ảnh hưởng (xuôi chiều) | Story, AC, màn hình, API, bảng DB và báo cáo nào đang gắn với quy tắc bị đổi? |
| Kiểm thử cần làm lại | Những test case tự động, test hồi quy và kịch bản UAT nào phải sửa và chạy lại? |
| Vận hành và tài liệu | Quy trình CSKH, hướng dẫn người dùng, cảnh báo giao dịch hoặc email thông báo nào bị lệch? |
| Mục tiêu bị tác động (ngược chiều) | Thay đổi này có làm suy yếu stakeholder need hay business goal nào không (ví dụ: thêm xác thực làm tăng ma sát, kéo giảm mục tiêu B1)? |
| Lỗ hổng kiểm tra | Có requirement "mồ côi" (orphan, không nối về nhu cầu nào) hoặc nhu cầu chưa có test case nào che phủ không? |

Giới hạn của RTM: nó **không** tự ước lượng số giờ dev cần làm, không tự quyết định nên nhận hay từ chối CR, và sẽ trở thành bẫy nguy hiểm nếu chỉ lập một lần đầu dự án rồi không cập nhật khi story thay đổi. Thực tế nên giữ RTM gọn, dùng mã ID nhất quán ngay trong công cụ quản lý ticket (Jira, test management) để tự sinh hoặc dễ cập nhật.

## Ví dụ

### Ví dụ 1: Cùng một quy tắc hạn mức, AC mơ hồ vs AC viết bằng Gherkin

Quy tắc của VZ Wallet: chuyển tiền nhanh không cần OTP tối đa 5.000.000 VND mỗi ngày lịch; vượt ngưỡng này phải yêu cầu OTP.

**AC mơ hồ (hay gặp):** "Kiểm tra hạn mức chuyển tiền. Nếu vượt thì yêu cầu OTP. Xử lý lỗi rõ ràng."

**AC viết bằng Gherkin:**

```gherkin
Feature: P2P money transfer by phone number

  Background:
    Given user "An" has an active verified wallet with balance 10000000 VND

  Rule: Transfers up to 5000000 VND per calendar day do not require OTP

    Scenario Outline: Transfer around the daily no-OTP boundary
      Given "An" has already transferred <used_today> VND today
      When "An" submits a transfer of <amount> VND to valid wallet "Binh"
      Then the system should <expected_action>

      Examples:
        | used_today | amount  | expected_action                              |
        | 3000000    | 2000000 | execute transfer immediately without OTP     |
        | 3000000    | 2000001 | prompt for OTP before executing the transfer |

  Rule: Core ledger timeout moves the transaction into pending_verification

    Scenario: Core ledger times out during transfer
      Given "An" has already transferred 0 VND today
      When "An" submits a transfer of 1000000 VND to valid wallet "Binh"
      And the core ledger does not respond within 10 seconds
      Then the transaction status is saved as "pending_verification"
      And the system displays a message telling "An" not to retry yet
```

Quan sát: chỉ với `Scenario Outline` và 2 dòng `Examples`, ranh giới `5.000.000` so với `5.000.001` đã rõ ràng không thể tranh cãi. Kịch bản timeout cũng buộc dev và CSKH thống nhất trạng thái `pending_verification` thay vì mỗi bên xử lý một kiểu. Nhưng để ý: Gherkin này **không** quy định phông chữ màn hình, cách sắp xếp nút bấm, hay mức chịu tải 200 giao dịch/giây.

### Ví dụ 2: Đặt NFR và tránh bẫy "chết trong tài liệu riêng"

| Yêu cầu của VZ Wallet | Chỗ đặt hợp lý | Lý do và cách giữ không bị rơi |
|---|---|---|
| Sau 5 lần nhập sai OTP liên tiếp trong 10 phút, khóa chuyển tiền 30 phút | Story AC (story OTP) | Chỉ gắn với luồng xác thực OTP, test trực tiếp trong sprint |
| Mọi endpoint chuyển tiền phải kiểm tra quyền sở hữu ví và không ghi số OTP/mã PIN vào log kỹ thuật | Definition of Done | Áp dụng cho mọi Increment có API mới; kiểm bằng code review và check tự động |
| P95 thời gian phản hồi giao dịch <= 3 giây ở mức 200 giao dịch/giây giờ cao điểm | Tài liệu NFR riêng + link vào Release Gate | Cần môi trường staging và load test riêng, không thể chỉ kiểm bằng unit test trong một story |

### Ví dụ 3: Cạm bẫy RTM lỗi thời khi có CR muộn

Tháng thứ 4, team tách quy tắc tính hạn mức từ một service sang cache riêng để tăng tốc nhưng quên cập nhật RTM. Khi Risk gửi CR hạ hạn mức từ 5 triệu xuống 2 triệu VND, BA nhìn RTM cũ chỉ thấy `transfer-api` và quên mất `limit-cache` và báo cáo CSKH. Hệ quả: sau khi deploy, màn hình báo lỗi ở mốc 2 triệu nhưng API cũ vẫn cho phép cache chấp nhận tới 5 triệu trong 15 phút đầu. RTM chỉ đáng tin khi được xem lại trong quy trình hoàn tất thay đổi (change/release checklist).

## Lab

Lab dạng văn bản: đọc bối cảnh VZ Wallet, tự làm từng bài ra nháp rồi mới mở lời giải.

- Đề bài: [lab/exercise.md](lab/exercise.md)
- Lời giải: [lab/solution.md](lab/solution.md) (chỉ mở sau khi tự làm)
- Quiz: `python scripts/quiz.py 40-courses/business-analysis-and-product-ownership/04-specification-ac-nfr-traceability/quiz.yml`

## Tóm tắt

- Theo mô hình 3 Cs (Card, Conversation, Confirmation), user story chỉ là lời nhắc để trao đổi; tiêu chí INVEST của Bill Wake giúp kiểm chất lượng story trước sprint (còn SMART dành cho task).
- Story đạt INVEST nhưng AC mơ hồ sẽ làm team hiểu lệch ngay trong sprint, gây tranh cãi ở Sprint Review và bị trả lại ở UAT.
- Gherkin (`Feature`, `Rule`, `Background`, `Scenario`, `Scenario Outline` + `Examples`, `Given`/`When`/`Then`) giúp làm rõ hành vi, biên và ngoại lệ, nhưng không thay thế mục tiêu kinh doanh, UX hay kiểm thử tải cấp hệ thống.
- Theo Scrum Guide 2020, item không đạt Definition of Done thì không được phát hành và không được trình bày ở Sprint Review; AC lo hành vi riêng của từng item, DoD lo chất lượng chung của mọi Increment.
- NFR dễ bị rơi nhất khi nằm trong tài liệu riêng không có liên kết hay viết bằng tính từ mơ hồ; hãy đặt NFR riêng của tính năng vào Story AC, NFR lặp lại mọi Increment vào DoD, và NFR cấp hệ thống vào tài liệu riêng gắn với kế hoạch test và cổng release.
- RTM nối `B -> S -> F/NF -> Story -> AC -> API/Screen & Test Case -> UAT/CSKH`, giúp trả lời nhanh phạm vi ảnh hưởng, kiểm thử cần chạy lại, tài liệu vận hành cần sửa và lỗ hổng truy vết khi có change request muộn.

## Tự đúc kết vào hub note

Mở [hub note](../../../10-knowledge/project-management/business-analysis-and-product-ownership.md), mục **4. Đặc tả: user story, acceptance criteria, NFR, traceability**, và tự trả lời bằng lời của bạn (không chép lại bài này):

- Kể lại một lần (hoặc giả định từ công việc của bạn) AC mơ hồ gây ra vấn đề ở Sprint Review hoặc UAT. Gherkin giúp tránh được phần nào và bỏ sót phần nào?
- Với một sản phẩm bạn quen thuộc, chọn 3 NFR (một hiệu năng, một bảo mật, một audit log) và quyết định đặt từng cái ở Story AC, DoD hay tài liệu riêng kèm lý do.
- Nếu tuần sau có change request đổi một quy tắc nghiệp vụ cốt lõi, bảng truy vết tối thiểu bạn cần có gồm những cột nào?
