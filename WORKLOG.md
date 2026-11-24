# Worklog

What changed in this repo, one entry per work session, newest first. It is written for the owner and for AI agents. Agents read **Current state**, **Open items** and the latest entry before starting work, and add an entry before they finish.

For the rules on notes, read [CONVENTIONS.md](CONVENTIONS.md). For the learning plan, read [ROADMAP.md](ROADMAP.md). This file covers changes to the repo itself, not what was learned.

## How to add an entry

- Add the new entry at the top of **Entries**. Use the heading `### YYYY-MM-DD: short title`, and add the commit hash once the work is committed.
- Use four bullets: **Changed** (what, with relative links), **Why** (the decisions and the reasons for them), **Verified** (what was run and what it showed), **Open** (follow-ups). Keep each one to a few lines.
- Update **Current state** and **Open items** whenever they change. When an open item is done, remove it; the entry that did it records it.
- The repo is public. Never write secrets, client names, internal project names or real data here.

## Current state

- **Structure:** `00-inbox`, `10-knowledge` (4 domains), `20-findings`, `30-experience`, `40-courses`, `50-resources`, `60-glossary`, `templates`, `assets`, `scripts`. Root docs: README, CONVENTIONS, ROADMAP, CLAUDE, WORKLOG.
- **Content:** 12 notes, 11 in Vietnamese plus 1 English copy. Course `sql-fundamentals` has 2 lessons, each with a 5-question quiz and a SQL lab. All sample content is generic and marked as an example.
- **Languages:** notes are Vietnamese. An English copy is a separate `.en.md` file next to the original. Public docs (README files, site pages, diagrams) are English. CONVENTIONS.md, ROADMAP.md and the templates are Vietnamese.
- **Tooling:** `validate.py`, `quiz.py`, `new_note.py` (including `--translate`) and `build_listings.py` in [scripts/](scripts/). Python 3.11+ with PyYAML.
- **Site:** Quarto 1.11.9 renders it locally with no warnings. It has not been deployed yet.
- **Git:** `main` has not been pushed. `origin/main` only has the initial commit.

## Open items

- [ ] Push `main`, set GitHub **Settings > Pages > Source** to **GitHub Actions**, and check that the first "Publish site" run succeeds.
- [ ] In Obsidian, turn on the Templates core plugin. Its folder is already set to `templates`.
- [ ] Fill in the 2026-Q4 goals in [ROADMAP.md](ROADMAP.md), which is still empty.
- [ ] Replace the example notes with real notes over time.
- [ ] Decide whether the `quiz.py` prompts stay in Vietnamese or switch to English.

## Working notes for agents

- **Environment:** Windows, with Git Bash and PowerShell. Read and write files as UTF-8 with `\n` line endings. Bash heredocs with large text that contains apostrophes fail here, so write the text to a file instead.
- **YAML 1.1 surprises:** `yes`, `no`, `on`, `off`, `null` and `true` are not strings. That is why quiz option keys are `a` to `d` and the tag is `null-handling`. Dates are loaded as strings, so an invalid date is reported as an error instead of crashing the validator.
- **Quarto skips anything starting with `_`,** including in listing globs. That is why the generated listing data is named `listing.yml` and `listing-recent.yml` (gitignored).
- **Pre-render uses `python scripts/build_listings.py`.** A bare `.py` path lets Quarto choose the interpreter, and on Windows that can be a Python without PyYAML.
- **Diagram sources are not in the repo.** To change a diagram in `assets/`, redraw it, re-render it to the same filename, and look at the PNG before committing.

## Entries

### 2026-11-23: Quarto installed, site render fixed, worklog added

- **Changed:** installed Quarto 1.11.9 with winget. Renamed the generated listing files from `_listing.yml` to `listing.yml` and from `_listing-recent.yml` to `listing-recent.yml`. Updated the 6 `index.qmd` pages, [build_listings.py](scripts/build_listings.py) and `.gitignore`. Changed the pre-render command in [_quarto.yml](_quarto.yml) to `python scripts/build_listings.py`. Added this worklog, a rule about it in [CLAUDE.md](CLAUDE.md), and a link in the README.
- **Why:** this was the first real render. Every listing page came out empty because Quarto ignores files that start with `_`. The pre-render step crashed because Quarto picked Python 3.14, which has no PyYAML. The listing bug would also have broken the GitHub Actions build.
- **Verified:** `quarto render` finished with 0 warnings and produced 18 pages. All 6 listing pages show their notes, with `vi` and `en` as categories. `<html lang>` follows each note's `lang`. The language-switch links between the example pair work. `validate.py` passes.
- **Open:** push and enable Pages (see Open items).

### 2026-11-23: Bilingual notes and English public docs (8a71340)

- **Changed:** added a required frontmatter field `lang` (`vi` or `en`) and an optional field `translation`. Added `new_note.py --translate <note>`, which creates `<name>.en.md` with English headings and links the two files both ways. Translated into English: the README, every folder README, the site pages and the 3 diagrams. Example pair: [idempotent-data-pipeline.en.md](10-knowledge/data-engineering/idempotent-data-pipeline.en.md). Rules are in CONVENTIONS.md section 6.
- **Why:** the owner wants to share some notes in English without leaving Vietnamese as the main language. Separate paired files keep each language clean, and the validator can check them.
- **Verified:** I injected 5 kinds of broken pair into a scratch copy (one-way link, same `lang`, `lang` not matching the filename, missing target, invalid `lang`). The validator caught all of them. Fixed a heading regex in `new_note.py`: `\s*$` was deleting the blank line after each heading, so it is now `[ \t]*$`.

### 2026-11-23: README overview diagrams (11b1ee7)

- **Changed:** added `assets/repo-map.png`, `assets/learning-loop.png` and `assets/publish-pipeline.png` (300 DPI) and embedded them in the README.
- **Why:** to give a new reader the whole repo at a glance: the folders, the capture to review loop, and the publish pipeline.

### 2026-11-23: Scaffold (b73fe2d)

- **Changed:** created the folder structure, the frontmatter schema and conventions, one template per note type, the scripts, the Quarto site, the GitHub Actions workflows (publish, weekly link check), the Obsidian settings (relative Markdown links, no wikilinks) and the sample content (one knowledge note per domain, a finding, an example experience log, 3 glossary terms, and the SQL course).
- **Why:** to support the capture, distill, practice, review workflow with checks that run locally and in CI.
- **Verified:** the lab SQL runs in SQLite and gives the expected results. The validator caught 15 injected errors. A quiz completed with piped input, and an incomplete quiz saves no history.
