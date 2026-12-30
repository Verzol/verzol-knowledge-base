---
title: "Primary key, foreign key và normalization"
type: lesson
domain: data-engineering
tags: [sql, sqlite, postgresql, primary-key, candidate-key, surrogate-key, rowid, foreign-key, referential-integrity, pragma-foreign-keys, on-delete, null-handling, normalization, update-anomaly, denormalization]
status: growing
confidence: high
lang: vi
created: 2026-11-25
updated: 2026-11-25
sources:
  - "SQLite Documentation - SQLite Foreign Key Support (sections 1-4: enabling with PRAGMA foreign_keys per connection, no-op inside a multi-statement transaction, parent key must be PRIMARY KEY or UNIQUE and 'foreign key mismatch', NULL child key needs no parent, child key indexes, ON DELETE / ON UPDATE actions NO ACTION, RESTRICT, SET NULL, SET DEFAULT, CASCADE): https://www.sqlite.org/foreignkeys.html"
  - "SQLite Documentation - Quirks, Caveats, and Gotchas (section 4 Foreign Key Enforcement Is Off By Default, enforcement added in 3.6.19, -DSQLITE_DEFAULT_FOREIGN_KEYS=1; section 5 PRIMARY KEYs Can Sometimes Contain NULLs): https://www.sqlite.org/quirks.html"
  - "SQLite Documentation - CREATE TABLE (3.5 The PRIMARY KEY: at most one per table, NULL allowed unless INTEGER PRIMARY KEY / STRICT / WITHOUT ROWID / NOT NULL; 3.6 UNIQUE and PRIMARY KEY implemented by a unique index except INTEGER PRIMARY KEY; 5 ROWIDs and the INTEGER PRIMARY KEY: only the exact type name INTEGER makes a rowid alias, INT and BIGINT do not, PRIMARY KEY DESC exception): https://www.sqlite.org/lang_createtable.html"
  - "SQLite Documentation - Autoincrement (usual ROWID algorithm: one larger than the largest ROWID, 1 for an empty table; AUTOINCREMENT prevents reuse, sqlite_sequence, extra overhead, usually not needed, only on INTEGER PRIMARY KEY): https://www.sqlite.org/autoinc.html"
  - "SQLite Documentation - PRAGMA statements (PRAGMA foreign_keys is a no-op within a transaction; PRAGMA foreign_key_check returns table, rowid, parent, fkid): https://www.sqlite.org/pragma.html"
  - "SQLite Documentation - The ON CONFLICT clause (IGNORE works like ABORT for foreign key constraint errors): https://www.sqlite.org/lang_conflict.html"
  - "PostgreSQL 19 Documentation - 5.5 Constraints, 5.5.4 Primary Keys and 5.5.5 Foreign Keys (unique and not null, at most one primary key, referential integrity, referenced columns must be primary key or unique, default ON DELETE NO ACTION, RESTRICT cannot be deferred, CASCADE, SET NULL / SET DEFAULT with optional column list, NULL referencing columns and MATCH FULL, indexing referencing columns): https://www.postgresql.org/docs/current/ddl-constraints.html"
  - "Microsoft Learn - Description of the database normalization basics (redundancy and inconsistent dependency, first, second and third normal form, EXCEPTION: third normal form is not always practical, cities and ZIP codes example, apply it to data that changes frequently): https://learn.microsoft.com/en-us/office/troubleshoot/access/database-normalization-description"
related:
  - ../../../10-knowledge/data-engineering/sql-fundamentals.md
---
## Mục tiêu bài học

Sau bài này bạn có thể:

- Chọn `primary key` từ grain của bảng; phân biệt `candidate key`, `natural key` và `surrogate key`. Giải thích vì sao trong SQLite chỉ `INTEGER PRIMARY KEY` (đúng tên kiểu `INTEGER`) mới là alias của `rowid`, còn `INT PRIMARY KEY` hay `BIGINT PRIMARY KEY` thì không.
- Dự đoán đúng kết quả của một `INSERT` trỏ tới `account_id` không tồn tại khi `PRAGMA foreign_keys` OFF và khi ON. Nhận ra hai bẫy: đặt `PRAGMA` bên trong transaction là no-op, và `INSERT OR IGNORE` không bỏ qua lỗi foreign key. Tìm được orphan row có sẵn bằng `PRAGMA foreign_key_check` hoặc anti-join.
- Chọn hành động `ON DELETE` (`NO ACTION`/`RESTRICT`, `CASCADE`, `SET NULL`) và dự đoán tác động lên bảng con. Giải thích vì sao foreign key mang giá trị `NULL` không cần dòng cha.
- Chỉ ra update, insert và delete anomaly trong bảng `accounts_wide`, đưa bảng về 1NF, 2NF, 3NF, tách bằng `INSERT ... SELECT DISTINCT` sau một bước kiểm tra trước, rồi `JOIN` lại để chứng minh không mất dữ liệu.
- Lập luận được khi nào nên dừng chuẩn hoá (denormalization trade-off), dựa trên tần suất thay đổi của dữ liệu và chi phí `JOIN`.

## Lý thuyết

### 1. Primary key: danh tính của một dòng

Ở Bài 01 bạn đã chốt grain bằng một câu "một dòng là một ...". `Primary key` (PK) là cột, hoặc nhóm cột, mà giá trị của nó xác định duy nhất một dòng ở đúng grain đó. PostgreSQL Documentation (5.5.4) viết: PK "requires that the values be both unique and not null", và "A table can have at most one primary key". SQLite cũng chỉ cho phép một `PRIMARY KEY` trên mỗi bảng. Nếu bảng có hai mệnh đề `PRIMARY KEY`, câu `CREATE TABLE` báo lỗi.

Ba khái niệm cần tách bạch:

- **Candidate key**: một cột hoặc một nhóm cột *tối thiểu* đủ để xác định duy nhất mỗi dòng. Trong `customers`, cả `customer_id` lẫn `national_id` (số CCCD) đều là candidate key. `email` thì không phải: khách có thể chưa cung cấp (`NULL`), và cả gia đình có thể dùng chung một địa chỉ.
- **Primary key** là candidate key được chọn làm danh tính chính. Các candidate key còn lại nên được giữ bằng ràng buộc `UNIQUE` (Bài 05).
- **Natural key** và **surrogate key**:

| | Natural key | Surrogate key |
|---|---|---|
| Là gì | Giá trị có nghĩa nghiệp vụ, tồn tại ngoài database | Số vô nghĩa do database sinh ra |
| Ví dụ ngân hàng | số CCCD, `branch_code = 'HN01'`, mã tiền tệ `'VND'` | `customer_id = 201`, `account_id = 1001` |
| Rủi ro | có thể đổi (CMND 9 số chuyển sang CCCD 12 số, khách đổi email), có thể thiếu (khách nước ngoài không có CCCD), có thể là composite rộng | không tự chống trùng nghiệp vụ: cùng một người có thể bị tạo hai `customer_id` |

Quy tắc thực dụng: dùng surrogate key làm PK, và đặt `UNIQUE` lên natural key để chặn trùng. Foreign key ở mọi bảng con trỏ tới surrogate key, nên khi natural key đổi bạn chỉ sửa một dòng. Ngược lại, natural key ngắn, ổn định và do chính tổ chức kiểm soát (mã chi nhánh, mã tiền tệ) vẫn dùng làm PK được. Lab Bài 6 dùng `branch_code` làm PK của `branches_3nf`.

PK có thể là composite. Tài khoản đồng sở hữu (joint account) cần bảng `account_holders` với `PRIMARY KEY (account_id, customer_id)`: grain là "một người đứng tên trên một tài khoản".

**Dialect caveat.** Theo chuẩn SQL, PK luôn ngụ ý `NOT NULL`. SQLite Quirks (mục 5) ghi rằng do một lỗi lịch sử, SQLite cho phép `NULL` trong cột PK, trừ khi cột là `INTEGER PRIMARY KEY`, bảng là `STRICT` hoặc `WITHOUT ROWID`, hoặc cột khai báo thêm `NOT NULL`. Bài 05 phân tích kỹ; ở đây chỉ cần nhớ rằng PostgreSQL luôn chặn `NULL` trong PK.

### 2. SQLite: rowid và INTEGER PRIMARY KEY

Mọi bảng thường của SQLite (rowid table) có một cột ẩn là `rowid`, kiểu số nguyên 64-bit. SQLite CREATE TABLE (mục 5) nêu quy tắc: nếu PK chỉ gồm một cột và kiểu khai báo của cột đó là `"INTEGER"` (hoa thường tuỳ ý), cột đó trở thành **alias của rowid**. Tài liệu nói rõ: "Other integer type names like "INT" or "BIGINT" or "SHORT INTEGER" or "UNSIGNED INTEGER" causes the primary key column to behave as an ordinary table column with integer affinity and a unique index, not as an alias for the rowid."

Hệ quả cụ thể:

| | `branch_id INTEGER PRIMARY KEY` | `branch_id INT PRIMARY KEY` |
|---|---|---|
| Là alias của `rowid`? | Có: `branch_id` và `rowid` là một | Không: có hai giá trị riêng |
| Index | Không cần index riêng (dữ liệu đã sắp theo rowid) | Tạo thêm unique index `sqlite_autoindex_<bảng>_1` |
| `INSERT` bỏ trống hoặc truyền `NULL` | Tự sinh số nguyên | Cột nhận `NULL` (quirk ở mục 1), không tự sinh số |

- Thuật toán sinh số thông thường (SQLite Autoincrement): "give the newly created row a ROWID that is one larger than the largest ROWID in the table prior to the insert. If the table is initially empty, then a ROWID of 1 is used."
- Ngoại lệ hiếm gặp: `INTEGER PRIMARY KEY DESC` viết trong định nghĩa cột **không** phải alias. Tài liệu giữ hành vi này để tương thích ngược với một lỗi cũ.
- `AUTOINCREMENT` chỉ đổi một điều: không bao giờ dùng lại rowid của dòng đã xoá (SQLite theo dõi số lớn nhất trong bảng `sqlite_sequence`). Tài liệu viết: "The AUTOINCREMENT keyword imposes extra CPU, memory, disk space, and disk I/O overhead and should be avoided if not strictly needed. It is usually not needed." Khoảng trống id sau rollback học ở Bài 07.
- PostgreSQL không có `rowid`. Cột id tự sinh dùng `GENERATED ... AS IDENTITY` (Bài 05).

### 3. Foreign key và referential integrity

PostgreSQL Documentation (5.5.5): "A foreign key constraint specifies that the values in a column (or a group of columns) must match the values appearing in some row of another table. We say this maintains the *referential integrity* between two related tables."

Thuật ngữ: bảng được trỏ tới là **parent table** (cột được trỏ tới là parent key), bảng chứa `REFERENCES` là **child table** (cột đó là child key). Dòng con trỏ tới một parent key không tồn tại gọi là **orphan row**.

Các quy tắc cần nhớ:

1. **Parent key phải là `PRIMARY KEY` hoặc `UNIQUE`.** Điều này đúng ở cả hai engine. Nếu không thoả, SQLite báo lỗi `foreign key mismatch` khi chạy DML (lúc foreign key đang bật).
2. **Child key bằng `NULL` không cần dòng cha.** SQLite Foreign Key Support: "if the foreign key column ... is NULL, then no corresponding entry in the artist table is required". PostgreSQL cũng vậy theo mặc định: "a referencing row need not satisfy the foreign key constraint if any of its referencing columns are null", và khuyên: "If you don't want referencing rows to be able to avoid satisfying the foreign key constraint, declare the referencing column(s) as NOT NULL." Một quan hệ bắt buộc vì thế cần **cả** `REFERENCES` lẫn `NOT NULL`.
3. **Khai báo foreign key không tự tạo index trên child key.** Cả hai tài liệu đều khuyên tạo index cho child key: thiếu index thì mỗi lần xoá hoặc sửa một dòng cha, engine phải quét toàn bộ bảng con. Index học ở Bài 09.

### 4. SQLite: PRAGMA foreign_keys

