---
title: "Index và view"
type: lesson
domain: data-engineering
tags: [sql, sqlite, postgresql, indexes, b-tree, explain-query-plan, sargability, expression-index, partial-index, covering-index, views, instead-of-trigger, materialized-view]
status: growing
confidence: high
lang: vi
created: 2026-12-30
updated: 2026-12-30
sources:
  - "SQLite Documentation - EXPLAIN QUERY PLAN (id, parent, notused, detail; SCAN vs SEARCH; USING INDEX; USING COVERING INDEX; USING INTEGER PRIMARY KEY; USE TEMP B-TREE): https://www.sqlite.org/eqp.html"
  - "SQLite Documentation - The SQLite Query Optimizer Overview (leftmost prefix, LIKE optimization, skip-scan): https://www.sqlite.org/optoverview.html"
  - "SQLite Documentation - Query Planning (B-tree search vs linear scan): https://www.sqlite.org/queryplanner.html"
  - "SQLite Documentation - Indexes On Expressions (exact expression match, deterministic functions only, single-table scope): https://www.sqlite.org/expridx.html"
  - "SQLite Documentation - Partial Indexes (WHERE clause on CREATE INDEX, excluding NULLs, conditional uniqueness, SQLite 3.8.0+): https://www.sqlite.org/partialindex.html"
  - "SQLite Documentation - CREATE INDEX: https://www.sqlite.org/lang_createindex.html"
  - "SQLite Documentation - CREATE VIEW (views are strictly read-only in SQLite): https://www.sqlite.org/lang_createview.html"
  - "SQLite Documentation - CREATE TRIGGER (INSTEAD OF triggers on views): https://www.sqlite.org/lang_createtrigger.html"
  - "SQLite Documentation - SQLite Foreign Key Support (section 3 child key indexes): https://www.sqlite.org/foreignkeys.html"
  - "SQLite Documentation - Built-In Scalar SQL Functions (upper/lower ASCII-only without ICU): https://www.sqlite.org/lang_corefunc.html"
  - "Markus Winand, Use The Index, Luke! (B-tree anatomy, concatenated index leftmost prefix, obfuscated conditions, covering index, write overhead): https://use-the-index-luke.com/"
  - "PostgreSQL Documentation - Chapter 11 Indexes (sections 11.7, 11.8): https://www.postgresql.org/docs/current/indexes.html"
  - "PostgreSQL Documentation - CREATE VIEW (Simple Updatable Views, WITH CHECK OPTION): https://www.postgresql.org/docs/current/sql-createview.html"
  - "PostgreSQL Documentation - Rules and Materialized Views: https://www.postgresql.org/docs/current/rules-materializedviews.html"
  - "PostgreSQL Documentation - Using EXPLAIN: https://www.postgresql.org/docs/current/using-explain.html"
related:
  - ../../../10-knowledge/data-engineering/sql-fundamentals.md
  - ../03-keys-normalization/lesson.md
  - ../08-functions-cast-case/lesson.md
---
## Mục tiêu bài học

Sau bài học này, bạn có thể:

- Đọc đúng kết quả `EXPLAIN QUERY PLAN` của SQLite (`SCAN`, `SEARCH`, `USING INDEX`, `USING COVERING INDEX`, `USING INTEGER PRIMARY KEY`, `USE TEMP B-TREE`) và giải thích vì sao `WHERE UPPER(customer_name) = ?` biến thành `SCAN` dù `customer_name` đã có index.
- Tạo và kiểm chứng **expression index** (kèm lưu ý giới hạn ASCII của `UPPER()` trong SQLite mặc định), **composite index** theo quy tắc **leftmost prefix**, và **partial index** cho dữ liệu thưa hoặc ngoại lệ.
- Phân tích đánh đổi đọc/ghi của index: nêu được tình huống cụ thể khi thêm index làm bảng `transactions` ghi chậm hơn, đồng thời nhớ ngoại lệ bắt buộc nên đánh index cho cột foreign key ở bảng con.
- Giải thích vì sao `DELETE FROM v_active_accounts WHERE id = 7` báo lỗi trên SQLite, phân biệt với simple updatable view và `MATERIALIZED VIEW` của PostgreSQL, và chọn đúng cách xử lý trong nghiệp vụ ngân hàng (soft-close trên bảng gốc hoặc `INSTEAD OF` trigger có chủ đích).

