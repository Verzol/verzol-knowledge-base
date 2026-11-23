# verzol-knowledge-base

Kho kiến thức cá nhân để học và làm việc trong các domain: data engineering, banking, project management, english teaching. Repo lưu bài học, ghi chú nghiên cứu, phát hiện nhỏ (TIL), nhật ký trải nghiệm thực tế và các khoá học tự soạn (lesson, quiz, lab).

- Soạn thảo: Obsidian, mở folder gốc của repo làm vault.
- Publish: Quarto website trên GitHub Pages.
- Ngôn ngữ nội dung: tiếng Việt, giữ thuật ngữ kỹ thuật bằng English. Tên file và folder: English, kebab-case.

## Quy trình: capture -> distill -> practice -> review

| Bước | Làm gì | Ở đâu |
|---|---|---|
| Capture | Ghi nhanh ý tưởng, câu hỏi, link, phát hiện | `00-inbox/`, `20-findings/`, `50-resources/` |
| Distill | Viết lại bằng lời mình, có ví dụ và giới hạn áp dụng | `10-knowledge/`, `60-glossary/`, `30-experience/` |
| Practice | Biến kiến thức ổn định thành bài học, lab và quiz | `40-courses/` |
| Review | 30 phút mỗi tuần: dọn inbox, nâng cấp 1 đến 2 note, làm lại một quiz cũ | Xem [CONVENTIONS.md](CONVENTIONS.md) |

## Bản đồ thư mục

| Folder | Nội dung |
|---|---|
| [00-inbox/](00-inbox/) | Ghi nhanh, chưa xử lý. Không publish. |
| [10-knowledge/](10-knowledge/) | Kiến thức đã chắt lọc, chia theo domain |
| [20-findings/](20-findings/) | Phát hiện nhỏ có bằng chứng, tên file có ngày |
| [30-experience/](30-experience/) | Bài học từ trải nghiệm thực tế, đã ẩn danh |
| [40-courses/](40-courses/) | Khoá học tự soạn: lesson, quiz (YAML), lab |
| [50-resources/](50-resources/) | Ghi chú về sách, khoá học, bài viết |
| [60-glossary/](60-glossary/) | Thuật ngữ |
| [templates/](templates/) | Template cho từng loại note |
| [assets/](assets/) | Hình ảnh dùng chung |
| [scripts/](scripts/) | Validate, quiz, tạo note, dữ liệu listing cho site |

Quy ước đặt tên, frontmatter schema và vòng đời note: [CONVENTIONS.md](CONVENTIONS.md). Kế hoạch học theo quý: [ROADMAP.md](ROADMAP.md).

## Cài đặt

```bash
python -m venv .venv
# Windows: .venv\Scripts\activate    macOS/Linux: source .venv/bin/activate
pip install -r scripts/requirements.txt
```

## Thêm một note

```bash
python scripts/new_note.py finding "postgres null in unique"
python scripts/new_note.py knowledge "window functions" --domain data-engineering
python scripts/new_note.py glossary "CDC" --domain data-engineering
python scripts/new_note.py experience "cutover checklist" --domain banking
python scripts/new_note.py resource "the data warehouse toolkit"
python scripts/new_note.py lesson "joins" --course sql-fundamentals
python scripts/new_note.py finding "some idea" --inbox      # ghi nhanh vào 00-inbox
```

Script copy template đúng loại, điền title và ngày, đặt file vào đúng folder (finding có tên `YYYY-MM-DD-slug.md`). Sau khi viết xong:

```bash
python scripts/validate.py
```

Trong Obsidian: bật core plugin **Templates** (folder đã cấu hình là `templates`). Link giữa các note là Markdown link tương đối (`[text](../path/file.md)`), không dùng wikilink, để site Quarto hiển thị đúng.

## Làm quiz

```bash
python scripts/quiz.py 40-courses/sql-fundamentals/01-select-basics/quiz.yml
python scripts/quiz.py 40-courses/sql-fundamentals/02-aggregation/quiz.yml --shuffle
python scripts/quiz.py --course 40-courses/sql-fundamentals
```

Sau mỗi câu, script hiện đáp án và giải thích; cuối bài hiện điểm. Kết quả được ghi vào `scripts/.quiz-history.csv` (không commit).

## Xem site trên máy

Cần cài [Quarto](https://quarto.org/docs/get-started/).

```bash
quarto preview      # mở site, tự reload khi sửa file
quarto render       # build ra _site/
```

Mỗi lần push lên `main`, GitHub Actions chạy `validate.py`, render site và deploy lên GitHub Pages.
