# Lời giải Lab 07: Product metrics và roadmap

Các bài 2, 3, 5 và 6 không có một đáp án duy nhất. Lời giải dưới đây là chuẩn tham khảo chặt chẽ theo lý thuyết bài học; phương án khác vẫn đạt nếu định nghĩa đo được, nhất quán và giữ đúng nguyên tắc an toàn dữ liệu/compliance.

## Bài 1: Phân loại 8 metric của VZ Wallet

| # | Chỉ số | Phân loại | Lý do |
|---|---|---|---|
| 1 | Tổng lượt tải app cộng dồn | Vanity | Chỉ tăng theo thời gian và quảng cáo; không chứng minh người dùng kích hoạt hay giao dịch |
| 2 | Số story QR deploy trong Sprint 12 | Output | Đo khối lượng việc team đã giao, chưa đo thay đổi hành vi người dùng |
| 3 | Weekly Transacting Users (WTU) | North Star | Phản ánh giá trị cốt lõi (giao dịch hoàn tất) lặp lại theo tuần và là leading indicator cho retention/doanh thu |
| 4 | Tỷ lệ gian lận / chargeback | Guardrail | Hàng rào bảo vệ chất lượng và rủi ro khi team tối ưu tốc độ hoặc số lượng giao dịch |
| 5 | Thời gian nhận SMS OTP (p95, giây) | Input | Biến vận hành/hiệu quả (nhóm Efficiency) có thể tác động trực tiếp để nâng CVR bước OTP (cũng có thể dùng như metric kỹ thuật cảnh báo nếu vượt SLA) |
| 6 | Tỷ lệ user mới giao dịch đầu tiên trong 7 ngày | Input | Đo chiều Breadth (độ rộng kích hoạt), tác động trực tiếp tới WTU |
| 7 | Số chiến dịch push notification gửi trong tháng | Output | Đo hoạt động của team Marketing, không đo phản hồi hay giá trị người dùng nhận được |
| 8 | Tỷ lệ giao dịch lỗi / `timeout/unknown` | Guardrail | Hàng rào bảo vệ độ tin cậy hệ thống; không được phép đánh đổi để chạy theo tốc độ ra mắt |

Lỗi hay gặp:

- Xếp câu 5 vào Guardrail: độ trễ SMS OTP tác động trực tiếp đến chuyển đổi bước OTP, nên thường theo dõi như Input/diagnostic metric cho Efficiency. (Lưu ý: nếu team đặt SLA cứng ví dụ `p95 <= 10s` như điều kiện bảo vệ trải nghiệm tối thiểu thì lập luận Guardrail phụ vẫn chấp nhận được nếu nêu rõ vai trò.)
- Xếp câu 3 vào Vanity: WTU gắn với giao dịch **thành công** thật, không phải mở app hay tải app.

## Bài 2: Thiết kế cây North Star Metric cho VZ Wallet

**North Star Metric (NSM):**

- **Tên:** Weekly Transacting Users (WTU)
- **Định nghĩa:** Số tài khoản đã xác minh (unique user ID) thực hiện **thành công ít nhất 1 giao dịch P2P hoặc QR hợp lệ** (loại trừ giao dịch hoàn tiền ngay/tự chuyển bất thường) trong tuần lịch (thứ Hai đến Chủ nhật).
- **Công thức:** `COUNT(DISTINCT user_id)` với `tx_status = 'succeeded'` và `tx_type IN ('p2p', 'qr')` trong tuần.
- **Chu kỳ theo dõi:** hằng tuần (xem xu hướng 4 tuần trượt để bớt nhiễu ngày lễ).
- **Owner:** Product Lead / PO toàn mảng ví (phối hợp các squad).

**4 Input Metrics (theo 4 chiều Amplitude):**