## Lý thuyết

### 1. Index B-tree hoạt động thế nào

Một bảng không có index phù hợp buộc database đọc tuần tự từng dòng (**full table scan**, độ phức tạp `O(N)`). **Index** là một cấu trúc dữ liệu phụ (thường là **B-tree**) lưu bản sao của một hoặc vài cột đã được sắp xếp kèm con trỏ về dòng gốc, giúp tìm giá trị trong `O(log N)` bước mà không phải đọc cả bảng.

Trong SQLite (rowid table):

- Cột `INTEGER PRIMARY KEY` chính là alias của `rowid`, nên bảng gốc **đã được sắp theo cột này** và không cần thêm index phụ.
- Ràng buộc `UNIQUE` (và `PRIMARY KEY` không phải `INTEGER PRIMARY KEY`) tự động tạo một unique index nội bộ tên `sqlite_autoindex_<bảng>_<n>` (Bài 05).
- Mỗi **secondary index** lưu `(các_cột_được_index, rowid)`. Khi truy vấn lấy thêm cột không nằm trong index, SQLite tìm được `rowid` trong index rồi quay lại bảng gốc đọc dòng đầy đủ (**table lookup**).

Index không thay đổi kết quả logic của `SELECT`, chỉ thay đổi cách engine tìm và sắp xếp dòng.

---

### 2. Đọc `EXPLAIN QUERY PLAN` trên SQLite

Đặt `EXPLAIN QUERY PLAN` trước câu lệnh SQL (`SELECT`, `UPDATE`, `DELETE`) để xem kế hoạch thực thi mà không cần chạy toàn bộ dữ liệu lớn. Theo tài liệu `eqp.html`, kết quả gồm 4 cột: `id`, `parent`, `notused` (trường phụ nội bộ, không dùng để lập luận hoặc cố định giữa các phiên bản SQLite) và `detail` (mô tả chiến lược truy cập).

Từ SQLite 3.36.0 trở đi, cột `detail` bỏ từ `TABLE` sau `SCAN`/`SEARCH`. Các mẫu quan trọng cần nhận diện:

| Mẫu trong cột `detail` | Ý nghĩa |
|---|---|
| `SCAN customers` | Đọc tuần tự toàn bộ bảng gốc |
| `SEARCH customers USING INTEGER PRIMARY KEY (rowid=?)` | Tìm trực tiếp theo `INTEGER PRIMARY KEY` (nhanh nhất) |
| `SEARCH customers USING INDEX idx_name (customer_name=?)` | Dùng B-tree của `idx_name` tìm `rowid`, sau đó tra bảng gốc lấy cột còn thiếu |
| `SEARCH customers USING COVERING INDEX idx_name (customer_name=?)` | Mọi cột truy vấn cần đều đã nằm sẵn trong index (cộng `rowid`), **không phải chạm bảng gốc** |
| `SCAN transactions USING INDEX idx_pending_ts` | Quét toàn bộ một index (rất hiệu quả khi là partial index nhỏ hoặc đã đúng thứ tự `ORDER BY`; nếu `SELECT` lấy thêm cột ngoài index thì không còn là covering index) |
| `USE TEMP B-TREE FOR ORDER BY` (hoặc `GROUP BY`) | Engine phải dựng B-tree tạm để sắp xếp/gom nhóm vì không có index khớp thứ tự |

**Covering index** rất đáng giá với các báo cáo chỉ đọc vài cột cố định. Đặc biệt, vì mọi secondary index trên rowid table đều mang sẵn `rowid`, nên nếu `customer_id` là `INTEGER PRIMARY KEY` và truy vấn chỉ lấy `customer_id, customer_name`, index trên `(customer_name)` đã tự là covering index. Chỉ cần thêm cột `city` vào `SELECT`, kế hoạch đổi từ `USING COVERING INDEX` về `USING INDEX`.

