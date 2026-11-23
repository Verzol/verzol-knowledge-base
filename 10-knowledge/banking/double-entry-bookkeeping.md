---
title: "Ghi sổ kép (double-entry bookkeeping) trong ngân hàng"
type: knowledge
domain: banking
tags: [accounting, ledger, general-ledger, example]
status: seed
confidence: high
lang: vi
created: 2026-11-23
updated: 2026-11-23
sources:
  - "Nguyên lý kế toán cơ bản: phương trình kế toán và quy tắc Debit/Credit"
  - "Luca Pacioli, Summa de arithmetica (1494): tài liệu in sớm nhất mô tả ghi sổ kép"
related:
  - ../../60-glossary/core-banking.md
---

> Ví dụ mẫu: ghi chú khởi tạo để minh hoạ cấu trúc một knowledge note. Sửa hoặc xoá tuỳ ý.

## Tóm tắt 1 câu

Mỗi giao dịch được ghi thành ít nhất hai bút toán có tổng Debit bằng tổng Credit, nên sổ cái luôn cân và mọi dòng tiền đều truy vết được.

## Lý thuyết

Phương trình kế toán: **Assets = Liabilities + Equity**.

Mỗi tài khoản kế toán thuộc một trong năm nhóm. Bên làm tăng số dư của từng nhóm:

| Nhóm | Ví dụ trong ngân hàng | Tăng khi ghi |
|---|---|---|
| Asset | Tiền mặt tại quỹ, khoản cho vay khách hàng | Debit |
| Expense | Chi phí lãi tiền gửi, lương nhân viên | Debit |
| Liability | Tiền gửi của khách hàng | Credit |
| Equity | Vốn điều lệ, lợi nhuận giữ lại | Credit |
| Income | Thu lãi cho vay, thu phí dịch vụ | Credit |

Điểm hay gây nhầm: với ngân hàng, **tiền gửi của khách hàng là Liability** (ngân hàng đang nợ khách). Vì vậy khi khách nộp tiền, tài khoản tiền gửi của khách được ghi **Credit**, dù trên sao kê khách thấy số dư "tăng".

## Ví dụ

Khách hàng A nộp 1.000.000 VND tiền mặt vào tài khoản thanh toán:

| Tài khoản | Nhóm | Debit | Credit |
|---|---|---|---|
| Tiền mặt tại quỹ | Asset | 1.000.000 | |
| Tiền gửi khách hàng A | Liability | | 1.000.000 |

A chuyển 300.000 VND cho khách hàng B cùng ngân hàng:

| Tài khoản | Nhóm | Debit | Credit |
|---|---|---|---|
| Tiền gửi khách hàng A | Liability | 300.000 | |
| Tiền gửi khách hàng B | Liability | | 300.000 |

Kiểm tra sổ cân bằng SQL (bảng `ledger_entries` giả định, mỗi bút toán một dòng):

```sql
SELECT journal_id
FROM ledger_entries
GROUP BY journal_id
HAVING SUM(debit_amount) <> SUM(credit_amount);  -- kết quả phải rỗng
```

## Khi nào dùng, khi nào không

- Dùng khi: thiết kế data model cho ledger, làm reconciliation giữa hệ thống nghiệp vụ và General Ledger, đọc báo cáo tài chính hoặc báo cáo cho cơ quan quản lý.
- Không đủ khi: chỉ có sao kê của khách hàng. Sao kê nhìn từ phía khách, không phải bút toán của ngân hàng; đừng tự suy ra hạch toán từ đó mà phải lấy đúng mã tài khoản (chart of accounts) của ngân hàng.

## Liên quan

- [Core Banking](../../60-glossary/core-banking.md)
