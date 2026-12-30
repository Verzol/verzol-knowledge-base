# Conventions

Quy ước chung cho mọi note trong repo. `scripts/validate.py` kiểm tra tự động phần lớn các quy tắc dưới đây.

## 1. Đặt tên

- File và folder: English, kebab-case, chỉ gồm chữ thường, số và dấu gạch ngang. Ví dụ: `idempotent-data-pipeline.md`.
- Finding: `YYYY-MM-DD-short-slug.md`, ngày là ngày phát hiện. Ví dụ: `2026-11-23-postgres-null-in-unique-constraint.md`.
- Lesson: `40-courses/<course>/<NN>-<slug>/lesson.md`, `NN` là số thứ tự hai chữ số.
- Ảnh: `assets/<kebab-case>.png`.
- Bản tiếng Anh của một note: cùng tên, thêm `.en` trước `.md`, đặt cạnh bản gốc. Ví dụ: `idempotent-data-pipeline.en.md`. Xem mục 6.
- Nội dung note: tiếng Việt, giữ thuật ngữ kỹ thuật bằng English (pipeline, idempotent, GROUP BY, stakeholder...).
- Tài liệu public của repo (README gốc, README từng folder, mã nguồn `web/`, sơ đồ trong `assets/`): English. CONVENTIONS.md, ROADMAP.md và template: tiếng Việt.
- Không dùng emoji trong nội dung.

## 2. Link

- Chỉ dùng Markdown link tương đối: `[SCD](../../60-glossary/scd.md)`. Không dùng wikilink `[[...]]`, để link hoạt động đồng nhất trên Obsidian, GitHub và ứng dụng web.
- Obsidian đã cấu hình sẵn (`.obsidian/app.json`: `useMarkdownLinks: true`, `newLinkFormat: relative`), nên kéo thả hay autocomplete link đều tạo đúng định dạng.
- Đường dẫn trong `related` cũng là đường dẫn tương đối tính từ file hiện tại.

## 3. Frontmatter schema

Mọi note (trừ README, template và các file gốc như ROADMAP) bắt đầu bằng YAML frontmatter:

```yaml
---
title: "Idempotent data pipeline"
type: knowledge          # knowledge | finding | experience | lesson | resource | glossary
domain: data-engineering # data-engineering | banking | project-management | english-teaching | general
tags: [pipeline, idempotency]
status: seed             # seed | growing | evergreen
confidence: medium       # low | medium | high
lang: vi                 # vi | en
created: 2026-11-23
updated: 2026-11-23
sources: ["Tên sách hoặc URL"]
related: [../../60-glossary/scd.md]
translation: idempotent-data-pipeline.en.md   # không bắt buộc: chỉ có khi note có bản ngôn ngữ kia
---
```

| Trường | Kiểu | Quy tắc |
|---|---|---|
| `title` | string | Bắt buộc, không rỗng |
| `type` | enum | Phải khớp folder: `10-knowledge` là knowledge, `20-findings` là finding... (`00-inbox` chấp nhận mọi type) |
| `domain` | enum | Knowledge note phải khớp folder domain con |
| `tags` | list | Kebab-case, English. Dùng `[]` khi trống |
| `status` | enum | Xem vòng đời ở mục 4 |
| `confidence` | enum | Mức chắc chắn về nội dung, không phải mức độ hoàn thiện |
| `lang` | enum | `vi` hoặc `en`. File `.en.md` phải là `en`, file thường phải là `vi`. Ứng dụng web dùng trường này để lọc và chuyển đổi ngôn ngữ |
| `created`, `updated` | date | `YYYY-MM-DD`; `updated` không sớm hơn `created`. Cập nhật `updated` mỗi khi sửa nội dung |
| `sources` | list | Sách, tài liệu, URL. Dùng `[]` khi trống |
| `related` | list | Đường dẫn tương đối tới note khác; file phải tồn tại |
| `translation` | string, không bắt buộc | Đường dẫn tới bản ngôn ngữ kia. Hai file phải trỏ về nhau, khác `lang`, cùng `type` |

Quiz không viết trong Markdown mà là file `quiz.yml` riêng:

```yaml
lesson: 01-environment-relational-model  # trùng tên folder lesson
questions:
  - id: q1
    type: single_choice            # single_choice | multi_choice | true_false | short_answer
    prompt: "..."
    options: {a: "...", b: "..."}  # bỏ trường này với short_answer
    answer: b                      # list với multi_choice; string hoặc list chuỗi chấp nhận với short_answer
    explanation: "..."
    difficulty: easy               # easy | medium | hard
    tags: [select]
```

Option key dùng `a`, `b`, `c`, `d`. Tránh `y`, `n`, `yes`, `no`, `on`, `off`: YAML hiểu chúng là boolean.

## 4. Vòng đời: seed -> growing -> evergreen

