---
title: "Subqueries, CTEs (WITH) và Set Operations (UNION ALL, EXCEPT)"
type: lesson
domain: data-engineering
tags: [sql, analytics, subquery, correlated-subquery, cte, pre-aggregation, fan-out, materialization, predicate-pushdown, temporary-table, set-operations, union-all, except, reconciliation, null-handling]
status: growing
confidence: high
lang: vi
created: 2026-11-25
updated: 2026-11-25
sources:
  - "PostgreSQL Documentation - 7.8 WITH Queries (7.8.1 SELECT in WITH, 7.8.3 Common Table Expression Materialization): https://www.postgresql.org/docs/current/queries-with.html"
  - "PostgreSQL Documentation - 7.4 Combining Queries (UNION removes duplicates 'in the same way as DISTINCT'; INTERSECT/EXCEPT eliminate duplicates unless ALL): https://www.postgresql.org/docs/current/queries-union.html"
  - "PostgreSQL Documentation - 7.3.3 DISTINCT (Null values are considered equal in this comparison): https://www.postgresql.org/docs/current/queries-select-lists.html"
  - "PostgreSQL Documentation - SELECT reference (EXCEPT Clause, INTERSECT Clause: max(m-n,0) and min(m,n) semantics of ALL): https://www.postgresql.org/docs/current/sql-select.html"
  - "PostgreSQL Documentation - 4.2.11 Scalar Subqueries: https://www.postgresql.org/docs/current/sql-expressions.html"
  - "PostgreSQL Documentation - CREATE TABLE (TEMPORARY / TEMP parameter, ANALYZE note): https://www.postgresql.org/docs/current/sql-createtable.html"
  - "PostgreSQL 12 release announcement (WITH queries can be automatically inlined): https://www.postgresql.org/about/news/1976/"
  - "SQLite Documentation - The WITH Clause (Section 4 Materialization Hints, Section 5 Limitations And Caveats): https://www.sqlite.org/lang_with.html"
  - "SQLite Documentation - SELECT (compound-operator, compound SELECT grouping left to right, WITH only on first SELECT of a compound): https://www.sqlite.org/lang_select.html"
  - "SQLite Documentation - SQL Language Expressions (Subquery Expressions, EXISTS operator, Correlated Subqueries): https://www.sqlite.org/lang_expr.html"
  - "SQLite Documentation - NULL Handling in SQLite (NULLs indistinct for SELECT DISTINCT and UNION): https://www.sqlite.org/nulls.html"
  - "Mode SQL Tutorial - Using SQL Subqueries (subqueries in FROM and in WHERE with IN, aggregate before joining, UNION ALL in subqueries; now served at thoughtspot.com/sql-tutorial/sql-subquery): https://mode.com/sql-tutorial/sql-sub-queries"
related:
  - ../../../10-knowledge/data-engineering/sql-for-analytics.md
---
## Mục tiêu bài học

Sau bài học này, bạn có thể:

- Phân biệt ba vị trí đặt `subquery` (trong `FROM`, trong `WHERE` với `IN` / `EXISTS`, và `scalar subquery` trong `SELECT`), giải thích `correlated subquery` được đánh giá lại theo từng dòng ngoài, và nhận ra khi nào nên chuyển một khối lồng nhau thành chuỗi `CTE` (`WITH`) có tên.
- Dùng `CTE` tiền tổng hợp (`pre-aggregation`) để đưa từng bảng 1:N về đúng grain của phép `JOIN`, qua đó loại bỏ lỗi nhân bản dòng (`fan-out`, `chasm trap`) khi cộng tiền.
- Giải thích cơ chế `MATERIALIZED` / `NOT MATERIALIZED` và `predicate pushdown` trên PostgreSQL 12+ và SQLite 3.35+, từ đó quyết định khi nào giữ logic trong một câu `WITH`, khi nào tách ra `temporary table` hoặc bảng staging.
- Giải thích vì sao `UNION ALL` là lựa chọn mặc định trong analytics và pipeline, và chỉ ra chính xác các dòng `UNION` âm thầm gộp mất.
- Đối soát (`reconcile`) hai nguồn dữ liệu theo hai chiều bằng `EXCEPT`, hiểu vì sao `EXCEPT` an toàn với `NULL` hơn `NOT IN`, và dùng `EXCEPT ALL` (PostgreSQL) hoặc so khớp `COUNT(*)` theo khoá (SQLite) để bắt dòng bị quyết toán trùng.

## Lý thuyết

### 1. Subquery: ba vị trí và correlated subquery

Một `subquery` là một câu `SELECT` đặt trong ngoặc tròn bên trong câu lệnh khác. Có ba vị trí phổ biến. Mode SQL Tutorial (Using SQL Subqueries) minh hoạ subquery trong `FROM` và trong `WHERE` với `IN`; `scalar subquery` được mô tả ở PostgreSQL Section 4.2.11 (Scalar Subqueries) và SQLite SQL Language Expressions (Subquery Expressions), trang SQLite này cũng mô tả toán tử `EXISTS`.

