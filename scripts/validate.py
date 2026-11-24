"""Validate notes, quizzes and course manifests.

Usage:
    python scripts/validate.py

Checks:
  - every .md note in the content folders (README files excluded) has
    frontmatter that matches the schema in CONVENTIONS.md
  - every path in `related` exists
  - every quiz.yml matches the quiz schema and every answer is a valid option key
  - every course.yml lists lessons that exist
  - the generated agent files (.claude/, .agents/agents/) match their sources in .agents/

Exit code 0 when clean, 1 when any error is found. Warnings do not fail.
"""

from __future__ import annotations

import sys
from collections import defaultdict
from pathlib import Path

import yaml

from kb_common import (
    CONFIDENCES, DIFFICULTIES, DOMAINS, EN_SUFFIX, FINDING_NAME_RE, INBOX_DIR, KEBAB_NAME_RE,
    KNOWLEDGE_DOMAINS, LANGS, OPTIONAL_FIELDS, QUESTION_TYPES, REPO_ROOT, REQUIRED_FIELDS,
    STATUSES, TYPE_DIRS, TYPES, FrontmatterError, as_date, iter_notes, iter_quizzes,
    load_yaml, read_note, rel, use_utf8_console,
)


class Report:
    def __init__(self) -> None:
        self.errors: dict[str, list[str]] = defaultdict(list)
        self.warnings: dict[str, list[str]] = defaultdict(list)

    def error(self, path: Path, msg: str) -> None:
        self.errors[rel(path)].append(msg)

    def warn(self, path: Path, msg: str) -> None:
        self.warnings[rel(path)].append(msg)

    @staticmethod
    def _count(bucket: dict[str, list[str]]) -> int:
        return sum(len(v) for v in bucket.values())

    def print_section(self, label: str, bucket: dict[str, list[str]]) -> None:
        if not bucket:
            return
        print(f"\n{label} ({self._count(bucket)})")
        for file, messages in sorted(bucket.items()):
            print(f"  {file}")
            for msg in messages:
                print(f"    - {msg}")


def is_str_list(value) -> bool:
    return isinstance(value, list) and all(isinstance(v, str) and v.strip() for v in value)


def list_problem(value) -> str:
    """Explain why a value is not a list of strings, naming YAML-coerced items."""
    if not isinstance(value, list):
        return "must be a list of strings (use [] when empty)"
    coerced = [v for v in value if not isinstance(v, str)]
    if coerced:
        # YAML 1.1 reads null/true/false/yes/no/on/off and bare numbers as non-strings.
        return f"items {coerced!r} are not strings; quote them or rename (null, yes, no, on, off, true, false are YAML keywords)"
    return "contains empty strings"


# --- notes ------------------------------------------------------------------

def check_note(path: Path, report: Report) -> None:
    try:
        meta, _ = read_note(path)
    except FrontmatterError as exc:
        report.error(path, str(exc))
        return
    except UnicodeDecodeError:
        report.error(path, "file is not valid UTF-8")
        return

    missing = [f for f in REQUIRED_FIELDS if f not in meta]
    for field in missing:
        report.error(path, f"missing field: {field}")
    for field in sorted(set(meta) - set(REQUIRED_FIELDS) - set(OPTIONAL_FIELDS)):
        report.warn(path, f"unknown field: {field}")

    title = meta.get("title")
    if "title" in meta and not (isinstance(title, str) and title.strip()):
        report.error(path, "title must be a non-empty string")

    note_type = meta.get("type")
    if "type" in meta and note_type not in TYPES:
        report.error(path, f"type '{note_type}' not in {list(TYPES)}")

    domain = meta.get("domain")
    if "domain" in meta and domain not in DOMAINS:
        report.error(path, f"domain '{domain}' not in {list(DOMAINS)}")

    if "status" in meta and meta["status"] not in STATUSES:
        report.error(path, f"status '{meta['status']}' not in {list(STATUSES)}")
    if "confidence" in meta and meta["confidence"] not in CONFIDENCES:
        report.error(path, f"confidence '{meta['confidence']}' not in {list(CONFIDENCES)}")

    for field in ("tags", "sources", "related"):
        if field in meta and not is_str_list(meta[field]):
            report.error(path, f"{field} {list_problem(meta[field])}")

    created = as_date(meta.get("created")) if "created" in meta else None
    updated = as_date(meta.get("updated")) if "updated" in meta else None
    if "created" in meta and created is None:
        report.error(path, f"created '{meta['created']}' is not a valid YYYY-MM-DD date")
    if "updated" in meta and updated is None:
        report.error(path, f"updated '{meta['updated']}' is not a valid YYYY-MM-DD date")
    if created and updated and updated < created:
        report.error(path, f"updated ({updated}) is earlier than created ({created})")

    if is_str_list(meta.get("related")):
        for link in meta["related"]:
            target = link.split("#", 1)[0]
            if not target:
                continue
            if target.startswith(("http://", "https://")):
                report.error(path, f"related must be a relative path, not a URL: {link}")
            elif not (path.parent / target).exists():
                report.error(path, f"related path does not exist: {link}")

    check_language(path, meta, report)
    check_location(path, note_type, domain, report)


