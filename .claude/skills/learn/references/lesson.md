<!-- Generated from .agents/skills/learn/references/lesson.md by scripts/sync_agents.py. Edit the source, not this file. -->

# Mode: lesson

Goal: turn one or more subtopics from a planned hub note into a verified, hands-on study lesson in `40-courses/<course>/<NN>-<slug>/` (`lesson.md`, optional diagram in `assets/`, runnable `lab/exercise.*` + `lab/solution.*`, and `quiz.yml`), while keeping `10-knowledge/` strictly for the owner's own distilled notes.

Why the two zones are separate:

- **`40-courses/` is the study textbook and lab bench.** AI may author structured lessons, runnable labs and quizzes here from confirmed sources, provided every code example and lab solution is executed locally and every claim is cross-checked by `kb-fact-checker`.
- **`10-knowledge/` is what the owner actually internalized.** Even when `40-courses/` has a full lesson, the agent never writes explanations or answers into `10-knowledge/`. After finishing a lesson and its lab/quiz, the owner distills the subtopic into the hub note in their own words.

## 1. Scope and course setup

1. Find the hub note in `10-knowledge/` (search by slug, title or tags). Read its frontmatter (`domain`, `sources`, `related`), `## Vì sao học`, and `## Lộ trình học` (the numbered subtopics and their questions). If no hub note exists yet, suggest running `/learn <topic>` (`start` mode) first so sources and subtopics are agreed.
2. Check `40-courses/` for a matching course folder (by default `40-courses/<hub-slug>/`, unless an existing course already covers the same topic and the owner wants to extend it — ask if both exist, e.g. sample `sql-fundamentals` vs a new `sql-for-analytics` course).
3. Decide which lesson(s) to generate (`A3` incremental rule):
   - `/learn lesson <topic>` (no number, new course): create `course.yml` and generate **Lesson 1 (Subtopic 1) only**, then stop so the owner can review the depth and style before generating the rest.
   - `/learn lesson <topic>` (course already exists, no number): generate the **next unbuilt subtopic** in order.
   - `/learn lesson <topic> <n>`: generate subtopic `n`.
   - `/learn lesson <topic> all` (or a range like `2-6`): generate all remaining subtopics, running `kb-lesson-author` in parallel (see [orchestration.md](orchestration.md)). If Lesson 1 does not exist yet and the owner asks for `all`, confirm whether they want Lesson 1 reviewed first or the full batch in one run.

## 2. Author step

Run the **Lesson** step as described in [orchestration.md](orchestration.md):

- In Claude Code: run the `learn-lesson` workflow (`kb-lesson-author` -> `kb-fact-checker` -> at most 1 revision).
- With subagents (Antigravity CLI, Claude Code without workflows): invoke `kb-lesson-author` for each lesson in scope (in parallel when generating multiple lessons, passing earlier subtopic titles and any shared lab schema so datasets stay consistent across the course).

Inputs to pass to `kb-lesson-author`:

```json
{
  "course_slug": "sql-for-analytics",
  "course_title": "SQL for Analytics",
  "lesson_number": 1,
  "subtopic": "SELECT, Filtering, Logical Order và NULL Logic",
  "guiding_questions": ["...exact questions from the hub note..."],
  "domain": "data-engineering",
  "hub_note_path": "10-knowledge/data-engineering/sql-for-analytics.md",
  "confirmed_sources": ["Mode SQL Tutorial - https://mode.com/sql-tutorial", "..."],
  "prior_lessons": ["titles and shared lab table schemas of earlier lessons, if any"]
}
```

Tell the owner while it runs that authoring, executing the lab, rendering diagrams and fact-checking takes a few minutes.

## 3. Diagrams (when present)

For each Mermaid diagram returned by `kb-lesson-author`:

1. Save the `.mmd` source to the session scratchpad (never inside the repo).
2. Render it with `doc-diagrams` (`render_mermaid.py`) to `assets/<course-slug>-<NN>-<diagram-slug>.png` at 300 DPI, following [diagrams.md](diagrams.md).
3. **Read the rendered PNG** with your image-capable read tool to verify there are no clipped labels, overlapping edges or unreadable text. Fix and re-render if needed.

## 4. Live execution check (mandatory)

