<!-- Generated from .agents/skills/learn/references/start.md by scripts/sync_agents.py. Edit the source, not this file. -->

# Mode: start

Goal: by the end, the owner has one **hub note** for the topic, with a learning path they can work through, resource notes for their sources, a goal in ROADMAP.md, and a clear first study session.

## 1. Check what already exists

Search `10-knowledge/`, `60-glossary/`, `50-resources/` and `00-inbox/` for the topic: titles, tags and filenames, including English and Vietnamese names. If a note on the topic already exists, show it and offer to extend it rather than start a duplicate.

## 2. Intake

Ask at most 5 questions in one message, and skip any the owner already answered. Use the question tool when available.

| Question | Why it matters |
|---|---|
| What do you want to use it for? (keep it generic, the repo is public) | Picks the subtopics and examples |
| Target level: understand the concepts / use it at work / teach it to others | Sets the depth, see step 4 |
| Deadline or pace (e.g. 3 weeks, 4 hours a week) | Goes into ROADMAP.md, and sizes the first session |
| What do you already know about it, or about something close to it? | Lets you skip basics and link existing notes |
| Which sources do you have: course, book, docs, links? | Become resource notes |

## 2b. Research step

Run the **Research** step as described in [orchestration.md](orchestration.md). In Claude Code that is the `learn-research` workflow; elsewhere, run the `kb-researcher` role. The inputs are:

```json
{"topic": "...", "purpose": "generic purpose", "target_level": "L4", "known": "...",
 "sources": ["title - URL"], "existing_notes": ["titles of notes in the same domain"]}
```

In Claude Code, the workflow runs two routine-tier scouts in parallel (one for sources, one for the concept map and pitfalls), then a planning-tier `kb-researcher` plans the learning path. A critic then checks it, and a revision runs only if any issue is high-severity: 4 to 5 agents in all. With a single `kb-researcher`, you get the same kinds of output from one agent. Tell the owner it takes several minutes. Expect sources (each marked checked or not), prerequisites, a concept map, misconceptions, the learning path with questions, key terms, and Mermaid for the path.

Use the result to build the plan in step 4, and check it critically: drop subtopics that do not serve the owner's purpose, and merge any that overlap with existing notes. Only sources marked `checked: yes` may be offered as checked. Present the rest as "not checked yet".

## 3. Domain

Map the topic to one of `data-engineering`, `banking`, `project-management`, `english-teaching`. If two fit, pick the one the owner's purpose points to, and say which. If none fits, stop and offer two options: the closest domain, or an inbox note (`--inbox`, domain `general`) until the owner decides whether to add a domain.

## 4. Plan, and show it before writing anything

Draft in the chat and wait for an OK or edits:

- **Title:** short, with English terms allowed (e.g. `dbt fundamentals`), and the filename `new_note.py` will make from it.
- **Learning path:** ordered from fundamentals to applied work.
  - Understand the concepts: 3 to 4 subtopics.
  - Use it at work: 5 to 6 subtopics, including at least one hands-on one (setup, a small project, debugging).
  - Teach it: as for work, plus "common misunderstandings" and "how to explain it to a beginner".
- **Questions:** 2 to 3 per subtopic that test understanding rather than recall. Ask why, how it works, when not to use it, how it compares with something the owner knows, and what breaks if it is done wrong. Write them in Vietnamese with English terms. Never include answers.
- **Key terms:** 3 to 8. Mark terms that already exist in `60-glossary/` and will be linked.
- **Sources:** the owner's, plus any suggestions marked "not checked yet".
- **ROADMAP line:** `<topic>: <level>, deadline <date or pace>`.
- **Learning-path diagram:** render the researcher's Mermaid, adjusted to the final plan, to the scratchpad as described in [diagrams.md](diagrams.md). Read the PNG, then open it for the owner together with the plan. A picture of the path is much easier to check than a list.

## 5. Create the files

1. Run `python scripts/new_note.py knowledge "<title>" --domain <domain>`.
2. In the new note, set `tags` (English, kebab-case) and add the confirmed sources to `sources`. Keep `status: seed` and `confidence: low`.
3. Insert these sections after `## Tóm tắt 1 câu` and keep the template's other sections as they are:

   ```markdown
   ## Vì sao học

   - Mục tiêu: <the owner's purpose, generic>
   - Mức cần đạt: <hiểu khái niệm | dùng được trong công việc | dạy lại được>
   - Hạn: <deadline or pace>

   ## Lộ trình học

   ![Learning path: <title>](../../assets/<hub-slug>-learning-path.png)
   <!-- alt: <alt text from the renderer> -->

   Kiến thức cần có trước: <prerequisite gaps from the research, or "không">

   ### 1. <subtopic>

   - [ ] <question>
   - [ ] <question>

   ### 2. <subtopic>

   - [ ] <question>

   ## Thuật ngữ cần nắm

   - <term>: <!-- tự định nghĩa bằng lời mình, rồi tạo file glossary -->
   - [<existing term>](../../60-glossary/<term>.md)
   ```

   Leave the comment under `## Tóm tắt 1 câu` in place: the owner writes the summary after the first session.
4. Create one resource note per confirmed source with `python scripts/new_note.py resource "<source title>"`. Set its `domain`, fill in `Tác giả`, `Loại` and `Link`, and leave `Ý chính` and `Đánh giá` for the owner. Add each resource note to the hub note's `related`, and add the hub note to each resource note's `related`, using relative paths both ways.
5. Copy the approved learning-path PNG to `assets/<hub-slug>-learning-path.png`, where `<hub-slug>` is the hub note's filename without `.md`.
6. Do not create glossary files. The owner creates each one with `new_note.py glossary` once they can define the term, which you can offer to help check.
7. In [ROADMAP.md](../../../../ROADMAP.md), find the current quarter (`## YYYY-Qn`). If it is missing, copy the template block at the bottom of the file to the top and fill in its heading. Add the ROADMAP line under `### Mục tiêu`, and a link to the hub note under `### Đang học`, replacing an empty `- ` placeholder if there is one.

## 6. Check

Run `python scripts/validate.py` and fix every error. Read the hub note once from top to bottom: it must have no explanations, definitions or answers written by the agent.

## 7. Hand over

Tell the owner, briefly:

- The files created, as links.
- **First session:** subtopic 1, which source and section to use, and how long it should take (based on their pace). During the session they answer the questions in their own words under `## Lý thuyết` and `## Ví dụ` and tick the boxes. Anything surprising goes into a finding: `python scripts/new_note.py finding "<title>"`.
- **When to move to `growing`:** the subtopics are answered in their own words, with at least one concrete example, a source and a link to another note (CONVENTIONS.md section 4).
- **Study & curriculum options:** they can run `/learn lesson <topic>` to generate verified study lessons, runnable labs and quizzes in `40-courses/` (starting with Lesson 1 for review), `/learn study <topic>` for interactive 1-on-1 tutoring in chat, and `/learn audit <topic>` once they have worked through the path.

Then add a WORKLOG.md entry. Do not commit unless asked.