| Vị trí | Hình dạng kết quả bắt buộc | Ví dụ |
|---|---|---|
| Trong `FROM` (`derived table`) | Một bảng bất kỳ, nên luôn đặt alias | `FROM (SELECT merchant_id, SUM(amount) AS s FROM gateway_txns GROUP BY merchant_id) AS agg` |
| Trong `WHERE` với `IN` / `EXISTS` | `IN`: một cột, nhiều dòng; `EXISTS`: chỉ quan tâm có dòng hay không | `WHERE txn_id IN (SELECT txn_id FROM refunds)` |
| `Scalar subquery` trong `SELECT` hoặc phép so sánh | Đúng một dòng, một cột | `(SELECT AVG(amount) FROM gateway_txns)` |

**Bẫy `scalar subquery` trả về nhiều dòng (khác biệt dialect):**

- **PostgreSQL** (Section 4.2.11): dùng một query trả về nhiều hơn một dòng hoặc nhiều hơn một cột làm `scalar subquery` là **lỗi**. Nếu trong một lần thực thi subquery trả về 0 dòng thì không lỗi, kết quả được coi là `NULL`.
- **SQLite** (SQL Language Expressions, Subquery Expressions): giá trị của subquery expression là **dòng đầu tiên** của kết quả, và là `NULL` nếu không có dòng nào. Nghĩa là SQLite **không báo lỗi** khi subquery trả nhiều dòng mà âm thầm lấy một dòng bất kỳ theo thứ tự quét. Một query "chạy được" trên SQLite có thể vỡ khi chuyển sang PostgreSQL, hoặc tệ hơn, cho số sai mà không ai biết.

**`Correlated subquery`** là subquery tham chiếu tới cột của query bên ngoài, ví dụ `WHERE x.merchant_id = t.merchant_id`. Tài liệu SQLite nêu rõ: correlated subquery được đánh giá lại mỗi lần cần kết quả, còn uncorrelated subquery chỉ đánh giá một lần rồi dùng lại. PostgreSQL mô tả các cột bên ngoài "đóng vai trò hằng số trong mỗi lần đánh giá" subquery. Optimizer có thể viết lại (decorrelate) một số dạng, nhưng bạn không nên dựa vào điều đó khi bảng ngoài lớn.

Dấu hiệu nên bỏ correlated subquery để chuyển sang `CTE` + `JOIN`:

- Cùng một subquery bị lặp ở cả `SELECT` (để hiển thị) lẫn `WHERE` (để lọc), như bài "giao dịch lớn hơn trung bình của merchant".
- Subquery lồng từ hai tầng trở lên, người đọc phải đọc từ trong ra ngoài.
- Bạn cần kiểm tra số liệu của bước trung gian khi debug.

Ngược lại, một điều kiện ngắn một tầng như `WHERE EXISTS (SELECT 1 FROM refunds r WHERE r.txn_id = t.txn_id)` vẫn rõ ràng và là cách viết chuẩn cho `semi-join`; không cần ép nó thành `CTE`.

---

### 2. CTE (WITH): đặt tên cho từng bước biến đổi

```sql
WITH step_1 AS (
  SELECT ...
),
step_2 AS (
  SELECT ... FROM step_1 ...   -- CTE sau được đọc CTE trước
)
SELECT ... FROM step_2;
```

Theo PostgreSQL Section 7.8, mỗi `WITH` query hoạt động như một bảng tạm chỉ tồn tại trong phạm vi **một câu lệnh**. Lợi ích thực tế khi viết pipeline phân tích:

- **Đọc từ trên xuống dưới** như một chuỗi bước, thay vì đọc từ trong ra ngoài.
- **Mỗi CTE có một grain rõ ràng.** Hãy tập thói quen ghi chú grain ngay trên mỗi CTE, ví dụ `-- grain: 1 dòng / merchant`. Khi grain của hai CTE khớp nhau, `JOIN` giữa chúng là 1:1 và không thể nhân bản dòng.
- **Debug từng bước:** thay `SELECT` cuối bằng `SELECT * FROM step_1` để kiểm tra số dòng và tổng tiền của bước đó trước khi đi tiếp.
- **Dùng lại:** một CTE có thể được tham chiếu nhiều lần trong câu lệnh, tránh copy-paste subquery.

`CTE` không tự động làm query nhanh hơn hay chậm hơn; nó là công cụ tổ chức logic. Hiệu năng phụ thuộc vào việc engine gộp (`inline`) hay vật chất hoá (`materialize`) CTE, xem mục 4.

**Giới hạn cú pháp trên SQLite** (The WITH Clause, Section 5): mệnh đề `WITH` phải đứng đầu một câu `SELECT` cấp cao nhất hoặc đầu một subquery, và không được đặt trước câu `SELECT` thứ hai trở đi của một `compound SELECT` (câu nối bằng `UNION` / `EXCEPT`). Muốn dùng CTE cho cả hai vế của `EXCEPT`, hãy khai báo tất cả CTE ở đầu câu lệnh rồi mới viết phép nối tập hợp.

