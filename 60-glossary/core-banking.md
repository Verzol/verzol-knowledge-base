---
title: "Core Banking"
type: glossary
domain: banking
tags: [core-banking, system, example]
status: seed
confidence: high
lang: vi
created: 2026-11-23
updated: 2026-11-23
sources:
  - "Tài liệu giới thiệu sản phẩm công khai của các nhà cung cấp core banking (Temenos, Oracle, Infosys)"
related:
  - ../10-knowledge/banking/double-entry-bookkeeping.md
---

> Ví dụ mẫu: thuật ngữ khởi tạo để minh hoạ cấu trúc. Sửa hoặc xoá tuỳ ý.

## Định nghĩa

Core banking là hệ thống lõi của ngân hàng, xử lý giao dịch và lưu sổ sách cho các sản phẩm cơ bản: thông tin khách hàng (CIF), tài khoản tiền gửi, khoản vay, tính lãi và phí, hạch toán vào sổ cái, và xử lý cuối ngày (end-of-day batch). Hệ thống chạy tập trung, phục vụ mọi chi nhánh và kênh giao dịch.

## Ví dụ

- Sản phẩm thương mại phổ biến: Temenos Transact (trước đây là T24), Oracle FLEXCUBE, Infosys Finacle.
- Một giao dịch chuyển tiền trên mobile banking: ứng dụng gọi API, middleware chuyển yêu cầu, core banking kiểm tra số dư, ghi nợ và ghi có tài khoản, rồi sinh bút toán.

## Dễ nhầm với

- Digital banking, internet banking, mobile banking: là các **kênh** phía trước, gọi vào core banking chứ không giữ sổ sách chính.
- Các hệ thống vệ tinh như payment hub, card management, loan origination: xử lý nghiệp vụ chuyên biệt rồi đẩy kết quả hạch toán về core.
- General Ledger: sổ cái kế toán tổng hợp. Core banking thường có hoặc đẩy dữ liệu sang GL, nhưng GL không đồng nghĩa với core banking.
