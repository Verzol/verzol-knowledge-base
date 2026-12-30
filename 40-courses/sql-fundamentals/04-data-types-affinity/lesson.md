---
title: "Kiểu dữ liệu: type affinity của SQLite và static types của PostgreSQL"
type: lesson
domain: data-engineering
tags: [sql, sqlite, postgresql, data-types, type-affinity, storage-class, strict-tables, floating-point, money, minor-units, boolean, date-time, sort-order, data-quality]
status: growing
confidence: high
lang: vi
created: 2026-11-25
updated: 2026-11-25
sources:
  - "SQLite Documentation - Datatypes In SQLite (1 storage classes; 2.1 Boolean datatype; 2.2 Date and time datatype; 3 type affinity, 3.1 determination of column affinity (no declared type or BLOB gives BLOB affinity), 3.1.1 affinity name examples; 3.2 affinity of expressions (every table column has an affinity; literals, +X and operator results have no affinity); 4.1 sort order; 4.2 type conversions prior to comparison; 4.3 comparison example; note that VARCHAR(255) length arguments are ignored): https://www.sqlite.org/datatype3.html"
  - "SQLite Documentation - STRICT Tables (3.37.0; allowed datatypes INT, INTEGER, REAL, TEXT, BLOB, ANY; coercion by the usual affinity rules; SQLITE_CONSTRAINT_DATATYPE when a value cannot be losslessly converted; ANY in STRICT vs non-STRICT ('000123' example); 'ON CONFLICT clauses work the same' and 'UNIQUE constraints work the same'; older versions cannot open; PRAGMA integrity_check): https://www.sqlite.org/stricttables.html"
  - "SQLite Documentation - Quirks, Caveats, and Gotchas In SQLite, section 3 Flexible Typing (3.1 No Separate BOOLEAN Datatype, 3.2 No Separate DATETIME Datatype, 3.3 The datatype is optional; VARCHAR(50) stores 2000 characters): https://www.sqlite.org/quirks.html"
  - "SQLite Documentation - Floating Point Numbers (floating point values are approximate; only .00, .25, .50, .75 cents are exact; 15-digit rounding before 3.52.0, adaptive 15/17 digits from 3.52.0; decimal extension): https://www.sqlite.org/floatingpoint.html"
  - "SQLite Documentation - Built-in Aggregate Functions (max() returns the value that would be returned last in an ORDER BY; sum() of non-integer inputs is an approximation): https://www.sqlite.org/lang_aggfunc.html"
  - "SQLite Documentation - SQL Language Expressions (CAST: TEXT to INTEGER takes the longest integer prefix, REAL to INTEGER truncates toward zero; boolean expressions are cast to NUMERIC, zero is false): https://www.sqlite.org/lang_expr.html"
  - "SQLite Documentation - The ON CONFLICT Clause (ON CONFLICT is allowed on UNIQUE, NOT NULL and PRIMARY KEY constraints only; IGNORE skips the violating row; the page does not mention STRICT datatype errors): https://www.sqlite.org/lang_conflict.html"
  - "SQLite Documentation - Date And Time Functions (julianday, unixepoch since 3.38.0, datetime with 'unixepoch' modifier): https://www.sqlite.org/lang_datefunc.html"
  - "PostgreSQL Documentation - 8.1 Numeric Types (integer/bigint ranges, numeric(p,s) exact and recommended for monetary amounts, rounding to scale, real/double precision inexact): https://www.postgresql.org/docs/current/datatype-numeric.html"
  - "PostgreSQL Documentation - Chapter 8 Data Types, 8.3 Character Types (varchar(n) longer string is an error), 8.5 Date/Time Types (date, timestamp, timestamptz stored in UTC), 8.6 Boolean Type: https://www.postgresql.org/docs/current/datatype.html"
  - "PostgreSQL Documentation - 4.1.2.6 Numeric Constants (constants with a decimal point are initially presumed to be numeric): https://www.postgresql.org/docs/current/sql-syntax-lexical.html"
related:
  - ../../../10-knowledge/data-engineering/sql-fundamentals.md
---
## Mục tiêu bài học

Sau bài học này, bạn có thể:

- Phân biệt **storage class** (kiểu của từng giá trị: `NULL`, `INTEGER`, `REAL`, `TEXT`, `BLOB`) với **type affinity** (kiểu "ưu tiên" của một cột), áp dụng năm luật để suy ra affinity từ declared type, rồi dự đoán và kiểm chứng bằng `typeof()` điều gì xảy ra khi `INSERT 'N/A'` vào cột `amount INTEGER` của một bảng thường.
- Dự đoán kết quả so sánh và sắp xếp khi một cột chứa lẫn nhiều storage class (TEXT `'100'` so với INTEGER `100`, `NULL` đứng đầu, mọi TEXT đứng sau mọi số), và nhận ra các bẫy đi kèm: `MAX()` trả về `'N/A'`, boolean `'true'` dạng text, ngày `'20261003'` biến thành số.
- Giải thích vì sao `SELECT 0.1 + 0.2 = 0.3;` trả về `0` trên SQLite, vì sao `CAST(4.35 * 100 AS INTEGER)` ra `434`, và vì sao tiền phải lưu bằng `INTEGER` theo minor units trên SQLite (hoặc `numeric(p,s)` trên PostgreSQL).
- Khai báo bảng `STRICT` (SQLite 3.37.0+), biết danh sách kiểu được phép, vai trò của `ANY`, thông báo lỗi `cannot store TEXT value in INTEGER column ...`, và vì sao không nên trông vào `INSERT OR IGNORE` để bỏ qua lỗi này; từ đó cân nhắc được khi nào `STRICT` có lợi và khi nào nó gây vướng.
- Đối chiếu mỗi lựa chọn kiểu trong SQLite với static types của PostgreSQL: `integer`/`bigint`, `numeric(p,s)`, `text`/`varchar(n)`, `boolean`, `date`, `timestamp`, `timestamptz`.

## Lý thuyết

### 1. Hai khái niệm khác nhau: storage class của giá trị và affinity của cột

Ở PostgreSQL, kiểu gắn vào **cột**: cột `integer` chỉ chứa số nguyên, mọi giá trị khác bị từ chối ngay lúc ghi. SQLite (bảng thường, không `STRICT`) làm khác: kiểu gắn vào **từng giá trị**. Tài liệu *Datatypes In SQLite* gọi đó là `dynamic typing`, và mọi cột (trừ `INTEGER PRIMARY KEY`) đều có thể chứa giá trị thuộc bất kỳ storage class nào.

