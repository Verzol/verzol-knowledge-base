---
title: "Môi trường lab và relational model"
type: lesson
domain: data-engineering
tags: [sql, sqlite, relational-model, table-grain, lab-environment, sql-js, python-sqlite3, identifiers, string-literals, error-messages]
status: growing
confidence: high
lang: vi
created: 2026-11-25
updated: 2026-11-25
sources:
  - "SQLite Documentation - SQL As Understood By SQLite: https://www.sqlite.org/lang.html"
  - "SQLite - Quirks, Caveats and Gotchas, section 3 Flexible Typing, section 4 Foreign Key Enforcement Is Off By Default, section 8 Double-quoted String Literals Are Accepted: https://www.sqlite.org/quirks.html"
  - "SQLite - SQL Keywords (quoting rules for 'x', \"x\", [x], `x` and the double-quote fallback): https://www.sqlite.org/lang_keywords.html"
  - "SQLite - SQL Language Expressions, Literal Values (single quotes, doubled apostrophe, no backslash escapes): https://www.sqlite.org/lang_expr.html"
  - "SQLite - CREATE TABLE: https://www.sqlite.org/lang_createtable.html"
  - "Python sqlite3 documentation (connect, ':memory:', implicit file creation, fetchall tuples, executescript, commit, sqlite3.sqlite_version, autocommit LEGACY_TRANSACTION_CONTROL and implicit BEGIN before INSERT/UPDATE/DELETE/REPLACE when isolation_level is not None, Connection.getconfig/setconfig and SQLITE_DBCONFIG_DQS_DML added in 3.12): https://docs.python.org/3/library/sqlite3.html"
  - "sql.js README (virtual database file stored in memory, no persistence, db.export, exec result {columns, values}, math and legacy extension functions): https://github.com/sql-js/sql.js"
  - "sql.js Makefile, SQLITE_COMPILATION_FLAGS (no SQLITE_DQS override, SQLITE_OMIT_LOAD_EXTENSION, SQLITE_ENABLE_MATH_FUNCTIONS): https://github.com/sql-js/sql.js/blob/master/Makefile"
  - "PostgreSQL Documentation - 5.1 Table Basics (row order unspecified, identical rows possible): https://www.postgresql.org/docs/current/ddl-basics.html"
related:
  - ../../../10-knowledge/data-engineering/sql-fundamentals.md
---
## Mục tiêu bài học

Sau bài này bạn làm được và giải thích được:

1. Chạy cùng một file setup (`lab/exercise.sql`) trên Python `sqlite3` (file `.db` hoặc `:memory:`) và trên web lab `sql.js`, và kể ra những điểm khác nhau giữa hai môi trường có thể làm kết quả khác nhau.
2. Mô tả một table là một tập hợp các dòng (row) có cùng các cột (column), phát biểu grain của từng bảng ngân hàng giả lập bằng một câu "một dòng là một ...", và kiểm tra grain bằng `COUNT(*)` so với `COUNT(DISTINCT ...)`.
3. Phân biệt entity và attribute, và giải thích vì sao phải chốt grain trước khi chọn `primary key`.
4. Viết một chuỗi `CREATE TABLE` + `INSERT` + `SELECT` tối thiểu, dùng nháy đơn cho chuỗi và nháy kép cho identifier, và dự đoán đúng `SELECT "amout" FROM transactions;` trả về gì trên SQLite.
5. Đọc ba thông báo lỗi hay gặp nhất của SQLite (`no such table`, `no such column`, `syntax error`) và tìm đúng chỗ sai.

## Lý thuyết

### 1. Khoá học chạy SQL ở đâu

SQLite là thư viện nhúng (embedded) chứ không phải server: không có tiến trình database riêng, chương trình của bạn mở thẳng một file (hoặc một vùng nhớ) và chạy SQL trong chính tiến trình đó (SQLite Quirks, mục 2). Khoá học dùng hai cách gọi cùng một engine:

