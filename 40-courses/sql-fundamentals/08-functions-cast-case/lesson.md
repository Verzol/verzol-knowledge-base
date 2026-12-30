---
title: "Hàm scalar, CAST và CASE"
type: lesson
domain: data-engineering
tags: [sql, sqlite, postgresql, scalar-functions, string-functions, integer-division, cast, type-affinity, date-time, case-expression, null-handling, nullif, coalesce]
status: growing
confidence: high
lang: vi
created: 2026-11-25
updated: 2026-11-25
sources:
  - "SQLite Documentation - Built-In Scalar SQL Functions (abs, coalesce, concat, concat_ws, format/printf, iif and its 3.48.0/3.49.0 argument changes, instr, length counts code points, lower/upper ASCII only, ltrim/rtrim/trim, nullif, replace, round with negative Y taken as 0, substr with negative start): https://www.sqlite.org/lang_corefunc.html"
  - "SQLite Documentation - Date And Time Functions (accepted time-value formats, modifiers NNN days/months, start of month, weekday N, ambiguous dates when shifting by months, ceiling/floor with ceiling as default, malformed modifier returns NULL, julianday, unixepoch, strftime %Y %m %d %w): https://www.sqlite.org/lang_datefunc.html"
  - "SQLite Release 3.46.0 (2024-05-23) release notes, item 2: new modifiers 'ceiling' and 'floor' resolve ambiguous dates when shifting by months/years: https://www.sqlite.org/releaselog/3_46_0.html"
  - "SQLite source src/date.c at version-3.49.1 (parseYyyyMmDd range month 1-12, day 1-31; isDate(): single-argument YYYY-MM-DD with day > 28 is normalized, comment 'Example: 2023-02-31 -> 2023-03-03'; computeYMD returns early when validYMD is set; NNN days modifier clears YMD after shifting): https://raw.githubusercontent.com/sqlite/sqlite/version-3.49.1/src/date.c"
  - "SQLite Documentation - SQL Language Expressions (integer divide truncated toward zero, operators return NULL on NULL operand, CAST conversion rules: longest numeric prefix, leading spaces ignored, no prefix gives 0, REAL to INTEGER toward zero, CAST vs column affinity; CASE with NULL base and missing ELSE; LIKE case folding for ASCII only): https://www.sqlite.org/lang_expr.html"
  - "SQLite Documentation - Datatypes In SQLite (2.2 Date and Time datatype stored as TEXT/REAL/INTEGER; 3 Type Affinity: well-formed literals converted, otherwise stored as TEXT): https://www.sqlite.org/datatype3.html"
  - "PostgreSQL Documentation - 9.3 Mathematical Functions and Operators (integral division truncates toward zero, round ties: numeric away from zero, double precision platform dependent): https://www.postgresql.org/docs/current/functions-math.html"
  - "PostgreSQL Documentation - 9.9 Date/Time Functions and Operators (date - date gives integer days, age, date_trunc, adding months keeps day of month unless past end of month): https://www.postgresql.org/docs/current/functions-datetime.html"
  - "PostgreSQL Documentation - Chapter 9 Functions and Operators: https://www.postgresql.org/docs/current/functions.html"
  - "Mode SQL Tutorial - Intermediate/Advanced SQL: CASE, string functions, COALESCE: https://mode.com/sql-tutorial"
related:
  - ../../../10-knowledge/data-engineering/sql-fundamentals.md
---
## Mục tiêu bài học

Sau bài học này, bạn có thể:

- Dự đoán chính xác kết quả của phép chia trên số nguyên (`7 / 2`, `-7 / 2`), ép sang số thực đúng chỗ bằng `1.0 *` hoặc `CAST(... AS REAL)`, và viết một tỷ lệ phần trăm an toàn bằng `100.0 * x / NULLIF(y, 0)` chạy đúng trên cả SQLite lẫn PostgreSQL.
- Giải thích vì sao `CAST('123abc' AS INTEGER)` ra `123` và `CAST('abc' AS INTEGER)` ra `0` mà không báo lỗi trên SQLite, phân biệt `CAST` với `type affinity`, và kiểm tra một cột số nhập từ file bằng phép thử khứ hồi (round-trip).
- Dùng các hàm chuỗi `length`, `substr`, `instr`, `replace`, `trim`, `||`, `concat`, `printf`/`format` để làm sạch dữ liệu, và biết giới hạn ASCII của `upper`, `lower`, `LIKE` với chữ tiếng Việt có dấu.
- Dùng `date`, `time`, `datetime`, `strftime`, `julianday`, `unixepoch` cùng các modifier để gom theo tháng, tính số ngày giữa hai ngày, và giải thích vì sao một cột ngày lẫn định dạng (`'2026-03-05'` và `'05/03/2026'`) làm bộ lọc thiếu dòng mà không báo lỗi; chuẩn hoá cột đó bằng `CASE` + `substr`, và biết rằng `date()` không loại được một ngày không tồn tại như 30/02.
- Viết `CASE` (searched và simple) với thứ tự nhánh đúng và nhánh `NULL` tường minh, dùng `COALESCE`, `NULLIF`, `iif`, rồi giải thích cho một junior vì sao thứ tự `WHEN` và nhánh `ELSE` quyết định cách dòng có `amount IS NULL` được phân loại.

## Lý thuyết

### 1. Mô hình chung: scalar function chạy trên từng dòng, và lỗi thường là lỗi im lặng

`Scalar function` nhận các giá trị của **một dòng** và trả về **một giá trị** cho chính dòng đó. Nó khác `aggregate function` (bài 02) ở chỗ không gom nhiều dòng thành một. Vì vậy scalar function dùng được ở `SELECT`, `WHERE`, `GROUP BY`, `ORDER BY`, và ở bên trong aggregate (`SUM(CASE WHEN ... END)`).

Hai quy tắc chi phối cả bài:

1. **`NULL` lan truyền.** Theo SQLite (SQL Language Expressions), hầu hết operator trả về `NULL` khi có một toán hạng là `NULL`; ngoại lệ là `AND`, `OR`, `IS`, `IS NOT`. Phần lớn hàm cũng vậy: `length(NULL)`, `substr(NULL, 1, 2)`, `'HN' || NULL` đều ra `NULL`. Các hàm sinh ra để xử lý `NULL` là `COALESCE`, `IFNULL`, `NULLIF`, `concat`, `concat_ws`.
2. **SQLite ưu tiên trả về một giá trị thay vì báo lỗi.** Chia cho 0 ra `NULL`, `CAST` một chuỗi rác ra `0`, chuỗi ngày sai định dạng hoặc modifier gõ nhầm làm hàm ngày trả `NULL`. PostgreSQL thì báo lỗi ở phần lớn các trường hợp này. Hệ quả thực tế: trên SQLite, một câu query sai vẫn chạy và trả về số trông hợp lý, nên bạn phải tự kiểm tra (đếm dòng `NULL`, so tổng) thay vì chờ engine báo.