Năm storage class (theo *Datatypes In SQLite*, mục 1):

| Storage class | Ý nghĩa |
|---|---|
| `NULL` | Giá trị NULL |
| `INTEGER` | Số nguyên có dấu, lưu trong 0, 1, 2, 3, 4, 6 hoặc 8 byte tuỳ độ lớn (tối đa như `bigint` 64-bit) |
| `REAL` | Số thực dấu phẩy động, IEEE 754 8 byte (binary64) |
| `TEXT` | Chuỗi, lưu theo encoding của database (UTF-8, UTF-16BE hoặc UTF-16LE) |
| `BLOB` | Dữ liệu nhị phân, lưu đúng như đầu vào |

Hàm `typeof(x)` trả về tên storage class của **giá trị** dưới dạng chữ thường: `'null'`, `'integer'`, `'real'`, `'text'`, `'blob'`. Đây là công cụ kiểm chứng chính của bài này.

Declared type của cột (`INTEGER`, `VARCHAR(10)`, `DATE`...) không ép kiểu tuyệt đối; nó chỉ quyết định **type affinity**: kiểu mà SQLite sẽ **cố** chuyển giá trị sang khi ghi, nếu việc chuyển đổi không làm mất thông tin. Tài liệu *Quirks* (mục 3) tóm tắt: datatype là "advisory rather than mandatory".

### 2. Năm luật xác định affinity từ declared type

SQLite không có danh sách tên kiểu cố định. Nó kiểm tra **chuỗi con** trong tên kiểu khai báo (không phân biệt hoa thường) theo đúng thứ tự dưới đây; luật đầu tiên khớp sẽ thắng (*Datatypes In SQLite*, mục 3.1):

1. Chứa `INT` thì affinity là `INTEGER`.
2. Chứa `CHAR`, `CLOB` hoặc `TEXT` thì affinity là `TEXT` (vì vậy `VARCHAR` là `TEXT`).
3. Chứa `BLOB`, hoặc không khai báo kiểu, thì affinity là `BLOB` (không chuyển đổi gì).
4. Chứa `REAL`, `FLOA` hoặc `DOUB` thì affinity là `REAL`.
5. Còn lại thì affinity là `NUMERIC`.

![SQLite column affinity: five rules tested in order on the declared type name](../../../assets/sql-fundamentals-04-affinity-rules.png)
<!-- alt: SQLite column affinity rules. The declared type name of a column is tested against five substring rules in order and the first match wins. Contains INT gives INTEGER affinity. Otherwise CHAR, CLOB or TEXT gives TEXT affinity. Otherwise BLOB or no declared type gives BLOB affinity, which applies no conversion. Otherwise REAL, FLOA or DOUB gives REAL affinity. Everything else, including DECIMAL, BOOLEAN, DATE and STRING, gives NUMERIC affinity. Every table column ends up with exactly one of these five affinities. -->

Các hệ quả dễ gây bất ngờ, đều được tài liệu nêu rõ:

- `CHARINT` khớp cả luật 1 và luật 2, nhưng luật 1 đứng trước nên affinity là `INTEGER`.
- `FLOATING POINT` có affinity `INTEGER`, không phải `REAL`, vì chữ `POINT` chứa `INT`.
- `STRING` có affinity `NUMERIC`, không phải `TEXT`: một mã khách hàng `'007'` lưu vào cột `STRING` sẽ thành số `7`.
- `DECIMAL(10,2)`, `BOOLEAN`, `DATE`, `DATETIME` đều rơi vào luật 5, tức `NUMERIC`.
- Con số trong ngoặc như `VARCHAR(255)` **bị bỏ qua**: SQLite không giới hạn độ dài chuỗi (ngoài giới hạn toàn cục `SQLITE_MAX_LENGTH`). *Quirks* lấy ví dụ một chuỗi 2000 ký tự lưu vào `VARCHAR(50)` vẫn được giữ nguyên, không lỗi, không cắt.

### 3. Affinity làm gì khi INSERT

Mỗi affinity có một quy tắc chuyển đổi khi ghi (*Datatypes In SQLite*, mục 3):

| Affinity | Giá trị TEXT đi vào | Giá trị số đi vào |
|---|---|---|
| `TEXT` | Giữ nguyên | Đổi thành TEXT (`100` thành `'100'`) |
| `NUMERIC` | Nếu là literal số nguyên hoặc số thực **viết đúng dạng** thì đổi sang `INTEGER` hoặc `REAL`; nếu không thì giữ nguyên TEXT. Literal hex như `'0x1F'` không tính là đúng dạng | REAL biểu diễn chính xác được bằng số nguyên thì đổi thành `INTEGER` (`3.0` thành `3`) |
| `INTEGER` | Như `NUMERIC` | Như `NUMERIC`. Khác biệt duy nhất với `NUMERIC` chỉ lộ ra trong biểu thức `CAST` |
| `REAL` | Như `NUMERIC` | Ép số nguyên thành REAL (`100` thành `100.0`) |
| `BLOB` | Giữ nguyên | Giữ nguyên |

`NULL` và `BLOB` không bao giờ bị chuyển đổi. Áp dụng vào câu hỏi của hub note, với cột `amount INTEGER` trong bảng thường:

- `'250000'` là literal số nguyên đúng dạng, nên thành `INTEGER 250000`.
- `'1200000.0'` là literal số thực đúng dạng và biểu diễn chính xác được bằng số nguyên, nên thành `INTEGER 1200000` (tài liệu lấy ví dụ `'3.0e+5'` thành `300000`).
- `12.5` không thể thành số nguyên mà không mất phần lẻ, nên **giữ là `REAL 12.5`**: cột `INTEGER` không cắt phần thập phân.
- `'N/A'` và `'1,500,000'` không phải literal số đúng dạng, nên **giữ nguyên là TEXT**, và không có lỗi nào được báo.

Đây chính là khác biệt lớn nhất với PostgreSQL: dữ liệu bẩn không bị chặn ở cửa, nó lặng lẽ nằm trong bảng dưới dạng TEXT và chỉ lộ ra khi bạn tính toán hay so sánh.

### 4. So sánh và sắp xếp giữa các storage class

**Thứ tự giữa các storage class** (*Datatypes In SQLite*, mục 4.1): `NULL` nhỏ hơn mọi giá trị; `INTEGER` và `REAL` so sánh với nhau theo giá trị số và nhỏ hơn mọi `TEXT` hoặc `BLOB`; `TEXT` so sánh với nhau theo collating sequence (mặc định `BINARY`) và nhỏ hơn mọi `BLOB`. Khi `ORDER BY`, không có chuyển đổi storage class nào xảy ra trước khi sắp xếp. Hệ quả:

- Cột lẫn kiểu được sắp: `NULL` trước, rồi các số theo giá trị, rồi các chuỗi theo thứ tự byte (`'1,500,000'` đứng trước `'N/A'` vì ký tự `1` có mã nhỏ hơn `N`).
- `max()` trả về giá trị "sẽ đứng cuối trong `ORDER BY`" (*Built-in Aggregate Functions*), nên chỉ một ô `'N/A'` cũng đủ làm `MAX(amount)` trả về `'N/A'` thay vì số lớn nhất.
- Một cột `TEXT` chứa số sắp theo kiểu từ điển: `'100' < '25' < '9'`.

**Ai có affinity, ai không** (*Datatypes In SQLite*, mục 3.2): **mọi cột của bảng đều có affinity**, đúng một trong năm loại ở mục 2. Cột khai báo `BLOB` hoặc không khai báo kiểu có affinity `BLOB` (không chuyển đổi gì), chứ không phải "không có affinity". Chỉ **biểu thức** mới có thể không có affinity: literal như `100` hay `'100'`, biểu thức dạng `+X`, kết quả của một toán tử. Hai trường hợp này phải tách bạch vì luật so sánh đối xử với chúng khác nhau.

**Affinity được áp dụng trước khi so sánh** (*Datatypes In SQLite*, mục 4.2), theo thứ tự:

1. Nếu một vế có affinity `INTEGER`, `REAL` hoặc `NUMERIC` và vế kia có affinity `TEXT`, `BLOB` hoặc không có affinity, thì áp dụng `NUMERIC` affinity cho vế kia.
2. Nếu một vế có affinity `TEXT` và vế kia **không có affinity**, thì áp dụng `TEXT` affinity cho vế kia.
3. Ngoài ra thì so sánh nguyên trạng.

Vì vậy:

- Cột `INTEGER` so với `'100'`: luật 1, literal được áp dụng `NUMERIC` affinity, thành `100`, so sánh theo số.
- Cột `TEXT` so với `100`: luật 2, literal được áp dụng `TEXT` affinity, thành `'100'`, so sánh theo chuỗi.
- Cột affinity `BLOB` (không khai báo kiểu, thường gặp ở bảng cấu hình key-value) so với literal: luật 1 không khớp vì không vế nào có affinity số, luật 2 không khớp vì không vế nào có affinity `TEXT`. Kết quả là **không có chuyển đổi**, nên TEXT `'100'` không bao giờ bằng INTEGER `100` (INTEGER luôn nhỏ hơn TEXT).

### 5. Boolean và ngày giờ: SQLite không có kiểu riêng

**Boolean** (*Datatypes In SQLite* mục 2.1, *Quirks* mục 3.1): không có storage class boolean. Giá trị đúng/sai được lưu là `INTEGER` `1` và `0`. Từ 3.23.0, SQLite nhận từ khoá `TRUE` và `FALSE`, nhưng đó chỉ là cách viết khác của literal `1` và `0`. Cột khai báo `BOOLEAN` có affinity `NUMERIC`, nên nếu file nguồn ghi chuỗi `'true'` thì chuỗi đó được giữ nguyên là TEXT. Khi một biểu thức được dùng làm điều kiện, SQLite chuyển nó sang `NUMERIC` như `CAST` (*SQL Language Expressions*), và `'true'` chuyển thành `0`, tức là **sai**.

**Ngày giờ** (*Datatypes In SQLite* mục 2.2, *Quirks* mục 3.2): không có kiểu `DATE`/`DATETIME`. Ba cách lưu được các hàm ngày giờ hiểu:

| Cách lưu | Storage class | Ví dụ |
|---|---|---|
| Chuỗi ISO-8601 `'YYYY-MM-DD HH:MM:SS.SSS'` | `TEXT` | `'2026-10-01 12:00:00'` |
| Julian day number (số ngày kể từ trưa 24/11/4714 TCN, lịch Gregory) | `REAL` | `2461315.0` |
| Unix time (số giây kể từ `1970-01-01 00:00:00 UTC`) | `INTEGER` | `1790856000` |

Trong khoá học này (và dataset ngân hàng chung), ngày lưu là `TEXT` `'YYYY-MM-DD'`: đọc được bằng mắt, và vì các trường được viết theo thứ tự năm, tháng, ngày với độ dài cố định nên **so sánh chuỗi trùng với so sánh thời gian**. Hai bẫy: định dạng `'DD/MM/YYYY'` sắp sai thứ tự thời gian; còn `'20261003'` ghi vào cột khai báo `DATE` (affinity `NUMERIC`) là literal số nguyên đúng dạng nên bị đổi thành `INTEGER 20261003`. Các hàm ngày giờ được học kỹ ở bài 08.

### 6. STRICT tables

Từ SQLite 3.37.0 (2021-11-27), thêm từ khoá `STRICT` sau dấu `)` đóng của `CREATE TABLE` để bật kiểm tra kiểu chặt cho **bảng đó** (*STRICT Tables*). Không có `PRAGMA` nào bật `STRICT` cho cả database.

```sql
CREATE TABLE ledger_entries (
  entry_id   INTEGER PRIMARY KEY,
  account_id INTEGER NOT NULL,
  amount     INTEGER NOT NULL,   -- VND
  posted_on  TEXT NOT NULL       -- 'YYYY-MM-DD'
) STRICT;
```

Luật của bảng `STRICT`:

- Mọi cột phải khai báo kiểu, và chỉ được dùng **một trong sáu tên**: `INT`, `INTEGER`, `REAL`, `TEXT`, `BLOB`, `ANY`. Các tên như `VARCHAR(10)`, `DATE`, `BOOLEAN`, `DECIMAL(12,2)` bị từ chối ngay lúc `CREATE TABLE`.
- Giá trị ghi vào cột (khác `ANY`) phải là `NULL` (nếu không có `NOT NULL`) hoặc đúng kiểu đã khai báo. SQLite vẫn **thử chuyển đổi theo affinity** như các engine khác: `'250000'` vào cột `INTEGER` vẫn thành `250000`, `12.0` thành `12`. Chỉ khi không chuyển được mà không mất thông tin thì mới báo lỗi `SQLITE_CONSTRAINT_DATATYPE`, với thông báo dạng `cannot store TEXT value in INTEGER column <bảng>.<cột>`.
- Cột `ANY` trong bảng `STRICT` giữ **nguyên** giá trị nhận được: `'000123'` vẫn là TEXT `'000123'`. Ngược lại, ở bảng thường, tên kiểu `ANY` rơi vào luật 5 (`NUMERIC`), nên `'000123'` bị đổi thành `INTEGER 123` và mất số 0 đầu. Nếu cột đó còn có `UNIQUE`, hai mã khác nhau `'000123'` và `'123'` ở bảng thường cùng thành `123` và va chạm nhau (Bài 5 của lab).
- `UNIQUE` và các mệnh đề `ON CONFLICT` hoạt động như ở bảng thường (*STRICT Tables*: "ON CONFLICT clauses work the same"), nên `INSERT OR IGNORE` vẫn bỏ qua dòng trùng khoá.
- `PRAGMA integrity_check` và `PRAGMA quick_check` kiểm tra kiểu của mọi cột trong bảng `STRICT`.