| | Python `sqlite3` (máy local) | Web lab `sql.js` |
|---|---|---|
| Phiên bản SQLite | Phiên bản SQLite mà Python của lab liên kết tới (ở lab này là 3.49.1). Python không cố định một bản SQLite: bộ cài python.org cho Windows và macOS đóng gói sẵn thư viện, còn trên Linux thường dùng thư viện của hệ thống | 3.54.1 (sql.js 1.17) |
| Database | `sqlite3.connect("lab01.db")` mở file, **tự tạo file nếu chưa có**; `sqlite3.connect(":memory:")` tạo database chỉ nằm trong RAM | "virtual database file stored in memory", không tự lưu xuống đĩa |
| Vòng đời | File còn nguyên giữa các lần chạy; `:memory:` mất khi `close()` | Mỗi bài được chấm trên một database mới; tải lại trang là mất hết |
| Ghi dữ liệu | Mặc định (`LEGACY_TRANSACTION_CONTROL`) Python tự mở transaction trước `INSERT`, `UPDATE`, `DELETE` hoặc `REPLACE` (khi `isolation_level` khác `None` và chưa có transaction nào đang mở); phải gọi `con.commit()` thì mới lưu. Chi tiết ở bài 07 | Mỗi câu lệnh tự commit (chế độ autocommit mặc định của SQLite) |
| Kết quả trả về | `list` các `tuple`, NULL thành `None` | `[{columns: [...], values: [[...], ...]}]`, web lab hiển thị NULL |

![Two ways the course runs the same lab](../../../assets/sql-fundamentals-01-lab-runtimes.png)
<!-- alt: Two ways the course runs the same lab. The same exercise.sql setup script runs either in Python sqlite3, against a file database that survives restarts but needs commit, or a memory database that is gone on close, or in the web lab on sql.js, which builds a fresh in-memory database for every task and loses everything on page reload. Both start every connection with foreign keys off. -->

Cách web lab chấm một bài: tạo database mới trong bộ nhớ, chạy toàn bộ `exercise.sql` làm setup, chạy SQL của bạn và SQL lời giải trên hai bản sao riêng, rồi so **result set cuối cùng** (số cột, số dòng, giá trị; thứ tự dòng chỉ được so khi lời giải có `ORDER BY` ở ngoài cùng).

Chạy thử Python `sqlite3` tối thiểu (script độc lập):

```python
import sqlite3

con = sqlite3.connect(":memory:")
con.executescript("""
CREATE TABLE branches (branch_id INTEGER PRIMARY KEY, branch_code TEXT, city TEXT);
INSERT INTO branches VALUES (1, 'HN01', 'Ha Noi'), (2, 'HN02', 'Ha Noi'), (3, 'HCM01', 'Ho Chi Minh');
""")
print(con.execute("SELECT branch_code, city FROM branches ORDER BY branch_id").fetchall())
print(con.execute("SELECT NULL AS email").fetchone())

other = sqlite3.connect(":memory:")
try:
    other.execute("SELECT * FROM branches")
except sqlite3.OperationalError as e:
    print("OperationalError:", e)
con.close()
other.close()
```

Kết quả in ra:

```text
[('HN01', 'Ha Noi'), ('HN02', 'Ha Noi'), ('HCM01', 'Ho Chi Minh')]
(None,)
OperationalError: no such table: branches
```

Dòng cuối là bài học đầu tiên về môi trường: **mỗi lần `connect(":memory:")` là một database riêng, rỗng**. Bảng tạo ở connection này không tồn tại ở connection kia.

Khác biệt thứ hai là trạng thái còn sót lại trên file `.db`. Script dưới đây tạo bảng, chèn một dòng nhưng quên `commit()`, rồi mở lại file:

```python
import os
import sqlite3
import tempfile

path = os.path.join(tempfile.mkdtemp(), "lab01.db")

con = sqlite3.connect(path)
con.execute("CREATE TABLE fx_rates (rate_date TEXT, currency TEXT, rate_vnd INTEGER)")
con.execute("INSERT INTO fx_rates VALUES ('2026-11-02', 'USD', 26350)")
con.close()  # quên con.commit()

con = sqlite3.connect(path)
print(con.execute("SELECT COUNT(*) FROM fx_rates").fetchall())
try:
    con.execute("CREATE TABLE fx_rates (rate_date TEXT, currency TEXT, rate_vnd INTEGER)")
except sqlite3.OperationalError as e:
    print("OperationalError:", e)
con.close()
```

```text
[(0,)]
OperationalError: table fx_rates already exists
```

