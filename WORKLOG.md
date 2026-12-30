# Worklog

What changed in this repo, one entry per work session, newest first. It is written for the owner and for AI agents. Agents read **Current state**, **Open items** and the latest entry before starting work, and add an entry before they finish.

For the rules on notes, read [CONVENTIONS.md](CONVENTIONS.md). For the learning plan, read [ROADMAP.md](ROADMAP.md). This file covers changes to the repo itself, not what was learned.

## How to add an entry

- Add the new entry at the top of **Entries**. Use the heading `### YYYY-MM-DD: short title`, and add the commit hash once the work is committed.
- Use four bullets: **Changed** (what, with relative links), **Why** (the decisions and the reasons for them), **Verified** (what was run and what it showed), **Open** (follow-ups). Keep each one to a few lines.
- Update **Current state** and **Open items** whenever they change. When an open item is done, remove it; the entry that did it records it.
- The repo is public. Never write secrets, client names, internal project names or real data here.

## Current state

- **Structure:** `00-inbox`, `10-knowledge` (4 domains), `20-findings`, `30-experience`, `40-courses`, `50-resources`, `60-glossary`, `templates`, `assets`, `scripts`, `web`. Root docs: README, CONVENTIONS, ROADMAP, AGENTS, CLAUDE, GEMINI, WORKLOG.
- **Content:** 68 notes, 32 quizzes, 4 courses as of 2026-12-30 (`validate.py` count; 126 graph edges, 86 assets in `build_site_data.py`). All four courses are now complete: `sql-fundamentals` (10/10 lessons, SQL labs, payment-ledger capstone), `sql-for-analytics` (7/7 lessons, SQL labs, retail-banking capstone), `business-analysis-and-product-ownership` (8/8 lessons on the fictional VZ Wallet case: text labs on 01–05, 07–08, SQL lab on 06, 8-task QR-transfer capstone on 08, 8-question `quiz.yml` each), and `ielts-academic-fundamentals` (7/7 lessons: informational Lesson 01, text labs on 02–07, 8-question `quiz.yml` each). All SQL labs were executed on `sqlite3 3.49.1` and every lesson went through `kb-fact-checker`.
- **Languages:** notes are Vietnamese. An English copy is a separate `.en.md` file next to the original. Public docs (README files, `web/` UI copy, diagrams) are English/Vietnamese as appropriate. CONVENTIONS.md, ROADMAP.md and the templates are Vietnamese.
- **Tooling:** `validate.py`, `quiz.py`, `new_note.py` (including `--translate`), `build_site_data.py`, `sync_agents.py` and `audit_tools.py` in [scripts/](scripts/). Python 3.11+ with PyYAML, plus Node.js 20+ for `web/`.
- **Skills:** the `learn` skill (`start`, `lesson`, `study` and `audit` modes), written once in tool-neutral form in [.agents/](.agents/skills/learn/SKILL.md), together with 5 sub-agent roles (`kb-researcher`, `kb-lesson-author`, `kb-examiner`, `kb-fact-checker`, `kb-grader`) that each carry a tier (planning or routine). `scripts/sync_agents.py` generates the copies for Claude Code (`.claude/skills`, `.claude/agents`) and Antigravity CLI (`.agents/agents`); Antigravity, Codex and other tools read `.agents/skills` directly. Claude Code also has hand-written workflows in `.claude/workflows/` (`learn-research`, `learn-lesson`, `learn-audit-prep`, `learn-audit-grade`). The deterministic audit steps are in `scripts/audit_tools.py`. Project rules are in `AGENTS.md`, which `CLAUDE.md` imports and Antigravity reads directly.
- **Site:** custom Vite + React + TypeScript SPA in [web/](web/) with the Verzol Neo-Pop theme, bespoke 20-icon SVG pack ([VerzolIcons.tsx](web/src/components/VerzolIcons.tsx)), collapsible icon-rail sidebar ([SideRail.tsx](web/src/components/SideRail.tsx)), Radix-based `Select`/`Menu`/`Tooltip` in `web/src/components/ui/` with labels and colours from [taxonomy.ts](web/src/lib/taxonomy.ts) and living Verzol Buddy companion ([VerzolBuddy.tsx](web/src/components/VerzolBuddy.tsx)), deployed through GitHub Actions (`publish.yml`) on every push to `main` to https://verzol.github.io/verzol-knowledge-base/. Includes a split-pane Course Studio (CodeMirror SQL editor + bundled offline `sql.js` SQLite WASM + live SQL pitfall sniffer + interactive Quiz), Knowledge Reader (hover link previews, `vi`/`en` switcher, interactive hub checklists, backlinks), `Ctrl+K` command palette, dark/light mode, `localStorage` progress & backup, and an interactive Knowledge Graph. Quarto has been removed.

## Open items

- [ ] Web plan phase 3 (content). Consider code-splitting the 1.3 MB bundle. Branch `web-redesign` is not merged into `main` yet.
- [ ] Build the remaining `/learn` utility modes when needed: capture (`til`), distill, review (with a `scripts/kb_status.py` report).
- [ ] Owner works through `sql-for-analytics` lessons 01 to 07, writes the hub note in their own words, then runs `/learn audit sql-for-analytics`; adjust `references/` if needed after the first full cycle.
- [ ] `web/public/kb-data.json` is about 1.0 MB and loaded whole; consider lazy-loading lesson bodies and lab setup SQL.
- [ ] In Obsidian, turn on the Templates core plugin. Its folder is already set to `templates`.
- [ ] Replace the example notes with real notes over time.
- [ ] Decide whether the `quiz.py` prompts stay in Vietnamese or switch to English.

## Working notes for agents

