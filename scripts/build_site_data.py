"""Compile the knowledge base into web/public/kb-data.json and sync assets/.

Replaces the old Quarto build_listings.py script while reusing kb_common.py so
frontmatter and YAML 1.1 rules stay 100% identical to validate.py.

Usage:
    python scripts/build_site_data.py
"""

from __future__ import annotations

import datetime as dt
import json
import re
import shutil
import sys
from pathlib import Path

from kb_common import (
    EN_SUFFIX,
    REPO_ROOT,
    TYPE_DIRS,
    FrontmatterError,
    as_date,
    iter_notes,
    load_yaml,
    read_note,
    rel,
    slugify,
    use_utf8_console,
)

WEB_PUBLIC = REPO_ROOT / "web" / "public"
OUT_JSON = WEB_PUBLIC / "kb-data.json"
ASSETS_SRC = REPO_ROOT / "assets"
ASSETS_DST = WEB_PUBLIC / "assets"
VERZOL_SRC = ASSETS_SRC / "final"
VERZOL_DST = WEB_PUBLIC / "verzol"

MD_LINK_RE = re.compile(r"(?<!!)\[([^\]]+)\]\(([^)]+)\)")
LANG_SWITCH_LINE_RE = re.compile(r"^>\s*(?:English|Tiếng Việt):\s*\[[^\]]+\]\([^)]+\)\s*\n+", re.MULTILINE)


def github_slug(text: str, seen: dict[str, int]) -> str:
    """Match rehype-slug / github-slugger heading IDs (preserves Unicode letters)."""
    clean = re.sub(r"`([^`]+)`", r"\1", text)
    clean = re.sub(r"\[([^\]]+)\]\([^)]+\)", r"\1", clean)
    clean = clean.strip().lower()
    clean = re.sub(r"[^\w\s-]", "", clean, flags=re.UNICODE)
    clean = re.sub(r"\s+", "-", clean).strip("-")
    if not clean:
        clean = "section"
    count = seen.get(clean, 0)
    seen[clean] = count + 1
    return clean if count == 0 else f"{clean}-{count}"


def extract_headings(body: str) -> list[dict]:
    headings: list[dict] = []
    seen: dict[str, int] = {}
    in_code = False
    for line in body.splitlines():
        if line.strip().startswith("```"):
            in_code = not in_code
            continue
        if in_code:
            continue
        m = re.match(r"^(#{2,3})\s+(.+?)\s*$", line)
        if m:
            level = len(m.group(1))
            raw_text = m.group(2).strip()
            plain = re.sub(r"`([^`]+)`", r"\1", raw_text)
            plain = re.sub(r"\[([^\]]+)\]\([^)]+\)", r"\1", plain)
            headings.append({
                "level": level,
                "text": plain,
                "slug": github_slug(raw_text, seen),
            })
    return headings


def extract_checklists(body: str) -> list[dict]:
    items: list[dict] = []
    current_group = "Chung"
    in_code = False
    idx = 0
    for line in body.splitlines():
        if line.strip().startswith("```"):
            in_code = not in_code
            continue
        if in_code:
            continue
        hm = re.match(r"^#{2,3}\s+(.+?)\s*$", line)
        if hm:
            current_group = re.sub(r"`([^`]+)`", r"\1", hm.group(1).strip())
            continue
        cm = re.match(r"^\s*-\s*\[([ xX])\]\s+(.+?)\s*$", line)
        if cm:
            items.append({
                "index": idx,
                "group": current_group,
                "checkedInFile": cm.group(1).lower() == "x",
                "text": cm.group(2).strip(),
            })
            idx += 1
    return items


def section_bullets(body: str, heading: str, limit: int = 220) -> str:
    items, inside = [], False
    for line in body.splitlines():
        if line.startswith("## "):
            inside = line[3:].strip() == heading
            continue
        if inside and line.lstrip().startswith("- ") and line.strip() != "-":
            items.append(line.strip()[2:].replace("`", "").rstrip("."))
    text = "; ".join(items)
    return text if len(text) <= limit else text[: limit - 3].rstrip() + "..."


