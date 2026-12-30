---
title: "Product metrics và roadmap: North Star, funnel, outcome"
type: lesson
domain: project-management
tags: [product-metrics, north-star-metric, funnel-analysis, roadmap, outcome, product-owner, fintech, compliance]
status: growing
confidence: high
lang: vi
created: 2026-12-30
updated: 2026-12-30
sources:
  - "Amplitude, The North Star Playbook: https://amplitude.com/books/north-star"
  - "The Scrum Guide 2020 (Product Goal, Sprint Review): https://scrumguides.org/scrum-guide.html"
related:
  - ../../../10-knowledge/project-management/business-analysis-and-product-ownership.md
  - ../../../50-resources/amplitude-north-star-playbook.md
  - ../../../50-resources/the-scrum-guide-2020.md
---
## Mục tiêu bài học

Sau bài này, bạn có thể:

- Phân biệt vanity metric, output, input metric, North Star Metric và guardrail metric; giải thích cách chọn North Star Metric cho một ví điện tử theo Amplitude North Star Playbook.
- Phân biệt roadmap theo output và roadmap theo outcome, đồng thời nối chúng với khái niệm Product Goal và Sprint Review trong Scrum Guide 2020.
- Đọc và tính đúng conversion rate, drop-off rate và tỷ trọng rơi của từng bước trong một funnel chuyển tiền, biết tách segment trước khi kết luận nguyên nhân.
- Đưa ra các giả thuyết cạnh tranh và thiết kế bước kiểm tra an toàn khi bước OTP rơi mạnh, hiểu rủi ro compliance và gian lận trước khi đề xuất bỏ bước xác thực.

Tiếp tục case xuyên suốt khóa học: **VZ Wallet** (ví điện tử giả lập). Sau khi hoàn tất thiết kế luồng và kiểm tra dữ liệu API chuyển tiền P2P/QR, team bước vào giai đoạn đo lường giá trị thật và lập roadmap quý tới.

## Lý thuyết

### 1. North Star Metric khác vanity metric ở điểm nào

Theo **Amplitude North Star Playbook** (John Cutler và cộng sự), **North Star Metric (NSM)** là một chỉ số duy nhất phản ánh giá trị cốt lõi mà sản phẩm giao cho khách hàng, và là **chỉ báo dẫn trước (leading indicator)** của tăng trưởng kinh doanh bền vững.

Ngược lại, **vanity metric** (chỉ số làm đẹp) như tổng lượt tải app, tổng tài khoản đã đăng ký hoặc tổng lượt hiển thị banner thường tăng theo thời gian hoặc nhờ đổ tiền quảng cáo, nhưng không trả lời được câu hỏi: **người dùng có thực sự nhận được giá trị không?**

Bảng kiểm (North Star Checklist) từ Amplitude giúp đánh giá một chỉ số có đủ chuẩn làm North Star hay không:

| Tiêu chí | Câu hỏi kiểm tra | Ví dụ: "Tổng lượt tải app" | Ví dụ: "Weekly Transacting Users (WTU)" |
|---|---|---|---|
| Expresses customer value | Chỉ số tăng có chắc khách hàng nhận được nhiều giá trị hơn không? | Không (tải rồi xóa vẫn tăng) | Có (khách hoàn tất chuyển/thanh toán thật) |
| Vision & strategy | Có phản ánh hướng đi dài hạn của sản phẩm không? | Không | Có |
| Leading indicator | Có báo trước doanh thu và retention tương lai không? | Yếu (lượt tải không dự báo giữ chân) | Mạnh (người dùng chuyển tiền lặp lại dễ giữ chân hơn) |
| Actionable | Team sản phẩm có tác động được thông qua input metrics không? | Phụ thuộc lớn vào ngân sách ads | Có (tối ưu onboarding, QR, OTP, tốc độ) |
| Understandable & measurable | Các bên không làm kỹ thuật có hiểu ngay trong một câu và đo đáng tin không? | Dễ hiểu nhưng lệch ý nghĩa | Dễ hiểu nếu định nghĩa rõ "giao dịch thành công" |
| Not a vanity metric | Có vượt qua bài test "rồi sao?" và khó bị hack ngắn hạn không? | Không | Tốt hơn, nhất là khi có guardrail đi kèm |

#### Ba "trò chơi" (the game) để chọn đúng North Star

Amplitude phân loại sản phẩm thành 3 nhóm để định hướng North Star:

