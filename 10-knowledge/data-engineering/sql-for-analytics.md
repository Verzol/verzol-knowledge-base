---
title: "SQL for analytics"
type: knowledge
domain: data-engineering
tags: [sql, analytics, joins, cte, window-functions, aggregation, null-handling]
status: seed
confidence: low
lang: vi
created: 2026-11-24
updated: 2026-11-24
sources:
  - "Mode SQL Tutorial: https://mode.com/sql-tutorial"
  - "PostgreSQL Documentation - Tutorial & The SQL Language: https://www.postgresql.org/docs/current/queries.html"
  - "DuckDB Documentation - SQL Introduction & Window Functions: https://duckdb.org/docs/stable/sql/functions/window_functions"
  - "Markus Winand, Use The Index, Luke!: https://use-the-index-luke.com/sql/explain-plan"
related:
  - ../../50-resources/mode-sql-tutorial.md
  - ../../50-resources/postgresql-documentation-the-sql-language.md
  - ../../50-resources/duckdb-sql-documentation.md
  - ../../50-resources/use-the-index-luke.md
  - ../../60-glossary/scd.md
  - ../../60-glossary/etl-vs-elt.md
  - idempotent-data-pipeline.md
  - ../../20-findings/2026-11-23-postgres-null-in-unique-constraint.md
  - ../../40-courses/sql-for-analytics/01-select-filtering-null-logic/lesson.md
  - ../../40-courses/sql-for-analytics/02-aggregation-grain/lesson.md
  - ../../40-courses/sql-for-analytics/03-joins-cardinality/lesson.md
  - ../../40-courses/sql-for-analytics/04-ctes-subqueries-set-operations/lesson.md
  - ../../40-courses/sql-for-analytics/05-window-functions-framing/lesson.md
  - ../../40-courses/sql-for-analytics/06-analytics-lab-debugging/lesson.md
  - ../../40-courses/sql-for-analytics/07-capstone-retail-banking/lesson.md
  - sql-fundamentals.md
---
## Tóm tắt 1 câu

<!-- Một câu: khái niệm này là gì và giải quyết vấn đề gì. -->

## Vì sao học

- Mục tiêu: Nắm vững SQL từ nền tảng tới phân tích dữ liệu và biến đổi dữ liệu trong data engineering
- Mức cần đạt: dùng được trong công việc
- Hạn: 4 tuần (3-4 giờ/tuần)

## Lộ trình học

![Learning path: SQL for analytics](../../assets/sql-for-analytics-learning-path.png)

<!-- alt: Learning path for SQL for Analytics. Six ordered subtopics from SQL fundamentals to applied analytics: SELECT filtering and NULL logic, GROUP BY aggregation and table grain, multi-table JOINs and anti-joins, subqueries CTEs and set operations, window functions and framing, and a hands-on analytics and debugging lab, with four core concepts attached. -->

Kiến thức cần có trước: không

### 1. SELECT, Filtering, Logical Order và NULL Logic

- [ ] Dựa trên `logical query processing order` (`FROM -> WHERE -> SELECT -> DISTINCT -> ORDER BY -> LIMIT`), tại sao alias đặt trong `SELECT` dùng được ở `ORDER BY` nhưng lại báo lỗi ở `WHERE` trên chuẩn SQL và PostgreSQL?
- [ ] Trong `three-valued logic` (`TRUE`, `FALSE`, `UNKNOWN`), tại sao `WHERE status <> 'closed'` tự động làm rơi cả những dòng có `status IS NULL`, và khi nào điều này gây sai số liệu báo cáo?
- [ ] Điều gì bị sai khi dùng `LIMIT` mà không có `ORDER BY` (hoặc `ORDER BY` trên cột có nhiều giá trị trùng nhau khi phân trang), và phép chia số nguyên (`integer division`) hay `CASE WHEN` thiếu `ELSE` dễ gây bẫy gì khi tính chỉ số?

### 2. Aggregation: GROUP BY, HAVING, Table Grain và Conditional Aggregates

