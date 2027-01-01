"""Evidence admission, privacy, deduplication and no-publication regressions."""
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

import test_chaos_adversarial as adversarial
import test_chaos_conservation as native
import test_chaos_novice as novice
import test_chaos_replay as opening
from test_chaos_persistence import ui_trace
from chaos_adversarial import inspect_adversarial
from chaos_conservation import SCHEMA as NATIVE, canonical_plan, inspect_conservation
from chaos_novice import inspect_novice
from chaos_persistence_ui import CHECKS, inspect_persistence_ui
from chaos_replay import SCHEMA as OPENING, inspect_trace
from run_conservation import FIXTURES
from triage_chaos import Collector, build_report, digest, issue_inventory, Evidence

BUILD = "a"*40
HEX = "b"*64
SECRET = "C:/private/player-secret/save.json"


def dump(path, value):
    path.write_text(json.dumps(value), encoding="utf-8")
    return digest(path.read_bytes())


class TriageTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)

    def godot(self, name, profile, code, log, derived, **kwargs):
        p = self.root/name
        p.mkdir(parents=True)
        (p/"engine.log").write_bytes(log.encode())
        dump(p/"report.json", dict(schema="everward.chaos/1", reported_build_id=BUILD,
                                  profile=profile, exit_code=code, command=[SECRET],
                                  **kwargs) | derived)
        return p

    def direct(self, name, seed=42, oracle="energy_bounds"):
        log = opening.trace([opening.WAIT, opening.BAD], seed=seed, fail=(1, oracle), steps=24)
        trace = inspect_trace(1, log, "rebel", seed, 24, "rebel")
        self.assertEqual(trace["classification"], "FAIL")
        return self.godot(name, "rebel", 1, log, {"classification": "FAIL"}, seed=seed, steps=24), trace

    def pair(self):
        p, trace = self.direct("source")
        log = opening.trace(trace["plan"], profile="replay", fail=(1, "energy_bounds"))
        observed = inspect_trace(1, log, "replay", 42, 2, "rebel", trace["plan"])
        rp = self.godot("replay/trial-01", "replay", 1, log, observed, seed=42, steps=2, goals="rebel")
        identity = dict(build_id=BUILD, godot_sha256=HEX, project_sha256=HEX, file_count=12)
        ls = digest((p/"engine.log").read_bytes())
        dump(p/"replay-source.json", dict(schema=OPENING, identity=identity, log_sha256=ls,
             report_sha256=digest((p/"report.json").read_bytes()), profile="rebel", seed=42,
             steps=24, exit_code=1, trace=trace))
        dump(rp.parent/"replay-summary.json", dict(schema=OPENING, identity=identity,
             source_log_sha256=ls, source_classification="FAIL", source_plan=trace["plan"],
             status="REPRODUCED", confirmed=True, trial_dirs=["trial-01"]))
        return p, rp.parent

    def native_pair(self, fail=True):
        case = "power"
        plan = canonical_plan(case)
        action = plan[2] if fail else None
        identity = dict(build_id=BUILD, binary_sha256=HEX, fixtures={k:HEX for k in FIXTURES})
        def write(name, plan):
            folder = self.root/name/case
            folder.mkdir(parents=True)
            raw = native.log(native.events(case, plan, failure=action))
            (folder/"native.log").write_bytes(raw.encode())
            t = inspect_conservation(int(fail), raw, case, plan)
            sha = digest(raw.encode())
            rs = dump(folder/"report.json", dict(schema=NATIVE, exit_code=int(fail), log_sha256=sha, trace=t))
            return folder.parent, t, dict(classification=t["classification"], log_sha256=sha, report_sha256=rs)
        p, orig, entry = write("native", plan)
        r, repeat, _ = write("native-replay", orig["executed_plan"])
        dump(p/"manifest.json", dict(schema=NATIVE, identity=identity, runtime_unchanged=True,
                                    classification=orig["classification"], cases={case:entry}))
        dump(r/"replay-summary.json", dict(schema=NATIVE, identity=identity, runtime_unchanged=True,
             status="REPRODUCED", all_pass=not fail, cases={case:dict(
             matched=True, source_classification=orig["classification"], classification=repeat["classification"],
             actions=len(repeat["executed_plan"]), checks=repeat["checks"],
             failure_fingerprints=[x["fingerprint"] for x in repeat["failures"]])}))
        return p,r

    def collect(self, runs=(), pairs=(), natives=(), issues=None):
        c = Collector(BUILD).collect(runs, pairs, natives)
        rows, sha = issue_inventory(c.reader, issues)
        return build_report(c, rows, sha)

    def test_exact_opening_failure_and_duplicate_source_prefer_proof(self):
        p,r = self.pair()
        copy = self.root/"copy"
        shutil.copytree(p,copy)
        report = self.collect([p,copy], [(p,r)])
        proposal, = report["defect_proposals"]
        self.assertEqual(proposal["evidence_count"], 1)
        self.assertEqual(proposal["disposition"], "REVIEW_REPRODUCED_DEFECT")
        self.assertEqual(proposal["review_action"], "CHECK_CURRENT_ISSUES")
        self.assertIn("replay_log_sha256", proposal["observations"][0]["evidence"])
        self.assertIn("## Regression acceptance", proposal["body_markdown"])
        self.assertEqual(report["publication"], "PROPOSAL_ONLY")
        self.assertNotIn(SECRET, json.dumps(report))

    def test_seed_independent_fingerprint_distinct_oracles(self):
        p,_ = self.direct("seed1", 1)
        r,_ = self.direct("seed2", 2)
        s,_ = self.direct("other", 2, "storage_bounds")
        report = self.collect([p,r,s])
        self.assertEqual(sorted(x["evidence_count"] for x in report["defect_proposals"]), [1,2])
        self.assertTrue(all(x["disposition"] == "REPRODUCTION_REQUIRED" for x in report["defect_proposals"]))

    def test_forged_replay_summary_does_not_upgrade(self):
        p,r = self.pair()
        summary = r/"replay-summary.json"
        d = json.loads(summary.read_text())
        d["source_log_sha256"] = "c"*64
        dump(summary,d)
        proposal, = self.collect(pairs=[(p,r)])["defect_proposals"]
        self.assertEqual(proposal["disposition"], "REPRODUCTION_REQUIRED")

    def test_modified_replay_trace_does_not_upgrade(self):
        p,r = self.pair()
        f = r/"trial-01/engine.log"
        f.write_text(f.read_text().replace('"tick": 1','"tick": 7'))
        proposal, = self.collect(pairs=[(p,r)])["defect_proposals"]
        self.assertEqual(proposal["disposition"], "REPRODUCTION_REQUIRED")

    def test_native_exact_failure_and_numeric_audit(self):
        p,r = self.native_pair()
        proposal, = self.collect(natives=[(p,r)])["defect_proposals"]
        self.assertEqual(proposal["disposition"], "REVIEW_REPRODUCED_DEFECT")
        self.assertEqual(proposal["observations"][0]["actual"]["actual"], 0)
        self.assertIn("run_conservation.py replay", proposal["body_markdown"])

    def test_complete_native_pass_does_not_make_issue(self):
        p,r = self.native_pair(False)
        report = self.collect(natives=[(p,r)])
        self.assertEqual(report["defect_proposals"], [])
        self.assertTrue(any(x["status"] == "EXACT_BASELINE_REPRODUCED" for x in report["runs"]))

    def test_native_manifest_hash_mismatch_is_no_defect(self):
        p,r = self.native_pair()
        (p/"power/native.log").write_text("tampered")
        report = self.collect(natives=[(p,r)])
        self.assertFalse(report["defect_proposals"])
        self.assertTrue(any(x["status"] == "INVALID_OR_UNAVAILABLE" for x in report["runs"]))

    def test_novice_objective_vs_candidate_and_privacy(self):
        hint = "Missing drill bit "+SECRET
        snapshot = novice.card("Review readiness", notes=[hint], context=[{"topic":"Blocked","text":hint}],
                               button=novice.button(disabled=True, hint=hint))
        raw = novice.encode(novice.failed_card(snapshot))
        p = self.godot("novice", "guided-road", 1, raw, inspect_novice(1,raw,"guided-road"), novice_mode=True)
        report = self.collect([p])
        self.assertIn("NEXT_BUTTON_DISABLED", [x["code"] for x in report["defect_proposals"]])
        self.assertIn("ACQUISITION_HINT_UNCLEAR", [x["code"] for x in report["friction_candidates"]])
        self.assertNotIn(SECRET, json.dumps(report))
        self.assertNotIn("body_markdown", report["friction_candidates"][0])

    def test_adversarial_and_persistence_named_failure(self):
        raw = adversarial.log(adversarial.records(failure=("factory_lab","start_fabrication")))
        p = self.godot("adversarial", "adversarial", 1, raw, inspect_adversarial(1,raw,42), seed=42)
        raw = ui_trace(failure=CHECKS[0])
        r = self.godot("save", "persistence-ui", 1, raw, inspect_persistence_ui(1,raw))
        report = self.collect([p,r])
        self.assertEqual({x["family"] for x in report["defect_proposals"]}, {"adversarial","save-ui"})
        self.assertTrue(all(x["disposition"] == "REPRODUCTION_REQUIRED" for x in report["defect_proposals"]))

    def test_infrastructure_timeout_bad_schema_wrong_build_and_missing(self):
        p,_ = self.direct("bad")
        d = json.loads((p/"report.json").read_text())
        d["reported_build_id"] = "c"*40
        dump(p/"report.json", d)
        r = self.godot("timeout", "rebel", None, "SCRIPT ERROR "+SECRET,
                       {"classification": "INCONCLUSIVE"}, seed=42, steps=24)
        report = self.collect([p,r,self.root/"not-present"])
        self.assertFalse(report["defect_proposals"])
        self.assertEqual(len(report["runs"]), 3)
        self.assertNotIn(SECRET, json.dumps(report))

    def test_invalid_seed_cannot_leak_private_value(self):
        p,_ = self.direct("bad-seed")
        d = json.loads((p/"report.json").read_text())
        d["seed"] = SECRET
        dump(p/"report.json", d)
        report = self.collect([p])
        self.assertNotIn(SECRET, json.dumps(report))
        self.assertFalse(report["defect_proposals"])

    def test_snapshot_open_closed_multiple_and_title_match(self):
        p,r = self.pair()
        proposal, = self.collect(pairs=[(p,r)])["defect_proposals"]
        key, title = proposal["fingerprint"], proposal["title"]
        path = self.root/"issues.json"
        def issue(n,state,body="",name="other"):
            return dict(number=n, state=state, title=name, body=body,
                        html_url=f"https://github.com/jweter/Project-Everward/issues/{n}")
        marker = f"<!-- everward-chaos-fingerprint: {key} -->"
        for rows, status in [([issue(1,"open",marker)],"EXISTING_OPEN"),
                             ([issue(1,"closed",marker)],"RECHECK_CLOSED"),
                             ([issue(1,"open",marker),issue(2,"closed",marker)],"MULTIPLE_MATCHES_REVIEW"),
                             ([issue(1,"open",name=title)],"POSSIBLE_TITLE_MATCH"),
                             ([],"NO_EXACT_MATCH_IN_SNAPSHOT")]:
            with self.subTest(status=status):
                dump(path, rows)
                row, = self.collect(pairs=[(p,r)], issues=path)["defect_proposals"]
                self.assertEqual(row["deduplication"],status)
                self.assertEqual(len(row["observations"]),1)

    def test_reject_wrong_repo_and_duplicate_json_key(self):
        p = self.root/"bad.json"
        dump(p,[dict(number=1,state="open",title="x",body="",url="https://github.com/other/repo/issues/1")])
        with self.assertRaises(ValueError):
            issue_inventory(Evidence(),p)
        p.write_text('[{"state":"open","state":"closed"}]')
        with self.assertRaises(ValueError):
            issue_inventory(Evidence(),p)

    def test_no_overwrite_and_disjoint_outputs(self):
        p,_ = self.direct("input")
        script = Path(__file__).with_name("triage_chaos.py")
        def command(out):
            return subprocess.run([sys.executable,str(script),"--build-id",BUILD,"--run",str(p),
                                   "--out",str(out)], capture_output=True)
        self.assertNotEqual(command(p/"nested").returncode,0)
        out = self.root/"new"
        self.assertEqual(command(out).returncode,0)
        before = (out/"triage.json").read_bytes()
        self.assertNotEqual(command(out).returncode,0)
        self.assertEqual((out/"triage.json").read_bytes(),before)

    def test_symlink_input_rejected_where_supported(self):
        p,_ = self.direct("source")
        link = self.root/"link"
        try:
            link.symlink_to(p, target_is_directory=True)
        except (OSError, NotImplementedError):
            self.skipTest("symlinks unavailable on this host")
        report = self.collect([link])
        self.assertFalse(report["defect_proposals"])


if __name__ == "__main__":
    unittest.main()