1. **The Attention Game:** người dùng ở lại càng lâu và tương tác sâu với nội dung càng có giá trị (ví dụ: nền tảng streaming, mạng xã hội).
2. **The Transaction Game:** người dùng muốn tìm nhanh, hoàn tất trao đổi/giao dịch trơn tru và biết chắc kết quả (ví dụ: thương mại điện tử, **ví điện tử**).
3. **The Productivity Game:** người dùng dùng sản phẩm để hoàn thành một công việc cụ thể hiệu quả hơn (ví dụ: công cụ SaaS, quản lý dự án).

VZ Wallet nằm ở **Transaction Game**. Vì vậy, "thời gian mở app lâu nhất" là chỉ số sai cho ví điện tử: người dùng chuyển tiền càng nhanh và xong việc càng sớm thì càng tốt. North Star phù hợp phải gắn với **giao dịch hoàn tất mang lại giá trị**, ví dụ: **số người dùng thực hiện thành công ít nhất 1 giao dịch chuyển tiền/thanh toán mỗi tuần (Weekly Transacting Users, WTU)**.

### 2. Cây chỉ số: Input Metrics, Business Impact và Guardrail Metrics

Một North Star Metric tốt thường là biến phụ thuộc (dependent variable): team không thể "kéo thẳng" NSM trong một sprint bằng một nút bấm. Amplitude gợi ý phân rã NSM thành **3 đến 5 Input Metrics** theo 4 chiều phổ biến:

| Chiều (dimension) | Đo lường gì | Ví dụ cho VZ Wallet |
|---|---|---|
| **Breadth** (độ rộng) | Bao nhiêu người dùng/tài khoản khác nhau nhận được giá trị cốt lõi | Số người dùng mới hoàn tất giao dịch P2P/QR đầu tiên trong 7 ngày sau đăng ký |
| **Depth** (độ sâu) | Mức độ tương tác hoặc đa dạng tính năng trên mỗi người dùng | Số loại giao dịch (P2P số điện thoại, QR, thanh toán hóa đơn) trung bình mỗi WTU |
| **Frequency** (tần suất) | Người dùng quay lại giao dịch thường xuyên ra sao theo chu kỳ tự nhiên | Số giao dịch thành công trung bình mỗi WTU trong tuần |
| **Efficiency** (hiệu quả) | Người dùng đạt mục tiêu nhanh, mượt và ít lỗi đến mức nào | Tỷ lệ phiên chuyển tiền hoàn tất thành công từ bước nhập người nhận đến xong (funnel CVR) |

![VZ Wallet North Star Metric tree](../../../assets/business-analysis-and-product-ownership-07-north-star-tree.png)
<!-- alt: Diagram showing how product work influences four input metric dimensions (Breadth, Depth, Frequency, Efficiency), which drive the Weekly Transacting Users North Star Metric, leading to long-term retention and revenue while guardrail metrics protect fraud and reliability. -->

