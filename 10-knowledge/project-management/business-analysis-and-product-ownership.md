---
title: "Business analysis and product ownership"
type: knowledge
domain: project-management
tags: [business-analysis, product-owner, requirements, user-story, bpmn, prioritization, product-metrics, fintech]
status: seed
confidence: low
lang: vi
created: 2026-12-07
updated: 2026-12-07
sources:
  - "The Scrum Guide 2020: https://scrumguides.org/scrum-guide.html"
  - "IIBA BABOK Guide: https://www.iiba.org/career-resources/a-business-analysis-professionals-foundation-for-success/babok/"
  - "OMG BPMN 2.0.2 specification: https://www.omg.org/spec/BPMN/2.0.2/About-BPMN"
  - "INVEST in good stories and SMART tasks: https://xp123.com/articles/invest-in-good-stories-and-smart-tasks/"
  - "Cucumber Gherkin reference: https://cucumber.io/docs/gherkin/reference/"
  - "Mountain Goat Software user stories: https://www.mountaingoatsoftware.com/agile/user-stories"
  - "Jeff Patton user story mapping: https://www.jpattonassociates.com/story-mapping/"
  - "Intercom RICE prioritization: https://www.intercom.com/blog/rice-simple-prioritization-for-product-managers/"
  - "Agile Business Consortium MoSCoW prioritization: https://www.agilebusiness.org/resource/moscow-prioritization-template/"
  - "OpenAPI Specification: https://spec.openapis.org/oas/latest.html"
  - "Stripe idempotent requests: https://docs.stripe.com/api/idempotent_requests"
  - "Amplitude North Star Playbook: https://amplitude.com/books/north-star"
  - "IIBA requirement types infographic: https://www.iiba.org/contentassets/38e412c7b77d456297d953de5bf5ca61/requirement-types-infograph.pdf"
related:
  - ../../50-resources/the-scrum-guide-2020.md
  - ../../50-resources/iiba-babok-guide.md
  - ../../50-resources/omg-bpmn-2-0-2-specification.md
  - ../../50-resources/invest-in-good-stories-and-smart-tasks.md
  - ../../50-resources/cucumber-gherkin-reference.md
  - ../../50-resources/mountain-goat-software-user-stories.md
  - ../../50-resources/jeff-patton-user-story-mapping.md
  - ../../50-resources/intercom-rice-prioritization.md
  - ../../50-resources/agile-business-consortium-moscow-prioritization.md
  - ../../50-resources/openapi-specification.md
  - ../../50-resources/stripe-idempotent-requests.md
  - ../../50-resources/amplitude-north-star-playbook.md
  - ../data-engineering/sql-fundamentals.md
  - raci-matrix.md
  - ../../50-resources/iiba-requirement-types-infographic.md
  - ../../40-courses/business-analysis-and-product-ownership/01-roles-requirement-types/lesson.md
  - ../../40-courses/business-analysis-and-product-ownership/02-elicitation-stakeholders/lesson.md
  - ../../40-courses/business-analysis-and-product-ownership/03-process-data-modeling/lesson.md
  - ../../40-courses/business-analysis-and-product-ownership/04-specification-ac-nfr-traceability/lesson.md
  - ../../40-courses/business-analysis-and-product-ownership/05-backlog-prioritization/lesson.md
  - ../../40-courses/business-analysis-and-product-ownership/06-api-data-for-ba/lesson.md
  - ../../40-courses/business-analysis-and-product-ownership/07-product-metrics-roadmap/lesson.md
  - ../../40-courses/business-analysis-and-product-ownership/08-capstone-qr-transfer/lesson.md
---

## Tóm tắt 1 câu

<!-- Một câu: khái niệm này là gì và giải quyết vấn đề gì. -->

## Vì sao học

- Mục tiêu: làm được vai trò Business Analyst / Product Owner cho sản phẩm số, nhất là fintech: hỏi ra yêu cầu, viết đặc tả, ưu tiên backlog và đo kết quả sản phẩm
- Mức cần đạt: dùng được trong công việc
- Hạn: 4-5 giờ/tuần, 8 tuần (đến 2027-02-01), mỗi tuần một chủ đề

## Lộ trình học

![Learning path: Business analysis and product ownership](../../assets/business-analysis-and-product-ownership-learning-path.png)
<!-- alt: Learning path: Business analysis and product ownership. Eight-week path for a Business Analyst or Product Owner at work level. Weeks 1 to 4 build business analysis skills (role and requirement types, elicitation, process and data modeling, specification). Weeks 5 to 7 add product ownership (backlog and prioritization, API and data checks, product metrics). Week 8 is a fintech capstone. Basic SQL from the sql-fundamentals course is a prerequisite for week 6. -->

