"""CHAOS-06 evidence, interrupted load, rewind and isolation regressions."""
import json
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

from chaos_conservation import (CASES, PERSISTENCE_CASES, canonical_plan, inspect_conservation)
from chaos_persistence_ui import (CHECKS, MIN_ORIGINAL_CHECKS, PREFIX, SCHEMA, inspect_persistence_ui)
from run_chaos import run_persistence_ui
from test_chaos_conservation import events, log
import test_chaos_conservation as baseline


def ui_trace(failure=None, error=None, error_during=None, partial=False, suite_failure=False):
    parts = [PREFIX+json.dumps({"event":"start", "schema":SCHEMA})]
    ids = CHECKS[:2] if partial else CHECKS
    for i, check in enumerate(ids):
        parts.append(PREFIX+json.dumps({"event":"attempt", "id":check,"index":i}))
        if error and check == error_during:
            parts.append(error)
        parts.append(PREFIX+json.dumps({"event":"result","id":check,"index":i,"ok":check != failure}))
    failed = int(failure in ids)+int(suite_failure)
    count = len(ids)+MIN_ORIGINAL_CHECKS
    parts.append(PREFIX+json.dumps({"event":"end","checks":len(ids),"failures":int(failure in ids),
                                   "suite_checks":count,"suite_failures":failed}))
    parts.append(f"SAVE_GAMES_{'FAIL' if failed else 'PASS'} checks={count}")
    return "\n".join(parts)


class PersistenceNativeTests(unittest.TestCase):
    def test_real_rewind_admitted_only_when_checkpoint_tick_matches(self):
        case="persistence-opening"
        plan=canonical_plan(case)
        rows=events(case)
        # The synthetic record models restoration from tick 2 to checkpoint 1.
        restore = next(x for x in rows if x.get("action")=="restore" and x["event"]=="result")
        self.assertEqual(restore["tick"], 1)
        self.assertEqual(inspect_conservation(0,log(rows),case,plan)["classification"],"PASS")
        # A falsely reported, numerically self-consistent rewind is not valid.
        restore["tick"]=0
        check=next(x for x in restore["checks"] if x["id"]=="restored_tick")
        check.update(actual=0, expected=0)
        self.assertEqual(inspect_conservation(0,log(rows),case,plan)["classification"],"INCONCLUSIVE")

    def test_non_restore_tick_reversal_refused(self):
        for case in ("mining","persistence-opening"):
            rows=events(case)
            attempts=[x for x in rows if x["event"]=="attempt"]
            results=[x for x in rows if x["event"]=="result"]
            results[1]["tick"]=attempts[1]["tick"]-1
            self.assertEqual(inspect_conservation(0,log(rows),case,canonical_plan(case))["classification"],"INCONCLUSIVE")

    def test_failed_restore_not_reported_as_success(self):
        case="persistence-opening"; plan=canonical_plan(case)
        rows=events(case,failure="restore")
        result=next(x for x in rows if x.get("action")=="restore" and x["event"]=="result")
        result["tick"]=2  # native loader refused, so no rewind
        audit=next(x for x in result["checks"] if x["id"]=="restored_tick")
        audit.update(actual=2, expected=1, ok=False)
        d=inspect_conservation(1,log(rows),case,plan)
        self.assertEqual(d["classification"],"FAIL")
        self.assertIn("restored_tick", [x["oracle"] for x in d["failures"]])

    def test_persistence_catalog_selection_and_exact_replay(self):
        # Reuse the existing runner test fixture but don't inherit its tests.
        fixture=baseline.RunnerTests("test_fresh_processes_and_exact_records")
        fixture.setUp()
        try:
            with patch("run_conservation.subprocess.run",side_effect=fixture.native):
                manifest=fixture.record(cases=list(PERSISTENCE_CASES))
                self.assertEqual(manifest["classification"],"PASS")
                self.assertEqual(list(manifest["cases"]),list(PERSISTENCE_CASES))
                self.assertTrue(fixture.replay()["all_pass"])
                self.assertEqual(len(fixture.calls),2*len(PERSISTENCE_CASES))
        finally:
            fixture.doCleanups()

    def test_unchanged_clock_is_independently_checked(self):
        case="persistence-corrupt"; rows=events(case)
        row=next(x for x in rows if x.get("action")=="truncated" and x["event"]=="result")
        check=next(x for x in row["checks"] if x["id"]=="tick_unchanged")
        check.update(actual=0,expected=0)
        self.assertEqual(inspect_conservation(0,log(rows),case,canonical_plan(case))["classification"],"INCONCLUSIVE")