---

### 3. Pre-aggregation: gom về đúng grain trước khi JOIN

Ở bài về `JOIN` bạn đã gặp `fan-out`: khi nối bảng giao dịch (1 dòng / giao dịch) với bảng hoàn tiền (1 dòng / lần hoàn tiền), một giao dịch có hai lần hoàn tiền sẽ xuất hiện hai lần, và `SUM(amount)` cộng tiền giao dịch đó hai lần. Biến thể nguy hiểm hơn là `chasm trap`: một bảng cha (merchant) nối đồng thời với hai bảng con 1:N độc lập (giao dịch và dòng quyết toán), tạo ra tích Descartes `n_giao_dịch x n_dòng_quyết_toán` cho mỗi merchant.

![Pre-aggregation prevents join fan-out](../../../assets/sql-for-analytics-04-pre-aggregation.png)
<!-- alt: Pre-aggregation in CTEs prevents join fan-out. Joining raw gateway transactions to raw refunds duplicates transaction T004 because it has two refunds, so the naive sum for merchant 20 is inflated to 3,340,000. Aggregating each table to merchant grain in its own CTE first and then left joining at one row per merchant gives the correct 2,700,000 captured and 440,000 refunded. -->

**Quy tắc:** trước khi `JOIN`, đưa mỗi bảng con về **đúng grain của kết quả cuối** (ví dụ 1 dòng / merchant) bằng một `CTE` có `GROUP BY` riêng, rồi mới nối các CTE đó với bảng cha bằng `LEFT JOIN`. Mode SQL Tutorial gọi hiện tượng nối hai bảng lớn rồi mới đếm là "data explosion" và khuyên tổng hợp riêng từng bảng trước khi nối; ngoài đúng số, cách này còn giúp phép đếm chạy trên tập nhỏ hơn nhiều.

Ba lưu ý khi áp dụng:

1. **Lọc đúng trong CTE.** Điều kiện nghiệp vụ (ví dụ chỉ lấy `status = 'captured'`) phải nằm trong CTE tổng hợp, nếu không giá trị trung bình hoặc tổng bị kéo lệch ngay từ bước đầu.
2. **`LEFT JOIN` + `COALESCE`.** Merchant không có hoàn tiền sẽ nhận `NULL` từ CTE hoàn tiền; `captured - NULL` ra `NULL` (bẫy lan truyền `NULL` ở [Bài 01](../01-select-filtering-null-logic/lesson.md)). Bọc `COALESCE(x, 0)` trước khi trừ.
3. **`SUM(DISTINCT amount)` không phải cách sửa.** Nó gộp cả các giá trị bằng nhau hợp lệ: hai học viên cùng đóng học phí `1,500,000` VND sẽ chỉ được tính một lần.

---

### 4. Giữ trong CTE hay tách ra temporary table / staging: MATERIALIZED và predicate pushdown

**PostgreSQL 12 trở lên** (Section 7.8.3):

- Một `WITH` query không đệ quy và không có side effect (là `SELECT` không chứa volatile function) **có thể được gộp (`fold` / `inline`) vào query cha** để hai tầng được tối ưu chung. Mặc định điều này xảy ra khi query cha tham chiếu CTE **đúng một lần**, và **không** xảy ra khi tham chiếu từ hai lần trở lên.
- CTE được tham chiếu nhiều lần thường được tính **một lần** cho mỗi lần chạy query cha. Mặt trái: optimizer **không thể đẩy điều kiện lọc của query cha xuống** (`predicate pushdown`) vào CTE đó, vì điều kiện chỉ áp cho một lần dùng mà kết quả CTE phục vụ mọi lần dùng. CTE bị tính đầy đủ như đã viết.
- `WITH w AS MATERIALIZED (...)` ép tính riêng CTE (thành một "rào chắn tối ưu", `optimization fence`); `WITH w AS NOT MATERIALIZED (...)` ép gộp vào query cha, chấp nhận rủi ro tính lặp nhưng cho phép điều kiện như `WHERE key = 123` dùng index của bảng gốc.
- Ví dụ trong tài liệu: `WITH w AS (SELECT * FROM big_table) SELECT * FROM w WHERE key = 123;` được gộp thành `SELECT * FROM big_table WHERE key = 123`, nên dùng được index trên `key`. Nếu `w` bị self-join hai lần, nó bị materialize thành bản sao tạm của `big_table` **không có index**; thêm `NOT MATERIALIZED` giúp điều kiện được áp thẳng vào lần quét `big_table`. Ngược lại, khi CTE chứa một hàm rất tốn kém và được dùng hai lần, `MATERIALIZED` đảm bảo hàm chỉ chạy một lần mỗi dòng.
- **Lưu ý phiên bản:** trước PostgreSQL 12, mọi CTE đều bị materialize. Thông báo phát hành PostgreSQL 12 ghi nhận việc CTE từ phiên bản này có thể được tự động inline. Các bài viết cũ khuyên "CTE luôn là optimization fence" chỉ đúng với PostgreSQL 11 trở về trước.

