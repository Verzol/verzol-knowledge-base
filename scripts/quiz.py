"""Take a quiz in the terminal.

Usage:
    python scripts/quiz.py 40-courses/sql-fundamentals/01-environment-relational-model/quiz.yml
    python scripts/quiz.py 40-courses/sql-fundamentals/01-environment-relational-model/quiz.yml --shuffle
    python scripts/quiz.py --course 40-courses/sql-fundamentals

Answers:
    single_choice / true_false : one option key, e.g. b
    multi_choice               : several keys separated by comma or space, e.g. a,c
    short_answer               : free text (case and extra spaces are ignored)

Each finished quiz appends one row to scripts/.quiz-history.csv
(date, quiz, correct, total, score_pct). The file is gitignored.
"""

from __future__ import annotations

import argparse
import csv
import datetime as dt
import random
import re
import sys
from pathlib import Path

import yaml

from kb_common import rel, use_utf8_console

HISTORY_FILE = Path(__file__).resolve().parent / ".quiz-history.csv"
HISTORY_HEADER = ["date", "quiz", "correct", "total", "score_pct"]


class StdinClosed(Exception):
    pass


def ask(prompt: str) -> str:
    try:
        answer = input(prompt)
    except EOFError:
        print()
        raise StdinClosed from None
    if not sys.stdin.isatty():
        print(answer)  # echo piped answers so the transcript is readable
    return answer.strip()


def normalize_text(text: str) -> str:
    text = text.strip().strip("`'\"").rstrip(";").strip()
    return re.sub(r"\s+", " ", text).casefold()


def parse_keys(raw: str) -> list[str]:
    return [k for k in re.split(r"[\s,;]+", raw.strip().lower()) if k]


def show_question(number: int, total: int, q: dict) -> None:
    print(f"\n[{number}/{total}] ({q['type']}, {q.get('difficulty', '?')})")
    print(q["prompt"].rstrip())
    for key, text in (q.get("options") or {}).items():
        print(f"  {key}) {text}")


def read_answer(q: dict):
    """Return the user's answer: str, or a set of keys for multi_choice.

    Re-prompts on invalid option keys. Raises StdinClosed when input ends.
    """
    qtype = q["type"]
    options = {str(k).lower(): k for k in (q.get("options") or {})}
    if qtype == "short_answer":
        return ask("Trả lời: ")
    if qtype == "multi_choice":
        hint = "Chọn một hoặc nhiều (vd: a,c): "
    else:
        hint = f"Chọn ({'/'.join(options.values())}): "
    while True:
        keys = parse_keys(ask(hint))
        if not keys:
            print("  Chưa nhập đáp án.")
            continue
        if any(k not in options for k in keys):
            print(f"  Lựa chọn không hợp lệ. Chỉ dùng: {', '.join(options.values())}")
            continue
        if qtype != "multi_choice" and len(keys) != 1:
            print("  Câu này chỉ chọn một đáp án.")
            continue
        return {options[k] for k in keys} if qtype == "multi_choice" else options[keys[0]]


def is_correct(q: dict, answer) -> bool:
    expected = q["answer"]
    if q["type"] == "short_answer":
        accepted = expected if isinstance(expected, list) else [expected]
        return normalize_text(answer) in {normalize_text(a) for a in accepted}
    if q["type"] == "multi_choice":
        return answer == set(expected)
    return answer == expected


def format_expected(q: dict) -> str:
    expected = q["answer"]
    if q["type"] == "short_answer":
        return " | ".join(expected) if isinstance(expected, list) else expected
    keys = expected if isinstance(expected, list) else [expected]
    return "; ".join(f"{k}) {q['options'][k]}" for k in keys)


def load_quiz(path: Path) -> dict:
    data = yaml.safe_load(path.read_text(encoding="utf-8"))
    if not isinstance(data, dict) or not isinstance(data.get("questions"), list):
        raise SystemExit(f"{path}: not a valid quiz file (run scripts/validate.py)")
    return data


def run_quiz(path: Path, shuffle: bool) -> tuple[int, int]:
    data = load_quiz(path)
    questions = list(data["questions"])
    if shuffle:
        random.shuffle(questions)

    print("=" * 60)
    print(f"Quiz: {data.get('lesson', path.parent.name)}  ({rel(path)})")
    print("=" * 60)

    correct = 0
    for number, q in enumerate(questions, start=1):
        show_question(number, len(questions), q)
        answer = read_answer(q)  # raises StdinClosed if input ends mid-quiz
        if is_correct(q, answer):
            correct += 1
            print("  -> Đúng.")
        else:
            print(f"  -> Sai. Đáp án: {format_expected(q)}")
        print(f"  Giải thích: {q['explanation'].strip()}")

    total = len(questions)
    pct = round(100 * correct / total) if total else 0
    print(f"\nKết quả: {correct}/{total} ({pct}%)")
    save_history(rel(path), correct, total, pct)
    return correct, total


def save_history(quiz: str, correct: int, total: int, pct: int) -> None:
    new_file = not HISTORY_FILE.exists()
    with HISTORY_FILE.open("a", newline="", encoding="utf-8") as fh:
        writer = csv.writer(fh)
        if new_file:
            writer.writerow(HISTORY_HEADER)
        writer.writerow([dt.datetime.now().strftime("%Y-%m-%d %H:%M"), quiz, correct, total, pct])


def course_quizzes(course_dir: Path) -> list[Path]:
    manifest = course_dir / "course.yml"
    if not manifest.is_file():
        raise SystemExit(f"{course_dir}: no course.yml found")
    course = yaml.safe_load(manifest.read_text(encoding="utf-8")) or {}
    paths = []
    for item in course.get("lessons", []):
        quiz = course_dir / item["id"] / "quiz.yml"
        if quiz.is_file():
            paths.append(quiz)
        else:
            print(f"Bỏ qua {item['id']}: không có quiz.yml")
    return paths


def main() -> int:
    use_utf8_console()
    parser = argparse.ArgumentParser(description="Take a quiz from a quiz.yml file.")
    target = parser.add_mutually_exclusive_group(required=True)
    target.add_argument("quiz", nargs="?", type=Path, help="path to a quiz.yml file")
    target.add_argument("--course", type=Path, help="course folder: run every quiz listed in course.yml")
    parser.add_argument("--shuffle", action="store_true", help="shuffle question order")
    args = parser.parse_args()

    paths = course_quizzes(args.course) if args.course else [args.quiz]
    for path in paths:
        if not path.is_file():
            raise SystemExit(f"Not found: {path}")

    results = []
    try:
        for path in paths:
            results.append(run_quiz(path, args.shuffle))
    except KeyboardInterrupt:
        print("\nĐã dừng. Quiz đang làm dở không được lưu.")
        return 130
    except StdinClosed:
        print("Hết input trước khi làm xong. Quiz đang làm dở không được lưu.")
        return 1

    if len(results) > 1:
        correct = sum(c for c, _ in results)
        total = sum(t for _, t in results)
        print(f"\nTổng cả khoá: {correct}/{total} ({round(100 * correct / total) if total else 0}%)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
