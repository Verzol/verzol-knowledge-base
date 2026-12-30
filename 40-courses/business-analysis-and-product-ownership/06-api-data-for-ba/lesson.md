---
title: "API và dữ liệu cho BA: OpenAPI, Postman, field mapping và kiểm tra bằng SQL"
type: lesson
domain: project-management
tags: [business-analysis, api, openapi, idempotency, postman, field-mapping, reconciliation, sql, fintech]
status: growing
confidence: high
lang: vi
created: 2026-12-30
updated: 2026-12-30
sources:
  - "OpenAPI Specification (v3.1.2 / v3.2.1, JSON Schema Draft 2020-12): https://spec.openapis.org/oas/latest.html"
  - "Stripe API Reference, Idempotent requests: https://docs.stripe.com/api/idempotent_requests"
related:
  - ../../../10-knowledge/project-management/business-analysis-and-product-ownership.md
  - ../../../10-knowledge/data-engineering/sql-fundamentals.md
  - ../../../10-knowledge/data-engineering/idempotent-data-pipeline.md
  - ../../../50-resources/openapi-specification.md
  - ../../../50-resources/stripe-idempotent-requests.md
---
## Mục tiêu bài học

Sau bài này, bạn có thể:

- Đọc đúng các thành phần chính của một OpenAPI Specification (`paths`, `parameters`, `requestBody`, `responses`, `components.schemas`, `required`, `type` với `null`, `enum`, `format`) để rà soát xem API có đủ field cho màn hình và cho báo cáo hay không, đồng thời gọi tên các field hay bị thiếu.
- Giải thích vì sao API chuyển tiền cần `Idempotency-Key`, điều gì xảy ra khi client retry sau timeout mà không có key, và cơ chế xử lý retry/xung đột/hết hạn theo tài liệu Stripe API v1.
- Xây bảng field mapping giữa API, sổ cái nội bộ và báo cáo, kèm checklist smoke-test bằng Postman trước khi bàn giao UAT.
- Khoanh vùng nguyên nhân lệch số giữa dashboard và dữ liệu gốc bằng SQL theo đúng thứ tự ưu tiên, xử lý an toàn `NULL`, chia cho 0 (`NULLIF`), chênh múi giờ (`UTC` vs `UTC+7`), thiếu mapping và lỗi nhân dòng (`JOIN` fan-out).

Case xuyên suốt: **VZ Wallet** triển khai API chuyển tiền P2P/QR `POST /v1/transfers`, tích hợp ngân hàng đối tác và đối soát số liệu lên dashboard vận hành hằng ngày.

## Lý thuyết

### 1. Đọc OpenAPI spec từ góc độ BA

OpenAPI Specification (OAS, các bản mới hiện tại là dòng **3.1.x** như v3.1.2 và dòng **3.2.x** như v3.2.1) là chuẩn mô tả HTTP API mà cả dev, tester và BA dùng làm hợp đồng chung. Trong OAS, phần Schema Object của **3.1 và 3.2** đồng bộ với **JSON Schema Draft 2020-12**.

Khi mở một file OpenAPI YAML/JSON, BA tập trung đọc 5 khu vực sau:

| Thành phần | Ý nghĩa | Câu hỏi BA cần kiểm tra |
|---|---|---|
| `paths` | Danh sách endpoint và HTTP method (`POST /v1/transfers`, `GET /v1/transfers/{id}`) | Đủ luồng tạo mới, tra cứu trạng thái và tra cứu lịch sử chưa? |
| `parameters` | Tham số ở `path`, `query`, `header` hoặc `cookie` | Có header `Idempotency-Key` cho lệnh chuyển tiền không? Có `required: true` hay bị để tùy chọn? |
| `requestBody` | Payload gửi lên (ví dụ `application/json`) | Đủ field nghiệp vụ bắt buộc (người gửi, người nhận, số tiền, loại tiền, kênh) chưa? |
| `responses` | Cấu trúc trả về theo từng mã HTTP (`200`/`201`, `400`, `409`, `422`, `500`, `504`) | Có mô tả cấu trúc lỗi chuẩn (`error_code`, `error_message`) cho các nhánh lỗi và timeout không? |
| `components.schemas` | Định nghĩa object dùng lại qua `$ref` | Kiểu dữ liệu, `required`, `enum`, `format` và khả năng nhận `null` có rõ ràng và nhất quán không? |