| Chiều | Input Metric | Công thức tính | Chu kỳ | Owner |
|---|---|---|---|---|
| Breadth | Activated New Users (7d) | `Số user mới có >=1 tx thành công trong 7 ngày sau đăng ký / Tổng user đăng ký mới` | Hằng tuần (theo cohort) | Growth / Onboarding squad |
| Depth | Feature Breadth per WTU | `Tổng số loại giao dịch khác nhau (P2P SĐT, QR, hóa đơn) của nhóm WTU / Số WTU` | Hằng tháng | Core Product / PO |
| Frequency | Successful Tx per WTU | `Tổng giao dịch thành công trong tuần / Số WTU trong tuần` | Hằng tuần | Retention / Engagement squad |
| Efficiency | Transfer Funnel CVR | `Số phiên transfer_succeeded / Số phiên home_transfer_clicked` | Hằng ngày / tuần | Transfer & Payments squad |

**2 Guardrail Metrics:**

| Guardrail Metric | Công thức tính | Ngưỡng cảnh báo (giả định) | Chu kỳ | Owner |
|---|---|---|---|---|
| Fraud / Chargeback Rate | `Giá trị (hoặc số) giao dịch bị xác nhận gian lận hoặc chargeback / Tổng giao dịch thành công` | `< 0,05%` số giao dịch (vượt ngưỡng thì dừng rollout và họp khẩn) | Hằng ngày / tuần | Risk & Fraud |
| Failed / Timeout Tx Rate | `Số giao dịch lỗi hệ thống hoặc timeout/unknown sau 60s / Tổng lệnh chuyển tiền đã gửi sang lõi` | `< 0,50%` (riêng `unknown` tồn > 15 phút cảnh báo ngay) | Theo giờ / ngày | Engineering / SRE |

## Bài 3: Viết lại roadmap từ output sang outcome

*(Các con số baseline và mục tiêu trong lời giải là giả định phục vụ thực hành.)*

### 1. Từ "Ra mắt tính năng chuyển tiền bằng QR trong Q1"
- **Problem:** Người dùng phải xin số điện thoại/nhập tay khi đứng trước người nhận tại quán ăn hoặc chợ, dễ nhầm và mất nhiều thao tác.
- **Target metric & baseline:** Thời gian trung vị (median) từ lúc mở màn chuyển tiền đến khi sang bước xác nhận người nhận giảm từ 35 giây (giả định) xuống dưới 15 giây; tỷ lệ giao dịch nhầm/hủy do sai người nhận giảm 30%.
- **Hypothesis:** Cho phép quét mã chuẩn QR thay vì gõ tay sẽ giảm lỗi nhập liệu và tăng tần suất giao dịch tại điểm bán.
- **Experiment / Scope:** Ra mắt bản tối giản hỗ trợ quét QR tĩnh của 1 chuẩn phổ biến cho 10% người dùng (hoặc 1 thành phố) trong 2 tuần; theo dõi funnel quét QR so với nhập SĐT.
- **Stop / Pivot criteria:** Nếu sau 4 tuần mở rộng, <15% WTU dùng QR ít nhất 1 lần hoặc tỷ lệ lỗi quét >10%, dừng đầu tư tính năng QR mở rộng và quay lại kiểm tra vị trí nút/chất lượng camera/mạng.

### 2. Từ "Gửi 5 chiến dịch push notification/tháng"
- **Problem:** Nhóm người dùng đã đăng ký xong (hoặc giao dịch 1 lần) không quay lại chuyển tiền trong 14 ngày tiếp theo.
- **Target metric & baseline:** Tỷ lệ người dùng ngủ đông (không giao dịch 14 ngày) thực hiện lại ít nhất 1 giao dịch trong 7 ngày sau thông báo tăng từ 3% (giả định) lên 6%; đồng thời tỷ lệ tắt thông báo (opt-out) giữ `< 1,5%`.
- **Hypothesis:** Nhắc nhở đúng ngữ cảnh (ví dụ hóa đơn định kỳ/nhóm bạn hay chuyển) sẽ kéo người dùng quay lại tốt hơn push đại trà.
- **Experiment / Scope:** Thử nghiệm A/B 1 thông báo cá nhân hóa theo ngữ cảnh trên nhóm nhỏ 10.000 user so với nhóm không gửi (holdout group).
- **Stop / Pivot criteria:** Nếu độ chênh chuyển đổi so với holdout `< 0,5` điểm phần trăm hoặc tỷ lệ tắt thông báo/gỡ app vượt 2%, dừng chiến dịch push kiểu nhắc đại trà.

