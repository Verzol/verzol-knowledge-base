---
title: "Idempotent data pipeline"
type: knowledge
domain: data-engineering
tags: [pipeline, idempotency, backfill, merge, example]
status: growing
confidence: high
lang: vi
created: 2026-11-23
updated: 2026-11-23
sources:
  - "Maxime Beauchemin, Functional Data Engineering: a modern paradigm for batch data processing (2018)"
  - "PostgreSQL Documentation: MERGE"
related:
  - ../../60-glossary/etl-vs-elt.md
  - ../../60-glossary/scd.md
  - ../../20-findings/2026-11-23-postgres-null-in-unique-constraint.md
translation: idempotent-data-pipeline.en.md
---

> English: [idempotent-data-pipeline.en.md](idempotent-data-pipeline.en.md)

> Ví dụ mẫu: ghi chú khởi tạo để minh hoạ cấu trúc một knowledge note. Sửa hoặc xoá tuỳ ý.

## Tóm tắt 1 câu

Pipeline idempotent là pipeline chạy lại bao nhiêu lần với cùng input cũng cho ra cùng một trạng thái ở bảng đích, nhờ đó retry và backfill trở nên an toàn.

## Lý thuyết

Job batch luôn có lúc phải chạy lại: task fail giữa chừng, scheduler tự retry, hoặc cần backfill sau khi sửa logic. Nếu bước load chỉ `INSERT` nối thêm (append), mỗi lần chạy lại sẽ tạo thêm một bản dữ liệu trùng.

Các kỹ thuật phổ biến để đạt idempotency:

- **Overwrite theo partition**: mỗi lần chạy xoá rồi ghi lại toàn bộ partition của ngày đang xử lý (delete-insert, hoặc `INSERT OVERWRITE` trên Hive/Spark).
- **MERGE / upsert theo key**: so khớp bằng business key, có thì cập nhật, chưa có thì thêm.
- **Tham số hoá theo logical date**: dùng ngày của lần chạy (ví dụ `ds` trong Airflow) thay vì `now()`, để chạy lại ngày cũ vẫn xử lý đúng khoảng dữ liệu cũ.
- **Gói trong transaction**: xoá và ghi trong cùng một transaction, để không ai đọc thấy trạng thái nửa vời.

## Ví dụ

Delete-insert theo ngày, chạy lại bao nhiêu lần cũng ra cùng kết quả:

```sql
BEGIN;

DELETE FROM fact_transactions
WHERE txn_date = '2026-11-20';

INSERT INTO fact_transactions (txn_id, account_id, txn_date, amount)
SELECT txn_id, account_id, txn_date, amount
FROM staging_transactions
WHERE txn_date = '2026-11-20';

COMMIT;
```

Upsert dimension bằng `MERGE` (PostgreSQL 15 trở lên):

```sql
MERGE INTO dim_customer AS t
USING staging_customer AS s
  ON t.customer_id = s.customer_id
WHEN MATCHED THEN
  UPDATE SET full_name = s.full_name, segment = s.segment
WHEN NOT MATCHED THEN
  INSERT (customer_id, full_name, segment)
  VALUES (s.customer_id, s.full_name, s.segment);
```

Bẫy: nếu key có `NULL`, điều kiện `ON t.key = s.key` không bao giờ đúng, nên dòng đó bị `INSERT` lại sau mỗi lần chạy và pipeline mất tính idempotent. Xem finding về NULL trong UNIQUE constraint ở phần Liên quan.

## Khi nào dùng, khi nào không

- Dùng khi: mọi batch job có retry hoặc backfill, nhất là bảng fact theo ngày và bảng dimension.
- Cần cách khác khi: bước pipeline tạo side effect ra ngoài (gửi email, gọi API thanh toán). Không "ghi đè" được side effect, nên phải dùng idempotency key ở phía hệ thống nhận.
- Có thể chấp nhận append khi: bảng là event log thô (append-only) và tầng downstream đã dedupe theo event id.

## Liên quan

- [ETL vs ELT](../../60-glossary/etl-vs-elt.md)
- [SCD (Slowly Changing Dimension)](../../60-glossary/scd.md)
- [Finding: PostgreSQL cho phép nhiều NULL trong cột UNIQUE](../../20-findings/2026-11-23-postgres-null-in-unique-constraint.md)