Ba chi tiết kỹ thuật BA rất dễ đọc nhầm:

- **`null` giữa OAS 3.0 và OAS 3.1/3.2:** Ở OAS **3.0.x**, field cho phép `null` dùng từ khóa `nullable: true`. Từ OAS **3.1.x** và **3.2.x**, `nullable` đã bị bỏ vì Schema Object chuyển sang JSON Schema Draft 2020-12; `"null"` là một kiểu dữ liệu gốc nên viết dạng mảng `type: [string, "null"]`. Nếu field có `enum` và cho phép `null`, cần liệt kê cả `null` trong danh sách `enum`.
- **`required` đặt ở đâu quyết định nghĩa khác nhau:** Ở cấp object trong `components.schemas`, `required` là **mảng tên property** bắt buộc phải có mặt trong JSON object. Ở cấp `parameter` hoặc `requestBody`, `required` là **boolean** (`true`/`false`). Đừng nhầm "có mặt trong JSON" (`required`) với "khác `null`" — một field vừa nằm trong `required` vừa có `type: [string, "null"]` nghĩa là key bắt buộc phải gửi nhưng giá trị có thể là `null`.
- **`format` là gợi ý, không tự đảm bảo validate ở mọi tool:** Các `format` phổ biến như `date-time`, `date`, `uuid`, `email`, `int64` giúp công cụ sinh code/doc hiểu định dạng mong đợi. Theo JSON Schema Draft 2020-12, `format` mặc định mang tính annotation hint trừ khi công cụ validate được cấu hình cưỡng chế, nên BA vẫn cần ghi rõ trong AC/rule (ví dụ: UTC ISO-8601 hay có offset `+07:00`, số tiền là `integer` theo VND thay vì float).

**Phân biệt kiểm tra API cho màn hình vs cho báo cáo:**

- **Cho màn hình (UI/app):** Cần dữ liệu hiển thị cho người dùng ngay lúc thao tác (tên người nhận đã che, số tiền, phí, trạng thái thân thiện, mã giao dịch để khách đọc cho CSKH, `error_code` để app hiện đúng câu báo lỗi).
- **Cho báo cáo và đối soát (data/finance/risk):** Cần dữ liệu đủ ngữ cảnh để cộng dồn, lọc theo thời gian, nối bảng và truy vết sự cố. Đây chính là nơi API spec hay bị thiết kế thiếu vì đội làm API thường chỉ nhìn mockup màn hình.

**Các field hay bị thiếu nhất trong OpenAPI spec (và hậu quả):**

| Nhóm field hay thiếu | Hậu quả nếu thiếu |
|---|---|
| `currency` (mã tiền tệ, ví dụ `'VND'`) | Sau này thêm đa tiền tệ hoặc đối tác gửi ngoại tệ sẽ cộng nhầm số tiền vào cùng một cột tổng |
| `idempotency_key` (header và log lưu vết) | Không chống được ghi đè/trừ tiền hai lần khi retry; không phân biệt được retry hợp lệ với giao dịch trùng |
| `error_code` chuẩn (phân biệt với `error_message`) | Màn hình hiển thị câu cứng theo text; báo cáo tỷ lệ lỗi không gom nhóm được nguyên nhân (hết hạn mức vs lỗi ngân hàng vs timeout) |
| `created_at` và `updated_at` kèm quy ước múi giờ (UTC hoặc offset) | Không biết giao dịch rơi vào ngày kế toán nào; không đo được thời gian giao dịch treo (`PENDING` quá SLA) |
| `channel_code` / `source_system` | Không tách được doanh số theo P2P, QR tĩnh, QR động hay chuyển liên ngân hàng |
| `fee_amount` (và `amount_vnd` tách bạch) | Báo cáo không đối soát được tiền gốc khách chuyển vs doanh thu phí |
| `trace_id` / `correlation_id` | Khi khách khiếu nại, BA/CSKH/dev không nối được log cổng API với log sổ cái và đối tác |

