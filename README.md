# verzol-knowledge-base

A personal knowledge base for learning and work across four domains: data engineering, banking, project management and English teaching. It holds lessons, research notes, small findings (TIL), anonymized experience logs, and self-made courses with lessons, quizzes and labs.

- Editing: Obsidian, with the repo root opened as the vault.
- Publishing: a Vite + React + TypeScript learning & knowledge web app (`web/`) on GitHub Pages.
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
| [scripts/](scripts/) | Validation, quizzes, note creation, site data compiler (`build_site_data.py`) |
| [web/](web/) | Vite + React + TypeScript web frontend (Course Studio with offline SQLite WASM IDE, Knowledge Reader with hover previews, Progress tracker, Knowledge Graph) |
| [.agents/](.agents/skills/learn/SKILL.md) | AI agent sources, shared by every tool: the `learn` skill, sub-agent roles, and the per-tool mapping (`targets.yml`). Not published |
| `.claude/` | Generated copies for Claude Code (`scripts/sync_agents.py`), plus hand-written workflows in `.claude/workflows/`. Not published |

Naming rules, the frontmatter schema and the note lifecycle are in [CONVENTIONS.md](CONVENTIONS.md) (Vietnamese). Quarterly learning plan: [ROADMAP.md](ROADMAP.md). Change history, current state and open items: [WORKLOG.md](WORKLOG.md).

## Setup

```bash
python -m venv .venv
# Windows: .venv\Scripts\activate    macOS/Linux: source .venv/bin/activate
pip install -r scripts/requirements.txt
```

Python 3.11+ and PyYAML only. Every script runs on Windows, macOS and Linux.

## Start learning, generate lessons, and study interactively

In Claude Code, run `/learn <topic>`, for example `/learn dbt`. In Antigravity CLI or another agent, run `/learn <topic>` or ask it to use the `learn` skill:

1. **Plan (`/learn <topic>`):** asks why you want to learn it, your target level, pace, prior knowledge and sources, checks sources via `kb-researcher`, renders a learning-path diagram, and creates a seed hub note in `10-knowledge/` (structure and questions only — you write your own explanations there), resource notes in `50-resources/`, and a goal in [ROADMAP.md](ROADMAP.md).
2. **Generate verified lessons (`/learn lesson <topic> [n | all]`):** turns subtopics from the hub note into hands-on lessons in `40-courses/<course>/<NN>-<slug>/` (`lesson.md` with diagrams, locally executed `lab/exercise.*` + `lab/solution.*`, and a 5–8 question `quiz.yml`), cross-checked against confirmed sources by `kb-fact-checker`. Generates Lesson 1 first so you can review depth and style before generating the rest.
3. **Study interactively (`/learn study <topic> [n]`):** coaches you 1-on-1 through one subtopic in chat with concise explanations, visual diagrams, and quick check questions, then guides you to distill takeaways in your own words into `10-knowledge/`.

## Audit how well you understand a topic

Run `/learn audit <topic>` once you have worked through the learning path. Three independent sub-agents do the work:

- an **examiner** builds an oral exam from the topic and its sources, without reading your notes, across five levels: recall, explain, apply, analyze, evaluate. It includes questions where you draw the flow yourself, find a planted error in a diagram, or fill in its blanks;
- a **fact-checker** checks your notes against the sources;
- a **grader** scores your answers from the transcript, separately from the agent that asked the questions.

You give a confidence rating before each answer, so wrong answers given with high confidence show up as misconceptions. At the end you get a depth level for each subtopic and a mastery-map diagram, then a debrief that explains what you missed. With your OK, the result is recorded in the note.

The oral exam itself stays in your main session, because background agents cannot talk to you while they run. A full audit uses 5 to 7 agents.

## Works with several AI agents

The skill and the sub-agent roles are written once, in tool-neutral form, in [.agents/](.agents/). Each role has a tier rather than a model name: `planning` for the research plan, the question bank and adjudication, and `routine` for search, checklists and rubric grading.

| Tool | Skill | Sub-agents | Background orchestration | Instructions file |
|---|---|---|---|---|
| Claude Code | `.claude/skills/` (generated) | `.claude/agents/`: Opus or Sonnet per tier | Saved workflows in `.claude/workflows/` | `CLAUDE.md` |
| Antigravity CLI | read directly from `.agents/skills/` | `.agents/agents/` (generated): planning roles use the session model (pick Gemini 4 Carbon), routine roles use `flash` | Parallel subagents | `AGENTS.md` and `GEMINI.md` |
| Codex and others | read from `.agents/skills/`, or follow it by hand | none: the agent plays each role, and grades in a fresh session | none | `AGENTS.md` |

The project rules live in one file, [AGENTS.md](AGENTS.md): `CLAUDE.md` imports it, and Antigravity reads it directly. Counting and comparing, such as question-bank coverage, grade disputes and depth levels, run in [scripts/audit_tools.py](scripts/audit_tools.py), so every tool gets the same result. You can also split one audit across tools, for example Claude writes the questions and Gemini grades in Antigravity.

To change a role or the skill, edit `.agents/` and run `python scripts/sync_agents.py`. To add a tool, add it to `.agents/targets.yml`. `validate.py`, which also runs in CI, fails if a generated file is out of date.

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
python scripts/quiz.py 40-courses/sql-fundamentals/01-environment-relational-model/quiz.yml
python scripts/quiz.py 40-courses/sql-fundamentals/02-query-review/quiz.yml --shuffle
python scripts/quiz.py --course 40-courses/sql-fundamentals
```

After each question the script shows the answer and an explanation; at the end it shows your score. Results are appended to `scripts/.quiz-history.csv` (not committed). A quiz you stop halfway is not saved.

## Preview the web app locally

Needs Node.js 20+ (in addition to Python 3.11+ with PyYAML):

```bash
cd web
npm install
npm run dev       # builds kb-data.json, watches Markdown/YAML files, opens http://localhost:5173
npm run build     # builds static production bundle into web/dist/
```

On every push to `main`, GitHub Actions runs `validate.py` and the unit tests, compiles `kb-data.json`, builds `web/dist/`, and deploys it to GitHub Pages.

![Publish pipeline: push to main, validate, render with Quarto, deploy to GitHub Pages](assets/publish-pipeline.png)
<!-- alt: How the site is published to GitHub Pages. After editing and checking notes locally, a push to main triggers GitHub Actions: validate.py runs first and stops the run without deploying if it finds errors; otherwise Quarto renders the site (build_listings.py runs first) and it is deployed to GitHub Pages. -->