Đây là điểm SQLite khác hẳn PostgreSQL. Ở PostgreSQL, FK đã khai báo luôn được thực thi mặc định, không có công tắc bật/tắt theo connection như SQLite (trừ trường hợp `DEFERRABLE` kiểm tra lúc commit, hoặc `NOT VALID` / tắt trigger có chủ ý). SQLite Quirks (mục 4) kể rằng SQLite chỉ thêm khả năng thực thi foreign key từ bản 3.6.19 (2009). Để không làm hỏng hàng triệu database cũ, **enforcement mặc định tắt**. Bật lúc chạy bằng `PRAGMA foreign_keys = ON`, hoặc lúc biên dịch bằng `-DSQLITE_DEFAULT_FOREIGN_KEYS=1`.

Bốn sự thật vận hành:

- **Theo từng connection.** "must be enabled separately for each database connection". Mỗi lần mở connection mới, kể cả mỗi database `sql.js` mới của web lab, giá trị lại là 0. `PRAGMA foreign_keys;` trả về 0 hoặc 1.
- **No-op trong transaction.** "It is not possible to enable or disable foreign key constraints in the middle of a multi-statement transaction ... Attempting to do so does not return an error; it simply has no effect." Trang PRAGMA nói thêm: chỉ đổi được khi không có `BEGIN` hoặc `SAVEPOINT` nào đang mở. Python `sqlite3` ở chế độ mặc định tự mở transaction ngầm trước `INSERT`/`UPDATE`/`DELETE`, nên bẫy này hay gặp trong script (Ví dụ 2a).
- **Bật lên không kiểm tra dữ liệu cũ.** Orphan row đã lọt vào khi còn OFF vẫn nằm đó. Tìm chúng bằng `PRAGMA foreign_key_check;` (hoặc `PRAGMA foreign_key_check(<bảng>);`). Mỗi vi phạm là một dòng gồm bốn cột: `table` (bảng con), `rowid` của dòng vi phạm, `parent` (bảng cha), `fkid` (chỉ số constraint, khớp với `PRAGMA foreign_key_list`).
- **`INSERT OR IGNORE` không cứu được.** SQLite ON CONFLICT: "the IGNORE conflict resolution algorithm works like ABORT for foreign key constraint errors". Muốn bỏ qua dòng không có cha mà không gây lỗi, hãy lọc bằng `WHERE EXISTS (...)` trước khi chèn.

![SQLite foreign key enforcement is per connection](../../../assets/sql-fundamentals-03-fk-pragma-flow.png)
<!-- alt: SQLite foreign key enforcement is per connection. A new SQLite connection starts with foreign_keys set to 0. If PRAGMA foreign_keys = ON runs outside a transaction, enforcement is on for that connection only. If it runs inside BEGIN or SAVEPOINT it is ignored without error, and if it is never issued the default simply applies; in both cases enforcement stays off. With enforcement on, a child row whose parent exists or whose foreign key is NULL is stored, and a child row whose parent is missing is rejected with FOREIGN KEY constraint failed. With enforcement off, orphan rows are stored silently and only PRAGMA foreign_key_check or an anti-join finds them later. -->

### 5. ON DELETE: chuyện gì xảy ra với bảng con khi xoá dòng cha

| Hành động | Khi xoá dòng cha đang có dòng con | Dùng khi |
|---|---|---|
| `NO ACTION` (mặc định ở cả SQLite và PostgreSQL) | Không làm gì đặc biệt; ràng buộc vẫn phải thoả, nên câu `DELETE` báo lỗi | Mặc định an toàn |
| `RESTRICT` | Cấm xoá ngay lập tức | Bảng sổ cái, dữ liệu kiểm toán |
| `CASCADE` | Xoá luôn các dòng con | Dữ liệu con "thuộc về" dòng cha, không có ý nghĩa khi cha mất (cài đặt cảnh báo của một tài khoản) |
| `SET NULL` | Đặt child key của các dòng con thành `NULL` | Quan hệ tuỳ chọn (chi nhánh đóng cửa, tài khoản chờ gán chi nhánh mới) |
| `SET DEFAULT` | Đặt child key về giá trị `DEFAULT` của cột | Hiếm dùng |

`NO ACTION` và `RESTRICT` chỉ khác nhau ở **thời điểm** kiểm tra. SQLite: `RESTRICT` được xử lý "as soon as the field is updated", còn `NO ACTION` được kiểm tra ở cuối câu lệnh (constraint immediate) hoặc cuối transaction (constraint deferred, Bài 07). PostgreSQL: "`RESTRICT` does not allow the check to be deferred until later in the transaction". Khi câu lệnh vi phạm một constraint immediate, SQLite huỷ toàn bộ hiệu ứng của câu lệnh đó, gồm cả những dòng con đã bị `CASCADE` xoá theo (Ví dụ 2b).

Hướng dẫn cho dữ liệu ngân hàng:

- Đừng bao giờ đặt `CASCADE` từ `accounts` sang `transactions`. Chỉ một lệnh `DELETE` nhầm là xoá luôn lịch sử tiền. Ngân hàng đóng tài khoản bằng `closed_on`, không xoá dòng.
- `SET NULL` cần child key cho phép `NULL`. Nếu cột là `NOT NULL`, câu `DELETE` dòng cha sẽ báo lỗi `NOT NULL constraint failed`.
- Có `ON UPDATE` với các hành động tương tự, nhưng surrogate key gần như không bao giờ bị sửa, nên ít dùng tới.
- PostgreSQL (từ bản 15) cho phép `ON DELETE SET NULL (column_list)` để chỉ đặt `NULL` một phần của foreign key composite. SQLite không có cú pháp này.

### 6. Normalization và ba loại anomaly

Microsoft Learn định nghĩa normalization là tổ chức dữ liệu thành các bảng và quan hệ "to protect the data and to make the database more flexible by eliminating redundancy and inconsistent dependency". Tài liệu cũng nêu đúng hệ quả của redundancy: "If data that exists in more than one place must be changed, the data must be changed in exactly the same way in all locations."

Bảng `accounts_wide` (một dòng là một tài khoản, kèm thông tin khách và chi nhánh):