def first_paragraph(body: str, limit: int = 220) -> str:
    in_code = False
    for line in body.splitlines():
        stripped = line.strip()
        if stripped.startswith("```"):
            in_code = not in_code
            continue
        if in_code or not stripped or stripped.startswith(("#", ">", "<!--", "|", "-", "*", "!")):
            continue
        text = re.sub(r"\[([^\]]+)\]\([^)]*\)", r"\1", stripped)
        text = text.replace("**", "").replace("`", "")
        return text if len(text) <= limit else text[: limit - 3].rstrip() + "..."
    return ""


def route_for_note(note_rel_path: str) -> str:
    parts = note_rel_path.split("/")
    if len(parts) == 4 and parts[0] == "40-courses" and parts[3] in ("lesson.md", "lesson.en.md"):
        suffix = "?lang=en" if parts[3].endswith(EN_SUFFIX) else ""
        return f"/courses/{parts[1]}/{parts[2]}{suffix}"
    without_md = note_rel_path[:-3] if note_rel_path.endswith(".md") else note_rel_path
    return f"/note/{without_md}"


def resolve_note_target(source_file: Path, raw_href: str, valid_note_paths: set[str]) -> str | None:
    href = raw_href.split("#", 1)[0].split("?", 1)[0].strip()
    if not href or href.startswith(("http://", "https://", "mailto:")):
        return None
    candidate = (source_file.parent / href).resolve()
    try:
        r = candidate.relative_to(REPO_ROOT.resolve()).as_posix()
    except ValueError:
        return None
    if r in valid_note_paths:
        return r
    return None


def parse_lab_docs(ex_text: str, comment_prefix: str) -> tuple[str, list[dict]]:
    """Read the lab context and the table and column descriptions written as comments.

    - Context: the comment paragraph that starts with "Bối cảnh:" in the file header.
    - Table: a "-- Bảng <name>: <description>" line right before CREATE TABLE.
    - Column: a trailing "-- <description>" comment on a column line inside CREATE TABLE.
    """
    cp = re.escape(comment_prefix)
    lines = ex_text.splitlines()

    intro_parts: list[str] = []
    collecting = False
    for line in lines:
        body = re.sub(rf"^{cp}\s?", "", line) if line.startswith(comment_prefix) else None
        if body is None:
            if collecting:
                break
            continue
        if not collecting:
            m = re.match(r"^Bối cảnh:\s*(.*)$", body.strip(), flags=re.IGNORECASE)
            if m:
                collecting = True
                intro_parts.append(m.group(1))
            continue
        if not body.strip():
            break
        intro_parts.append(body.strip())

    tables: list[dict] = []
    pending_desc = ""
    current: dict | None = None
    for line in lines:
        m = re.match(rf"^{cp}\s*Bảng\s+(\w+)\s*:\s*(.+)$", line, flags=re.IGNORECASE)
        if m:
            pending_desc = m.group(2).strip()
            continue
        m = re.match(r"^\s*CREATE\s+TABLE\s+(?:IF\s+NOT\s+EXISTS\s+)?(\w+)", line, flags=re.IGNORECASE)
        if m:
            current = {"name": m.group(1), "description": pending_desc, "columns": {}}
            tables.append(current)
            pending_desc = ""
            continue
        if current is not None:
            if re.match(r"^\s*\)\s*;", line):
                current = None
                continue
            cm = re.match(rf"^\s*(\w+)\s+\w.*?{cp}\s*(.+)$", line)
            if cm:
                current["columns"][cm.group(1)] = cm.group(2).strip()

    return " ".join(p for p in intro_parts if p), tables


