---
title: "Capstone: Phân tích dữ liệu ngân hàng bán lẻ"
type: lesson
domain: data-engineering
tags: [sql, analytics, capstone, banking, data-quality, reconciliation, cohort-analysis, credit-risk, window-functions, cte]
status: growing
confidence: high
lang: vi
created: 2026-11-25
updated: 2026-11-25
sources:
  - "PostgreSQL Documentation - WITH Queries (Common Table Expressions): https://www.postgresql.org/docs/current/queries-with.html"
  - "PostgreSQL Documentation - Window Functions: https://www.postgresql.org/docs/current/tutorial-window.html"
  - "SQLite Documentation - Window Functions: https://www.sqlite.org/windowfunctions.html"
  - "SQLite Documentation - Date And Time Functions: https://www.sqlite.org/lang_datefunc.html"
  - "Mode SQL Tutorial: https://mode.com/sql-tutorial"
related:
  - ../../../10-knowledge/data-engineering/sql-for-analytics.md
  - ../../../10-knowledge/data-engineering/idempotent-data-pipeline.md
  - ../../../60-glossary/core-banking.md
---

## Mục tiêu bài học

Đây là bài tập lớn cuối khóa. Bạn đóng vai một analyst mới vào nhóm dữ liệu của một ngân hàng bán lẻ và đi trọn một dự án phân tích, từ dữ liệu thô có lỗi đến bảng báo cáo cho ban điều hành. Sau bài này, bạn có thể:

1. Kiểm tra dữ liệu thô trước khi tính bất cứ chỉ số nào: đếm dòng, tìm bản ghi nạp trùng, hồ sơ trùng, giá trị phân loại ghi không thống nhất.
2. Dựng một lớp dữ liệu sạch có `grain` rõ ràng (mỗi dòng là một giao dịch thật) và chứng minh nó bằng câu query kiểm tra bất biến.
3. Đối soát hai nguồn số liệu (sổ giao dịch và core banking) theo cả hai chiều, phân loại từng chênh lệch.
4. Tính KPI huy động, tỷ trọng kênh, xếp hạng khách hàng, cohort giữ chân và tăng trưởng theo tháng mà không dính bẫy `NULL`, chia số nguyên, biên thời gian hay `fan-out`.
5. Tính số ngày quá hạn (`DPD`) và tỷ lệ dư nợ có rủi ro (`PAR30`) của danh mục cho vay, và gom mọi chỉ số vào một bảng tổng hợp mỗi chi nhánh một dòng.

Bài này dùng lại toàn bộ kỹ năng của Bài 01 đến Bài 06. Nên làm sau khi đã xong các bài đó.

## Lý thuyết

### Bối cảnh dự án

Ngân hàng có 6 chi nhánh, khoảng 480 khách hàng, gần 900 tài khoản tiền gửi, gần 10 nghìn bản ghi giao dịch và 135 khoản vay. Mọi số liệu tính đến hết ngày chốt `2026-09-30`. Dữ liệu được sinh bằng SQL theo quy tắc cố định ngay trong `exercise.sql`, nên ai chạy cũng ra cùng một bộ dữ liệu, và hoàn toàn giả lập.

Dữ liệu thô có lỗi được cài sẵn như ngoài đời:

- Job nạp dữ liệu chạy lại, một số giao dịch có hai bản ghi cùng `txn_ref`; vài bản nạp lại mang số tiền đã được sửa.
- Một số khách hàng bị mở hồ sơ hai lần (cùng `cif_hash`).
- Cột `segment` bị ghi lộn xộn: `'Mass '`, `'AFFLUENT'`, `' sme'`, `NULL`.
- Bảng số dư của core banking lệch với sổ giao dịch ở vài tài khoản, thiếu vài tài khoản và có một tài khoản không tồn tại.

### Mô hình dữ liệu

| Bảng | Một dòng là | Khóa | Nối với |
|---|---|---|---|
| `branches` | một chi nhánh | `branch_id` | `customers.home_branch_id` |
| `customers` | một hồ sơ khách hàng (một người có thể có hai hồ sơ) | `customer_id` | `accounts`, `loans` |
| `accounts` | một tài khoản tiền gửi | `account_id` | `transactions`, `core_balances` |
| `transactions` | một **lần nạp** bản ghi giao dịch, không phải một giao dịch | `txn_id` (giao dịch thật: `txn_ref`) | `accounts` |
| `core_balances` | số dư một tài khoản tại ngày chốt theo core banking | `account_id` | `accounts` (có thể lệch) |
| `loans` | một khoản vay đã giải ngân | `loan_id` | `customers`, `loan_installments` |
| `loan_installments` | một kỳ trả nợ gốc đã đến hạn | `(loan_id, installment_no)` | `loans` |