---

### 2. Hàm chuỗi

| Hàm | Ý nghĩa (SQLite Core Functions) | Ví dụ |
|---|---|---|
| `length(X)` | Số ký tự tính theo Unicode code point (không phải số byte, cũng không phải số ký tự hiển thị). Số byte dùng `octet_length(X)` (SQLite 3.43+) | `length('Nguyễn')` = 6 (chuỗi NFC) |
| `substr(X, Y, Z)` | Lấy `Z` ký tự bắt đầu từ vị trí `Y`, đếm từ 1. `Y` âm thì đếm từ bên phải. `substring` là alias từ 3.34 | `substr('05/03/2026', 7, 4)` = `'2026'` |
| `instr(X, Y)` | Vị trí (từ 1) của lần xuất hiện đầu tiên của `Y` trong `X`, `0` nếu không có | `instr('ACC-001234', '-')` = 4 |
| `replace(X, Y, Z)` | Thay mọi `Y` bằng `Z`, so sánh phân biệt hoa thường (BINARY) | `replace('1,500,000', ',', '')` = `'1500000'` |
| `trim(X)`, `ltrim(X, Y)`, `rtrim(X, Y)` | Bỏ khoảng trắng (hoặc mọi ký tự có trong `Y`) ở hai đầu, bên trái, bên phải | `ltrim('000123', '0')` = `'123'` |
| `upper(X)`, `lower(X)` | Đổi hoa thường **chỉ cho ký tự ASCII** | xem ví dụ dưới |
| `X || Y` | Nối chuỗi; `NULL` ở một phía làm cả kết quả thành `NULL` | xem ví dụ dưới |
| `concat(X, ...)`, `concat_ws(SEP, X, ...)` | Nối, **bỏ qua** đối số `NULL` (SQLite 3.44+) | `concat_ws('-', 'HN', NULL, '01')` = `'HN-01'` |
| `printf(FMT, ...)` = `format(FMT, ...)` | Định dạng kiểu C `printf`; tên `format` có từ 3.38, `printf` được giữ làm alias | `printf('%.2f', 2.0 / 3)` = `'0.67'` |

```sql
SELECT length('Nguyễn')              AS len_chars,
       substr('05/03/2026', 7, 4)    AS yyyy,
       substr('ACC-001234', -6)      AS last6,
       instr('ACC-001234', '-')      AS dash_pos,
       replace('1,500,000', ',', '') AS no_comma,
       trim('  HN01  ')              AS trimmed,
       ltrim('000123', '0')          AS no_lead_zero;
```

| len_chars | yyyy | last6 | dash_pos | no_comma | trimmed | no_lead_zero |
|---|---|---|---|---|---|---|
| 6 | 2026 | 001234 | 4 | 1500000 | HN01 | 123 |

**Lưu ý về Unicode.** `length()` đếm code point, và mọi ví dụ tiếng Việt trong bài giả định chuỗi ở dạng Unicode NFC (chữ dựng sẵn: `ễ` là một code point). Nếu dữ liệu ở dạng NFD (chữ cơ sở cộng các dấu kết hợp), `ễ` thành ba code point, `length('Nguyễn')` ra 8 thay vì 6 và kết quả `upper`/`lower` hiển thị khác. Chuẩn hoá về NFC ở tầng ứng dụng trước khi nạp (trong Python: `unicodedata.normalize('NFC', s)`).

**Giới hạn ASCII với tiếng Việt.** Tài liệu SQLite ghi rõ `lower()` và `upper()` mặc định chỉ đổi ký tự ASCII; muốn đổi ký tự ngoài ASCII phải nạp ICU extension. Tương tự, `LIKE` không phân biệt hoa thường **chỉ với ASCII**: `'a' LIKE 'A'` là true nhưng với ký tự ngoài ASCII thì `LIKE` phân biệt hoa thường.

```sql
SELECT upper('nguyễn văn an') AS up,
       lower('TRẦN THỊ BÌNH') AS low,
       'an' LIKE 'AN'          AS like_ascii,
       'ă' LIKE 'Ă'            AS like_vn;
```

| up | low | like_ascii | like_vn |
|---|---|---|---|
| NGUYễN VăN AN | trẦn thỊ bÌnh | 1 | 0 |

Hệ quả: tìm khách hàng bằng `WHERE upper(full_name) = upper(?)` hoặc `LIKE` sẽ trượt khi tên có dấu khác hoa thường. Cách làm thường gặp là lưu thêm một cột đã chuẩn hoá (ví dụ không dấu, chữ thường) do ứng dụng tính, chứ không trông vào `upper()` của SQLite.

**Nối chuỗi và `NULL`:**

```sql
SELECT 'HN' || '01'                     AS piped,
       'HN' || NULL                     AS piped_null,
       concat('HN', NULL, '01')         AS concat_skip_null,
       concat_ws('-', 'HN', NULL, '01') AS concat_ws_skip_null,
       printf('%s-%06d', 'ACC', 1234)   AS formatted,
       printf('%.2f', 2.0 / 3)          AS two_dp;
```

| piped | piped_null | concat_skip_null | concat_ws_skip_null | formatted | two_dp |
|---|---|---|---|---|---|
| HN01 | *NULL* | HN01 | HN-01 | ACC-001234 | 0.67 |

`concat` và `concat_ws` cần SQLite 3.44 trở lên (lab 3.49 có). Trên bản cũ hơn, viết `COALESCE(a, '') || COALESCE(b, '')`. Chú ý `printf('%.2f', ...)` trả về **TEXT**, chỉ dùng cho hiển thị, không dùng để tính tiếp.

---

### 3. Số: chia số nguyên, ROUND và bẫy phần trăm

SQLite (SQL Language Expressions): các operator số học tính theo số nguyên nếu **cả hai** toán hạng là integer (và không tràn số), ngược lại tính theo số thực IEEE 754. **"Integer divide yields an integer result, truncated toward zero"**: phần thập phân bị cắt bỏ về phía 0, không làm tròn và không lấy floor. PostgreSQL giống hệt ở điểm này: tài liệu 9.3 ghi `5 / 2` ra `2` và `(-5) / 2` ra `-2`.

```sql
SELECT 7 / 2               AS a,
       7 / 2.0             AS b,
       -7 / 2              AS c,
       7 % 3               AS d,
       -7 % 2              AS e,
       1 / 0               AS f,
       1.0 * 7 / 2         AS g,
       CAST(7 AS REAL) / 2 AS h;
```

| a | b | c | d | e | f | g | h |
|---|---|---|---|---|---|---|---|
| 3 | 3.5 | -3 | 1 | -1 | *NULL* | 3.5 | 3.5 |

- `-7 / 2` ra `-3` (cắt về phía 0), không phải `-4` như floor division `//` của Python.
- `1 / 0` ra `NULL` trên SQLite, không báo lỗi. PostgreSQL báo `ERROR: division by zero` và **cả câu query thất bại**.
- Ép kiểu phải xảy ra **trước** phép chia. `CAST(7 / 2 AS REAL)` ra `3.0` vì phép chia số nguyên đã cắt mất `0.5` trước khi `CAST` chạy.