**SQLite 3.35.0 trở lên** (The WITH Clause, Section 4):

- `AS MATERIALIZED` và `AS NOT MATERIALIZED` là cú pháp ngoài chuẩn, chép từ PostgreSQL, và là **gợi ý không ràng buộc** cho planner.
- Với `MATERIALIZED`, CTE được tính ngay thành một bảng tạm (`ephemeral table`) trong bộ nhớ hoặc file tạm, nên mất cơ hội áp `query flattening` và `push-down optimization`; tài liệu gọi đây là "tính năng, không phải lỗi" để kiểm soát planner.
- Với `NOT MATERIALIZED`, CTE được thay như một subquery ở mọi chỗ xuất hiện ("đối xử như view hay subquery thông thường"), nhưng planner vẫn có quyền materialize nếu thấy tốt hơn.
- Khi không có gợi ý, SQLite tự chọn chiến lược, và tài liệu khuyến nghị **không dùng hai từ khoá này nếu không có lý do thuyết phục**.

**Temporary table và bảng staging** (dialect-specific, minh hoạ bằng PostgreSQL, không có trong lab vì lab chấm một câu lệnh mỗi bài):

```sql
-- PostgreSQL: bảng tạm sống trong session, tự xoá khi session kết thúc
CREATE TEMP TABLE stg_captured AS
SELECT merchant_id, SUM(amount) AS captured_amount
FROM gateway_txns
WHERE status = 'captured'
GROUP BY merchant_id;

CREATE INDEX ON stg_captured (merchant_id);  -- index trên bảng tạm cũng là tạm
ANALYZE stg_captured;                         -- autovacuum không analyze được bảng tạm
```

Theo PostgreSQL CREATE TABLE: bảng tạm tự động bị xoá khi hết session (hoặc khi hết transaction nếu khai báo `ON COMMIT`), mỗi session phải tự tạo bảng tạm của mình, index tạo trên bảng tạm cũng là tạm, và vì autovacuum không thể vacuum hay analyze bảng tạm, nên chạy `ANALYZE` sau khi nạp dữ liệu nếu bảng sẽ được dùng trong query phức tạp.

Bảng quyết định thực hành:

| Tình huống | Nên dùng |
|---|---|
| Logic 2 đến 5 bước, chỉ phục vụ một câu báo cáo, dữ liệu vừa phải | Chuỗi `CTE` trong một câu lệnh, để optimizer tự quyết |
| Cùng một kết quả trung gian được nhiều câu lệnh khác nhau dùng lại trong một job hoặc session | `temporary table` (CTE chỉ sống trong một câu lệnh) |
| Kết quả trung gian lớn, cần index và thống kê (`ANALYZE`) để các bước `JOIN` sau chọn plan tốt | `temporary table` có index + `ANALYZE` |
| Cần lưu lại checkpoint để kiểm toán, chạy lại (`rerun`) từng bước, hoặc nhiều pipeline tiêu thụ | Bảng staging bền vững (ví dụ model `stg_*` trong pipeline) |
| CTE bị dùng nhiều lần làm mất `predicate pushdown` và chậm | Thử `NOT MATERIALIZED` (kiểm tra bằng `EXPLAIN`), hoặc tách thành bảng tạm có index |

---

### 5. Set operations: quy tắc chung

Theo PostgreSQL Section 7.4 và SQLite SELECT:

- Hai vế phải **union compatible**: cùng số cột, kiểu dữ liệu tương ứng tương thích. Cột được ghép **theo vị trí, không theo tên**: nếu vế thứ hai viết đảo thứ tự `amount, merchant_id`, engine không báo lỗi khi kiểu tương thích (SQLite có kiểu động nên gần như luôn "tương thích") và dữ liệu bị trộn sai cột.
- Tên cột kết quả lấy từ vế `SELECT` đầu tiên; đặt alias ở vế đầu.
- `ORDER BY` và `LIMIT` viết ở cuối áp dụng cho **toàn bộ kết quả đã nối**: PostgreSQL nêu rõ `SELECT a FROM b UNION SELECT x FROM y LIMIT 10` nghĩa là `(... UNION ...) LIMIT 10`. Muốn `LIMIT` một vế, PostgreSQL cho phép bọc vế đó trong ngoặc; SQLite không cho đặt `ORDER BY` / `LIMIT` trong từng vế của compound, hãy bọc vế đó trong subquery ở `FROM`.
- **Độ ưu tiên (khác biệt dialect):** PostgreSQL cho `INTERSECT` ưu tiên cao hơn `UNION` và `EXCEPT` (hai toán tử sau kết hợp từ trái sang phải). SQLite nhóm các toán tử compound **từ trái sang phải** như nhau. Khi trộn nhiều loại toán tử, hãy tách từng phép thành CTE riêng để không phụ thuộc engine.
- **`NULL` trong set operations:** khi khử trùng lặp, `SELECT DISTINCT` và `UNION` coi các `NULL` là **không phân biệt** (SQLite NULL Handling). PostgreSQL Section 7.3.3 ghi rõ khi so dòng cho `DISTINCT`, "các giá trị NULL được coi là bằng nhau", và Section 7.4 nói `UNION` khử trùng "theo cùng cách như `DISTINCT`"; với `INTERSECT` và `EXCEPT`, Section 7.4 chỉ nói trùng lặp bị loại trừ khi không dùng `ALL`. Chuẩn SQL áp cùng ngữ nghĩa so dòng "không phân biệt" (kiểu `IS NOT DISTINCT FROM`) cho cả `INTERSECT` và `EXCEPT`, nhưng các tài liệu đã dẫn không viết riêng câu này, nên hãy tự kiểm chứng trên SQLite: `SELECT NULL EXCEPT SELECT NULL;` trả **0 dòng** (dòng `NULL` bên trái được coi là bằng dòng `NULL` bên phải). Điều này khác hẳn phép `=` trong `WHERE` / `ON`, vốn cho `UNKNOWN` khi gặp `NULL`.

