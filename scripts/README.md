# scripts

Công cụ dòng lệnh, chạy từ thư mục gốc của repo. Python 3.11+ và PyYAML (`pip install -r scripts/requirements.txt`).

| Script | Việc làm |
|---|---|
| `validate.py` | Kiểm tra frontmatter của mọi note, đường dẫn `related`, schema của `quiz.yml` và `course.yml`. Exit code khác 0 khi có lỗi. |
| `quiz.py` | Làm quiz trên terminal. Lưu kết quả vào `scripts/.quiz-history.csv` (gitignored). |
| `new_note.py` | Tạo note mới từ template, đặt đúng folder và tên file. |
| `build_listings.py` | Chạy tự động trước `quarto render`; tạo dữ liệu listing cho site từ frontmatter. |
| `kb_common.py` | Hằng số schema và hàm dùng chung. |

```bash
python scripts/validate.py
python scripts/quiz.py 40-courses/sql-fundamentals/01-select-basics/quiz.yml --shuffle
python scripts/quiz.py --course 40-courses/sql-fundamentals
python scripts/new_note.py finding "postgres null in unique"
python scripts/new_note.py knowledge "window functions" --domain data-engineering
```

**Không thuộc về đây**: ghi chú, dữ liệu cá nhân, file kết quả. Folder này không được publish.