**Bẫy phần trăm.** Biểu thức được tính từ trái sang phải, nên vị trí của hằng số `100` quyết định kết quả:

```sql
SELECT 3 / 8 * 100             AS wrong_zero,
       100 * 3 / 8             AS wrong_truncated,
       100.0 * 3 / 8           AS correct,
       round(100.0 * 3 / 8, 1) AS correct_rounded;
```

| wrong_zero | wrong_truncated | correct | correct_rounded |
|---|---|---|---|
| 0 | 37 | 37.5 | 37.5 |

Cả hai cột sai đều không báo lỗi. `wrong_truncated` còn nguy hiểm hơn `wrong_zero` vì nó **trông hợp lý**, và với dữ liệu chia hết (ví dụ 1 / 4 = 25%) nó lại cho kết quả đúng, nên test với vài dòng có thể không phát hiện ra. Mẫu an toàn: `100.0 * tử_số / NULLIF(mẫu_số, 0)`.

**ROUND và ABS.** `round(X, Y)` của SQLite trả về **số thực** làm tròn đến `Y` chữ số thập phân; nếu `Y` bị bỏ qua **hoặc âm** thì được coi là `0`. Với các giá trị `.5`, SQLite làm tròn xa khỏi 0.

```sql
SELECT round(2.5)          AS r1,
       round(-2.5)         AS r2,
       round(3.14159, 2)   AS r3,
       round(1234.56, -1)  AS r4,
       typeof(round(7))    AS r5,
       abs(-150000)        AS r6;
```

| r1 | r2 | r3 | r4 | r5 | r6 |
|---|---|---|---|---|---|
| 3.0 | -3.0 | 3.14 | 1235.0 | real | 150000 |

Khác biệt với PostgreSQL (tài liệu 9.3): `round(numeric)` phá hoà bằng cách làm tròn xa khỏi 0 (giống SQLite), nhưng `round(double precision)` có cách phá hoà phụ thuộc platform, thường là "round to nearest even", nên `round(2.5::double precision)` thường ra `2`. `round(1234.56, -1)` trên PostgreSQL ra `1230` (làm tròn đến hàng chục), còn trên SQLite ra `1235.0` vì `Y` âm bị coi là `0`. Với tiền, giữ số nguyên theo đơn vị nhỏ nhất (bài 04) và chỉ làm tròn ở bước hiển thị.

---

### 4. CAST và type affinity

`CAST(expr AS type)` đổi giá trị sang storage class tương ứng với `type`. Quy tắc của SQLite (SQL Language Expressions, mục CAST):

| Chuyển | Quy tắc | Ví dụ |
|---|---|---|
| TEXT sang INTEGER | Lấy **tiền tố dài nhất** đọc được là số nguyên, bỏ phần còn lại; bỏ qua khoảng trắng đầu; không có tiền tố số thì ra `0`; phần mũ bị bỏ (`'123e+5'` ra `123`) | `'123abc'` ra `123`, `'abc'` ra `0`, `'1,500,000'` ra `1` |
| TEXT sang REAL | Tiền tố dài nhất đọc được là số thực; không có thì `0.0` | `'12.5kg'` ra `12.5` |
| REAL sang INTEGER | Số nguyên gần nhất nằm giữa giá trị đó và 0 (cắt về phía 0) | `-3.7` ra `-3` |
| `NULL` sang bất kỳ | Vẫn là `NULL` | `CAST(NULL AS INTEGER)` ra `NULL` |

```sql
SELECT CAST('123abc' AS INTEGER)    AS c1,
       CAST('abc' AS INTEGER)       AS c2,
       CAST('  42' AS INTEGER)      AS c3,
       CAST('12.9' AS INTEGER)      AS c4,
       CAST(-3.7 AS INTEGER)        AS c5,
       CAST('1,500,000' AS INTEGER) AS c6,
       CAST('12.5kg' AS REAL)       AS c7,
       CAST(NULL AS INTEGER)        AS c8;
```

| c1 | c2 | c3 | c4 | c5 | c6 | c7 | c8 |
|---|---|---|---|---|---|---|---|
| 123 | 0 | 42 | 12 | -3 | 1 | 12.5 | *NULL* |

`'1,500,000'` thành `1` là bẫy nghiêm trọng nhất với dữ liệu ngân hàng: file CSV xuất từ Excel hay có dấu phân cách hàng nghìn, và tổng tiền bị chia nhỏ hàng triệu lần mà không có lỗi nào. Phép toán số học trên TEXT cũng đổi chuỗi theo cách tương tự:

```sql
SELECT '10' + 5         AS t1,
       'N/A' + 0        AS t2,
       '1,500,000' + 0  AS t3;
```

| t1 | t2 | t3 |
|---|---|---|
| 15 | 0 | 1 |

**CAST khác type affinity ở đâu.** Theo tài liệu, `CAST` *luôn* chuyển đổi, kể cả khi mất thông tin và không đảo ngược được; còn `column affinity` chỉ đổi kiểu khi việc đổi không mất mát. Datatypes In SQLite, mục 3: TEXT chèn vào cột có affinity `NUMERIC`/`INTEGER` chỉ được đổi sang INTEGER hoặc REAL nếu nó là một literal số hợp lệ; nếu không, giá trị được lưu nguyên là TEXT (chi tiết affinity: bài 04). Vì thế cùng chuỗi `'123abc'`: chèn vào cột `INTEGER` thì vẫn là `'123abc'` kiểu `text`, còn `CAST` thì thành `123`. Ví dụ 2 bên dưới cho thấy cả hai cạnh nhau.

**Kiểm tra trước khi tin `CAST`: phép thử khứ hồi.** Một chuỗi là số nguyên "sạch" khi `CAST(CAST(x AS INTEGER) AS TEXT) = x`. `'1500000'` qua được; `'N/A'` thành `0` rồi `'0'`, khác `'N/A'` nên bị loại. Phép thử này khắt khe có chủ đích: `'007'` cũng bị loại (thành `'7'`), nên bạn thấy được dòng bất thường thay vì nuốt nó.

---

### 5. Ngày giờ trong SQLite: TEXT ISO-8601 và các hàm date/time

SQLite **không có storage class riêng cho ngày giờ** (Datatypes In SQLite, mục 2.2). Ngày giờ được lưu dưới dạng TEXT ISO-8601 (`'YYYY-MM-DD HH:MM:SS'`), REAL (Julian day) hoặc INTEGER (Unix time), và các hàm date/time đọc được cả ba. Khoá học này dùng TEXT ISO.