---

### 3. Bẫy hàm bọc cột (non-sargable) và expression index

Trong thuật ngữ tối ưu SQL, điều kiện cho phép engine dùng index để tìm phạm vi trên B-tree gọi là **SARGable** (Search ARGument-able); tài liệu *Use The Index, Luke!* gọi tình huống ngược lại là điều kiện bị hàm che khuất (*obfuscated condition*). Khi bạn bọc cột đã đánh index vào một hàm, ví dụ `WHERE UPPER(customer_name) = ?` hay `WHERE date(txn_ts) = '2026-03-01'` (đã cảnh báo ở [Bài 08](../08-functions-cast-case/lesson.md)), điều kiện trở thành **non-sargable**.

Vì sao? B-tree `idx_customers_name(customer_name)` sắp xếp các giá trị **gốc** (`'An Nguyen'`, `'Binh Tran'`, ...). Query planner của SQLite không biết kết quả của hàm `UPPER(x)` nằm ở nhánh nào trong cây nếu không gọi hàm đó lên từng dòng. Hệ quả: dù index tồn tại, kế hoạch cho `WHERE customer_name = ?` là `SEARCH`, còn `WHERE UPPER(customer_name) = ?` tụt về `SCAN customers`.

![Plain B-tree index lookup vs wrapped expression scan](../../../assets/sql-fundamentals-09-sargable-vs-scan.png)
<!-- alt: Plain B-tree index lookup vs wrapped expression scan. A plain equality filter on customer_name traverses idx_customers_name directly with SEARCH, and becomes USING COVERING INDEX when all selected columns live in the index plus rowid. Wrapping the column in UPPER(customer_name) breaks the plain B-tree lookup and falls back to SCAN customers unless an expression index matching UPPER(customer_name) exists. On default SQLite without ICU, UPPER only folds ASCII characters. -->

Hai cách sửa chuẩn:

1. **Viết lại điều kiện để giữ nguyên cột thô:** với ngày giờ ISO-8601, đổi `WHERE date(txn_ts) = '2026-03-01'` thành khoảng nửa mở `WHERE txn_ts >= '2026-03-01' AND txn_ts < '2026-03-02'`.
2. **Dùng expression index hoặc collation index** khi thực sự cần tra cứu theo biểu thức (SQLite `expridx.html`, PostgreSQL `indexes.html` mục 11.7):
   - `CREATE INDEX idx_customers_upper_name ON customers (UPPER(customer_name));`
   - Hoặc cho ASCII không phân biệt hoa thường: `CREATE INDEX idx_customers_name_nocase ON customers (customer_name COLLATE NOCASE);` (truy vấn cần `COLLATE NOCASE` hoặc `LIKE` ở chế độ mặc định).

**Ba quy tắc khắt khe của expression index trên SQLite:**

- Biểu thức trong `WHERE`/`ORDER BY` phải **khớp chính xác** biểu thức trong `CREATE INDEX` (không suy luận đại số tương đương).
- Chỉ dùng được hàm **deterministic** (cùng đầu vào luôn cho cùng đầu ra như `UPPER()`, `LOWER()`, `ABS()`); hàm như `random()` hoặc `datetime('now')` bị cấm.
- Biểu thức chỉ được tham chiếu cột của chính bảng đó, không dùng subquery.

**Cảnh báo `UPPER()` với tiếng Việt.** Như [Bài 08](../08-functions-cast-case/lesson.md) đã kiểm chứng, `UPPER()` và `LOWER()` của SQLite mặc định **chỉ đổi ký tự ASCII** (cần nạp ICU extension để đổi Unicode đầy đủ). Với chuỗi `'Nguyễn Thị Mai'`, `UPPER()` trả về `'NGUYễN THị MAI'` (chữ `ễ` và `ị` không đổi). Vì vậy expression index trên `UPPER(customer_name)` chỉ giải quyết tốc độ, **không** giải quyết việc so khớp tiếng Việt có dấu; thực tế nên lưu thêm một cột đã chuẩn hoá ở tầng ứng dụng rồi đánh index cột đó.