### 2. Idempotency key trong API chuyển tiền

Cần phân biệt hai khái niệm có liên quan trong kho kiến thức này:

- Ở tầng data pipeline (xem [Idempotent data pipeline](../../../10-knowledge/data-engineering/idempotent-data-pipeline.md)), chạy lại batch job có thể ghi đè theo partition hoặc `MERGE` vì dữ liệu nằm trong kho nội bộ.
- Ở tầng **API thanh toán/chuyển tiền**, lời gọi `POST /v1/transfers` tạo ra **side effect ra bên ngoài** (trừ tiền ví, đẩy lệnh sang ngân hàng đối tác). Ta không thể "ghi đè" một lệnh chuyển tiền đã gửi đi, nên phải dùng **idempotency key** ở phía hệ thống nhận.

Khi mạng chập chờn hoặc gateway quá thời gian chờ (timeout), client rơi vào trạng thái mù: **chưa biết server đã xử lý xong hay chưa**.

![Timeout retry flow without vs with Idempotency-Key](../../../assets/business-analysis-and-product-ownership-06-idempotency-retry-flow.png)
<!-- alt: Comparison of a POST transfer retry after network timeout. Without an Idempotency-Key, the retry creates a second transfer_ref and posts a double charge. With the same Idempotency-Key, the server checks parameter match and replays the saved response so only one ledger entry exists. -->

Theo tài liệu chính thức **Stripe Idempotent Requests (API v1)**, cơ chế chuẩn hoạt động như sau:

| Tình huống | Hành vi chuẩn (tham chiếu Stripe API v1) |
|---|---|
| Header và định dạng key | Client gửi header `Idempotency-Key` (tối đa **255 ký tự**; Stripe khuyến nghị dùng **v4 UUID** hoặc chuỗi ngẫu nhiên có entropy đủ cao) |
| HTTP method áp dụng | Cần cho mọi request **`POST`** (không tự idempotent). **`GET`** và **`DELETE`** vốn idempotent theo chuẩn HTTP nên gửi key cũng không có tác dụng |
| Lưu kết quả lần đầu | Server lưu **HTTP status code và body** của request đầu tiên **sau khi endpoint bắt đầu thực thi**, rồi trả lại đúng kết quả đó cho các lần retry cùng key (kể cả lỗi `4xx` và `5xx`) |
| Retry cùng key nhưng **khác tham số** | Tầng idempotency so khớp tham số; nếu khác với request gốc (ví dụ đổi `amount_vnd` hoặc `receiver_id`), server **trả lỗi** để chặn dùng nhầm key |
| Request **đồng thời** hoặc fail validate trước khi thực thi | Stripe không lưu kết quả nếu tham số fail validation hoặc xung đột với một request cùng key đang chạy song song; client có thể retry an toàn sau đó |
| Thời hạn lưu key | Ở Stripe API v1, key tự động bị xóa sau **ít nhất 24 giờ**. Gửi lại key đã bị xóa sẽ được xử lý như một giao dịch **mới hoàn toàn** (API v2 dùng cửa sổ 30 ngày với cơ chế replay khác) |

**Nếu client retry khi timeout mà KHÔNG có `Idempotency-Key`:** server coi hai request là hai giao dịch độc lập, cấp hai `transfer_ref` khác nhau, và có thể trừ tiền khách hàng **hai lần (double charge)**. Hệ quả kéo theo không chỉ là tiền: CSKH nhận khiếu nại, kế toán phải hoàn tiền (refund/reversal), đối soát cuối ngày lệch so với kỳ vọng khách hàng, và rủi ro mất niềm tin sản phẩm.

### 3. Field mapping và kiểm tra nhanh bằng Postman

Field mapping là bảng nối từng trường từ **API payload** sang **sổ cái nội bộ (ledger)** rồi sang **bảng báo cáo/dashboard**. Nếu không chốt mapping từ giai đoạn thiết kế, dev API và dev data dễ tự đặt quy ước riêng.

Bốn bẫy field mapping phổ biến nhất:

1. **Lệch danh mục trạng thái (enum drift):** API đối tác trả thêm giá trị mới như `CANCELLED_BY_BANK` nhưng bảng mapping chỉ biết `SUCCEEDED`, `PENDING`, `FAILED`, `TIMEOUT` — dẫn đến dòng rơi vào nhánh mặc định hoặc bị bỏ sót.
2. **Đơn vị tiền tệ không thống nhất:** API trả `integer` theo đơn vị nhỏ nhất (VND hoặc cents) nhưng báo cáo hoặc đối tác khác hiểu theo đơn vị thập phân.
3. **Kênh mới chưa khai báo mapping:** Ví dụ rollout kênh `qr_v2` trên app nhưng chưa thêm dòng tương ứng trong `channel_mapping`; nếu ETL dùng `INNER JOIN`, toàn bộ doanh số `qr_v2` biến mất khỏi dashboard mà job không báo lỗi.
4. **Dòng lịch sử trong bảng mapping gây nhân dòng (`LEFT JOIN` fan-out):** Khi `p2p_app` đổi nhóm báo cáo và bảng mapping giữ cả dòng cũ (`is_active = 0`) lẫn dòng mới (`is_active = 1`), câu `JOIN` quên điều kiện `is_active = 1` sẽ nhân đôi mọi giao dịch `p2p_app`.

**Postman smoke-test checklist tối thiểu cho BA (trước khi ký sẵn sàng UAT):**

- Happy path: gọi `POST /v1/transfers` hợp lệ với `Idempotency-Key` mới, kiểm tra HTTP status, body đủ field bắt buộc (`transfer_ref`, `status`, `amount_vnd`, `currency`, `created_at`) và xác nhận dữ liệu trong bảng sổ cái khớp.
- Replay idempotency: gọi lại đúng request đó với **cùng** `Idempotency-Key` -> trả lại cùng `transfer_ref`/status/body, **không** sinh dòng thứ hai trong DB.
- Parameter mismatch: gửi lại **cùng** `Idempotency-Key` nhưng đổi `amount_vnd` -> API phải chặn và trả lỗi `4xx`, không trừ tiền.
- Negative / error case: gửi thiếu `currency`, số tiền âm hoặc gọi vượt hạn mức -> kiểm tra trả đúng `error_code` theo OpenAPI spec (không trả `500` chung chung).
- Boundary & null case: kiểm tra field tùy chọn/nullable (ví dụ `note`, `error_code` khi `SUCCEEDED`) trả đúng `null` hoặc bị lược bỏ nhất quán với spec, và `created_at` đúng định dạng UTC ISO-8601.
- Timeout simulation (phối hợp dev/QA trên staging): giả lập partner timeout để xác nhận trạng thái `TIMEOUT`/`PENDING` được lưu cùng `idempotency_key` để tra soát lại.

### 4. Thứ tự khoanh vùng khi số dashboard lệch dữ liệu gốc

Khi stakeholder báo "số trên dashboard khác số sổ cái", **không** nhảy ngay vào sửa câu query dashboard. Hãy kiểm tra bằng SQL theo thứ tự từ rộng đến hẹp để khoanh vùng đúng nguyên nhân và lập được **cầu đối soát (reconciliation bridge)** cộng khớp 100% phần chênh.

![Five-step SQL triage for dashboard vs ledger mismatch](../../../assets/business-analysis-and-product-ownership-06-dashboard-reconcile-steps.png)
<!-- alt: Step-by-step SQL reconciliation flow starting from a dashboard versus wallet ledger mismatch, checking daily totals, timezone boundaries, status filters, mapping gaps or JOIN fan-out, and channel summary with NULLIF and CASE, followed by a separate API versus ledger duplicate retry check. -->