| Hàm | Trả về | Ví dụ |
|---|---|---|
| `date(v, mod...)` | TEXT `'YYYY-MM-DD'` | `date('2026-03-05 14:30:00')` = `'2026-03-05'` |
| `time(v, mod...)` | TEXT `'HH:MM:SS'` | `time('2026-03-05 14:30:00')` = `'14:30:00'` |
| `datetime(v, mod...)` | TEXT `'YYYY-MM-DD HH:MM:SS'` | `datetime('2026-03-05')` = `'2026-03-05 00:00:00'` |
| `strftime(fmt, v, mod...)` | TEXT theo định dạng: `%Y` năm, `%m` tháng 01-12, `%d` ngày, `%w` thứ trong tuần 0-6 (Chủ nhật = 0) | `strftime('%Y-%m', '2026-03-05')` = `'2026-03'` |
| `julianday(v, mod...)` | REAL: số ngày (có phần lẻ) tính từ một mốc cố định | dùng để trừ hai ngày |
| `unixepoch(v, mod...)` | INTEGER: số giây từ `1970-01-01 00:00:00` UTC (SQLite 3.38+) | `unixepoch('2026-03-01')` = 1772323200 |

**Modifier** được áp dụng lần lượt từ trái sang phải:

```sql
SELECT date('2026-03-05', 'start of month')                       AS month_start,
       date('2026-03-05', 'start of month', '+1 month', '-1 day') AS month_end,
       date('2026-03-05', '+30 days')                             AS plus_30_days,
       date('2026-03-05', 'weekday 1')                            AS next_monday,
       strftime('%w', '2026-03-05')                               AS day_of_week;
```

| month_start | month_end | plus_30_days | next_monday | day_of_week |
|---|---|---|---|---|
| 2026-03-01 | 2026-03-31 | 2026-04-04 | 2026-03-09 | 4 |

- `'weekday N'` đẩy ngày **tới** ngày gần nhất có thứ `N` (0 = Chủ nhật, 1 = Thứ hai); nếu ngày đó đã đúng thứ `N` thì giữ nguyên. `2026-03-05` là Thứ năm (`%w` = 4) nên ra Thứ hai `2026-03-09`. Giá trị `N` âm (lùi về trước) chỉ có từ SQLite 3.54.0, không dùng trong lab.
- Ngày cuối tháng: luôn viết `'start of month', '+1 month', '-1 day'`. **Đừng** cộng tháng vào ngày 29-31.

**Hiệu số ngày, ngày sai định dạng và cộng tháng ở cuối tháng:**

```sql
SELECT julianday('2026-03-31') - julianday('2026-03-01')                   AS days_diff,
       CAST(julianday('2026-03-31') - julianday('2026-03-01') AS INTEGER)  AS days_int,
       julianday('2026-03-02 06:00:00') - julianday('2026-03-01 18:00:00') AS half_day,
       date('2026-01-31', '+1 month')                                      AS jan31_plus_1m,
       date('2026-01-31', '+1 month', 'floor')                             AS jan31_floor,
       date('05/03/2026')                                                  AS bad_format,
       date('2026-03-05', '+1 dayz')                                       AS bad_modifier;
```

| days_diff | days_int | half_day | jan31_plus_1m | jan31_floor | bad_format | bad_modifier |
|---|---|---|---|---|---|---|
| 30.0 | 30 | 0.5 | 2026-03-03 | 2026-02-28 | *NULL* | *NULL* |

- `julianday` trả REAL, nên hiệu số của hai thời điểm có giờ khác nhau có phần lẻ (`0.5` = 12 giờ). Muốn "số ngày lịch" thì so hai giá trị `date(...)` hoặc `CAST(... AS INTEGER)` sau khi chắc cả hai đều là ngày không có giờ.
- `'2026-01-31' +1 month` ra `2026-03-03`: SQLite đổi tháng thành 2 giữ ngày 31, rồi chuẩn hoá "31 tháng 2" thành ngày 3 tháng 3. Tài liệu gọi đây là ngày mơ hồ (ambiguous date) khi dịch theo tháng hoặc năm; mặc định là `ceiling` (chọn ngày muộn hơn). Modifier `floor`, đặt ngay sau modifier dịch thời gian, lùi về ngày cuối của tháng trước, nên cột `jan31_floor` ra `2026-02-28`. Theo release notes, `ceiling` và `floor` được thêm từ SQLite 3.46.0, nên lab 3.49 có; đây là tính năng phụ thuộc phiên bản và không dùng trong bài chấm. PostgreSQL thì giữ nguyên ngày trừ khi vượt cuối tháng mới, khi đó lấy ngày cuối tháng (tài liệu 9.9: "March 31 plus 1 month becomes April 30").
- **Định dạng sai trả `NULL`, không báo lỗi.** SQLite chỉ nhận đúng các định dạng được liệt kê trong tài liệu (`YYYY-MM-DD`, `YYYY-MM-DD HH:MM`, `YYYY-MM-DD HH:MM:SS`, ...): "SQLite only supports the ones specifically enumerated above". `'05/03/2026'` hay `'2026-3-7'` (thiếu số 0) đều không nằm trong danh sách. Tài liệu cũng ghi: modifier không nhận ra, sai cú pháp hoặc gõ nhầm làm **cả hàm** trả `NULL`.

**`date()` không phải bộ kiểm tra ngày hợp lệ.** Trong mã nguồn `src/date.c` của bản 3.49.1, phần đọc `YYYY-MM-DD` chỉ chặn tháng ngoài khoảng 1-12 và ngày ngoài khoảng 1-31, nên tháng 13 hay ngày 32 ra `NULL`. Một ngày nằm trong khoảng đó nhưng không tồn tại, như 30/02, **không** bị từ chối: SQLite tính nó thành Julian day rồi in ra ngày tương ứng ở tháng sau (mã nguồn có chú thích "Example: 2023-02-31 -> 2023-03-03"). Trang Date And Time Functions không nói về trường hợp này, nên đừng dùng `date()` để validate.

```sql
SELECT date('2026-02-30')                           AS feb30,
       date('2026-02-30', '+0 days')                AS feb30_plus0,
       date('2026-13-01')                           AS month13,
       date('2026-02-32')                           AS day32,
       date('2026-02-28', '+0 days') = '2026-02-28' AS feb28_is_real,
       date('2026-02-30', '+0 days') = '2026-02-30' AS feb30_is_real;
```

| feb30 | feb30_plus0 | month13 | day32 | feb28_is_real | feb30_is_real |
|---|---|---|---|---|---|
| 2026-03-02 | 2026-03-02 | *NULL* | *NULL* | 1 | 0 |

Phép kiểm tra chặt: một chuỗi ISO `x` là ngày có thật khi `date(x, '+0 days') = x`. Modifier `'+0 days'` buộc SQLite tính lại năm-tháng-ngày từ Julian day, nên phép thử không phụ thuộc vào bước chuẩn hoá riêng cho lời gọi một đối số. Ngày ngoài khoảng cho `date(...)` là `NULL`, và `NULL = x` không true, nên cũng bị loại.