**Lưu ý chống "lách chỉ số" (Goodhart's Law):** khi một chỉ số trở thành mục tiêu cứng, đội ngũ dễ tối ưu bằng mọi giá và tạo tác dụng phụ. Ví dụ, để tăng số giao dịch/tuần, team có thể tung khuyến mãi ảo (tự chuyển qua lại) hoặc bỏ kiểm tra bảo mật. Vì vậy, bên cạnh NSM và Input Metrics cần đặt **guardrail metrics** (chỉ số hàng rào bảo vệ) như:

- Tỷ lệ giao dịch gian lận / khiếu nại hoàn tiền (fraud / chargeback rate).
- Tỷ lệ giao dịch lỗi hoặc treo (failed / timeout transaction rate).
- Chi phí khuyến mãi trên mỗi giao dịch thật.

(Trong tài liệu Amplitude, bên cạnh guardrail metrics còn có khái niệm *counter metrics* dùng để theo dõi sự đánh đổi giữa hai nhóm hoặc hai luồng, tránh tình huống chỉ số này tăng bằng cách "ăn thịt" chỉ số kia.)

### 3. Output, Outcome, Impact và hai kiểu roadmap

Amplitude chỉ ra cái bẫy gọi là **success theater** (sân khấu thành công): team bận rộn, giao nhiều tính năng đúng hạn, nhưng chỉ số khách hàng và kinh doanh không nhúc nhích. Nguyên nhân là nhầm lẫn ba khái niệm:

| Khái niệm | Câu hỏi | Ví dụ ở VZ Wallet |
|---|---|---|
| **Output** | Team đã làm ra / phát hành cái gì? | "Ra mắt tính năng chuyển tiền bằng QR trong Q1", "Đóng 40 story đúng hạn" |
| **Outcome** | Hành vi của người dùng thay đổi ra sao nhờ output đó? | "Tỷ lệ người dùng hoàn tất chuyển tiền cho người nhận mới dưới 20 giây tăng từ 40% lên 65%" |
| **Impact** | Kết quả kinh doanh dài hạn đạt được là gì? | "Retention 90 ngày tăng 5 điểm phần trăm, doanh thu phí tăng bền vững" |

Khi một tính năng **giao đúng hạn, pass đủ acceptance criteria (AC) nhưng không ai dùng**, hai kiểu roadmap xử lý rất khác nhau:

| Tình huống | Roadmap theo output | Roadmap theo outcome |
|---|---|---|
| Định nghĩa "xong" | Code lên production, tick đủ AC, đóng ticket | Đạt thay đổi hành vi mục tiêu (hoặc bác bỏ giả thuyết bằng dữ liệu) |
| Phản ứng khi không ai dùng | Chuyển sang tính năng tiếp theo trong kế hoạch năm; đổ lỗi cho Marketing truyền thông kém | Coi đây là giả thuyết chưa được xác nhận; kiểm tra dữ liệu khám phá (người dùng không thấy nút, không hiểu giá trị, hay gặp lỗi luồng?) |
| Hành động tiếp theo | Giữ nguyên tính năng, chất thêm tính năng mới lên trên | Lặp lại (iterate), đổi hướng (pivot), hoặc gỡ/dừng đầu tư (stop/sunset) dựa trên ngưỡng dừng đã đặt trước |

Điều này khớp trực tiếp với **Scrum Guide 2020**:

- **Product Goal** là cam kết của Product Backlog, mô tả một trạng thái tương lai của sản phẩm (một outcome dài hạn) chứ không phải danh sách tính năng cố định.
- **Sprint Review** có mục đích kiểm tra **outcome** của Sprint (không chỉ đếm story point hay tick AC) và thảo luận tiến độ hướng tới Product Goal.
- Dựa trên phản hồi thực tế và dữ liệu mới, Product Backlog được **thích nghi (adapt)** để nắm bắt cơ hội mới hoặc đổi hướng kịp thời.

### 4. Funnel analysis và cạm bẫy khi bước OTP rơi mạnh

**Funnel (phễu chuyển đổi)** theo dõi một nhóm phiên (hoặc người dùng) đi qua chuỗi bước có thứ tự để hoàn tất mục tiêu. Mỗi bước cần tính đủ 4 con số *(giả định phễu tuần tự khép kín, mọi phiên ở bước `i` đều đã đi qua bước `i-1`)*:

1. **Step conversion rate (CVR theo bước):** `số ở bước i / số ở bước i-1`. Cho biết hiệu quả riêng của từng bước.
2. **Cumulative conversion rate (CVR tích lũy):** `số ở bước i / số ở bước 1`. Cho biết còn lại bao nhiêu phần trăm so với đầu phễu.
3. **Drop-off count:** `số ở bước i-1 - số ở bước i`. Rất quan trọng vì phần trăm rơi lớn ở bước nhỏ có thể mất ít người hơn phần trăm rơi vừa ở bước đầu.
4. **Share of total loss:** `drop-off của bước / tổng số người rơi toàn phễu`. Giúp ưu tiên bước gây thất thoát lớn nhất.

**Cạm bẫy phổ biến:** thấy tỷ lệ rơi ở bước OTP cao rồi kết luận ngay "OTP gây phiền, đề xuất bỏ OTP". Trước khi chạm tới chính sách bảo mật, BA/PO phải theo trình tự kiểm tra không phá hủy (non-destructive):

![OTP drop-off investigation flow before policy change](../../../assets/business-analysis-and-product-ownership-07-otp-dropoff-triage.png)
<!-- alt: Triage workflow starting from a sharp drop at the OTP step, checking tracking integrity first, segmenting the funnel, testing competing hypotheses (SMS delay, UX copy, user intent), fixing root causes before proposing authentication removal, and routing any policy change through Compliance and Risk review. -->

1. **Kiểm tra dữ liệu tracking trước:** event `otp_screen_viewed` và `transfer_succeeded` có bắn trùng, mất event ở một bản app mới, hoặc lệch múi giờ/phiên không?
2. **Phân tách theo segment:** tách theo nhà mạng (telco), hệ điều hành (iOS/Android), phiên bản app, loại người dùng (mới/cũ), khung giờ cao điểm và giá trị giao dịch. Trung bình toàn phễu thường giấu nguyên nhân tập trung ở một nhóm nhỏ.
3. **Liệt kê các giả thuyết cạnh tranh:**
   - **Độ trễ SMS của nhà mạng / timeout quá ngắn:** OTP về sau khi hết hạn 60 giây.
   - **Ma sát UX / auto-fill:** app không tự điền OTP từ SMS, bàn phím che nút Gửi lại, hoặc copy mơ hồ làm người dùng tưởng bị trừ tiền hai lần.
   - **Bất ngờ ở bước cuối (phí, tên người nhận, sai kỳ vọng):** màn hình xác nhận hiển thị phí giao dịch hoặc tên người nhận khác dự đoán nên khách bỏ ngang đúng lúc màn OTP mở ra.
   - **Môi trường thiết bị:** người dùng tắt thông báo SMS, hết sóng trong tầng hầm, hoặc đang dùng eSIM/SIM phụ trên máy khác.
4. **Rủi ro compliance và gian lận (đặc biệt trong fintech):** bỏ OTP không đơn thuần là quyết định UX. Trong bối cảnh pháp lý tại Việt Nam (theo **Thông tư 50/2024/TT-NHNN** có hiệu lực 01/01/2025 — thay thế Quyết định 2345/QĐ-NHNN đã bị bãi bỏ bởi Quyết định 2872/QĐ-NHNN từ 01/01/2025 — và được sửa đổi bởi **Thông tư 77/2025/TT-NHNN** hiệu lực 01/03/2026; cần xác nhận trực tiếp với Legal/Compliance trên bản văn hiệu lực hiện hành), giao dịch chuyển tiền/nạp ví cá nhân vượt ngưỡng 10 triệu VND/lần hoặc tổng cộng vượt 20 triệu VND/ngày (nhóm Loại C/D) bắt buộc kết hợp **OTP (hoặc chữ ký điện tử) và khớp đúng sinh trắc học**; riêng khi giao dịch lần đầu hoặc truy cập/giao dịch trên **thiết bị khác thiết bị gần nhất** phải kết hợp **SMS/Voice OTP và khớp đúng sinh trắc học**. (Lưu ý: nạp/rút ví điện tử qua tài khoản ngân hàng liên kết chính chủ ở mức <=10 triệu/lần và <=20 triệu/ngày không phải lặp lại sinh trắc học nếu đã xác thực chính chủ khi liên kết.) Dưới ngưỡng đó, Thông tư 50/2024/TT-NHNN vẫn đặt mức tối thiểu theo nhóm giao dịch (Loại A: mật khẩu/PIN; Loại B: OTP/Soft OTP/FIDO/sinh trắc học thiết bị). Nếu bỏ OTP diện rộng:
   - Nguy cơ **chiếm đoạt tài khoản (account takeover)** tăng vọt khi lộ mật khẩu hoặc mất máy chưa khóa.
   - Gánh nặng **bồi hoàn và tranh chấp pháp lý** đổ lên công ty khi không chứng minh được xác thực giao dịch.
   - Thiệt hại uy tín lớn hơn nhiều so với lượng chuyển đổi ngắn hạn tăng thêm.

Vì vậy, thứ tự đúng luôn là: **sửa tracking -> sửa lỗi kỹ thuật/nhà mạng -> cải thiện UX và Smart/Soft OTP -> chỉ bàn tới thay đổi chính sách xác thực theo mức rủi ro (step-up) khi có phê duyệt chính thức của Risk và Legal.**

## Ví dụ

### Ví dụ 1: Ba loại chỉ số cho chiến dịch QR của VZ Wallet

| Câu báo cáo | Phân loại | Vấn đề hoặc giá trị |
|---|---|---|
| "Quý 1 đạt 150.000 lượt tải app mới" | Vanity metric | Không biết bao nhiêu người KYC xong và có giao dịch thật |
| "Ra mắt tính năng Quét QR đúng ngày 31/03, pass 100% test case" | Output | Đã giao hàng, chưa chứng minh khách dùng hay có lợi ích |
| "Weekly Transacting Users (WTU) tăng từ 42.000 lên 48.000 trong 8 tuần" | North Star Metric | Phản ánh khách hàng nhận giá trị cốt lõi lặp lại hằng tuần |
| "Tỷ lệ giao dịch khiếu nại gian lận giữ dưới 0,05%" | Guardrail metric | Đảm bảo tăng trưởng không đánh đổi bằng rủi ro bảo mật |

### Ví dụ 2: Đọc nhanh một funnel chuyển tiền 5 bước (1 tuần, 10.000 phiên)

| Bước | Sự kiện (event) | Số phiên | Step CVR | Cum CVR | Rơi | Ghi chú |
|---|---|---:|---:|---:|---:|---|
| 1 | `transfer_home_viewed` | 10.000 | - | 100,00% | - | Đầu phễu |
| 2 | `recipient_entered` | 8.000 | 80,00% | 80,00% | 2.000 | Rơi 20,00% của bước |
| 3 | `amount_confirmed` | 6.400 | 80,00% | 64,00% | 1.600 | Rơi 20,00% của bước |
| 4 | `otp_screen_viewed` | 6.000 | 93,75% | 60,00% | 400 | Rơi 6,25% của bước |
| 5 | `transfer_succeeded` | 3.600 | 60,00% | 36,00% | 2.400 | Rơi 40,00% của bước |

Kiểm tra nhanh: tổng số phiên rơi = `2.000 + 1.600 + 400 + 2.400 = 6.400` (`10.000 - 3.600 = 6.400`). Bước 4 sang bước 5 chiếm **`2.400 / 6.400 = 37,5%`** tổng lượng thất thoát toàn phễu, dù nó nằm gần cuối nơi người dùng đã có ý định chuyển tiền rất cao.

### Ví dụ 3: Cạm bẫy kết luận vội ở bước OTP và cách sửa

- **Cách làm sai (bẫy):** PO nhìn thấy Step 4 sang Step 5 rơi 40% liền đồng ý đề xuất của Marketing: "Tắt OTP cho giao dịch nhỏ trong Sprint tới để kéo WTU tăng nhanh".
- **Hậu quả:** Tuần sau mới phát hiện 70% lượt rơi đến từ một nhà mạng bị chậm SMS 90 giây trong khi timeout của app chỉ đặt 60 giây. Việc tắt OTP không chỉ giải quyết sai bài toán mà còn mở lỗ hổng gian lận, phải rollback khẩn cấp sau cảnh báo của Risk.
- **Cách làm đúng:** Tách log theo nhà mạng và thời gian gửi/nhận SMS trước; mở rộng kiểm tra timeout/nút gửi lại có giới hạn; làm việc với vendor SMS để đổi tuyến (failover); song song khảo sát giải pháp Soft OTP trong app để vừa giảm ma sát vừa giữ tiêu chuẩn bảo mật.

## Lab

Lab dạng văn bản: đọc bối cảnh VZ Wallet, tự làm hết 6 bài rồi mới đối chiếu lời giải.

- Đề bài: [lab/exercise.md](lab/exercise.md)
- Lời giải: [lab/solution.md](lab/solution.md) (chỉ mở sau khi tự làm)
- Quiz: `python scripts/quiz.py 40-courses/business-analysis-and-product-ownership/07-product-metrics-roadmap/quiz.yml`

## Tóm tắt

- **North Star Metric** đo giá trị cốt lõi giao cho khách hàng và là leading indicator của tăng trưởng bền vững; khác với **vanity metric** (như lượt tải app) chỉ gây cảm giác an toàn giả.
- Ví điện tử thuộc **Transaction Game**: phân rã NSM thành các **Input Metrics** (Breadth, Depth, Frequency, Efficiency) để team tác động hằng ngày, và luôn đi kèm **guardrail metrics** (gian lận, lỗi giao dịch) để tránh Goodhart's Law.
- Roadmap theo **output** kết thúc ở việc giao tính năng; roadmap theo **outcome** gắn với thay đổi hành vi đo được, baseline, giả thuyết và tiêu chí dừng/đổi hướng, khớp với tinh thần Product Goal và Sprint Review trong Scrum Guide 2020.
- Khi đọc **funnel**, luôn tính cả Step CVR, Cumulative CVR, Drop-off count và tỷ trọng thất thoát; luôn tách segment trước khi kết luận nguyên nhân.
- Rơi mạnh ở bước **OTP** đòi hỏi kiểm tra tracking, tách segment (nhà mạng, OS, thiết bị) và kiểm chứng giả thuyết UX/độ trễ trước; mọi đề xuất thay đổi chính sách xác thực đều phải đi qua Risk/Legal vì rủi ro compliance và gian lận.

## Tự đúc kết vào hub note

Mở [hub note](../../../10-knowledge/project-management/business-analysis-and-product-ownership.md), mục `### 7. Product metrics và roadmap: North Star, funnel, outcome`, và tự trả lời bằng lời của bạn (không chép lại bài này):

- North Star Metric khác vanity metric như số lượt tải app ở điểm nào? Chọn North Star cho một ví điện tử thế nào?
- Tính năng giao đúng hạn, đủ AC nhưng không ai dùng: roadmap theo output và roadmap theo outcome xử lý tình huống này khác nhau ra sao?
- Funnel chuyển tiền rơi mạnh ở bước OTP: cần kiểm tra những giả thuyết nào trước khi đề xuất bỏ bước đó, và rủi ro compliance là gì?