---

### 6. Vì sao UNION ALL là mặc định trong analytics và pipeline

`UNION` = `UNION ALL` + khử trùng lặp trên **toàn bộ dòng** "theo cùng cách như `DISTINCT`" (PostgreSQL Section 7.4). Điều này gây hai vấn đề:

1. **Sai số liệu âm thầm.** Hai dòng khác nhau về nghiệp vụ nhưng giống hệt nhau trên các cột được chọn sẽ bị gộp làm một: hai học viên cùng trả `1,500,000` VND cho cùng merchant trong cùng ngày, hoặc hai lần hoàn tiền `120,000` VND cho hai món hàng giống nhau trong cùng một đơn. `UNION` xoá chúng mà không có cảnh báo, và chúng bị xoá kể cả khi trùng **giữa hai vế** chứ không chỉ trong một vế.
2. **Tốn chi phí.** Engine phải sort hoặc hash toàn bộ kết quả để tìm trùng; với tập lớn đây là bước đắt nhất của query. Tài liệu SQLite cũng ghi nhận trong CTE đệ quy, `UNION` buộc engine giữ lại toàn bộ nội dung đã sinh để kiểm tra trùng, còn `UNION ALL` thì không.

Vì vậy, mặc định dùng `UNION ALL` khi nối các nguồn (ví dụ tiền vào và tiền ra thành một sổ cái chuyển động tiền). Nếu thực sự có trùng lặp do nạp dữ liệu hai lần, hãy **khử trùng có chủ đích theo khoá nghiệp vụ** (ví dụ `txn_id`), không giao việc đó cho `UNION`. `UNION ALL` còn giữ lại "bằng chứng" trùng lặp để bạn đếm và cảnh báo.

---

### 7. Đối soát hai nguồn bằng EXCEPT và EXCEPT ALL

Bài toán điển hình: sổ cái của cổng thanh toán phải khớp với file quyết toán của ngân hàng. `A EXCEPT B` trả các dòng có trong `A` nhưng không có trong `B` (PostgreSQL Section 7.4). Mẫu đối soát chuẩn:

```sql
WITH gw AS (SELECT txn_id AS txn_ref, merchant_id, amount FROM gateway_txns WHERE status = 'captured'),
     bk AS (SELECT txn_ref, merchant_id, settled_amount AS amount FROM bank_settlements)
SELECT 'missing_in_bank' AS side, * FROM (SELECT * FROM gw EXCEPT SELECT * FROM bk) AS a
UNION ALL
SELECT 'missing_in_gateway', * FROM (SELECT * FROM bk EXCEPT SELECT * FROM gw) AS b;
```

Vì sao `EXCEPT` phát hiện sai lệch nhanh và chắc hơn các cách khác:

- **So sánh nguyên dòng.** Với `NOT EXISTS` hay `LEFT JOIN ... IS NULL` theo `txn_id`, bạn chỉ thấy giao dịch thiếu hẳn; muốn bắt lệch số tiền phải viết thêm điều kiện cho từng cột. `EXCEPT` trên `(txn_ref, merchant_id, amount)` bắt cả thiếu dòng lẫn lệch giá trị ở bất kỳ cột nào chỉ bằng một phép.
- **An toàn với `NULL`.** `NOT IN (SELECT txn_ref ...)` trả về **0 dòng** ngay khi subquery có một `txn_ref IS NULL`, vì nó là chuỗi phép so sánh `<>` ba giá trị và mọi so sánh với `NULL` cho `UNKNOWN`. `EXCEPT` không dùng phép so sánh đó: nó so nguyên dòng theo ngữ nghĩa tập hợp (kiểu `IS NOT DISTINCT FROM`), nên một dòng có mã tham chiếu `NULL` không bị bỏ qua và cũng không biến thành `UNKNOWN` như với `NOT IN`. Dòng ngân hàng `NULL` của merchant `40` hiện ra ở chiều `bank EXCEPT gateway` đơn giản vì không có dòng gateway nào bằng nó. Các `NULL` chỉ được coi là bằng nhau khi cùng một dòng chứa `NULL` có mặt ở cả hai vế (khi đó hai dòng triệt tiêu nhau), hoặc khi khử trùng các dòng `NULL` giống hệt nhau trong kết quả.
- **Phải chạy hai chiều.** `A EXCEPT B` không thấy dòng thừa bên `B`. Gắn nhãn `side` rồi nối hai chiều bằng `UNION ALL` cho ra một báo cáo chênh lệch duy nhất.
- **Đối soát theo dòng, không chỉ theo tổng.** Tổng tiền của một merchant có thể khớp tuyệt đối trong khi từng dòng lệch nhau (một giao dịch thiếu mã tham chiếu bù đúng một giao dịch không tìm thấy).