**So sánh chuỗi ngày.** Vì ngày là TEXT, `txn_date >= '2026-03-01'` là **so sánh chuỗi từng ký tự**. Phép so sánh này chỉ đúng thứ tự thời gian khi **mọi** giá trị cùng một định dạng ISO có độ dài cố định (năm, tháng, ngày đều đủ chữ số). Với `'05/03/2026'`, ký tự đầu `'0'` nhỏ hơn `'2'`, nên dòng này bị coi là "trước 2026-03-01" và rơi khỏi bộ lọc tháng 3 mà không có lỗi nào. Hai bẫy liên quan:

- Cột có giờ: `'2026-03-31 14:00:00' <= '2026-03-31'` là **false** (chuỗi dài hơn cùng tiền tố thì lớn hơn), nên `BETWEEN '2026-03-01' AND '2026-03-31'` bỏ sót mọi giao dịch trong ngày 31. Dùng khoảng nửa mở: `>= '2026-03-01' AND < '2026-04-01'`.
- `'now'` cho kết quả khác nhau mỗi lần chạy. Báo cáo và test nên dùng một ngày chốt cố định truyền vào, không dùng `'now'`.

Cách làm đúng với cột lẫn định dạng: chuẩn hoá về một chuỗi ISO bằng `CASE` + `substr`, chỉ giữ chuỗi đó khi `date(x, '+0 days') = x` (bọc `date()` đơn thuần chỉ loại được hình dạng không đọc được và tháng/ngày ngoài khoảng, không loại 30/02), rồi mới lọc hoặc gom nhóm trên cột đã chuẩn hoá. Đếm riêng các dòng chuẩn hoá ra `NULL` để không mất chúng.

![Cleaning a mixed-format date column before filtering](../../../assets/sql-fundamentals-08-mixed-date-cleaning.png)
<!-- alt: Cleaning a mixed-format date column before filtering. A raw TEXT date is first matched against the ISO pattern YYYY-MM-DD. If it matches the DD/MM/YYYY pattern instead, substr extracts year, month and day and rebuilds an ISO string. date() alone returns NULL only for unreadable shapes and out-of-range month or day such as month 13 or day 32, while a nonexistent day such as 30 February is normalized into the next month, so the candidate is kept only when date(x, '+0 days') equals x. Any other shape or a failed check becomes NULL and is counted for review. Only the cleaned ISO column is used for range filters and monthly grouping. A naive text comparison on the raw column silently drops the DD/MM/YYYY rows. -->

---

### 6. CASE, COALESCE, NULLIF và iif

**Searched CASE** (`CASE WHEN điều_kiện THEN ... END`) đánh giá các nhánh `WHEN` **từ trên xuống** và trả về kết quả của nhánh **đầu tiên có điều kiện true**. Tài liệu SQLite: "A NULL result is considered untrue when evaluating WHEN terms"; nếu không nhánh nào true và không có `ELSE` thì kết quả là `NULL`. Ba hệ quả:

1. **Thứ tự nhánh là logic nghiệp vụ.** Viết điều kiện rộng trước (`WHEN amount >= 1000000 THEN 'medium'`) thì nhánh hẹp sau (`WHEN amount >= 50000000 THEN 'large'`) không bao giờ được chạm tới.
2. **`ELSE` hứng cả `NULL`.** Với `amount IS NULL`, mọi phép so sánh `amount < ...` đều ra `NULL` (không true), nên dòng rơi xuống `ELSE`. Nếu `ELSE 'large'` thì giao dịch thiếu số tiền bị gắn nhãn "lớn". Đặt `WHEN amount IS NULL THEN 'unknown'` **lên đầu**.
3. **Thiếu `ELSE` thì ra `NULL`.** Đôi khi đó là ý muốn (dòng không khớp được để `NULL` cho dễ đếm), nhưng phải là lựa chọn có chủ đích.

**Simple CASE** (`CASE x WHEN v1 THEN ... END`) so sánh `x = v1`, nên `CASE amount WHEN NULL THEN ...` **không bao giờ khớp**. Tài liệu: nếu biểu thức gốc là `NULL` thì kết quả luôn là `ELSE` (hoặc `NULL` nếu không có `ELSE`).

```sql
DROP TABLE IF EXISTS amount_samples;
CREATE TABLE amount_samples (txn_id INTEGER PRIMARY KEY, amount INTEGER);
INSERT INTO amount_samples (txn_id, amount) VALUES
  (1, 250000), (2, 1000000), (3, 50000000), (4, NULL);

SELECT txn_id,
       amount,
       CASE WHEN amount < 1000000  THEN 'small'
            WHEN amount < 50000000 THEN 'medium'
            ELSE 'large' END                     AS band_naive,
       CASE WHEN amount >= 1000000  THEN 'medium'
            WHEN amount >= 50000000 THEN 'large'
            ELSE 'small' END                     AS band_wrong_order,
       CASE WHEN amount IS NULL     THEN 'unknown'
            WHEN amount < 1000000  THEN 'small'
            WHEN amount < 50000000 THEN 'medium'
            ELSE 'large' END                     AS band_fixed,
       CASE amount WHEN NULL THEN 'is null'
            ELSE 'not matched' END               AS simple_case_null
FROM amount_samples
ORDER BY txn_id;
```

| txn_id | amount | band_naive | band_wrong_order | band_fixed | simple_case_null |
|---|---|---|---|---|---|
| 1 | 250000 | small | small | small | not matched |
| 2 | 1000000 | medium | medium | medium | not matched |
| 3 | 50000000 | large | medium | large | not matched |
| 4 | *NULL* | large | small | unknown | not matched |

![Searched CASE evaluates WHEN branches top to bottom](../../../assets/sql-fundamentals-08-case-branch-order.png)
<!-- alt: Searched CASE evaluates WHEN branches top to bottom. A row's amount is tested against the WHEN branches in order and the first true branch wins. An IS NULL branch placed first sends missing amounts to unknown. Without it, every comparison with NULL is unknown rather than true, so the row falls through to ELSE and is wrongly labelled large. Writing the wider condition first makes later branches unreachable. -->

**Các hàm ngắn gọn:**

- `COALESCE(a, b, ...)` trả đối số khác `NULL` đầu tiên (cần ít nhất 2 đối số); `IFNULL(a, b)` là dạng 2 đối số của SQLite.
- `NULLIF(a, b)` trả `NULL` nếu `a = b`, ngược lại trả `a`. Dùng cho chia an toàn: `x / NULLIF(y, 0)`.
- `iif(B, X, Y)` là cách viết ngắn của `CASE WHEN B THEN X ELSE Y END` (SQLite tạo ra cùng bytecode). Dạng 3 đối số có từ SQLite 3.32; dạng 2 đối số, tên `if()` (3.48.0) và nhiều hơn 3 đối số (3.49.0) là tính năng mới, phụ thuộc phiên bản. PostgreSQL không có `iif`, nên code cần chạy trên cả hai engine thì dùng `CASE`.