- **Environment:** Windows, with Git Bash and PowerShell. Read and write files as UTF-8 with `\n` line endings. Bash heredocs with large text that contains apostrophes fail here, so write the text to a file instead.
- **YAML 1.1 surprises:** `yes`, `no`, `on`, `off`, `null` and `true` are not strings. That is why quiz option keys are `a` to `d` and the tag is `null-handling`. Dates are loaded as strings, so an invalid date is reported as an error instead of crashing the validator.
- **Web SPA (`web/`):** `python scripts/build_site_data.py` reuses `kb_common.py` to compile all published notes, courses, quizzes, labs, backlinks and graph edges into `web/public/kb-data.json` (gitignored) and copies `assets/` into `web/public/assets/`. `web/vite.config.ts` copies `sql-wasm.wasm` from `node_modules/sql.js` for offline SQLite execution, watches the vault folders in `npm run dev` to auto-rebuild `kb-data.json`, and writes `dist/404.html` + `dist/.nojekyll` so deep SPA routes work on GitHub Pages (`/verzol-knowledge-base/`).
- **Agent files:** edit `.agents/` (the skills, roles and `targets.yml`), then run `python scripts/sync_agents.py`. Never edit `.claude/skills`, `.claude/agents` or `.agents/agents` by hand, because `validate.py` fails on drift. If the coverage or dispute rules in `scripts/audit_tools.py` change, update the copies in `.claude/workflows/learn-audit-prep.js` and `learn-audit-grade.js` too.
- **Antigravity CLI:** the owner uses a Google AI Pro plan, so Gemini CLI is not available (it stopped serving personal plans on 2026-06-18); Antigravity CLI (`agy`) is used instead. Its custom-agent `model` field accepts only `inherit`, `flash` or `pro`, and a model id makes the agent silently fail to register (agy issues #1150, #1242, #1551, open in 2026-11). `flash` and `pro` both run Gemini 4 Hydrogen, so the planning roles use `inherit`, and the owner picks Gemini 4 Carbon in `/model` (not Orchestrator, issue #1548). Gemini 4 Argon is reported to leave Antigravity around 2026-11-30. These facts come from search snippets, not full pages. Revisit when agy supports model pinning.
- **Tailwind v4 spacing:** do not put margin utilities such as `m-0` on children of a `space-y-*` or `space-x-*` parent. Those parents use zero-specificity `:where()` selectors, so the child utility silently removes the gap. Preflight already sets margins to 0.
- **Authored quizzes:** AI-written single-choice questions tend to put the correct option at `b`. Check the answer-letter spread before installing a quiz. When swapping options, also swap the letter references in the explanation.
- **SQL lab briefs:** the site builder splits tasks on lines that start with `-- Bài N`. A wrapped comment line that starts with "Bài 14" creates a phantom task, so keep such words mid-line.
- **Diagram sources are not in the repo.** To change a diagram in `assets/`, redraw it, re-render it to the same filename, and look at the PNG before committing.

## Entries

### 2026-12-30: Complete IELTS Academic Fundamentals Lessons 02–07 (`/learn lesson`)

- **Changed:**
  - Authored and installed the 6 remaining lessons of `40-courses/ielts-academic-fundamentals/` via parallel `kb-lesson-author` + `kb-fact-checker` subagents (Level B):
    - `02-listening-reading-high-band` (text lab, 6 tasks, 8-q quiz, 2 PNGs)
    - `03-writing-task1-task2-band7-vs-8` (text lab, 6 tasks, 8-q quiz, 2 PNGs)
    - `04-speaking-parts-1-3-discourse` (text lab, 6 tasks, 8-q quiz, 2 PNGs)
    - `05-diagnostic-error-analysis-lab` (text lab, 6 tasks, 8-q quiz, 2 PNGs)
    - `06-common-misunderstandings-myths` (text lab, 6 tasks, 8-q quiz, 2 PNGs)
    - `07-teaching-beginners-ccqs` (text lab, 6 tasks, 8-q quiz, 2 PNGs)
  - Updated [course.yml](40-courses/ielts-academic-fundamentals/course.yml) (now contiguous 01–07) and linked Lessons 02–07 in [ielts-academic-fundamentals.md](10-knowledge/english-teaching/ielts-academic-fundamentals.md) (`related` + `## Liên quan` only; hub note stays `status: seed` with owner sections untouched).
- **Why:** owner committed BA/PO (`bec048a`) and asked to complete the final remaining course (`ielts-academic-fundamentals`) using `/learn lesson`.
- **Verified:**
  - All 12 new PNG diagrams rendered at 300 DPI via `doc-diagrams` and visually inspected; flattened clipped subgraphs in `03-cohesion-mechanical-vs-organic.png`, `04-speaking-parts-shift.png` (vertical cascade without crossed lines), and `07-scaffolding-band6-vs-8.png`, fixed `Q1` / `Any Clause Contradicted` logic in `02-tfng-decision-tree.png` and `07-ccq-false-vs-ng.png`, and added line break in `06-framework-vs-template.png`.
  - Independent `kb-fact-checker` (`model: flash`) ran on all 6 lessons against `ielts.org` / `cambridgeenglish.org`; all findings fixed: L02 (`Q22-40` = 19/18 questions and `24/18 = 1.33`, standard `ONE WORD AND/OR A NUMBER` / `A NUMBER ONLY` rubrics, `35-36/40`), L03/L05/L06/L07 (replaced legacy pre-May 2023 Writing descriptor quotes with exact May 2023 wording including Task 1 B5/B6/B7/B8, Task 2 TR B7/B8, CC B8/B9, LR B6–9, GRA B7/B8, Band 0/1 copied rubric & memorised rules), L03 (fixed 8 sample word counts and `5/6` linker count, Band 8 LR `occasional inaccuracies` vs Band 9 `'slips'`), L04 (removed `of`/`don't` from weak forms, noted whole-band examiner scoring vs `.5` teacher estimates, classic vs expanded Speaking PDF wording), L05 (Reading summary `R-Q25`/`Q40`, exact `292` words / `15` sentences / `11/15` linkers / `13/15` error-free, Band 8 Speaking `L1 accent`), L06 (cleaned `exercise.md` artifacts, Oxford spelling note, Writing LR `idiomatic items`), L07 (exact `50`-word / `89`-word Example 3 counts, Speaking B9 `"Can be effortlessly understood throughout"`, `GRA 5` whole band in Lan profile, labeled teacher heuristics).
  - `python scripts/validate.py` PASSED (68 notes, 32 quizzes, 4 courses, 0 errors, 0 warnings). `python scripts/build_site_data.py` succeeded (68 notes, 4 courses, 126 graph edges, 86 assets).
- **Open:** not checked in browser yet; nothing in this IELTS batch is committed yet. All 4 courses are now complete; next learning step is owner self-study, writing hub notes, and running `/learn audit`.

### 2026-12-30: Complete BA/PO Lessons 02–08 (`/learn lesson`) (`bec048a`)

- **Changed:**
  - Authored and installed the 7 remaining lessons of `40-courses/business-analysis-and-product-ownership/` via parallel `kb-lesson-author` + `kb-fact-checker` subagents (Level B), continuing the fictional **VZ Wallet** case:
    - `02-elicitation-stakeholders` (text lab, 6 tasks, 8-q quiz, 2 PNGs)
    - `03-process-data-modeling` (text lab, 6 tasks, 8-q quiz, 2 PNGs)
    - `04-specification-ac-nfr-traceability` (text lab, 6 tasks, 8-q quiz, 2 PNGs)
    - `05-backlog-prioritization` (text lab, 6 tasks, 8-q quiz, 2 PNGs)
    - `06-api-data-for-ba` (SQL lab on `sqlite3 3.49.1`, 6 tasks, OpenAPI 3.1 YAML + Postman checklist, 8-q quiz, 2 PNGs)
    - `07-product-metrics-roadmap` (text lab, 6 tasks, 8-q quiz, 2 PNGs)
    - `08-capstone-qr-transfer` (text lab capstone, 8 tasks, 8-q quiz, 2 PNGs)
  - Updated [course.yml](40-courses/business-analysis-and-product-ownership/course.yml) (now contiguous 01–08) and linked Lessons 02–08 in [business-analysis-and-product-ownership.md](10-knowledge/project-management/business-analysis-and-product-ownership.md) (`related` + `## Liên quan` only; hub note stays `status: seed` with owner sections untouched).
- **Why:** owner committed previous changes (`e968d12`) and asked to complete the BA/PO course using `/learn lesson`.
- **Verified:**
  - All 14 new PNG diagrams rendered at 300 DPI via `doc-diagrams` and visually inspected; fixed clipped subgraph headers in `03-gateway-xor-vs-and.png` and `05-vertical-vs-horizontal-slicing.png`.
  - Lesson 06 SQL lab (all 6 tasks) executed on `sqlite3 3.49.1` and matched expected rows; OpenAPI YAML parsed cleanly. Every quiz has balanced single-choice keys (`a/b/c/d`).
  - Independent `kb-fact-checker` ran on all 7 lessons; all findings fixed: L02 (BABOK public-summary attribution, Scrum Guide "trying to convince", Power/Interest 4 quadrants), L03 (`--)` -> `-)` async arrow, BPMN Message Flow rule, `+`->`X` duplicate execution consequence, `4xx` Mermaid branch), L04 (Gherkin `Rule` nesting & `Background` limits, RTM row `F3` backward link `B1, B2`, Scrum single DoD phrasing), L05 (Jeff Patton metaphor, "Quality does not decrease", uniform `Reach` window & `0.5` Effort floor, PO+Developers scope negotiation), L06 (PG `AT TIME ZONE` cast caveat, `LEFT JOIN ... ON ... is_active = 1`), L07 (Vietnam NHNN update: `Thông tư 50/2024/TT-NHNN` / `TT 77/2025/TT-NHNN` superseding repealed `QĐ 2345/QĐ-NHNN`, Loại A/B/C/D & new-device rule, closed-funnel assumption), L08 (double-entry invariant `SUM(debit) = SUM(credit)` vs wallet-level formula, RACI single `A`, OpenAPI `oneOf`/`anyOf` nullability, Stripe `POST`-only & `409` concurrent lock, added Pre-release Readiness table in Section 6, `q7`/`q8` fixes).
  - `python scripts/validate.py` PASSED (62 notes, 26 quizzes, 4 courses, 0 errors, 0 warnings). `python scripts/build_site_data.py` succeeded (62 notes, 4 courses, 118 graph edges, 74 assets; BA/PO 8/8 lessons compiled with exact task/solution/quiz counts).
- **Open:** not checked in browser yet (committed as `bec048a`).

### 2026-12-30: Complete `sql-fundamentals` Lessons 05, 09, 10 (`/learn lesson`) (`e968d12`)

- **Changed:**
  - Authored and installed the 3 remaining lessons of `40-courses/sql-fundamentals/` via parallel `kb-lesson-author` + `kb-fact-checker` subagents (Level B):
    - `05-ddl-constraints`: [lesson.md](40-courses/sql-fundamentals/05-ddl-constraints/lesson.md), 6-task SQL lab ([exercise.sql](40-courses/sql-fundamentals/05-ddl-constraints/lab/exercise.sql), [solution.sql](40-courses/sql-fundamentals/05-ddl-constraints/lab/solution.sql)), 8-question [quiz.yml](40-courses/sql-fundamentals/05-ddl-constraints/quiz.yml) (single-choice balanced a/b/c/d), 2 PNG diagrams ([null-and-constraints](assets/sql-fundamentals-05-null-and-constraints.png), [sqlite-12-step-rebuild](assets/sql-fundamentals-05-sqlite-12-step-rebuild.png)).
    - `09-indexes-views`: [lesson.md](40-courses/sql-fundamentals/09-indexes-views/lesson.md), 6-task SQL lab ([exercise.sql](40-courses/sql-fundamentals/09-indexes-views/lab/exercise.sql), [solution.sql](40-courses/sql-fundamentals/09-indexes-views/lab/solution.sql)), 8-question [quiz.yml](40-courses/sql-fundamentals/09-indexes-views/quiz.yml) (single-choice balanced a/b/c/d), 2 PNG diagrams ([sargable-vs-scan](assets/sql-fundamentals-09-sargable-vs-scan.png), [view-write-path](assets/sql-fundamentals-09-view-write-path.png)).
    - `10-mini-project-payment-ledger`: [lesson.md](40-courses/sql-fundamentals/10-mini-project-payment-ledger/lesson.md) (includes runnable Python 3.12+ `sqlite3` atomic transfer + pre-flight checklist), 8-task capstone SQL lab ([exercise.sql](40-courses/sql-fundamentals/10-mini-project-payment-ledger/lab/exercise.sql), [solution.sql](40-courses/sql-fundamentals/10-mini-project-payment-ledger/lab/solution.sql)), 8-question [quiz.yml](40-courses/sql-fundamentals/10-mini-project-payment-ledger/quiz.yml) (single-choice balanced a/b/c/d), 2 PNG diagrams ([ledger-pipeline](assets/sql-fundamentals-10-ledger-pipeline.png), [reconcile-debug](assets/sql-fundamentals-10-reconcile-debug.png)).
  - Updated [course.yml](40-courses/sql-fundamentals/course.yml) (now contiguous 01–10) and linked Lessons 05, 09, 10 from [sql-fundamentals.md](10-knowledge/data-engineering/sql-fundamentals.md) (`related` + `## Liên quan` only; hub note stays `status: seed` with owner sections untouched).
- **Why:** owner asked to continue generating the missing lessons via `/learn lesson` after reviewing the repo status (`05`, `09`, `10` were missing from `sql-fundamentals`).
- **Verified:**
  - All 6 new PNGs rendered at 300 DPI via `doc-diagrams` and visually inspected; fixed clipped subgraph titles in `sqlite-12-step-rebuild.png` by removing subgraphs into a clean linear 12-step flow.
  - Executed every lab task (6 + 6 + 8 = 20 tasks) and inline SQL/Python example on `sqlite3 3.49.1` / Python 3.12+: caught and fixed `DROP VIEW` before `DROP TABLE` / `ALTER TABLE ... RENAME TO` in Lesson 05 Bài 6 (SQLite 3.25.0+ view-parse error), `USING COVERING INDEX` wording in Lesson 09 Ví dụ 2 + Bài 4, and `date(col) IS col` in Lesson 10 `CHECK` + Bài 1 (verified rejecting `'2026-02-30'`, `'2026-02-32'`, `'2026-13-01'`, `'2026-00-10'`).
  - Independent `kb-fact-checker` ran on all 3 lessons; all findings fixed: Lesson 05 (`INSERT OR IGNORE` skips `CHECK` vs `UPSERT ON CONFLICT DO NOTHING` fails `CHECK`, `q4` updated, `DROP VIEW` order, `UNIQUE NULLS NOT DISTINCT` nuance, PG lock levels, partial unique index for single `NULL`), Lesson 09 (`SARGable` vs `obfuscated condition` attribution, `USING COVERING INDEX`, `LIKE` affinity/escape caveats, skip-scan ~18+ duplicates after `ANALYZE`, PG `indexes.html` section numbers, `q2` prompt alignment), Lesson 10 (`PRAGMA integrity_check` scope includes `UNIQUE`/`CHECK`/`NOT NULL`, `date(col) IS col`, Python 3.12+ `LEGACY_TRANSACTION_CONTROL` default vs `autocommit=False`, `COALESCE(SUM(...), 0)`, `q3`/`q6`/`q7`/`q8` schema alignment).
  - `python scripts/validate.py` PASSED (55 notes, 19 quizzes, 4 courses, 0 errors, 0 warnings). `python scripts/build_site_data.py` succeeded (55 notes, 4 courses, 91 graph edges, 60 assets; `sql-fundamentals` has 10 lessons with exact task/solution/quiz counts).
- **Open:** not checked in browser yet; `ielts-academic-fundamentals` still needs 02–07 and `business-analysis-and-product-ownership` still needs 02–08; earlier `sql-fundamentals` 01–04, 06–08 remain undocumented in their own worklog entry; nothing committed.

### 2026-12-07: BA/PO course Lesson 01 (`/learn lesson`)

- **Changed:**
  - Created course [course.yml](40-courses/business-analysis-and-product-ownership/course.yml) and Lesson 01 `01-roles-requirement-types`: [lesson.md](40-courses/business-analysis-and-product-ownership/01-roles-requirement-types/lesson.md), text lab [lab/exercise.md](40-courses/business-analysis-and-product-ownership/01-roles-requirement-types/lab/exercise.md) + [lab/solution.md](40-courses/business-analysis-and-product-ownership/01-roles-requirement-types/lab/solution.md) (6 tasks, `## Bài N` headings for `TextLabPane`), an 8-question [quiz.yml](40-courses/business-analysis-and-product-ownership/01-roles-requirement-types/quiz.yml) with keys spread a2/b2/c2/d2, and the diagram [business-analysis-and-product-ownership-01-requirement-types.png](assets/business-analysis-and-product-ownership-01-requirement-types.png).
  - Added resource note [iiba-requirement-types-infographic.md](50-resources/iiba-requirement-types-infographic.md) and linked it and the lesson from the hub note.
  - [kb_common.py](scripts/kb_common.py) `iter_notes` now skips `40-courses/**/lab/*.md`: the first Markdown text lab failed `validate.py` because lab files were read as notes without frontmatter.
- **Why:** owner asked for Lesson 1. The saved `learn-lesson` workflow and the `kb-*` subagents are not loaded when Claude Code runs from another folder, so the conductor authored the lesson itself (Level C) and ran an independent Sonnet fact-checker with `.agents/roles/kb-fact-checker.md`.
- **Verified:** Scrum Guide 2020 claims checked on the live page. The four requirement types come from the IIBA infographic PDF, whose text was extracted with `pypdf` (WebFetch cannot read it); the IIBA Business Analysis Standard pages need a login. Fact-check: 0 wrong, 5 incomplete, 3 unsupported; all fixed (delegation of ordering, where a BA sits in Scrum, stakeholder example no longer names a mechanism, legacy system added to the lab context, practice labels in Bài 4, q7/q8 explanations, a dashed link removed from the diagram). PNG viewed after each render. `validate.py` passes, `build_site_data.py` parses the 6 lab tasks, `python -m unittest scripts/test_audit_tools.py` passes. Not checked in the browser.
- **Open:** owner reviews depth and style, then `/learn lesson business-analysis-and-product-ownership 2`. Run `/learn` from inside this repo next time so the saved workflow and `kb-*` agents load. Nothing committed.

### 2026-12-07: Plan Business analysis and product ownership (`/learn` start mode)

- **Changed:**
  - Created seed hub note [business-analysis-and-product-ownership.md](10-knowledge/project-management/business-analysis-and-product-ownership.md) with an 8-subtopic L4 learning path (24 questions, 8 key terms, structure only, no explanations), linked to [sql-fundamentals.md](10-knowledge/data-engineering/sql-fundamentals.md) as the prerequisite and to [raci-matrix.md](10-knowledge/project-management/raci-matrix.md).
  - Rendered [business-analysis-and-product-ownership-learning-path.png](assets/business-analysis-and-product-ownership-learning-path.png) at 300 DPI via `doc-diagrams`.
  - Created 12 resource notes in `50-resources/`, linked both ways with the hub note: Scrum Guide 2020, IIBA BABOK Guide, OMG BPMN 2.0.2, INVEST, Cucumber Gherkin reference, Mountain Goat user stories, Jeff Patton story mapping, Intercom RICE, Agile Business Consortium MoSCoW, OpenAPI Specification, Stripe idempotent requests, Amplitude North Star Playbook.
  - Added the goal and the hub link to [ROADMAP.md](ROADMAP.md) 2026-Q4.
- **Why:** the owner wants a combined BA + PO course at work level (L4), 4-5 hours a week for 8 weeks, with a fictional e-wallet as the running case and a fintech capstone. It has 8 subtopics instead of the usual 5-6 because it covers both roles; the owner approved the plan. SQL is linked to the existing courses, not repeated.
- **Verified:** every resource URL opened (HTTP 200). The first BABOK and MoSCoW URLs returned 404 and were replaced by working pages on the same sites. Not verified from the official pages: the names of the six BABOK knowledge areas, the BPMN element categories (PDF not readable as text) and the RICE formula (shown as an image), so the hub note does not state them. The PNG was viewed after fixing clipped cluster titles. `validate.py` passed (0 errors, 0 warnings) and `build_site_data.py` ran.
- **Open:** owner reviews the path, then runs `/learn lesson business-analysis-and-product-ownership 1`. Labs will be text labs (`## Bài N`), not SQL, except subtopic 6. Nothing committed.

### 2026-11-25: Plan IELTS Academic fundamentals + author Lesson 01 (`/learn` start & lesson modes)

- **Changed:**
  - Created seed hub note [ielts-academic-fundamentals.md](10-knowledge/english-teaching/ielts-academic-fundamentals.md) with a 7-subtopic L5 learning path (structure and questions only, no explanations), linked to [concept-checking-questions.md](10-knowledge/english-teaching/concept-checking-questions.md), rendered [ielts-academic-fundamentals-learning-path.png](assets/ielts-academic-fundamentals-learning-path.png) at 300 DPI via `doc-diagrams`, created 4 checked official resource notes linked both ways ([ielts-scoring-in-detail-and-band-descriptors.md](50-resources/ielts-scoring-in-detail-and-band-descriptors.md), [ielts-academic-test-format.md](50-resources/ielts-academic-test-format.md), [ielts-academic-sample-test-questions.md](50-resources/ielts-academic-sample-test-questions.md), [cambridge-english-ielts-preparation.md](50-resources/cambridge-english-ielts-preparation.md)), and updated [ROADMAP.md](ROADMAP.md).
  - Created course [course.yml](40-courses/ielts-academic-fundamentals/course.yml) and authored Lesson 01 (`01-exam-architecture-scoring-updates`) via `kb-lesson-author`: [lesson.md](40-courses/ielts-academic-fundamentals/01-exam-architecture-scoring-updates/lesson.md), 8-question [quiz.yml](40-courses/ielts-academic-fundamentals/01-exam-architecture-scoring-updates/quiz.yml) (evenly balanced single-choice keys `a`/`b`/`c`/`d`), and 300-DPI diagram [ielts-academic-fundamentals-01-scoring-architecture.png](assets/ielts-academic-fundamentals-01-scoring-architecture.png), linked both ways with the hub note. Kept Lesson 01 as an informational lesson (no `lab/` folder) per owner feedback.
  - Upgraded Course Studio for informational & non-SQL lessons: added [LessonSummaryRail.tsx](web/src/components/LessonSummaryRail.tsx) (sticky right-hand rail showing `Tóm tắt ý chính` from `## Tóm tắt`, clickable `Mục lục bài học`, and quick links to Quiz & Hub Note for lessons without a `lab/`), plus [TextLabPane.tsx](web/src/components/TextLabPane.tsx) + non-SQL `## Bài N` parsing in [build_site_data.py](scripts/build_site_data.py) for future applied non-SQL labs; [CourseStudioPage.tsx](web/src/pages/CourseStudioPage.tsx) now mounts `SqlLabPane` only when `lab.ext === 'sql'`, `TextLabPane` for other labs, and `LessonSummaryRail` when a lesson has no lab.
- **Why:** owner invoked `/learn ielts fundamentals` to systematize IELTS Academic from a C1 (~7.0) baseline toward a higher band and teaching capability (L5), then asked to run the lesson subagents to produce Lesson 01 for review before generating Lessons 02-07.
- **Verified:** all 4 official URLs verified with HTTP 200; both PNG diagrams visually inspected; all rounding, Writing 1/3-2/3 weighting, and 60-day OSR date arithmetic verified in Python; `kb-fact-checker` reported 0 wrong / 5 incomplete precision items (May 2023 Writing-only scope, Band 8 vs 9 exact wording, pre-2023 internal word-count penalty removal, Writing on Paper/OSR turnaround times, Band 0 definition) — all 5 fixed; `validate.py` and `build_site_data.py` pass with 0 errors and 0 warnings.
- **Open:** owner reviews Lesson 01 depth and style, then runs `/learn lesson ielts-academic-fundamentals 2` (or `all`) when ready; nothing committed yet.

### 2026-11-25: SQL for Analytics lessons 02 to 06 and the retail-banking capstone

- **Changed:**
  - Added lessons `02-aggregation-grain`, `03-joins-cardinality`, `04-ctes-subqueries-set-operations`, `05-window-functions-framing` and `06-analytics-lab-debugging` to `40-courses/sql-for-analytics/`. Each has `lesson.md`, a 6-task SQL lab and an 8-question `quiz.yml`; together they add 9 `doc-diagrams` PNGs in `assets/`. All five came from the `learn-lesson` workflow, which used an Opus author, a Sonnet fact-checker and one Opus revision each.
  - Added `07-capstone-retail-banking`, a 16-task project in six parts:
    - Data generation: `exercise.sql` generates the dataset with SQL and a deterministic hash, with no row dumps. It holds 6 branches, 486 customer profiles, 852 accounts, 9976 transaction records (70 of them on the cut-off day, so a `BETWEEN` date filter changes the answer), 135 loans and 1621 installments, plus planted defects: re-ingested transactions, duplicate profiles, dirty segments, core-balance mismatches and 5 anomalous ATM withdrawals.
    - Tasks: profiling, dedup and two-way reconciliation, deposit KPIs, cohort retention with `LAG` and dormant customers, DPD and PAR30, a window-frame anomaly check, and a branch summary built without fan-out.
    - Fact-check: `kb-fact-checker` ran on the capstone and its 14 points were fixed. The biggest was an anomaly the task could never flag.
  - Updated `course.yml` to 7 lessons with `estimated_hours` 22, and added links in the hub note's `related` and `## Liên quan`.
  - Rebalanced quiz answer letters in lessons 01 to 07. Before, most single-choice answers were `b`. The option texts were swapped, and the letter references inside each explanation were swapped with them.
  - `web/src/components/LabDataPanel.tsx`: a table with more than 200 rows now says it shows the first 200 rows of N, instead of claiming to show all of them.
- **Why:** the owner asked for lessons for the whole SQL hub note, verified against sources, plus a large final lab that simulates a bank analytics project.
- **Verified:**
  - Every lab was executed on `sqlite3 3.49` and each expected-result comment was compared row by row with the real output. Lesson SQL examples and trap claims were re-run, and every diagram was viewed.
  - All 58 lab solutions run from `kb-data.json`, as the web grader does. In the browser, grading capstone task 16 took about 250 ms, including the data generation.
  - `validate.py` passes and `npm run build` passes.
  - Not re-checked in Chrome after lessons 02 to 06 were added, because the dev server was stopped for low memory.
- **Open:**
  - `kb-data.json` grew from about 0.4 MB to 1.0 MB and is fetched whole at start, so consider lazy-loading lesson bodies.
  - The lesson-number badge comes from list position, so lesson ids must stay contiguous.
  - Nothing is committed yet.

### 2026-11-25: Lab tasks say what data, which table and what result

- **Changed:**
  - Rewrote the task briefs in the three SQL labs (`sql-for-analytics/01`, `sql-fundamentals/01` and `/02`). Each file now has a `Bối cảnh` paragraph, a `-- Bảng <name>:` line before every `CREATE TABLE` and a meaning comment on every column (units, allowed values, what `NULL` means). Each task uses labelled lines: `Tình huống`, `Bảng`, `Cột kết quả (đúng thứ tự)` with the formula of every computed column, `Điều kiện`, `Sắp xếp`, `Giới hạn`. Fundamentals tasks used to omit the output column names and the sort order that the grader checks. Data and solutions are unchanged.
  - [build_site_data.py](scripts/build_site_data.py) `parse_lab_docs` reads the context and the table and column comments into `intro` and `tableDocs`.
  - Web lab: the brief shows the labelled lines as rows, table names as buttons that open the new "Dữ liệu" tab ([LabDataPanel.tsx](web/src/components/LabDataPanel.tsx): context, every column with its meaning and type, and all rows on demand), and a "Kết quả đúng: N dòng, M cột (...)" line computed from the solution (`expectedShape` in `sqlGrader.ts`). The starter query opens on the task's table instead of the first table in the lab.
  - The lab tab scrolls as one column, so a long brief no longer squeezes the results away on short screens. Buddy is hidden in the studio below `lg`, where it covered the Run button. Code font ligatures are off, so `>=` and `<>` show as typed.
  - [kb-lesson-author](.agents/roles/kb-lesson-author.md) now requires this exercise format for SQL labs (synced).
- **Why:** the owner said the exercises did not say what the data was or which table to use, so nobody could start them.
- **Verified:** each lab executed in Python `sqlite3`: table data identical to HEAD, solutions return the same row counts as before (4, 5, 5, 7, 2, 5 / 6, 1, 1, 3, 2, 4 / 1, 4, 3, 3, 3, 1). `tsc -b`, `npm run build`, `validate.py` (0 errors, 0 warnings). Chrome at a 904px-wide window: tasks 1, 5, 6 of the analytics lab, task 3 of aggregation, the Dữ liệu tab and the table button.
- **Open:** lesson pages still describe the lab only as file links; consider a short "Dữ liệu của Lab" section in each `lesson.md`.

### 2026-11-25: Readable SQL lab brief and editor

- **Changed:**
  - Added [LabTaskPrompt.tsx](web/src/components/LabTaskPrompt.tsx). The lab task used to show the raw, hard-wrapped SQL comment in a small 12-13px box. It now shows a title row ("Bài N" plus the topic from the parentheses), one row per requirement (sentences split), nested and numbered sub-items, a query quoted in the brief as a code block, column and table names (from the live schema), quoted values and SQL keywords as code, and Vietnamese words in capitals (KHÔNG, ĐỒNG THỜI) in bold. The exercise files are unchanged; this is display only.
  - SQL editor text is 15px with 1.7 line height; default editor height is 240px (was 185px; a saved height still wins); exercise pills are larger.
- **Why:** the owner said the code area was too small, the text hard to read, and the task statement unclear.
- **Verified:** `tsc -b`, `npm run build`, `validate.py`; Chrome at 1440px on Lesson 01 tasks 1, 4, 5 and 6 (nested list, numbered conditions, quoted query) in light and dark.
- **Open:** none new.

### 2026-11-25: Spacing audit across web pages

- **Changed:**
  - Removed all 39 `m-0` utilities from `web/src`. In Tailwind v4, `space-y-*` puts its margin on children through `:where(...)`, which has zero specificity, so any `m-0` on a child cancelled the stack spacing. That is why titles sat directly on top of their badges or descriptions (for example the note title and its badge row in the reader). Preflight already resets margins, so `m-0` was redundant.
  - Widened title-to-text spacing on page headers, course and lesson rows, dashboard cards, list rows, related-note lists and the grading panel; the reader header uses `space-y-4`.
  - [Badges.tsx](web/src/components/Badges.tsx): every metadata badge now has the same height (`h-6`), border and pill shape, instead of mixed square and round badges of different heights.
  - Note cards keep their footer on one line (tags truncate), and the hidden-tag count is correct (it said "+2" for 5 tags with 2 shown).
  - Callouts (`blockquote`) have even inner padding; the lab task prompt uses 13px text with more line height.
- **Why:** the owner pointed out that the spacing still felt cramped and asked for a full review.
- **Verified:** `tsc -b`, `npm run build`, `validate.py` (0 errors, 0 warnings); an in-page script that lists vertically stacked text blocks closer than 6px on the dashboard and courses pages; screenshots of reader, dashboard, courses, notes, graph inspector and studio at 1440px. Learning progress in the browser was unchanged.
- **Open:** none new.

### 2026-11-25: Page layouts (web plan phase 2)

- **Changed:**
  - Added [progress.ts](web/src/lib/progress.ts) (`lessonStats`, `courseStats`, `pickNextStep`). "Học tiếp" used to be hard-coded to SQL for Analytics Lesson 01, and course cards always opened the first lesson; both now open the first unfinished lesson of a started course, then the roadmap course.
  - Rebuilt [DashboardPage.tsx](web/src/pages/DashboardPage.tsx): a "continue" card naming the next lesson with its lab and quiz status, one compact progress card instead of 4 big zero tiles, a "next question to distill" card taken from the roadmap hub note, and the plan. The domain grid was dropped (the sidebar already lists domains).
  - [SectionListPage.tsx](web/src/pages/SectionListPage.tsx): sticky filter bar, grid/list toggle (saved per browser), result count.
  - Course Studio: the split ratio is saved per browser; the SQL editor height can be dragged (or changed with arrow keys on the handle, saved per browser); lab exercise pills show solved, last run failed or not done; below `lg` the studio shows one pane at a time with "Bài giảng & Quiz" and "SQL Lab" tabs.
  - Added [NoteToc.tsx](web/src/components/NoteToc.tsx): the reader TOC highlights the section in view and scrolls smoothly.
  - Mobile: lab sub-tabs no longer wrap, the DB status shows as a dot, and Buddy uses the compact sprite under 640px.
- **Why:** phase 2 of the web plan; the owner asked to go ahead with the layout work.
- **Verified:** `tsc -b`, `npm run build`, `validate.py` (0 errors, 0 warnings); Chrome at 1440px (dashboard, list view, sticky filters, TOC highlight, lab stepper and editor handle) and at 390px inside same-origin iframes (dashboard, mobile drawer, studio pane tabs). The test view setting was removed from the browser afterwards; learning progress was not touched.
- **Open:** phase 3 (content); consider code-splitting the 1.3 MB bundle.

### 2026-11-25: SQL lab auto-grading and lesson/graph fixes (web plan phase 1C)

- **Changed:**
  - Added [sqlGrader.ts](web/src/lib/sqlGrader.ts): each run of the learner's SQL is graded against `solutions[i]` on two fresh copies of the lab DB (last result set; values compared with float rounding; row order checked only when the solution has a top-level `ORDER BY`). [SqlLabPane.tsx](web/src/components/SqlLabPane.tsx) shows a pass/fail/skip panel, marks the exercise solved on a pass, and Buddy only praises a real match. The old button is now a dashed "Tự đánh dấu" for cases the grader cannot handle. Schema peeks and "Chạy thử" of the solution are not graded.
  - Fixed a lab bug: the reset effect depended on the `schemas` array, which is replaced on every run, so the solution panel closed right after "Chạy thử" (and would have wiped the grade).
  - [MarkdownView.tsx](web/src/components/MarkdownView.tsx): tables are wrapped in a scrolling `.kb-table-wrap` (the lesson pane no longer scrolls sideways); images are capped at `70vh` (the existing lightbox still opens them full size); owner sections that hold only a template comment show a dashed "Chưa viết" placeholder with the template prompt (UI only, files unchanged).
  - [CourseStudioPage.tsx](web/src/pages/CourseStudioPage.tsx): the lesson and quiz tabs keep separate scroll positions, so the quiz opens at question 1.
  - [VerzolBuddy.tsx](web/src/components/VerzolBuddy.tsx): in Course Studio on desktop, Buddy shrinks and docks in the empty part of the sidebar rail, without patrolling, so it covers neither the lesson nor the SQL results.
  - [KnowledgeGraphPage.tsx](web/src/pages/KnowledgeGraphPage.tsx): stronger repulsion, a label-collision pass after the force layout, shorter labels with the full name on hover, and a halo behind labels.
- **Why:** phase 1C of the web plan agreed with the owner.
- **Verified:** `tsc -b`, `npm run build`, `validate.py` (0 errors, 0 warnings); in Chrome at 1440px: Lesson 01 Bài 1 without a tie-breaker fails ("Dòng 4 ... không có trong kết quả đáp án"), with `order_id DESC` passes and marks 1/6; no horizontal overflow in the lesson pane (7 wrapped tables); quiz/lesson scroll positions (2500 to 0 and back); hub note placeholder; graph labels no longer overlap. The test progress written to the browser was reset to empty afterwards.
- **Open:** the mobile drawer is still unchecked in a real narrow viewport; phase 2 (layout) and phase 3 (content); the JS bundle is 1.3 MB.

### 2026-11-25: Collapsible sidebar rail and themed dropdowns (web plan phase 1A/1B)

- **Changed:**
  - Added [taxonomy.ts](web/src/lib/taxonomy.ts) as the single source for domain, note type and status labels and colours; [Badges.tsx](web/src/components/Badges.tsx), the filters and the graph now read from it (the domain list had been hard-coded in 3 places and had drifted).
  - Added Radix-based UI primitives in [web/src/components/ui/](web/src/components/ui/): `Select` (colour dots, counts, check mark, keyboard, dark mode), `Menu` and `Tooltip`, plus [LessonPicker.tsx](web/src/components/LessonPicker.tsx) for the Course Studio header (number, title, lab progress, done state). All 5 native `<select>` elements are gone.
  - Added [SideRail.tsx](web/src/components/SideRail.tsx): the sidebar collapses to a 64px icon rail (toggle button or `Ctrl+B`, saved in `localStorage` key `vk-rail-collapsed`, expanded by default), with tooltips, an active tile, and flyout menus for domains and bookmarks. Course Studio now shows the rail (collapsed by default, not saved) instead of hiding the sidebar; its duplicate search and theme buttons show only on mobile.
  - Knowledge graph: glossary nodes are rose instead of the same green as lessons; the legend uses Vietnamese labels and lists only types present.
- **Why:** the owner asked for an icon rail like a reference screenshot, expanded by default and collapsible by hand, and for a review of dropdown design; native selects ignored the theme and dark mode. Radix was chosen over hand-written popovers for keyboard and ARIA handling.
- **Verified:** `tsc -b`, `npm run build`, `validate.py` (0 errors, 0 warnings); Chrome at 1440px: dropdown, rail collapse and tooltip, domain flyout, lesson picker, light and dark mode, graph colours. Mobile drawer not checked in a real narrow viewport (window would not resize).
- **Open:** phase 1C fixes from the plan (lab auto-grading, table overflow in lessons, graph label overlap, Buddy covering SQL results, quiz scroll reset, empty owner sections, tall diagrams); check the mobile drawer; the JS bundle is 1.3 MB (sql.js and CodeMirror), consider code-splitting the Studio.

### 2026-11-24: Custom Verzol Neo-Pop SVG icon pack (`VerzolIcons.tsx`)

- **Changed:**
  - Authored a 20-icon bespoke multi-layer SVG component library in [VerzolIcons.tsx](web/src/components/VerzolIcons.tsx) styled directly after the Verzol mascot's chunky Navy Ink (`#0B2240`) contour, Cobalt Fur (`#2255C4`), Salmon-Peach Ear (`#FF9B85`), Ice-Blue Tie (`#8EE0FF`) and cel-shaded highlights (e.g., Corgi-eared compass & graduation cap, paw-embossed notebook, striped-tie briefcase, computer-mouse book stack, A-Z glossary tag, constellation graph, plump bone, dual-tone streak flame, SQL cylinder `>_`, ear stopwatch, quiz lightning bubble).
  - Replaced `lucide-react` navigation, hero, KPI stat, Buddy Hub, Command Palette and course/note badges across [AppShell.tsx](web/src/components/AppShell.tsx), [DashboardPage.tsx](web/src/pages/DashboardPage.tsx), [CoursesPage.tsx](web/src/pages/CoursesPage.tsx), [SectionListPage.tsx](web/src/pages/SectionListPage.tsx), [VerzolBuddy.tsx](web/src/components/VerzolBuddy.tsx), [CommandPalette.tsx](web/src/components/CommandPalette.tsx), [QuizPanel.tsx](web/src/components/QuizPanel.tsx), [CourseStudioPage.tsx](web/src/pages/CourseStudioPage.tsx), [NoteReaderPage.tsx](web/src/pages/NoteReaderPage.tsx), [KnowledgeGraphPage.tsx](web/src/pages/KnowledgeGraphPage.tsx), [SqlLabPane.tsx](web/src/components/SqlLabPane.tsx) and [index.css](web/src/index.css).
  - Re-aligned widescreen desktop containers (`max-w-[1660px]`), tightened `w-60` sidebar and hero vertical rhythm, converted the 4 KPI tiles to horizontal progress cards (`Lab 0/18`), balanced the 12-column Dashboard grid (Courses + Recent Notes on left, Quarterly Plan + Domain breakdown on right), and switched `SectionListPage` / `CoursesPage` to multi-column responsive grids so 1920×1080 monitors have zero wasted side margins or empty card voids.
- **Why:** the owner asked to replace generic thin `lucide-react` strokes with an original custom icon set tailored to Verzol's Neo-Pop character style.
- **Verified:** `npm run build` (`tsc -b && vite build`), `validate.py` (0 errors, 0 warnings), and Playwright visual inspection in both Light and Dark modes.
- **Open:** commit and push when ready; author Lessons 02–06 of `sql-for-analytics` when ready.

### 2026-11-24: Bold outer type scale, dynamic motion, and concise Vietnamese microcopy in web/

- **Changed:**
  - Ran a UX, typography scale and microcopy audit subagent across `web/src/` and applied its two-zone specification: wider `w-68` sidebar with `15px` nav items in [AppShell.tsx](web/src/components/AppShell.tsx), `30–36px` hero/stat typography and decluttered cards in [DashboardPage.tsx](web/src/pages/DashboardPage.tsx), [CoursesPage.tsx](web/src/pages/CoursesPage.tsx) (SVG circular progress ring + collapsible goals disclosure) and [SectionListPage.tsx](web/src/pages/SectionListPage.tsx), spring hover physics and staggered rise/mascot-float animations in [index.css](web/src/index.css), and comfortable `16.6px` editorial `.kb-prose` inside [NoteReaderPage.tsx](web/src/pages/NoteReaderPage.tsx) and [CourseStudioPage.tsx](web/src/pages/CourseStudioPage.tsx).
  - Rewrote all verbose Vietnamese UI copy, buttons and [VerzolBuddy.tsx](web/src/components/VerzolBuddy.tsx) / [SqlLabPane.tsx](web/src/components/SqlLabPane.tsx) / [QuizPanel.tsx](web/src/components/QuizPanel.tsx) bubbles to concise, natural phrasing (10–16 words max per bubble) while keeping 100% of lesson and note detail untouched.
- **Why:** the owner noted that outer pages were too small (`11–12px`), cramped and wordy, and wanted bold, dynamic outer pages with short copy while keeping full technical detail inside lessons.
- **Verified:** `validate.py` (0 errors, 0 warnings), `npm run build` (`tsc -b && vite build`), and Playwright visual inspection across Dashboard, Courses, Section Browser and Course Studio.
- **Open:** commit and push when ready; author Lessons 02–06 of `sql-for-analytics` when ready.

### 2026-11-24: Verzol Cobalt & Peach Neo-Pop theme + living Verzol Buddy study companion

- **Changed:**
  - Updated [build_site_data.py](scripts/build_site_data.py) and [.gitignore](.gitignore) to sync the lightweight Verzol runtime mascot assets from `assets/final/` (`animations/*.webp`, `avatars/*.png`, `mascot/*.png`, `talk/base-*.png`) into `web/public/verzol/`.
  - Styled [web/](web/) around Verzol's Cobalt Fur (`#1E4DB7`), Salmon-Peach Ear (`#FF9B85`), Ice-Blue Tie (`#88CCF9`) and Navy Ink (`#0B2240`) palette (`Plus Jakarta Sans` headings, tactile Neo-Pop cards and buttons, diagonal tie-stripe ribbons, Verzol hero banner and empty states) while keeping Markdown reading and CodeMirror SQL areas clean.
  - Added [VerzolBuddy.tsx](web/src/components/VerzolBuddy.tsx) and reactive buddy hooks in [AppContext.tsx](web/src/context/AppContext.tsx), [SqlLabPane.tsx](web/src/components/SqlLabPane.tsx) and [QuizPanel.tsx](web/src/components/QuizPanel.tsx): uses all 11 `.webp` animations (mouse-chomping `running` while typing SQL, context-aware SQL pitfall sniffer for `= NULL` / `WHERE` alias / `CASE` without `ELSE` / `LIMIT` without `ORDER BY`, `jumping`/`review` on wins, `sleeping` after 90s idle, bottom-edge patrol walks), Daily Streak & Bones rewards, a 25-minute Pomodoro timer, and a 15-second random Pop-Quiz mode.
- **Why:** the owner provided the Verzol character asset pack in `assets/final/` and asked for a creative mascot-themed UI and an active study-accountability companion bot.
- **Verified:** `validate.py` (0 errors, 0 warnings), `npm run build` (`tsc -b && vite build`), and Playwright visual + interactive checks on `http://127.0.0.1:5173/`.
- **Open:** commit and push when ready; author Lessons 02–06 of `sql-for-analytics` when ready.

### 2026-11-24: Replaced Quarto with custom Vite + React + TypeScript learning platform (web/)

- **Changed:**
  - Created [build_site_data.py](scripts/build_site_data.py) (reusing `kb_common.py`) to compile notes, courses, quizzes, SQL labs, backlinks, `ROADMAP.md` and Knowledge Graph data into `web/public/kb-data.json` and sync `assets/`.
  - Built [web/](web/) (Vite 6 + React 18 + TypeScript + Tailwind CSS v4 + CodeMirror 6 + bundled offline `sql.js` WebAssembly): Dashboard, resizable split-pane Course Studio (SQL IDE with live schema explorer, per-exercise drafts, solution viewer and interactive Quiz), Knowledge Reader (hover link previews, sticky TOC, `vi`/`en` switcher, interactive hub-note checklists, backlinks), `Ctrl+K` Command Palette, Dark/Light mode, `localStorage` progress export/import, and an interactive force-directed Knowledge Graph.
  - Deleted Quarto files (`_quarto.yml`, `styles.css`, `index.qmd`, `*/index.qmd`, `scripts/build_listings.py`, `scripts/course-web.html`, `_site/`) and updated [publish.yml](.github/workflows/publish.yml), [.gitignore](.gitignore), [README.md](README.md), [CONVENTIONS.md](CONVENTIONS.md), [AGENTS.md](AGENTS.md) and [scripts/README.md](scripts/README.md).
- **Why:** the owner wanted a modern custom application frontend (Linear / DataCamp style) replacing Quarto completely, while keeping every Markdown note, YAML quiz and Obsidian workflow untouched.
- **Verified:** `validate.py` (0 errors, 0 warnings), `test_audit_tools.py` (7/7 OK), `build_site_data.py`, `npm run build` (`tsc -b && vite build`, including `GITHUB_PAGES=true` subpath build and `404.html` SPA fallback), and browser checks across Dashboard, Split-Pane SQL Studio, Knowledge Reader and Knowledge Graph.
- **Open:** commit and push to `main` when ready to deploy the new SPA to GitHub Pages; generate Lessons 02–06 of `sql-for-analytics` when ready.

### 2026-11-24: SQL for Analytics Lesson 01 + interactive web SQL lab and quiz

- **Changed:**
  - Authored Lesson 01 of [course.yml](40-courses/sql-for-analytics/course.yml): [lesson.md](40-courses/sql-for-analytics/01-select-filtering-null-logic/lesson.md), [exercise.sql](40-courses/sql-for-analytics/01-select-filtering-null-logic/lab/exercise.sql), [solution.sql](40-courses/sql-for-analytics/01-select-filtering-null-logic/lab/solution.sql) and [quiz.yml](40-courses/sql-for-analytics/01-select-filtering-null-logic/quiz.yml), plus 300-DPI diagrams [sql-for-analytics-01-logical-order.png](assets/sql-for-analytics-01-logical-order.png) and [sql-for-analytics-01-three-valued-logic.png](assets/sql-for-analytics-01-three-valued-logic.png), linked both ways with [sql-for-analytics.md](10-knowledge/data-engineering/sql-for-analytics.md).
  - Added an interactive web study layer for Quarto course pages: [build_listings.py](scripts/build_listings.py) compiles each `quiz.yml` to a gitignored `quiz.json`, and [course-web.html](scripts/course-web.html) (wired via [_quarto.yml](_quarto.yml) and styled in [styles.css](styles.css)) mounts an in-browser SQLite (`sql.js` WebAssembly) lab playground preloaded with `lab/exercise.sql` plus an interactive quiz widget on every `40-courses/*/*/lesson.html` page.
- **Why:** the owner asked to test the new `/learn lesson` mode on `sql-for-analytics` and study directly in the web browser rather than switching to the terminal for SQLite and `quiz.py`.
- **Verified:** all 6 lab solutions and 3 inline examples executed against Python `sqlite3 3.49.1` and matched expected row counts and values; `kb-fact-checker` caught 2 errors (`0 BETWEEN 1 AND NULL` is `FALSE`, and the PostgreSQL `functions-conditional.html` URL) and 4 dialect caveats (`ORDER BY` standalone alias rule, alias shadowing in `WHERE`, `NULLIF` vs `inf` in DuckDB, and default `\` escape in PostgreSQL `LIKE`), all fixed in `lesson.md`. `validate.py` passes with 0 errors and `quarto render` builds cleanly.
- **Open:** owner studies Lesson 01 on the web, distills Subtopic 1 into [sql-for-analytics.md](10-knowledge/data-engineering/sql-for-analytics.md), then runs `/learn lesson sql-for-analytics 2` (or `all`) when ready.

### 2026-11-24: /learn upgraded with lesson and study modes, kb-lesson-author, and two-zone rule

- **Changed:**
  - Added two modes to [.agents/skills/learn/](.agents/skills/learn/SKILL.md): [lesson.md](.agents/skills/learn/references/lesson.md) (`/learn lesson <topic> [n | all]`, generating verified study lessons, diagrams, runnable labs and 5–8 question `quiz.yml` files in `40-courses/`, starting with Lesson 1 for review) and [study.md](.agents/skills/learn/references/study.md) (`/learn study <topic> [n]`, interactive 1-on-1 tutoring in chat with `doc-diagrams` visuals and a closing distill prompt into `10-knowledge/`).
  - Added the 5th sub-agent role [kb-lesson-author.md](.agents/roles/kb-lesson-author.md) (`tier: planning`), expanded [kb-fact-checker.md](.agents/roles/kb-fact-checker.md) to verify authored `40-courses/` lessons/labs/quizzes as well as owner notes, updated [kb-examiner.md](.agents/roles/kb-examiner.md) so audits never read `40-courses/`, added the Claude Code workflow [learn-lesson.js](.claude/workflows/learn-lesson.js), and synced `.claude/` and `.agents/agents/` via `sync_agents.py`.
  - Updated [AGENTS.md](AGENTS.md), [GEMINI.md](GEMINI.md), [CLAUDE.md](CLAUDE.md), [CONVENTIONS.md](CONVENTIONS.md), [40-courses/README.md](40-courses/README.md), [README.md](README.md), [_quarto.yml](_quarto.yml) (`40-courses/**/lab/*`) and [new_note.py](scripts/new_note.py) (`HEADINGS_EN`).
- **Why:** after creating the `sql-for-analytics` hub note, the owner asked for AI-generated lessons from the skill and chose to upgrade `/learn` with two distinct zones: `10-knowledge/` stays strictly in the owner's own words, while `40-courses/` holds structured curricula authored from confirmed sources, verified by local code/SQL execution and `kb-fact-checker` cross-checks, alongside interactive `study` coaching in chat.
- **Verified:** `sync_agents.py`, `validate.py` (0 errors, 0 warnings) and `test_audit_tools.py` (7 unit tests pass).
- **Open:** run `/learn lesson sql-for-analytics` to generate Lesson 1 (`01-...`) and verify the authoring + SQL execution + fact-check pipeline on a real subtopic.

### 2026-11-24: First real /learn run in Antigravity CLI — SQL for analytics

- **Changed:**
  - Created seed hub note [sql-for-analytics.md](10-knowledge/data-engineering/sql-for-analytics.md) with a 6-subtopic path covering SQL fundamentals (`SELECT`, three-valued `NULL` logic, `GROUP BY`/`HAVING`, table grain) through multi-table `JOIN`s, `CTE`s/set operations, window functions/framing, and a hands-on analytics & query-debugging lab (structure and questions only, no explanations).
  - Rendered and embedded [sql-for-analytics-learning-path.png](assets/sql-for-analytics-learning-path.png) at 300 DPI via `doc-diagrams` (`render_mermaid.py`).
  - Created 4 checked resource notes linked both ways: [mode-sql-tutorial.md](50-resources/mode-sql-tutorial.md), [postgresql-documentation-the-sql-language.md](50-resources/postgresql-documentation-the-sql-language.md), [duckdb-sql-documentation.md](50-resources/duckdb-sql-documentation.md) and [use-the-index-luke.md](50-resources/use-the-index-luke.md).
  - Added the `2026-Q4` goal and active study link to [ROADMAP.md](ROADMAP.md).
- **Why:** first real topic planned with `/learn` in Antigravity CLI (Gemini 4 Carbon). After reviewing the initial analytical-only draft, the owner asked to include SQL fundamentals as well in one end-to-end SQL for analytics path.
- **Verified:** all 4 `kb-*` subagents registered in Antigravity, `.agents/skills/learn/SKILL.md` was discovered directly, and `AGENTS.md` plus `GEMINI.md` loaded without duplication. Note: `/learn` also triggers Antigravity's built-in `/learn` slash-command hint, though `AGENTS.md` steers `/learn <topic>` to the repo skill; and the subagent runtime exposed `search_web` without a direct URL page reader, so the main session verified all 4 resource URLs (`HTTP 200`) before creating resource notes. `validate.py` passes with 0 errors and `quarto render` builds cleanly.
- **Open:** work through Subtopics 1–6 in [sql-for-analytics.md](10-knowledge/data-engineering/sql-for-analytics.md), then run `/learn audit sql-for-analytics`.

### 2026-11-24: Antigravity CLI replaces the Gemini CLI target

- **Changed:**
  - In `.agents/targets.yml`, the `gemini` target (`.gemini/agents/`) is replaced by `antigravity`. Agent files are now generated in `.agents/agents/kb-*.md` with `subagent: true`, tools `view_file`, `grep_search`, `search_web` and `read_url_content`, and `model: inherit` (planning) or `flash` (routine).
  - `sync_agents.py` gained the `antigravity` format, and a capability mapped to `null` is now left out. The `.gemini/` folder was deleted.
  - `GEMINI.md` no longer imports AGENTS.md, because Antigravity reads both files.
  - Updated `orchestration.md`, SKILL.md, audit.md, AGENTS.md, the README and `scripts/README.md`.
- **Why:** the owner's model picker shows Gemini 4 Neon, Carbon, Argon and Hydrogen, plus Orchestrator. That picker belongs to Antigravity CLI, which serves the Pro plan. Gemini CLI does not serve personal plans any more. In the previous session "Carbon, Neon" were mistaken for other agents; they are Gemini 4 models.
- **Verified:** sync, `validate.py`, the unit tests and `quarto render`. Antigravity itself was not run.
- **Open:** first run in agy. Check `/agents`, and check the glob tool name, which would restore the `find` capability.

### 2026-11-24: /learn for several AI agents (Claude Code, Gemini CLI, AGENTS.md tools)

- **Changed:**
  - Moved the skill to `.agents/skills/learn/` and the 4 sub-agents to `.agents/roles/`. Each role now has a `tier` and a list of `capabilities` instead of a model and tool names.
  - Added `.agents/targets.yml`, which maps each tier to a model and each capability to a tool name, for Claude and for Gemini. Added `scripts/sync_agents.py`, which generates the tool-specific files, and `validate.py` now fails when they drift.
  - Added `scripts/audit_tools.py` (coverage, disputes, finalize) with unit tests, which CI also runs. `learn-audit-grade.js` now returns the raw gradings and `finalize` computes the levels.
  - Added `references/orchestration.md`, which describes three levels: saved workflows, subagents, or a single agent playing the roles. Rewrote the skill text so it no longer assumes Claude Code.
  - Moved the project rules from `CLAUDE.md` into `AGENTS.md`. `CLAUDE.md` and `GEMINI.md` now import it and add only tool-specific notes.
  - Updated the README (with a table of supported tools), `scripts/README.md`, `_quarto.yml` (excludes) and `publish.yml` (runs the tests).
- **Why:** the owner also uses Gemini and two other agents that read AGENTS.md, and wants to add more tools later.
  - The official Gemini CLI docs say it reads workspace skills from `.agents/skills/`, which takes precedence over `.gemini/skills/`, and subagents from `.gemini/agents/*.md`. The subagent fields are `name`, `description`, `kind`, `tools` as a list, `model`, `temperature`, `max_turns` and `timeout_mins`. Subagents can run in parallel but cannot call other subagents.
  - So the skill needs no Gemini copy. Only the roles are generated.
  - Moving the logic to Python means a level computed in one tool is identical in another.
- **Verified:**
  - 7 unit tests pass.
  - The mocked workflows still use 5, 5, 3 and 1 agents, with explicit models.
  - End to end, the mocked grade workflow output passed through `audit_tools.py finalize` gives the expected levels in full and quick mode.
  - A drift test in a scratch copy caught all three injected problems: a hand edit, a stray file, and a tier mapping changed without a sync.
  - `validate.py` passes and `quarto render` shows 0 warnings.
  - Gemini CLI itself was not run.
- **Open:** a first real run in Gemini CLI, and checking the Gemini model ids.

### 2026-11-24: Orchestration workflows for /learn, Opus for planning and Sonnet for routine work

- **Changed:** added 3 saved workflows in `.claude/workflows/`:
  - `learn-research`: 2 scouts, an Opus plan, a Sonnet critic, and an Opus revision only if needed (4 to 5 agents).
  - `learn-audit-prep`: two parallel chains. The question-bank chain runs an Opus examiner, a coverage check in code, a Sonnet critic, and at most 1 Opus revision. The fact-check chain runs a Sonnet fact-checker, then 1 Sonnet skeptic for all findings in one pass (4 to 5 agents).
  - `learn-audit-grade`: 2 Sonnet graders (1 in quick mode), agreement checked in code, an Opus adjudicator only for disputed answers, and the levels computed in code.

  `start.md` and `audit.md` now call the workflows and keep a direct Agent-tool fallback. SKILL.md has an Orchestration section, and the README and CLAUDE.md are updated.
- **Why:** the owner asked for an orchestrator. A workflow runs in the background and cannot talk to the owner, so the main session stays the conductor for the intake, the exam and the debrief. The workflows handle the fan-out and the cross-checks. Coverage counts and depth levels are computed in code rather than by an agent, so they are the same every run. The owner also asked for fewer agents, with Opus for planning and Sonnet for easy work. The first version used 8 to 15 agents per audit, and this one uses 5 to 7, or 4 to 5 for a quick audit. The changes: the two concept and pitfall scouts are merged into one; the bank gets at most 1 revision, after which coverage is re-checked in code; one batch skeptic replaces 2 skeptics per finding; and quick mode uses a single grader. The model is set in each agent's frontmatter and on every workflow call.
- **Verified:**
  - Ran all 3 scripts against mocked agents with a Node harness, which uses no tokens. Every agent call has an explicit model: the full grade runs 3 agents, quick grade 1, prep 5, research 5, which are the maximums with a revision. The grading picks the lower score on a 1-point difference, sends a 2-point dispute to the adjudicator, marks a misconception as not met, and marks an untested subtopic as not tested.
  - Prep detects the coverage gaps, then revises the bank until the coverage check and the critic are both clean.
  - The fact-check marks a finding the skeptic refutes as disputed, and keeps it.
  - Research revises once on a high-severity critique.
  - Claude Code lists the 3 workflows.
- **Open:** a first real run of the workflows. Their token cost and duration are not measured yet.

### 2026-11-24: /learn audit mode, research sub-agent, diagrams

- **Changed:** added audit mode ([references/audit.md](.claude/skills/learn/references/audit.md)) and shared diagram rules ([references/diagrams.md](.claude/skills/learn/references/diagrams.md)). Added 4 sub-agents in `.claude/agents/`: `kb-researcher`, `kb-examiner`, `kb-fact-checker` and `kb-grader`. Start mode now runs `kb-researcher` and adds a learning-path diagram to the hub note. Added `Kiểm tra hiểu biết` to the English heading map in `new_note.py`. Updated SKILL.md, the README and CLAUDE.md.
- **Why:** the owner wants to check whether they really understand a topic deeply, using sub-agents, being thorough, and using diagrams. Design decisions:
  - The examiner never sees the owner's notes, so the exam tests understanding rather than what is written down.
  - A separate grader scores from the transcript only, so the lenient interviewer does not mark its own exam.
  - There are no hints during the exam; all teaching happens in the debrief.
  - The owner rates their confidence before every answer, so high-confidence wrong answers show up as misconceptions.
  - The depth levels are L1 to L5 (recall, explain, apply, analyze, evaluate).
  - Answer keys stay in the scratchpad.
  - An audit can change `confidence`, never `status`.
- **Verified:** rendered a sample mastery map with the tone classes through doc-diagrams `render_mermaid.py` and looked at it; that is why maps with more than 4 subtopics now use `flowchart TB`. `validate.py` passes. `quarto render` does not publish `.claude/`. The sub-agents have not been run on a real topic yet.
- **Open:** a first real audit.

### 2026-11-24: First deploy, /learn skill (start mode)

- **Changed:** pushed `main`. Added the `/learn` skill ([SKILL.md](.claude/skills/learn/SKILL.md), [references/start.md](.claude/skills/learn/references/start.md)). Added the new hub-note headings (`Vì sao học`, `Lộ trình học`, `Thuật ngữ cần nắm`) to the heading map in `new_note.py` so `--translate` turns them into English. Added the skill to the README, CLAUDE.md and the `_quarto.yml` exclusions.
- **Why:** the first deploy failed with a 404 because Pages was not enabled yet. The build had passed, so re-running only the deploy job fixed it. The owner wants one command for starting a new topic. Their choices: the skill lives in the repo, it is called `/learn`, version 1 has only start mode, and Claude writes the outline and questions while the owner writes the explanations.
- **Verified:** the re-run deploy succeeded, and the home page, a section page, the English note and a diagram all return 200. I ran the start flow by hand in a scratch copy (a hub note with sections, a resource note linked both ways, then `--translate`), and `validate.py` passes at each step. `quarto render` does not publish `.claude/`.
- **Open:** the other modes, and a first real run of `/learn`.

### 2026-11-23: Quarto installed, site render fixed, worklog added (599d9f5)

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