**Tối ưu `LIKE` trên SQLite (`optoverview.html`).** SQLite chỉ dùng index cho `LIKE` khi: pattern không bắt đầu bằng wildcard (`'An%'` dùng được, `'%An'` thì không); cột bên trái có **`TEXT` affinity** (hoặc pattern không bắt đầu bằng chữ số hay dấu `-`, vì số không sắp theo thứ tự từ điển); hàm `LIKE` tích hợp không bị overload; ký tự `ESCAPE` (nếu có) là ASCII/1-byte UTF-8; và collation của index khớp chế độ hoa/thường (mặc định `case_sensitive_like = OFF` cần index `COLLATE NOCASE`; khi bật `PRAGMA case_sensitive_like = ON` cần index `BINARY`).

---

### 4. Composite index, leftmost prefix và partial index

**Composite index** (index nhiều cột), ví dụ `CREATE INDEX idx_txns_acc_status_ts_amt ON transactions (account_id, status, txn_ts, amount);`, sắp xếp theo cột thứ nhất trước; trong các dòng bằng nhau ở cột thứ nhất mới sắp theo cột thứ hai, và cứ thế tiếp tục.

- **Quy tắc leftmost prefix:** index chỉ duyệt hiệu quả khi `WHERE` ràng buộc từ **cột ngoài cùng bên trái**. Lọc `(account_id)` hoặc `(account_id, status)` hoặc `(account_id, status, txn_ts)` đều dùng tốt; lọc riêng `txn_ts` thì không.
- **Thứ tự cột:** đặt các cột lọc bằng (`=`) lên trước, cột lọc khoảng (`>`, `<`, `BETWEEN`) hoặc `ORDER BY` ở sau, và các cột payload chỉ xuất hiện trong `SELECT` ở cuối để biến index thành **covering index**.
- **Ngoại lệ skip-scan (SQLite):** nếu cột trái nhất có ít giá trị phân biệt và **trung bình khoảng 18+ dòng trùng trên mỗi giá trị**, SQLite có thể nhảy qua từng giá trị để tận dụng cột sau, nhưng **chỉ khi database đã chạy `ANALYZE`** để có thống kê trong `sqlite_stat1` (chưa chạy `ANALYZE`, SQLite mặc định đoán 10 dòng trùng nên không bao giờ chọn skip-scan).

**Partial index** (SQLite 3.8.0+ `partialindex.html`, PostgreSQL `indexes.html` mục 11.8) chỉ đánh index một **tập con** các dòng thoả điều kiện `WHERE` trong `CREATE INDEX`:

```sql
CREATE INDEX idx_txns_pending_ts
ON transactions (txn_ts)
WHERE status = 'pending';

CREATE UNIQUE INDEX idx_customers_email_uniq
ON customers (email)
WHERE email IS NOT NULL;
```

Hai ứng dụng rất thực dụng:

1. **Giảm chi phí cho trạng thái hiếm:** nếu 98% giao dịch đã `posted` và chỉ 2% đang `pending`, partial index `WHERE status = 'pending'` nhỏ hơn rất nhiều và **chỉ phải cập nhật khi ghi/sửa dòng `pending`**. Lưu ý: câu `SELECT` phải có điều kiện chứng minh được nó nằm trong tập con của index (`WHERE status = 'pending'`), nếu không query planner sẽ không dùng.
2. **Ràng buộc `UNIQUE` có điều kiện:** đảm bảo không trùng `email` ở những khách đã khai báo, đồng thời vẫn cho phép nhiều dòng `email IS NULL` (PostgreSQL và SQLite đều cho phép nhiều `NULL` trong `UNIQUE`, nhưng kết hợp `WHERE` rõ ràng hơn khi lọc các trạng thái nghiệp vụ khác như `WHERE closed_on IS NULL`).

---

### 5. Khi nào thêm index lại làm hệ thống chậm hơn