def parse_sql_lab(lab_dir: Path) -> dict | None:
    if not lab_dir.is_dir():
        return None
    ex_file = next((p for p in sorted(lab_dir.glob("exercise.*")) if p.is_file()), None)
    sol_file = next((p for p in sorted(lab_dir.glob("solution.*")) if p.is_file()), None)
    if not ex_file:
        return None

    ext = ex_file.suffix.lstrip(".")
    ex_text = ex_file.read_text(encoding="utf-8")
    sol_text = sol_file.read_text(encoding="utf-8") if sol_file else ""

    if ext != "sql":
        # Non-SQL text/markdown lab: split on '## Bài N' headings
        intro_lines: list[str] = []
        raw_tasks: list[dict] = []
        cur: dict | None = None
        for line in ex_text.splitlines():
            hm = re.match(r"^##\s+(Bài\s*\d+.*)$", line.strip(), flags=re.IGNORECASE)
            if hm:
                if cur:
                    raw_tasks.append(cur)
                cur = {"index": len(raw_tasks), "title": hm.group(1).strip(), "lines": []}
            elif cur is not None:
                cur["lines"].append(line)
            else:
                if not line.strip().startswith("# "):
                    intro_lines.append(line)
        if cur:
            raw_tasks.append(cur)

        formatted_tasks = [
            {
                "index": t["index"],
                "title": t["title"],
                "prompt": "\n".join(t["lines"]).strip().strip("-").strip(),
            }
            for t in raw_tasks
        ]

        solutions: list[dict] = []
        if sol_text:
            sol_cur: dict | None = None
            for line in sol_text.splitlines():
                hm = re.match(r"^##\s+(Bài\s*\d+.*)$", line.strip(), flags=re.IGNORECASE)
                if hm:
                    if sol_cur:
                        solutions.append({
                            "index": len(solutions),
                            "title": sol_cur["title"],
                            "fullText": "\n".join(sol_cur["lines"]).strip().strip("-").strip(),
                            "codeOnly": "",
                        })
                    sol_cur = {"title": hm.group(1).strip(), "lines": []}
                elif sol_cur is not None:
                    sol_cur["lines"].append(line)
            if sol_cur:
                solutions.append({
                    "index": len(solutions),
                    "title": sol_cur["title"],
                    "fullText": "\n".join(sol_cur["lines"]).strip().strip("-").strip(),
                    "codeOnly": "",
                })

        intro_text = "\n".join(intro_lines).strip().strip("-").strip()
        return {
            "ext": ext,
            "intro": intro_text,
            "tableDocs": [],
            "exercisePath": rel(ex_file),
            "solutionPath": rel(sol_file) if sol_file else None,
            "exerciseCode": ex_text,
            "solutionCode": sol_text,
            "setupSql": "",
            "tasks": formatted_tasks,
            "solutions": solutions,
        }

    setup_lines: list[str] = []
    tasks: list[dict] = []
    current_task: dict | None = None
    comment_prefix = "--" if ext == "sql" else "#"

    for line in ex_text.splitlines():
        m = re.match(rf"^{re.escape(comment_prefix)}\s*(Bài\s*\d+.*)$", line, flags=re.IGNORECASE)
        if m:
            if current_task:
                tasks.append(current_task)
            current_task = {
                "index": len(tasks),
                "title": m.group(1).strip().rstrip(":"),
                "promptLines": [line],
            }
        elif current_task is not None:
            if re.match(rf"^{re.escape(comment_prefix)}\s*=+\s*$", line):
                continue
            if line.lstrip().startswith(comment_prefix):
                current_task["promptLines"].append(line)
        else:
            setup_lines.append(line)

    if current_task:
        tasks.append(current_task)

    formatted_tasks = [
        {
            "index": t["index"],
            "title": t["title"],
            "prompt": "\n".join(
                re.sub(rf"^{re.escape(comment_prefix)}\s?", "", ln) for ln in t["promptLines"]
            ).strip(),
        }
        for t in tasks
    ]

    solutions: list[dict] = []
    if sol_text:
        if ext == "sql":
            # Split by '-- Bài N' markers (with optional '===' divider before it)
            chunks = re.split(r"(?=(?:^--\s*=+\s*\n)?^--\s*Bài\s*\d+)", sol_text, flags=re.MULTILINE | re.IGNORECASE)
            for chunk in chunks:
                trimmed = chunk.strip()
                if not trimmed:
                    continue
                hm = re.search(r"^--\s*(Bài\s*\d+[^\n]*)", trimmed, flags=re.MULTILINE | re.IGNORECASE)
                if hm:
                    # Extract pure SQL too so user can load or run solution if desired
                    sql_only = "\n".join(
                        ln for ln in trimmed.splitlines() if not ln.lstrip().startswith("--")
                    ).strip()
                    solutions.append({
                        "index": len(solutions),
                        "title": hm.group(1).strip(),
                        "fullText": trimmed,
                        "codeOnly": sql_only,
                    })

    intro, table_docs = parse_lab_docs(ex_text, comment_prefix)

    return {
        "ext": ext,
        "intro": intro,
        "tableDocs": table_docs,
        "exercisePath": rel(ex_file),
        "solutionPath": rel(sol_file) if sol_file else None,
        "exerciseCode": ex_text,
        "solutionCode": sol_text,
        "setupSql": "\n".join(setup_lines).strip() if ext == "sql" else "",
        "tasks": formatted_tasks,
        "solutions": solutions,
    }


