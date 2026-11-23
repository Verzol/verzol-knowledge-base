---
title: "RACI matrix"
type: knowledge
domain: project-management
tags: [raci, stakeholder, responsibility, example]
status: seed
confidence: high
lang: vi
created: 2026-11-23
updated: 2026-11-23
sources:
  - "PMI, A Guide to the Project Management Body of Knowledge (PMBOK Guide), mục Responsibility Assignment Matrix"
related: []
---

> Ví dụ mẫu: ghi chú khởi tạo để minh hoạ cấu trúc một knowledge note. Sửa hoặc xoá tuỳ ý.

## Tóm tắt 1 câu

RACI matrix là bảng gán vai trò cho từng việc hoặc deliverable, giúp mọi bên biết ai làm, ai chịu trách nhiệm cuối, ai cần được hỏi và ai chỉ cần được báo.

## Lý thuyết

| Chữ | Vai trò | Ý nghĩa |
|---|---|---|
| R | Responsible | Người trực tiếp làm việc |
| A | Accountable | Người chịu trách nhiệm cuối cùng và phê duyệt kết quả |
| C | Consulted | Người được hỏi ý kiến trước khi làm (trao đổi hai chiều) |
| I | Informed | Người được thông báo kết quả (một chiều) |

Quy tắc kiểm tra một bảng RACI:

- Mỗi việc có **đúng một A**. Hai A nghĩa là không ai thật sự chịu trách nhiệm.
- Mỗi việc có **ít nhất một R**. A có thể kiêm R.
- Quá nhiều C làm chậm quyết định; cân nhắc chuyển bớt thành I.
- Một người có quá nhiều R hoặc A cùng lúc là dấu hiệu quá tải.

## Ví dụ

Dự án migration dữ liệu giả định:

| Việc | PM | BA | Data Engineer | Business Owner | QA |
|---|---|---|---|---|---|
| Chốt mapping dữ liệu | C | R | C | A | I |
| Viết script migration | I | C | R, A | I | C |
| Reconciliation trong UAT | A | C | R | C | R |
| Phê duyệt go-live | R | I | I | A | C |

## Khi nào dùng, khi nào không

- Dùng khi: dự án nhiều phòng ban hoặc nhiều vendor, ranh giới trách nhiệm chưa rõ, việc phê duyệt hay bị đẩy qua lại. Rất hợp với dự án ngân hàng có nhiều bên liên quan.
- Không cần khi: team nhỏ làm việc sát nhau hằng ngày, vai trò đã rõ. Lúc đó bảng RACI chỉ thêm việc bảo trì tài liệu.

## Liên quan

- Chưa có ghi chú liên quan.
