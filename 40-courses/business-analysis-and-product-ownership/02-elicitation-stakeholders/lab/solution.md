# Lời giải Lab 02: Elicitation và quản lý stakeholder

Nhiều bài (đặc biệt Bài 2, 3, 4, 5) không có một câu chữ duy nhất. Lời giải dưới đây là chuẩn tham khảo hợp lý và chặt chẽ; đáp án khác vẫn đúng nếu nhất quán về lý do và tuân thủ các nguyên tắc trong bài học.

## Bài 1: Chọn kỹ thuật elicitation theo tình huống

| Tình huống | Kỹ thuật chính | Lý do | Kỹ thuật dễ nhầm / Cảnh báo |
|---|---|---|---|
| 1. Mới nhận dự án, cần nắm quy định/mã lỗi cũ | `Document Analysis` | Có sẵn tài liệu chuẩn, đọc trước giúp không hỏi lại điều đã viết và đặt câu hỏi sâu hơn | Đặt `Workshop` ngay từ đầu sẽ lãng phí giờ của mọi người vào việc đọc lại chính sách |
| 2. CSKH lách 3 màn hình và ghi tay | `Observation` | Xem thao tác thật giúp lộ ra workaround mà người dùng xem là bình thường nên không kể ra | `Survey` hoặc hỏi miệng chung chung trong họp dễ ra câu "thao tác bình thường" |
| 3. Hỏi 5.000 người dùng lý do chưa thử QR | `Survey` | Số đông phân tán, cần tín hiệu định lượng nhanh theo nhóm lý do | `Interview` 5.000 người không khả thi; interview chỉ hợp làm mẫu nhỏ để thiết kế câu hỏi survey hoặc đào sâu sau đó |
| 4. Lịch sử 2 vụ gian lận nhạy cảm | `Interview` | 1-1 giữ bảo mật, tạo an toàn tâm lý để SME chia sẻ thẳng nguyên nhân và lỗ hổng | `Workshop` đông người khiến người trong cuộc né tránh, không nói thật |
| 5. Chốt quy trình timeout giữa 4 bên | `Workshop` | Các bên đã được hỏi riêng; cần đồng thuận trên cùng một luồng và gỡ mâu thuẫn ngay tại chỗ | Nếu tiếp tục `Interview` riêng lẻ từng bên, bạn sẽ nhận 4 quy trình khác nhau |
| 6. Sponsor chỉ rảnh 20 phút | `Interview` | Chuẩn bị trước câu hỏi sắc gọn để lấy quyết định/ưu tiên từ lãnh đạo bận rộn | Kéo Sponsor vào workshop dài 2 tiếng dễ bị hủy lịch hoặc lạc đề |
| 7. Kiểm chứng ghi chép vs chính sách | `Document Analysis` (hoặc confirm/review kết hợp) | Đối chiếu trực tiếp lời kể với văn bản chính sách hiện hành để bắt lệch | Tin luôn biên bản phỏng vấn mà không đối chiếu nguồn gốc (bỏ bước Confirm Elicitation Results) |
| 8. Quét QR mờ/chói sáng tại cửa hàng nhỏ | `Observation` | Môi trường thực tế tạo ra điều kiện lỗi (ánh sáng, góc quét, tốc độ mạng) khó tưởng tượng đủ trong phòng họp | `Document Analysis` không mô tả được hành vi thực tế của người bán và người mua ngoài quầy |

**Lỗi hay gặp:**
- Dùng `Workshop` cho mọi thứ, kể cả khi chưa đọc tài liệu nền hoặc khi vấn đề nhạy cảm.
- Bỏ qua `Observation` cho nhóm vận hành/CSKH và người dùng hiện trường.

## Bài 2: Bóc tách giải pháp ra nhu cầu gốc