| account_id | customer_id | customer_name | branch_code | branch_address | balance |
|---|---|---|---|---|---|
| 3001 | 201 | Nguyen Van An | HN01 | 12 Ly Thai To, Hoan Kiem | 15000000 |
| 3002 | 201 | Nguyen Van An | HN01 | 12 Ly Thai To, Hoan Kiem | 120000000 |
| 3003 | 202 | Tran Thi Binh | HN02 | 88 Xuan Thuy, Cau Giay | 4500000 |
| 3004 | 202 | Tran Thi Binh | HN02 | 88 Xuan Thuy, Cau Giay | 30000000 |

- **Update anomaly**: khách 202 sửa tên theo CCCD. Tên nằm trên hai dòng. Nếu ứng dụng chỉ sửa dòng của tài khoản đang mở trên màn hình, khách 202 có hai tên, và không ai biết tên nào đúng.
- **Insert anomaly**: chi nhánh mới DN01 chưa có tài khoản nào thì không có chỗ để lưu địa chỉ, trừ khi bịa ra một tài khoản giả.
- **Delete anomaly**: xoá tài khoản cuối cùng của một khách là mất luôn tên khách. Microsoft Learn có ví dụ cùng loại: không thể liệt kê các trường đại học không còn ứng viên nào.

Công cụ để lập luận là **functional dependency** `X -> Y`: biết X thì xác định được đúng một Y. Ở đây có `account_id -> customer_id`, `customer_id -> customer_name`, `account_id -> branch_code`, `branch_code -> branch_address`.

Ba normal form đầu tiên (phát biểu chuẩn, chặt hơn cách diễn đạt nhập môn của Microsoft Learn):

- **1NF**: mỗi ô chứa một giá trị nguyên tử, không có repeating group, và mỗi dòng có khoá. Vi phạm điển hình: cột `phones = '0901234567, 0912345678'`, hoặc các cột `phone1`, `phone2`, `phone3`. Microsoft Learn ví dụ bằng `Vendor Code 1`, `Vendor Code 2`: thêm nhà cung cấp thứ ba thì phải sửa bảng. Cách sửa là tách thành bảng `customer_phones` với một dòng cho mỗi số.
- **2NF**: đạt 1NF, và không cột không-khoá nào phụ thuộc vào **một phần** của một candidate key composite. Ví dụ: `account_holders(account_id, customer_id, holder_role, customer_name)` có PK `(account_id, customer_id)`, nhưng `customer_name` chỉ phụ thuộc vào `customer_id`. Phải chuyển `customer_name` về `customers`. Một bảng đạt 1NF mà mọi candidate key đều chỉ gồm một cột (ở `accounts_wide` này: `account_id`) thì tự động đạt 2NF, vì không có "một phần khoá" nào để phụ thuộc vào. Nếu bảng có PK một cột nhưng còn một candidate key composite khác, vẫn phải kiểm tra phụ thuộc vào một phần của khoá composite đó.
- **3NF**: đạt 2NF, và không cột không-khoá nào phụ thuộc vào một cột không-khoá khác (**transitive dependency**). Microsoft Learn: "Eliminate fields that don't depend on the key." `accounts_wide` vi phạm 3NF qua hai chuỗi: `account_id -> customer_id -> customer_name` và `account_id -> branch_code -> branch_address`.

Quy trình tách và chứng minh không mất dữ liệu:

1. Liệt kê functional dependency, từ đó suy ra bảng đích: `customers(customer_id, ...)`, `branches(branch_code, ...)`, `accounts(account_id, customer_id, branch_code, ...)`.
2. **Kiểm tra trước**: mỗi `customer_id` phải cho đúng một tổ hợp thuộc tính khác nhau. Nếu một khách có hai phiên bản, `INSERT ... SELECT DISTINCT` vào bảng có PK sẽ báo `UNIQUE constraint failed`. Nếu bảng đích không có PK, khách đó xuất hiện hai lần và mọi `JOIN` về sau bị nhân dòng (join fan-out, xem [SQL for Analytics, bài 03](../../sql-for-analytics/03-joins-cardinality/lesson.md)).
3. Bật `PRAGMA foreign_keys = ON` trước khi nạp, nạp bảng cha trước rồi mới tới bảng con.
4. `JOIN` lại và đối chiếu: số dòng bằng bảng gốc, giá trị giống hệt bảng gốc. Phép tách này lossless vì mỗi bảng cha được join đúng theo khoá của nó (quan hệ N:1).

![Splitting accounts_wide into three tables and joining back](../../../assets/sql-fundamentals-03-split-accounts-wide.png)
<!-- alt: Splitting accounts_wide into three tables. The wide table accounts_wide stores customer and branch attributes on every account row. A pre-check asks whether each customer_id and each branch_code yields exactly one distinct row; if not, the conflicting values are fixed first. Then SELECT DISTINCT loads customers_3nf with 5 rows and branches_3nf with 4 rows, and the account columns load accounts_3nf with 10 rows, which references both parents by foreign key in an N to 1 relationship. Joining the three tables back returns the same 10 account rows with the same values. -->

### 7. Khi nào dừng chuẩn hoá: denormalization trade-off

Microsoft Learn tự ghi một EXCEPTION: muốn loại bỏ mọi phụ thuộc giữa các cột thì phải tách riêng cả cities, ZIP codes, sales representatives, customer classes..., và "many small tables may degrade performance". Tài liệu đề xuất: "It may be more feasible to apply third normal form only to data that changes frequently."

Khi cân nhắc tách thêm một nhóm cột, hãy trả lời các câu sau:

- **Dữ liệu thay đổi thường xuyên đến đâu, và mỗi lần đổi phải sửa bao nhiêu bản sao?** Tên và email khách hàng thay đổi và bị lặp trên nhiều tài khoản, nên đáng tách. Một giá trị gần như không bao giờ đổi thì có lặp lại cũng ít khi gây update anomaly.
- **Thực thể đó có cần tồn tại độc lập không?** Nếu cần lưu nó khi chưa có dòng con nào (insert anomaly), hoặc cần quản lý nó như một danh mục riêng, thì nên tách.
- **Chi phí đọc là bao nhiêu?** Mỗi bảng tách thêm là thêm một `JOIN` trong mọi truy vấn đọc, và thêm một chỗ có thể viết sai cardinality.
- **Giá trị đó là snapshot lịch sử hay dữ liệu hiện hành?** Địa chỉ in trên một sao kê đã gửi, hay số dư cuối kỳ, là sự thật tại một thời điểm. Lưu chúng cùng dòng không phải redundancy. Nếu thay bằng tham chiếu tới bảng hiện hành, bạn sẽ "sửa" luôn cả lịch sử.
- **Bảng dùng để làm gì?** Hệ thống giao dịch (OLTP) thường chuẩn hoá tới 3NF. Bảng báo cáo hoặc warehouse thường cố ý denormalize, và được dựng lại từ nguồn đã chuẩn hoá.