def check_language(path: Path, meta: dict, report: Report) -> None:
    """lang matches the filename; a translation pair must point at each other."""
    lang = meta.get("lang")
    if "lang" in meta and lang not in LANGS:
        report.error(path, f"lang '{lang}' not in {list(LANGS)}")
        return
    is_en_file = path.name.endswith(EN_SUFFIX)
    if lang == "en" and not is_en_file:
        report.error(path, f"lang is 'en' but the filename does not end with {EN_SUFFIX}")
    if lang == "vi" and is_en_file:
        report.error(path, f"filename ends with {EN_SUFFIX} but lang is 'vi'")

    if "translation" not in meta:
        return
    link = meta["translation"]
    if not (isinstance(link, str) and link.strip()):
        report.error(path, "translation must be a relative path to the other-language note")
        return
    other = (path.parent / link).resolve()
    if not other.is_file():
        report.error(path, f"translation path does not exist: {link}")
        return
    try:
        other_meta, _ = read_note(other)
    except (FrontmatterError, UnicodeDecodeError):
        return  # the other file reports its own frontmatter error
    back = other_meta.get("translation")
    if not isinstance(back, str) or (other.parent / back).resolve() != path.resolve():
        report.error(path, f"{link} does not link back here in its 'translation' field")
    if other_meta.get("lang") == lang:
        report.error(path, f"translation {link} has the same lang '{lang}'")
    if other_meta.get("type") != meta.get("type"):
        report.error(path, f"translation {link} has a different type '{other_meta.get('type')}'")


def check_location(path: Path, note_type, domain, report: Report) -> None:
    parts = path.relative_to(REPO_ROOT).parts
    top = parts[0]
    if top == INBOX_DIR:
        return  # inbox accepts any type; it is sorted out during the weekly review

    expected_type = next((t for t, d in TYPE_DIRS.items() if d == top), None)
    if note_type in TYPES and note_type != expected_type:
        report.error(path, f"type '{note_type}' does not belong in {top}/ (expected '{expected_type}')")

    name = path.name
    if expected_type == "finding":
        if not FINDING_NAME_RE.match(name):
            report.error(path, "finding filename must be YYYY-MM-DD-short-slug.md (or .en.md)")
    elif not KEBAB_NAME_RE.match(name):
        report.error(path, "filename must be kebab-case (lowercase letters, digits, hyphens), ending .md or .en.md")

    if expected_type == "knowledge":
        if len(parts) != 3 or parts[1] not in KNOWLEDGE_DOMAINS:
            report.error(path, f"knowledge notes live in 10-knowledge/<domain>/, domain one of {list(KNOWLEDGE_DOMAINS)}")
        elif domain in DOMAINS and domain != parts[1]:
            report.error(path, f"domain '{domain}' does not match folder '{parts[1]}'")

    if expected_type == "lesson" and name not in ("lesson.md", "lesson.en.md"):
        report.error(path, "notes inside 40-courses/ must be named lesson.md (or lesson.en.md)")


# --- quizzes ----------------------------------------------------------------

def check_quiz(path: Path, report: Report) -> None:
    try:
        data = load_yaml(path.read_text(encoding="utf-8"))
    except (yaml.YAMLError, ValueError) as exc:
        report.error(path, f"invalid YAML: {exc}")
        return
    if not isinstance(data, dict):
        report.error(path, "quiz must be a YAML mapping with 'lesson' and 'questions'")
        return

    lesson = data.get("lesson")
    if not isinstance(lesson, str) or not lesson:
        report.error(path, "missing or empty 'lesson'")
    elif lesson != path.parent.name:
        report.error(path, f"lesson '{lesson}' does not match folder name '{path.parent.name}'")
    for key in sorted(set(data) - {"lesson", "questions"}):
        report.warn(path, f"unknown top-level key: {key}")

    questions = data.get("questions")
    if not isinstance(questions, list) or not questions:
        report.error(path, "'questions' must be a non-empty list")
        return

    seen_ids: set[str] = set()
    for index, q in enumerate(questions, start=1):
        where = f"question #{index}"
        if not isinstance(q, dict):
            report.error(path, f"{where}: must be a mapping")
            continue
        qid = q.get("id")
        if isinstance(qid, str) and qid:
            where = f"question {qid}"
            if qid in seen_ids:
                report.error(path, f"{where}: duplicate id")
            seen_ids.add(qid)
        else:
            report.error(path, f"{where}: missing 'id'")
        check_question(path, where, q, report)