![What happens to a value on INSERT: ordinary table vs STRICT table](../../../assets/sql-fundamentals-04-strict-vs-flexible.png)
<!-- alt: INSERT path in ordinary and STRICT tables. In an ordinary table the column affinity converts only well-formed numbers and otherwise keeps the value as is, so 'N/A' is stored as TEXT without any error. In a STRICT table a column of type ANY stores the value exactly as received. Other STRICT columns apply the affinity and store the row only if the conversion to the declared type is lossless; otherwise the statement fails with the error SQLITE_CONSTRAINT_DATATYPE. Observed on SQLite 3.49, INSERT OR IGNORE does not skip that error; the documentation does not say either way. -->

**Đừng trông vào `INSERT OR IGNORE` để bỏ qua lỗi datatype.** Trang *The ON CONFLICT Clause* chỉ nói mệnh đề `ON CONFLICT` dùng cho các ràng buộc `UNIQUE`, `NOT NULL` và `PRIMARY KEY`, và không nhắc tới lỗi datatype của `STRICT`; trang *STRICT Tables* chỉ ghi "ON CONFLICT clauses work the same". Tài liệu vì vậy không nói rõ `IGNORE` có bỏ qua `SQLITE_CONSTRAINT_DATATYPE` hay không. Hành vi **quan sát được** khi chạy Ví dụ 6 (Python 3.12, SQLite 3.49.1) là: `INSERT OR IGNORE` vẫn báo `IntegrityError: cannot store ... value in INTEGER column ...` và câu lệnh dừng. Muốn nạp "phần sạch" từ một bảng staging vào bảng `STRICT`, hãy **lọc trước** bằng `typeof()` trong `INSERT ... SELECT ... WHERE` (Bài 6 của lab), thay vì dựa vào một hành vi tài liệu không cam kết.

Những điểm `STRICT` **không** làm, cần nhớ khi cân nhắc bật nó:

- Nó kiểm tra **kiểu**, không kiểm tra **định dạng hay miền giá trị**: cột `TEXT` vẫn nhận `'2026-13-45'`, cột `INTEGER` vẫn nhận số âm. Những luật đó cần `CHECK` (bài 05).
- Tên kiểu bị giới hạn: schema sinh từ ORM hoặc copy từ PostgreSQL (`VARCHAR`, `DATETIME`, `BOOLEAN`, `DECIMAL`) phải viết lại thành sáu tên được phép.
- Phiên bản SQLite cũ hơn 3.37.0 không nhận từ khoá `STRICT` và báo lỗi khi mở database chứa bảng `STRICT` (*STRICT Tables*, mục về khả năng tương thích).
- Bảng nhận dữ liệu thô (staging, nơi bạn muốn "hạ cánh" mọi dòng rồi mới kiểm tra) thường cần nhận cả giá trị sai kiểu; khi đó phải dùng bảng thường hoặc cột `ANY`.

### 7. Tiền: REAL là xấp xỉ, hãy lưu minor units

`REAL` là số nhị phân binary64. Tài liệu *Floating Point Numbers* nói thẳng: "Floating point values are approximate", và phần lớn số thập phân có chữ số sau dấu phẩy **không có** biểu diễn binary64 chính xác. Riêng với giá trị cent, chỉ `.00`, `.25`, `.50`, `.75` là biểu diễn chính xác được. Vì `0.1` và `0.2` đều là giá trị gần đúng, tổng của chúng là `0.30000000000000004`, khác với giá trị gần đúng của `0.3`, nên `0.1 + 0.2 = 0.3` trả về `0`.

Hai chi tiết làm bẫy này khó thấy hơn:

- **Cách hiển thị đánh lừa.** Theo *Floating Point Numbers*, trước 3.52.0 SQLite làm tròn còn 15 chữ số có nghĩa khi đổi `REAL` sang text, nên CLI `sqlite3` 3.49 in `SELECT 0.1 + 0.2;` ra `0.3`, trong khi phép so sánh vẫn trả về `0`. Từ 3.52.0 (web lab chạy 3.54) cách đổi là thích ứng 15 hoặc 17 chữ số, nên cùng giá trị có thể hiện là `0.30000000000000004`. Đừng bao giờ kiểm tra tiền bằng cách so sánh chuỗi hiển thị của một `REAL`.
- **`CAST` cắt về phía 0.** `CAST(REAL AS INTEGER)` lấy số nguyên gần nhất nằm giữa giá trị đó và 0 (*SQL Language Expressions*). Vì `4.35 * 100` thực ra là `434.99999999999994`, câu `CAST(4.35 * 100 AS INTEGER)` ra `434`: mất 1 cent. `ROUND()` trước khi `CAST` vá được việc chuyển đổi, nhưng cách sửa gốc là không lưu tiền bằng `REAL`.

`sum()` trên dữ liệu có `REAL` trả về một giá trị "xấp xỉ tổng toán học" (*Built-in Aggregate Functions*); chỉ khi mọi đầu vào là `INTEGER` thì kết quả mới là số nguyên chính xác. Vì vậy quy tắc của khoá học:

- **SQLite:** lưu tiền bằng `INTEGER` theo **minor units** (đơn vị nhỏ nhất): USD lưu bằng cent (`19.99 USD = 1999`), VND vốn không có đơn vị lẻ nên lưu thẳng số đồng. Cộng, trừ, so sánh đều chính xác; chỉ định dạng `x.yy` ở bước hiển thị.
- **PostgreSQL:** dùng `numeric(p,s)`, kiểu chính xác mà tài liệu khuyến nghị cho "monetary amounts and other quantities where exactness is required"; hoặc `bigint` minor units. Không dùng `real` hay `double precision` cho tiền.