- [ ] Trước và sau khi chạy `GROUP BY`, `table grain` (một dòng đại diện cho thực thể gì) thay đổi ra sao, và điều gì xảy ra nếu đưa một cột không nằm trong `GROUP BY` lẫn hàm aggregate vào `SELECT`?
- [ ] `COUNT(*)`, `COUNT(col)`, `COUNT(DISTINCT col)` và `AVG(col)` xử lý `NULL` khác nhau như thế nào, và khi nào cần bọc `COALESCE(col, 0)` trước khi tính trung bình?
- [ ] Khi nào bắt buộc đặt điều kiện ở `HAVING` thay vì `WHERE`, và kỹ thuật `conditional aggregation` (`COUNT`/`SUM` kết hợp `CASE WHEN` hoặc `FILTER (WHERE ...)`) giải quyết bài toán xoay cột (`pivot`) báo cáo trong một lần quét bảng như thế nào?

### 3. Multi-table JOINs, Cardinality (1:1, 1:N) và Semi/Anti-Joins

- [ ] Tại sao đặt điều kiện lọc cột của bảng bên phải ở `WHERE` thay vì `ON` lại biến `LEFT JOIN` thành `INNER JOIN`, và khi nào ta cố ý đặt điều kiện của bảng bên phải ở `WHERE`?
- [ ] Khi bảng `orders` có quan hệ `1:N` với `order_items` và đồng thời `1:N` với `shipments`, điều gì bị hỏng trong `SUM(item_amount)` nếu `JOIN` trực tiếp cả ba bảng trong cùng một query, và cách xử lý đúng khác gì với việc thêm `DISTINCT`?
- [ ] Tại sao `WHERE user_id NOT IN (SELECT user_id FROM blacklist)` trả về 0 dòng ngay khi `blacklist.user_id` có một giá trị `NULL`, trong khi `NOT EXISTS` không gặp bẫy này?

### 4. Subqueries, CTEs (WITH) và Set Operations (UNION ALL, EXCEPT)

- [ ] Khi nào nên tách query phức tạp thành chuỗi `CTE` (`WITH`) thay vì lồng nhiều `subquery` hoặc `correlated subquery`, và làm sao dùng `CTE` tiền tổng hợp (`pre-aggregation`) để triệt tiêu lỗi nhân bản dòng ở bước `JOIN`?
- [ ] Khi nào nên giữ logic trong một chuỗi `CTE`, và khi nào nên tách ra `temporary table` hoặc bảng staging trung gian (kèm lưu ý về `MATERIALIZED` và `predicate pushdown`)?
- [ ] Tại sao trong analytics và pipeline dữ liệu thường mặc định dùng `UNION ALL` thay vì `UNION`, và khi đối soát (`reconcile`) hai tập kết quả, `EXCEPT` và `EXCEPT ALL` giúp phát hiện sai lệch nhanh hơn cách nào?

### 5. Window Functions và Framing (OVER, PARTITION BY, ROWS vs RANGE)

- [ ] `Window function` khác `GROUP BY` ở điểm cốt lõi nào về `table grain`, và tại sao không thể lọc trực tiếp `ROW_NUMBER() OVER (...) = 1` ở `WHERE` hay `HAVING` mà phải bọc qua `CTE` (hoặc dùng `QUALIFY`)?
- [ ] Khi viết `SUM(amount) OVER (ORDER BY tx_date)` không khai báo frame, frame mặc định của chuẩn SQL là gì, và kết quả khác với `ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW` ra sao khi nhiều giao dịch trùng `tx_date`?
- [ ] Sự khác nhau giữa `ROW_NUMBER`, `RANK`, `DENSE_RANK` và các hàm lệch dòng (`LAG`, `LEAD`, `FIRST_VALUE`, `LAST_VALUE`) là gì, và tại sao `LAST_VALUE` với frame mặc định thường trả về chính dòng hiện tại?

### 6. Hands-on Analytics Lab: Deduplication, Cohorts và Query Debugging

