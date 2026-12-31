"""Acceptance and launcher regressions for long guided CHAOS sessions."""
import json
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

from chaos_guided import PROFILES, ROAD, WORKSHOP, STEP_LIMIT, inspect_guided
from run_chaos import run_guided

PREFIX = "CHAOS_GUIDED "


def events(profile="guided-road"):
    route = WORKSHOP if profile == "guided-workshop" else ROAD
    yield dict(event="start", profile=profile, step_limit=STEP_LIMIT)
    # Resumed fixture includes enough decisions for 20+ genuine reload records.
    steps = loads = 0
    for name in route:
        for j in range(4 if profile == "guided-resume" else 1):
            steps += 1
            last = profile != "guided-resume" or j == 3
            yield dict(event="decision", step=steps, guidance="NEXT: " + name, module="look", tick=steps)
            if last:
                yield dict(event="milestone", name=name, tick=steps)
            yield dict(event="result", step=steps, action="used the keys", tick=steps + 1,
                       energy_j=10, storage_kg=1, failures=0)
            if profile == "guided-resume" and steps % 4 == 0 and name != "the stern":
                loads += 1
                yield dict(event="resume", step=steps, loads=loads, tick=steps + 1)
    yield dict(event="post_orbit_start")
    for stage in (("docked", "hauler", "dock") if profile == "guided-resume" else ("docked",)):
        loads += 1
        yield dict(event="post_orbit_reload", stage=stage, loads=loads, tick=steps + 1)
    yield dict(event="post_orbit_result", ok=True)
    yield dict(event="end", steps=steps, loads=loads, lowest_j=5, reached=list(route), failures=0)


def log(records):
    return "\n".join(PREFIX + json.dumps(record) for record in records) + "\n"


class GuidedTests(unittest.TestCase):
    def test_all_routes_and_expected_milestones(self):
        for profile in PROFILES:
            with self.subTest(profile=profile):
                result = inspect_guided(0, log(events(profile)), profile)
                self.assertEqual(result["classification"], "PASS", result)
                self.assertEqual(result["decisions"], result["completed"])
                self.assertTrue(result["post_orbit"])
                self.assertEqual(result["milestones"], list(WORKSHOP if profile == "guided-workshop" else ROAD))
                if profile == "guided-resume":
                    self.assertGreater(result["reloads_observed"], 0)

    def test_missing_corrupt_and_misordered_evidence_never_passes(self):
        complete = list(events())
        for records in (
            complete[:-1], complete[1:], complete + [complete[0]],
            complete[:2] + complete[3:],  # missing milestone
            complete[:3] + complete[4:],  # missing result
            complete[:1] + [complete[3], complete[1], complete[2]] + complete[4:],
            [r for r in complete if r["event"] != "post_orbit_result"],
            [r for r in complete if r["event"] != "post_orbit_reload"],
            [dict(r, step=True) if r["event"] == "decision" else r for r in complete],
            [dict(r, energy_j=float("inf")) if r["event"] == "result" else r for r in complete],
        ):
            with self.subTest(records=len(records)):
                self.assertNotEqual(inspect_guided(0, log(records), "guided-road")["classification"], "PASS")
        self.assertEqual(inspect_guided(0, log(complete) + PREFIX + "invalid", "guided-road")["classification"], "ENVIRONMENT_FAILURE")

    def test_short_wrong_route_or_resume_cannot_pass(self):
        for profile, records in (
            ("guided-workshop", list(events("guided-road"))),
            ("guided-resume", [r for r in events("guided-resume") if r["event"] != "resume"]),
            ("guided-resume", [dict(r, loads=1) if r["event"] == "end" else r for r in events("guided-resume")]),
        ):
            self.assertEqual(inspect_guided(0, log(records), profile)["classification"], "ENVIRONMENT_FAILURE")

    def test_partial_assertion_failure_reports_last_attempt(self):
        records = list(events())[:2]
        records.extend([dict(event="failure", message="NEXT button disabled", failures=1),
                        dict(event="end", steps=1, loads=0, lowest_j=5, reached=[], failures=1)])
        result = inspect_guided(1, log(records), "guided-road")
        self.assertEqual(result["classification"], "FAIL")
        self.assertEqual(result["last_guidance"], "NEXT: eye")
        self.assertEqual(result["completed"], 0)
        self.assertEqual(result["failures"], ["NEXT button disabled"])
        self.assertNotEqual(inspect_guided(0, log(records), "guided-road")["classification"], "PASS")

    def test_environment_failure_and_engine_errors(self):
        complete = log(events())
        self.assertEqual(inspect_guided(None, complete, "guided-road")["classification"], "ENVIRONMENT_FAILURE")
        self.assertEqual(inspect_guided(2, complete, "guided-road")["classification"], "ENVIRONMENT_FAILURE")
        self.assertEqual(inspect_guided(0, complete + "ERROR: bad native state", "guided-road")["classification"], "REVIEW_REQUIRED")
        partial = inspect_guided(None, log(list(events())[:4]), "guided-road")
        self.assertEqual(partial["classification"], "ENVIRONMENT_FAILURE")
        self.assertEqual(partial["last_action"], "used the keys")

    def test_guided_launcher_uses_fresh_home_and_no_external_save(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            (root / "project.godot").touch()
            out = root / "out"
            def fake_process(cmd, **kwargs):
                self.assertIn("res://earned_eye/test_guided_start.gd", cmd)
                self.assertIn("--chaos-guided", cmd)
                self.assertIn("--resume", cmd)
                self.assertEqual((out / "sandbox" / ".everward-chaos-guided").read_bytes(),
                                 b"everward.chaos-guided/1\n")
                self.assertFalse(any(arg.startswith("--from-save") for arg in cmd))
                self.assertEqual(kwargs["timeout"], 3600)
                for key in ("XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "APPDATA", "LOCALAPPDATA"):
                    self.assertEqual(kwargs["env"][key], str(out / "sandbox"))
                kwargs["stdout"].write(log(events("guided-resume")))
                return subprocess.CompletedProcess(cmd, 0)
            with patch("run_chaos.subprocess.run", side_effect=fake_process):
                report = run_guided(root / "godot", root, out, "guided-resume", 3600, "fixture")
            self.assertEqual(report["classification"], "PASS")
            self.assertEqual(report["reported_build_id"], "fixture")
            self.assertEqual(json.loads((out / "report.json").read_text()), report)
            with self.assertRaises(FileExistsError):
                run_guided(root / "godot", root, out, "guided-resume", 3600)
            with self.assertRaises(ValueError):
                run_guided(root / "godot", root, root / "bad", "guided-workshop", 3601)


if __name__ == "__main__":
    unittest.main()