Hai hiện tượng trong cùng một script: bảng **còn** (vì `CREATE TABLE` chạy ngoài transaction nên được lưu ngay), nhưng dòng vừa `INSERT` **mất** (Python đã tự mở transaction trước `INSERT`, và `close()` mà không `commit()` thì SQLite rollback). Lần chạy thứ hai thì `CREATE TABLE` báo lỗi vì bảng đã có trong file. Trên web lab bạn không bao giờ gặp hai hiện tượng này vì mỗi bài bắt đầu từ database trống và mỗi câu lệnh tự commit. Cơ chế transaction được dạy kỹ ở bài 07; ở bài này chỉ cần nhớ: trên file `.db`, luôn `commit()` và luôn để setup bắt đầu bằng `DROP TABLE IF EXISTS`.

Các điểm khác còn lại có thể làm cùng một lab cho kết quả khác nhau:

- **Phiên bản SQLite khác nhau** (3.49.1 và 3.54.1): một hàm hay cú pháp mới có thể chạy trên web nhưng báo lỗi trên máy. Khoá học chỉ dùng tính năng có từ 3.49. Kiểm tra bằng `SELECT sqlite_version();` (chạy được ở cả hai môi trường) hoặc, trong Python, `print(sqlite3.sqlite_version)`; kết quả tuỳ máy.
- **Compile options khác nhau**: sql.js bật sẵn math functions và một bộ hàm mở rộng cũ (legacy extension functions), tắt `load_extension`; bản SQLite mà Python liên kết tới được build với bộ cờ khác. Xem bằng `PRAGMA compile_options;`. Hành vi double-quoted string ở mục 6 cũng phụ thuộc compile option.
- **Thiết lập theo connection**: `PRAGMA foreign_keys` mặc định OFF trên mọi connection mới ở cả hai môi trường (Quirks, mục 4), nên bài nào cần enforce foreign key phải bật lại (bài 03).
- **Thứ tự dòng khi không có `ORDER BY`** là không xác định. Hai phiên bản engine khác nhau có thể trả về thứ tự khác nhau cho cùng một query.

### 2. Relational model: table là một tập hợp các dòng

Ba khái niệm của relational model và tên gọi tương ứng trong SQL:

- **Relation** (quan hệ) tương ứng với **table**: một tập hợp các dòng cùng cấu trúc.
- **Tuple** tương ứng với **row**: một sự vật hoặc sự kiện cụ thể.
- **Attribute** tương ứng với **column**: một tính chất có tên, có kiểu dữ liệu, giống nhau cho mọi dòng.

Tài liệu PostgreSQL (5.1 Table Basics) nêu hai hệ quả cần nhớ từ đầu: số lượng và thứ tự **cột** là cố định, nhưng SQL không bảo đảm thứ tự **dòng** ("rows will appear in an unspecified order, unless sorting is explicitly requested"); và SQL không tự gán định danh duy nhất cho dòng, nên một bảng **có thể chứa nhiều dòng giống hệt nhau**. Nói cách khác, về lý thuyết relation là một tập hợp (set) không trùng, còn table trong SQL là một multiset: chống trùng là việc của bạn, bằng `PRIMARY KEY` hoặc `UNIQUE` (bài 03 và 05). Bảng `txn_import` trong lab là ví dụ một bảng không có khoá nên đã nhận dòng trùng.

### 3. Grain: "một dòng là một ..."

Grain của một bảng là câu trả lời cho câu hỏi "một dòng của bảng này đại diện cho đúng một cái gì". Viết nó thành một câu đầy đủ:

| Bảng | Grain | Cột (hoặc tổ hợp cột) phân biệt các dòng |
|---|---|---|
| `branches` | một dòng là một chi nhánh | `branch_id` |
| `customers` | một dòng là một khách hàng | `customer_id` |
| `accounts` | một dòng là một tài khoản; một khách hàng có thể có nhiều dòng | `account_id` |
| `daily_balances` (ví dụ 1) | một dòng là số dư cuối ngày của một tài khoản trong một ngày | (`account_id`, `balance_date`) |
| `txn_import` | kỳ vọng như `transactions`, nhưng thực tế là "một dòng là một dòng đọc từ một file" | không có, nên bị trùng |

Grain của `transactions` để bạn tự phát biểu trong phần Tự kiểm tra (có gợi ý cách kiểm tra trên dữ liệu lab).