### 8. Đối chiếu với static types của PostgreSQL

| Nhu cầu | SQLite bảng thường | SQLite `STRICT` | PostgreSQL |
|---|---|---|---|
| Số nguyên | Affinity `INTEGER`, lưu tới 8 byte; `'N/A'` lọt vào dưới dạng TEXT | `INTEGER`/`INT`; `'N/A'` báo lỗi | `integer` 4 byte (-2147483648 đến +2147483647), `bigint` 8 byte; `'N/A'` báo lỗi `invalid input syntax for type integer`. Số dư VND dễ vượt 2,1 tỷ, nên dùng `bigint` |
| Tiền | `INTEGER` minor units | `INTEGER` minor units | `numeric(p,s)`: chính xác; giá trị có nhiều chữ số lẻ hơn scale được làm tròn theo scale, phần nguyên vượt `p - s` chữ số thì báo lỗi |
| Chuỗi giới hạn độ dài | `VARCHAR(n)` là affinity `TEXT`, `n` bị bỏ qua | Chỉ có `TEXT`; viết `VARCHAR(n)` là lỗi lúc `CREATE TABLE` | `varchar(n)` **kiểm tra** độ dài: chuỗi dài hơn báo lỗi (trừ khi phần thừa toàn là dấu cách); `text` không giới hạn |
| Boolean | `INTEGER` 0/1, `TRUE`/`FALSE` là bí danh | `INTEGER` 0/1 | `boolean` thật: `true`, `false` hoặc `NULL` |
| Ngày | `TEXT` ISO-8601, `REAL` Julian day hoặc `INTEGER` Unix time | Như bảng thường | `date` |
| Thời điểm | `TEXT` `'YYYY-MM-DD HH:MM:SS'` (quy ước lưu UTC) | Như bảng thường | `timestamp` (không múi giờ) và `timestamptz` (lưu nội bộ ở UTC, hiển thị theo tham số `TimeZone`) |
| Số thực | `REAL` binary64 | `REAL` | `real` 4 byte, `double precision` 8 byte, đều inexact |

Đoạn dưới đây chỉ để đọc đối chiếu, **không chạy trên SQLite**:

```sql
-- PostgreSQL
SELECT 0.1 + 0.2 = 0.3;                          -- true: hằng số có dấu chấm thập phân được coi là numeric
SELECT 0.1::float8 + 0.2::float8 = 0.3::float8;  -- false: cùng bẫy binary64 như REAL của SQLite

CREATE TABLE pg_demo (amount integer, channel varchar(5), price numeric(12,2));
INSERT INTO pg_demo (amount) VALUES ('N/A');
-- ERROR:  invalid input syntax for type integer: "N/A"
INSERT INTO pg_demo (channel) VALUES ('internet');
-- ERROR:  value too long for type character varying(5)
INSERT INTO pg_demo (price) VALUES (19.999);     -- được lưu là 20.00 (làm tròn theo scale 2)
```

Lưu ý dòng đầu: cùng câu `0.1 + 0.2 = 0.3` nhưng PostgreSQL trả về `true`, vì theo tài liệu *Lexical Structure* (mục Numeric Constants), hằng số có dấu chấm thập phân được coi là kiểu `numeric` chính xác chứ không phải số thực nhị phân.

## Ví dụ

Mọi khối SQL dưới đây chạy được trên SQLite 3.49 (CLI `sqlite3` hoặc Python `sqlite3`); kết quả hiển thị dạng `cột | cột`.

### Ví dụ 1: 'N/A' vào cột INTEGER của bảng thường

```sql
DROP TABLE IF EXISTS txn_import_demo;
CREATE TABLE txn_import_demo (
  line_no INTEGER PRIMARY KEY,
  amount  INTEGER               -- VND
);
INSERT INTO txn_import_demo (line_no, amount) VALUES
  (1, 1500000),
  (2, '250000'),
  (3, 'N/A'),
  (4, '1200000.0'),
  (5, 12.5),
  (6, '3.0e+5'),
  (7, '1,500,000'),
  (8, NULL);

SELECT line_no, amount, typeof(amount) AS storage_class
FROM txn_import_demo
ORDER BY line_no;
```

Kết quả (8 dòng, không có lỗi nào):

```text
1 | 1500000   | integer
2 | 250000    | integer
3 | N/A       | text
4 | 1200000   | integer
5 | 12.5      | real
6 | 300000    | integer
7 | 1,500,000 | text
8 | NULL      | null
```

Cột `INTEGER` chỉ đổi được những chuỗi là literal số đúng dạng (dòng 2, 4, 6). Dòng 3 và 7 nằm lại dưới dạng TEXT, dòng 5 nằm lại dưới dạng REAL. Trên PostgreSQL, dòng 3 làm cả câu `INSERT` thất bại.

### Ví dụ 2: affinity suy từ tên kiểu, và VARCHAR(n) không giới hạn gì

```sql
DROP TABLE IF EXISTS affinity_demo;
CREATE TABLE affinity_demo (
  c_bigint   BIGINT,
  c_varchar  VARCHAR(3),
  c_none,
  c_double   DOUBLE PRECISION,
  c_decimal  DECIMAL(10,2),
  c_string   STRING,
  c_floating FLOATING POINT
);
INSERT INTO affinity_demo VALUES ('42', '42', '42', '42', '42', '42', '42');

SELECT typeof(c_bigint)   AS t_bigint,
       typeof(c_varchar)  AS t_varchar,
       typeof(c_none)     AS t_none,
       typeof(c_double)   AS t_double,
       typeof(c_decimal)  AS t_decimal,
       typeof(c_string)   AS t_string,
       typeof(c_floating) AS t_floating
FROM affinity_demo;
```

Kết quả:

```text
integer | text | text | real | integer | integer | integer
```

Cùng một chuỗi `'42'` đi qua bảy cột phủ đủ năm luật affinity, nhưng chỉ ra **ba** storage class (`integer`, `text`, `real`):

- Luật 1, affinity `INTEGER`: `BIGINT`, và cả `FLOATING POINT` (vì `POINT` chứa `INT`), cho `integer`.
- Luật 2, affinity `TEXT`: `VARCHAR(3)` giữ nguyên chuỗi, cho `text`.
- Luật 3, affinity `BLOB`: cột không khai báo kiểu không chuyển đổi gì, nên chuỗi vẫn là `text`.
- Luật 4, affinity `REAL`: `DOUBLE PRECISION` ép thành số thực, cho `real`.
- Luật 5, affinity `NUMERIC`: `DECIMAL(10,2)` và `STRING` đổi literal số nguyên đúng dạng thành `integer`.