![Two-direction reconciliation with EXCEPT](../../../assets/sql-for-analytics-04-reconcile-except.png)
<!-- alt: Two-direction reconciliation with EXCEPT. The gateway ledger and the bank settlement file are compared in both directions with EXCEPT on the full row of reference, merchant and amount. Gateway minus bank finds T005 with a different amount and T010 without a bank reference, bank minus gateway finds the mismatched T005 line and a line with a NULL reference. EXCEPT removes duplicates, so the double-settled T007 is hidden; EXCEPT ALL in PostgreSQL or a count per key comparison in SQLite returns max of m minus n and zero copies and exposes it. -->

**Điểm mù của `EXCEPT`: trùng lặp.** `EXCEPT` khử trùng, nên nếu ngân hàng quyết toán **hai lần** cùng một giao dịch, `bank EXCEPT gateway` không trả dòng nào cho giao dịch đó (dòng đã có trong gateway). Đây chính là lỗi tốn tiền nhất trong đối soát.

- **`EXCEPT ALL` (chuẩn SQL, có trên PostgreSQL):** theo PostgreSQL SELECT reference, một dòng xuất hiện `m` lần bên trái và `n` lần bên phải sẽ xuất hiện `max(m - n, 0)` lần trong kết quả `EXCEPT ALL` (tương tự `INTERSECT ALL` cho `min(m, n)` lần). Giao dịch bị quyết toán hai lần, có một lần trong gateway, hiện ra đúng `1` lần.
- **SQLite không có `EXCEPT ALL`** (toán tử compound chỉ gồm `UNION`, `UNION ALL`, `INTERSECT`, `EXCEPT`). Cách giả lập khả chuyển: `GROUP BY` mỗi nguồn theo khoá so khớp kèm `COUNT(*) AS line_count`, rồi `LEFT JOIN` hai bản tổng hợp và giữ các khoá có `bank_lines - COALESCE(gateway_lines, 0) > 0`. Cột chênh lệch chính là `m - n`.

---

## Ví dụ

Các ví dụ dùng bộ dữ liệu của Lab (tiền VND kiểu `INTEGER`). Trích lược dữ liệu đầu vào:

`gateway_txns` (1 dòng / giao dịch ghi nhận ở cổng):

| txn_id | merchant_id | txn_date | amount | status |
|---|---|---|---|---|
| T001 | 10 | 2026-11-02 | 1500000 | captured |
| T002 | 10 | 2026-11-02 | 1500000 | captured |
| T003 | 10 | 2026-11-03 | 900000 | captured |
| T004 | 20 | 2026-11-02 | 640000 | captured |
| T005 | 20 | 2026-11-03 | 1200000 | captured |
| T006 | 20 | 2026-11-03 | 350000 | failed |
| T007 | 30 | 2026-11-02 | 4800000 | captured |
| T008 | 30 | 2026-11-04 | 2600000 | captured |
| T009 | 40 | 2026-11-03 | 410000 | captured |
| T010 | 40 | 2026-11-04 | 410000 | captured |
| T011 | 20 | 2026-11-04 | 860000 | captured |

`refunds` (1 dòng / lần hoàn tiền): `(1, T004, 120000)`, `(2, T004, 120000)`, `(3, T005, 200000)` ngày `2026-11-05`; `(4, T007, 800000)`, `(5, T008, 2600000)` ngày `2026-11-06`.

`bank_settlements` (1 dòng / dòng quyết toán ngân hàng gửi về): khớp với gateway ở T001, T002, T003, T004, T008, T009, T011; riêng T005 bị ghi `1020000`, T007 xuất hiện **hai dòng** `4800000`, T010 không có dòng nào, và có một dòng `txn_ref IS NULL` của merchant `40` số tiền `410000`.

### Ví dụ 1: Fan-out khi nối giao dịch với hoàn tiền, và cách sửa bằng CTE tiền tổng hợp

Bài toán: tổng tiền thu và tổng tiền hoàn của merchant `20`.

