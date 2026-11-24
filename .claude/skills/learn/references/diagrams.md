<!-- Generated from .agents/skills/learn/references/diagrams.md by scripts/sync_agents.py. Edit the source, not this file. -->

# Diagrams in /learn

Diagrams carry structure: learning paths, concept maps, flows and results. They never carry explanations the owner should write. Use them wherever a picture says it faster than a list.

## How to render

- Use the **doc-diagrams** Mermaid renderer from the owner's Claude user skills. Any tool can run it, because it is plain Python:
  `python "~/.claude/skills/doc-diagrams/scripts/render_mermaid.py" <src.mmd> -o <out.png>`
  Run its `check_deps.py` once per session. Write the `.mmd` sources in a temporary folder outside the repo (the session scratchpad if your tool has one), never in the repo.
- Format: standard PNG at 300 DPI, and keep no source in the repo. Re-rendering overwrites the same filename: no `-v2` and no dated copies.
- Every source has `accTitle:` and `accDescr:` lines. The renderer returns them as alt text.
- **Look at every PNG before showing or embedding it** (open it with your image-capable read tool): check for clipped labels, overlaps and wrong arrows.
- Labels are in English, short, about 12 to 15 nodes at most. Split the diagram rather than cram it.
- If doc-diagrams is not available: show the Mermaid source in the chat, embed nothing, and say why.

## Tones carry meaning

Flowchart nodes take classes such as `A[Text]:::emerald`. Meaning is never carried by colour alone: the label also says it, e.g. `"Idempotency (L4, met)"`.

| Class | Meaning in /learn |
|---|---|
| `accent` | Subtopic on the learning path |
| `amber` | Prerequisite gap: learn first |
| `emerald` | Audit: target level met |
| `indigo` | Audit: partial (L2 or more, below target) |
| `rose` | Audit: not met, or a misconception |
| `neutral` | Not tested yet |

## Which diagrams go into the repo

| Diagram | File | Embedded in |
|---|---|---|
| Learning path (start mode) | `assets/<hub-slug>-learning-path.png` | Hub note, under `## Lộ trình học` |
| Lesson mechanism (lesson mode) | `assets/<course>-<NN>-<diagram-slug>.png` | `40-courses/<course>/<NN>-<slug>/lesson.md`, under `## Lý thuyết` |
| Mastery map (audit mode) | `assets/<hub-slug>-mastery-map.png`, overwritten by each audit | Hub note, under the newest audit in `## Kiểm tra hiểu biết` |

Embed with a relative link and an alt comment:

```markdown
![Learning path: dbt fundamentals](../../assets/dbt-fundamentals-learning-path.png)
<!-- alt: <alt text from the renderer> -->
```

Exam diagrams (blanks, planted errors) and reference diagrams **never go into the repo**. They stay in the scratchpad.

## Showing a diagram to the owner during a session

The terminal cannot show images. Render the PNG to the scratchpad, then open it in the owner's image viewer, and say in the chat which file it is:

- PowerShell: `Invoke-Item "<path>.png"`
- Git Bash: `start "" "<path>.png"`

The owner can answer with a diagram too: Mermaid or ASCII typed in the chat, or a photo or screenshot of a drawing (pasted into the chat, or a file path that you open).