Vì sao chốt grain **trước** khi chọn `primary key`: `primary key` là tập cột mà giá trị của nó phân biệt duy nhất mỗi dòng, và "duy nhất" chỉ có nghĩa khi đã biết một dòng là cái gì. Nếu grain của `daily_balances` là "một tài khoản một ngày" mà bạn chọn `account_id` làm khoá, ngày thứ hai của cùng tài khoản sẽ bị từ chối dù hoàn toàn hợp lệ. Ngược lại, nếu không có khoá nào (như `txn_import`), một file nạp lại hai lần sẽ âm thầm nhân đôi giao dịch. Grain cũng quyết định `COUNT(*)` đếm cái gì và `SUM` cộng cái gì: đếm dòng của `accounts` là đếm tài khoản, không phải đếm khách hàng. Phân tích sâu về grain khi aggregate nằm ở [SQL for Analytics bài 02](../../sql-for-analytics/02-aggregation-grain/lesson.md).

Kiểm tra nhanh một grain giả định "một dòng là một X có mã `id`": nếu `COUNT(*)` bằng `COUNT(DISTINCT id)` thì không có `id` nào lặp lại; nếu lớn hơn thì grain đã vỡ.

### 4. Entity và attribute

- **Entity** là một thứ có danh tính riêng (một mã phân biệt nó với mọi thứ cùng loại) và vòng đời riêng; nó thường (không phải luôn) được bảng khác tham chiếu tới. Khách hàng, tài khoản, chi nhánh là entity được nhiều dòng khác trỏ tới. Giao dịch cũng là entity, nhưng là entity dạng sự kiện (event): nó có `txn_id` và trạng thái riêng, chính nó trỏ tới tài khoản, còn trong dataset không bảng nào trỏ tới nó. Mỗi entity chính thường có một bảng riêng.
- **Attribute** là một tính chất mô tả entity: `segment` và `email` của khách hàng, `balance` và `product` của tài khoản, `amount` và `status` của giao dịch. Attribute là một cột.

Câu hỏi để phân biệt: "thứ này có danh tính riêng và vòng đời riêng không, và nó có các tính chất riêng của nó không?". Việc được bảng khác tham chiếu là một dấu hiệu hay gặp, không phải điều kiện bắt buộc. Chi nhánh có mã, thành phố, và được nhiều tài khoản tham chiếu, nên nó là entity với bảng `branches`, còn tài khoản chỉ giữ `branch_id`. Giao dịch có mã riêng và đi qua các trạng thái `pending`, `posted`, `reversed`, nên vẫn là entity dù không ai trỏ tới nó. `city` của khách hàng hiện chỉ là một giá trị chữ, không có danh tính hay tính chất riêng, nên là attribute. Khi một attribute bắt đầu cần tính chất riêng (ví dụ thành phố cần thêm vùng, múi giờ) thì đó là tín hiệu cân nhắc tách bảng, chủ đề normalization của bài 03.

### 5. CREATE TABLE, INSERT, SELECT đầu tiên

Chuỗi tối thiểu để có dữ liệu và đọc lại:

```sql
DROP TABLE IF EXISTS daily_balances;           -- cho phép chạy lại script nhiều lần
CREATE TABLE daily_balances (                  -- tên bảng, rồi danh sách cột
  account_id      INTEGER,                     -- tên cột + kiểu khai báo
  balance_date    TEXT,
  closing_balance INTEGER
);
INSERT INTO daily_balances (account_id, balance_date, closing_balance) VALUES
  (1001, '2026-11-01', 11700000);              -- liệt kê cột rõ ràng, chuỗi trong nháy đơn
SELECT account_id, balance_date, closing_balance FROM daily_balances;
```

Ba quy tắc từ tài liệu `CREATE TABLE` của SQLite và Quirks:

- Tạo một bảng đã tồn tại sẽ báo lỗi, trừ khi viết `CREATE TABLE IF NOT EXISTS` (khi đó lệnh không làm gì cả, kể cả khi cấu trúc khác). Trong lab, setup dùng `DROP TABLE IF EXISTS` rồi `CREATE TABLE` để luôn có cấu trúc mới nhất.
- Trên SQLite, kiểu dữ liệu là "advisory rather than mandatory" (Quirks, mục 3): khai báo `INTEGER` không ngăn bạn chèn chữ. Type affinity và `STRICT` là nội dung bài 04; constraint (`NOT NULL`, `CHECK`, ...) là bài 05.
- Luôn liệt kê cột trong `INSERT INTO t (c1, c2, ...)`: nếu bỏ danh sách cột, giá trị được gán theo thứ tự cột trong bảng và sẽ lệch ngay khi bảng thêm cột.

### 6. Nháy đơn, nháy kép và quirk của SQLite

Chuẩn SQL quy định (SQLite Keywords, Quirks mục 8, Expressions mục Literal Values):

