# CLAUDE.md

Personal learning knowledge base. Before creating or editing notes, read [CONVENTIONS.md](CONVENTIONS.md) and [README.md](README.md).

**Worklog:** at the start of a session, read [WORKLOG.md](WORKLOG.md): Current state, Open items, Working notes and the latest entry. Before ending a session that changed the repo, add an entry at the top of Entries (Changed, Why, Verified, Open), and update Current state, Open items and Working notes if they changed. Never put secrets or client data in it.

- Notes in Vietnamese, technical terms in English. An English version of a note is a separate `<name>.en.md` next to it, created with `python scripts/new_note.py --translate <note>` (rules: CONVENTIONS.md section 6).
- Public docs in English: root README, folder READMEs, site pages (`*.qmd`), diagrams in `assets/`. CONVENTIONS.md, ROADMAP.md and templates stay Vietnamese.
- File and folder names in English kebab-case. No emoji.
- Every note needs the frontmatter schema in CONVENTIONS.md. Create notes with `python scripts/new_note.py`.
- Markdown relative links only, never `[[wikilinks]]`.
- Quizzes are YAML (`quiz.yml`), never prose.
- Do not add folders beyond the structure in README.md.
- Never invent personal experiences; experience logs must be anonymized.
- Run `python scripts/validate.py` after any change to notes, quizzes or courses.