Hai quan hệ `1:N` cần để ý vì chúng gây `fan-out` khi `JOIN` rồi `SUM`: một khoản vay có nhiều kỳ trả nợ, một tài khoản có nhiều giao dịch.

### Quy ước nghiệp vụ dùng trong cả bài

Các định nghĩa dưới đây là quy ước của bài lab, được nhắc lại trong đề từng bài:

- **Giao dịch sạch:** với mỗi `txn_ref` chỉ giữ bản ghi có `ingested_at` lớn nhất, **sau đó** mới giữ bản có `status = 'posted'`. Làm ngược thứ tự thì một giao dịch đã bị huỷ ở bản nạp sau cùng sẽ quay về bản `'posted'` cũ.
- **Tiền vào / tiền ra:** `deposit`, `transfer_in`, `interest` là tiền vào; `withdrawal`, `transfer_out`, `fee` là tiền ra. Số dư sổ giao dịch = tổng tiền vào trừ tổng tiền ra.
- **Giao dịch chủ động:** mọi loại trừ `fee` và `interest` (hai loại do hệ thống tự sinh). Khách "hoạt động" trong một kỳ khi có ít nhất một giao dịch chủ động trong kỳ đó.
- **Khách hàng thực:** mỗi `cif_hash` giữ hồ sơ có `customer_id` nhỏ nhất.
- **Tiền tệ:** chỉ cộng tiền của tài khoản `VND` với nhau; đề bài nói rõ khi nào được tính mọi loại tiền (ví dụ khi chỉ đếm số giao dịch).
- **DPD (days past due):** số ngày từ kỳ chưa trả cũ nhất đã đến hạn đến ngày chốt. Khoản không có kỳ nào quá hạn có `DPD = 0`.
- **Dư nợ gốc:** `principal` trừ tổng `paid_amount` (lab chỉ mô phỏng tiền gốc, bỏ qua lãi).
- **PAR30 (portfolio at risk):** tổng dư nợ gốc của các khoản có `DPD > 30` chia cho tổng dư nợ gốc. Đây là cách tính chỉ số dư nợ có rủi ro thường dùng trong phân tích tín dụng; bài lab không áp dụng quy định phân loại nợ của một cơ quan quản lý cụ thể.

### Lộ trình 16 bài

| Phần | Bài | Nội dung | Dùng kỹ năng của |
|---|---|---|---|
| A. Kiểm tra dữ liệu thô | 1 đến 4 | Đếm dòng, giao dịch nạp trùng, hồ sơ trùng, chuẩn hoá `segment` | Bài 01, 02, 04 |
| B. Lớp dữ liệu sạch và đối soát | 5, 6 | Khử trùng và kiểm tra grain, đối soát hai chiều với core banking | Bài 03, 04, 05 |
| C. KPI huy động | 7 đến 9 | KPI theo chi nhánh, pivot tỷ trọng kênh, top 3 khách mỗi chi nhánh | Bài 02, 05 |
| D. Hành vi và giữ chân | 10 đến 12 | Cohort theo quý, tăng trưởng với `LAG`, khách giá trị cao ngủ đông | Bài 04, 05, 06 |
| E. Rủi ro tín dụng | 13, 14 | `DPD` từng khoản vay, `PAR30` theo sản phẩm | Bài 02, 03, 04 |
| F. Bất thường và tổng hợp | 15, 16 | Rút tiền bất thường bằng window frame, bảng tổng hợp cho ban điều hành | Bài 03, 04, 05 |

### Làm việc như một dự án thật

Trong công việc, không ai đưa sẵn đáp án để so. Thói quen cần tập ở bài này là **tự kiểm tra con số trước khi tin**:

1. **Kiểm tra grain:** sau khi khử trùng, số dòng phải bằng số khóa khác nhau. Nếu `COUNT(*)` khác `COUNT(DISTINCT txn_ref)`, lớp sạch vẫn còn trùng.
2. **Tổng đối soát:** cùng một con số tính bằng hai đường phải khớp. Ví dụ tổng dư nợ của 6 chi nhánh (Bài 16) phải bằng tổng dư nợ của 3 sản phẩm (Bài 14), tổng khách hàng ở Bài 16 phải bằng số `cif_hash` khác nhau.
3. **Đếm trước và sau mỗi `JOIN`:** nếu số dòng tăng sau một `JOIN` mà bạn không chờ đợi, có `fan-out`.
4. **Viết từng bước bằng `CTE`:** mỗi `CTE` có một grain rõ ràng, chạy thử riêng từng `CTE` trước khi ghép.

## Ví dụ

Các câu dưới đây không giải sẵn bài nào; chúng là các câu kiểm tra bất biến bạn nên chạy trong lúc làm.