### 3. Từ "Thiết kế lại giao diện màn hình nhập OTP"
- **Problem:** Người dùng mất nhiều thời gian hoặc bỏ ngang tại bước xác thực OTP trên điện thoại.
- **Target metric & baseline:** Step CVR bước 4 sang bước 5 tăng từ 60% (giả định) lên tối thiểu 72%; thời gian trung vị hoàn tất màn OTP giảm từ 28 giây xuống dưới 15 giây.
- **Hypothesis:** Rõ ràng hóa copy (hiển thị tên người nhận + số tiền + không phát sinh phí ẩn), đồng hồ đếm ngược trung thực và hỗ trợ auto-fill sẽ giảm bối rối và thao tác thừa.
- **Experiment / Scope:** Chạy usability test nhanh trên 8 người dùng trước, sau đó A/B test UI mới (giữ nguyên logic bảo mật) cho 20% traffic trong 1 tuần.
- **Stop / Pivot criteria:** Nếu sau 1 tuần đủ cỡ mẫu mà CVR cải thiện `< 2` điểm phần trăm, dừng tối ưu giao diện thuần túy và chuyển sang điều tra nguyên nhân kỹ thuật (nhà mạng, Soft OTP).

### 4. Từ "Thêm nút mời bạn bè nhận voucher 20.000 VND"
- **Problem:** Chi phí thu hút người dùng mới (CAC) cao, người dùng chưa có thói quen chuyển tiền qua ví vì bạn bè chưa dùng VZ Wallet.
- **Target metric & baseline:** Tỷ lệ người dùng mới qua giới thiệu hoàn tất giao dịch P2P hợp lệ đầu tiên (ngoài giao dịch tự chuyển săn thưởng) trong 7 ngày đạt >= 35%; tỷ lệ tài khoản gian lận/trùng thiết bị `< 1%`.
- **Hypothesis:** Thưởng chỉ giải ngân khi cả hai bên phát sinh giao dịch thật sẽ kích hoạt mạng lưới P2P (Breadth) chất lượng cao hơn phát voucher không điều kiện.
- **Experiment / Scope:** Chạy thử trên 5% tập WTU trung thành với điều kiện nhận thưởng sau giao dịch thật >= 50.000 VND đến người nhận khác thiết bị; đặt trần ngân sách 2 tuần.
- **Stop / Pivot criteria:** Nếu chi phí trên mỗi user kích hoạt thật (cost per activated user) cao hơn kênh quảng cáo hiện tại > 20% hoặc gian lận > 2%, dừng ngay chương trình để khóa điều kiện chống lạm dụng.

## Bài 4: Chẩn đoán funnel chuyển tiền 5 bước

### 1. Bảng funnel đầy đủ

Tổng thất thoát toàn phễu: `20.000 - 6.840 = 13.160` phiên.

| Bước | Sự kiện | Số phiên | Step CVR | Cum CVR | Drop-off count | Step drop-off | Tỷ trọng rơi / 13.160 |
|---|---|---:|---:|---:|---:|---:|---:|
| 1 | `home_transfer_clicked` | 20.000 | - | 100,00% | - | - | - |
| 2 | `recipient_entered` | 16.000 | 80,00% | 80,00% | 4.000 | 20,00% | 30,40% |
| 3 | `amount_submitted` | 12.000 | 75,00% | 60,00% | 4.000 | 25,00% | 30,40% |
| 4 | `otp_screen_viewed` | 11.400 | 95,00% | 57,00% | 600 | 5,00% | 4,56% |
| 5 | `transfer_succeeded` | 6.840 | 60,00% | 34,20% | 4.560 | 40,00% | 34,65% |