```sql
INSERT INTO affinity_demo (c_varchar) VALUES ('internet');
SELECT c_varchar, length(c_varchar) AS len
FROM affinity_demo
WHERE c_varchar = 'internet';
```

Kết quả: `internet | 8`. Chuỗi 8 ký tự nằm gọn trong cột `VARCHAR(3)`.

### Ví dụ 3: TEXT '100' so với INTEGER 100, và bẫy MAX

Bảng cấu hình hay bảng "thuộc tính mở rộng" thường có một cột giá trị không khai báo kiểu (affinity `BLOB`), nên số và chuỗi được giữ nguyên như lúc ghi:

```sql
DROP TABLE IF EXISTS mixed_values;
CREATE TABLE mixed_values (id INTEGER PRIMARY KEY, v);
INSERT INTO mixed_values (id, v) VALUES
  (1, 100), (2, '100'), (3, 25), (4, '25'), (5, 'N/A'), (6, NULL), (7, 9.5);

SELECT id, v, typeof(v) AS storage_class
FROM mixed_values
ORDER BY v, id;
```

Kết quả (7 dòng):

```text
6 | NULL | null
7 | 9.5  | real
3 | 25   | integer
1 | 100  | integer
2 | 100  | text
4 | 25   | text
5 | N/A  | text
```

`NULL` đứng đầu, các số xếp theo giá trị, mọi chuỗi đứng sau mọi số và xếp theo byte (`'100' < '25' < 'N/A'`).

```sql
SELECT (SELECT COUNT(*) FROM mixed_values WHERE v = 100)   AS eq_int,
       (SELECT COUNT(*) FROM mixed_values WHERE v = '100') AS eq_text,
       (SELECT MAX(v) FROM mixed_values)                   AS max_v;
```

Kết quả: `1 | 1 | N/A`. Cột `v` không khai báo kiểu nên có affinity `BLOB`, còn literal `100` và `'100'` không có affinity. Theo mục 4.2, luật 1 cần một vế có affinity số và luật 2 cần một vế có affinity `TEXT`; ở đây không luật nào khớp, nên so sánh nguyên trạng: `v = 100` chỉ khớp dòng 1, `v = '100'` chỉ khớp dòng 2. `MAX(v)` là `'N/A'` vì TEXT lớn hơn mọi số.

So sánh với một cột có affinity `TEXT`:

```sql
DROP TABLE IF EXISTS branch_codes;
CREATE TABLE branch_codes (code TEXT);
INSERT INTO branch_codes (code) VALUES (100), ('25'), ('9');

SELECT code, typeof(code) AS storage_class, code = 100 AS eq_100
FROM branch_codes
ORDER BY code;
```

Kết quả:

```text
100 | text | 1
25  | text | 0
9   | text | 0
```

Số `100` bị đổi thành `'100'` khi ghi; khi so sánh, literal `100` (không có affinity) được áp dụng `TEXT` affinity theo luật 2 nên `code = 100` đúng. Còn sắp xếp là sắp chuỗi: `'100' < '25' < '9'`.

### Ví dụ 4 (bẫy và cách sửa): cờ boolean ghi bằng chữ

```sql
SELECT TRUE AS t, FALSE AS f, typeof(TRUE) AS t_type, 5 > 3 AS cmp;
```

Kết quả: `1 | 0 | integer | 1`. Boolean chỉ là số nguyên.

```sql
DROP TABLE IF EXISTS reversal_flags;
CREATE TABLE reversal_flags (txn_id INTEGER PRIMARY KEY, is_reversed BOOLEAN);
INSERT INTO reversal_flags (txn_id, is_reversed) VALUES
  (1, TRUE), (2, 0), (3, 'true'), (4, 1), (5, 'false');

SELECT txn_id, is_reversed, typeof(is_reversed) AS storage_class
FROM reversal_flags
WHERE is_reversed = 1
ORDER BY txn_id;
```

Kết quả (2 dòng, **thiếu** giao dịch 3):

```text
1 | 1 | integer
4 | 1 | integer
```

`BOOLEAN` là affinity `NUMERIC`, và `'true'` không phải literal số nên được giữ là TEXT. Viết tắt `WHERE is_reversed` cũng không cứu được, vì `'true'` khi dùng làm điều kiện được đổi sang `NUMERIC` là `0`:

```sql
SELECT (SELECT COUNT(*) FROM reversal_flags WHERE is_reversed)                              AS truthy_rows,
       (SELECT COUNT(*) FROM reversal_flags WHERE is_reversed = 1 OR is_reversed = 'true') AS fixed_rows;
```

Kết quả: `2 | 3`. Câu truy vấn đã sửa đếm đúng 3 giao dịch bị đảo, nhưng cách sửa gốc là chuẩn hoá cờ về `0`/`1` ngay lúc nạp (hoặc dùng `STRICT` để giá trị `'true'` bị từ chối).

### Ví dụ 5: ba cách lưu một thời điểm

```sql
SELECT '2026-10-01 12:00:00'                      AS iso_text,
       julianday('2026-10-01 12:00:00')           AS julian_day,
       typeof(julianday('2026-10-01 12:00:00'))   AS jd_type,
       unixepoch('2026-10-01 12:00:00')           AS unix_seconds,
       datetime(1790856000, 'unixepoch')          AS back_to_text;
```

Kết quả: `2026-10-01 12:00:00 | 2461315.0 | real | 1790856000 | 2026-10-01 12:00:00`. (`unixepoch()` có từ SQLite 3.38.0.)

### Ví dụ 6 (predict, run, read the error): STRICT bằng Python

Đoạn Python này cho thấy lỗi thật mà không làm hỏng lab. Hãy dự đoán từng dòng trước khi chạy, nhất là hai câu `INSERT OR IGNORE`:

```python
import sqlite3

con = sqlite3.connect(":memory:")
con.execute("""CREATE TABLE payments_strict (
  payment_id INTEGER PRIMARY KEY,
  amount     INTEGER NOT NULL,
  memo       TEXT
) STRICT""")

statements = [
    "INSERT INTO payments_strict VALUES (1, '250000', 'ok')",
    "INSERT INTO payments_strict VALUES (2, 'N/A', 'bad')",
    "INSERT OR IGNORE INTO payments_strict VALUES (3, 12.5, 'bad')",
    "INSERT OR IGNORE INTO payments_strict VALUES (4, 'N/A', 'bad')",
    "INSERT INTO payments_strict VALUES (5, 12.0, 'ok')",
    "CREATE TABLE bad_strict (code VARCHAR(10)) STRICT",
]
for sql in statements:
    try:
        con.execute(sql)
        print("OK:", sql)
    except sqlite3.Error as exc:
        print(f"{type(exc).__name__}: {exc}")

print(con.execute(
    "SELECT payment_id, amount, typeof(amount) FROM payments_strict ORDER BY payment_id"
).fetchall())
```