```sql
-- SAI: T004 có 2 lần hoàn tiền nên bị nhân đôi trước khi SUM
SELECT t.merchant_id,
       SUM(t.amount)        AS captured_amount,
       SUM(r.refund_amount) AS refunded_amount
FROM gateway_txns t
LEFT JOIN refunds r ON r.txn_id = t.txn_id
WHERE t.status = 'captured'
  AND t.merchant_id = 20
GROUP BY t.merchant_id;
```

Bảng trung gian sau `JOIN` có 4 dòng (`T004` hai lần, `T005`, `T011` với refund `NULL`), nên kết quả sai:

| merchant_id | captured_amount | refunded_amount |
|---|---|---|
| 20 | 3340000 | 440000 |

`captured_amount` bị thổi phồng đúng `640000` (tiền của T004 cộng thêm một lần). Cách sửa: gom mỗi bảng về grain 1 dòng / merchant rồi mới nối.

```sql
WITH captured AS (            -- grain: 1 dòng / merchant
  SELECT merchant_id, SUM(amount) AS captured_amount
  FROM gateway_txns
  WHERE status = 'captured'
  GROUP BY merchant_id
),
refunded AS (                 -- grain: 1 dòng / merchant
  SELECT t.merchant_id, SUM(r.refund_amount) AS refunded_amount
  FROM refunds r
  JOIN gateway_txns t ON t.txn_id = r.txn_id
  GROUP BY t.merchant_id
)
SELECT c.merchant_id,
       c.captured_amount,
       COALESCE(f.refunded_amount, 0) AS refunded_amount
FROM captured c
LEFT JOIN refunded f ON f.merchant_id = c.merchant_id
WHERE c.merchant_id = 20;
```

| merchant_id | captured_amount | refunded_amount |
|---|---|---|
| 20 | 2700000 | 440000 |

Mỗi CTE chỉ được tham chiếu một lần, nên trên PostgreSQL 12+ chúng đủ điều kiện được inline và điều kiện `merchant_id = 20` có cơ hội được đẩy xuống bước quét bảng.

---

### Ví dụ 2: UNION gộp mất dòng hợp lệ trong sổ cái chuyển động tiền

Bài toán: dựng sổ cái chuyển động tiền gồm tiền thu (dương) và tiền hoàn (âm), rồi đếm số chuyển động và tổng ròng.

```sql
WITH movements AS (
  SELECT merchant_id, txn_date AS movement_date, 'payment' AS movement_type, amount
  FROM gateway_txns
  WHERE status = 'captured'
  UNION ALL
  SELECT t.merchant_id, r.refunded_on, 'refund', -r.refund_amount
  FROM refunds r
  JOIN gateway_txns t ON t.txn_id = r.txn_id
)
SELECT COUNT(*) AS movement_count, SUM(amount) AS net_amount
FROM movements;
```

| movement_count | net_amount |
|---|---|
| 15 | 10980000 |

Nếu thay `UNION ALL` bằng `UNION`, kết quả thành `13 | 9600000`: dòng `(10, 2026-11-02, payment, 1500000)` của T002 trùng nguyên dòng với T001 nên bị xoá (mất `1,500,000`), và một trong hai dòng `(20, 2026-11-05, refund, -120000)` bị xoá (tổng ròng bị cộng dư `120,000`). Hai sai số ngược chiều nhau khiến lỗi rất khó nhận ra nếu chỉ nhìn tổng.

---

### Ví dụ 3: Đối soát gateway với ngân hàng: NOT IN, NOT EXISTS và EXCEPT

Bài toán: tìm giao dịch `captured` của gateway không khớp với file ngân hàng.

```sql
-- Cách 1 (SAI): NOT IN gặp NULL trong subquery
SELECT txn_id
FROM gateway_txns
WHERE status = 'captured'
  AND txn_id NOT IN (SELECT txn_ref FROM bank_settlements);
```

Kết quả: **0 dòng**. Vì `bank_settlements` có một dòng `txn_ref IS NULL`, với T010 biểu thức `'T010' NOT IN (..., NULL)` cho `UNKNOWN` và bị `WHERE` loại bỏ.

```sql
-- Cách 2 (THIẾU): NOT EXISTS chỉ so theo mã tham chiếu
SELECT t.txn_id, t.merchant_id, t.amount
FROM gateway_txns t
WHERE t.status = 'captured'
  AND NOT EXISTS (SELECT 1 FROM bank_settlements b WHERE b.txn_ref = t.txn_id);
```

Kết quả 1 dòng: `T010 | 40 | 410000`. T005 bị bỏ qua dù ngân hàng quyết toán thiếu `180,000`, vì mã tham chiếu vẫn tồn tại.

```sql
-- Cách 3 (ĐÚNG): EXCEPT so sánh nguyên dòng, an toàn với NULL
SELECT txn_id AS txn_ref, merchant_id, amount
FROM gateway_txns
WHERE status = 'captured'
EXCEPT
SELECT txn_ref, merchant_id, settled_amount
FROM bank_settlements
ORDER BY txn_ref;
```