Index không miễn phí: mỗi index là một cây B-tree dư thừa cần được duy trì mỗi khi dữ liệu thay đổi. Với một bảng được ghi liên tục như **`transactions`**:

1. **Tăng chi phí ghi (`INSERT`, `UPDATE`, `DELETE`):** mỗi lần chèn một giao dịch mới, database không chỉ ghi vào bảng gốc mà còn phải tìm đúng lá B-tree và cập nhật **mọi** index trên bảng, dễ gây chia trang (**page split**), ghi thêm I/O và tăng thời gian giữ khoá ghi. Có 6 index rời rạc trên `transactions` đồng nghĩa 1 lần `INSERT` phải bảo trì 7 cấu trúc (1 bảng + 6 index).
2. **Tốn dung lượng đĩa và RAM cache:** index thừa đẩy các trang nóng (hot pages) của bảng và index thật sự cần thiết ra khỏi bộ đệm (page cache), làm cả **đọc lẫn ghi** chậm đi.
3. **Chi phí dư thừa trên cột ít giá trị phân biệt (low selectivity):** đánh index đơn thuần trên `status` khi 95% dòng là `'posted'` gần như không giúp lọc bớt bao nhiêu dòng khi tìm `'posted'`, nhưng vẫn thu phí ở mọi giao dịch ghi vào.
4. **Index trùng lặp (redundant index):** đã có composite index `(account_id, txn_ts)` thì thêm index đơn `(account_id)` gần như chỉ nhân đôi chi phí ghi.

**Ngoại lệ quan trọng từ [Bài 03](../03-keys-normalization/lesson.md):** cả SQLite (`foreignkeys.html` mục 3) lẫn PostgreSQL đều **không tự tạo index** cho cột foreign key ở bảng con. Nếu bảng `transactions` không có index bắt đầu bằng `account_id`, mỗi lần `DELETE` hoặc sửa khoá chính trên bảng cha `accounts`, database buộc phải **full table scan** toàn bộ `transactions` để kiểm tra ràng buộc toàn vẹn. Vì vậy cột child key của foreign key là một trong những ứng cử viên ưu tiên đánh index đầu tiên.

---

### 6. View: truy vấn đặt tên, lỗi `DELETE` và đối chiếu PostgreSQL

**View** (`CREATE VIEW`) là một truy vấn `SELECT` được đặt tên. View thông thường **không lưu sẵn dữ liệu trên đĩa**; mỗi khi bạn `SELECT` từ view, database gộp định nghĩa của view vào câu truy vấn và chạy trên các bảng gốc.

**Vì sao `DELETE FROM v_active_accounts WHERE id = 7` báo lỗi?**

- **Trên SQLite (`lang_createview.html`):** mọi view mặc định là **strictly read-only**. Bạn không thể chạy trực tiếp `INSERT`, `UPDATE` hay `DELETE` lên view; SQLite báo lỗi `cannot modify v_active_accounts because it is a view`.
- **Cách cho phép ghi qua view trên SQLite (`lang_createtrigger.html`):** gắn một **`INSTEAD OF` trigger** (`INSTEAD OF DELETE`, `INSTEAD OF UPDATE`, hoặc `INSTEAD OF INSERT`) lên view. Trigger sẽ chặn lệnh gốc và tự chạy câu lệnh tương ứng lên bảng thật.
- **Cách làm đúng trong nghiệp vụ ngân hàng:** hầu hết trường hợp **không nên** chạy `DELETE` lên tài khoản (dễ mất lịch sử giao dịch hoặc vướng FK từ `transactions`). Thay vào đó, **cập nhật trực tiếp bảng gốc** để đóng mềm (soft-close): `UPDATE accounts SET closed_on = '2026-03-31' WHERE account_id = 7 AND closed_on IS NULL;`. Chỉ gắn `INSTEAD OF DELETE` trigger khi hệ thống bắt buộc giữ giao diện view, và luôn ghi rõ hành vi soft-close trong tài liệu schema để đồng nghiệp không bất ngờ.