| Bước | Kiểm tra gì | Dấu hiệu nhận diện lỗi | Lưu ý SQL / Dialect |
|---|---|---|---|
| **1. Tổng quan theo ngày** | `COUNT(*)` và `SUM(amount)` giữa `dashboard` và `ledger` theo từng ngày | Một ngày tăng đúng bằng số tiền ngày liền kề giảm (nghi timezone); hoặc tổng toàn kỳ cũng lệch | Dùng `UNION` lấy đủ mọi ngày từ cả hai phía (tránh `INNER JOIN` làm mất ngày bị thiếu trên dashboard) |
| **2. Ranh giới múi giờ** | So sánh `date(posted_at_utc)` với ngày nghiệp vụ VN (`UTC+7`) | Giao dịch từ `17:00:00` đến `23:59:59` UTC bị kéo lùi về ngày hôm trước trên dashboard | SQLite: `date(ts, '+7 hours')`. PostgreSQL: `(ts::timestamp AT TIME ZONE 'UTC' AT TIME ZONE 'Asia/Ho_Chi_Minh')::date` (nếu là `timestamp` không múi giờ), hoặc `(ts AT TIME ZONE 'Asia/Ho_Chi_Minh')::date` (nếu là `timestamptz`) |
| **3. Bộ lọc trạng thái** | Đếm riêng `pending`, `reversed`, `failed` bị lọt vào dashboard | Dashboard lọc `status != 'failed'` thay vì `status = 'posted'`, làm tổng phình lên | Kiểm tra danh mục `DISTINCT status` thay vì tin vào danh sách cũ trong spec |
| **4. Mapping và `JOIN` fan-out** | Tìm `channel_code` không có dòng active trong mapping, và tìm dòng ledger khớp `> 1` dòng mapping | Kênh mới (`qr_v2`) bị `INNER JOIN` nuốt mất; kênh cũ (`p2p_app`) bị nhân đôi vì quên `is_active = 1` | Dùng `LEFT JOIN channel_mapping cm ON ... AND cm.is_active = 1 WHERE cm.mapping_id IS NULL` (đặt `is_active = 1` ở `ON`, không phải `WHERE`) để bắt unmapped; dùng `GROUP BY ledger_id HAVING COUNT(*) > 1` để bắt fan-out |
| **5. Tổng hợp theo kênh** | Tính chênh tuyệt đối, tỷ lệ `%` và gắn mức độ nghiêm trọng | Khoanh rõ kênh nào `MATCH`, kênh nào thiếu hoàn toàn, kênh nào không có gốc `posted` | Luôn viết `100.0 * x / NULLIF(y, 0)`: `100.0` tránh chia số nguyên (xem [SQL fundamentals](../../../10-knowledge/data-engineering/sql-fundamentals.md)); `NULLIF` tránh lỗi chia cho 0 trên PostgreSQL |

**Lưu ý sống còn sau khi dashboard khớp sổ cái:** Dashboard = Sổ cái **chưa chắc** dữ liệu đã sạch lỗi nghiệp vụ. Nếu API retry thiếu `Idempotency-Key` đã ghi đè thành hai dòng `posted` ngay trong sổ cái (`TR-1004` và `TR-1005`), cả dashboard lẫn sổ cái đều mang cùng con số phình lên! Vì vậy luôn phải giữ bước đối soát riêng giữa **`api_transfer_events`** và **`wallet_ledger`**.

## Ví dụ

### Ví dụ 1: OpenAPI 3.1 YAML rút gọn cho `POST /v1/transfers` của VZ Wallet

```yaml
openapi: 3.1.0
info:
  title: VZ Wallet Transfer API
  version: 1.0.0
paths:
  /v1/transfers:
    post:
      summary: Create a P2P or QR transfer
      parameters:
        - name: Idempotency-Key
          in: header
          required: true
          description: Unique client key (v4 UUID, max 255 chars) kept 24h for safe retry
          schema:
            type: string
            maxLength: 255
      requestBody:
        required: true
        content:
          application/json:
            schema:
              $ref: '#/components/schemas/TransferRequest'
      responses:
        '201':
          description: Transfer accepted or replayed
          content:
            application/json:
              schema:
                $ref: '#/components/schemas/TransferResponse'
        '409':
          description: Idempotency key conflict (concurrent request or payload mismatch)
        '422':
          description: Business validation failed
components:
  schemas:
    TransferRequest:
      type: object
      required: [sender_id, receiver_id, amount_vnd, currency, channel_code]
      properties:
        sender_id: { type: string }
        receiver_id: { type: string }
        amount_vnd: { type: integer, minimum: 1000 }
        currency: { type: string, enum: [VND] }
        channel_code: { type: string, enum: [p2p_app, qr_static, qr_v2, bank_napas] }
        note: { type: [string, "null"], maxLength: 140 }
    TransferResponse:
      type: object
      required: [transfer_ref, status, amount_vnd, currency, error_code, created_at]
      properties:
        transfer_ref: { type: string }
        status: { type: string, enum: [SUCCEEDED, PENDING, FAILED, TIMEOUT] }
        amount_vnd: { type: integer }
        currency: { type: string }
        error_code: { type: [string, "null"] }
        created_at: { type: string, format: date-time }
```

