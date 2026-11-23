---
title: "ETL vs ELT"
type: glossary
domain: data-engineering
tags: [pipeline, data-warehouse, example]
status: seed
confidence: high
lang: vi
created: 2026-11-23
updated: 2026-11-23
sources:
  - "Ralph Kimball, Margy Ross, The Data Warehouse Toolkit, 3rd edition (Wiley, 2013)"
related:
  - scd.md
  - ../10-knowledge/data-engineering/idempotent-data-pipeline.md
---

> Ví dụ mẫu: thuật ngữ khởi tạo để minh hoạ cấu trúc. Sửa hoặc xoá tuỳ ý.

## Định nghĩa

- **ETL (Extract, Transform, Load)**: lấy dữ liệu từ nguồn, biến đổi ở một tầng xử lý riêng (ETL server hoặc tool), rồi chỉ nạp kết quả đã biến đổi vào warehouse.
- **ELT (Extract, Load, Transform)**: nạp dữ liệu thô vào warehouse hoặc lakehouse trước, rồi biến đổi ngay bên trong bằng SQL, tận dụng sức tính toán của warehouse.

Khác biệt cốt lõi là **nơi** diễn ra bước transform.

## Ví dụ

- ETL: Informatica PowerCenter hoặc SSIS đọc từ core banking, làm sạch và tổng hợp trên server ETL, rồi ghi vào data mart.
- ELT: một công cụ ingestion nạp bảng thô vào Snowflake hoặc BigQuery, sau đó dbt chạy các model SQL để tạo bảng staging và mart.

## Dễ nhầm với

- ELT không có nghĩa là bỏ qua transform; transform chỉ dời vào trong warehouse.
- Trong ngân hàng, dữ liệu nhạy cảm (PII, số thẻ) có thể phải được mask hoặc mã hoá **trước** khi rời hệ thống nguồn. Khi đó pipeline thường là dạng lai: transform một phần trước khi load.
