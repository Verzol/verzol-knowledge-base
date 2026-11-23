---
title: "PostgreSQL cho phép nhiều NULL trong cột UNIQUE"
type: finding
domain: data-engineering
tags: [postgresql, sql, null-handling, constraints, example]
status: seed
confidence: high
lang: vi
created: 2026-11-23
updated: 2026-11-23
sources:
  - "PostgreSQL Documentation: Constraints, Unique Constraints"
  - "PostgreSQL 15 Release Notes: UNIQUE NULLS NOT DISTINCT"
related:
  - ../10-knowledge/data-engineering/idempotent-data-pipeline.md
---

> Ví dụ mẫu: finding khởi tạo để minh hoạ cấu trúc. Hành vi được mô tả theo tài liệu chính thức của PostgreSQL; hãy chạy lại đoạn SQL dưới đây để tự xác nhận.

## Phát hiện

Trong PostgreSQL, một cột có `UNIQUE` constraint vẫn chứa được nhiều dòng `NULL`, vì `NULL` không được coi là bằng `NULL`. Từ PostgreSQL 15 có thể đổi hành vi này bằng `UNIQUE NULLS NOT DISTINCT`.

## Bối cảnh

Tình huống giả định: bảng mapping khách hàng có cột `external_ref` cho phép NULL (khách chưa có mã ở hệ thống ngoài) và được đặt `UNIQUE` với kỳ vọng "mỗi mã chỉ xuất hiện một lần, kể cả giá trị trống".

## Bằng chứng (code hoặc output)

```sql
CREATE TABLE customer_ref (
  id           int PRIMARY KEY,
  external_ref text UNIQUE
);

INSERT INTO customer_ref VALUES (1, NULL), (2, NULL);  -- thành công

SELECT count(*) FROM customer_ref WHERE external_ref IS NULL;
```

```text
INSERT 0 2
 count
-------
     2
```

PostgreSQL 15 trở lên:

```sql
CREATE TABLE customer_ref_strict (
  id           int PRIMARY KEY,
  external_ref text UNIQUE NULLS NOT DISTINCT
);

INSERT INTO customer_ref_strict VALUES (1, NULL), (2, NULL);
```

```text
ERROR:  duplicate key value violates unique constraint "customer_ref_strict_external_ref_key"
DETAIL:  Key (external_ref)=(null) already exists.
```

## Hệ quả

- `UNIQUE` không chặn được trùng lặp ở các dòng có key là NULL. Nếu nghiệp vụ chỉ cho phép tối đa một NULL, dùng `NULLS NOT DISTINCT` (PostgreSQL 15+) hoặc khai báo cột `NOT NULL`.
- Khi migrate dữ liệu giữa các engine, kiểm tra lại hành vi này: SQL Server chỉ cho phép một NULL trong cột UNIQUE, còn PostgreSQL, MySQL và SQLite cho phép nhiều NULL.
- Trong pipeline dùng `MERGE ... ON t.key = s.key`, dòng có key NULL không bao giờ khớp nên bị insert lại mỗi lần chạy. Lọc hoặc xử lý NULL key trước bước merge.