| # | Phần là solution / giả định | 3 câu hỏi mở đào ra need | Nhu cầu gốc (need) & ràng buộc tiềm ẩn |
|---|---|---|---|
| 1 | Nút tròn màu cam, vị trí thanh dưới, "bỏ màn hình xác nhận tên" | (a) Hiện tại khách mất bao lâu từ lúc mở app tới lúc hoàn tất quét QR và rớt nhiều nhất ở bước nào? (b) Chuyện gì xảy ra nếu khách chuyển nhầm cho người nhận? (c) Với giao dịch mức nào thì việc xác nhận tên là không thể bỏ? | Cần bắt đầu và hoàn tất chuyển QR thật nhanh khi đứng ở quầy thanh toán, đồng thời **vẫn tránh chuyển nhầm**. Ràng buộc tiềm ẩn: trách nhiệm bồi hoàn/khiếu nại khi chuyển nhầm và quy định hiển thị thông tin người nhận |
| 2 | "Nút xuất Excel 25 cột mỗi sáng" | (a) Anh/chị dùng file Excel đó để trả lời những câu hỏi cụ thể nào? (b) Trong 25 cột đó, cột nào thực sự được lọc/tính toán mỗi ngày? (c) Nếu không có file lúc 8h sáng thì công việc nào bị chặn? | CSKH cần phát hiện bất thường và đối chiếu khiếu nại nhanh vào đầu ca mà không phải gõ tra từng giao dịch. (Có thể dashboard cảnh báo hoặc báo cáo tự động 8 cột đã đủ giải quyết thay vì xuất Excel thủ công 25 cột) |
| 3 | "OTP 6 số qua SMS cho mọi giao dịch dù 10.000đ" | (a) Rủi ro gian lận cụ thể nào đang xảy ra mạnh nhất (chiếm tài khoản, giao dịch lạ, số tiền lớn)? (b) Tổn thất và tần suất của nhóm giao dịch dưới 1 triệu khác gì nhóm trên 1 triệu? (c) Quy định bắt buộc nào yêu cầu chính xác kênh SMS OTP? | Cần xác thực đúng chủ tài khoản tương xứng với mức rủi ro giao dịch và đáp ứng quy định. Ràng buộc tiềm ẩn: phân biệt rõ **quy định pháp luật** với **chính sách nội bộ cũ** có thể xem xét cập nhật |
| 4 | "Gửi tin nhắn Zalo tự động mỗi khi có giao dịch lỗi" | (a) Mức độ nghiêm trọng nào khiến đội trực cần hành động ngay trong 5 phút? (b) Một ngày có bao nhiêu giao dịch lỗi lẻ tẻ (ví dụ khách nhập sai PIN)? (c) Hiện tại ai chịu trách nhiệm nhận và xử lý khi cảnh báo kêu? | Ops cần biết sớm sự cố hệ thống/ngưỡng lỗi bất thường để can thiệp kịp thời mà không bị "lờn cảnh báo" (alert fatigue). Ràng buộc tiềm ẩn: bảo mật dữ liệu (không gửi PII nhạy cảm qua Zalo cá nhân) |
| 5 | "Khỏi cần màn hình chờ, gọi thẳng API là xong" | (a) Khi mạng chậm hoặc lõi giao dịch timeout sau 10 giây, API trả về trạng thái gì? (b) Làm sao phân biệt "chưa trừ tiền" với "đã trừ nhưng chưa nhận phản hồi"? (c) Nếu khách bấm nút chuyển lại lần 2 thì vendor xử lý trùng ra sao? | Cần đảm bảo khách hàng và hệ thống biết chính xác trạng thái giao dịch (không trừ tiền 2 lần, không gây hoang mang). Ràng buộc tiềm ẩn: SLA phản hồi của vendor và cơ chế idempotency |

**Lỗi hay gặp:**
- Đặt câu hỏi đóng/dẫn dắt ("Thế em thay bằng sinh trắc học nhé?", "Mình giảm còn 5 cột được không?").
- Bác bỏ thẳng giải pháp của stakeholder thay vì ghi nhận làm ý tưởng tham khảo rồi đào về need.

## Bài 3: Bản đồ Power/Interest và bảng RACI cho xung đột OTP

### Phần A: Power/Interest Grid (trong ngữ cảnh quyết định cơ chế OTP)

