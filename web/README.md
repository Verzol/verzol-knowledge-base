# web

Vite + React + TypeScript single-page learning and knowledge application deployed to GitHub Pages.

- **Data source:** `python ../scripts/build_site_data.py` compiles all Markdown notes, courses, quizzes, SQL labs, backlinks, and graph links into `public/kb-data.json` and syncs `../assets/` into `public/assets/`.
- **Course Studio:** split-pane workspace with CodeMirror 6 SQL editor, bundled offline `sql.js` (SQLite WebAssembly), schema explorer, and interactive quizzes.
- **Knowledge Reader:** Obsidian-style link hover previews, bidirectional backlinks, `vi` / `en` switcher, sticky TOC, and interactive hub-note checklists.
- **Knowledge Graph:** interactive force-directed map of notes, lessons, findings, resources, and glossary terms.

## Commands

```bash
cd web
npm install
npm run dev      # runs build_site_data.py, watches vault files, serves on http://localhost:5173
npm run build    # compiles site data, typechecks, and outputs static bundle to web/dist/
```