def parse_roadmap(valid_note_paths: set[str]) -> list[dict]:
    roadmap_path = REPO_ROOT / "ROADMAP.md"
    if not roadmap_path.is_file():
        return []
    raw = roadmap_path.read_text(encoding="utf-8")
    # Strip HTML comments
    raw = re.sub(r"<!--.*?-->", "", raw, flags=re.DOTALL)

    quarters: list[dict] = []
    current_q: dict | None = None
    current_sec: str | None = None

    sec_map = {
        "Mục tiêu": "goals",
        "Đang học": "studying",
        "Đã xong": "done",
        "Ghi chú": "notes",
    }

    for line in raw.splitlines():
        qm = re.match(r"^##\s+(\d{4}-Q[1-4])\s*$", line.strip())
        if qm:
            if current_q:
                quarters.append(current_q)
            current_q = {"quarter": qm.group(1), "goals": [], "studying": [], "done": [], "notes": []}
            current_sec = None
            continue
        if current_q is None:
            continue
        sm = re.match(r"^###\s+(.+?)\s*$", line.strip())
        if sm:
            current_sec = sec_map.get(sm.group(1).strip())
            continue
        if current_sec and line.lstrip().startswith("-"):
            content = line.lstrip()[1:].strip()
            if not content:
                continue
            link_match = MD_LINK_RE.search(content)
            note_path = None
            route = None
            label = content
            if link_match:
                label = link_match.group(1)
                resolved = resolve_note_target(roadmap_path, link_match.group(2), valid_note_paths)
                if resolved:
                    note_path = resolved
                    route = route_for_note(resolved)
            current_q[current_sec].append({
                "text": content,
                "label": label,
                "notePath": note_path,
                "routePath": route,
            })

    if current_q:
        quarters.append(current_q)
    return quarters


def sync_assets() -> int:
    WEB_PUBLIC.mkdir(parents=True, exist_ok=True)
    ASSETS_DST.mkdir(parents=True, exist_ok=True)
    count = 0
    if ASSETS_SRC.is_dir():
        src_files = {p.name: p for p in ASSETS_SRC.iterdir() if p.is_file() and p.name.lower() != "readme.md"}
        for existing in list(ASSETS_DST.iterdir()):
            if existing.name not in src_files:
                existing.unlink()
        for name, src in src_files.items():
            dst = ASSETS_DST / name
            shutil.copy2(src, dst)
            count += 1

    # Sync lightweight Verzol mascot runtime assets (animations/*.webp, avatars, mascot, talk/base-*.png)
    if VERZOL_SRC.is_dir():
        for sub, pattern in (
            ("animations", "*.webp"),
            ("avatars", "*.png"),
            ("mascot", "*.png"),
            ("talk", "base-*.png"),
        ):
            s_dir = VERZOL_SRC / sub
            if not s_dir.is_dir():
                continue
            d_dir = VERZOL_DST / sub
            d_dir.mkdir(parents=True, exist_ok=True)
            for f in s_dir.glob(pattern):
                if f.name == "Verzol-xem-tat-ca.webp":
                    continue
                shutil.copy2(f, d_dir / f.name)
                count += 1
    return count