| Ô | Stakeholder | Chiến lược tương tác |
|---|---|---|
| High Power, High Interest (Manage Closely) | **Risk / Compliance**, **Product Owner** | Tham gia sát, trao đổi hai chiều thường xuyên, cùng rà Decision Brief; Risk giữ ngưỡng tuân thủ, PO chịu trách nhiệm giá trị sản phẩm và backlog |
| High Power, High Interest (hoặc High Power, Low Interest tùy mức độ sát sao) | **Ban điều hành / Sponsor** | Nếu tài trợ trực tiếp dự án QR thì quản lý sát khi chạm KPI lớn; nếu bận thì Keep Satisfied và chỉ leo thang khi cần duyệt ngoại lệ khẩu vị rủi ro hoặc ngân sách |
| High Power, Low Interest (Keep Satisfied) hoặc High Power, High Interest | **Tech / Vendor lõi giao dịch** | Quan tâm chính tới độ ổn định/hợp đồng, nhưng nắm khả năng chặn kỹ thuật (khả năng hỗ trợ in-app OTP, sinh trắc học, SLA). Đưa thông tin ràng buộc kỹ thuật sớm |
| Low Power, High Interest (Keep Informed) | **Marketing**, **CSKH**, **Operations**, **Người dùng cá nhân** | Marketing rất quan tâm đến tỷ lệ chuyển đổi và friction (nên mời đóng góp số liệu phễu và ý tưởng UX, giải thích rõ ràng buộc tuân thủ). CSKH, Operations, Người dùng chịu tác động trực tiếp hằng ngày; thu thập trải nghiệm thật và cập nhật trước go-live để không bị động |
| Low Power, Low Interest (Monitor) | *(không có nhóm lõi nào trong quyết định OTP này)* | Cả 7–8 nhóm được liệt kê đều bị ảnh hưởng trực tiếp hoặc có quyền chặn đối với cơ chế xác thực giao dịch; các phòng ban gián tiếp (ví dụ HR, Hành chính) mới nằm ở ô này |

### Phần B: Bảng RACI tham khảo

| Việc / Quyết định | Sponsor | PO | BA | Risk | Marketing | Tech | CSKH |
|---|---|---|---|---|---|---|---|
| 1. Ngưỡng rủi ro và yêu cầu xác thực tối thiểu | I | C | R | **A** | I | C | I |
| 2. Soạn Decision Brief | I | **A** | R | C | C | C | C |
| 3. Chọn phương án sản phẩm trong vùng tuân thủ | I | **A** | R | C | C | C | I |
| 4. Duyệt ngoại lệ dưới ngưỡng chính sách hiện hành | **A** | R | C | C | I | I | I |
| 5. Hướng dẫn xử lý khiếu nại xác thực lỗi | I | I | R | C | I | C | **A** |

*(Ghi chú: dòng 5 cũng hợp lý nếu Ops/CSKH Lead giữ `A`, BA/CSKH phối hợp `R`.)*

**Kiểm tra nguyên tắc:**
- Mỗi dòng có **đúng một `A`**.
- Mỗi dòng có **ít nhất một `R`** (`A` có thể kiêm `R` trong team nhỏ).
- **Trả lời câu hỏi phụ:** Nếu cả `PO = A` và `Risk = A` ở dòng 3, hai bên có thể phủ quyết lẫn nhau không hồi kết, cuộc họp thành tranh cãi quyền lực và đội dev bị kẹt không biết làm theo ai. Cách đúng là tách rõ: Risk là `A` cho **ràng buộc tuân thủ tối thiểu** (dòng 1), còn PO là `A` cho **lựa chọn phương án sản phẩm bên trong vùng tuân thủ đó** (dòng 3, đúng tinh thần Scrum Guide 2020: PO là một người duy nhất chịu trách nhiệm cuối cho Product Backlog).

**Lỗi hay gặp:**
- Gán `A = BA` cho quyết định chọn phương án sản phẩm hoặc chính sách rủi ro (BA là người phân tích/soạn đề xuất `R`, không giữ quyền `A` thay PO hay Risk).
- Đánh `C` cho tất cả mọi người ở mọi dòng làm chậm quyết định.