Never save unverified code or SQL into `40-courses/`:

1. Copy or write `exercise.<ext>`, `solution.<ext>` and any standalone code/SQL snippets from `## Ví dụ` into a temporary scratch directory.
2. Execute `exercise.<ext>` followed by `solution.<ext>` against a real local runtime:
   - **SQL:** Python's built-in `sqlite3`, local `duckdb`, or `psql` if available and required by dialect features. Check which engine is installed; if a lesson teaches a PostgreSQL/DuckDB-specific clause (e.g. `FILTER (WHERE ...)`, `QUALIFY`, `RANGE ... INTERVAL`), verify on `duckdb` or `psql` if installed, or make the base lab portable to `sqlite3` and test dialect-specific snippets on the matching engine (if neither `duckdb` nor `psql` is installed, state clearly which dialect snippet could only be doc-checked).
   - **Python / Shell / Other:** run with the workspace `python` or appropriate interpreter in the scratchpad.
3. Verify two things:
   - Zero syntax or runtime errors.
   - Every query/exercise output matches the exact row count and values stated in `solution.<ext>` comments and `lesson.md` tables. If any output differs, fix the code or the expected comment and re-run until they match 100%.

## 5. Write files and run `kb-fact-checker`

1. If `40-courses/<course-slug>/course.yml` does not exist yet, create it matching the schema in `40-courses/README.md` and `scripts/validate.py` (`title`, `description`, `goals`, `prerequisites`, `estimated_hours`, `lessons`).
2. Create the lesson note with `python scripts/new_note.py lesson "<subtopic title>" --course <course-slug>` (or write into the target `<NN>-<slug>/` folder if `new_note.py`'s auto-number matches `<NN>`).
3. Populate:
   - `40-courses/<course-slug>/<NN>-<slug>/lesson.md`: frontmatter (`type: lesson`, `domain: <domain>`, `tags`, `status: growing`, `confidence: high`, `lang: vi`, `sources`, `related` linking to `../../../10-knowledge/<domain>/<hub>.md` and adjacent lessons) + body (`## Mục tiêu bài học`, `## Lý thuyết`, `## Ví dụ`, `## Lab`, `## Tóm tắt`, `## Tự đúc kết vào hub note`). Ensure no emoji and no wikilinks.
   - `40-courses/<course-slug>/<NN>-<slug>/lab/exercise.<ext>` and `lab/solution.<ext>`.
   - `40-courses/<course-slug>/<NN>-<slug>/quiz.yml`.
4. Add `{id: "<NN>-<slug>", title: "<short title>"}` to `course.yml` under `lessons:` (in numerical order), and link the new `lesson.md` in the hub note's `related` and `## Liên quan` (keep the hub note's `status` and explanations untouched!).
5. **Independent fact-check** (if not already run inside `learn-lesson` workflow): invoke `kb-fact-checker` on `lesson.md`, `quiz.yml` and `lab/solution.<ext>` with the confirmed sources. Fix every `wrong` or `incomplete` claim, missing edge-case condition or ambiguous quiz option, re-running Step 4 if any code changed.

## 6. Validate

Run `python scripts/validate.py` until it exits with `0 errors`. Check that `quiz.yml` loads cleanly (e.g. `validate.py` passes all quiz schema checks).

## 7. Hand over

Tell the owner concisely (with clickable links):

- Created files: `lesson.md`, `lab/exercise.<ext>`, `lab/solution.<ext>`, `quiz.yml`, and any diagram in `assets/`.
- Which engine verified the lab and examples.
- How to study it:
  1. Read `lesson.md` and solve `lab/exercise.<ext>` before opening `lab/solution.<ext>`.
  2. Run `python scripts/quiz.py 40-courses/<course-slug>/<NN>-<slug>/quiz.yml --shuffle`.
  3. Distill answers to Subtopic `<n>`'s questions **in their own words** into the hub note (`10-knowledge/...`), or run `/learn study <topic> <n>` if they want interactive 1-on-1 coaching in chat.
- Next command when ready for the next lesson: `/learn lesson <topic> <n+1>` (or `/learn lesson <topic> all`).

Update [WORKLOG.md](../../../../WORKLOG.md) before ending the session. Do not commit unless asked.
