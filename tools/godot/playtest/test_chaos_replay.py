"""Replay/reduction contract tests use synthetic transcript fixtures, never live saves."""
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from chaos_replay import (encode_plan, fingerprint, inspect_trace, observations_match,
                          reduce_plan, runtime_identity)
from replay_chaos import record, replay
from run_chaos import run_replay


BUILD = "a" * 40
WAIT = {"action": "wait", "wait_ticks": 2}
KEY = {"action": "G", "wait_ticks": 0}
BAD = {"action": "X", "wait_ticks": 0}


def trace(plan, profile="rebel", seed=42, goals="rebel", fail=None, final_fail=False, steps=None):
    steps = len(plan) if steps is None else steps
    records = [("START", {"profile": profile, "seed": seed, "steps": steps, "goals": goals})]
    total = 0
    n = 0
    for i, row in enumerate(plan):
        records.append(("ACTION", {"index": i, **row}))
        if fail and i == fail[0]:
            records.append(("ORACLE", {"id": fail[1], "index": i, "action": row["action"]}))
            total += 1
        records.append(("RESULT", {"index": i, "result": "attempted", "tick": i + 1,
                                   "energy_j": 20.0, "storage_kg": 0.0, "failures": total}))
        n += 1
        if total:
            break
    if final_fail:
        records.append(("ORACLE", {"id": "opening_specimen", "index": -1, "action": "end"}))
        total += 1
    records.append(("END", {"checks": 2*n + (2 if goals == "normal" else 0),
                           "failures": total, "saves": 0, "restores": 0}))
    return "\n".join("CHAOS_" + kind + " " + json.dumps(row) for kind, row in records)


def inspect(plan, fail=None, profile="rebel", goals="rebel", **kwargs):
    return inspect_trace(int(fail is not None or kwargs.get("final_fail", False)),
                         trace(plan, profile=profile, goals=goals, fail=fail, **kwargs),
                         profile, 42, kwargs.get("steps", len(plan)), goals)