*(Lưu ý làm tròn 2 chữ số thập phân: `30,40% + 30,40% + 4,56% + 34,65% = 100,01%`.)*

### 2. Kiểm tra tổng số phiên rơi

`4.000 + 4.000 + 600 + 4.560 = 13.160`.
Kiểm chứng chéo: `20.000 - 13.160 = 6.840` (khớp đúng số phiên ở bước 5).

### 3. Tách segment bước 4 sang bước 5 theo nhà mạng

| Segment | Vào OTP | Thành công | Step CVR | Drop-off count | Step drop-off |
|---|---:|---:|---:|---:|---:|
| Nhóm A (nhà mạng X) | 3.800 | 1.140 | **30,00%** | **2.660** | 70,00% |
| Nhóm B (các nhà mạng khác) | 7.600 | 5.700 | **75,00%** | **1.900** | 25,00% |
| **Tổng cộng** | **11.400** | **6.840** | **60,00%** | **4.560** | **40,00%** |

Nhóm A chỉ chiếm `3.800 / 11.400 = 33,33%` lượng phiên vào OTP nhưng gây ra `2.660 / 4.560 = 58,33%` tổng số phiên rơi ở bước OTP.

### 4. So sánh tác động 2 kịch bản

- **Kịch bản 1 (kéo Nhóm A từ 30,00% lên 75,00%):**
  - Giao dịch thành công mới của Nhóm A: `3.800 * 0,75 = 2.850` (tăng thêm `2.850 - 1.140 = +1.710` giao dịch/tuần).
  - Tổng giao dịch thành công mới toàn phễu: `6.840 + 1.710 = 8.550`.
  - Cumulative CVR mới: `8.550 / 20.000 = 42,75%` (tăng `+8,55` điểm phần trăm; sản lượng giao dịch tăng `+1.710 / 6.840 = +25,00%`).
- **Kịch bản 2 (kéo bước 1 sang bước 2 từ 80,00% lên 90,00%):**
  - Phiên vào bước 2 mới: `20.000 * 0,90 = 18.000`.
  - Giữ nguyên CVR các bước sau (`0,75 * 0,95 * 0,60 = 0,4275`): `18.000 * 0,4275 = 7.695` giao dịch thành công (tăng thêm `7.695 - 6.840 = +855` giao dịch/tuần).
  - Cumulative CVR mới: `7.695 / 20.000 = 38,475%` (tăng `+4,275` điểm phần trăm; sản lượng giao dịch tăng `+12,50%`).

**Kết luận:** Kịch bản 1 mang lại **nhiều gấp đôi** giao dịch thành công (`+1.710` so với `+855` giao dịch/tuần), và không phải đụng vào chính sách bảo mật OTP.

## Bài 5: Thiết kế giả thuyết và kiểm tra an toàn cho OTP drop-off

*(Trước khi chạy bất kỳ kiểm tra giả thuyết nào, bước 0 luôn là xác nhận tracking: event `otp_screen_viewed` và `transfer_succeeded` không bị mất/trùng sau lần release gần nhất.)*

