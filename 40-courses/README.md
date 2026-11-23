# 40-courses

Khoá học tự soạn (practice). Mỗi khoá là một folder:

```
<course>/
  course.yml              # title, description, goals, prerequisites, estimated_hours, lessons
  01-<slug>/
    lesson.md             # lý thuyết, ví dụ, lab
    quiz.yml              # 5 câu hỏi, schema trong CONVENTIONS.md
    lab/exercise.sql      # đề bài (kèm dữ liệu mẫu)
    lab/solution.sql      # lời giải
```

**Thuộc về đây**

- Kiến thức đã ổn định, đủ để dạy lại cho chính mình hoặc người khác.

**Không thuộc về đây**

- Ghi chú đang học dở: để ở `10-knowledge/` với status `seed` hoặc `growing`.
- Câu hỏi viết dạng văn xuôi trong Markdown: quiz luôn là file YAML.

Làm quiz: `python scripts/quiz.py 40-courses/sql-fundamentals/01-select-basics/quiz.yml`
Cả khoá: `python scripts/quiz.py --course 40-courses/sql-fundamentals`
Thêm bài: `python scripts/new_note.py lesson "<title>" --course <course>`
