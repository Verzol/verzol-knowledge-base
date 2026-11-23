# 40-courses

Self-made courses (practice). Each course is one folder:

```
<course>/
  course.yml              # title, description, goals, prerequisites, estimated_hours, lessons
  01-<slug>/
    lesson.md             # theory, examples, lab
    quiz.yml              # 5 questions, schema in CONVENTIONS.md
    lab/exercise.sql      # exercises, with sample data
    lab/solution.sql      # solutions, with expected results
```

**Belongs here**

- Knowledge stable enough to teach back to yourself or someone else.

**Does not belong here**

- Notes you are still learning: keep them in `10-knowledge/` with status `seed` or `growing`.
- Questions written as prose in Markdown: quizzes are always YAML files.

Take a quiz: `python scripts/quiz.py 40-courses/sql-fundamentals/01-select-basics/quiz.yml`
Whole course: `python scripts/quiz.py --course 40-courses/sql-fundamentals`
Add a lesson: `python scripts/new_note.py lesson "<title>" --course <course>`