![Handling DELETE on a view in SQLite and PostgreSQL](../../../assets/sql-fundamentals-09-view-write-path.png)
<!-- alt: Handling DELETE on a view in SQLite and PostgreSQL. Running DELETE on v_active_accounts fails in SQLite unless an INSTEAD OF DELETE trigger is attached to route the command to the base table. In PostgreSQL, simple single-table views without GROUP BY, DISTINCT, LIMIT or aggregates are automatically updatable and translate the DELETE to accounts, which can break foreign keys or erase history. For banking, updating closed_on directly on the base accounts table is the recommended soft-close pattern. -->

**Đối chiếu PostgreSQL:**

| Tính năng | SQLite | PostgreSQL |
|---|---|---|
| Ghi trực tiếp lên view (`INSERT`/`UPDATE`/`DELETE`) | Không (báo lỗi nếu không có `INSTEAD OF` trigger) | **Có** với *simple updatable view* (đúng 1 bảng/view trong `FROM`, không có `GROUP BY`, `HAVING`, `DISTINCT`, `LIMIT`, `OFFSET`, `WITH`, `UNION`/`INTERSECT`/`EXCEPT`, aggregate, window function hay set-returning function) |
| `WITH [LOCAL \| CASCADED] CHECK OPTION` | Không hỗ trợ | Hỗ trợ (mặc định `CASCADED`), chặn `INSERT`/`UPDATE` làm dòng mới rơi ra ngoài điều kiện `WHERE` của view |
| `MATERIALIZED VIEW` | Không hỗ trợ gốc (phải tự tạo bảng summary + cập nhật bằng script/trigger) | Hỗ trợ gốc (`CREATE MATERIALIZED VIEW`), lưu kết quả trên đĩa, làm mới thủ công/định kỳ bằng `REFRESH MATERIALIZED VIEW [CONCURRENTLY]` (`CONCURRENTLY` cần có unique index để không khoá đọc) |
| Công cụ xem kế hoạch | `EXPLAIN QUERY PLAN` | `EXPLAIN` và `EXPLAIN ANALYZE` (thực thi thật và đo thời gian; cẩn thận khi chạy trên DML nếu không bọc `BEGIN ... ROLLBACK`) |

**Lưu ý bảo trì schema với view (SQLite):** khi bạn xoá và tạo lại bảng gốc (migration 12 bước ở Bài 05), nhớ kiểm tra và tạo lại mọi view phụ thuộc; tránh dùng `SELECT *` trong định nghĩa view production để không bị lệch cột khi bảng gốc thêm cột mới.

---

## Ví dụ

### Ví dụ 1: `WHERE customer_name = ?` vs `WHERE UPPER(customer_name) = ?` và bẫy ASCII

```sql
DROP TABLE IF EXISTS demo_customers;
CREATE TABLE demo_customers (
  customer_id   INTEGER PRIMARY KEY,
  customer_name TEXT NOT NULL,
  city          TEXT NOT NULL
);
CREATE INDEX idx_demo_cust_name ON demo_customers (customer_name);

INSERT INTO demo_customers (customer_id, customer_name, city) VALUES
  (101, 'An Nguyen',      'Hanoi'),
  (102, 'Binh Tran',      'HCMC'),
  (108, 'Nguyễn Thị Mai', 'Hanoi');

-- 1) Non-covering lookup: cot city khong co trong index
EXPLAIN QUERY PLAN
SELECT customer_id, customer_name, city
FROM demo_customers
WHERE customer_name = 'An Nguyen';

-- 2) Covering lookup: customer_id la rowid, da co san trong index
EXPLAIN QUERY PLAN
SELECT customer_id, customer_name
FROM demo_customers
WHERE customer_name = 'An Nguyen';

-- 3) Non-sargable: ham UPPER() pha vo index thuong -> SCAN
EXPLAIN QUERY PLAN
SELECT customer_id, customer_name, city
FROM demo_customers
WHERE UPPER(customer_name) = 'AN NGUYEN';

-- 4) Sua bang expression index
CREATE INDEX idx_demo_cust_upper ON demo_customers (UPPER(customer_name));
EXPLAIN QUERY PLAN
SELECT customer_id, customer_name, city
FROM demo_customers
WHERE UPPER(customer_name) = 'AN NGUYEN';

-- 5) Kiem tra gioi han ASCII cua UPPER()
SELECT customer_id,
       customer_name,
       UPPER(customer_name) AS up_name
FROM demo_customers
ORDER BY customer_id;
```