**Áp dụng vào một đề xuất cụ thể.** Bảng `branches(branch_code PK, address, city, zip_code, branch_type)`, với `branch_type` là `'full_service'` hoặc `'transaction_office'`. Đề xuất: tách `city`, `zip_code` và `branch_type` thành ba bảng riêng. Đi qua năm câu hỏi:

- **Dependency thật sự là gì.** Giả sử mỗi `zip_code` thuộc đúng một `city`. Khi đó `branch_code -> zip_code -> city` là một transitive dependency thật, và về lý thuyết bảng vi phạm 3NF. `branch_type` thì phụ thuộc trực tiếp vào `branch_code` (mỗi chi nhánh có một loại), không có transitive dependency nào. Tách nó ra là tạo một lookup table, không phải sửa vi phạm 3NF.
- **Tần suất thay đổi và số bản sao.** Tên thành phố và mã bưu chính gần như không đổi, thường chỉ đổi khi có điều chỉnh địa giới hành chính, nhiều năm mới có một lần. Loại chi nhánh đổi khi một phòng giao dịch được nâng cấp, cũng hiếm. Mỗi giá trị chỉ lặp trên vài dòng chi nhánh (cả ngân hàng có vài chục đến vài trăm dòng), không lặp trên hàng triệu dòng giao dịch. Nếu một thành phố đổi tên, một câu `UPDATE branches SET city = ... WHERE zip_code = ...` sửa vài dòng là xong.
- **Tồn tại độc lập.** Hiện chưa có yêu cầu lưu một thành phố, một mã bưu chính hay một loại chi nhánh khi chưa có chi nhánh nào dùng nó.
- **Chi phí đọc.** Ba bảng mới (`zip_codes`, `cities`, `branch_types`), ba foreign key, và mọi truy vấn cần thành phố hoặc loại chi nhánh phải thêm tới ba `JOIN` (`branches -> zip_codes -> cities`, `branches -> branch_types`). Mỗi `JOIN` là thêm một chỗ có thể viết sai điều kiện hoặc cardinality.
- **Snapshot hay hiện hành, OLTP hay báo cáo.** Đây là dữ liệu hiện hành của một danh mục nhỏ. Lợi ích chính của 3NF là tránh update anomaly trên dữ liệu đổi thường xuyên, và ở đây lợi ích đó gần như bằng không.

Kết luận hợp lý: giữ các cột trong `branches`, và chặn giá trị sai bằng ràng buộc nhẹ hơn. Dùng `CHECK (branch_type IN ('full_service', 'transaction_office'))` (Bài 05), hoặc một lookup table nhỏ `branch_types(branch_type TEXT PRIMARY KEY)` mà `branches.branch_type` tham chiếu tới. Vì khoá là chính giá trị text, truy vấn đọc không cần `JOIN` để hiển thị loại chi nhánh. Việc tách chỉ trở nên có lý khi có lý do cụ thể. Ví dụ: `branch_type` thành một danh mục có thuộc tính riêng (giờ mở cửa chuẩn, hạn mức tiền mặt, danh sách dịch vụ được phép), hoặc `cities` phải tồn tại trước khi có chi nhánh (kế hoạch mở rộng, báo cáo theo vùng có cả thành phố chưa có chi nhánh).

Nếu chấp nhận giữ redundancy, Microsoft Learn khuyên ứng dụng phải lường trước các vấn đề có thể xảy ra. Trong SQL, việc đó nghĩa là có ràng buộc hoặc truy vấn kiểm tra định kỳ, giống Lab Bài 5.

## Ví dụ

### Ví dụ 1: INTEGER PRIMARY KEY và INT PRIMARY KEY

Dự đoán trước khi chạy: dòng `'HCM01'` nhận `branch_id` bằng bao nhiêu ở mỗi bảng?

```sql
DROP TABLE IF EXISTS b_alias;
DROP TABLE IF EXISTS b_int;
CREATE TABLE b_alias (branch_id INTEGER PRIMARY KEY, branch_code TEXT NOT NULL);
CREATE TABLE b_int   (branch_id INT     PRIMARY KEY, branch_code TEXT NOT NULL);

INSERT INTO b_alias VALUES (10, 'HN01'), (20, 'DN01');
INSERT INTO b_int   VALUES (10, 'HN01'), (20, 'DN01');
INSERT INTO b_alias (branch_code) VALUES ('HCM01');   -- không truyền branch_id
INSERT INTO b_int   (branch_code) VALUES ('HCM01');

SELECT 'b_alias' AS tbl, rowid AS row_id, branch_id, branch_code FROM b_alias
UNION ALL
SELECT 'b_int', rowid, branch_id, branch_code FROM b_int
ORDER BY tbl, row_id;
```

| tbl | row_id | branch_id | branch_code |
|---|---|---|---|
| b_alias | 10 | 10 | HN01 |
| b_alias | 20 | 20 | DN01 |
| b_alias | 21 | 21 | HCM01 |
| b_int | 1 | 10 | HN01 |
| b_int | 2 | 20 | DN01 |
| b_int | 3 | NULL | HCM01 |

Ở `b_alias`, `branch_id` chính là `rowid`, nên dòng mới nhận 21 (lớn hơn rowid lớn nhất một đơn vị). Ở `b_int`, rowid là một dãy riêng (1, 2, 3), còn `branch_id` chỉ là cột thường: không tự sinh số, và quirk của SQLite cho phép cột PK nhận `NULL`. Bằng chứng rằng `INT PRIMARY KEY` được cài bằng một unique index riêng:

```sql
SELECT name, tbl_name
FROM sqlite_master
WHERE type = 'index' AND tbl_name IN ('b_alias', 'b_int');
```

| name | tbl_name |
|---|---|
| sqlite_autoindex_b_int_1 | b_int |