| Thứ tự | Giả thuyết | Bằng chứng an toàn cần thu thập | Dấu hiệu bác bỏ | Vì sao xếp thứ tự này |
|---:|---|---|---|---|
| 1 | Độ trễ gửi SMS OTP của nhà mạng | Log gateway SMS: tỷ lệ gửi thất bại (delivery failure) và phân vị p50/p95 thời gian gửi theo từng nhà mạng, từng giờ | Mọi nhà mạng đều có delivery rate >99% và p95 <10 giây | Nhanh, không cần sửa app, dữ liệu khách quan và hay là nguyên nhân sự cố đột ngột lớn nhất |
| 2 | Timeout OTP đặt quá ngắn | Đối chiếu SQL/log: thời gian trung bình người dùng nhập OTP và số lần OTP bị từ chối vì `expired` (hết hạn) | <2% số lần nhập fail mang mã lỗi `expired` và SMS về sớm hơn rất xa ngưỡng timeout | Kiểm tra ngay cùng log SMS bằng SQL trong vài phút, sửa cấu hình rất an toàn |
| 3 | Auto-fill / nhập OTP lỗi trên thiết bị | Tách CVR bước 4->5 theo OS (iOS/Android), phiên bản app, số lần gõ sai OTP và thao tác copy/paste | CVR đồng đều giữa các OS/bản app; tỷ lệ gõ sai <1% và thời gian nhập nhanh | Lỗi UI theo OS rất phổ biến ở bản release mới và kiểm tra nhanh qua analytics |
| 4 | Kỳ vọng sai về phí hoặc hạn mức | Phân bố số tiền/loại giao dịch của nhóm bỏ ngang; check sự kiện bấm nút Quay lại / màn xem phí trước OTP | Tỷ lệ rơi giống hệt ở cả giao dịch miễn phí 0đ và giao dịch nhỏ | Kiểm tra được từ event hiện có mà không ảnh hưởng người dùng |
| 5 | UX copy gây hiểu lầm / sợ bị trừ tiền | Xem session replay ẩn danh (nếu có và che dữ liệu nhạy cảm) hoặc phỏng vấn nhanh 5-8 người dùng vừa bỏ bước | Người dùng hiểu đúng màn hình, không ngập ngừng ở nội dung copy | Tốn thời gian tuyển người/hỏi đáp hơn SQL log, phù hợp làm sau khi loại trừ lỗi kỹ thuật |

## Bài 6: Memo phản hồi đề xuất bỏ OTP dưới 2 triệu đồng

**Tiêu đề:** Đề xuất xử lý tình trạng rơi 40% ở bước OTP (thay vì tắt OTP dưới 2 triệu VND)  
**Gửi:** PO, Risk & Fraud, Legal & Compliance, Marketing  
**Người gửi:** Business Analyst  

### 1. Bối cảnh và tóm tắt dữ liệu
Trong tuần vừa qua, phễu chuyển tiền ghi nhận 20.000 phiên bắt đầu và 6.840 giao dịch thành công (34,20%). Bước vào OTP sang thành công rơi 4.560 phiên (40,00% của bước). Tuy nhiên, khi tách theo nhà mạng, **nhà mạng X chỉ đạt 30,00% CVR** (rơi 2.660/3.800 phiên, chiếm **58,33%** lượng rơi bước OTP), trong khi các nhà mạng khác đạt 75,00%. Điều này cho thấy ma sát chủ yếu đến từ chất lượng gửi SMS, không phải do người dùng ghét bước xác thực.

### 2. Vì sao không nên tắt OTP diện rộng ngay
- **Tuân thủ quy định (Compliance):** Theo khung quy định an toàn thanh toán trực tuyến hiện hành tại Việt Nam áp dụng cho ngân hàng và ví điện tử (**Thông tư 50/2024/TT-NHNN** hiệu lực 01/01/2025, sửa đổi bởi **Thông tư 77/2025/TT-NHNN** — thay thế Quyết định 2345/QĐ-NHNN đã bị bãi bỏ bởi Quyết định 2872/QĐ-NHNN; đề nghị Legal xác nhận điều khoản hiệu lực), giao dịch >10 triệu VND/lần hoặc cộng dồn >20 triệu VND/ngày (Loại C/D) bắt buộc kết hợp OTP và sinh trắc học; giao dịch lần đầu hoặc truy cập/giao dịch trên thiết bị khác thiết bị gần nhất bắt buộc kết hợp SMS/Voice OTP và sinh trắc học. Với giao dịch dưới ngưỡng, thay đổi phương thức xác thực vẫn phải tuân thủ mức tối thiểu theo phân loại Loại A/B và chính sách an toàn nội bộ.
- **Rủi ro gian lận (Account takeover):** Kẻ gian có thể rút cạn tài khoản bằng nhiều lệnh nhỏ liên tiếp dưới 2 triệu VND (structuring) nếu không có lớp xác thực bổ sung và kiểm soát tốc độ (velocity limit).
- **Trách nhiệm bồi hoàn và uy tín:** Khi xảy ra tranh chấp, việc thiếu bằng chứng xác thực giao dịch khiến VZ Wallet yếu thế trước khiếu nại và rủi ro mất niềm tin khách hàng. Ngoài ra, tắt OTP là sửa sai nguyên nhân gốc (lỗi nhà mạng X).

