<!-- Generated from .agents/skills/learn/references/orchestration.md by scripts/sync_agents.py. Edit the source, not this file. -->

# Orchestration: how to run the roles in your tool

The procedures in `start.md`, `lesson.md`, `study.md` and `audit.md` name **steps** (Research, Lesson, Prepare, Grade) and **roles** (`kb-researcher`, `kb-lesson-author`, `kb-examiner`, `kb-fact-checker`, `kb-grader`). This file says how to run them in whatever tool you are. Pick the highest level your tool supports.

The main session is always the conductor: it runs everything that needs the owner or local execution (intake, interactive study, live lab/code execution checks, diagram rendering, the oral exam, the debrief, writing into the repo). Roles never edit the repo, and roles cannot launch other roles.

## Roles and tiers

The roles are defined once in `.agents/roles/`, and `scripts/sync_agents.py` turns them into each tool's subagent format with the model mapped from their tier (`.agents/targets.yml`):

| Role | Tier | Claude Code | Antigravity CLI |
|---|---|---|---|
| `kb-researcher` | planning | Opus | the session model (`inherit`): pick Gemini 4 Carbon |
| `kb-lesson-author` | planning | Opus | the session model (`inherit`): pick Gemini 4 Carbon |
| `kb-examiner` | planning | Opus | the session model (`inherit`): pick Gemini 4 Carbon |
| `kb-fact-checker` | routine | Sonnet | `flash` (Gemini 4 Hydrogen) |
| `kb-grader` | routine | Sonnet | `flash` (Gemini 4 Hydrogen) |

Helper tasks that have no role file (scouts, critics, the skeptic) use the routine tier. An adjudicator is a `kb-grader` on the planning tier when your tool lets you choose the model per call, and on its default tier otherwise.

## Level A: saved workflows (Claude Code)

Claude Code runs the background steps as saved workflows in `.claude/workflows/`, through the Workflow tool (`name` plus `args`). They fan out in parallel, check coverage in code, and retry once.

| Step | Workflow | Returns |
|---|---|---|
| Research | `learn-research` | `sources`, `map`, `plan`, `critique` |
| Lesson | `learn-lesson` | `lesson` (`lesson_md`, `diagrams`, `exercise_code`, `solution_code`, `quiz_yml`), `fact_check`, `revised` |
| Prepare | `learn-audit-prep` | `questions` (bank, coverage gaps), `facts` |
| Grade | `learn-audit-grade` | the raw gradings, `disputed`, `adjudicated` |

After **Lesson**, the main session still runs the mandatory live execution check (`lesson.md` step 4), renders diagrams (`doc-diagrams`), writes the files and runs `validate.py`. After **Grade**, always run `python scripts/audit_tools.py finalize ...`, as described in `audit.md`.

## Level B: subagents (Claude Code without workflows, Antigravity CLI)

Delegate each role to the subagent of the same name.

- Claude Code: use the Agent tool with `subagent_type: "kb-examiner"` (or `"kb-lesson-author"`, etc.).
- Antigravity CLI: invoke the matching `kb-*` subagent (listed in `/agents`). Antigravity agent files cannot name a model, so the planning roles run on the session model: before `/learn`, pick **Gemini 4 Carbon** in `/model`, not Orchestrator. The routine roles run on `flash`.

Launch independent roles together so they run in parallel. Subagents start without this conversation, so put everything they need in the prompt: topic, subtopics, target level, sources, file paths, and shared lab schemas.

| Step | What to run |
|---|---|
| Research | 1 `kb-researcher` |
| Lesson | 1 `kb-lesson-author` per lesson in scope (in parallel when generating multiple lessons). Main session executes the lab locally (`lesson.md` step 4), writes the files, then runs `kb-fact-checker` on `lesson.md`, `quiz.yml` and `lab/solution.*`, fixing any `wrong` or `incomplete` finding |
| Study (optional check) | Main session tutors interactively; when the owner writes their own summary into `10-knowledge/`, optionally run 1 `kb-fact-checker` on the hub note |
| Prepare | In parallel: `kb-examiner` (do **not** pass `10-knowledge/` notes or `40-courses/` lessons) and `kb-fact-checker`. Then `python scripts/audit_tools.py coverage` on the bank. If there are gaps, send them back to `kb-examiner` once |
| Grade | Full audit: 2 `kb-grader` in parallel, each saving to its own file. Then `audit_tools.py disputes`. If anything is disputed, run 1 more `kb-grader` on only those ids, with both gradings, as the adjudicator. Then `audit_tools.py finalize`. Quick audit: 1 `kb-grader`, then `finalize` |

## Level C: one agent, no subagents (Codex and other tools that read AGENTS.md)

Play each role yourself, using its file in `.agents/roles/` as the instructions. Independence is what makes verification trustworthy, so keep this order:

- **Lesson mode:** author from the confirmed sources (`kb-lesson-author.md`), run the lab locally to verify every output, then do a separate fact-check pass (`kb-fact-checker.md`) against the sources before finishing.
- **Audit mode:**
  1. **Examiner first**, before you open any of the owner's `10-knowledge/` notes or `40-courses/` lessons. Write the bank only from the topic and the sources, and save it to the working folder.
  2. Fact-check the notes after that.
  3. Run the exam yourself.
  4. **Grade in a fresh session.** Give it `.agents/roles/kb-grader.md`, the bank and the transcript paths, and nothing from this conversation. Then run `audit_tools.py finalize` on its output. If you cannot start a fresh session, grade anyway, and tell the owner the grading was not independent.

## Deterministic steps: always `scripts/audit_tools.py`

Every tool uses the same commands, so results are comparable across tools:

```bash
python scripts/audit_tools.py coverage <work>/question-bank.json --target L4 --subtopics "A" "B"
python scripts/audit_tools.py disputes <work>/grades-a.json <work>/grades-b.json
python scripts/audit_tools.py finalize <work>/grades-a.json [<work>/grades-b.json] [--adjudicated <work>/grades-adj.json] --target L4 --subtopics "A" "B" -o <work>/grades.json
```

## Cross-tool workflows

With more than one tool, work can be split across them — for example Claude authors lessons or audit questions and Gemini fact-checks or grades in Antigravity. Files in `40-courses/` and the audit scratchpad (`question-bank.json`, `transcript.md`, grading files) use plain JSON, YAML and Markdown, so any tool can pick up the next step.