def check_question(path: Path, where: str, q: dict, report: Report) -> None:
    allowed = {"id", "type", "prompt", "options", "answer", "explanation", "difficulty", "tags"}
    for key in sorted(set(q) - allowed):
        report.warn(path, f"{where}: unknown key '{key}'")

    qtype = q.get("type")
    if qtype not in QUESTION_TYPES:
        report.error(path, f"{where}: type '{qtype}' not in {list(QUESTION_TYPES)}")
        return
    for key in ("prompt", "explanation"):
        if not (isinstance(q.get(key), str) and q[key].strip()):
            report.error(path, f"{where}: '{key}' must be a non-empty string")
    if q.get("difficulty") not in DIFFICULTIES:
        report.error(path, f"{where}: difficulty '{q.get('difficulty')}' not in {list(DIFFICULTIES)}")
    if not is_str_list(q.get("tags")):
        report.error(path, f"{where}: tags {list_problem(q.get('tags'))}")

    answer = q.get("answer")
    if qtype == "short_answer":
        if "options" in q:
            report.error(path, f"{where}: short_answer must not have 'options'")
        if not ((isinstance(answer, str) and answer.strip()) or is_str_list(answer)):
            report.error(path, f"{where}: short_answer 'answer' must be a string or a list of accepted strings")
        return

    options = q.get("options")
    if not isinstance(options, dict) or len(options) < 2:
        report.error(path, f"{where}: 'options' must be a mapping with at least 2 entries")
        return
    bad_keys = [k for k in options if not isinstance(k, str)]
    if bad_keys:
        # YAML 1.1 turns keys like y/n/yes/no/on/off/true/false into booleans.
        report.error(path, f"{where}: option keys must be strings, got {bad_keys!r} (avoid y/n/yes/no/on/off/true/false)")
        return
    for key, text in options.items():
        if not (isinstance(text, str) and text.strip()):
            report.error(path, f"{where}: option '{key}' has empty text")
    if qtype == "true_false" and len(options) != 2:
        report.error(path, f"{where}: true_false must have exactly 2 options")

    if qtype == "multi_choice":
        if not (isinstance(answer, list) and answer):
            report.error(path, f"{where}: multi_choice 'answer' must be a non-empty list of option keys")
            return
        if len(set(map(str, answer))) != len(answer):
            report.error(path, f"{where}: duplicate keys in answer")
        for key in answer:
            if not isinstance(key, str) or key not in options:
                report.error(path, f"{where}: answer '{key}' is not an option key {list(options)}")
    else:
        if isinstance(answer, list):
            report.error(path, f"{where}: {qtype} 'answer' must be a single option key, not a list")
        elif not isinstance(answer, str) or answer not in options:
            report.error(path, f"{where}: answer '{answer}' is not an option key {list(options)}")


# --- courses ----------------------------------------------------------------

def check_course(path: Path, report: Report) -> None:
    try:
        data = load_yaml(path.read_text(encoding="utf-8"))
    except (yaml.YAMLError, ValueError) as exc:
        report.error(path, f"invalid YAML: {exc}")
        return
    if not isinstance(data, dict):
        report.error(path, "course.yml must be a YAML mapping")
        return
    for key in ("title", "description"):
        if not (isinstance(data.get(key), str) and data[key].strip()):
            report.error(path, f"'{key}' must be a non-empty string")
    for key in ("goals", "prerequisites"):
        if not is_str_list(data.get(key)):
            report.error(path, f"{key} {list_problem(data.get(key))}")
    hours = data.get("estimated_hours")
    if not isinstance(hours, (int, float)) or isinstance(hours, bool) or hours <= 0:
        report.error(path, "'estimated_hours' must be a positive number")

    lessons = data.get("lessons")
    if not isinstance(lessons, list) or not lessons:
        report.error(path, "'lessons' must be a non-empty ordered list")
        return
    for item in lessons:
        lesson_id = item.get("id") if isinstance(item, dict) else None
        if not isinstance(lesson_id, str):
            report.error(path, f"lesson entry needs an 'id': {item!r}")
            continue
        folder = path.parent / lesson_id
        for required in ("lesson.md", "quiz.yml"):
            if not (folder / required).is_file():
                report.error(path, f"lesson '{lesson_id}' is missing {required}")


def check_agent_files(report: Report) -> None:
    """Generated agent files must match .agents/ (see scripts/sync_agents.py)."""
    if not (REPO_ROOT / ".agents" / "targets.yml").exists():
        return
    from sync_agents import SyncError, drift
    try:
        problems = drift()
    except SyncError as exc:
        problems = [str(exc)]
    for problem in problems:
        report.error(REPO_ROOT / ".agents", problem)


def main() -> int:
    use_utf8_console()
    report = Report()

    notes = list(iter_notes())
    quizzes = list(iter_quizzes())
    courses = sorted((REPO_ROOT / TYPE_DIRS["lesson"]).rglob("course.yml"))

    for path in notes:
        check_note(path, report)
    for path in quizzes:
        check_quiz(path, report)
    for path in courses:
        check_course(path, report)
    check_agent_files(report)

    print("Validating knowledge base")
    print(f"  notes:   {len(notes)}")
    print(f"  quizzes: {len(quizzes)}")
    print(f"  courses: {len(courses)}")
    report.print_section("ERRORS", report.errors)
    report.print_section("WARNINGS", report.warnings)

    n_err, n_warn = report._count(report.errors), report._count(report.warnings)
    status = "FAILED" if n_err else "PASSED"
    print(f"\nResult: {status} ({n_err} errors, {n_warn} warnings)")
    return 1 if n_err else 0


if __name__ == "__main__":
    sys.exit(main())
