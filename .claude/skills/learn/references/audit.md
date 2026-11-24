<!-- Generated from .agents/skills/learn/references/audit.md by scripts/sync_agents.py. Edit the source, not this file. -->

# Mode: audit

Goal: find out how deeply the owner really understands a topic, not how much they have written. The output is a depth level per subtopic, the misconceptions, a mastery-map diagram, and concrete next steps, recorded in the hub note.

Why it is built this way:

- **The examiner never sees the owner's notes or `40-courses/` lessons.** The questions come from the topic and the sources, so they test understanding, not what happens to be written down or taught in a generated course.
- **The interviewer does not grade, and the grader does not interview.** The agent that chats with the owner tends to be lenient. A separate grader that sees only the transcript is stricter and more consistent.
- **No teaching during the exam.** Hints and corrections during the exam make the transcript measure the hints, so all feedback waits for the debrief.
- **Confidence before every answer.** Wrong answers given with high confidence are misconceptions. They are more dangerous than gaps the owner already knows about, and they are only visible if confidence is recorded.

Cost, with Claude Code workflows: a full audit runs 5 to 7 sub-agents, and a quick audit 4 to 5. The planning tier (Opus) writes the bank and adjudicates; the routine tier (Sonnet) does the critic, fact-check, skeptic and grading work. With plain subagents (Antigravity CLI, for example), it is 4 to 5: examiner, fact-checker, 2 graders, and an adjudicator only if needed. See [orchestration.md](orchestration.md). A full audit takes the owner 45 to 60 minutes. A quick audit (one subtopic) takes about 15.

## 0. Scope

1. Find the hub note: the owner names it, or search `10-knowledge/` for the topic. Read its frontmatter, `## Vì sao học` (for the target level) and `## Lộ trình học` (for the subtopics), plus any earlier `## Kiểm tra hiểu biết` results.
2. Map the target level: `hiểu khái niệm` is L2, `dùng được trong công việc` is L4, `dạy lại được` is L5. If it is missing, ask.
3. Ask, in one message:
   - Full audit (all subtopics) or quick (one subtopic)?
   - Before seeing any question: rate your confidence in each subtopic from 1 to 5. Record this; it is compared with the results at the end.
   - Time available today.
4. Create a working folder outside the repo (the session scratchpad if your tool has one), `audit-<hub-slug>-<YYYY-MM-DD>/`. Nothing from this folder goes into the repo, because it holds the answer key.

## 1. Prepare step

Run the **Prepare** step as described in [orchestration.md](orchestration.md). In Claude Code that is the `learn-audit-prep` workflow; elsewhere, run `kb-examiner` and `kb-fact-checker` in parallel. The inputs are:

```json
{"topic": "...", "subtopics": ["exact subtopic names from the hub note"], "target_level": "L4",
 "key_terms": ["..."], "sources": ["title - URL"], "note_paths": ["10-knowledge/<domain>/<hub>.md", "...related notes, findings, glossary terms"]}
```

What happens, in the workflow version:

- **Question bank:** `kb-examiner` writes the bank without seeing your notes. Code checks coverage: every subtopic has L1 to target+1, there are enough draw, spot-error, fill-blank, predict and feynman questions, the diagrams are present, and no answer is leaked by the `rose` class. A critic reviews the quality, and the examiner revises once if there is any gap or issue. Coverage is then re-checked in code, which costs no agent.
- **Fact-check:** `kb-fact-checker` reviews the notes. One skeptic then tries to refute every `wrong` or `incomplete` finding in a single pass. Findings it refutes are kept but marked `disputed`, so you look at them in the debrief before telling the owner they are wrong.

While it runs (several minutes), tell the owner what is happening and how the exam works: one question at a time, confidence first, "không biết" is a fine answer, and there are no hints until the end.

When it returns:

- Save the bank to `<work>/question-bank.json`, and the fact-check to `<work>/fact-check.json`.
- Run `python scripts/audit_tools.py coverage <work>/question-bank.json --target L<n> --subtopics ...`. Its result is authoritative. Skip broken questions, and tell the owner which subtopic levels will therefore be `not tested`.
- Render each `show_diagram` to `<work>/q<id>.png` (see [diagrams.md](diagrams.md)), and Read each PNG to check it.

## 2. Oral exam (you are the interviewer)

Order: go subtopic by subtopic, and climb the levels within each one.

For each question:

1. Ask the question. If it has a diagram, open the PNG for the owner and name it.
2. The owner gives their **confidence from 1 to 5**, then the answer. For `draw` questions, they answer with Mermaid or ASCII in the chat, or a photo or screenshot of a paper drawing.
3. Ask up to 2 follow-ups, taken from the bank's `follow_ups` or made up on the spot: "tại sao?", "nếu ... thì sao?", "cho ví dụ của bạn". Follow-ups probe; they never hint.
4. Never say whether the answer was right, never correct it, never teach. A neutral "ok, ghi nhận" and the next question.
5. Append to `<work>/transcript.md`: the question id, the confidence, and the owner's answers **verbatim**, including follow-ups. Describe a drawn diagram as Mermaid, or save the image path.