## Bài 4: Soạn Decision Brief cho bài toán Risk vs Marketing

### 1. Bối cảnh và vấn đề
- Mỗi tháng có `200,000` giao dịch P2P/QR chạm bước OTP (`~100 tỷ VND` GMV thử giao dịch).
- Hiện bắt buộc SMS OTP cho mọi giao dịch: tỷ lệ bỏ ngang `18%` (`36,000` GD/tháng), trong đó `6%` do SMS chậm/không tới, `8%` ngại thao tác, `4%` chưa rõ lý do.
- Chi phí SMS OTP là `69 triệu VND`/tháng (`200,000 × 345 VND`). Fraud loss hiện tại trên `82 tỷ VND` GMV hoàn tất là `0.02%` (`~16.4 triệu VND`/tháng).

### 2. Ràng buộc cứng vs giả định
- **Ràng buộc cứng (theo giả định của case):** Chính sách Compliance nội bộ yêu cầu xác thực mạnh (OTP hoặc sinh trắc học đã liên kết thiết bị) với mọi giao dịch `>= 1,000,000 VND`, thiết bị mới, hoặc tổng chuyển ngày `> 5,000,000 VND`.
- **Giả định chưa kiểm chứng:** Mức giảm drop-off thực tế khi thay SMS OTP cho nhóm `< 1,000,000 VND` chưa được đo qua A/B test; con số `4%` bỏ ngang chưa rõ lý do có thể chứa lỗi kỹ thuật khác (mạng, crash app).

### 3. Nhu cầu gốc của hai bên
- **Risk/Compliance:** Xác thực đúng chủ tài khoản, giữ tỷ lệ gian lận trong khẩu vị rủi ro của công ty và đáp ứng chính sách xác thực mạnh cho giao dịch rủi ro cao.
- **Marketing:** Giảm ma sát ở luồng thanh toán nhỏ, lặp lại hằng ngày để giảm bỏ ngang và tăng tần suất dùng ví.

### 4. So sánh 3 phương án

| Tiêu chí | A: Giữ SMS OTP mọi giao dịch | B: Bỏ OTP mọi giao dịch | C: Risk-based step-up auth |
|---|---|---|---|
| Tuân thủ chính sách | Đạt | **Không đạt** (vi phạm ngưỡng `>= 1M` và thiết bị mới) | Đạt (nếu Compliance chấp nhận sinh trắc học / xác thực thiết bị tin cậy cho nhóm `20%` và cơ chế nhẹ cho nhóm `80%`) |
| Chi phí SMS / tháng | `69.0 triệu VND` | `0 VND` | `~13.8 triệu VND` (`40,000 × 345 VND`, giảm `55.2 triệu VND`/tháng nếu 80% nhóm nhỏ không dùng SMS) |
| Rủi ro gian lận | Thấp (mốc nền `0.02%`, `~16.4 triệu VND`/tháng) | Rất cao (mất lớp bảo vệ cả với giao dịch lớn và chiếm phiên đăng nhập; chưa tính rủi ro pháp lý/uy tín) | Trung bình-thấp (cần pilot kiểm soát vì giao dịch nhỏ vẫn có thể bị rút nhiều lần nếu thiếu hạn mức ngày/tần suất) |
| Tác động UX / drop-off | Kém (`18%` bỏ ngang hiện tại) | Tốt nhất ngắn hạn, nhưng có thể mất lòng tin người dùng nếu xảy ra mất tiền | Tốt ở `80%` giao dịch nhỏ; nhóm `20%` vẫn có ma sát nhưng có thể giảm phần SMS chậm nếu hỗ trợ in-app OTP/sinh trắc học |
| Công sức kỹ thuật | Thấp nhất (không đổi) | Thấp nhưng không hợp lệ | Trung bình-cao (cần rule engine hạn mức/thiết bị tin cậy, luồng fallback khi sinh trắc học lỗi) |