```sql
SELECT COALESCE(NULL, NULL, 'not provided')        AS c1,
       NULLIF(0, 0)                                AS n1,
       NULLIF(5, 0)                                AS n2,
       100.0 * 3 / NULLIF(0, 0)                    AS safe_pct,
       iif(1500000 >= 1000000, 'medium+', 'small') AS i1,
       iif(NULL >= 1000000, 'medium+', 'small')    AS i2;
```

| c1 | n1 | n2 | safe_pct | i1 | i2 |
|---|---|---|---|---|---|
| not provided | *NULL* | 5 | *NULL* | medium+ | small |

`i2` ra `'small'` vì điều kiện `NULL` không true, đúng như `CASE`. Đây là cùng một bẫy `NULL` rơi vào nhánh "còn lại". Logic ba giá trị của `NULL` trong `WHERE` được phân tích sâu ở [SQL for Analytics bài 01](../../sql-for-analytics/01-select-filtering-null-logic/lesson.md); `CASE` bên trong `SUM`/`COUNT` để xoay cột là chủ đề của [SQL for Analytics bài 02](../../sql-for-analytics/02-aggregation-grain/lesson.md).

---

### 7. Đối chiếu PostgreSQL

Khối dưới đây là **PostgreSQL**, chỉ để đối chiếu, không chạy trên SQLite:

```sql
-- PostgreSQL
SELECT CAST('123abc' AS integer);                          -- ERROR:  invalid input syntax for type integer: "123abc"
SELECT '42'::integer + 1;                                  -- 43 (cú pháp :: là cách viết CAST riêng của PostgreSQL)
SELECT 1 / 0;                                              -- ERROR:  division by zero
SELECT 7 / 2, -7 / 2, 7 / 2.0;                             -- 3 | -3 | 3.5000000000000000
SELECT date_trunc('month', timestamp '2026-03-05 14:30:00'); -- 2026-03-01 00:00:00
SELECT date '2026-03-31' - date '2026-03-01';              -- 30 (date - date ra integer số ngày)
SELECT age(timestamp '2026-03-31', timestamp '2025-11-15'); -- 4 mons 16 days (interval)
SELECT date '2026-01-31' + interval '1 month';             -- 2026-02-28 00:00:00
SELECT round(2.5::numeric), round(2.5::double precision);  -- 3 | thường là 2 (tuỳ platform)
SELECT to_date('05/03/2026', 'DD/MM/YYYY');                -- 2026-03-05
```

Điểm cần nhớ: PostgreSQL có kiểu `date`, `timestamp`, `interval` thật, nên chuỗi ngày sai định dạng bị từ chối ngay khi chuyển kiểu thay vì âm thầm thành `NULL`; `date_trunc('month', ...)` tương đương `date(..., 'start of month')` của SQLite; `upper()`/`lower()` theo locale của database (với database UTF8 và locale phù hợp, chữ có dấu tiếng Việt được đổi hoa thường); `LIKE` của PostgreSQL phân biệt hoa thường, còn `ILIKE` là extension riêng của PostgreSQL.

## Ví dụ

### Ví dụ 1: Tỷ lệ giao dịch reversed theo kênh

Bảng tóm tắt theo kênh; kênh `branch` vừa mở nên chưa có giao dịch nào.

```sql
DROP TABLE IF EXISTS channel_stats;
CREATE TABLE channel_stats (
  channel        TEXT PRIMARY KEY,
  total_count    INTEGER NOT NULL,
  reversed_count INTEGER NOT NULL
);
INSERT INTO channel_stats (channel, total_count, reversed_count) VALUES
  ('mobile', 8, 3), ('atm', 4, 1), ('branch', 0, 0);

SELECT channel,
       reversed_count / total_count * 100                        AS pct_wrong_1,
       100 * reversed_count / total_count                        AS pct_wrong_2,
       ROUND(100.0 * reversed_count / NULLIF(total_count, 0), 1) AS pct_ok
FROM channel_stats
ORDER BY channel;
```

| channel | pct_wrong_1 | pct_wrong_2 | pct_ok |
|---|---|---|---|
| atm | 0 | 25 | 25.0 |
| branch | *NULL* | *NULL* | *NULL* |
| mobile | 0 | 37 | 37.5 |

- `pct_wrong_1` chia số nguyên trước nên `1 / 4` và `3 / 8` đều thành `0`.
- `pct_wrong_2` đúng với `atm` (chia hết) nhưng sai với `mobile` (37 thay vì 37.5). Một bộ test chỉ có dữ liệu chia hết sẽ không bắt được lỗi này.
- Dòng `branch`: SQLite ra `NULL` cho cả ba cột vì chia cho 0 ra `NULL`. Trên PostgreSQL, `pct_wrong_1` và `pct_wrong_2` làm **cả query** lỗi `division by zero`; chỉ `pct_ok` (có `NULLIF`) chạy được trên cả hai engine.

### Ví dụ 2: Cột số tiền nhập từ CSV: affinity, CAST ngây thơ và phép thử khứ hồi

```sql
DROP TABLE IF EXISTS staging_amounts;
CREATE TABLE staging_amounts (row_id INTEGER PRIMARY KEY, amount INTEGER);
INSERT INTO staging_amounts (row_id, amount) VALUES
  (1, '2500000'), (2, '1,500,000'), (3, 'N/A'), (4, NULL);

SELECT row_id,
       amount,
       typeof(amount)          AS stored_type,
       CAST(amount AS INTEGER) AS naive_cast,
       CASE
         WHEN CAST(CAST(replace(amount, ',', '') AS INTEGER) AS TEXT) = replace(amount, ',', '')
           THEN CAST(replace(amount, ',', '') AS INTEGER)
       END                     AS clean_amount
FROM staging_amounts
ORDER BY row_id;
```

| row_id | amount | stored_type | naive_cast | clean_amount |
|---|---|---|---|---|
| 1 | 2500000 | integer | 2500000 | 2500000 |
| 2 | 1,500,000 | text | 1 | 1500000 |
| 3 | N/A | text | 0 | *NULL* |
| 4 | *NULL* | null | *NULL* | *NULL* |

- Dòng 1: `'2500000'` là literal số hợp lệ nên affinity `INTEGER` đổi nó thành integer khi `INSERT`.
- Dòng 2 và 3: không phải literal hợp lệ nên được lưu nguyên là TEXT (cột khai báo `INTEGER` không chặn, xem `STRICT` ở bài 04). `CAST` ngây thơ biến chúng thành `1` và `0`: tổng tiền sai mà không có lỗi.
- `clean_amount`: bỏ dấu phẩy rồi kiểm tra khứ hồi; `'N/A'` không qua được và rơi vào nhánh thiếu `ELSE` nên ra `NULL`. Dòng 4 cũng ra `NULL` vì mọi phép trên `NULL` đều ra `NULL`. Bước tiếp theo trong pipeline là đếm và báo cáo các dòng `clean_amount IS NULL`.

