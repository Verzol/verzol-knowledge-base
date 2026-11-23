---
title: "Aggregation với GROUP BY và HAVING"
type: lesson
domain: data-engineering
tags: [sql, aggregation, group-by, having, null-handling, example]
status: growing
confidence: high
lang: vi
created: 2026-11-23
updated: 2026-11-23
sources:
  - "PostgreSQL Documentation: Aggregate Functions"
  - "PostgreSQL Documentation: The GROUP BY and HAVING Clauses"
related:
  - ../01-select-basics/lesson.md
---

> Ví dụ mẫu: bài học khởi tạo để minh hoạ cấu trúc một lesson. Nội dung SQL đã được kiểm tra trên SQLite.

## Mục tiêu bài học

Sau bài này, bạn có thể:

- Dùng `COUNT`, `SUM`, `AVG`, `MIN`, `MAX` và biết cách chúng xử lý `NULL`.
- Phân biệt `COUNT(*)`, `COUNT(column)` và `COUNT(DISTINCT column)`.
- Gom nhóm bằng `GROUP BY` và lọc nhóm bằng `HAVING`.
- Chọn đúng chỗ đặt điều kiện: `WHERE` (lọc dòng) hay `HAVING` (lọc nhóm).

## Lý thuyết

### Hàm aggregate

Hàm aggregate gộp nhiều dòng thành một giá trị.

| Hàm | Trả về | Với NULL |
|---|---|---|
| `COUNT(*)` | Số dòng | Đếm cả dòng có NULL |
| `COUNT(col)` | Số dòng có `col` khác NULL | Bỏ qua NULL |
| `COUNT(DISTINCT col)` | Số giá trị khác nhau | Bỏ qua NULL |
| `SUM(col)`, `AVG(col)` | Tổng, trung bình | Bỏ qua NULL |
| `MIN(col)`, `MAX(col)` | Nhỏ nhất, lớn nhất | Bỏ qua NULL |

`AVG` bỏ qua NULL chứ không coi NULL là 0: với 10, 20, NULL thì `AVG` = 15. Nếu nghiệp vụ muốn coi NULL là 0, viết `AVG(COALESCE(col, 0))`. `SUM` trên tập toàn NULL (hoặc tập rỗng) trả về NULL, không phải 0.

### GROUP BY

`GROUP BY` chia các dòng thành nhóm theo giá trị của một hoặc nhiều cột, rồi tính aggregate cho từng nhóm.

Quy tắc: mỗi cột trong `SELECT` phải **hoặc** nằm trong `GROUP BY`, **hoặc** nằm trong một hàm aggregate. PostgreSQL báo lỗi nếu vi phạm. SQLite và MySQL (khi tắt `ONLY_FULL_GROUP_BY`) vẫn chạy và trả về một giá trị tuỳ ý trong nhóm, rất dễ ra số liệu sai mà không ai biết.

### WHERE và HAVING

Thứ tự xử lý logic đầy đủ:

`FROM` -> `WHERE` -> `GROUP BY` -> `HAVING` -> `SELECT` -> `ORDER BY` -> `LIMIT`

- `WHERE` lọc **từng dòng** trước khi gom nhóm, nên không dùng được hàm aggregate.
- `HAVING` lọc **từng nhóm** sau khi gom, nên dùng được `COUNT(*) >= 3`, `SUM(amount) > 0`...
- Điều kiện không cần aggregate thì đặt ở `WHERE`: ít dòng hơn đi vào bước gom nhóm.

## Ví dụ

Dùng bảng `transactions` của lab. Tổng tiền và số giao dịch VND theo từng tài khoản, chỉ giữ tài khoản có từ 3 giao dịch:

```sql
SELECT account_id,
       COUNT(*)    AS txn_count,
       SUM(amount) AS total_amount
FROM transactions
WHERE currency = 'VND'        -- lọc dòng: bỏ giao dịch USD
GROUP BY account_id
HAVING COUNT(*) >= 3          -- lọc nhóm: tài khoản có từ 3 giao dịch
ORDER BY account_id;
```

| account_id | txn_count | total_amount |
|---|---|---|
| 201 | 3 | 6211000 |
| 203 | 3 | 4300000 |
| 204 | 3 | 57022000 |

Lưu ý nghiệp vụ: không cộng số tiền khác đơn vị tiền tệ. Lọc `currency` ở `WHERE` hoặc thêm `currency` vào `GROUP BY`.

## Lab

- Đề bài: [lab/exercise.sql](lab/exercise.sql). File tạo bảng `transactions`, nạp 12 dòng mẫu và có 6 bài tập.
- Lời giải: [lab/solution.sql](lab/solution.sql). Mỗi câu có ghi kết quả mong đợi.
- Quiz (5 câu):

```bash
python scripts/quiz.py 40-courses/sql-fundamentals/02-aggregation/quiz.yml
```

## Tóm tắt

- `COUNT(*)` đếm mọi dòng; `COUNT(col)` bỏ qua NULL; mọi aggregate khác cũng bỏ qua NULL.
- Mỗi cột trong `SELECT` phải nằm trong `GROUP BY` hoặc trong hàm aggregate.
- `WHERE` lọc dòng trước khi gom, `HAVING` lọc nhóm sau khi gom.
- Không cộng gộp số tiền khác đơn vị tiền tệ.