### 5. Đề xuất + chỉ số theo dõi + điều kiện dừng
- **Đề xuất:** Chọn **Phương án C (Risk-based step-up auth)** triển khai dạng **pilot có kiểm soát** (ví dụ 10-20% lưu lượng đủ điều kiện trong 2-4 tuần), không chọn A (mất doanh thu/chi phí SMS cao) và **loại bỏ B** (vi phạm chính sách).
- **Chỉ số theo dõi (guardrails & success metrics):**
  - Tỷ lệ hoàn tất giao dịch ở nhóm `< 1M` thiết bị quen (mục tiêu cải thiện phần `6% + 8%` bị cản do SMS/nhập mã).
  - Tỷ lệ gian lận (fraud loss % GMV) và số ticket khiếu nại chiếm tài khoản/chuyển nhầm.
  - Chi phí SMS thực tế/giao dịch hoàn tất.
- **Điều kiện dừng/rollback:** Nếu fraud loss trên nhóm pilot vượt ngưỡng cho phép của Risk (ví dụ > 2 lần mức nền `0.02%` hoặc chạm ngưỡng cảnh báo tuần do Risk đặt trước), lập tức bật lại OTP bắt buộc qua feature flag.

### 6. Người duyệt và 2 câu hỏi dữ liệu còn thiếu
- **Người duyệt (`A`):** Risk/Compliance duyệt **mẫu xác thực hợp lệ** cho nhóm `80%` và ngưỡng rollback; **PO** giữ `A` chọn phương án C và đưa vào roadmap/backlog. (Nếu muốn bỏ hẳn xác thực cho cả nhóm `20%` thì cần Sponsor ký duyệt ngoại lệ, không khuyến nghị.)
- **2 câu hỏi dữ liệu còn thiếu:**
  1. Trong `18%` drop-off, bao nhiêu % thuộc nhóm `< 1M` thiết bị quen và bao nhiêu % thuộc nhóm `>= 1M`? (Vì nếu drop-off tập trung ở nhóm lớn thì miễn cho nhóm nhỏ không giải quyết hết.)
  2. Tỷ lệ người dùng đang dùng thiết bị hỗ trợ/đã bật sinh trắc học là bao nhiêu, và vendor lõi có hỗ trợ in-app OTP/push token không?

**Lỗi hay gặp:**
- Tính sai chi phí SMS phương án C (quên hệ số gửi lại `1.15` tin/giao dịch).
- Không ghi rõ đâu là **số đo hiện tại** và đâu là **giả thuyết cần pilot**.
- Kết luận mơ hồ kiểu "hai bên tự bàn chọn" mà không có đề xuất và điều kiện rollback.

## Bài 5: Thiết kế agenda workshop 60 phút và quy tắc xử lý xung đột

### 1. Pre-read (gửi trước tối thiểu 24 giờ)
- Mục tiêu buổi họp và quyết định duy nhất cần đạt (chốt hướng xác thực và phạm vi ngoại lệ lõi cho QR transfer; **không** vẽ UI chi tiết trong buổi này).
- Bản tóm tắt Decision Brief (1 trang, kèm số liệu drop-off, chi phí SMS, fraud loss từ Bài 4).
- Văn bản chính sách Compliance về hạn mức và xác thực mạnh (để mọi bên đọc trước ràng buộc cứng).
- Danh sách 3-4 câu hỏi mở kỹ thuật gửi trước cho Tech/Vendor chuẩn bị thông tin trả lời.

### 2. Agenda 60 phút