**Kiểm tra grain của lớp giao dịch sạch.** Hai cột phải bằng nhau:

```sql
WITH clean AS (
  SELECT * FROM (
    SELECT t.*, ROW_NUMBER() OVER (PARTITION BY t.txn_ref ORDER BY t.ingested_at DESC) AS rn
    FROM transactions t
  ) AS d
  WHERE rn = 1 AND status = 'posted'
)
SELECT COUNT(*) AS clean_rows, COUNT(DISTINCT txn_ref) AS distinct_refs
FROM clean;
```

| clean_rows | distinct_refs |
|---|---|
| 9749 | 9749 |

**Thấy `fan-out` bằng mắt.** Tổng gốc giải ngân thật của 135 khoản vay là 59,850,000,000 VND:

```sql
SELECT COUNT(*) AS loans, SUM(principal) AS total_principal FROM loans;
```

| loans | total_principal |
|---|---|
| 135 | 59850000000 |

Nhưng nếu `JOIN` với lịch trả nợ trước rồi mới cộng, `principal` của mỗi khoản bị cộng một lần cho mỗi kỳ trả nợ:

```sql
SELECT COUNT(*) AS joined_rows, SUM(l.principal) AS inflated_principal
FROM loans l
JOIN loan_installments i ON i.loan_id = l.loan_id;
```

| joined_rows | inflated_principal |
|---|---|
| 1621 | 719210000000 |

Con số bị thổi lên khoảng 12 lần. Cách đúng là tổng hợp `loan_installments` theo `loan_id` trong một `CTE` trước, rồi mới nối về `loans`.

**Đếm người, không đếm hồ sơ:**

```sql
SELECT COUNT(*) AS profiles, COUNT(DISTINCT cif_hash) AS real_customers FROM customers;
```

| profiles | real_customers |
|---|---|
| 486 | 480 |

## Lab

- Đề bài (sinh dữ liệu và 16 bài theo 6 phần): [lab/exercise.sql](lab/exercise.sql)
- Lời giải kèm kết quả mong đợi và giải thích bẫy của từng bài: [lab/solution.sql](lab/solution.sql)

Trên web, mở tab "Dữ liệu" để xem bối cảnh, ý nghĩa từng cột và dữ liệu mẫu của 7 bảng. Mỗi bài hiện sẵn số dòng và các cột của kết quả đúng. Chạy trên máy: `sqlite3 capstone.db < exercise.sql` (cần SQLite 3.25 trở lên vì phần sinh dữ liệu dùng window function).

Tự chấm theo các tiêu chí sau trước khi mở lời giải:

- Mỗi `CTE` có một grain bạn nói ra được bằng một câu.
- Có ít nhất một câu kiểm tra bất biến cho mỗi phần (đếm dòng, tổng đối soát).
- Không có `BETWEEN` trên cột `TIMESTAMP`, không chia số nguyên, không `NOT IN` trên cột có thể `NULL`.
- Bài 16 khớp với Bài 14 về tổng dư nợ.

Sau khi xong lab, làm quiz:

```bash
python scripts/quiz.py 40-courses/sql-for-analytics/07-capstone-retail-banking/quiz.yml --shuffle
```

## Tóm tắt

- Bắt đầu mọi dự án bằng kiểm tra dữ liệu thô: grain thật của bảng, bản ghi trùng, giá trị phân loại bẩn.
- Khử trùng theo đúng thứ tự: chọn bản mới nhất của mỗi khóa trước, lọc trạng thái sau.
- Đối soát luôn làm hai chiều và so số thập phân bằng ngưỡng sai số.
- Mọi chỉ số có grain khác nhau được tính trong `CTE` riêng rồi mới `JOIN` về một grain chung, để tránh `fan-out`.
- Lọc trên kết quả window function (`ROW_NUMBER`, `LAG`, trung bình trượt) luôn đặt ở tầng ngoài `CTE`, và lọc thời gian sau khi đã tính `LAG`.
- Tin một con số khi nó khớp với một con số khác tính bằng đường khác.

## Tự đúc kết vào hub note

Sau khi làm xong lab, mở hub note [SQL for analytics](../../../10-knowledge/data-engineering/sql-for-analytics.md) và tự trả lời bằng lời của bạn 3 câu hỏi của mục `### 6. Hands-on Analytics Lab: Deduplication, Cohorts và Query Debugging`, dùng ví dụ từ chính dự án này (khử trùng giao dịch, cohort giữ chân, các câu kiểm tra bất biến). Viết thêm vào mục `## Khi nào dùng, khi nào không` một lần bạn nên tách logic ra `CTE` riêng và một lần không cần.