Kiến thức cần có trước: SQL cơ bản cho chủ đề 6, xem [SQL fundamentals](../data-engineering/sql-fundamentals.md). Case xuyên suốt là một ví điện tử giả lập, không dùng dữ liệu thật.

### 1. Vai trò và các loại requirement: BA, PO, PM, BABOK, Scrum

- [ ] Khi team đã có Product Owner theo Scrum Guide 2020, BA còn chịu trách nhiệm gì mà PO không làm, và điều gì vỡ nếu không ai giữ phần đó?
- [ ] Lấy tính năng chuyển tiền làm ví dụ, phân biệt business, stakeholder, solution (functional / non-functional) và transition requirement. Loại nào hay bị sót nhất, và hậu quả là gì?
- [ ] Khi nào dự án cần BRD/SRS đầy đủ, khi nào chỉ cần product backlog?

### 2. Elicitation và stakeholder

- [ ] Khi nào interview tốt hơn workshop và ngược lại? Vì sao hỏi "anh/chị muốn gì" thường ra solution chứ không ra need?
- [ ] Risk muốn thêm OTP, Marketing muốn bớt bước: làm sao biết ai có quyền quyết định, và cần đưa thông tin gì để hai bên thống nhất?
- [ ] Dựa vào đâu để biết elicitation đã đủ và có thể bắt đầu viết đặc tả?

### 3. Mô hình hóa quy trình và dữ liệu: BPMN, use case, sequence, state

- [ ] Với cùng một giao dịch, BPMN, sequence diagram và state diagram mỗi loại trả lời câu hỏi gì mà hai loại kia không trả lời được?
- [ ] Exclusive gateway khác parallel gateway thế nào? Vẽ nhầm thì dev hiểu sai luồng ra sao?
- [ ] Trong các trạng thái giao dịch (pending, success, failed, unknown/timeout), trạng thái nào hay bị quên, và vì sao nó nguy hiểm?

### 4. Đặc tả: user story, acceptance criteria, NFR, traceability

- [ ] Story đạt INVEST nhưng acceptance criteria mơ hồ thì sprint review và UAT gặp chuyện gì? Viết AC dạng Given/When/Then giúp được gì, và không giúp được gì?
- [ ] Non-functional requirement (hiệu năng, bảo mật, audit log) nên nằm trong story, trong Definition of Done hay ở tài liệu riêng? Cách nào dễ làm rơi NFR nhất?
- [ ] Khi có change request đến muộn, traceability matrix trả lời được câu hỏi gì?

### 5. Backlog và ưu tiên: story map, slicing, MoSCoW, RICE, change request

- [ ] Vì sao chia story theo tầng kỹ thuật (UI, API, DB) thường làm chậm việc ra giá trị? Vertical slicing theo luồng người dùng khác ở đâu?
- [ ] MoSCoW và RICE trả lời hai câu hỏi khác nhau thế nào? Khi Reach hoặc Confidence chỉ là đoán thì RICE sai ra sao?
- [ ] Change request đến giữa sprint: trước khi nhận hay từ chối, PO cần impact analysis những gì?

### 6. API và dữ liệu cho BA: OpenAPI, Postman, field mapping, kiểm tra bằng SQL

- [ ] Khi đọc một OpenAPI spec, cần kiểm tra gì để biết API có đủ field cho màn hình và cho báo cáo? Field nào hay thiếu?
- [ ] Vì sao API chuyển tiền cần idempotency key? Nếu client retry khi timeout mà không có key thì khách hàng gặp chuyện gì?
- [ ] Số trên dashboard lệch với dữ liệu gốc: dùng SQL kiểm tra theo thứ tự nào để khoanh vùng nguyên nhân?

### 7. Product metrics và roadmap: North Star, funnel, outcome

- [ ] North Star Metric khác vanity metric như số lượt tải app ở điểm nào? Chọn North Star cho một ví điện tử thế nào?
- [ ] Tính năng giao đúng hạn, đủ AC nhưng không ai dùng: roadmap theo output và roadmap theo outcome xử lý tình huống này khác nhau ra sao?
- [ ] Funnel chuyển tiền rơi mạnh ở bước OTP: cần kiểm tra những giả thuyết nào trước khi đề xuất bỏ bước đó, và rủi ro compliance là gì?

### 8. Capstone: chuyển tiền bằng QR trong một ví điện tử giả lập, từ discovery đến backlog sẵn sàng release