### Ví dụ 2: foreign key OFF, ON và ON DELETE

**2a. Cùng một INSERT orphan, chạy hai lần (Python 3.12).** `isolation_level=None` đưa connection về autocommit, để `PRAGMA` không rơi vào một transaction ngầm.

```python
import sqlite3

con = sqlite3.connect(":memory:", isolation_level=None)  # autocommit
con.executescript("""
CREATE TABLE accounts (
  account_id INTEGER PRIMARY KEY,
  product    TEXT NOT NULL
);
CREATE TABLE transactions (
  txn_id     INTEGER PRIMARY KEY,
  account_id INTEGER REFERENCES accounts (account_id),
  amount     INTEGER NOT NULL
);
INSERT INTO accounts VALUES (1001, 'current');
""")

orphan = "INSERT INTO transactions VALUES (?, 999, 500000)"

print("foreign_keys:", con.execute("PRAGMA foreign_keys").fetchone()[0])
con.execute(orphan, (1,))
print("OFF -> inserted txn 1")

con.execute("PRAGMA foreign_keys = ON")
print("foreign_keys:", con.execute("PRAGMA foreign_keys").fetchone()[0])
for label, sql in [("INSERT", orphan),
                   ("INSERT OR IGNORE", orphan.replace("INSERT", "INSERT OR IGNORE"))]:
    try:
        con.execute(sql, (2,))
    except sqlite3.IntegrityError as e:
        print("ON ->", label, "->", e)

con.execute("INSERT INTO transactions VALUES (3, NULL, 500000)")
print("rows:", con.execute("SELECT txn_id, account_id FROM transactions ORDER BY txn_id").fetchall())
print("foreign_key_check:", con.execute("PRAGMA foreign_key_check").fetchall())
```

Output:

```text
foreign_keys: 0
OFF -> inserted txn 1
foreign_keys: 1
ON -> INSERT -> FOREIGN KEY constraint failed
ON -> INSERT OR IGNORE -> FOREIGN KEY constraint failed
rows: [(1, 999), (3, None)]
foreign_key_check: [('transactions', 1, 'accounts', 0)]
```

Đọc kết quả: khi OFF, orphan lọt vào mà không có lỗi. Khi ON, cả `INSERT` lẫn `INSERT OR IGNORE` đều bị chặn. Dòng `account_id = NULL` vẫn được chèn. Bật ON không xoá được orphan cũ, nên `foreign_key_check` vẫn báo txn 1 (`rowid` 1 chính là `txn_id`, vì đây là `INTEGER PRIMARY KEY`).

**Bẫy transaction ngầm của Python.** Ở chế độ mặc định, module tự mở `BEGIN` trước một `INSERT`:

```python
import sqlite3

con = sqlite3.connect(":memory:")  # Python 3.12 mặc định: legacy transaction control
con.execute("CREATE TABLE accounts (account_id INTEGER PRIMARY KEY)")
con.execute("INSERT INTO accounts VALUES (1001)")  # module mở BEGIN ngầm trước INSERT
print("in_transaction:", con.in_transaction)
con.execute("PRAGMA foreign_keys = ON")            # no-op: đang có transaction mở
print("foreign_keys:", con.execute("PRAGMA foreign_keys").fetchone()[0])
con.commit()
con.execute("PRAGMA foreign_keys = ON")            # lần này có hiệu lực
print("foreign_keys:", con.execute("PRAGMA foreign_keys").fetchone()[0])
```

Output:

```text
in_transaction: True
foreign_keys: 0
foreign_keys: 1
```

Cách sửa: chạy `PRAGMA foreign_keys = ON` ngay sau khi mở connection, trước mọi lệnh ghi, rồi kiểm tra lại bằng `PRAGMA foreign_keys;`.

**2b. CASCADE, SET NULL và NO ACTION.** Chạy trong một database trống (ví dụ gõ `sqlite3` không kèm tên file để mở `:memory:`):

```sql
PRAGMA foreign_keys = ON;

CREATE TABLE branches (
  branch_id   INTEGER PRIMARY KEY,
  branch_code TEXT NOT NULL UNIQUE
);
CREATE TABLE accounts (
  account_id INTEGER PRIMARY KEY,
  branch_id  INTEGER REFERENCES branches (branch_id) ON DELETE SET NULL
);
CREATE TABLE account_alerts (
  alert_id   INTEGER PRIMARY KEY,
  account_id INTEGER NOT NULL REFERENCES accounts (account_id) ON DELETE CASCADE
);
CREATE TABLE transactions (
  txn_id     INTEGER PRIMARY KEY,
  account_id INTEGER NOT NULL REFERENCES accounts (account_id)  -- mặc định NO ACTION
);

INSERT INTO branches VALUES (1, 'HN01'), (2, 'HCM02');
INSERT INTO accounts VALUES (1001, 1), (1002, 2), (1003, 2);
INSERT INTO account_alerts VALUES (1, 1001), (2, 1003), (3, 1003);
INSERT INTO transactions VALUES (1, 1001);

DELETE FROM branches WHERE branch_id = 2;      -- SET NULL: 1002 và 1003 mất chi nhánh
DELETE FROM accounts WHERE account_id = 1003;  -- CASCADE: alert 2 và 3 bị xoá theo

SELECT account_id, branch_id FROM accounts ORDER BY account_id;
SELECT alert_id, account_id FROM account_alerts ORDER BY alert_id;
```

| account_id | branch_id |
|---|---|
| 1001 | 1 |
| 1002 | NULL |

| alert_id | account_id |
|---|---|
| 1 | 1001 |

Bây giờ hãy dự đoán, chạy, rồi đọc lỗi: tài khoản 1001 có giao dịch 1, và `transactions` dùng `NO ACTION`.

```sql
DELETE FROM accounts WHERE account_id = 1001;
```

SQLite báo `FOREIGN KEY constraint failed` (CLI có thể thêm tiền tố như `Runtime error near line ...`). Kiểm tra lại:

```sql
SELECT (SELECT COUNT(*) FROM accounts)       AS accounts,
       (SELECT COUNT(*) FROM account_alerts) AS alerts;
```

| accounts | alerts |
|---|---|
| 2 | 1 |