Nhìn nhanh theo checklist BA: spec này đã có `Idempotency-Key` bắt buộc, `currency`, `channel_code`, `error_code` (`type: [string, "null"]`, chuẩn OAS 3.1 thay vì `nullable: true`), nhưng **vẫn nên hỏi thêm** về `updated_at`, `fee_amount`, `trace_id`, và schema JSON chi tiết cho response `409`/`422`.

### Ví dụ 2: Field mapping API -> Ledger -> Dashboard

| API (`api_transfer_events`) | Sổ cái (`wallet_ledger`) | Quy tắc biến đổi / lưu ý | Dashboard (`dashboard_daily_kpi`) |
|---|---|---|---|
| `transfer_ref` | `transfer_ref` (UNIQUE) | Khóa đối chiếu 1-1 ở sổ cái | Không đưa lên KPI; dùng để drill-down |
| `amount_vnd` | `amount_vnd` (`INTEGER`) | Luôn dương, đơn vị VND (không float) | `SUM(amount_vnd)` chỉ khi `status = 'posted'` |
| `api_status`: `SUCCEEDED` | `status`: `'posted'` | Đã hạch toán xong | Tính vào KPI |
| `api_status`: `PENDING` / `TIMEOUT` | `status`: `'pending'` | Giao dịch treo, chờ đối soát partner | Loại khỏi KPI doanh số đã ghi sổ |
| `api_status`: `FAILED` | `status`: `'failed'` | Lỗi trước khi ghi sổ | Loại khỏi KPI |
| *(Partner gửi mới)* `CANCELLED_BY_BANK` | `status`: `'reversed'` | **Bẫy:** chưa khai báo trong OpenAPI `enum` | Loại khỏi KPI (theo dõi riêng chỉ số hoàn tiền) |
| `channel_code` | `channel_code` | Join `channel_mapping` với `is_active = 1` | `report_group` (`COALESCE(..., 'UNMAPPED')`) |
| `created_at` (UTC) | `posted_at_utc` (UTC) | Chuyển sang `UTC+7` trước khi cắt ngày | `kpi_date` (ngày nghiệp vụ VN) |

### Ví dụ 3: Bẫy lệch số thật trên VZ Wallet (+2,400,000 VND)

Trong bộ dữ liệu lab, báo cáo `dashboard_daily_kpi` hiển thị tổng **5,250,000 VND (16 giao dịch)** trong khi `wallet_ledger` (`status = 'posted'`) chỉ có **2,850,000 VND (10 giao dịch)** — lệch **+2,400,000 VND (+6 giao dịch)**.

Một ETL viết vội đã mắc đồng thời 4 lỗi:

1. **Timezone (`UTC` thay vì `UTC+7`):** dịch chuyển **300,000 VND** (2 giao dịch) sang ngày hôm trước — tổng toàn kỳ net = `0`, nhưng từng ngày bị lệch.
2. **Status filter (`status != 'failed'` thay vì `status = 'posted'`):** cộng nhầm `pending` (600,000) và `reversed` (700,000) -> **+1,300,000 VND (+2 dòng)**.
3. **Unmapped channel (`INNER JOIN` làm rơi `qr_v2`):** đánh mất `TR-1008` (250,000) và `TR-1012` (350,000) -> **-600,000 VND (-2 dòng)**.
4. **`JOIN` fan-out (quên `is_active = 1` trên `channel_mapping`):** nhân đôi toàn bộ 6 giao dịch `p2p_app` -> **+1,700,000 VND (+6 dòng)**.