Kết quả khi chạy bằng Python 3.12 với SQLite 3.49.1:

```text
OK: INSERT INTO payments_strict VALUES (1, '250000', 'ok')
IntegrityError: cannot store TEXT value in INTEGER column payments_strict.amount
IntegrityError: cannot store REAL value in INTEGER column payments_strict.amount
IntegrityError: cannot store TEXT value in INTEGER column payments_strict.amount
OK: INSERT INTO payments_strict VALUES (5, 12.0, 'ok')
OperationalError: unknown datatype for bad_strict.code: "VARCHAR(10)"
[(1, 250000, 'integer'), (5, 12, 'integer')]
```

Đọc kết quả: `'250000'` và `12.0` được chuyển đổi không mất mát nên vẫn vào bảng; `'N/A'` và `12.5` thì không. Hai câu `INSERT OR IGNORE` (id 3 và 4) vẫn báo lỗi trên phiên bản đã chạy: `OR IGNORE` không biến lỗi datatype thành "bỏ qua lặng lẽ". Đây là hành vi **quan sát được**, không phải điều tài liệu cam kết (xem mục 6), nên job nạp dữ liệu không nên dựa vào nó theo chiều nào cả: hãy lọc trước. Python ánh xạ lỗi constraint (`SQLITE_CONSTRAINT_DATATYPE`) thành `sqlite3.IntegrityError`.

Cột `ANY` thì ngược lại, giữ nguyên giá trị (ví dụ trong tài liệu *STRICT Tables*):

```sql
DROP TABLE IF EXISTS ref_loose;
DROP TABLE IF EXISTS ref_strict;
CREATE TABLE ref_loose  (partner_ref ANY);
CREATE TABLE ref_strict (partner_ref ANY) STRICT;
INSERT INTO ref_loose  VALUES ('000123');
INSERT INTO ref_strict VALUES ('000123');

SELECT 'loose' AS kind, typeof(partner_ref) AS t, quote(partner_ref) AS q FROM ref_loose
UNION ALL
SELECT 'strict', typeof(partner_ref), quote(partner_ref) FROM ref_strict;
```

Kết quả:

```text
loose  | integer | 123
strict | text    | '000123'
```

### Ví dụ 7 (bẫy và cách sửa): tiền REAL so với minor units

```python
import sqlite3

con = sqlite3.connect(":memory:")
row = con.execute(
    "SELECT 0.1 + 0.2 = 0.3, 0.1 + 0.2, (0.1 + 0.2) - 0.3, 10 + 20 = 30"
).fetchone()
print(row)
```

Kết quả:

```text
(0, 0.30000000000000004, 5.551115123125783e-17, 1)
```

Cộng theo cent (`10 + 20 = 30`) thì chính xác. Bẫy thường gặp hơn trong thực tế là bước đổi đơn vị:

```sql
DROP TABLE IF EXISTS card_fees;
CREATE TABLE card_fees (
  fee_id    INTEGER PRIMARY KEY,
  fee_usd   REAL,       -- cách lưu sai: USD dạng số thực
  fee_cents INTEGER     -- cách lưu đúng: minor units
);
INSERT INTO card_fees (fee_id, fee_usd, fee_cents) VALUES
  (1, 1.15, 115), (2, 4.35, 435), (3, 0.10, 10), (4, 2.50, 250);

SELECT SUM(CAST(fee_usd * 100 AS INTEGER))        AS naive_cents,
       SUM(CAST(ROUND(fee_usd * 100) AS INTEGER)) AS rounded_cents,
       SUM(fee_cents)                             AS true_cents,
       printf('%d.%02d', SUM(fee_cents) / 100, SUM(fee_cents) % 100) AS display_usd
FROM card_fees;
```

Kết quả: `808 | 810 | 810 | 8.10`. `1.15 * 100` là `114.99999999999999` và `4.35 * 100` là `434.99999999999994`, nên `CAST` cắt mất 2 cent. Cột `fee_cents` không cần sửa gì; định dạng `8.10` chỉ làm ở bước hiển thị.

## Lỗi thường gặp

- **Tin rằng declared type là một ràng buộc.** Ở bảng thường, `amount INTEGER` vẫn nhận `'N/A'` mà không báo lỗi. Muốn bị chặn ở cửa: dùng `STRICT` (hoặc `CHECK`, bài 05), và luôn kiểm tra dữ liệu nạp bằng `GROUP BY typeof(cột)`.
- **Mất số 0 đầu.** Mã đối tác, số tài khoản, mã bưu chính như `'000123'` ghi vào cột `INTEGER`, `NUMERIC`, `STRING` hay `ANY` của bảng thường sẽ thành `123`. Nếu cột có `UNIQUE`, `'000123'` và `'123'` va chạm thành cùng một khoá và `INSERT OR IGNORE` lặng lẽ bỏ dòng thứ hai. Mã định danh không dùng để tính toán thì khai báo `TEXT`.
- **Nghĩ `VARCHAR(n)` giới hạn độ dài.** SQLite bỏ qua `n`; PostgreSQL thì không. Code chạy được trên SQLite có thể vỡ khi chuyển sang PostgreSQL.
- **`ORDER BY` hoặc `MAX()` trên cột lẫn kiểu.** Một ô `'N/A'` làm `MAX(amount)` ra `'N/A'`; một cột TEXT chứa số sắp theo kiểu từ điển (`'100' < '25'`).
- **So sánh trên cột affinity `BLOB` (không khai báo kiểu).** `WHERE setting_value = 120` bỏ sót dòng lưu `'120'`, vì không vế nào được chuyển đổi. Dùng `IN (120, '120')`, hoặc tốt hơn là chuẩn hoá dữ liệu. `CAST(x AS INTEGER) = 120` khớp cả `'120abc'` (lấy phần số nguyên ở đầu chuỗi) và `120.9` (cắt về 120), nên hãy dùng có chủ đích.
- **Boolean dạng chữ.** `'true'` trong cột `BOOLEAN` vẫn là TEXT và được coi là sai khi dùng làm điều kiện.
- **Ngày sai định dạng.** `'20261003'` trong cột `DATE` thành số nguyên; `'05/11/2026'` sắp sai thứ tự thời gian. Giữ một định dạng ISO-8601 duy nhất.
- **Tiền bằng `REAL`.** `0.1 + 0.2 = 0.3` là `0`, `CAST(4.35 * 100 AS INTEGER)` là `434`. Lưu minor units bằng `INTEGER` (PostgreSQL: `numeric(p,s)` hoặc `bigint`).
- **Kỳ vọng `INSERT OR IGNORE` nuốt lỗi `STRICT`.** Trên SQLite 3.49 (Ví dụ 6), lỗi `cannot store ... value in ... column` vẫn làm câu lệnh dừng, và tài liệu không hứa hẹn điều ngược lại; hãy lọc bằng `typeof()` trước khi nạp.
- **Nghĩ `STRICT` kiểm tra định dạng.** Cột `TEXT` của bảng `STRICT` vẫn nhận `'2026-13-45'`; định dạng và miền giá trị là việc của `CHECK`.