Alert 1 vẫn còn. Lẽ ra `CASCADE` đã xoá nó, nhưng câu `DELETE` vi phạm `NO ACTION` ở bảng `transactions`, nên SQLite huỷ toàn bộ hiệu ứng của câu lệnh.

### Ví dụ 3: update anomaly, tách bảng và JOIN lại

```sql
DROP TABLE IF EXISTS accounts_n;
DROP TABLE IF EXISTS customers_n;
DROP TABLE IF EXISTS branches_n;
DROP TABLE IF EXISTS accounts_wide;

CREATE TABLE accounts_wide (
  account_id     INTEGER PRIMARY KEY,
  customer_id    INTEGER NOT NULL,
  customer_name  TEXT    NOT NULL,
  branch_code    TEXT    NOT NULL,
  branch_address TEXT    NOT NULL,
  balance        INTEGER NOT NULL
);
INSERT INTO accounts_wide VALUES
  (3001, 201, 'Nguyen Van An', 'HN01', '12 Ly Thai To, Hoan Kiem',  15000000),
  (3002, 201, 'Nguyen Van An', 'HN01', '12 Ly Thai To, Hoan Kiem', 120000000),
  (3003, 202, 'Tran Thi Binh', 'HN02', '88 Xuan Thuy, Cau Giay',     4500000),
  (3004, 202, 'Tran Thi Binh', 'HN02', '88 Xuan Thuy, Cau Giay',    30000000);

-- Update anomaly: ứng dụng chỉ sửa dòng của tài khoản đang mở trên màn hình
UPDATE accounts_wide SET customer_name = 'Tran Thi Bich' WHERE account_id = 3004;

SELECT account_id, customer_id, customer_name
FROM accounts_wide
WHERE customer_id = 202
ORDER BY account_id;
```

| account_id | customer_id | customer_name |
|---|---|---|
| 3003 | 202 | Tran Thi Binh |
| 3004 | 202 | Tran Thi Bich |

Sửa dữ liệu trên mọi dòng, rồi tách bảng:

```sql
UPDATE accounts_wide SET customer_name = 'Tran Thi Bich' WHERE customer_id = 202;

PRAGMA foreign_keys = ON;
CREATE TABLE customers_n (customer_id INTEGER PRIMARY KEY, full_name TEXT NOT NULL);
CREATE TABLE branches_n  (branch_code TEXT PRIMARY KEY, address TEXT NOT NULL);
CREATE TABLE accounts_n (
  account_id  INTEGER PRIMARY KEY,
  customer_id INTEGER NOT NULL REFERENCES customers_n (customer_id),
  branch_code TEXT    NOT NULL REFERENCES branches_n (branch_code),
  balance     INTEGER NOT NULL
);
INSERT INTO customers_n SELECT DISTINCT customer_id, customer_name FROM accounts_wide;
INSERT INTO branches_n  SELECT DISTINCT branch_code, branch_address FROM accounts_wide;
INSERT INTO accounts_n  SELECT account_id, customer_id, branch_code, balance FROM accounts_wide;

-- Insert anomaly được giải quyết: chi nhánh chưa có tài khoản vẫn lưu được
INSERT INTO branches_n VALUES ('DN01', '45 Bach Dang, Hai Chau');

SELECT (SELECT COUNT(*) FROM customers_n) AS customers,
       (SELECT COUNT(*) FROM branches_n)  AS branches,
       (SELECT COUNT(*) FROM accounts_n)  AS accounts;
```

| customers | branches | accounts |
|---|---|---|
| 2 | 3 | 4 |

JOIN lại để chứng minh tách không mất dữ liệu:

```sql
SELECT a.account_id, c.full_name, b.address AS branch_address, a.balance
FROM accounts_n AS a
JOIN customers_n AS c ON c.customer_id = a.customer_id
JOIN branches_n  AS b ON b.branch_code = a.branch_code
ORDER BY a.account_id;
```

| account_id | full_name | branch_address | balance |
|---|---|---|---|
| 3001 | Nguyen Van An | 12 Ly Thai To, Hoan Kiem | 15000000 |
| 3002 | Nguyen Van An | 12 Ly Thai To, Hoan Kiem | 120000000 |
| 3003 | Tran Thi Bich | 88 Xuan Thuy, Cau Giay | 4500000 |
| 3004 | Tran Thi Bich | 88 Xuan Thuy, Cau Giay | 30000000 |

Vẫn là 4 dòng, giá trị giống bảng gốc. Chi nhánh DN01 không xuất hiện vì chưa có tài khoản nào: đây là `INNER JOIN`, đúng như mong đợi. Từ giờ đổi tên khách chỉ là `UPDATE` đúng một dòng trong `customers_n`.

## Lỗi thường gặp

- **Tin rằng khai báo `REFERENCES` là đủ.** Trên SQLite, khi chưa bật `PRAGMA foreign_keys = ON` trên chính connection đó, foreign key chỉ là trang trí. Mỗi database mới của web lab cũng bắt đầu ở OFF.
- **Bật `PRAGMA` bên trong transaction.** Lệnh nằm sau `BEGIN`, sau `SAVEPOINT`, hoặc trong transaction ngầm của Python thì là no-op, và không có lỗi nào báo. Hãy bật ngay sau khi mở connection, rồi đọc lại `PRAGMA foreign_keys;`.
- **Bật ON rồi tưởng dữ liệu cũ đã sạch.** Chạy `PRAGMA foreign_key_check;` sau mọi lần nạp dữ liệu khi foreign key còn OFF.
- **Dùng `INSERT OR IGNORE` để lọc orphan.** Với lỗi foreign key, IGNORE hoạt động như ABORT. Hãy lọc bằng `WHERE EXISTS (SELECT 1 FROM parent ...)`.
- **Quên `NULL`, theo cả hai chiều.** Foreign key cho `NULL` đi qua, nên quan hệ bắt buộc cần thêm `NOT NULL`. Ngược lại, truy vấn tìm orphan bằng anti-join mà không loại child key `NULL` sẽ báo nhầm những dòng hợp lệ.
- **`CASCADE` trên bảng sổ cái**, và **`SET NULL` trên cột `NOT NULL`**. Cái đầu xoá mất lịch sử tiền. Cái sau làm `DELETE` dòng cha báo `NOT NULL constraint failed`.
- **Tưởng `INT PRIMARY KEY` hay `BIGINT PRIMARY KEY` là id tự tăng.** Chỉ `INTEGER PRIMARY KEY` mới là alias của rowid.
- **Tách bảng bằng `SELECT DISTINCT` mà không kiểm tra trước.** Một khách có hai phiên bản tên hoặc email (kể cả một dòng `NULL` và một dòng có giá trị) sẽ làm `INSERT` báo `UNIQUE constraint failed`. Nếu bảng đích không có PK, lỗi không hiện ra mà chuyển thành nhân dòng khi `JOIN`.