Cầu đối soát khớp chính xác: `+1,300,000 - 600,000 + 1,700,000 = +2,400,000 VND` (`+2 - 2 + 6 = +6` dòng). **Nhưng chưa hết:** ngay bên trong sổ cái **2,850,000 VND**, cặp `TR-1004` / `TR-1005` (cùng `U06 -> U07`, `300,000 VND`, cách nhau 80 giây, đều thiếu `idempotency_key`) vẫn là một ca khách hàng bị trừ tiền hai lần.

## Lab

Lab dùng **SQLite 3.49.1** (chạy trực tiếp bằng `sqlite3` trên máy hoặc web lab). Dữ liệu gồm 4 bảng giả lập của VZ Wallet: `channel_mapping`, `api_transfer_events`, `wallet_ledger` và `dashboard_daily_kpi`.

- Đề bài: [lab/exercise.sql](lab/exercise.sql)
- Lời giải: [lab/solution.sql](lab/solution.sql) (chỉ mở sau khi tự viết và chạy thử)
- Chạy nhanh trên terminal: `sqlite3 vz_wallet.db < lab/exercise.sql` rồi mở `sqlite3 vz_wallet.db` để giải từng bài.
- Quiz: `python scripts/quiz.py 40-courses/business-analysis-and-product-ownership/06-api-data-for-ba/quiz.yml`

## Tóm tắt

- Đọc OpenAPI spec không chỉ kiểm tra field cho màn hình mà phải kiểm tra đủ field audit/báo cáo (`currency`, `idempotency_key`, `error_code`, `created_at`/`updated_at` kèm timezone, `channel_code`, `fee_amount`, `trace_id`). Ở OAS 3.1/3.2, dùng `type: [string, "null"]` thay vì `nullable: true` của 3.0.
- API chuyển tiền (`POST`) phải có `Idempotency-Key` để chống trừ tiền hai lần khi client retry sau timeout. Theo Stripe API v1, key dài tối đa 255 ký tự (khuyến nghị v4 UUID), lưu kết quả lần đầu sau khi endpoint bắt đầu thực thi, chặn dùng lại key với tham số khác, và tự xóa sau ít nhất 24 giờ.
- Field mapping phải chốt rõ danh mục trạng thái, đơn vị tiền tệ, quy ước múi giờ và bảng ánh xạ kênh có cờ hiệu lực (`is_active`), đồng thời smoke-test bằng Postman cả happy path, replay key, parameter mismatch và error case.
- Khi dashboard lệch dữ liệu gốc, kiểm tra bằng SQL theo thứ tự: tổng quan theo ngày (`UNION` đủ ngày) -> ranh giới timezone -> bộ lọc trạng thái -> thiếu mapping & `JOIN` fan-out -> tổng hợp theo kênh với `100.0 * x / NULLIF(y, 0)` và `CASE`.
- Đối soát `dashboard = ledger` không thay thế được đối soát `api_transfer_events` vs `wallet_ledger`: giao dịch bị trừ hai lần do thiếu `Idempotency-Key` nằm sẵn bên trong cả hai báo cáo.

## Tự đúc kết vào hub note

Mở [hub note](../../../10-knowledge/project-management/business-analysis-and-product-ownership.md), mục `### 6. API và dữ liệu cho BA`, và trả lời cả 3 câu hỏi bằng lời của bạn (không chép lại bài này):

- Tự chọn một API bạn từng đọc hoặc mô phỏng, liệt kê 3 field hay thiếu cho báo cáo và hậu quả cụ thể nếu bỏ sót chúng.
- Giải thích lại luồng timeout retry khi có và không có `Idempotency-Key`, gồm cả việc dùng nhầm key cũ cho tham số khác hoặc sau khi key hết hạn.
- Viết lại theo lời của bạn thứ tự 5 bước kiểm tra bằng SQL khi số dashboard lệch sổ cái, và lý do vì sao vẫn phải kiểm tra thêm log API.
