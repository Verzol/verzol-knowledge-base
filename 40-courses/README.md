# 40-courses

Structured courses with lessons, runnable labs and YAML quizzes:

```
<course>/
  course.yml              # title, description, goals, prerequisites, estimated_hours, lessons
  01-<slug>/
    lesson.md             # theory, examples, lab, distill prompt
    quiz.yml              # 5-8 questions, schema in CONVENTIONS.md
    lab/exercise.sql      # exercises, with sample data (or .py, etc.)
    lab/solution.sql      # verified solutions, with expected results
```

**Belongs here**

- Self-made courses distilled once knowledge is stable enough to teach back.
- Study curricula generated via `/learn lesson <topic>` from a hub note's learning path and confirmed sources, verified by local code/SQL execution and `kb-fact-checker` (while `10-knowledge/` stays strictly in the owner's own words).

**Does not belong here**

- Unstructured seed captures or unverified drafts: keep personal notes in `10-knowledge/`.
- Questions written as prose in Markdown: quizzes are always YAML files.

Take a quiz: `python scripts/quiz.py 40-courses/sql-fundamentals/01-environment-relational-model/quiz.yml`
Whole course: `python scripts/quiz.py --course 40-courses/sql-fundamentals`
Add a lesson: `python scripts/new_note.py lesson "<title>" --course <course>`
