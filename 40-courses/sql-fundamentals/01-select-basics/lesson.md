---
title: "SELECT cơ bản: lấy, lọc, sắp xếp dữ liệu"
type: lesson
domain: data-engineering
tags: [sql, select, where, order-by, null-handling, example]
status: growing
confidence: high
lang: vi
created: 2026-11-23
updated: 2026-11-23
sources:
  - "PostgreSQL Documentation: SELECT"
  - "SQLite Documentation: SELECT"
related:
  - ../02-aggregation/lesson.md
---

> Ví dụ mẫu: bài học khởi tạo để minh hoạ cấu trúc một lesson. Nội dung SQL đã được kiểm tra trên SQLite.

## Mục tiêu bài học

Sau bài này, bạn có thể:

- Viết câu `SELECT` lấy đúng các cột cần thiết và đặt alias.
- Lọc dòng bằng `WHERE` với `AND`, `OR`, `IN`, `BETWEEN`, `LIKE` và `IS NULL`.
- Sắp xếp bằng `ORDER BY` và giới hạn số dòng bằng `LIMIT`.
- Giải thích thứ tự xử lý logic của một câu query và hệ quả của nó.

## Lý thuyết

### Cấu trúc một câu SELECT

```sql
SELECT column_list          -- lấy cột nào
FROM table_name             -- từ bảng nào
WHERE condition             -- giữ dòng nào
ORDER BY column [ASC|DESC]  -- sắp xếp ra sao
LIMIT n;                    -- lấy bao nhiêu dòng
```

### Thứ tự xử lý logic

Ta viết `SELECT` đầu tiên, nhưng engine xử lý theo thứ tự khác:

| Bước | Mệnh đề | Việc làm |
|---|---|---|
| 1 | `FROM` | Xác định bảng nguồn |
| 2 | `WHERE` | Giữ lại các dòng thoả điều kiện |
| 3 | `SELECT` | Tính các cột kết quả, tạo alias |
| 4 | `DISTINCT` | Bỏ dòng trùng |
| 5 | `ORDER BY` | Sắp xếp |
| 6 | `LIMIT` | Cắt số dòng |

Hệ quả: alias đặt trong `SELECT` **không** dùng được trong `WHERE` (PostgreSQL báo lỗi vì lúc chạy `WHERE` alias chưa tồn tại), nhưng dùng được trong `ORDER BY`. SQLite cho phép alias trong `WHERE`, nhưng đó là mở rộng riêng, đừng dựa vào nó.

### NULL và three-valued logic

`NULL` nghĩa là "không biết giá trị". Mọi phép so sánh với `NULL` bằng `=`, `<>`, `>`... đều cho kết quả `UNKNOWN`, và `WHERE` chỉ giữ các dòng có kết quả `TRUE`.

- `WHERE city = NULL` luôn trả về 0 dòng. Dùng `WHERE city IS NULL`.
- `WHERE city <> 'Hanoi'` **không** trả về các dòng có `city` là `NULL`. Nếu cần, viết thêm `OR city IS NULL`.

### Toán tử lọc thường dùng

| Toán tử | Ví dụ | Ghi chú |
|---|---|---|
| `IN` | `city IN ('Hanoi', 'Hue')` | Viết gọn cho nhiều `OR` |
| `BETWEEN` | `balance BETWEEN 1000000 AND 5000000` | Lấy cả hai đầu mút |
| `LIKE` | `full_name LIKE 'Nguyen%'` | `%` là chuỗi bất kỳ, `_` là đúng một ký tự |
| `IS NULL` | `city IS NULL` | Cách duy nhất để kiểm tra NULL |

`LIKE` trên PostgreSQL phân biệt hoa thường (dùng `ILIKE` nếu không muốn phân biệt). Trên SQLite, `LIKE` mặc định không phân biệt hoa thường với ký tự ASCII.

### Sắp xếp và giới hạn

- Không có `ORDER BY` thì thứ tự dòng **không được đảm bảo**, kể cả khi lần nào chạy thử cũng ra cùng thứ tự.
- `ORDER BY` mặc định là `ASC`. Vị trí của `NULL` khác nhau giữa các engine: PostgreSQL coi `NULL` lớn nhất (đứng cuối khi `ASC`), SQLite coi `NULL` nhỏ nhất (đứng đầu). Muốn chắc chắn thì viết `NULLS FIRST` hoặc `NULLS LAST`.
- `LIMIT` chỉ có ý nghĩa khi đi kèm `ORDER BY`, ví dụ "top 3 số dư cao nhất".

## Ví dụ

Dùng dữ liệu của lab (bảng `customers`, `accounts`).

```sql
SELECT full_name, city
FROM customers
WHERE segment = 'affluent'
ORDER BY full_name;
```

| full_name | city |
|---|---|
| Pham Thi Dung | Hanoi |
| Tran Thi Binh | Ho Chi Minh |

Bẫy NULL:

```sql
SELECT full_name FROM customers WHERE city = NULL;   -- 0 dòng
SELECT full_name FROM customers WHERE city IS NULL;  -- Hoang Van Em
```

Bẫy chia số nguyên (SQLite lưu `2500000.00` trong cột `NUMERIC` thành số nguyên):

```sql
SELECT balance / 1000000   FROM accounts WHERE account_id = 102;  -- SQLite: 2
SELECT balance / 1000000.0 FROM accounts WHERE account_id = 102;  -- 2.5
```

## Lab

- Đề bài: [lab/exercise.sql](lab/exercise.sql). File tạo bảng, nạp dữ liệu mẫu và có 6 bài tập.
- Lời giải: [lab/solution.sql](lab/solution.sql). Chỉ mở sau khi tự làm; mỗi câu có ghi kết quả mong đợi.
- Quiz (5 câu):

```bash
python scripts/quiz.py 40-courses/sql-fundamentals/01-select-basics/quiz.yml
```

## Tóm tắt

- Engine xử lý `FROM`, rồi `WHERE`, rồi `SELECT`, rồi `ORDER BY`, cuối cùng `LIMIT`.
- Alias trong `SELECT` dùng được ở `ORDER BY`, không dùng được ở `WHERE`.
- Kiểm tra NULL bằng `IS NULL` / `IS NOT NULL`; `=` và `<>` với NULL không bao giờ ra `TRUE`.
- Muốn thứ tự ổn định thì phải có `ORDER BY`; thứ tự `NULL` khác nhau giữa các engine.
- Lọc theo đơn vị tiền tệ trước khi so sánh hoặc cộng số tiền.