- `'...'` (nháy đơn) là **string literal**. Dấu nháy đơn bên trong chuỗi được viết bằng hai dấu nháy liền nhau: `'it''s posted'`. Backslash escape kiểu C (`\'`) **không** được hỗ trợ.
- `"..."` (nháy kép) là **identifier**: tên bảng, tên cột. Dùng khi tên trùng keyword (`"order"`, `"group"`) hoặc có ký tự đặc biệt. SQLite còn chấp nhận `[...]` (kiểu SQL Server) và `` `...` `` (kiểu MySQL) cho identifier, nhưng đó không phải chuẩn.
- Tên không đặt trong nháy được hiểu là identifier. SQLite so khớp tên cột không phân biệt hoa thường.

Quirk: để tương thích với MySQL 3.x, SQLite sẽ coi một chuỗi trong nháy kép là **string literal nếu nó không khớp với identifier hợp lệ nào** (và ở vị trí đó được phép đặt một chuỗi). Chính trang Quirks gọi đây là "misfeature": một identifier gõ sai trong nháy kép không gây lỗi mà biến thành một chuỗi.

![How SQLite resolves a double-quoted token](../../../assets/sql-fundamentals-01-double-quote-resolution.png)
<!-- alt: How SQLite resolves a double-quoted token. A token in double quotes is first matched against column and table names. If it matches, it is an identifier, as standard SQL requires. If it does not match and double-quoted strings are enabled and a string is allowed in that place, SQLite silently turns it into a string literal, which is the misfeature. Otherwise SQLite raises no such column, which is also what PostgreSQL always does. -->

Vì vậy `SELECT "amout" FROM transactions;` (cột thật tên là `amount`) không báo lỗi trên bản build mặc định: SQLite không tìm thấy cột `amout`, chuyển `"amout"` thành chuỗi `'amout'`, và trả về **một dòng cho mỗi dòng của bảng**, mỗi dòng chứa đúng chữ `amout`. Bảng rỗng thì ra 0 dòng.

Mốc phiên bản (Quirks mục 8):

- Từ 3.27.0: dùng double-quoted string literal sẽ ghi một cảnh báo vào error log (ứng dụng thường không thấy).
- Từ 3.29.0: có thể tắt theo từng connection bằng `SQLITE_DBCONFIG_DQS_DML` và `SQLITE_DBCONFIG_DQS_DDL`, hoặc tắt khi build bằng `-DSQLITE_DQS=0`.
- Từ 3.41.0: **chỉ CLI `sqlite3`** tắt mặc định. Thư viện build mặc định (sql.js không đổi cờ này, bản mà Python liên kết tới thường cũng vậy) vẫn bật, nên cùng một câu có thể lỗi trong CLI nhưng chạy được trong Python và web lab.

Python 3.12 thêm `Connection.getconfig()` và `Connection.setconfig()` để xem và tắt hành vi này trên một connection:

```python
import sqlite3

con = sqlite3.connect(":memory:")
con.execute("CREATE TABLE transactions (txn_id INTEGER PRIMARY KEY, amount INTEGER)")
con.execute("INSERT INTO transactions VALUES (5001, 5000000), (5002, 1500000)")
con.commit()

print(con.getconfig(sqlite3.SQLITE_DBCONFIG_DQS_DML))
print(con.execute('SELECT txn_id, "amout" FROM transactions ORDER BY txn_id').fetchall())

con.setconfig(sqlite3.SQLITE_DBCONFIG_DQS_DML, False)
try:
    con.execute('SELECT "amout" FROM transactions')
except sqlite3.OperationalError as e:
    print(e)
con.close()
```

```text
True
[(5001, 'amout'), (5002, 'amout')]
no such column: "amout" - should this be a string literal in single-quotes?
```

Dòng đầu `True` cho biết bản SQLite của bạn đang bật double-quoted string cho DML; nếu máy của bạn in `False` thì bản build đã tắt sẵn và câu thứ hai sẽ báo lỗi ngay. Câu sau `setconfig` cố ý dùng một chuỗi SQL khác câu trước, vì Python cache các câu đã prepare theo đúng chuỗi SQL.

Dialect caveat (PostgreSQL): nháy kép **luôn** là identifier, nên câu tương đương báo `ERROR:  column "amout" does not exist`. Ngoài ra PostgreSQL đổi identifier không có nháy thành chữ thường, còn identifier trong nháy kép thì phân biệt hoa thường (`"Amount"` khác `amount`). Thói quen an toàn cho cả hai engine: chuỗi luôn dùng nháy đơn, tên cột viết thường, không cần nháy.