class PersistenceUITests(unittest.TestCase):
    def test_success_requires_both_suites(self):
        report=inspect_persistence_ui(0,ui_trace())
        self.assertEqual(report["classification"],"PASS")
        self.assertEqual(report["checks"],7)
        self.assertEqual(report["suite_checks"],83)
        self.assertEqual(inspect_persistence_ui(0,ui_trace(partial=True))["classification"],"ENVIRONMENT_FAILURE")
        self.assertEqual(inspect_persistence_ui(0,ui_trace().replace("checks=83","checks=82"))["classification"],"ENVIRONMENT_FAILURE")
        self.assertEqual(inspect_persistence_ui(0,ui_trace().replace('"suite_checks": 83','"suite_checks": 7').replace("checks=83","checks=7"))["classification"],"ENVIRONMENT_FAILURE")

    def test_failures_and_engine_errors_distinct(self):
        report=inspect_persistence_ui(1,ui_trace(failure="repeat_named_load"))
        self.assertEqual(report["classification"],"FAIL")
        self.assertEqual(report["failures"],["repeat_named_load"])
        self.assertEqual(inspect_persistence_ui(1,ui_trace(suite_failure=True))["classification"],"FAIL")
        error="ERROR: Parse JSON failed. Error at line 0: Expected '}'"
        self.assertEqual(inspect_persistence_ui(0,ui_trace(error=error,error_during="truncated_outer_refused"))["classification"],"PASS")
        self.assertEqual(inspect_persistence_ui(0,ui_trace(error=error,error_during="repeat_named_load"))["classification"],"REVIEW_REQUIRED")
        self.assertEqual(inspect_persistence_ui(0,ui_trace(error="SCRIPT ERROR: failure",error_during="truncated_outer_refused"))["classification"],"REVIEW_REQUIRED")

    def test_corrupt_or_missing_receipts_fail_closed(self):
        healthy=ui_trace()
        for bad in ("",healthy.replace('"event": "attempt"','"event": "bad"',1),
                    healthy.replace('"index": 0','"index": 9',1),healthy+"\n"+healthy,
                    healthy.replace("SAVE_GAMES_PASS","SAVE_GAMES_FAIL"),healthy+"\nCHAOS_PERSISTENCE_UI_REFUSED"):
            self.assertNotEqual(inspect_persistence_ui(0,bad)["classification"],"PASS")
        for code in (None,2,1):
            self.assertNotEqual(inspect_persistence_ui(code,healthy)["classification"],"PASS")

    def test_isolated_launcher_creates_specific_marker_and_writes_evidence(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            (root/"project.godot").touch()
            out=root/"fresh"
            def process(cmd, **args):
                sandbox=out/"sandbox"
                self.assertIn("--chaos-persistence",cmd)
                self.assertIn(f"--sandbox={sandbox.as_posix()}",cmd)
                self.assertIn("res://earned_eye/test_save_games.gd",cmd)
                self.assertEqual((sandbox/".everward-chaos-persistence").read_text(),SCHEMA+"\n")
                for key in ("XDG_DATA_HOME","XDG_CONFIG_HOME","XDG_CACHE_HOME","APPDATA","LOCALAPPDATA"):
                    self.assertEqual(args["env"][key],str(sandbox))
                args["stdout"].write(ui_trace())
                return subprocess.CompletedProcess(cmd,0)
            with patch("run_chaos.subprocess.run",side_effect=process):
                report=run_persistence_ui(root/"godot",root,out,900,"a"*40)
                self.assertEqual(report["classification"],"PASS")
                self.assertTrue((out/"report.json").is_file())
                with self.assertRaises(FileExistsError):
                    run_persistence_ui(root/"godot",root,out,1)
                with self.assertRaises(ValueError):
                    run_persistence_ui(root/"godot",root,root/"bad",901)

    def test_timeout_not_green(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp); (root/"project.godot").touch()
            with patch("run_chaos.subprocess.run",side_effect=subprocess.TimeoutExpired("godot",1)):
                r=run_persistence_ui(root/"godot",root,root/"out",1)
                self.assertEqual(r["classification"],"ENVIRONMENT_FAILURE")
                self.assertEqual(r["reason"],"wall-clock timeout")


if __name__ == "__main__":
    unittest.main()
