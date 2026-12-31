"""Regression coverage for the native adversarial evidence and launcher."""
import json
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

from chaos_adversarial import CASES, PREFIX, inspect_adversarial
from run_chaos import run_adversarial


def records(seed=42, failure=None):
    yield {"event": "start", "seed": seed, "case_count": len(CASES)}
    checks = failures = 0
    for case, ids in CASES.items():
        yield {"event": "case_start", "case": case}
        case_failures = 0
        for name in ids:
            yield {"event": "attempt", "case": case, "id": name, "tick": checks}
            ok = (case, name) != failure
            checks += 1
            case_failures += int(not ok)
            failures += int(not ok)
            yield {"event": "result", "case": case, "id": name, "ok": ok,
                   "detail": "simulated assertion", "tick": checks,
                   "energy_j": 20, "storage_kg": 0}
            if not ok:
                break
        yield {"event": "case_end", "case": case, "failures": case_failures}
    yield {"event": "end", "cases": len(CASES), "checks": checks, "failures": failures}


def log(events):
    return "\n".join(PREFIX + json.dumps(event) for event in events) + "\n"


class AdversarialTests(unittest.TestCase):
    def test_complete_case_evidence(self):
        result = inspect_adversarial(0, log(records()), 42)
        self.assertEqual(result["classification"], "PASS", result)
        self.assertEqual(result["checks"], sum(map(len, CASES.values())))
        self.assertEqual(len(result["cases_completed"]), 7)

    def test_seeded_reordering_and_refusal_order(self):
        rows = list(records())
        end = rows.pop()
        start = rows.pop(0)
        groups = []
        while rows:
            stop = next(i for i, r in enumerate(rows) if r["event"] == "case_end")
            groups.append(rows[:stop + 1])
            rows = rows[stop + 1:]
        # Case order and the fresh refusal burst can legitimately be shuffled.
        fresh = groups[0]
        pairs = [fresh[i:i + 2] for i in range(1, len(fresh) - 1, 2)]
        groups[0] = [fresh[0], *[row for pair in reversed(pairs) for row in pair], fresh[-1]]
        shuffled = [start, *[row for group in reversed(groups) for row in group], end]
        self.assertEqual(inspect_adversarial(0, log(shuffled), 42)["classification"], "PASS")
        self.assertEqual(inspect_adversarial(0, log(shuffled), 43)["classification"], "ENVIRONMENT_FAILURE")

    def test_failed_check_is_a_game_failure_even_if_case_stops_early(self):
        result = inspect_adversarial(1, log(records(failure=("factory_lab", "start_fabrication"))), 42)
        self.assertEqual(result["classification"], "FAIL", result)
        self.assertEqual(result["failed_checks"][0]["id"], "start_fabrication")
        self.assertNotEqual(inspect_adversarial(0, log(records(failure=("factory_lab", "start_fabrication"))), 42)["classification"], "PASS")

    def test_no_false_pass_for_missing_or_corrupt_evidence(self):
        rows = list(records())
        for events in (rows[1:], rows[:-1], rows + [rows[-1]],
                       rows[:2] + rows[3:], rows[:3] + rows[4:], rows[:4] + [rows[2]] + rows[4:],
                       [dict(r, ok=1) if r["event"] == "result" else r for r in rows],
                       [dict(r, energy_j=float("nan")) if r["event"] == "result" else r for r in rows],
                       [dict(r, storage_kg=-1) if r["event"] == "result" else r for r in rows],
                       [r for r in rows if r.get("case") != "orbit_guard"]):
            with self.subTest(length=len(events)):
                self.assertNotEqual(inspect_adversarial(0, log(events), 42)["classification"], "PASS")
        self.assertEqual(inspect_adversarial(0, log(rows) + PREFIX + "invalid", 42)["classification"], "ENVIRONMENT_FAILURE")

    def test_incomplete_run_retains_last_attempt(self):
        rows = list(records())
        result = inspect_adversarial(None, log(rows[:3]), 42)
        self.assertEqual(result["classification"], "ENVIRONMENT_FAILURE")
        self.assertEqual(result["last_attempt"], "premature_launch")
        self.assertEqual(result["last_completed"], "")
        self.assertEqual(inspect_adversarial(2, log(rows), 42)["classification"], "ENVIRONMENT_FAILURE")
        self.assertEqual(inspect_adversarial(0, log(rows) + "ERROR: native exception", 42)["classification"], "REVIEW_REQUIRED")

    def test_adversarial_launcher_fresh_marker_and_budget(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            (root / "project.godot").touch()
            out = root / "out"

            def fake(cmd, **kwargs):
                self.assertIn("res://earned_eye/chaos_adversarial.gd", cmd)
                self.assertIn("--seed=42", cmd)
                self.assertNotIn("--from-save", cmd)
                self.assertEqual(kwargs["timeout"], 600)
                sandbox = out / "sandbox"
                self.assertEqual(kwargs["env"]["APPDATA"], str(sandbox))
                self.assertEqual(kwargs["env"]["XDG_DATA_HOME"], str(sandbox))
                self.assertEqual((sandbox / ".everward-chaos-adversarial").read_bytes(),
                                 b"everward.chaos-adversarial/1\n")
                kwargs["stdout"].write(log(records()))
                return subprocess.CompletedProcess(cmd, 0)

            with patch("run_chaos.subprocess.run", side_effect=fake):
                report = run_adversarial(root / "godot", root, out, 42, 600, "fixture")
            self.assertEqual(report["classification"], "PASS")
            self.assertEqual(report["reported_build_id"], "fixture")
            self.assertEqual(json.loads((out / "report.json").read_text()), report)
            with self.assertRaises(FileExistsError):
                run_adversarial(root / "godot", root, out, 42, 600)
            for seed, timeout in ((-1, 600), (2**31, 600), (42, 601), (42, 0)):
                with self.assertRaises(ValueError):
                    run_adversarial(root / "godot", root, root / "bad", seed, timeout)


if __name__ == "__main__":
    unittest.main()