### 7. Đọc thông báo lỗi của SQLite

Python ném `sqlite3.OperationalError` với thông báo lấy nguyên văn từ SQLite; web lab hiển thị cùng thông báo đó. Bốn mẫu hay gặp nhất:

| Thông báo | Nghĩa | Kiểm tra gì |
|---|---|---|
| `no such table: X` | Không có bảng tên X trong database đang mở | Gõ sai tên; setup chưa chạy; đang ở connection hoặc file khác (mỗi `:memory:` là một database riêng) |
| `no such column: X` | Không cột nào của các bảng trong `FROM` tên là X | Gõ sai tên cột; **quên nháy đơn quanh một giá trị chuỗi** (`status = posted`); cột thuộc bảng khác |
| `near "X": syntax error` | Parser bị kẹt khi gặp token X | Lỗi thật thường nằm **ngay trước** X, không phải ở X |
| `table X already exists` | `CREATE TABLE` trên bảng đã có | Chạy lại setup trên file `.db`; thêm `DROP TABLE IF EXISTS` |

Nguy hiểm hơn lỗi là những câu sai mà **không có lỗi**: identifier gõ sai trong nháy kép, chuỗi nháy kép trùng tên một cột thật, và thiếu dấu phẩy trong danh sách cột (`SELECT txn_id amount` nghĩa là cột `txn_id` đặt alias `amount`). Ba bài debug trong lab dành cho đúng ba trường hợp này.

## Ví dụ

Các ví dụ chạy sau khi đã nạp `lab/exercise.sql`.

### Ví dụ 1: grain của bảng số dư cuối ngày

```sql
DROP TABLE IF EXISTS daily_balances;
CREATE TABLE daily_balances (
  account_id      INTEGER,
  balance_date    TEXT,
  closing_balance INTEGER
);
INSERT INTO daily_balances (account_id, balance_date, closing_balance) VALUES
  (1001, '2026-11-01', 11700000),
  (1001, '2026-11-02', 15200000),
  (1003, '2026-11-01', 9583000),
  (1003, '2026-11-02', 9583000);

SELECT account_id, balance_date, closing_balance
FROM daily_balances
ORDER BY account_id, balance_date;
```

```text
1001 | 2026-11-01 | 11700000
1001 | 2026-11-02 | 15200000
1003 | 2026-11-01 | 9583000
1003 | 2026-11-02 | 9583000
```

Kiểm tra xem `account_id` một mình có phân biệt được các dòng không:

```sql
SELECT COUNT(*) AS row_count,
       COUNT(DISTINCT account_id) AS account_count
FROM daily_balances;
```

```text
4 | 2
```

4 dòng nhưng chỉ 2 tài khoản, nên `account_id` không thể là `primary key`. Tổ hợp hai cột thì không lặp:

```sql
SELECT COUNT(*) AS distinct_pairs
FROM (SELECT DISTINCT account_id, balance_date FROM daily_balances);
```

```text
4
```

Grain "một tài khoản, một ngày" dẫn thẳng tới khoá (`account_id`, `balance_date`). Cách khai báo khoá nhiều cột học ở bài 03.

### Ví dụ 2: bẫy nháy kép và cách sửa

```sql
SELECT txn_id, "amout"
FROM transactions
WHERE account_id = 1001
ORDER BY txn_id;
```

```text
5001 | amout
5002 | amout
```

Không lỗi, nhưng cột thứ hai là chữ `amout` chứ không phải số tiền. Bỏ nháy để thấy lỗi thật:

```sql
SELECT txn_id, amout FROM transactions WHERE account_id = 1001;
```

```text
no such column: amout
```

Sửa đúng:

```sql
SELECT txn_id, amount
FROM transactions
WHERE account_id = 1001
ORDER BY txn_id;
```

```text
5001 | 5000000
5002 | 1500000
```

Biến thể khó thấy hơn: bảng `transactions` có cả cột `txn_type` (giá trị `'fee'` cho giao dịch thu phí) và cột `fee` (phí thu kèm, số nguyên). Viết chuỗi bằng nháy kép:

```sql
SELECT txn_id, amount
FROM transactions
WHERE txn_type = "fee"
ORDER BY txn_id;
```

