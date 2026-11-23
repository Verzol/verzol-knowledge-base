# templates

One template per note type: `knowledge`, `finding`, `experience`, `lesson`, `resource`, `glossary`.

**Belongs here**

- Templates only. `scripts/new_note.py` copies them and fills in `{{title}}` and `{{date}}`.
- They also work in Obsidian (Templates core plugin, folder already set to `templates`).

**Does not belong here**

- Real notes. This folder is not validated and not published.

Section headings are in Vietnamese; `new_note.py --translate` swaps them for English in the `.en.md` copy. When editing a template, keep every frontmatter field from CONVENTIONS.md.
