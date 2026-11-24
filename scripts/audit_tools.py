"""Deterministic steps of a /learn audit, shared by every AI tool.

Agents do the judgment (write questions, grade answers). Everything that is counting or
comparing happens here, so Claude Code, Antigravity CLI or any other tool get the same result.

  coverage   check that a question bank covers every subtopic and the required formats
  disputes   compare two independent gradings and list the answers an adjudicator must re-grade
  finalize   merge the gradings, compute the depth level per subtopic and the suggested confidence

Usage:
  python scripts/audit_tools.py coverage BANK --target L4 --subtopics "Basics" "Merge"
  python scripts/audit_tools.py disputes GRADES_A GRADES_B
  python scripts/audit_tools.py finalize GRADES_A [GRADES_B] [--adjudicated ADJ] --target L4 --subtopics ... [-o OUT]

Files are JSON (or YAML). A question bank is {"questions": [...]}; a grading is
{"per_question": [...], "weakest_points": [...], "next_steps": [...]}, as kb-grader returns them.
Note: .claude/workflows/learn-audit-prep.js and learn-audit-grade.js repeat the coverage and
dispute rules so a background run can act on them; keep both in sync with this file.
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import yaml

from kb_common import use_utf8_console

REQUIRED_FORMATS = {"draw": 2, "spot-error": 2, "fill-blank": 1, "predict": 1, "feynman": 1}


def lv(level) -> int:
    return int("".join(ch for ch in str(level) if ch.isdigit()) or 0)


def norm(s: str) -> str:
    return str(s).strip().lower()


def load(path: str) -> dict:
    return yaml.safe_load(Path(path).read_text(encoding="utf-8")) or {}


def coverage(bank: dict, subtopics: list[str], target: int) -> list[str]:
    qs = bank.get("questions") or []
    top = min(target + 1, 5)
    problems = []
    for s in subtopics:
        mine = [q for q in qs if norm(q.get("subtopic", "")) == norm(s)]
        for level in range(1, top + 1):
            if not any(lv(q.get("level")) == level for q in mine):
                problems.append(f'subtopic "{s}" has no L{level} question')
        if target >= 3 and not any(q.get("format") == "scenario" and lv(q.get("level")) >= 3 for q in mine):
            problems.append(f'subtopic "{s}" has no scenario at L3 or above')
        if target >= 5 and not any(q.get("format") == "feynman" for q in mine):
            problems.append(f'subtopic "{s}" has no feynman question (teach level)')
    for fmt, need in REQUIRED_FORMATS.items():
        n = sum(1 for q in qs if q.get("format") == fmt)
        if n < need:
            problems.append(f'only {n} "{fmt}" question(s), need {need}')
    for q in qs:
        if q.get("format") == "fill-blank" and not q.get("show_diagram"):
            problems.append(f"{q.get('id')}: fill-blank without show_diagram")
        if q.get("format") in ("draw", "fill-blank") and not q.get("reference_diagram"):
            problems.append(f"{q.get('id')}: {q.get('format')} without reference_diagram")
        if ":::rose" in (q.get("show_diagram") or "").replace(" ", ""):
            problems.append(f"{q.get('id')}: show_diagram marks the answer with the rose class")
    ids = [q.get("id") for q in qs]
    if len(set(ids)) != len(ids):
        problems.append("duplicate question ids")
    return problems


def by_id(grading: dict | None) -> dict:
    return {q["id"]: q for q in (grading or {}).get("per_question") or []}


def disputes(a: dict, b: dict) -> tuple[list[str], dict]:
    """Answers that differ by 2+ points, or where only one grader flags a misconception."""
    A, B = by_id(a), by_id(b)
    ids = list(dict.fromkeys([*A, *B]))
    disputed, exact, within_one = [], 0, 0
    for i in ids:
        x, y = A.get(i), B.get(i)
        if not x or not y:
            disputed.append(i)
            continue
        d = abs(x["score"] - y["score"])
        exact += d == 0
        within_one += d <= 1
        if d >= 2 or bool(x.get("misconception")) != bool(y.get("misconception")):
            disputed.append(i)
    return disputed, {"questions": len(ids), "exact": exact, "within_one": within_one, "disputed": len(disputed), "graders": 2}


def finalize(gradings: list[dict], adjudicated: dict | None, subtopics: list[str], target: int) -> dict:
    gradings = [g for g in gradings if g]
    if not gradings:
        raise ValueError("no grading to finalize")
    if len(gradings) == 2:
        disputed, agreement = disputes(*gradings)
        A, B = by_id(gradings[0]), by_id(gradings[1])
        final = {}
        for i in dict.fromkeys([*A, *B]):
            x, y = A.get(i), B.get(i)
            # Strict merge: keep the lower score when both graded the answer.
            final[i] = (x if x["score"] <= y["score"] else y) if x and y else (x or y)
        for q in (adjudicated or {}).get("per_question") or []:
            if q["id"] in disputed:
                final[q["id"]] = {**q, "adjudicated": True}
        unresolved = [i for i in disputed if not final[i].get("adjudicated")]
    else:
        final = by_id(gradings[0])
        agreement = {"questions": len(final), "exact": 0, "within_one": 0, "disputed": 0, "graders": 1}
        unresolved = []

    qs = list(final.values())
    weak = {norm(w["subtopic"]): w["point"] for g in gradings for w in g.get("weakest_points") or []}
    per_subtopic = []
    for s in subtopics:
        mine = [q for q in qs if norm(q.get("subtopic", "")) == norm(s)]
        asked = sorted({lv(q["level"]) for q in mine})
        reached = 0
        for level in asked:  # a level counts only if every question at it and below scored 2+
            if all(q["score"] >= 2 for q in mine if lv(q["level"]) <= level):
                reached = level
            else:
                break
        misconception = any(q.get("misconception") for q in mine)
        if not mine:
            status = "not_tested"
        elif misconception:
            status = "not_met"
        elif reached >= target:
            status = "met"
        elif reached >= 2:
            status = "partial"
        else:
            status = "not_met"
        per_subtopic.append({
            "subtopic": s, "target": f"L{target}", "level_reached": f"L{reached}" if reached else "none",
            "levels_tested": [f"L{x}" for x in asked], "status": status, "misconception": misconception,
            "weakest_point": weak.get(norm(s), ""),
        })

    tested = [p for p in per_subtopic if p["status"] != "not_tested"]
    met = sum(p["status"] == "met" for p in tested)
    misconceptions = [f"{q['id']}: {q.get('misconception_note') or q.get('note') or ''}" for q in qs if q.get("misconception")]
    overconfident = [f"{q['id']} ({q['subtopic']}, confidence {q['confidence']}, score {q['score']})" for q in qs if q.get("calibration") == "overconfident"]
    if tested and met == len(tested) and not misconceptions:
        confidence = "high"
    elif tested and met * 2 >= len(tested) and not misconceptions:
        confidence = "medium"
    else:
        confidence = "low"
    return {
        "per_question": qs,
        "per_subtopic": per_subtopic,
        "agreement": agreement,
        "unresolved_disputes": unresolved,
        "misconceptions": misconceptions,
        "overconfident": overconfident,
        "overall": {"met_subtopics": met, "tested_subtopics": len(tested), "total_subtopics": len(subtopics), "suggested_confidence": confidence},
        "next_steps": gradings[0].get("next_steps") or [],
    }


def main() -> int:
    use_utf8_console()
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="cmd", required=True)
    c = sub.add_parser("coverage")
    c.add_argument("bank")
    c.add_argument("--target", required=True)
    c.add_argument("--subtopics", nargs="+", required=True)
    d = sub.add_parser("disputes")
    d.add_argument("grades_a")
    d.add_argument("grades_b")
    f = sub.add_parser("finalize")
    f.add_argument("gradings", nargs="+", help="one or two grading files")
    f.add_argument("--adjudicated")
    f.add_argument("--target", required=True)
    f.add_argument("--subtopics", nargs="+", required=True)
    f.add_argument("-o", "--output")
    args = parser.parse_args()

    if args.cmd == "coverage":
        result = {"problems": coverage(load(args.bank), args.subtopics, lv(args.target))}
    elif args.cmd == "disputes":
        ids, agreement = disputes(load(args.grades_a), load(args.grades_b))
        result = {"disputed": ids, "agreement": agreement}
    else:
        if len(args.gradings) > 2:
            parser.error("finalize takes one or two grading files")
        adj = load(args.adjudicated) if args.adjudicated else None
        result = finalize([load(p) for p in args.gradings], adj, args.subtopics, lv(args.target))

    text = json.dumps(result, ensure_ascii=False, indent=1)
    if getattr(args, "output", None):
        Path(args.output).write_text(text, encoding="utf-8", newline="\n")
        print(f"wrote {args.output}")
    else:
        print(text)
    return 0


if __name__ == "__main__":
    sys.exit(main())