Kết quả: 0 dòng. Vì `"fee"` khớp với cột `fee` nên nó là identifier, và điều kiện trở thành "so `txn_type` (chữ) với `fee` (số)", không dòng nào bằng nhau. Trong khi đó:

```sql
SELECT COUNT(*) AS posted_rows FROM transactions WHERE status = "posted";
```

```text
9
```

Câu này ra đúng chỉ vì **may mắn**: chưa có cột nào tên `posted`. Hai câu dùng cùng một thói quen xấu, một câu đúng, một câu sai, và không câu nào báo lỗi. Sửa bằng nháy đơn: `WHERE txn_type = 'fee'` ra 2 dòng (5007 và 5010).

Chuỗi có dấu nháy đơn bên trong:

```sql
SELECT 'it''s posted' AS note;
```

```text
it's posted
```

### Ví dụ 3: đọc lỗi, predict rồi run

| Câu lệnh | Lỗi SQLite | Đọc lỗi |
|---|---|---|
| `SELECT * FROM txns;` | `no such table: txns` | Tên bảng là `transactions` |
| `SELECT txn_id FROM transactions WHERE status = posted;` | `no such column: posted` | Thiếu nháy đơn: `'posted'` |
| `SELECT amount FORM transactions;` | `near "transactions": syntax error` | `FORM` bị hiểu là alias của `amount` (như `amount AS FORM`), nên parser chỉ kẹt ở token sau đó. Lỗi thật là `FORM` gõ sai từ `FROM`, nằm ngay trước token được báo |
| `CREATE TABLE branches (branch_id INTEGER);` | `table branches already exists` | Bảng đã được setup tạo |

## Lỗi thường gặp

- **Dùng nháy kép cho giá trị chuỗi** (`status = "posted"`): hôm nay chạy đúng, mai sai khi bảng có thêm cột trùng tên; trên PostgreSQL thì báo lỗi ngay. Luôn dùng nháy đơn cho chuỗi.
- **Gõ sai tên cột trong nháy kép**: ra cả cột chứa đúng tên gõ sai, không có lỗi. Khi thấy một cột lặp lại cùng một chữ trên mọi dòng, nghĩ ngay tới quirk này.
- **Thiếu dấu phẩy giữa hai cột**: `SELECT txn_id amount` trả về một cột chứ không phải hai. Đếm số cột trong kết quả.
- **Mong đợi một thứ tự dòng mà không viết `ORDER BY`**: thứ tự không được bảo đảm, và web lab chỉ so thứ tự khi lời giải có `ORDER BY`.
- **Đếm nhầm entity vì nhầm grain**: `COUNT(*)` trên `accounts` là số tài khoản, không phải số khách hàng.
- **Chạy lại setup trên file `.db` không có `DROP TABLE IF EXISTS`**: gặp `table ... already exists`, hoặc tệ hơn là dữ liệu của lần chạy trước còn sót.
- **Quên `con.commit()` trong Python khi làm việc với file**: dữ liệu biến mất khi đóng connection.
- **Nghĩ hai `:memory:` là một**: mỗi lần `connect(":memory:")` là một database mới, rỗng.

## Tự kiểm tra

Dự đoán trước, rồi chạy sau khi nạp `lab/exercise.sql`:

1. Phát biểu grain của `transactions` bằng một câu "một dòng là một ...". Cột nào cho phép kiểm tra grain đó, và câu query nào chứng minh nó đúng trên dữ liệu lab?
   Gợi ý (không phải đáp án): chạy `SELECT COUNT(*) AS row_count, COUNT(DISTINCT txn_id) AS distinct_txn_ids FROM transactions;`, rồi xem hai dòng 5003 và 5004 bằng `SELECT txn_id, account_id, txn_ts, txn_type, amount FROM transactions WHERE txn_id IN (5003, 5004) ORDER BY txn_id;`. Từ hai dòng đó, tự quyết định: trong bảng này một lần chuyển khoản là một dòng hay hai dòng, và vì vậy "một giao dịch" trong câu grain của bạn nghĩa chính xác là gì.
2. `SELECT COUNT(*) FROM accounts WHERE customer_id = 102;` trả về số nào? Con số đó đếm khách hàng hay đếm tài khoản?
3. `SELECT "status", "posted" FROM transactions WHERE txn_id = 5005;` trả về gì?
4. `SELECT 'txn_id' FROM transactions WHERE txn_id = 5001;` trả về gì?
5. `SELECT COUNT(*) FROM transactions WHERE status = "Posted";` trả về số nào, và vì sao không báo lỗi?
6. `SELECT txn_id FROM transactions WHERE channel = mobile;` báo lỗi gì?