| Khung giờ | Thời lượng | Mục tiêu | Chủ trì / Nói chính | Đầu ra (Output) |
|---|---|---|---|---|
| 00-05' | 5' | Chốt mục tiêu, ground rules và quyền quyết định (RACI) | BA | Mọi người đồng ý mục tiêu và vai trò `A/C` |
| 05-15' | 10' | Rà số liệu nền, ràng buộc cứng và câu hỏi mở đã chuẩn bị | BA, Risk (phần chính sách) | Danh sách ràng buộc bắt buộc được cả phòng xác nhận |
| 15-35' | 20' | Đánh giá 3 phương án (A/B/C) và luồng ngoại lệ chính (OTP chậm, thiết bị mới, QR timeout) | Tất cả (`C`), BA ghi nhận | Bảng ưu/nhược, rủi ro, chi phí cập nhật trên cùng một bảng |
| 35-50' | 15' | Gỡ điểm kẹt chính, chọn hướng đề xuất và tiêu chí pilot/rollback | PO giữ `A` cho phương án sản phẩm; Risk giữ `A` riêng cho ngưỡng rủi ro và điều kiện rollback | Quyết định hướng đi hoặc danh sách điểm cần leo thang |
| 50-60' | 10' | Chốt câu hỏi mở còn lại, action items (ai làm, hạn nào) và đọc lại kết luận | BA | Biên bản xác nhận ngay cuối buổi (Confirm Results sơ bộ) |

### 3. Bốn ground rules
1. **Nói bằng dữ liệu và nhu cầu, không công kích cá nhân:** mỗi đề xuất phải gắn với con số hoặc quy định cụ thể.
2. **Tôn trọng timebox và parking lot:** ý kiến ngoài phạm vi buổi họp (ví dụ màu nút, chương trình khuyến mãi) ghi vào Parking Lot để bàn riêng.
3. **Mọi bên đều được nói trước khi chốt:** người điều phối chủ động hỏi nhóm ít nói (CSKH, Ops) trước khi chuyển sang ra quyết định.
4. **Quyết định theo thẩm quyền RACI đã thống nhất:** đồng thuận tốt, nhưng khi không thống nhất 100% thì quyết định thuộc đúng một `A` (sau khi đã nghe đủ các bên `C`).

### 4. Cách xử lý tình huống phút 35
- **Với tranh luận vòng vo "OTP chậm lỗi tại ai":** Dừng lại một nhịp, đưa lên bảng mục tiêu chung: *"Chuyện lỗi tại nhà mạng hay khách không đổi được sự thật là 6% giao dịch đang rơi ở đây. Mình ghi điểm kiểm tra tỷ lệ trễ SMS theo nhà mạng vào Parking Lot để Tech kiểm tra, còn trong 15 phút tới mình chốt phương án dự phòng khi SMS trễ (ví dụ in-app OTP/sinh trắc học)."*
- **Với câu nói chen ngang của sếp ("Làm giống đối thủ đi cho lẹ"):** Không gạt phăng cũng không gật đầu làm luôn. Trả lời tôn trọng nhưng giữ kỷ luật: *"Cảm ơn anh, ý tưởng giống đối thủ (đang miễn OTP cho khoản nhỏ) rất đáng cân nhắc và đã nằm trong Phương án C. Điểm khác là bên mình cần xác nhận lại ngưỡng Compliance của VZ Wallet và giới hạn API vendor trước khi chốt. Mình xin thêm 5 phút cuối buổi tóm tắt điều kiện để anh nắm hoặc mình hẹn 15 phút chốt riêng phần ngoại lệ rủi ro nếu cần."*

**Lỗi hay gặp:**
- Chia agenda không cộng đúng 60 phút, hoặc thiếu thời gian chốt action items ở cuối.
- Để sếp ghé ngang bẻ lái quyết định ngay giữa buổi mà không ghi nhận điều kiện rủi ro hay ràng buộc.

## Bài 6: Đánh giá elicitation đã đủ để viết đặc tả chưa?

### 1. Kết luận: **NO-GO**
Chưa đủ điều kiện bắt đầu viết đặc tả chi tiết (specification). Có quá nhiều điểm mơ hồ, mâu thuẫn trực tiếp và rủi ro bị làm lại ngay ở phần lõi (phí, hạn mức, khả năng vendor, trạng thái log/đối soát).

### 2. Phân tích từng dòng (1-8)