Adapt the depth:

- If a subtopic scores clearly below L2 (blank or guessing), stop climbing that subtopic, mark the higher levels `not tested`, and move on.
- If the owner answers the target level with ease, ask the level above it (from the bank) to find their ceiling.

Every full audit must include at least: one `feynman` answer, one `draw` answer, one `spot-error`, and one scenario at the target level for each subtopic. Stop at the time limit the owner gave; questions not asked stay `not tested`.

## 3. Grade step

Run the **Grade** step as described in [orchestration.md](orchestration.md). In Claude Code that is the `learn-audit-grade` workflow, with:

```json
{"question_bank_path": "<work>/question-bank.json", "transcript_path": "<work>/transcript.md",
 "target_level": "L4", "subtopics": ["same names as in step 1"], "mode": "full"}
```

Use `"mode": "quick"` for a quick audit: one grader and no cross-check.

How it grades:

- Two `kb-grader` runs grade independently (routine tier).
- Answers that differ by 2 or more points, or where only one grader flags a misconception, go to a third `kb-grader` (planning tier) acting as adjudicator.

Save each grading to its own file (`<work>/grades-a.json`, `grades-b.json`, `grades-adj.json`), then run:

```bash
python scripts/audit_tools.py finalize <work>/grades-a.json <work>/grades-b.json --adjudicated <work>/grades-adj.json --target L<n> --subtopics ... -o <work>/grades.json
```

`finalize` keeps the lower score on a 1-point difference and uses the adjudicator's score for disputed answers. It counts a level only if every question at that level and below scored 2 or more, makes any subtopic with a misconception `not_met`, and computes the suggested `confidence`. If it reports `unresolved_disputes`, an adjudication is missing: run it. Check that every score has quoted evidence. Report `agreement` to the owner, because it shows how much the grading can be trusted: many disputed answers mean the questions or rubric were ambiguous, and you should note that for the next audit. Do not change any score yourself.

With a single grader (quick mode, or a tool that cannot run two), pass one grading file to `finalize`, and tell the owner the grading was not cross-checked.

## 4. Report and debrief

1. **Mastery map.** Use Mermaid `flowchart LR` for up to 4 subtopics, and `flowchart TB` for more, because a long LR chain shrinks the text when printed. Put one node per subtopic in learning-path order, with label `"<subtopic> (L<reached>/L<target>)"` and its class from the tone table in [diagrams.md](diagrams.md). Hang the load-bearing concepts off their subtopic, and mark misconceptions with a small `rose` node: `"Misconception: <short>"`. Render it to `<work>/mastery-map.png`, look at it, and open it for the owner.
2. **Report in the chat**, in Vietnamese:
   - The result per subtopic: a table with columns subtopic, target, reached, status, and weakest point.
   - Calibration: the confidence the owner gave in step 0 compared with the actual result, and every `overconfident` question by name.
   - Misconceptions: each in one line, with the correct source to read.
   - Fact-check of the notes: the counts of wrong / incomplete / unsupported, and the top 3 fixes, with sources.
   - Next steps: at most 5, concrete (what to restudy, which source section, which exercise), weakest subtopic first.
3. **Debrief.** Now teach. Go through the misconceptions first, then the missed key points, explaining in the chat with diagrams where they help. The owner then fixes their own note in their own words. Offer to check their rewrite.

## 5. Record it in the repo (after the owner says OK)

1. Copy `<work>/mastery-map.png` to `assets/<hub-slug>-mastery-map.png`, overwriting any earlier one.
2. In the hub note, add or extend `## Kiểm tra hiểu biết` (before `## Liên quan`). Newest audit on top:

   ```markdown
   ## Kiểm tra hiểu biết

   ### YYYY-MM-DD (full | quick)

   ![Mastery map: <title>](../../assets/<hub-slug>-mastery-map.png)
   <!-- alt: ... -->

   | Subtopic | Mục tiêu | Đạt | Kết quả |
   |---|---|---|---|
   | ... | L4 | L3 | một phần |

   - Hiểu sai: <one line each, with source link>
   - Tự tin sai: <question topics answered wrong with confidence 4-5>
   - Việc tiếp theo: <the next steps>
   ```

   Keep earlier audits' tables. Only the image is shared and overwritten, so the tables are the history.
3. Learning path: untick (`- [ ]`) the questions whose subtopic was `not_met` or had a misconception, and tell the owner which ones.
4. Frontmatter: set `confidence` to `overall.suggested_confidence` from `grades.json`, after the owner agrees, and update `updated`. **Do not change `status`** because of an audit: `growing` and `evergreen` depend on the note itself and on real practice (CONVENTIONS.md section 4). Only say whether the result supports a status change.
5. Run `python scripts/validate.py`, and add a WORKLOG.md entry. Do not commit unless asked.
6. Suggest a re-audit date 2 to 4 weeks out (spaced), focused on the subtopics that were `partial` or `not_met`.