- [ ] Từ một câu yêu cầu "cho phép chuyển tiền bằng QR", làm ra những artifact nào, theo thứ tự nào? Thiếu cái nào thì dev không bắt đầu được?
- [ ] Hạn mức, OTP, giao dịch treo và đối soát cuối ngày: requirement nào thuộc business, compliance hay hệ thống, và ai quyết định từng loại?
- [ ] Khi phải cắt scope cho kịp release, bỏ gì, giữ gì, và chứng minh lựa chọn đó bằng gì?

## Thuật ngữ cần nắm

- user story: <!-- tự định nghĩa bằng lời mình, rồi tạo file glossary -->
- acceptance criteria: <!-- tự định nghĩa bằng lời mình, rồi tạo file glossary -->
- non-functional requirement: <!-- tự định nghĩa bằng lời mình, rồi tạo file glossary -->
- BPMN: <!-- tự định nghĩa bằng lời mình, rồi tạo file glossary -->
- product backlog: <!-- tự định nghĩa bằng lời mình, rồi tạo file glossary -->
- traceability matrix: <!-- tự định nghĩa bằng lời mình, rồi tạo file glossary -->
- idempotency key: <!-- tự định nghĩa bằng lời mình, rồi tạo file glossary -->
- North Star metric: <!-- tự định nghĩa bằng lời mình, rồi tạo file glossary -->

## Lý thuyết

<!-- Cơ chế, quy tắc, điều kiện. Viết lại bằng lời mình, giữ thuật ngữ English. -->

## Ví dụ

<!-- Code, query, số liệu hoặc tình huống cụ thể. -->

## Khi nào dùng, khi nào không

- Dùng khi:
- Không dùng khi:

## Liên quan

- [The Scrum Guide 2020](../../50-resources/the-scrum-guide-2020.md)
- [IIBA BABOK Guide](../../50-resources/iiba-babok-guide.md)
- [OMG BPMN 2.0.2 specification](../../50-resources/omg-bpmn-2-0-2-specification.md)
- [INVEST in good stories and SMART tasks](../../50-resources/invest-in-good-stories-and-smart-tasks.md)
- [Cucumber Gherkin reference](../../50-resources/cucumber-gherkin-reference.md)
- [Mountain Goat Software user stories](../../50-resources/mountain-goat-software-user-stories.md)
- [Jeff Patton user story mapping](../../50-resources/jeff-patton-user-story-mapping.md)
- [Intercom RICE prioritization](../../50-resources/intercom-rice-prioritization.md)
- [Agile Business Consortium MoSCoW prioritization](../../50-resources/agile-business-consortium-moscow-prioritization.md)
- [OpenAPI Specification](../../50-resources/openapi-specification.md)
- [Stripe idempotent requests](../../50-resources/stripe-idempotent-requests.md)
- [Amplitude North Star Playbook](../../50-resources/amplitude-north-star-playbook.md)
- [SQL fundamentals](../data-engineering/sql-fundamentals.md)
- [RACI matrix](raci-matrix.md)
- [IIBA requirement types infographic](../../50-resources/iiba-requirement-types-infographic.md)
- [Lesson 01: Vai trò BA, PO, PM và các loại requirement](../../40-courses/business-analysis-and-product-ownership/01-roles-requirement-types/lesson.md)
- [Lesson 02: Elicitation và quản lý stakeholder](../../40-courses/business-analysis-and-product-ownership/02-elicitation-stakeholders/lesson.md)
- [Lesson 03: Mô hình hóa quy trình và dữ liệu: BPMN, use case, sequence, state](../../40-courses/business-analysis-and-product-ownership/03-process-data-modeling/lesson.md)
- [Lesson 04: Đặc tả: user story, acceptance criteria, NFR và traceability](../../40-courses/business-analysis-and-product-ownership/04-specification-ac-nfr-traceability/lesson.md)
- [Lesson 05: Backlog và ưu tiên: story map, slicing, MoSCoW, RICE và change request](../../40-courses/business-analysis-and-product-ownership/05-backlog-prioritization/lesson.md)
- [Lesson 06: API và dữ liệu cho BA: OpenAPI, Postman, field mapping và kiểm tra bằng SQL](../../40-courses/business-analysis-and-product-ownership/06-api-data-for-ba/lesson.md)
- [Lesson 07: Product metrics và roadmap: North Star, funnel, outcome](../../40-courses/business-analysis-and-product-ownership/07-product-metrics-roadmap/lesson.md)
- [Lesson 08: Capstone: chuyển tiền bằng QR từ discovery đến backlog sẵn sàng release](../../40-courses/business-analysis-and-product-ownership/08-capstone-qr-transfer/lesson.md)
