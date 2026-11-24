"""Create a new note from a template, or an English copy of an existing note.

Usage:
    python scripts/new_note.py finding "postgres null in unique"
    python scripts/new_note.py knowledge "window functions" --domain data-engineering
    python scripts/new_note.py glossary "CDC"
    python scripts/new_note.py lesson "joins" --course sql-fundamentals
    python scripts/new_note.py resource "designing data-intensive applications" --inbox
    python scripts/new_note.py --translate 10-knowledge/data-engineering/idempotent-data-pipeline.md

Destination:
    knowledge  -> 10-knowledge/<domain>/<slug>.md   (--domain required)
    finding    -> 20-findings/YYYY-MM-DD-<slug>.md
    experience -> 30-experience/<slug>.md
    lesson     -> 40-courses/<course>/<NN>-<slug>/lesson.md   (--course required)
    resource   -> 50-resources/<slug>.md
    glossary   -> 60-glossary/<slug>.md
    --inbox    -> 00-inbox/<slug>.md (any type; sort it out in the weekly review)
    --translate <note.md> -> <note>.en.md next to it, with section headings in
                 English and both files linked through the `translation` field.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import re
import sys
from pathlib import Path

from kb_common import (
    DOMAINS, EN_SUFFIX, INBOX_DIR, KNOWLEDGE_DOMAINS, REPO_ROOT, TEMPLATES_DIR, TYPE_DIRS,
    TYPES, FrontmatterError, rel, slugify, split_frontmatter, split_raw, use_utf8_console,
)

# Template section headings (Vietnamese) -> English, used by --translate.
HEADINGS_EN = {
    "Tóm tắt 1 câu": "One-line summary",
    "Vì sao học": "Why learn this",
    "Lộ trình học": "Learning path",
    "Thuật ngữ cần nắm": "Key terms",
    "Kiểm tra hiểu biết": "Understanding audit",
    "Lý thuyết": "Theory",
    "Ví dụ": "Examples",
    "Khi nào dùng, khi nào không": "When to use, when not to",
    "Liên quan": "Related",
    "Phát hiện": "Finding",
    "Bối cảnh": "Context",
    "Bằng chứng (code hoặc output)": "Evidence (code or output)",
    "Hệ quả": "Implications",
    "Chuyện gì xảy ra": "What happened",
    "Root cause": "Root cause",
    "Lần sau làm khác thế nào": "What to do differently next time",
    "Áp dụng được ở đâu khác": "Where else this applies",
    "Mục tiêu bài học": "Learning objectives",
    "Lab": "Lab",
    "Tóm tắt": "Summary",
    "Tự đúc kết vào hub note": "Distill into hub note",
    "Thông tin nguồn": "Source details",
    "Ý chính (viết lại bằng lời mình)": "Key ideas (in my own words)",
    "Trích dẫn đáng nhớ (tối đa 2)": "Memorable quotes (max 2)",
    "Đánh giá": "Assessment",
    "Định nghĩa": "Definition",
    "Dễ nhầm với": "Often confused with",
}


# --- new note from template ----------------------------------------------------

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


def create(args, parser: argparse.ArgumentParser, today: dt.date) -> int:
    if args.type == "knowledge" and not args.inbox and args.domain not in KNOWLEDGE_DOMAINS:
        parser.error(f"knowledge notes need --domain, one of: {', '.join(KNOWLEDGE_DOMAINS)}")
    if args.type == "lesson" and not args.inbox and not args.course:
        parser.error("lessons need --course, e.g. --course sql-fundamentals")

    slug = slugify(args.title)
    if not slug:
        parser.error("title produces an empty filename; use letters or digits")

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


# --- English copy of an existing note --------------------------------------------

def set_field(frontmatter: str, key: str, value: str, after: str | None = None) -> str:
    """Replace the `key:` line of raw frontmatter, or insert it after `after:` (else at the end).

    Works on text, not parsed YAML, so comments and formatting survive.
    """
    line = f"{key}: {value}"
    pattern = re.compile(rf"^{re.escape(key)}:.*$", re.MULTILINE)
    if pattern.search(frontmatter):
        return pattern.sub(lambda _: line, frontmatter, count=1)
    if after and (anchor := re.search(rf"^{re.escape(after)}:.*$", frontmatter, re.MULTILINE)):
        return frontmatter[:anchor.end()] + "\n" + line + frontmatter[anchor.end():]
    return frontmatter.rstrip("\n") + "\n" + line + "\n"


def english_headings(body: str) -> str:
    def swap(match: re.Match) -> str:
        return f"{match.group(1)} {HEADINGS_EN.get(match.group(2), match.group(2))}"
    # [ \t]* rather than \s*: \s also matches newlines and would eat the blank line after the heading.
    return re.sub(r"^(#{2,3}) (.+?)[ \t]*$", swap, body, flags=re.MULTILINE)


def note_text(frontmatter: str, switch_line: str, body: str, extra: str = "") -> str:
    parts = [f"---\n{frontmatter.rstrip(chr(10))}\n---\n", switch_line]
    if extra:
        parts.append(extra)
    parts.append(body.lstrip("\n"))
    return "\n".join(parts)


def translate(source: Path, today: dt.date) -> int:
    src = source.resolve()
    if not src.is_file() or src.suffix != ".md":
        sys.exit(f"Not a Markdown note: {source}")
    if src.name.endswith(EN_SUFFIX):
        sys.exit(f"{rel(src)} is already the English copy")

    text = src.read_text(encoding="utf-8")
    try:
        meta, _ = split_frontmatter(text)
        frontmatter, body = split_raw(text)
    except FrontmatterError as exc:
        sys.exit(f"{rel(src)}: {exc}. Fix it first (python scripts/validate.py).")
    if meta.get("lang", "vi") != "vi":
        sys.exit(f"{rel(src)} has lang '{meta.get('lang')}', expected 'vi'")
    if meta.get("translation"):
        sys.exit(f"{rel(src)} already has a translation: {meta['translation']}")

    target = src.with_name(src.name[: -len(".md")] + EN_SUFFIX)
    if target.exists():
        sys.exit(f"Already exists, not overwriting: {rel(target)}")

    en_fm = set_field(frontmatter, "lang", "en", after="confidence")
    en_fm = set_field(en_fm, "created", today.isoformat())
    en_fm = set_field(en_fm, "updated", today.isoformat())
    en_fm = set_field(en_fm, "translation", src.name)
    todo = "<!-- TODO: translate the text below from Vietnamese. Keep code, SQL and technical terms. Then delete this line. -->\n"
    en_text = note_text(en_fm, f"> Tiếng Việt: [{src.name}]({src.name})\n", english_headings(body), todo)

    vi_fm = set_field(frontmatter, "lang", "vi", after="confidence")
    vi_fm = set_field(vi_fm, "translation", target.name)
    vi_text = note_text(vi_fm, f"> English: [{target.name}]({target.name})\n", body)

    target.write_text(en_text, encoding="utf-8", newline="\n")
    src.write_text(vi_text, encoding="utf-8", newline="\n")
    print(f"Created {rel(target)} (headings in English, body still Vietnamese: translate it)")
    print(f"Linked  {rel(src)} -> {target.name}")
    return 0


def main() -> int:
    use_utf8_console()
    parser = argparse.ArgumentParser(description="Create a note from templates/<type>.md, or an English copy with --translate.")
    parser.add_argument("type", nargs="?", choices=TYPES)
    parser.add_argument("title", nargs="?", help="note title, Vietnamese allowed; the filename is slugified")
    parser.add_argument("--domain", choices=DOMAINS, help="required for knowledge notes")
    parser.add_argument("--course", help="course folder name under 40-courses/ (lessons only)")
    parser.add_argument("--inbox", action="store_true", help="put the note in 00-inbox/")
    parser.add_argument("--translate", type=Path, metavar="NOTE",
                        help="create NOTE's English copy (<name>.en.md) and link the pair")
    args = parser.parse_args()

    today = dt.date.today()
    if args.translate:
        if args.type or args.title:
            parser.error("--translate takes only the note path")
        return translate(args.translate, today)
    if not (args.type and args.title):
        parser.error("give a type and a title, or --translate <note>")
    return create(args, parser, today)


if __name__ == "__main__":
    sys.exit(main())