def main() -> int:
    use_utf8_console()

    raw_notes: dict[str, tuple[Path, dict, str]] = {}
    for path in iter_notes():
        top = path.relative_to(REPO_ROOT).parts[0]
        if top not in TYPE_DIRS.values():
            continue  # 00-inbox is private / unpublished
        try:
            meta, body = read_note(path)
        except FrontmatterError as exc:
            print(f"build_site_data: skipping {rel(path)}: {exc}", file=sys.stderr)
            continue
        raw_notes[rel(path)] = (path, meta, body)

    valid_paths = set(raw_notes.keys())
    backlinks: dict[str, set[str]] = {p: set() for p in valid_paths}
    edges_map: dict[tuple[str, str], str] = {}

    notes_out: list[dict] = []

    for note_path, (fs_path, meta, body) in sorted(raw_notes.items()):
        clean_body = LANG_SWITCH_LINE_RE.sub("", body.lstrip("\n"), count=1)

        if meta.get("type") == "lesson":
            summary = section_bullets(clean_body, "Mục tiêu bài học") or first_paragraph(clean_body)
        else:
            if "## Vì sao học" in clean_body:
                summary = (
                    first_paragraph(clean_body.split("## Vì sao học")[0])
                    or section_bullets(clean_body, "Vì sao học")
                    or first_paragraph(clean_body)
                )
            else:
                summary = first_paragraph(clean_body)

        related_resolved: list[str] = []
        for r_item in meta.get("related") or []:
            if isinstance(r_item, str):
                target = resolve_note_target(fs_path, r_item, valid_paths)
                if target and target != note_path:
                    related_resolved.append(target)
                    backlinks[target].add(note_path)
                    pair = tuple(sorted((note_path, target)))
                    edges_map[pair] = "related"

        # Inline markdown links
        for _, href in MD_LINK_RE.findall(clean_body):
            target = resolve_note_target(fs_path, href, valid_paths)
            if target and target != note_path:
                backlinks[target].add(note_path)
                pair = tuple(sorted((note_path, target)))
                edges_map.setdefault(pair, "inline")

        translation_resolved = None
        if isinstance(meta.get("translation"), str) and meta["translation"].strip():
            translation_resolved = resolve_note_target(fs_path, meta["translation"], valid_paths)

        created_dt = as_date(meta.get("created"))
        updated_dt = as_date(meta.get("updated"))

        notes_out.append({
            "path": note_path,
            "routePath": route_for_note(note_path),
            "title": str(meta.get("title", fs_path.stem)),
            "type": str(meta.get("type", "knowledge")),
            "domain": str(meta.get("domain", "general")),
            "tags": [str(t) for t in (meta.get("tags") or [])],
            "status": str(meta.get("status", "seed")),
            "confidence": str(meta.get("confidence", "low")),
            "lang": str(meta.get("lang", "vi")),
            "created": created_dt.isoformat() if created_dt else "",
            "updated": updated_dt.isoformat() if updated_dt else "",
            "sources": [str(s) for s in (meta.get("sources") or [])],
            "relatedPaths": list(dict.fromkeys(related_resolved)),
            "translationPath": translation_resolved,
            "summary": summary,
            "body": clean_body,
            "headings": extract_headings(clean_body),
            "checklists": extract_checklists(clean_body),
            "slug": slugify(str(meta.get("title", fs_path.stem))),
        })

    by_path = {n["path"]: n for n in notes_out}
    for n in notes_out:
        n["backlinkPaths"] = sorted(backlinks.get(n["path"], set()))

    # Courses
    courses_out: list[dict] = []
    courses_dir = REPO_ROOT / TYPE_DIRS["lesson"]
    if courses_dir.is_dir():
        for manifest_path in sorted(courses_dir.glob("*/course.yml")):
            c_data = load_yaml(manifest_path.read_text(encoding="utf-8")) or {}
            course_slug = manifest_path.parent.name
            lessons_out: list[dict] = []
            hub_note_path: str | None = None

            for idx, item in enumerate(c_data.get("lessons") or [], start=1):
                lesson_id = item.get("id")
                if not isinstance(lesson_id, str):
                    continue
                lesson_dir = manifest_path.parent / lesson_id
                lesson_rel = rel(lesson_dir / "lesson.md")
                lesson_note = by_path.get(lesson_rel)
                if not lesson_note:
                    continue

                if hub_note_path is None:
                    for rp in lesson_note["relatedPaths"]:
                        if rp.startswith("10-knowledge/"):
                            hub_note_path = rp
                            break

                quiz_path = lesson_dir / "quiz.yml"
                quiz_obj = None
                if quiz_path.is_file():
                    q_raw = load_yaml(quiz_path.read_text(encoding="utf-8")) or {}
                    quiz_obj = {
                        "lesson": str(q_raw.get("lesson", lesson_id)),
                        "questions": q_raw.get("questions") or [],
                    }

                lab_obj = parse_sql_lab(lesson_dir / "lab")

                lessons_out.append({
                    "id": lesson_id,
                    "number": idx,
                    "shortTitle": str(item.get("title", lesson_note["title"])),
                    "title": lesson_note["title"],
                    "notePath": lesson_rel,
                    "routePath": f"/courses/{course_slug}/{lesson_id}",
                    "summary": lesson_note["summary"],
                    "tags": lesson_note["tags"],
                    "updated": lesson_note["updated"],
                    "quiz": quiz_obj,
                    "lab": lab_obj,
                })

            courses_out.append({
                "slug": course_slug,
                "title": str(c_data.get("title", course_slug)),
                "description": str(c_data.get("description", "")).strip(),
                "goals": [str(g) for g in (c_data.get("goals") or [])],
                "prerequisites": [str(p) for p in (c_data.get("prerequisites") or [])],
                "estimatedHours": float(c_data.get("estimated_hours", 0)),
                "hubNotePath": hub_note_path,
                "lessons": lessons_out,
            })

    # Knowledge Graph (exclude .en duplicate nodes if their primary .md exists)
    graph_node_paths = {
        n["path"]
        for n in notes_out
        if not (n["lang"] == "en" and n["translationPath"] in by_path)
    }
    degree_count: dict[str, int] = {p: 0 for p in graph_node_paths}
    graph_edges: list[dict] = []
    for (src, dst), kind in sorted(edges_map.items()):
        if src in graph_node_paths and dst in graph_node_paths:
            graph_edges.append({"source": src, "target": dst, "kind": kind})
            degree_count[src] = degree_count.get(src, 0) + 1
            degree_count[dst] = degree_count.get(dst, 0) + 1

    graph_nodes = [
        {
            "id": n["path"],
            "label": n["title"],
            "type": n["type"],
            "domain": n["domain"],
            "status": n["status"],
            "confidence": n["confidence"],
            "routePath": n["routePath"],
            "degree": degree_count.get(n["path"], 0),
        }
        for n in notes_out
        if n["path"] in graph_node_paths
    ]

    asset_count = sync_assets()
    roadmap = parse_roadmap(valid_paths)

    payload = {
        "generatedAt": dt.datetime.now(dt.timezone.utc).isoformat(),
        "notes": notes_out,
        "courses": courses_out,
        "roadmap": roadmap,
        "graph": {
            "nodes": graph_nodes,
            "edges": graph_edges,
        },
    }

    OUT_JSON.parent.mkdir(parents=True, exist_ok=True)
    OUT_JSON.write_text(
        json.dumps(payload, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
        newline="\n",
    )
    print(
        f"build_site_data: {len(notes_out)} notes, {len(courses_out)} courses, "
        f"{len(graph_edges)} graph edges, {asset_count} assets -> {rel(OUT_JSON)}"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
