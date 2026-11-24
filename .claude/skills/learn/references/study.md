<!-- Generated from .agents/skills/learn/references/study.md by scripts/sync_agents.py. Edit the source, not this file. -->

# Mode: study

Goal: coach the owner interactively through **one subtopic** in the chat — with short explanations, visual diagrams, live "predict / spot-the-bug" checks, and hands-on practice — then guide them to distill what they understood into their `10-knowledge/` hub note in their own words.

Unlike `audit` mode (where hints and teaching are forbidden during the exam), `study` mode is an active tutoring session. Unlike `lesson` mode (which writes reference lessons into `40-courses/`), `study` mode **never writes explanations into the repo**.

## 1. Pick the subtopic and load context

1. Find the hub note in `10-knowledge/` and read its `## Lộ trình học` and `sources`.
2. Pick the subtopic: the number/name the owner gave (`/learn study <topic> 2`), or the **first subtopic with unchecked (`- [ ]`) questions**.
3. Check if a matching lesson already exists in `40-courses/` (linked in `related`). If it exists, read its `lesson.md` and `lab/exercise.*` so your examples and practice align with it; otherwise ground your teaching directly in the hub note's confirmed sources (check specific rules with `web_search` / `web_fetch` if needed — never guess).
4. Announce the subtopic, the 2 to 3 guiding questions you will conquer together today, and estimate ~20–30 minutes.

## 2. Teach in 2 to 3 interactive micro-rounds (no walls of text)

Break the subtopic into **2 to 3 core mechanisms** (roughly one per guiding question in the hub note). Do **one round per turn**:

1. **Explain concisely (5–10 lines max):** state the mental model and concrete example in Vietnamese with English technical terms.
2. **Show a picture when structure matters:** if execution order, join row multiplication, state transitions or window frames are involved, write a clean Mermaid source to the session scratchpad, render it with `doc-diagrams` (`render_mermaid.py`), visually inspect the PNG, and open it for the owner (`Invoke-Item "<scratch>/...png"`), following [diagrams.md](diagrams.md). Keep scratch diagrams outside the repo.
3. **Check immediately before moving on:** end your turn with **one concrete check question** — e.g. *"Với bảng 4 dòng trên, câu query này trả về mấy dòng và giá trị gì?"* (`predict`), *"Câu query này có 1 bẫy ngầm, anh tìm ra chỗ nào sai không?"* (`spot-error`), or *"Giải thích lại bằng 1 câu vì sao..."*.
4. **Coach on their reply:**
   - If right: confirm briefly, sharpen any subtle edge case, and move to the next micro-round.
   - If partial or wrong: do not just dump the answer — show a minimal counterexample (e.g. 3 rows with a `NULL` or duplicate key) and let them spot why it breaks, then clarify.

## 3. Hands-on practice

Once the micro-rounds are done:

- **If a `40-courses/` lesson exists for this subtopic:** point the owner to `lab/exercise.*` (or pick the 2 best trap exercises from it right in chat) and give the `python scripts/quiz.py ... --shuffle` command.
- **If no `40-courses/` lesson exists:** give **1 short hands-on challenge** in the chat (e.g. a small schema + a realistic requirement to write a query/snippet for), run their answer locally in the scratchpad to verify the actual output, and show them what happened.

## 4. Close the loop: owner distills into `10-knowledge/`

1. Show the subtopic's 2–3 guiding questions from the hub note (`10-knowledge/<domain>/<hub>.md`).
2. Ask the owner to write **3 to 6 lines in their own words** (plus 1 short example of their choice) into `## Lý thuyết` and `## Ví dụ` of the hub note (or paste their draft in chat if they want you to insert their exact words verbatim and tick `- [x]` on the answered questions).
   - **Strict rule:** never draft, paraphrase or polish the explanation for them. Only insert verbatim text the owner wrote themselves, or let them edit the file in Obsidian.
3. Once they write their note update, offer to run `kb-fact-checker` on the hub note to catch any subtle technical inaccuracy or missing condition (reporting findings without rewriting their prose) and run `python scripts/validate.py`.
4. If the session modified any repo file (e.g. ticking checkboxes or inserting the owner's verbatim summary), update [WORKLOG.md](../../../../WORKLOG.md). Suggest the next step: `/learn study <topic> <n+1>`, `/learn lesson <topic> <n+1>`, or `/learn audit <topic>` once all subtopics are done.
