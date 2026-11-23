# scripts

Command-line tools. Run them from the repo root. Needs Python 3.11+ and PyYAML (`pip install -r scripts/requirements.txt`).

| Script | What it does |
|---|---|
| `validate.py` | Checks every note's frontmatter, `related` paths, translation pairs, and the `quiz.yml` and `course.yml` schemas. Exits non-zero on errors. |
| `quiz.py` | Runs a quiz in the terminal. Saves results to `scripts/.quiz-history.csv` (gitignored). |
| `new_note.py` | Creates a note from a template in the right folder with the right name, or an English copy with `--translate`. |
| `build_listings.py` | Runs automatically before `quarto render`; builds the site listing data from frontmatter. |
| `kb_common.py` | Shared schema constants and helpers. |

```bash
python scripts/validate.py
python scripts/quiz.py 40-courses/sql-fundamentals/01-select-basics/quiz.yml --shuffle
python scripts/quiz.py --course 40-courses/sql-fundamentals
python scripts/new_note.py finding "postgres null in unique"
python scripts/new_note.py knowledge "window functions" --domain data-engineering
python scripts/new_note.py --translate 10-knowledge/data-engineering/idempotent-data-pipeline.md
```

**Does not belong here**: notes, personal data, result files. This folder is not published.