- [ ] Khi deduplicate dữ liệu thô bằng `ROW_NUMBER() OVER (PARTITION BY event_id ORDER BY updated_at DESC) = 1` hoặc join bảng sự kiện với bảng lịch sử `SCD Type 2`, điều gì làm kết quả mất tính `idempotent` hoặc nhân bản dòng ở mốc biên thời gian?
- [ ] Khi xây một bảng phân tích thực tế (ví dụ `cohort retention` hoặc `rolling 7-day metrics`), cần viết những câu query kiểm tra bất biến (`grain` và tổng đối soát) nào trước khi tin dùng con số?
- [ ] Khi một câu query phân tích chạy chậm hoặc sai ước lượng, cần nhìn vào những dấu hiệu cơ bản nào trong `EXPLAIN ANALYZE` (ví dụ `Seq Scan` so với `Index Scan`, hàm bọc quanh cột làm mất `partition pruning`, hay `Nested Loop` trên tập lớn)?

## Thuật ngữ cần nắm

- Three-valued logic (3VL): 
- Table grain: 
- Conditional aggregation: 
- Join fan-out (Chasm trap): 
- CTE (Common Table Expression): 
- Window frame (ROWS vs RANGE): 
- [SCD (Slowly Changing Dimension)](../../60-glossary/scd.md)
- [ETL vs ELT](../../60-glossary/etl-vs-elt.md)

## Lý thuyết

<!-- Cơ chế, quy tắc, điều kiện. Viết lại bằng lời mình, giữ thuật ngữ English. -->

## Ví dụ

<!-- Code, query, số liệu hoặc tình huống cụ thể. -->

## Khi nào dùng, khi nào không

- Dùng khi:
- Không dùng khi:

## Liên quan

- [Mode SQL Tutorial](../../50-resources/mode-sql-tutorial.md)
- [PostgreSQL Documentation - The SQL Language](../../50-resources/postgresql-documentation-the-sql-language.md)
- [DuckDB SQL Documentation](../../50-resources/duckdb-sql-documentation.md)
- [Use The Index, Luke](../../50-resources/use-the-index-luke.md)
- [SCD (Slowly Changing Dimension)](../../60-glossary/scd.md)
- [ETL vs ELT](../../60-glossary/etl-vs-elt.md)
- [Idempotent data pipeline](idempotent-data-pipeline.md)
- [PostgreSQL cho phép nhiều NULL trong cột UNIQUE](../../20-findings/2026-11-23-postgres-null-in-unique-constraint.md)
- [Bài 01: SELECT, Filtering, Logical Order và NULL Logic](../../40-courses/sql-for-analytics/01-select-filtering-null-logic/lesson.md)
- [Bài 02: Aggregation: GROUP BY, HAVING, Table Grain và Conditional Aggregates](../../40-courses/sql-for-analytics/02-aggregation-grain/lesson.md)
- [Bài 03: Multi-table JOINs, Cardinality (1:1, 1:N) và Semi/Anti-Joins](../../40-courses/sql-for-analytics/03-joins-cardinality/lesson.md)
- [Bài 04: Subqueries, CTEs (WITH) và Set Operations (UNION ALL, EXCEPT)](../../40-courses/sql-for-analytics/04-ctes-subqueries-set-operations/lesson.md)
- [Bài 05: Window Functions và Framing (OVER, PARTITION BY, ROWS vs RANGE)](../../40-courses/sql-for-analytics/05-window-functions-framing/lesson.md)
- [Bài 06: Hands-on Analytics Lab: Deduplication, Cohorts và Query Debugging](../../40-courses/sql-for-analytics/06-analytics-lab-debugging/lesson.md)
- [Bài 07 (Capstone): Phân tích dữ liệu ngân hàng bán lẻ](../../40-courses/sql-for-analytics/07-capstone-retail-banking/lesson.md)
- [SQL fundamentals](sql-fundamentals.md) (khoá nền tảng học trước)
