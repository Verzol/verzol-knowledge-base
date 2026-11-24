"""Tests for audit_tools.py. Run: python -m unittest scripts/test_audit_tools.py"""

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))

from audit_tools import coverage, disputes, finalize  # noqa: E402

SUBTOPICS = ["Basics", "Merge", "Backfill", "Testing"]


def q(id_, subtopic, level, fmt="explain", **extra):
    return {"id": id_, "subtopic": subtopic, "level": level, "format": fmt, **extra}


def grading(rows, col, misconception_ids=("q9",)):
    per = [{
        "id": r[0], "subtopic": r[1], "level": r[2], "score": r[col], "confidence": 5 if r[0] in misconception_ids else 3,
        "misconception": r[0] in misconception_ids, "misconception_note": "append then dedupe is idempotent",
        "calibration": "overconfident" if r[0] in misconception_ids else "ok",
    } for r in rows]
    return {"per_question": per, "weakest_points": [{"subtopic": "Merge", "point": "match condition"}], "next_steps": ["reread MERGE docs"]}


ROWS = [  # id, subtopic, level, score A, score B
    ("q1", "Basics", "L1", 3, 3), ("q2", "Basics", "L2", 3, 3), ("q3", "Basics", "L3", 2, 2), ("q4", "Basics", "L4", 2, 3),
    ("q5", "Merge", "L1", 3, 3), ("q6", "Merge", "L2", 2, 2), ("q7", "Merge", "L3", 3, 1),
    ("q8", "Backfill", "L1", 2, 2), ("q9", "Backfill", "L2", 0, 0),
]


class Coverage(unittest.TestCase):
    def test_small_bank_has_gaps(self):
        problems = coverage({"questions": [q("q1", "Basics", "L1"), q("q2", "Basics", "L2", "feynman")]}, ["Basics"], 4)
        self.assertIn('subtopic "Basics" has no L5 question', problems)
        self.assertIn('only 0 "draw" question(s), need 2', problems)

    def test_rose_leak_and_duplicates(self):
        bank = {"questions": [q("a", "X", "L1", "spot-error", show_diagram="flowchart LR\nA-->B:::rose"), q("a", "X", "L2")]}
        problems = coverage(bank, ["X"], 2)
        self.assertIn("a: show_diagram marks the answer with the rose class", problems)
        self.assertIn("duplicate question ids", problems)


class Grading(unittest.TestCase):
    def setUp(self):
        self.a, self.b = grading(ROWS, 3), grading(ROWS, 4)

    def test_disputes(self):
        ids, agreement = disputes(self.a, self.b)
        self.assertEqual(ids, ["q7"])
        self.assertEqual(agreement, {"questions": 9, "exact": 7, "within_one": 8, "disputed": 1, "graders": 2})

    def test_finalize_with_adjudication(self):
        adj = {"per_question": [{**grading(ROWS, 3)["per_question"][6], "score": 1}]}
        r = finalize([self.a, self.b], adj, SUBTOPICS, 4)
        status = {p["subtopic"]: (p["level_reached"], p["status"]) for p in r["per_subtopic"]}
        self.assertEqual(status, {"Basics": ("L4", "met"), "Merge": ("L2", "partial"), "Backfill": ("L1", "not_met"), "Testing": ("none", "not_tested")})
        self.assertEqual(r["unresolved_disputes"], [])
        self.assertEqual(r["overall"]["suggested_confidence"], "low")
        self.assertEqual(r["overconfident"], ["q9 (Backfill, confidence 5, score 0)"])

    def test_unadjudicated_dispute_is_reported(self):
        r = finalize([self.a, self.b], None, SUBTOPICS, 4)
        self.assertEqual(r["unresolved_disputes"], ["q7"])

    def test_quick_mode_single_grader(self):
        r = finalize([self.a], None, SUBTOPICS, 4)
        self.assertEqual(r["agreement"]["graders"], 1)
        self.assertEqual({p["subtopic"]: p["level_reached"] for p in r["per_subtopic"]}["Merge"], "L3")

    def test_high_confidence_needs_all_met_and_no_misconception(self):
        rows = [(f"q{i}", "Basics", f"L{i}", 3, 3) for i in range(1, 5)]
        r = finalize([grading(rows, 3, ()), grading(rows, 4, ())], None, ["Basics"], 4)
        self.assertEqual(r["overall"]["suggested_confidence"], "high")


if __name__ == "__main__":
    unittest.main()
