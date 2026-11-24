# verzol-knowledge-base

A personal knowledge base for learning and work across four domains: data engineering, banking, project management and English teaching. It holds lessons, research notes, small findings (TIL), anonymized experience logs, and self-made courses with lessons, quizzes and labs.

- Editing: Obsidian, with the repo root opened as the vault.
- Publishing: a Quarto website on GitHub Pages.
- Language: notes are written in Vietnamese, keeping technical terms in English. Any note can have an English version next to it (`note.md` + `note.en.md`). Repo docs are in English. File and folder names are English kebab-case.

![Repo map: editing, the folders along capture, distill, practice and review, and publishing to GitHub Pages](assets/repo-map.png)
<!-- alt: Map of the verzol-knowledge-base repo. Notes are written in Obsidian or created by new_note.py from templates, move through the folders along capture, distill, practice and a weekly review, and are validated and rendered by Quarto to GitHub Pages on every push to main. -->

## Workflow: capture -> distill -> practice -> review

| Step | What you do | Where |
|---|---|---|
| Capture | Jot down ideas, questions, links and findings quickly | `00-inbox/`, `20-findings/`, `50-resources/` |
| Distill | Rewrite in your own words, with examples and limits | `10-knowledge/`, `60-glossary/`, `30-experience/` |
| Practice | Turn stable knowledge into lessons, labs and quizzes | `40-courses/` |
| Review | 30 minutes a week: clear the inbox, promote 1 to 2 notes, retake one old quiz | See [CONVENTIONS.md](CONVENTIONS.md) |

![Learning loop: the rules for moving a note from capture to distill to practice, and the role of the weekly review](assets/learning-loop.png)
<!-- alt: The capture, distill, practice, review loop. New things go into the inbox, findings or resources, are distilled into a knowledge note when they meet the promotion rules, become a course with a quiz once there are 3 or more growing notes on a topic; wrong quiz answers send you back to the note, and the weekly review keeps the loop running. -->

## Folder map

| Folder | Contents |
|---|---|
| [00-inbox/](00-inbox/) | Quick captures, not yet processed. Never published |
| [10-knowledge/](10-knowledge/) | Distilled knowledge, one subfolder per domain |
| [20-findings/](20-findings/) | Small findings with evidence, dated filenames |
| [30-experience/](30-experience/) | Lessons from real work, anonymized |
| [40-courses/](40-courses/) | Self-made courses: lessons, quizzes (YAML), labs |
| [50-resources/](50-resources/) | Notes on books, courses and articles |
| [60-glossary/](60-glossary/) | Terms |
| [templates/](templates/) | One template per note type |
| [assets/](assets/) | Shared images |
| [scripts/](scripts/) | Validation, quizzes, note creation, site listing data |

Naming rules, the frontmatter schema and the note lifecycle are in [CONVENTIONS.md](CONVENTIONS.md) (Vietnamese). Quarterly learning plan: [ROADMAP.md](ROADMAP.md). Change history, current state and open items: [WORKLOG.md](WORKLOG.md).

## Setup

```bash
python -m venv .venv
# Windows: .venv\Scripts\activate    macOS/Linux: source .venv/bin/activate
pip install -r scripts/requirements.txt
```

Python 3.11+ and PyYAML only. Every script runs on Windows, macOS and Linux.

## Add a note

```bash
python scripts/new_note.py finding "postgres null in unique"
python scripts/new_note.py knowledge "window functions" --domain data-engineering
python scripts/new_note.py glossary "CDC" --domain data-engineering
python scripts/new_note.py experience "cutover checklist" --domain banking
python scripts/new_note.py resource "the data warehouse toolkit"
python scripts/new_note.py lesson "joins" --course sql-fundamentals
python scripts/new_note.py finding "some idea" --inbox      # quick capture into 00-inbox
```

The script copies the right template, fills in the title and dates, and puts the file in the right folder (findings get a `YYYY-MM-DD-slug.md` name). When you are done writing:

```bash
python scripts/validate.py
```

In Obsidian, turn on the **Templates** core plugin (the templates folder is already set to `templates`). Links between notes are relative Markdown links (`[text](../path/file.md)`), not wikilinks, so they also work on the Quarto site.

## Add an English version of a note

```bash
python scripts/new_note.py --translate 10-knowledge/data-engineering/idempotent-data-pipeline.md
```

This creates `idempotent-data-pipeline.en.md` next to the original, with the section headings already in English, and links the two files both ways through the `translation` frontmatter field and a language link at the top of each note. Translate the body, then run `validate.py`, which checks that every pair points at each other. Translate notes that are worth sharing (usually `growing` or `evergreen`), not every seed. Example pair: [idempotent-data-pipeline.md](10-knowledge/data-engineering/idempotent-data-pipeline.md) and [idempotent-data-pipeline.en.md](10-knowledge/data-engineering/idempotent-data-pipeline.en.md).

## Take a quiz

```bash
python scripts/quiz.py 40-courses/sql-fundamentals/01-select-basics/quiz.yml
python scripts/quiz.py 40-courses/sql-fundamentals/02-aggregation/quiz.yml --shuffle
python scripts/quiz.py --course 40-courses/sql-fundamentals
```

After each question the script shows the answer and an explanation; at the end it shows your score. Results are appended to `scripts/.quiz-history.csv` (not committed). A quiz you stop halfway is not saved.

## Preview the site locally

Install [Quarto](https://quarto.org/docs/get-started/) first.

```bash
quarto preview      # opens the site and reloads on every save
quarto render       # builds the site into _site/
```

On every push to `main`, GitHub Actions runs `validate.py`, renders the site and deploys it to GitHub Pages.

![Publish pipeline: push to main, validate, render with Quarto, deploy to GitHub Pages](assets/publish-pipeline.png)
<!-- alt: How the site is published to GitHub Pages. After editing and checking notes locally, a push to main triggers GitHub Actions: validate.py runs first and stops the run without deploying if it finds errors; otherwise Quarto renders the site (build_listings.py runs first) and it is deployed to GitHub Pages. -->
