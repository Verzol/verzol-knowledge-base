# scripts

Command-line tools. Run them from the repo root. Needs Python 3.11+ and PyYAML (`pip install -r scripts/requirements.txt`).

| Script | What it does |
|---|---|
| `validate.py` | Checks every note's frontmatter, `related` paths, translation pairs, the `quiz.yml` and `course.yml` schemas, and that the generated agent files are in sync. Exits non-zero on errors. |
| `quiz.py` | Runs a quiz in the terminal. Saves results to `scripts/.quiz-history.csv` (gitignored). |
| `new_note.py` | Creates a note from a template in the right folder with the right name, or an English copy with `--translate`. |
| `build_site_data.py` | Compiles all notes, courses, quizzes, SQL labs, backlinks and graph data into `web/public/kb-data.json` and syncs `assets/` for the Vite + React web app. |
| `kb_common.py` | Shared schema constants and helpers. |
| `sync_agents.py` | Generates the Claude Code and Antigravity CLI agent files from `.agents/`. `--check` reports drift; `validate.py` runs that check. |
| `audit_tools.py` | The deterministic steps of a `/learn` audit (question-bank coverage, grade disputes, final levels), shared by every AI tool. Tests: `python -m unittest scripts/test_audit_tools.py`. |

```bash
python scripts/validate.py
python scripts/quiz.py 40-courses/sql-fundamentals/01-environment-relational-model/quiz.yml --shuffle
python scripts/quiz.py --course 40-courses/sql-fundamentals
python scripts/new_note.py finding "postgres null in unique"
python scripts/new_note.py knowledge "window functions" --domain data-engineering
python scripts/new_note.py --translate 10-knowledge/data-engineering/idempotent-data-pipeline.md
```

**Does not belong here**: notes, personal data, result files. This folder is not published.
