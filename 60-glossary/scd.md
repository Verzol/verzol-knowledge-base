---
title: "SCD (Slowly Changing Dimension)"
type: glossary
domain: data-engineering
tags: [data-warehouse, dimensional-modeling, kimball, example]
status: seed
confidence: high
lang: vi
created: 2026-11-23
updated: 2026-11-23
sources:
  - "Ralph Kimball, Margy Ross, The Data Warehouse Toolkit, 3rd edition (Wiley, 2013)"
related:
  - etl-vs-elt.md
  - ../10-knowledge/data-engineering/idempotent-data-pipeline.md
---

> Ví dụ mẫu: thuật ngữ khởi tạo để minh hoạ cấu trúc. Sửa hoặc xoá tuỳ ý.

## Định nghĩa

SCD là các kỹ thuật xử lý thuộc tính của bảng dimension thay đổi chậm theo thời gian (ví dụ địa chỉ, segment của khách hàng) trong data warehouse. Các loại hay dùng:

| Loại | Cách làm | Lịch sử |
|---|---|---|
| Type 0 | Giữ nguyên giá trị ban đầu, không cập nhật | Không đổi |
| Type 1 | Ghi đè giá trị cũ | Mất lịch sử |
| Type 2 | Thêm dòng mới, đánh dấu khoảng hiệu lực (`valid_from`, `valid_to`, `is_current`) | Đầy đủ |
| Type 3 | Thêm cột lưu giá trị trước đó (`previous_segment`) | Giới hạn, thường một bước |

## Ví dụ

Khách hàng 1001 chuyển segment từ `mass` sang `affluent` ngày 2026-03-01. Với SCD Type 2:

| customer_sk | customer_id | segment | valid_from | valid_to | is_current |
|---|---|---|---|---|---|
| 1 | 1001 | mass | 2024-05-10 | 2026-02-28 | false |
| 2 | 1001 | affluent | 2026-03-01 | 9999-12-31 | true |

Giao dịch trước tháng 3 vẫn được báo cáo theo segment `mass`, giao dịch sau đó theo `affluent`.

## Dễ nhầm với

- Snapshot table: chụp toàn bộ trạng thái mỗi kỳ (mỗi ngày một bản), kể cả khi không có gì thay đổi. SCD Type 2 chỉ thêm dòng khi có thay đổi.
- Type 1 và Type 2: Type 1 đơn giản nhưng báo cáo quá khứ sẽ "đổi số" sau khi ghi đè; Type 2 giữ được số liệu lịch sử.