| txn_ref | merchant_id | amount |
|---|---|---|
| T005 | 20 | 1200000 |
| T010 | 40 | 410000 |

Chiều ngược lại `bank EXCEPT gateway` trả `T005 | 20 | 1020000` và `NULL | 40 | 410000`, nhưng **không** trả T007 dù T007 bị quyết toán hai lần. Trên PostgreSQL (cú pháp không chạy được trên SQLite / sql.js):

```sql
-- PostgreSQL only
SELECT txn_ref, merchant_id, settled_amount FROM bank_settlements
EXCEPT ALL
SELECT txn_id, merchant_id, amount FROM gateway_txns WHERE status = 'captured'
ORDER BY txn_ref;
```

trả 3 dòng: `T005 | 20 | 1020000`, `T007 | 30 | 4800000` (vì `max(2 - 1, 0) = 1`), và `NULL | 40 | 410000` (PostgreSQL xếp `NULL` cuối khi `ASC`). Bài 5 của Lab giả lập đúng kết quả này trên SQLite.

---

## Lab

Thực hành trên bộ dữ liệu `merchant_accounts`, `gateway_txns`, `refunds` và `bank_settlements` (chạy ngay trên trình duyệt ở khung tương tác, hoặc trên SQLite 3, PostgreSQL, DuckDB). Mỗi bài giải bằng **một câu lệnh** (một `WITH ... SELECT` tính là một câu lệnh):

- Đề bài (tạo bảng, nạp dữ liệu mẫu và 6 bài tập tăng dần độ khó): [lab/exercise.sql](lab/exercise.sql)
- Lời giải kèm số dòng, giá trị kỳ vọng và phân tích bẫy: [lab/solution.sql](lab/solution.sql)

Sau khi hoàn thành Lab, làm bài quiz:

```bash
python scripts/quiz.py 40-courses/sql-for-analytics/04-ctes-subqueries-set-operations/quiz.yml
```

## Tóm tắt

- `Scalar subquery` phải trả đúng một dòng một cột: PostgreSQL báo lỗi nếu nhiều dòng, còn SQLite âm thầm lấy dòng đầu tiên; `correlated subquery` được đánh giá lại theo dòng ngoài, nên khi logic bị lặp hoặc lồng nhiều tầng, hãy chuyển sang chuỗi `CTE` có tên, mỗi CTE ghi rõ grain.
- Chống `fan-out` / `chasm trap` bằng `pre-aggregation`: `GROUP BY` từng bảng con về đúng grain kết quả trong CTE riêng (lọc nghiệp vụ ngay trong CTE), rồi `LEFT JOIN` với bảng cha và `COALESCE` về 0; `SUM(DISTINCT ...)` không phải cách sửa.
- PostgreSQL 12+ inline CTE không đệ quy, không side effect khi được tham chiếu một lần, và materialize khi tham chiếu nhiều lần (mất `predicate pushdown`); `MATERIALIZED` / `NOT MATERIALIZED` ép lựa chọn, SQLite 3.35+ coi chúng là gợi ý. Tách ra `temporary table` hoặc staging khi kết quả trung gian được nhiều câu lệnh dùng lại, cần index và `ANALYZE`, hoặc cần checkpoint để rerun.
- `UNION` khử trùng trên toàn dòng như `DISTINCT`, vừa đắt vừa xoá dòng hợp lệ giống nhau (cả trùng giữa hai vế); mặc định dùng `UNION ALL` và khử trùng có chủ đích theo khoá nghiệp vụ.
- Đối soát bằng `EXCEPT` theo hai chiều trên nguyên dòng: bắt cả thiếu dòng lẫn lệch giá trị, và không rơi vào bẫy `UNKNOWN` của `NOT IN` vì so dòng theo ngữ nghĩa tập hợp; `EXCEPT` không thấy dòng trùng, nên dùng `EXCEPT ALL` (`max(m - n, 0)` bản sao, PostgreSQL) hoặc so `COUNT(*)` theo khoá khi engine không hỗ trợ.

## Tự đúc kết vào hub note

Sau khi tự chạy xong Lab và làm Quiz, mở hub note [SQL for analytics](../../../10-knowledge/data-engineering/sql-for-analytics.md) và **tự viết bằng lời của bạn** câu trả lời cho 3 câu hỏi dưới mục `### 4. Subqueries, CTEs (WITH) và Set Operations (UNION ALL, EXCEPT)`: khi nào tách CTE và cách tiền tổng hợp chống fan-out; khi nào giữ CTE và khi nào tách temporary table / staging (kèm `MATERIALIZED`, `predicate pushdown`); vì sao mặc định `UNION ALL` và cách `EXCEPT` / `EXCEPT ALL` hỗ trợ đối soát. Đồng thời tự điền định nghĩa ngắn cho thuật ngữ `CTE (Common Table Expression)` trong mục `## Thuật ngữ cần nắm`. Khi đã giải thích trôi chảy không cần nhìn tài liệu, hãy đánh dấu `[x]` cho các câu hỏi đó.
