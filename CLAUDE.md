# CLAUDE.md

Personal learning knowledge base. Before creating or editing notes, read [CONVENTIONS.md](CONVENTIONS.md) and [README.md](README.md).

- Notes in Vietnamese, technical terms in English. An English version of a note is a separate `<name>.en.md` next to it, created with `python scripts/new_note.py --translate <note>` (rules: CONVENTIONS.md section 6).
- Public docs in English: root README, folder READMEs, site pages (`*.qmd`), diagrams in `assets/`. CONVENTIONS.md, ROADMAP.md and templates stay Vietnamese.
- File and folder names in English kebab-case. No emoji.
- Every note needs the frontmatter schema in CONVENTIONS.md. Create notes with `python scripts/new_note.py`.
- Markdown relative links only, never `[[wikilinks]]`.
- Quizzes are YAML (`quiz.yml`), never prose.
- Do not add folders beyond the structure in README.md.
- Never invent personal experiences; experience logs must be anonymized.
- Run `python scripts/validate.py` after any change to notes, quizzes or courses.