### 3. Guardrail metrics bắt buộc
Bất kỳ thay đổi nào trên luồng xác thực đều phải theo dõi real-time:
- Tỷ lệ gian lận / chargeback (ngưỡng giả định: `< 0,05%` số giao dịch).
- Số lượng khiếu nại "không thực hiện giao dịch" (unauthorized transaction tickets).
- Tỷ lệ giao dịch lỗi/timeout hệ thống (`< 0,50%`).

### 4. Phương án thay thế an toàn hơn
1. **Khắc phục ngay tuyến SMS nhà mạng X (ưu tiên 1):** phối hợp vendor bổ sung tuyến dự phòng (failover), theo dõi delivery p95 và rà soát ngưỡng timeout. Kỳ vọng kéo CVR nhà mạng X về 75%, thu thêm ~1.710 giao dịch/tuần (+25%) mà không giảm bảo mật.
2. **Triển khai/tối ưu Smart hoặc Soft OTP trong app (ưu tiên 2):** giảm phụ thuộc vào sóng viễn thông và chi phí SMS, vẫn đáp ứng xác thực an toàn.
3. **Thử nghiệm xác thực thích ứng theo rủi ro (step-up) có giới hạn (tùy chọn sau):** chỉ cân nhắc cho thiết bị tin cậy + người nhận quen + giá trị nhỏ sau khi có đánh giá rủi ro chính thức và văn bản chấp thuận từ Legal/Risk.

### 5. Decision owner (ai duyệt phần nào)
- **Legal & Compliance:** xác nhận ranh giới pháp lý bắt buộc cho mọi thay đổi xác thực.
- **Risk & Fraud:** định nghĩa ngưỡng rủi ro, điều kiện step-up, rule chặn rút nhiều lệnh nhỏ (velocity), và quyền phủ quyết nếu guardrail đỏ.
- **Engineering & Vendor Ops:** sửa tuyến SMS, kiểm tra log/timeout, chuẩn bị rollback switch.
- **Product Owner:** chịu trách nhiệm cuối về thứ tự ưu tiên backlog và cân bằng CVR với rủi ro.
- **Marketing:** phối hợp truyền thông tính năng Smart OTP, không tự quyết tắt lớp bảo mật.

### 6. Bước tiếp theo (2 tuần tới)
- **Ngày 1-3:** Engineering kiểm tra log SMS/timeout nhà mạng X và bật cảnh báo p95; Legal xác nhận khung tuân thủ.
- **Ngày 4-7:** Chuyển tuyến SMS dự phòng và xác minh lại Step CVR nhóm A (mục tiêu tiến gần 70-75%).
- **Tuần 2:** Đánh giá lại sau fix; chỉ mở đề xuất thiết kế Soft OTP / step-up pilot nếu CVR sau khi hết lỗi SMS vẫn còn rơi cao. **Tiêu chí dừng/rollback:** bất kỳ chỉ số gian lận hoặc khiếu nại chiếm đoạt tài khoản nào tăng vượt ngưỡng guardrail trong 24 giờ sẽ lập tức bật lại cấu hình mặc định.
