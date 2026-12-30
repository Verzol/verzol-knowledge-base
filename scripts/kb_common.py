"""Shared helpers for the knowledge-base scripts.

Holds the frontmatter schema, the content folder map, and a small
frontmatter parser. Standard library + PyYAML only.
"""

from __future__ import annotations

import datetime as dt
import re
import sys
import unicodedata
from pathlib import Path

import yaml

REPO_ROOT = Path(__file__).resolve().parent.parent

# --- schema -----------------------------------------------------------------

TYPES = ("knowledge", "finding", "experience", "lesson", "resource", "glossary")
DOMAINS = ("data-engineering", "banking", "project-management", "english-teaching", "general")
KNOWLEDGE_DOMAINS = DOMAINS[:-1]
STATUSES = ("seed", "growing", "evergreen")
CONFIDENCES = ("low", "medium", "high")
LANGS = ("vi", "en")
EN_SUFFIX = ".en.md"  # English copy of a note lives next to it: note.md + note.en.md

REQUIRED_FIELDS = (
    "title", "type", "domain", "tags", "status", "confidence", "lang",
    "created", "updated", "sources", "related",
)
OPTIONAL_FIELDS = ("translation",)  # relative path to the other-language copy

QUESTION_TYPES = ("single_choice", "multi_choice", "true_false", "short_answer")
DIFFICULTIES = ("easy", "medium", "hard")

# --- folders ----------------------------------------------------------------

INBOX_DIR = "00-inbox"
TYPE_DIRS = {
    "knowledge": "10-knowledge",
    "finding": "20-findings",
    "experience": "30-experience",
    "lesson": "40-courses",
    "resource": "50-resources",
    "glossary": "60-glossary",
}
CONTENT_DIRS = (INBOX_DIR, *TYPE_DIRS.values())
TEMPLATES_DIR = "templates"

FINDING_NAME_RE = re.compile(r"^\d{4}-\d{2}-\d{2}-[a-z0-9]+(?:-[a-z0-9]+)*(?:\.en)?\.md$")
KEBAB_NAME_RE = re.compile(r"^[a-z0-9]+(?:-[a-z0-9]+)*(?:\.en)?\.md$")
DATE_RE = re.compile(r"^\d{4}-\d{2}-\d{2}$")


def use_utf8_console() -> None:
    """Windows consoles and pipes default to a legacy code page; force UTF-8."""
    for stream in (sys.stdout, sys.stderr, sys.stdin):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8")


class _StringDateLoader(yaml.SafeLoader):
    """SafeLoader that keeps dates as strings.

    Stock PyYAML turns `2026-11-23` into a date object and raises a bare
    ValueError (not YAMLError) on impossible dates like `2026-13-01`.
    Keeping dates as strings lets the validator report them cleanly.
    """


_StringDateLoader.yaml_implicit_resolvers = {
    first_char: [(tag, regexp) for tag, regexp in resolvers if tag != "tag:yaml.org,2002:timestamp"]
    for first_char, resolvers in yaml.SafeLoader.yaml_implicit_resolvers.items()
}


def load_yaml(text: str):
    return yaml.load(text, Loader=_StringDateLoader)  # noqa: S506 - safe loader subclass


class FrontmatterError(ValueError):
    pass


def split_raw(text: str) -> tuple[str, str]:
    """Return (frontmatter YAML text, body) without parsing. Raise FrontmatterError."""
    text = text.lstrip("﻿")
    if not text.startswith("---"):
        raise FrontmatterError("missing frontmatter (file must start with '---')")
    lines = text.splitlines(keepends=True)
    if lines[0].strip() != "---":
        raise FrontmatterError("first line must be exactly '---'")
    for i in range(1, len(lines)):
        if lines[i].strip() == "---":
            return "".join(lines[1:i]), "".join(lines[i + 1:])
    raise FrontmatterError("frontmatter is not closed with '---'")


def split_frontmatter(text: str) -> tuple[dict, str]:
    """Return (metadata, body). Raise FrontmatterError if missing or invalid."""
    raw, body = split_raw(text)
    try:
        meta = load_yaml(raw)
    except (yaml.YAMLError, ValueError) as exc:
        raise FrontmatterError(f"invalid YAML: {exc}") from exc
    if not isinstance(meta, dict):
        raise FrontmatterError("frontmatter must be a YAML mapping")
    return meta, body


def read_note(path: Path) -> tuple[dict, str]:
    return split_frontmatter(path.read_text(encoding="utf-8"))


def as_date(value) -> dt.date | None:
    """Accept a YAML date or a 'YYYY-MM-DD' string; return None if invalid."""
    if isinstance(value, dt.datetime):
        return value.date()
    if isinstance(value, dt.date):
        return value
    if isinstance(value, str) and DATE_RE.match(value):
        try:
            return dt.date.fromisoformat(value)
        except ValueError:
            return None
    return None


def iter_notes(root: Path = REPO_ROOT):
    """Yield every Markdown note in the content folders, README files and course lab files excluded."""
    lessons = root / TYPE_DIRS["lesson"]
    for folder in CONTENT_DIRS:
        base = root / folder
        if not base.is_dir():
            continue
        for path in sorted(base.rglob("*.md")):
            if path.name.lower() == "readme.md":
                continue
            # Text labs (lab/exercise.md, lab/solution.md) are lab files, not notes.
            if path.parent.name == "lab" and path.is_relative_to(lessons):
                continue
            yield path


def iter_quizzes(root: Path = REPO_ROOT):
    yield from sorted((root / TYPE_DIRS["lesson"]).rglob("quiz.yml"))


def rel(path: Path, root: Path = REPO_ROOT) -> str:
    """Repo-relative POSIX path, for stable output on Windows and Linux."""
    try:
        return path.resolve().relative_to(root.resolve()).as_posix()
    except ValueError:
        return path.as_posix()


def slugify(text: str) -> str:
    """Kebab-case ASCII slug. Handles Vietnamese diacritics (including đ)."""
    text = text.replace("đ", "d").replace("Đ", "D")
    text = unicodedata.normalize("NFKD", text)
    text = "".join(ch for ch in text if not unicodedata.combining(ch))
    text = re.sub(r"[^a-zA-Z0-9]+", "-", text).strip("-").lower()
    return re.sub(r"-{2,}", "-", text)