## Tự kiểm tra

Dự đoán trước, rồi chạy trên SQLite để đối chiếu:

1. `CREATE TABLE t (id BIGINT PRIMARY KEY, v TEXT); INSERT INTO t (v) VALUES ('a'); SELECT id, rowid AS r FROM t;` cho ra gì?
2. Trên connection mới: `PRAGMA foreign_keys = ON; BEGIN; PRAGMA foreign_keys = OFF;` rồi `INSERT` một dòng con trỏ tới cha không tồn tại. Có lỗi không?
3. Ở Ví dụ 2b, nếu `accounts.branch_id` được khai báo `NOT NULL REFERENCES branches (branch_id) ON DELETE SET NULL`, câu `DELETE FROM branches WHERE branch_id = 2;` sẽ ra sao?
4. `accounts_wide` có hai dòng của khách 205: `('Vo Thi Em', NULL)` và `('Vo Thi Em', 'em.vo@example.com')` ở hai cột `(customer_name, customer_email)`. `SELECT DISTINCT customer_id, customer_name, customer_email` trả về mấy dòng cho khách 205? Còn `COUNT(DISTINCT customer_email)` thì bằng bao nhiêu?

Đáp án (đọc sau khi đã tự chạy): (1) `id` là `NULL`, `r` là 1, vì `BIGINT` không phải alias của rowid. (2) Có lỗi `FOREIGN KEY constraint failed`: lệnh OFF trong transaction là no-op, nên enforcement vẫn ON. (3) Câu `DELETE` báo `NOT NULL constraint failed` và bị huỷ. (4) 2 dòng; `COUNT(DISTINCT customer_email)` bằng 1, vì `COUNT` bỏ qua `NULL`.

## Lab

- Đề bài: [lab/exercise.sql](lab/exercise.sql). File này là script setup: 7 bảng của một ngân hàng giả lập, gồm `branches`, `customers`, `accounts`, `account_alerts`, `transactions`, `txn_staging` và bảng rộng `accounts_wide`. Có 6 bài: candidate key, tìm orphan khi foreign key OFF, debug `PRAGMA` nằm trong transaction, `ON DELETE CASCADE` / `SET NULL`, debug update anomaly, tách `accounts_wide` về 3NF rồi `JOIN` lại.
- Lời giải và kết quả mong đợi: [lab/solution.sql](lab/solution.sql).
- Mỗi bài có thể là một script nhiều câu lệnh, nhưng câu cuối luôn là `SELECT`. Bài nào cần enforcement thì bắt đầu bằng `PRAGMA foreign_keys = ON`.
- Quiz:

```bash
python scripts/quiz.py 40-courses/sql-fundamentals/03-keys-normalization/quiz.yml
```

## Tóm tắt

- PK là danh tính của một dòng ở đúng grain: unique, not null, tối đa một PK cho mỗi bảng. Nên dùng surrogate key làm PK và giữ natural key bằng `UNIQUE`. Trong SQLite, chỉ `INTEGER PRIMARY KEY` mới là alias của rowid.
- Foreign key giữ referential integrity. Parent key phải là PK hoặc `UNIQUE`. Child key `NULL` không cần dòng cha, nên quan hệ bắt buộc cần thêm `NOT NULL`.
- SQLite: `PRAGMA foreign_keys` tắt mặc định, áp dụng theo từng connection, và là no-op khi đặt trong transaction. Bật lên không kiểm tra dữ liệu cũ, nên cần `PRAGMA foreign_key_check`. `INSERT OR IGNORE` không bỏ qua lỗi foreign key.
- `ON DELETE`: `NO ACTION` là mặc định, `RESTRICT` chặn ngay lập tức, `CASCADE` dành cho dữ liệu con phụ thuộc, `SET NULL` dành cho quan hệ tuỳ chọn. Không bao giờ dùng `CASCADE` vào bảng sổ cái.
- Redundancy sinh ra update, insert và delete anomaly. 1NF loại repeating group, 2NF loại phụ thuộc vào một phần của candidate key composite, 3NF loại transitive dependency. Kiểm tra trước, tách bảng, rồi `JOIN` lại để đối chiếu.
- Dừng chuẩn hoá khi dữ liệu hiếm khi đổi, không cần tồn tại độc lập, hoặc là snapshot lịch sử, và cái giá là thêm bảng, thêm `JOIN`. `CHECK` hoặc một lookup table nhỏ thường là lựa chọn nhẹ hơn.

## Tự đúc kết vào hub note

Mở [hub note SQL fundamentals](../../../10-knowledge/data-engineering/sql-fundamentals.md), mục "3. Primary key, foreign key và normalization". Viết câu trả lời **bằng lời của bạn** cho ba câu hỏi, rồi mới tick checkbox:

- Dự đoán và giải thích hai lần chạy `INSERT` orphan với `PRAGMA foreign_keys` OFF và ON. Ghi cả bẫy transaction và bẫy `INSERT OR IGNORE` mà bạn tự kiểm chứng ở Lab Bài 2 và Bài 3.
- Chỉ ra dữ liệu hỏng ở đâu khi khách đổi tên trong `accounts_wide`, dựa trên thứ bạn tìm được ở Lab Bài 5.
- (L5) Lập luận phản biện đề xuất tách `city`, `zip_code`, `branch_type` thành bảng riêng, dựa trên tần suất thay đổi và chi phí `JOIN`.

Đồng thời tự định nghĩa `primary key`, `foreign key` và `normalization` trong mục "Thuật ngữ cần nắm".
