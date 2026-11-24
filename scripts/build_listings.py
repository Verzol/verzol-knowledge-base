"""Generate Quarto listing data from note frontmatter.

Runs automatically as the Quarto `pre-render` step (see _quarto.yml).
Can also be run by hand: python scripts/build_listings.py

Why this exists: Quarto listings sort and filter on `date` and `categories`,
while our schema uses `created` / `updated` and `tags`. This script maps one
to the other and writes `listing.yml` / `listing-recent.yml` files (gitignored;
not named with a leading "_", which Quarto would skip). 00-inbox/ is never published.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

import yaml

from kb_common import (
    REPO_ROOT, TYPE_DIRS, FrontmatterError, as_date, iter_notes, read_note, rel,
    use_utf8_console,
)

RECENT_COUNT = 5
SECTION_DATE_FIELD = {  # which frontmatter date a section is sorted by
    "knowledge": "updated",
    "finding": "created",
    "experience": "created",
    "glossary": "updated",
}


def first_paragraph(body: str, limit: int = 180) -> str:
    """First line of prose, skipping headings, quotes, code fences and comments."""
    in_code = False
    for line in body.splitlines():
        stripped = line.strip()
        if stripped.startswith("```"):
            in_code = not in_code
            continue
        if in_code or not stripped or stripped.startswith(("#", ">", "<!--", "|", "-", "*", "!")):
            continue
        text = re.sub(r"\[([^\]]+)\]\([^)]*\)", r"\1", stripped)  # drop link targets
        text = text.replace("**", "").replace("`", "")
        return text if len(text) <= limit else text[: limit - 3].rstrip() + "..."
    return ""


def section_bullets(body: str, heading: str, limit: int = 180) -> str:
    """Join the bullet items under `## heading`, e.g. a lesson's goals."""
    items, inside = [], False
    for line in body.splitlines():
        if line.startswith("## "):
            inside = line[3:].strip() == heading
            continue
        if inside and line.lstrip().startswith("- ") and line.strip() != "-":
            items.append(line.strip()[2:].replace("`", "").rstrip("."))
    text = "; ".join(items)
    return text if len(text) <= limit else text[: limit - 3].rstrip() + "..."


def href(note: Path, page_dir: Path) -> str:
    """Link to the rendered .html page, relative to the listing page folder."""
    return note.with_suffix(".html").relative_to(page_dir).as_posix()


def load_notes() -> list[dict]:
    notes = []
    for path in iter_notes():
        if path.relative_to(REPO_ROOT).parts[0] not in TYPE_DIRS.values():
            continue  # skip 00-inbox
        try:
            meta, body = read_note(path)
        except FrontmatterError as exc:
            print(f"build_listings: skipping {rel(path)}: {exc}", file=sys.stderr)
            continue
        if meta.get("type") == "lesson":
            summary = section_bullets(body, "Mục tiêu bài học") or first_paragraph(body)
        else:
            summary = first_paragraph(body)
        notes.append({"path": path, "meta": meta, "summary": summary})
    return notes


def item(note: dict, page_dir: Path, date_field: str) -> dict:
    meta = note["meta"]
    date = as_date(meta.get(date_field))
    # Language first, so the site's category filter can show only vi or only en notes.
    categories = [meta.get("lang", "vi"), meta.get("domain", "general"), *(meta.get("tags") or [])]
    return {
        "title": str(meta.get("title", note["path"].stem)),
        "path": href(note["path"], page_dir),
        "description": note["summary"],
        "date": date.isoformat() if date else "",
        "categories": list(dict.fromkeys(str(c) for c in categories)),  # dedupe, keep order
    }


def write(path: Path, items: list[dict]) -> None:
    path.write_text(
        yaml.safe_dump(items, allow_unicode=True, sort_keys=False, width=1000),
        encoding="utf-8",
        newline="\n",
    )
    print(f"build_listings: {rel(path)} ({len(items)} items)")


def build_sections(notes: list[dict]) -> None:
    for note_type, date_field in SECTION_DATE_FIELD.items():
        page_dir = REPO_ROOT / TYPE_DIRS[note_type]
        items = [item(n, page_dir, date_field) for n in notes if n["meta"].get("type") == note_type]
        items.sort(key=lambda i: (i["date"], i["title"]), reverse=True)
        write(page_dir / "listing.yml", items)


def build_courses(notes: list[dict]) -> None:
    courses_dir = REPO_ROOT / TYPE_DIRS["lesson"]
    by_path = {n["path"].resolve(): n for n in notes}
    items = []
    for manifest in sorted(courses_dir.glob("*/course.yml")):
        course = yaml.safe_load(manifest.read_text(encoding="utf-8")) or {}
        for number, lesson in enumerate(course.get("lessons", []), start=1):
            lesson_md = (manifest.parent / lesson["id"] / "lesson.md").resolve()
            note = by_path.get(lesson_md)
            if note is None:
                continue
            entry = item(note, courses_dir, "updated")
            entry["title"] = f"{course.get('title', manifest.parent.name)} {number:02d}: {entry['title']}"
            entry["categories"] = [course.get("title", manifest.parent.name)]
            items.append(entry)
    write(courses_dir / "listing.yml", items)


def build_recent(notes: list[dict]) -> None:
    items = [item(n, REPO_ROOT, "updated") for n in notes]
    items.sort(key=lambda i: (i["date"], i["title"]), reverse=True)
    write(REPO_ROOT / "listing-recent.yml", items[:RECENT_COUNT])


def main() -> int:
    use_utf8_console()
    notes = load_notes()
    build_sections(notes)
    build_courses(notes)
    build_recent(notes)
    return 0


if __name__ == "__main__":
    sys.exit(main())
