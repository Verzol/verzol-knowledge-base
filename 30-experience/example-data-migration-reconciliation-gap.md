---
title: "Ví dụ mẫu: migration dữ liệu chỉ kiểm tra bằng row count"
type: experience
domain: banking
tags: [data-migration, reconciliation, uat, example]
status: seed
confidence: medium
lang: vi
created: 2026-11-23
updated: 2026-11-23
sources: []
related:
  - ../10-knowledge/banking/double-entry-bookkeeping.md
  - ../60-glossary/core-banking.md
---

> Nhắc: ẩn danh tên khách hàng, tên dự án, dữ liệu nội bộ và cấu hình hệ thống trước khi ghi. Không chép log, số tài khoản, IP, connection string hay tài liệu nội bộ thật.

> Ví dụ mẫu: tình huống giả định để minh hoạ cấu trúc một experience log, không phải trải nghiệm thật. Thay bằng trải nghiệm của bạn.

## Bối cảnh

Dự án giả định: chuyển dữ liệu tài khoản tiền gửi từ hệ thống cũ sang một core banking mới. Vai trò: Project Manager phía ngân hàng. Ràng buộc: cửa sổ cutover cuối tuần, nhiều sản phẩm tiền gửi với mapping khác nhau.

## Chuyện gì xảy ra

- Các lần chạy thử migration chỉ đối chiếu số dòng giữa nguồn và đích. Số dòng luôn khớp.
- Đến UAT, người dùng nghiệp vụ phát hiện tổng số dư của một nhóm sản phẩm bị lệch.
- Nguyên nhân trực tiếp: một mapping rule làm tròn số dư sai với một loại tiền tệ có phần thập phân.
- Phải sửa mapping, chạy lại migration và lùi lịch go-live.

## Root cause

- Tiêu chí nghiệm thu migration chỉ có row count, không có đối chiếu theo giá trị (control totals).
- Mapping rule không có test case cho trường hợp biên (đơn vị tiền tệ có phần thập phân, số dư bằng 0, số dư âm).
- Reconciliation được coi là việc của UAT, thay vì là một phần của mỗi lần chạy thử.

## Lần sau làm khác thế nào

- Định nghĩa bộ reconciliation ngay từ đầu dự án: row count, tổng số dư theo sản phẩm và theo loại tiền tệ, hash total theo mã tài khoản.
- Đưa reconciliation vào exit criteria của mỗi lần chạy thử (dry-run), chạy tự động và lưu kết quả.
- Có một bộ test case biên cho từng mapping rule, do BA và người dùng nghiệp vụ cùng duyệt.

## Áp dụng được ở đâu khác

- Mọi pipeline ETL hoặc ELT nạp dữ liệu tài chính.
- Báo cáo gửi cơ quan quản lý: đối chiếu số liệu báo cáo với General Ledger.
- Đối soát giữa hai hệ thống bất kỳ (core banking với payment hub, core banking với data warehouse).