Tóm tắt cột `detail` của `EXPLAIN QUERY PLAN` (4 câu trên):

1. `SEARCH demo_customers USING INDEX idx_demo_cust_name (customer_name=?)`
2. `SEARCH demo_customers USING COVERING INDEX idx_demo_cust_name (customer_name=?)`
3. `SCAN demo_customers`
4. `SEARCH demo_customers USING INDEX idx_demo_cust_upper (<expr>=?)`

Kết quả truy vấn 5:

| customer_id | customer_name | up_name |
|---|---|---|
| 101 | An Nguyen | AN NGUYEN |
| 102 | Binh Tran | BINH TRAN |
| 108 | Nguyễn Thị Mai | NGUYễN THị MAI |

Expression index giúp câu 4 quay lại `SEARCH`, nhưng **không** đổi được chữ `ễ` và `ị` trong tên khách hàng 108; truy vấn `WHERE UPPER(customer_name) = 'NGUYỄN THỊ MAI'` vẫn bỏ sót dòng 108.

---

### Ví dụ 2: Partial index cho bảng `transactions` ghi liên tục

Giả sử hệ thống vận hành chỉ thường xuyên quét hàng đợi giao dịch đang `pending` (chiếm tỷ lệ rất nhỏ trong bảng `transactions` lớn).

```sql
DROP TABLE IF EXISTS demo_txns;
CREATE TABLE demo_txns (
  txn_id     INTEGER PRIMARY KEY,
  account_id INTEGER NOT NULL,
  txn_ts     TEXT NOT NULL,
  status     TEXT NOT NULL,
  amount     INTEGER NOT NULL
);
CREATE INDEX idx_demo_txns_pending_ts
ON demo_txns (txn_ts)
WHERE status = 'pending';

INSERT INTO demo_txns (txn_id, account_id, txn_ts, status, amount) VALUES
  (1, 1, '2026-03-01 09:00:00', 'posted',   1000000),
  (2, 1, '2026-03-02 10:00:00', 'pending',   500000),
  (3, 2, '2026-03-03 11:00:00', 'reversed',  200000);

EXPLAIN QUERY PLAN
SELECT txn_id, txn_ts
FROM demo_txns
WHERE status = 'pending'
ORDER BY txn_ts;

EXPLAIN QUERY PLAN
SELECT txn_id, txn_ts
FROM demo_txns
WHERE status = 'pending'
  AND txn_ts >= '2026-03-02'
ORDER BY txn_ts;
```

- Câu 1 chỉ quét cây index nhỏ chứa riêng dòng `pending` (đã sắp theo `txn_ts`, không cần `TEMP B-TREE` cho `ORDER BY`, và vì `txn_id` là `rowid` nên index phủ toàn bộ cột truy vấn): `SCAN demo_txns USING COVERING INDEX idx_demo_txns_pending_ts`.
- Câu 2 thêm điều kiện khoảng trên `txn_ts`, chuyển thành `SEARCH demo_txns USING COVERING INDEX idx_demo_txns_pending_ts (txn_ts>?)`.
- Khi ghi thêm giao dịch `'posted'`, SQLite **không phải chèn vào `idx_demo_txns_pending_ts`**, giảm đáng kể chi phí ghi so với một index đầy đủ trên `(status, txn_ts)`.

---

### Ví dụ 3: Sửa lỗi `DELETE FROM v_active_accounts` trên SQLite