Đáp án để đối chiếu sau khi chạy: (2) `3`, đếm tài khoản; (3) `pending | posted`: cột đầu là giá trị thật của cột `status`, cột sau là chuỗi `'posted'` vì không có cột nào tên `posted`; (4) chữ `txn_id`, vì nháy đơn luôn là chuỗi; (5) `0`: không có cột tên `Posted` nên đó là chuỗi `'Posted'`, và so sánh chuỗi mặc định phân biệt hoa thường; (6) `no such column: mobile`. Câu 1 tự trả lời.

## Lab

- Đề bài: [lab/exercise.sql](lab/exercise.sql). File này là setup (chỉ có DDL và `INSERT`) cộng 6 bài "predict, run, explain": đọc grain, kiểm tra grain của bảng staging, viết `CREATE TABLE` + `INSERT` + `SELECT` đầu tiên, và ba bài debug các câu sai không báo lỗi.
- Lời giải: [lab/solution.sql](lab/solution.sql), mỗi bài có số dòng và giá trị mong đợi, kèm giải thích bẫy.
- Chạy local bằng Python (đứng trong thư mục `lab/`). Lệnh dưới đây tạo `lab01.db` trong thư mục tạm của hệ điều hành, **không** tạo trong repo, và in ra đường dẫn của file:

```text
python -c "import os, sqlite3, tempfile; p = os.path.join(tempfile.gettempdir(), 'lab01.db'); con = sqlite3.connect(p); con.executescript(open('exercise.sql', encoding='utf-8').read()); con.close(); print(p)"
```

- Đừng tạo file `.db` bên trong repo: `.gitignore` hiện không bỏ qua `*.db`, nên file nhị phân đó rất dễ bị commit nhầm. Nếu lỡ tạo `lab01.db` trong `lab/`, hãy xoá nó sau khi học xong.
- Quiz:

```text
python scripts/quiz.py 40-courses/sql-fundamentals/01-environment-relational-model/quiz.yml
```

## Tóm tắt

- Cùng một engine SQLite nhưng hai môi trường: Python `sqlite3` (file `.db` còn lại giữa các lần chạy và cần `commit()`, `:memory:` mất khi đóng) và `sql.js` (database mới cho mỗi bài, mất khi tải lại trang). Phiên bản SQLite được liên kết, compile options và trạng thái sót lại là các nguồn chênh lệch kết quả.
- Table là một tập hợp dòng không có thứ tự và có thể chứa dòng trùng; muốn có thứ tự thì `ORDER BY`, muốn chống trùng thì khoá hoặc constraint.
- Grain là câu "một dòng là một ...". Chốt grain trước, rồi `primary key` là tập cột thể hiện đúng grain đó; kiểm tra bằng `COUNT(*)` so với `COUNT(DISTINCT ...)`.
- Entity có danh tính và vòng đời riêng (thường, nhưng không phải luôn, được bảng khác tham chiếu), nên có bảng riêng; attribute là cột mô tả entity.
- Nháy đơn là chuỗi, nháy kép là identifier. Trên SQLite build mặc định, nháy kép không khớp tên nào sẽ âm thầm thành chuỗi; PostgreSQL luôn báo lỗi.
- `no such column` thường là gõ sai tên hoặc quên nháy đơn; `near "X": syntax error` nghĩa là lỗi thật nằm ngay trước X.

## Tự đúc kết vào hub note

Mở [SQL fundamentals](../../../10-knowledge/data-engineering/sql-fundamentals.md), mục "1. Môi trường lab và relational model". Sau bài này bạn có thể tự trả lời, **bằng lời của mình**, cả ba câu hỏi:

- Grain của `transactions` viết dạng "một dòng là một ...", và vì sao phải chốt grain trước khi chọn `primary key`.
- `SELECT "amout" FROM transactions;` trả về gì trên SQLite và vì sao không có lỗi.
- (L5) Giải thích cho một junior những khác biệt giữa `sql.js` in-memory và Python `sqlite3` với file `.db` có thể làm kết quả khác nhau.

Đánh dấu các ô đó khi bạn đã viết xong câu trả lời của chính mình; điền thêm định nghĩa `grain` vào phần Thuật ngữ cần nắm.