| Dòng | Tiêu chí sẵn sàng bị vi phạm | Vấn đề cụ thể |
|---|---|---|
| 1 | Chưa bóc tách need khỏi solution | "Nút tròn màu cam góc dưới" là giải pháp UI; cần ghi nhu cầu gốc (bắt đầu quét QR nhanh) để thiết kế chọn cách tốt nhất |
| 2 | Chưa xác nhận với đúng người có thẩm quyền (`Confirm Results`) | Sponsor "nhắc miệng ở hành lang" chưa phải quyết định chính thức; Finance chưa kiểm tra chi phí/phí |
| 3 | Câu hỏi mở chặn phần lõi (`TBD` nguy hiểm) | Hạn mức chuyển QR/ngày quyết định cả rule engine lẫn luồng OTP; không thể đoán "chắc giống P2P" |
| 4 | Thiếu NFR đo được | "Tải nhanh và chạy ổn định" không kiểm thử được; cần SLA cụ thể (thời gian phản hồi, TPS giờ cao điểm) |
| 5 | Chưa đối chiếu tài liệu/kỹ thuật (`Confirm Results`) | "Hình như vendor hỗ trợ QR động" chưa kiểm chứng bằng tài liệu API hay môi trường sandbox |
| 6 | **Mâu thuẫn chưa xử lý** | CSKH cần tra 24 giờ gần nhất, nhưng Ops nói log chi tiết giao dịch lỗi chỉ giữ 1 giờ (mất khả năng tra soát) |
| 7 | Thiếu luồng ngoại lệ (edge cases) | QR hết hạn, QR bị sửa số tiền, QR liên ngân hàng/ví khác là ranh giới phạm vi (in/out of scope) chưa chốt |
| 8 | Thiếu Transition requirement & Ops | Không có thông báo khách hàng, đối soát cuối ngày của Ops, hay đào tạo CSKH trước go-live |

### 3. Ba khoảng trống chặn (blocking gaps) cần đóng trước tiên

1. **Gap 1 - Khả năng API vendor & ranh giới QR (dòng 5 & dòng 7):**
   - *Hỏi ai:* Tech Lead và đại diện kỹ thuật của Vendor.
   - *Kỹ thuật:* `Document Analysis` (đọc tài liệu API/sandbox) + `Interview` kỹ thuật ngắn.
   - *Đầu ra để coi là xong:* Tài liệu xác nhận vendor hỗ trợ QR tĩnh/động/liên ví hay không, kèm mẫu request/response và mã lỗi (QR hết hạn, sai số tiền, timeout).
2. **Gap 2 - Mâu thuẫn lưu log giao dịch lỗi 1h vs 24h (dòng 6):**
   - *Hỏi ai:* CSKH, Operations và Tech (Data/Infra).
   - *Kỹ thuật:* `Workshop` ngắn 30 phút (hoặc buổi Confirm Results 3 bên).
   - *Đầu ra để coi là xong:* Quyết định bằng văn bản về thời hạn lưu log/trạng thái giao dịch (tối thiểu đáp ứng nhu cầu tra cứu 24h của CSKH và yêu cầu lưu vết kiểm toán), có ước lượng chi phí/cách làm.
3. **Gap 3 - Hạn mức QR và chính sách phí/người chịu phí (dòng 2 & dòng 3):**
   - *Hỏi ai:* Risk/Compliance (hạn mức), Finance và Sponsor/PO (phí).
   - *Kỹ thuật:* `Interview` ngắn hoặc gửi bản `Confirm Elicitation Results` bằng email/ticket cần duyệt.
   - *Đầu ra để coi là xong:* Bảng hạn mức QR được Risk ký duyệt (theo giao dịch, ngày, hạng tài khoản) và quyết định chính thức về phí từ người có thẩm quyền (`A`).

**Lỗi hay gặp:**
- Đánh giá **Go** vì nghĩ "có 8 gạch đầu dòng cũng nhiều rồi, vừa viết spec vừa hỏi tiếp". Viết spec khi hạn mức, phí, log và phạm vi QR liên ví còn mở sẽ làm dev và tester phải viết lại nhiều lần.
- Không chỉ rõ **kỹ thuật + người chịu trách nhiệm + đầu ra cụ thể** khi lập kế hoạch đóng gap.
