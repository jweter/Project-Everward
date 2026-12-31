"""Regression coverage for strict CHAOS-05 evidence admission and replay."""
import json
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

from chaos_conservation import (CASES, CONSERVATION_CASES, RESTORE_ACTIONS, COMMON, PREFIX, canonical_plan, exact_match,
                                fingerprint, inspect_conservation)
from run_conservation import FIXTURES, execute, replay_cases, run_cases

SHA = "a" * 40


def events(case, plan=None, failure=None):
    plan = canonical_plan(case) if plan is None else plan
    rows = [{"event": "start", "case": case, "plan": plan}]
    tick=0
    checkpoint_tick=1
    for i, action in enumerate(plan):
        rows.append({"event": "attempt", "case": case, "action": action, "index": i, "tick": tick})
        checks = [{"id": name, "actual": 1, "expected": 1, "tolerance": tol, "ok": True}
                  for name, tol in CASES[case][action] + COMMON]
        tick += 1
        if (case, action) in RESTORE_ACTIONS:
            tick = checkpoint_tick
            check = next(c for c in checks if c["id"] == "restored_tick")
            check.update(actual=tick, expected=checkpoint_tick)
        unchanged = next((c for c in checks if c["id"] == "tick_unchanged"), None)
        if unchanged:
            tick = rows[-1]["tick"]
            unchanged.update(actual=tick, expected=tick)
        failed = action == failure
        if failed:
            checks[0].update(actual=0, ok=False)
        rows.append({"event": "result", "case": case, "action": action, "index": i,
                     "tick": tick, "ok": not failed, "checks": checks, "job": "", "detail": "",
                     "energy_j": 10, "energy_capacity_j": 20, "storage_kg": 1, "storage_capacity_kg": 2})
        if failed:
            break
    rows.append({"event": "end", "case": case, "completed": i+1, "failed": int(failed)})
    return rows


def log(rows):
    return "\n".join(PREFIX + json.dumps(row) for row in rows)


class TraceTests(unittest.TestCase):
    def test_all_catalogs_complete_and_prefix_never_full(self):
        for case in CASES:
            with self.subTest(case=case):
                plan = canonical_plan(case)
                full = inspect_conservation(0, log(events(case)), case, plan)
                self.assertEqual(full["classification"], "PASS")
                self.assertEqual(full["checks"], sum(len(v)+len(COMMON) for v in CASES[case].values()))
                self.assertEqual(inspect_conservation(0, log(events(case, plan[:1])),
                                                      case, plan[:1])["classification"], "PASS_PREFIX")

    def test_failure_exact_prefix_and_divergence(self):
        case = "power"
        plan = canonical_plan(case)
        original = inspect_conservation(1, log(events(case, failure=plan[2])), case, plan)
        self.assertEqual(original["classification"], "FAIL")
        self.assertEqual(original["failures"][0]["fingerprint"],
                         fingerprint(case, plan[2], CASES[case][plan[2]][0][0]))
        prefix = original["executed_plan"]
        replay = inspect_conservation(1, log(events(case, prefix, plan[2])), case, prefix)
        self.assertTrue(exact_match(original, replay))
        changed = events(case, prefix, plan[2])
        changed[2]["energy_j"] = 11
        self.assertFalse(exact_match(original, inspect_conservation(1, log(changed), case, prefix)))
        self.assertFalse(exact_match(original, inspect_conservation(0, log(events(case, prefix)), case, prefix)))

    def test_malformed_evidence_never_green(self):
        case = "parcels"
        plan = canonical_plan(case)
        def reject(rows, code=0):
            self.assertEqual(inspect_conservation(code, log(rows), case, plan)["classification"], "INCONCLUSIVE")
        reject(events(case)[:-1])
        reject(events(case)[1:])
        reject(events(case), 2)
        reject(events(case), 1)
        rows = events(case); rows[2]["checks"].pop(); reject(rows)
        rows = events(case); rows[2]["checks"][1] = rows[2]["checks"][0]; reject(rows)
        rows = events(case); rows[2]["checks"][0]["tolerance"] = 10; reject(rows)
        rows = events(case); rows[2]["checks"][0]["actual"] = 999; reject(rows)
        rows = events(case); rows[2]["energy_j"] = 999; reject(rows)
        rows = events(case); rows[2]["storage_capacity_kg"] = -0.0000000001; reject(rows)
        rows = events(case); rows[3]["tick"] = 0; reject(rows)
        rows = events(case); rows[-1]["completed"] += 1; reject(rows)
        rows = events(case); rows.append(rows[-1]); reject(rows)
        self.assertEqual(inspect_conservation(0, PREFIX + "{", case, plan)["classification"], "INCONCLUSIVE")
        self.assertEqual(inspect_conservation(0, log(events(case)), case, plan[::-1])["classification"], "INCONCLUSIVE")
        self.assertEqual(inspect_conservation(0, log(events(case))+"\nCHAOS_CONSERVATION_REFUSED",
                                              case, plan)["classification"], "INCONCLUSIVE")


class RunnerTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.repo = self.root / "repo"
        self.repo.mkdir()
        self.binary = self.root / "native"
        self.binary.write_bytes(b"test executable")
        for name in FIXTURES:
            p = self.repo / name
            p.parent.mkdir(parents=True, exist_ok=True)
            p.write_bytes(name.encode())
        self.source = self.root / "source"
        self.out = self.root / "replay"
        self.calls = []
        self.failure = None

    def native(self, cmd, **args):
        self.assertEqual(cmd[:2], [str(self.binary.resolve()), "--case"])
        self.assertEqual(cmd[3], "--plan")
        self.assertEqual(args["cwd"], self.repo)
        self.assertGreaterEqual(args["timeout"], 1)
        self.assertLessEqual(args["timeout"], 120)
        case, plan = cmd[2], cmd[4].split(",")
        self.calls.append((case, plan))
        failure = self.failure if self.failure in plan else None
        args["stdout"].write(log(events(case, plan, failure)).encode())
        return subprocess.CompletedProcess(cmd, int(bool(failure)))

    def record(self, **kwargs):
        return run_cases(self.binary, self.repo, self.source, SHA, **kwargs)

    def replay(self, **kwargs):
        return replay_cases(self.binary, self.repo, self.source, self.out, SHA, **kwargs)

    def test_fresh_processes_and_exact_records(self):
        with patch("run_conservation.subprocess.run", side_effect=self.native):
            self.assertEqual(self.record()["classification"], "PASS")
            manifest = (self.source/"manifest.json").read_bytes()
            self.assertTrue(self.replay()["all_pass"])
            self.assertEqual(self.calls[:len(CONSERVATION_CASES)], self.calls[len(CONSERVATION_CASES):])
            self.assertEqual((self.source/"manifest.json").read_bytes(), manifest)
            with self.assertRaises(FileExistsError):
                self.replay()

    def test_failed_prefix_remains_red(self):
        self.failure = "dark"
        with patch("run_conservation.subprocess.run", side_effect=self.native):
            self.assertEqual(self.record(cases=["power"])["classification"], "FAIL")
            replay = self.replay()
            self.assertEqual(replay["status"], "REPRODUCED")
            self.assertFalse(replay["all_pass"])
            self.assertEqual(self.calls[-1][1], canonical_plan("power")[:3])

    def test_runtime_and_evidence_mismatch_do_not_launch(self):
        with patch("run_conservation.subprocess.run", side_effect=self.native):
            self.record(cases=["power"])
            fixture = self.repo/FIXTURES[0]
            original = fixture.read_bytes()
            fixture.write_bytes(b"changed")
            with self.assertRaisesRegex(ValueError, "runtime"):
                self.replay()
            fixture.write_bytes(original)
            self.binary.write_bytes(b"changed binary")
            with self.assertRaisesRegex(ValueError, "runtime"):
                self.replay()
            self.binary.write_bytes(b"test executable")
            with (self.source/"power"/"report.json").open("a") as stream:
                stream.write(" ")
            with self.assertRaisesRegex(ValueError, "digest"):
                self.replay()
            self.assertEqual(len(self.calls), 1)
            self.assertFalse(self.out.exists())

    def test_timeout_and_refused_plan(self):
        with patch("run_conservation.subprocess.run", side_effect=subprocess.TimeoutExpired("native", 1)):
            manifest = self.record(cases=["power"], trial_timeout=1)
            self.assertEqual(manifest["classification"], "INCONCLUSIVE")
            report = json.loads((self.source/"power"/"report.json").read_text())
            self.assertIn("timed out", report["trace"]["reason"])
            with self.assertRaises(ValueError):
                self.replay()
            with self.assertRaises(ValueError):
                execute(self.binary, self.repo, self.out, "power", ["evil"], 1)
            self.assertFalse(self.out.exists())

    def test_invalid_inputs_and_output_inside_source(self):
        with patch("run_conservation.subprocess.run", side_effect=self.native):
            with self.assertRaises(ValueError):
                self.record(timeout=301)
            with self.assertRaises(ValueError):
                run_cases(self.binary, self.repo, self.source, "not-a-sha")
            self.record(cases=["power"])
            with self.assertRaises(ValueError):
                replay_cases(self.binary, self.repo, self.source, self.source/"new", SHA)
            self.assertEqual(len(self.calls), 1)


if __name__ == "__main__":
    unittest.main()