### Ví dụ 3: Cột ngày lẫn hai định dạng

File của đối tác ghi ngày lúc theo `YYYY-MM-DD`, lúc theo `DD/MM/YYYY` (theo đặc tả của đối tác là ngày/tháng/năm).

```sql
DROP TABLE IF EXISTS partner_txn;
CREATE TABLE partner_txn (row_id INTEGER PRIMARY KEY, txn_date TEXT, amount INTEGER);
INSERT INTO partner_txn (row_id, txn_date, amount) VALUES
  (1, '2026-03-05', 1500000),
  (2, '05/03/2026', 250000),
  (3, '2026-02-27', 980000),
  (4, '31/03/2026', 4000000),
  (5, '2026-3-7',   300000);

-- Cách ngây thơ 1: so sánh chuỗi trực tiếp
SELECT row_id, txn_date
FROM partner_txn
WHERE txn_date >= '2026-03-01' AND txn_date < '2026-04-01';
```

Kết quả: chỉ 1 dòng `1 | 2026-03-05`, trong khi tháng 3 thực ra có 4 dòng (1, 2, 4, 5). `'05/03/2026'` nhỏ hơn `'2026...'` ở ký tự đầu; `'31/03/2026'` và `'2026-3-7'` lớn hơn cận trên `'2026-04-01'` khi so từng ký tự.

Chạy tiếp trên cùng bảng:

```sql
-- Cách ngây thơ 2: date() trên cột gốc
SELECT row_id, txn_date, date(txn_date) AS parsed
FROM partner_txn
ORDER BY row_id;
```

| row_id | txn_date | parsed |
|---|---|---|
| 1 | 2026-03-05 | 2026-03-05 |
| 2 | 05/03/2026 | *NULL* |
| 3 | 2026-02-27 | 2026-02-27 |
| 4 | 31/03/2026 | *NULL* |
| 5 | 2026-3-7 | *NULL* |

`WHERE date(txn_date) >= '2026-03-01' ...` vì vậy cũng chỉ giữ dòng 1: `NULL` không thoả điều kiện nào. Cách đúng là chuẩn hoá rồi kiểm tra bằng số đếm theo tháng (chạy tiếp trên cùng bảng):

```sql
SELECT strftime('%Y-%m', clean_date) AS txn_month,
       COUNT(*)                      AS row_count
FROM (
  SELECT CASE
           WHEN txn_date LIKE '____-__-__' THEN date(txn_date)
           WHEN txn_date LIKE '__/__/____'
             THEN date(substr(txn_date, 7, 4) || '-' || substr(txn_date, 4, 2) || '-' || substr(txn_date, 1, 2))
         END AS clean_date
  FROM partner_txn
) AS c
GROUP BY txn_month
ORDER BY txn_month;
```

| txn_month | row_count |
|---|---|
| *NULL* | 1 |
| 2026-02 | 1 |
| 2026-03 | 3 |

- Trong `LIKE`, `_` khớp đúng một ký tự bất kỳ, nên `'____-__-__'` chỉ kiểm tra **hình dạng** (10 ký tự, gạch ngang ở vị trí 5 và 8). Bọc `date(...)` chỉ biến thành `NULL` những chuỗi đúng hình dạng nhưng không đọc được (chữ thay cho số) hoặc có tháng/ngày ngoài khoảng (tháng 13, ngày 32). Một ngày không tồn tại như `'30/02/2026'` vẫn lọt qua: nó thành `date('2026-02-30')` = `'2026-03-02'`, tức một giao dịch tháng 2 bị đẩy sang tháng 3. Bảng này không có dòng như vậy nên kết quả trên không đổi, nhưng pipeline thật cần kiểm tra chặt hơn (khối dưới).
- Tổng `1 + 1 + 3 = 5` bằng số dòng của bảng: bất biến này chứng minh không dòng nào bị mất. Nhóm `NULL` (dòng `'2026-3-7'`) là việc cần làm tiếp: hỏi lại đối tác hoặc thêm một nhánh `WHEN` cho định dạng đó, chứ không âm thầm bỏ qua.
- `'12/03/2026'` theo kiểu Mỹ (MM/DD) là ngày 3 tháng 12. SQL không đoán được ý đồ; quy tắc `DD/MM/YYYY` phải đến từ đặc tả của nguồn dữ liệu.

Kiểm tra chặt bằng `date(iso, '+0 days') = iso`, chạy độc lập (không cần bảng):

```sql
SELECT raw,
       iso,
       date(iso)                                         AS loose_date,
       CASE WHEN date(iso, '+0 days') = iso THEN iso END AS strict_date
FROM (
  SELECT raw,
         substr(raw, 7, 4) || '-' || substr(raw, 4, 2) || '-' || substr(raw, 1, 2) AS iso
  FROM (SELECT '05/03/2026' AS raw
        UNION ALL SELECT '30/02/2026'
        UNION ALL SELECT '32/03/2026') AS s
) AS t
ORDER BY raw;
```

| raw | iso | loose_date | strict_date |
|---|---|---|---|
| 05/03/2026 | 2026-03-05 | 2026-03-05 | 2026-03-05 |
| 30/02/2026 | 2026-02-30 | 2026-03-02 | *NULL* |
| 32/03/2026 | 2026-03-32 | *NULL* | *NULL* |

`loose_date` biến 30/02 thành một ngày có thật nhưng sai; `strict_date` loại nó, và các dòng `NULL` được đếm riêng để hỏi lại nguồn dữ liệu.

## Lỗi thường gặp

- **Chia số nguyên trong tỷ lệ.** `a / b * 100` hoặc `100 * a / b` với `a`, `b` là integer: kết quả bị cắt mà không lỗi. Viết `100.0 * a / NULLIF(b, 0)`, và ép kiểu *trước* phép chia, không phải sau.
- **Tin vào `CAST` trên dữ liệu bẩn.** `CAST('1,500,000' AS INTEGER)` ra `1`, `CAST('N/A' AS INTEGER)` ra `0`. Làm sạch (`replace`, `trim`) rồi kiểm tra khứ hồi, và đếm các dòng bị loại. Trên PostgreSQL cùng câu đó báo lỗi, nên code "chạy được trên SQLite" chưa chắc chạy được trên production PostgreSQL.
- **So sánh chuỗi ngày khi định dạng không đồng nhất**, và `BETWEEN '...' AND '2026-03-31'` trên cột có giờ. Chuẩn hoá về ISO trước, lọc bằng khoảng nửa mở `>= đầu kỳ AND < đầu kỳ sau`.
- **Coi `date()` là bộ kiểm tra ngày hợp lệ.** `date()` chỉ trả `NULL` cho hình dạng không đọc được và tháng/ngày ngoài khoảng 1-12/1-31; `date('2026-02-30')` ra `'2026-03-02'` mà không báo gì. Kiểm tra bằng `date(x, '+0 days') = x`.
- **Cộng tháng vào ngày cuối tháng.** `date('2026-01-31', '+1 month')` ra `2026-03-03`. Ngày cuối tháng: `'start of month', '+1 month', '-1 day'`.
- **`CASE` không xử lý `NULL`, hoặc sai thứ tự nhánh.** `ELSE` hứng cả dòng `NULL`; nhánh rộng đặt trước che nhánh hẹp; `CASE x WHEN NULL` không bao giờ khớp. Đặt `WHEN x IS NULL` lên đầu và viết các khoảng theo một chiều (tăng dần với `<`).
- **`||` với cột có thể `NULL`.** `full_name || ' <' || email || '>'` ra `NULL` cho mọi khách chưa có email. Dùng `COALESCE(email, '')` hoặc `concat`/`concat_ws`.
- **Tìm kiếm không phân biệt hoa thường với tên tiếng Việt** bằng `upper()`/`lower()`/`LIKE`: chỉ đúng với ký tự ASCII trên SQLite mặc định.
- **Bọc cột trong hàm ở `WHERE`** (`WHERE date(txn_ts) = '2026-03-05'`, `WHERE upper(full_name) = ?`) làm index thường trên cột đó không dùng được. Vì sao và cách sửa (biểu thức sargable, expression index) là nội dung bài 09.