class ReplayTests(unittest.TestCase):
    def test_plan_allowlist_and_duration(self):
        self.assertEqual(encode_plan([WAIT, KEY]), "wait:2,G:0")
        for bad in ([], [WAIT]*201, [{"action": "--save=/tmp/x", "wait_ticks": 0}],
                    [{"action": "wait", "wait_ticks": 0}], [{"action": "wait", "wait_ticks": 61}],
                    [{"action": "G", "wait_ticks": 1}], [{"action": "G", "wait_ticks": False}],
                    [dict(KEY, command="anything")]):
            with self.subTest(bad=str(bad)[:100]), self.assertRaises(ValueError):
                encode_plan(bad)

    def test_exact_replay_and_fingerprint(self):
        source = inspect([WAIT, BAD], fail=(1, "energy_bounds"))
        played = inspect([WAIT, BAD], profile="replay", fail=(1, "energy_bounds"))
        self.assertEqual(source["classification"], "FAIL")
        self.assertTrue(observations_match(source, played))
        self.assertEqual(source["oracles"][0]["fingerprint"], fingerprint("energy_bounds", "X"))
        short = inspect([BAD], fail=(0, "energy_bounds"))
        self.assertEqual(short["oracles"][0]["fingerprint"], source["oracles"][0]["fingerprint"])
        self.assertFalse(observations_match(source, short))
        self.assertNotEqual(fingerprint("storage_bounds", "X"), fingerprint("energy_bounds", "X"))
        self.assertNotEqual(fingerprint("energy_bounds", "G"), fingerprint("energy_bounds", "X"))

    def test_diverged_state_and_plan_fail_exact_match(self):
        a = inspect([WAIT, KEY])
        b = inspect_trace(0, trace([WAIT, KEY], profile="replay").replace('"tick": 1', '"tick": 5'),
                          "replay", 42, 2, "rebel", [WAIT, KEY])
        self.assertEqual(a["classification"], "PASS")
        self.assertEqual(b["classification"], "PASS")
        self.assertFalse(observations_match(a, b))
        self.assertEqual(inspect_trace(0, trace([WAIT, KEY], profile="replay"),
                                      "replay", 42, 2, "rebel", [KEY, WAIT])["classification"], "INCONCLUSIVE")

    def test_corrupt_or_incomplete_trace_never_matches(self):
        original = trace([WAIT, KEY])
        rows = original.splitlines()
        versions = ["", "\n".join(rows[:-1]), "\n".join(rows[:2]+rows[3:]),
                    original + "\n" + rows[-1], original.replace('"checks": 4', '"checks": 3'),
                    original.replace('"wait_ticks": 2', '"wait_ticks": true'),
                    original.replace('"energy_j": 20.0', '"energy_j": -20.0'),
                    original.replace('"result": "attempted"', '"result": "saved"'),
                    original + "\nSCRIPT ERROR: test"]
        for item in versions:
            self.assertEqual(inspect_trace(0, item, "rebel", 42, 2, "rebel")["classification"], "INCONCLUSIVE")
        self.assertEqual(inspect_trace(None, original, "rebel", 42, 2, "rebel")["classification"], "INCONCLUSIVE")
        self.assertEqual(inspect_trace(1, original, "rebel", 42, 2, "rebel")["classification"], "INCONCLUSIVE")

    def test_reduction_reproduces_and_not_other_failure(self):
        target = fingerprint("energy_bounds", "X")
        def trial(plan):
            if KEY in plan and BAD in plan:
                return inspect(plan, fail=(plan.index(BAD), "energy_bounds"))
            if BAD in plan:
                return inspect(plan, fail=(plan.index(BAD), "storage_bounds"))
            return inspect(plan)
        candidate, attempts, status = reduce_plan([WAIT, KEY, WAIT, BAD, WAIT], target, trial)
        self.assertEqual(candidate, [KEY, BAD])
        self.assertEqual(status, "ONE_MINIMAL")
        self.assertTrue(any(not item["accepted"] and item["classification"] == "FAIL" for item in attempts))

    def test_reduction_stops_on_unavailable_or_budget(self):
        target = fingerprint("energy_bounds", "X")
        plan = [WAIT]*8 + [BAD]
        candidate, attempts, status = reduce_plan(plan, target, lambda p: {"classification": "INCONCLUSIVE"}, 3)
        self.assertEqual((candidate, len(attempts), status), (plan, 1, "INCONCLUSIVE_TRIAL"))
        _, attempts, status = reduce_plan(plan, target, inspect, 1)
        self.assertEqual((len(attempts), status), (1, "BUDGET_EXHAUSTED"))

    def test_final_goal_not_step_failure(self):
        source = inspect([WAIT], profile="normal", goals="normal", final_fail=True)
        self.assertEqual(source["classification"], "FAIL")
        self.assertEqual(source["oracles"][0]["index"], -1)

    def test_runtime_identity_changes_and_excludes_import_cache(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d); godot = root/"godot"; godot.write_bytes(b"exe")
            project = root/"project"; project.mkdir(); (project/"project.godot").touch()
            binary = project/"native.so"; binary.write_bytes(b"native")
            a = runtime_identity(godot, project, BUILD)
            (project/".godot").mkdir(); (project/".godot"/"cache").write_bytes(b"derived")
            self.assertEqual(a, runtime_identity(godot, project, BUILD))
            binary.write_bytes(b"changed")
            self.assertNotEqual(a, runtime_identity(godot, project, BUILD))
            with self.assertRaises(ValueError):
                runtime_identity(godot, project, "unverified")

    def test_replay_launcher_uses_fresh_home_marker_and_explicit_plan(self):
        import subprocess
        with tempfile.TemporaryDirectory() as d:
            root = Path(d); (root/"project.godot").touch()
            def fake(cmd, **kwargs):
                self.assertIn("--replay=wait:2,G:0", cmd)
                self.assertIn("--goals=rebel", cmd)
                self.assertIn("--steps=2", cmd)
                sandbox = root/"out"/"sandbox"
                self.assertEqual((sandbox/".everward-chaos-replay").read_bytes(), b"everward.chaos-replay/1\n")
                self.assertEqual(kwargs["env"]["APPDATA"], str(sandbox))
                kwargs["stdout"].write(trace([WAIT, KEY], profile="replay"))
                return subprocess.CompletedProcess(cmd, 0)
            with patch("run_chaos.subprocess.run", side_effect=fake):
                result = run_replay(root/"godot", root, root/"out", [WAIT, KEY], 42, "rebel", 30, BUILD)
            self.assertEqual(result["classification"], "PASS")

    def test_record_replay_pipeline_rejects_changed_source_or_runtime(self):
        import subprocess
        with tempfile.TemporaryDirectory() as d:
            root = Path(d); godot = root/"godot"; godot.write_bytes(b"engine")
            project = root/"project"; project.mkdir(); (project/"project.godot").touch()
            plan = [WAIT]*17
            def fake(cmd, **kwargs):
                profile = "replay" if "--profile=replay" in cmd else "rebel"
                kwargs["stdout"].write(trace(plan, profile=profile))
                return subprocess.CompletedProcess(cmd, 0)
            with patch("run_chaos.subprocess.run", side_effect=fake):
                recorded = record(godot, project, root/"source", BUILD, "rebel", 42, 17, 30)
                self.assertEqual(recorded["trace"]["classification"], "PASS")
                result = replay(godot, project, root/"source", root/"replay", BUILD)
                self.assertEqual(result["status"], "REPRODUCED")
                self.assertTrue(result["confirmed"])
                source = root/"source"/"engine.log"
                original = source.read_bytes()
                source.write_bytes(original + b"tampered")
                with self.assertRaises(ValueError):
                    replay(godot, project, root/"source", root/"tampered", BUILD)
                source.write_bytes(original)
                godot.write_bytes(b"other engine")
                with self.assertRaises(ValueError):
                    replay(godot, project, root/"source", root/"changed", BUILD)

    def test_nonfinite_oracle_failure_records_replays_and_reduces(self):
        import subprocess
        for field, oracle, value in (("energy_j", "energy_bounds", None),
                                     ("storage_kg", "storage_bounds", "inf")):
            with self.subTest(field=field), tempfile.TemporaryDirectory() as d:
                root = Path(d)
                godot = root/"godot"; godot.write_bytes(b"engine")
                project = root/"project"; project.mkdir(); (project/"project.godot").touch()
                plan = [WAIT]*16 + [BAD]

                def failed_trace(candidate, profile, goals="rebel", steps=None):
                    raw = trace(candidate, profile=profile, goals=goals,
                                fail=(candidate.index(BAD), oracle), steps=steps)
                    rows = raw.splitlines()
                    for i, line in enumerate(rows):
                        if line.startswith("CHAOS_RESULT "):
                            row = json.loads(line.split(" ", 1)[1])
                            if row["failures"]:
                                row[field] = value
                                rows[i] = "CHAOS_RESULT " + json.dumps(row)
                    return "\n".join(rows)

                def fake(cmd, **kwargs):
                    profile = "replay" if "--profile=replay" in cmd else "rebel"
                    replay_arg = next((a for a in cmd if a.startswith("--replay=")), None)
                    candidate = ([{"action": action, "wait_ticks": int(ticks)}
                                  for action, ticks in (part.split(":") for part in replay_arg[9:].split(","))]
                                 if replay_arg else plan)
                    if BAD in candidate:
                        kwargs["stdout"].write(failed_trace(candidate, profile))
                        return subprocess.CompletedProcess(cmd, 1)
                    kwargs["stdout"].write(trace(candidate, profile=profile))
                    return subprocess.CompletedProcess(cmd, 0)

                with patch("run_chaos.subprocess.run", side_effect=fake):
                    source = record(godot, project, root/"source", BUILD, "rebel", 42, 17, 30)
                    self.assertEqual(source["trace"]["classification"], "FAIL")
                    self.assertEqual(json.loads((root/"source"/"report.json").read_text())["classification"], "FAIL")
                    result = replay(godot, project, root/"source", root/"replay", BUILD, reduce=True)
                self.assertEqual(result["status"], "REPRODUCED")
                self.assertEqual(result["source_classification"], "FAIL")
                self.assertEqual(result["candidate"], [BAD])
                self.assertTrue(result["confirmed"])
                raw = failed_trace(plan, "rebel")
                wrong = raw.replace('"id": "' + oracle + '"', '"id": "' +
                                    ("storage_bounds" if oracle == "energy_bounds" else "energy_bounds") + '"')
                self.assertEqual(inspect_trace(1, wrong, "rebel", 42, 17, "rebel")["classification"], "INCONCLUSIVE")

    def test_reducer_confirmation_and_preserved_original(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d); godot = root/"godot"; godot.write_bytes(b"engine")
            project = root/"project"; project.mkdir(); (project/"project.godot").touch()
            plan = [WAIT]*15 + [KEY, BAD]
            def source_run(cmd, **kwargs):
                import subprocess
                kwargs["stdout"].write(trace(plan, fail=(16, "energy_bounds")))
                return subprocess.CompletedProcess(cmd, 1)
            with patch("run_chaos.subprocess.run", side_effect=source_run):
                record(godot, project, root/"source", BUILD, "rebel", 42, 17, 30)
            source_bytes = (root/"source"/"engine.log").read_bytes()
            def playing(godot, project, folder, candidate, seed, goals, timeout, build_id):
                failure = (candidate.index(BAD), "energy_bounds") if KEY in candidate and BAD in candidate else None
                return inspect(candidate, profile="replay", goals=goals, fail=failure)
            with patch("replay_chaos.run_replay", side_effect=playing):
                result = replay(godot, project, root/"source", root/"reduction", BUILD, reduce=True)
            self.assertEqual(result["status"], "REPRODUCED")
            self.assertEqual(result["candidate"], [KEY, BAD])
            self.assertTrue(result["confirmed"])
            self.assertEqual((root/"source"/"engine.log").read_bytes(), source_bytes)


if __name__ == "__main__":
    unittest.main()
