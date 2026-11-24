---
name: learn
description: "Plan, author lessons, study interactively, and audit learning in the verzol knowledge base. Start mode researches a new topic, interviews the owner, and writes a seed hub note (structure and questions only) plus resource notes and a ROADMAP goal. Lesson mode authors verified 40-courses/ lessons from a hub note's subtopics and checked sources, with doc-diagrams visuals, locally executed labs, quiz.yml, and kb-fact-checker verification. Study mode tutors one subtopic interactively in chat and guides the owner to distill takeaways into 10-knowledge/. Audit mode tests how deeply the owner really understands a topic with an independent examiner, fact-checker and grader, diagram questions, confidence calibration and a mastery-map diagram. Use for /learn <topic>, /learn lesson <topic>, /learn study <topic>, /learn audit <topic>, muốn học X, gen bài học, dạy mình bài X, audit kiến thức, kiểm tra xem tôi hiểu sâu chưa."
---
<!-- Generated from .agents/skills/learn/SKILL.md by scripts/sync_agents.py. Edit the source, not this file. -->

# /learn

Covers the full learning loop around a topic: plan it (`start`), generate verified study lessons and labs (`lesson`), study interactively (`study`), and verify real depth (`audit`). It follows [CONVENTIONS.md](../../../CONVENTIONS.md), creates notes with `scripts/new_note.py`, and validates everything with `scripts/validate.py`.

## Modes

| Input | Mode | Procedure |
|---|---|---|
| `/learn <topic>`, "I want to learn X", "muốn học X" | **start** | [references/start.md](references/start.md) |
| `/learn lesson <topic> [n \| all]`, "gen bài học", "tạo bài học cho X" | **lesson** | [references/lesson.md](references/lesson.md) |
| `/learn study <topic> [n]`, "dạy mình bài X", "học tương tác subtopic n" | **study** | [references/study.md](references/study.md) |
| `/learn audit <topic or note>`, "audit kiến thức", "kiểm tra tôi hiểu sâu chưa" | **audit** | [references/audit.md](references/audit.md) |
| `/learn til: ...`, `/learn distill <note>`, `/learn review` | capture, distill, review | Not built yet. Say so in one line, then help with the existing tools: `new_note.py finding`, CONVENTIONS.md sections 4, 5 and 7, `quiz.py` |

With no topic given, ask what the owner wants to learn, study, generate a lesson for, or audit. Every mode uses diagrams: read [references/diagrams.md](references/diagrams.md) before rendering.

## Orchestration and roles

The main session (you) is the conductor. It runs everything that needs the owner or local execution: intake, interactive study, live code/SQL execution checks, the oral exam, the debrief, and writing into the repo. Background steps go to five roles, defined once in `.agents/roles/`:

| Role | Tier | Mode | Job |
|---|---|---|---|
| `kb-researcher` | planning | start | Checked sources, prerequisites, concept map, learning path, misconceptions, Mermaid for the path |
| `kb-lesson-author` | planning | lesson | Verified `40-courses/` lesson (`lesson.md`, Mermaid diagrams, runnable `lab/`, `quiz.yml`) from checked sources |
| `kb-examiner` | planning | audit | Question bank across L1 to L5 with diagram questions and an answer key, built **without** reading `10-knowledge/` or `40-courses/` |
| `kb-fact-checker` | routine | lesson, study, audit | Checks `10-knowledge/` notes or `40-courses/` lessons, labs and quizzes against sources |
| `kb-grader` | routine | audit | Independent scoring of the exam transcript |

How to run them depends on your tool. Read [references/orchestration.md](references/orchestration.md): saved workflows in Claude Code, subagents in Claude Code and Antigravity CLI, or playing the roles yourself in a tool without subagents. Deterministic audit calculations (question-bank coverage, grade disputes, depth levels, suggested confidence) always run through `python scripts/audit_tools.py`.

## Rules that apply in every mode

- **Two distinct zones (`10-knowledge/` vs `40-courses/`):**
  - **`10-knowledge/`, `20-findings/`, `30-experience/`, `60-glossary/` belong to the owner's own words.** Agents write only structure, questions, key terms, links, diagrams of structure, and audit results here — never definitions, explanations or answers, even if asked to "just draft it". Distilling in their own words is how understanding sticks.
  - **`40-courses/` is the structured curriculum and lab bench.** In `lesson` mode, AI may author full lessons (`lesson.md`), runnable labs (`lab/exercise.*` + `lab/solution.*`) and YAML quizzes (`quiz.yml`) from confirmed sources, **only** if every code/SQL lab is executed and verified locally and cross-checked by `kb-fact-checker`.
  - Explaining in the chat (`study` mode and `audit` debrief) is always encouraged.
- **Sources are real.** Only sources the owner gives, or ones actually opened and verified. Suggestions that were not opened are marked "not checked yet", and a resource note is created only after the owner confirms the source.
- **Audit answer keys never enter the repo.** Audit question banks, reference diagrams and transcripts stay in a temporary scratchpad folder outside the repo. (`40-courses/` lab solutions and `quiz.yml` do live in `40-courses/`, and `kb-examiner` never reads `40-courses/` when building an audit.)
- **The repo is public.** Keep purposes and lab datasets generic and anonymized: no employer, client, internal project or personal career details. Never invent personal experiences.
- **The structure is fixed.** Knowledge notes go into one of the 4 domain folders. If a topic fits none of them, stop and ask.
- **Language.** Notes and lessons are in Vietnamese with English technical terms. Diagram labels are in English. Talk to the owner in the language they write in.
- **Finish every session the same way:** run `python scripts/validate.py` until it passes, add a [WORKLOG.md](../../../WORKLOG.md) entry when repo files changed, and do not commit or push unless the owner asks.