## Tự kiểm tra

Dự đoán kết quả trước, rồi chạy trên SQLite để đối chiếu.

1. `CREATE TABLE p(price DECIMAL(10,2)); INSERT INTO p VALUES ('19.90'); SELECT typeof(price), price FROM p;`
2. `CREATE TABLE s(code CHARINT); INSERT INTO s VALUES ('007'); SELECT typeof(code), code FROM s;`
3. `SELECT 1 < '1';`
4. `SELECT MAX(x) FROM (SELECT 5000000 AS x UNION ALL SELECT '9');`
5. `CREATE TABLE q(n REAL) STRICT; INSERT INTO q VALUES (100); SELECT typeof(n) FROM q;`

Đáp án: (1) `real | 19.9`: `DECIMAL` là `NUMERIC`, `'19.90'` là literal số thực không biểu diễn được bằng số nguyên. (2) `integer | 7`: luật `INT` thắng luật `CHAR`. (3) `1`: hai literal không có affinity, nên so sánh nguyên trạng, và INTEGER nhỏ hơn mọi TEXT. (4) `9`: TEXT `'9'` lớn hơn mọi số. (5) `real`: số nguyên được chuyển đổi không mất mát sang REAL.

## Lab

Thực hành trên ba bảng `raw_txn_import` (staging nạp từ CSV), `app_settings` (cấu hình key-value) và `usd_card_payments` (giao dịch thẻ USD). Chạy được trên SQLite 3.37+ (Bài 5 và 6 tạo bảng `STRICT`) hoặc ngay trên khung lab của trang này. Bài 5 đặt bảng thường và bảng `STRICT` cạnh nhau, dùng `INSERT OR IGNORE` trên cột `UNIQUE` để thấy affinity làm hai mã khác nhau va chạm. Bài 5 và 6 là script nhiều câu lệnh, kết thúc bằng một `SELECT` chứng minh kết quả.

- Đề bài (tạo bảng, nạp dữ liệu và 6 bài từ `typeof` tới nạp có kiểm soát vào bảng `STRICT`): [lab/exercise.sql](lab/exercise.sql)
- Lời giải kèm số dòng, giá trị mong đợi và giải thích vì sao cách viết ngây thơ sai: [lab/solution.sql](lab/solution.sql)

Sau khi làm xong Lab, làm quiz:

```bash
python scripts/quiz.py 40-courses/sql-fundamentals/04-data-types-affinity/quiz.yml
```

## Tóm tắt

- SQLite gắn kiểu vào **giá trị** (storage class `NULL`, `INTEGER`, `REAL`, `TEXT`, `BLOB`, xem bằng `typeof()`); declared type chỉ quyết định **affinity** của cột theo năm luật chuỗi con (`INT`, rồi `CHAR`/`CLOB`/`TEXT`, rồi `BLOB`/không kiểu, rồi `REAL`/`FLOA`/`DOUB`, còn lại `NUMERIC`). Mọi cột đều có affinity; chỉ literal và biểu thức mới có thể không có affinity. Số trong `VARCHAR(n)` bị bỏ qua.
- Ở bảng thường, affinity chỉ đổi những literal số viết đúng dạng; `'N/A'` vào cột `INTEGER` được lưu là TEXT mà không có lỗi, còn `12.5` được lưu là REAL.
- Thứ tự giữa các storage class là `NULL` < số < `TEXT` < `BLOB`, không chuyển đổi trước khi sắp xếp; cột affinity `BLOB` (không khai báo kiểu) so với literal thì so sánh nguyên trạng nên `'120'` khác `120`, và `MAX()` có thể trả về một chuỗi.
- Không có kiểu boolean (`0`/`1`, `TRUE`/`FALSE` là bí danh) và không có kiểu ngày (`TEXT` ISO-8601, `REAL` Julian day, `INTEGER` Unix time).
- `STRICT` (3.37.0+) chỉ cho sáu tên kiểu, vẫn chuyển đổi không mất mát, báo `SQLITE_CONSTRAINT_DATATYPE` khi không chuyển được (quan sát trên 3.49: `INSERT OR IGNORE` không bỏ qua lỗi này, nên hãy lọc trước), có `ANY` để giữ nguyên giá trị; nó kiểm tra kiểu chứ không kiểm tra định dạng.
- `REAL` là xấp xỉ (`0.1 + 0.2 = 0.3` là `0` trên SQLite): lưu tiền bằng `INTEGER` minor units trên SQLite, `numeric(p,s)` (hoặc `bigint` minor units) trên PostgreSQL, nơi kiểu được kiểm tra chặt lúc ghi.

## Tự đúc kết vào hub note

Sau khi chạy xong Lab và làm Quiz, mở hub note [SQL Fundamentals](../../../10-knowledge/data-engineering/sql-fundamentals.md), mục `### 4. Kiểu dữ liệu: type affinity của SQLite và static types của PostgreSQL`, và **tự viết bằng lời của bạn** câu trả lời cho 3 câu hỏi ở đó: (1) điều gì xảy ra với `'N/A'` trong cột `amount INTEGER` của bảng thường và vì sao, dựa trên type affinity; (2) vì sao `0.1 + 0.2 = 0.3` ra `0` trên SQLite và điều đó dẫn tới quy tắc lưu tiền theo minor units như thế nào; (3) (L5) khi nào bạn khuyên bật `STRICT` cho bảng mới và khi nào nó gây vướng. Bạn cũng có thể tự định nghĩa thuật ngữ `type affinity` trong mục thuật ngữ của hub note. Chỉ đánh dấu `[x]` khi đã tự giải thích được mà không cần nhìn lại bài.