| Status | Điều kiện |
|---|---|
| `seed` | Mới ghi lại. Có thể còn rời rạc, chưa đủ ví dụ, chưa kiểm chứng hết |
| `growing` | Đã viết lại bằng lời mình, có ít nhất một ví dụ cụ thể, có nguồn, đã link với ít nhất một note khác |
| `evergreen` | Đã dùng hoặc kiểm chứng trong thực tế (công việc, lab, giảng dạy), đã xem lại sau ít nhất 2 tuần mà vẫn đúng, đủ rõ để người khác đọc hiểu |

Note có thể quay về `growing` khi phát hiện sai hoặc thiếu.

## 5. Khi nào nâng cấp

**Finding thành knowledge note** khi có ít nhất một trong các điều kiện:

- Gặp lại cùng vấn đề lần thứ hai, hoặc có từ 2 finding cùng chủ đề.
- Cần giải thích "tại sao" và "khi nào không dùng", không chỉ "cái gì".
- Muốn link tới nó từ nhiều note khác.

Khi nâng cấp: tạo knowledge note mới, link ngược về finding trong `related`, giữ nguyên finding làm bằng chứng.

**Course trong `40-courses/`** có hai nguồn hình thành (tách bạch rõ với `10-knowledge/`):

- **Tự đúc kết từ kiến thức đã vững:** có từ 3 knowledge note `growing` trở lên cùng chủ đề, tự viết lab có lời giải và `quiz.yml` để luyện lại định kỳ.
- **Giáo trình học tập từ hub note (`/learn lesson`):** biên soạn từ lộ trình của một hub note và các nguồn đã kiểm chứng, bắt buộc kèm sơ đồ minh hoạ khi cần, lab chạy kiểm chứng thực tế trên máy và `quiz.yml` (5-8 câu) được `kb-fact-checker` đối chiếu chéo với tài liệu gốc. Dù đã có bài học trong `40-courses/`, phần giải thích trong `10-knowledge/` vẫn luôn do người học tự viết lại bằng lời mình sau khi học xong.

## 6. Song ngữ: bản tiếng Anh của một note

Bản gốc luôn là tiếng Việt. Bản tiếng Anh là file riêng đặt cạnh bản gốc: `note.md` + `note.en.md`.

- **Khi nào dịch**: note đã `growing` hoặc `evergreen` và đáng chia sẻ (đồng nghiệp, phỏng vấn, portfolio). Không dịch note `seed`: nội dung còn thay đổi nhiều, dịch sớm là làm hai lần.
- **Cách tạo**: `python scripts/new_note.py --translate <đường dẫn note.md>`. Script tạo `note.en.md` với heading đã đổi sang English, đặt `lang: en`, nối hai file qua trường `translation` và thêm dòng link chuyển ngôn ngữ ở đầu mỗi file. Phần thân vẫn là tiếng Việt kèm dòng `TODO`: dịch xong thì xoá dòng đó.
- **Khi sửa nội dung**: sửa bản tiếng Việt trước, rồi cập nhật bản tiếng Anh trong cùng lần commit, hoặc ghi vào inbox để làm ở weekly review. Cập nhật `updated` ở cả hai file.
- **Được phép khác nhau**: `title`, `created`, `updated`, phần thân. **Phải giống nhau**: `type`, `domain`, `tags`, `status`, `related`.
- `validate.py` báo lỗi khi hai file không trỏ về nhau, cùng `lang`, khác `type`, hoặc khi tên file không khớp `lang`.
- Ví dụ: [idempotent-data-pipeline.md](10-knowledge/data-engineering/idempotent-data-pipeline.md) và [idempotent-data-pipeline.en.md](10-knowledge/data-engineering/idempotent-data-pipeline.en.md).

## 7. Weekly review (30 phút)

| Thời lượng | Việc |
|---|---|
| 10 phút | Dọn `00-inbox/`: mỗi note hoặc chuyển sang đúng folder (sửa `type`, `domain`), hoặc gộp vào note có sẵn, hoặc xoá |
| 15 phút | Nâng cấp 1 đến 2 note: `seed` lên `growing`, hoặc finding thành knowledge. Cập nhật `updated` và `related` |
| 5 phút | Làm lại một quiz cũ: `python scripts/quiz.py --course 40-courses/<course> --shuffle`. Câu sai thì đọc lại lesson |

Kết thúc review: chạy `python scripts/validate.py`, commit, push.

## 8. Bảo mật và ẩn danh

- Repo được publish công khai. Không ghi tên khách hàng, tên dự án nội bộ, dữ liệu thật, log, cấu hình, số tài khoản, IP, connection string.
- Experience log mô tả loại dự án và vai trò, không mô tả tổ chức cụ thể.
- Ảnh chụp màn hình phải che hết thông tin nhận dạng trước khi đưa vào `assets/`.