```sql
DROP VIEW IF EXISTS v_demo_active;
DROP TABLE IF EXISTS demo_accounts;
CREATE TABLE demo_accounts (
  account_id INTEGER PRIMARY KEY,
  balance    INTEGER NOT NULL CHECK (balance >= 0),
  closed_on  TEXT
);
INSERT INTO demo_accounts (account_id, balance, closed_on) VALUES
  (7, 19000000, NULL),
  (8, 0,        NULL);

CREATE VIEW v_demo_active AS
SELECT account_id, balance
FROM demo_accounts
WHERE closed_on IS NULL;

-- Loi: cannot modify v_demo_active because it is a view
-- DELETE FROM v_demo_active WHERE account_id = 7;

-- Cach 1 (khuyen dung): dong mem truc tiep tren bang goc
UPDATE demo_accounts
SET closed_on = '2026-03-31'
WHERE account_id = 7 AND closed_on IS NULL;

SELECT account_id, balance, closed_on FROM demo_accounts ORDER BY account_id;
```

| account_id | balance | closed_on |
|---|---|---|
| 7 | 19000000 | 2026-03-31 |
| 8 | 0 | *NULL* |

Tài khoản 7 vẫn tồn tại trong `demo_accounts` (giữ nguyên số dư và lịch sử giao dịch nếu có bảng con tham chiếu), đồng thời không còn xuất hiện trong `SELECT * FROM v_demo_active;`. Nếu thực sự cần giữ giao diện `DELETE` trên view, dùng `INSTEAD OF DELETE` trigger (xem Bài 6 trong lab).

---

## Lab

Thực hành 6 bài tập tăng dần trên bộ dữ liệu ngân hàng giả lập (`customers`, `accounts`, `transactions`, `v_active_accounts`):

- Đề bài: [lab/exercise.sql](lab/exercise.sql)
- Đáp án và giải thích bẫy: [lab/solution.sql](lab/solution.sql)

Chạy quiz kiểm tra hiểu sâu:

```bash
python scripts/quiz.py 40-courses/sql-fundamentals/09-indexes-views/quiz.yml
```

## Tóm tắt

- `EXPLAIN QUERY PLAN` cho biết engine dùng `SCAN` (đọc hết `O(N)`), `SEARCH ... USING INDEX` (tìm `O(log N)` rồi tra bảng gốc) hay `USING COVERING INDEX` (chỉ đọc index, không chạm bảng gốc). Đừng dựa vào cột `notused`.
- Bọc cột vào hàm (`UPPER(customer_name)`, `date(txn_ts)`) làm mất khả năng dùng B-tree thường. Sửa bằng cách viết lại điều kiện giữ cột thô, hoặc dùng expression index (cùng nhớ `UPPER()` của SQLite mặc định chỉ đổi ASCII).
- Composite index tuân theo quy tắc **leftmost prefix** (lọc `=` trước, khoảng/`ORDER BY` sau, payload cuối); skip-scan trên SQLite chỉ xảy ra khi đã chạy `ANALYZE` và cột đầu ít giá trị phân biệt.
- Mỗi index làm chậm `INSERT`/`UPDATE`/`DELETE` và tốn cache. Tránh index thừa/low-selectivity trên bảng ghi dày như `transactions`; ưu tiên **partial index** cho tập con hiếm và **index cho child key của foreign key**.
- View thông thường chỉ là truy vấn đặt tên, không lưu dữ liệu. SQLite khoá view ở chế độ read-only trừ khi gắn `INSTEAD OF` trigger; PostgreSQL cho ghi trực tiếp trên simple updatable view và hỗ trợ `WITH CHECK OPTION` cũng như `MATERIALIZED VIEW`.
- Trong nghiệp vụ ngân hàng, đóng tài khoản bằng `UPDATE ... SET closed_on = ...` trên bảng gốc thay vì xoá cứng qua view hay bảng.

## Tự đúc kết vào hub note

Sau khi hoàn thành lab và quiz, mở hub note [SQL fundamentals](../../../10-knowledge/data-engineering/sql-fundamentals.md) và tự viết lại bằng lời mình (không sao chép nguyên văn từ bài này):

- Ba câu hỏi kiểm tra trong mục `### 9. Index và view`.
- Định nghĩa ngắn gọn cho thuật ngữ `index` trong mục `## Thuật ngữ cần nắm`.