## Tự kiểm tra

Ghi dự đoán cho từng cột trước, rồi chạy để đối chiếu:

```sql
SELECT 10 / 4 * 4                                             AS p1,
       10 * 4 / 4                                             AS p2,
       CAST('0012' AS INTEGER)                                AS p3,
       substr('2026-03-05', 6, 2)                             AS p4,
       date('2026-02-28', '+1 day')                           AS p5,
       CASE WHEN NULL = NULL THEN 'equal' ELSE 'not equal' END AS p6,
       length(NULL)                                           AS p7,
       'Total: ' || 1500000                                   AS p8;
```

Đáp án: `p1` = 8 (vì `10 / 4` = 2), `p2` = 10, `p3` = 12, `p4` = `'03'`, `p5` = `'2026-03-01'` (2026 không phải năm nhuận), `p6` = `'not equal'` (`NULL = NULL` là `NULL`, không true), `p7` = *NULL*, `p8` = `'Total: 1500000'` (số được đổi sang TEXT khi nối).

Câu hỏi mở: với `CASE WHEN amount < 1000000 THEN 'small' WHEN amount < 50000000 THEN 'medium' ELSE 'large' END`, nếu 10% giao dịch có `amount IS NULL`, báo cáo "số giao dịch lớn" lệch đi bao nhiêu, theo chiều nào?

## Lab

Lab dùng ba bảng tự tạo trong file đề: `accounts` (6 tài khoản), `transactions` (16 giao dịch quý 1/2026, đã chuẩn hoá) và `raw_transfers` (11 dòng thô từ file đối tác, cột ngày lẫn hai định dạng, có dòng thiếu số tiền). Chạy trên web lab (SQLite qua sql.js) hoặc SQLite trên máy. Các bài dùng ngày chốt cố định `2026-03-31`, không dùng `'now'`.

- Đề bài (6 bài: dự đoán phép chia và `CAST`, gom theo tháng bằng `strftime`, số ngày giữa hai ngày và modifier, chuẩn hoá cột ngày lẫn định dạng, phân loại bằng `CASE` có `NULL`, tỷ lệ phần trăm an toàn với `NULLIF`): [lab/exercise.sql](lab/exercise.sql)
- Lời giải kèm số dòng, giá trị kỳ vọng và phân tích vì sao cách viết ngây thơ sai: [lab/solution.sql](lab/solution.sql)

Sau khi làm xong Lab, làm quiz:

```bash
python scripts/quiz.py 40-courses/sql-fundamentals/08-functions-cast-case/quiz.yml
```

## Tóm tắt

- Phép chia giữa hai integer cắt phần lẻ về phía 0 trên cả SQLite và PostgreSQL (`7 / 2` = 3, `-7 / 2` = -3). Tỷ lệ phần trăm luôn viết `100.0 * a / NULLIF(b, 0)`: ép sang số thực trước khi chia, và biến mẫu số 0 thành `NULL` (SQLite vốn ra `NULL`, PostgreSQL thì báo lỗi).
- `CAST` TEXT sang INTEGER/REAL trên SQLite lấy tiền tố số dài nhất và ra `0` khi không có tiền tố (`'123abc'` thành 123, `'abc'` thành 0, `'1,500,000'` thành 1), không bao giờ báo lỗi; affinity thì chỉ đổi khi không mất mát. Làm sạch rồi kiểm tra khứ hồi trước khi tin con số.
- Ngày trong SQLite là TEXT: hàm date/time chỉ đọc các định dạng ISO được liệt kê, chuỗi sai định dạng, tháng/ngày ngoài khoảng hoặc modifier sai làm hàm trả `NULL`, còn ngày không tồn tại như 30/02 bị chuẩn hoá sang tháng sau. Cột lẫn định dạng phải chuẩn hoá (`CASE` + `substr`), kiểm tra `date(x, '+0 days') = x`, rồi đếm lại tổng dòng.
- Dùng `strftime('%Y-%m', ...)` để gom theo tháng, `julianday(b) - julianday(a)` để tính số ngày (REAL), `'start of month', '+1 month', '-1 day'` cho ngày cuối tháng, và lọc bằng khoảng nửa mở.
- `CASE` lấy nhánh true đầu tiên từ trên xuống; `NULL` không bao giờ true nên rơi xuống `ELSE` (hoặc ra `NULL` nếu thiếu `ELSE`). Đặt `WHEN x IS NULL` lên đầu, viết các khoảng theo một chiều, và nhớ `CASE x WHEN NULL` không bao giờ khớp.
- `upper`, `lower` và tính không phân biệt hoa thường của `LIKE` trên SQLite mặc định chỉ áp dụng cho ASCII; `||` với `NULL` ra `NULL`, còn `concat`/`concat_ws` (3.44+) bỏ qua `NULL`.

## Tự đúc kết vào hub note

Sau khi chạy xong Lab và làm quiz, mở hub note [SQL fundamentals](../../../10-knowledge/data-engineering/sql-fundamentals.md) và **tự viết bằng lời của bạn** câu trả lời cho 3 câu hỏi dưới mục `### 8. Hàm scalar, CAST và CASE`: kết quả của `SELECT 7 / 2, 7 / 2.0, -7 / 2, CAST('123abc' AS INTEGER), CAST('abc' AS INTEGER);` và kết quả nào làm báo cáo phần trăm sai mà không lỗi; vì sao lọc tháng 3 trên cột `txn_date` lẫn định dạng bị thiếu dòng; và lời giải thích cho junior về thứ tự nhánh `WHEN` và nhánh `ELSE` khi `amount` có thể là `NULL`. Khi bạn giải thích được trôi chảy mà không cần nhìn lại bài học, hãy đánh dấu `[x]` cho từng câu hỏi.
