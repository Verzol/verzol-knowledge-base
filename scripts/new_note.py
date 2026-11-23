"""Create a new note from a template.

Usage:
    python scripts/new_note.py finding "postgres null in unique"
    python scripts/new_note.py knowledge "window functions" --domain data-engineering
    python scripts/new_note.py glossary "CDC"
    python scripts/new_note.py lesson "joins" --course sql-fundamentals
    python scripts/new_note.py resource "designing data-intensive applications" --inbox

Destination:
    knowledge  -> 10-knowledge/<domain>/<slug>.md   (--domain required)
    finding    -> 20-findings/YYYY-MM-DD-<slug>.md
    experience -> 30-experience/<slug>.md
    lesson     -> 40-courses/<course>/<NN>-<slug>/lesson.md   (--course required)
    resource   -> 50-resources/<slug>.md
    glossary   -> 60-glossary/<slug>.md
    --inbox    -> 00-inbox/<slug>.md (any type; sort it out in the weekly review)
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import re
import sys
from pathlib import Path

from kb_common import (
    DOMAINS, INBOX_DIR, KNOWLEDGE_DOMAINS, REPO_ROOT, TEMPLATES_DIR, TYPE_DIRS, TYPES,
    rel, slugify, use_utf8_console,
)


def destination(note_type: str, slug: str, today: dt.date, args) -> Path:
    if args.inbox:
        prefix = f"{today.isoformat()}-" if note_type == "finding" else ""
        return REPO_ROOT / INBOX_DIR / f"{prefix}{slug}.md"

    base = REPO_ROOT / TYPE_DIRS[note_type]
    if note_type == "knowledge":
        return base / args.domain / f"{slug}.md"
    if note_type == "finding":
        return base / f"{today.isoformat()}-{slug}.md"
    if note_type == "lesson":
        course_dir = base / args.course
        if not (course_dir / "course.yml").is_file():
            sys.exit(f"Course not found: {rel(course_dir)} (needs a course.yml)")
        numbers = [int(m.group(1)) for d in course_dir.iterdir()
                   if d.is_dir() and (m := re.match(r"^(\d{2})-", d.name))]
        number = max(numbers, default=0) + 1
        return course_dir / f"{number:02d}-{slug}" / "lesson.md"
    return base / f"{slug}.md"


def fill(template: str, title: str, domain: str | None, today: dt.date) -> str:
    text = template.replace('"{{title}}"', json.dumps(title, ensure_ascii=False))
    text = text.replace("{{title}}", title)
    text = text.replace('"{{date}}"', today.isoformat()).replace("{{date}}", today.isoformat())
    if domain:
        text = re.sub(r"^domain: .*$", f"domain: {domain}", text, count=1, flags=re.MULTILINE)
    return text


def main() -> int:
    use_utf8_console()
    parser = argparse.ArgumentParser(description="Create a note from templates/<type>.md")
    parser.add_argument("type", choices=TYPES)
    parser.add_argument("title", help="note title, Vietnamese allowed; the filename is slugified")
    parser.add_argument("--domain", choices=DOMAINS, help="required for knowledge notes")
    parser.add_argument("--course", help="course folder name under 40-courses/ (lessons only)")
    parser.add_argument("--inbox", action="store_true", help="put the note in 00-inbox/")
    args = parser.parse_args()

    if args.type == "knowledge" and not args.inbox and args.domain not in KNOWLEDGE_DOMAINS:
        parser.error(f"knowledge notes need --domain, one of: {', '.join(KNOWLEDGE_DOMAINS)}")
    if args.type == "lesson" and not args.inbox and not args.course:
        parser.error("lessons need --course, e.g. --course sql-fundamentals")

    slug = slugify(args.title)
    if not slug:
        parser.error("title produces an empty filename; use letters or digits")

    today = dt.date.today()
    target = destination(args.type, slug, today, args)
    if target.exists():
        sys.exit(f"Already exists, not overwriting: {rel(target)}")

    template_path = REPO_ROOT / TEMPLATES_DIR / f"{args.type}.md"
    content = fill(template_path.read_text(encoding="utf-8"), args.title, args.domain, today)

    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(content, encoding="utf-8", newline="\n")
    print(f"Created {rel(target)}")
    if args.type == "lesson" and not args.inbox:
        print("Next: add the lesson id to course.yml, then create quiz.yml and lab/ in that folder.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
