"""Unit and integration tests for development-only offline evidence dashboard."""
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import test_chaos_triage as fixture
import test_chaos_fleet_soak as fleet
import test_chaos_exploration as exp_fixture
import test_chaos_rendered as render_fixture
import chaos_exploration as exp
import chaos_rendered as render
from chaos_replay import inspect_trace
from chaos_fleet_soak import inspect as inspect_fleet, SCHEMA as FLEET, MAX_LOG as FLEET_LIMIT
from dashboard_chaos import collect, write_dashboard, render_html, MAX_ROWS

BUILD = fixture.BUILD
HEX = fixture.HEX


class DashboardTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.fx = fixture.TriageTests()
        self.fx.root = self.root

    def fleet_run(self, name="fleet", log=None):
        p = self.root/name
        p.mkdir()
        log = log or fleet.transcript(4)
        raw = log.encode()
        (p/"native.log").write_bytes(raw)
        trace = inspect_fleet(0, log, 4)
        report = dict(schema=FLEET, runtime=dict(build_id=BUILD, binary_sha256=HEX, fixture_sha256=HEX),
                      runtime_unchanged=True, budget=dict(epochs=4, timeout_seconds=90,
                      address_space_mib=512, log_bytes=2097152, checkpoint_bytes=4194304),
                      exit_code=0, log_sha256=fixture.digest(raw), classification=trace["classification"],
                      trace=trace, reason="", visual="NOT_RUN", release_gate="UNCHANGED")
        fixture.dump(p/"report.json", report)
        return p, report

    def test_failed_replay_dedup_and_visible_timeline(self):
        source,replay=self.fx.pair()
        model=collect(BUILD, openings=[(source,replay)], runs=[source])
        self.assertEqual(len(model["triage"]["defect_proposals"]),1)
        proposal=model["triage"]["defect_proposals"][0]
        self.assertEqual(proposal["evidence_count"],1)
        self.assertEqual(proposal["disposition"],"REVIEW_REPRODUCED_DEFECT")
        self.assertTrue(any(t["role"]=="replay" for t in model["timelines"]))
        self.assertIn("energy_bounds", render_html(model))
        self.assertIn("replay_chaos.py", render_html(model))
        self.assertNotIn(fixture.SECRET, json.dumps(model))
        self.assertNotIn(str(self.root),render_html(model))

    def test_invalid_replay_not_reproduced(self):
        source,replay=self.fx.pair()
        (replay/"trial-01"/"engine.log").write_text("bad")
        m=collect(BUILD, openings=[(source,replay)])
        self.assertEqual(m["triage"]["defect_proposals"][0]["disposition"],"REPRODUCTION_REQUIRED")
        self.assertFalse(any(t["role"]=="replay" and t["status"]=="PASS" for t in m["timelines"]))

    def test_failed_record_manifest_cannot_show_green_source(self):
        plan=[fixture.opening.WAIT,fixture.opening.BAD]
        log=fixture.opening.trace(plan,profile="rebel",steps=2)
        trace=inspect_trace(0,log,"rebel",42,2,"rebel")
        self.assertEqual(trace["classification"],"PASS")
        source=self.fx.godot("record-pass","rebel",0,log,{"classification":"PASS"},seed=42,steps=2)
        fixture.dump(source/"replay-source.json",dict(schema=fixture.OPENING,
            identity=dict(build_id=BUILD,godot_sha256=HEX,project_sha256=HEX,file_count=12),
            log_sha256=fixture.digest(log.encode()),report_sha256=fixture.digest((source/"report.json").read_bytes()),
            profile="rebel",seed=42,steps=2,exit_code=0,
            trace=trace|dict(classification="INCONCLUSIVE",reason="prepared runtime changed during record")))
        m=collect(BUILD,openings=[(source,self.root/"absent-replay")])
        self.assertEqual(m["timelines"][0]["status"],"REVIEW_REQUIRED")
        self.assertNotIn("NOT_RUN_FOR_PASS",[r["status"] for r in m["triage"]["runs"]])
        self.assertEqual(collect(BUILD,runs=[source])["timelines"][0]["status"],"PASS")

    def test_valid_but_nonmatching_replay_never_green_confirmation(self):
        source,replay=self.fx.pair()
        log=fixture.opening.trace([fixture.opening.WAIT,fixture.opening.BAD],profile="replay")
        trace=inspect_trace(0,log,"replay",42,2,"rebel",[fixture.opening.WAIT,fixture.opening.BAD])
        self.assertEqual(trace["classification"],"PASS")
        rp=replay/"trial-01"
        (rp/"engine.log").write_bytes(log.encode())
        report=json.loads((rp/"report.json").read_text())
        report.update(trace,exit_code=0)
        fixture.dump(rp/"report.json",report)
        m=collect(BUILD,openings=[(source,replay)])
        t=next(t for t in m["timelines"] if t["role"]=="replay")
        self.assertEqual(t["status"],"REVIEW_REQUIRED")
        self.assertEqual(t["metrics"]["paired_reproduction"],"NOT_CONFIRMED")
        self.assertEqual(m["triage"]["defect_proposals"][0]["disposition"],"REPRODUCTION_REQUIRED")

    def test_native_receipts_and_no_private_job_detail(self):
        source,replay=self.fx.native_pair()
        m=collect(BUILD,natives=[(source,replay)])
        self.assertTrue(any(t["family"]=="native" and t["rows"] for t in m["timelines"]))
        self.assertEqual(len(m["triage"]["defect_proposals"]),1)
        self.assertIn("native",render_html(m))

    def test_valid_fleet_observations(self):
        p,_=self.fleet_run()
        m=collect(BUILD,fleets=[p])
        t=m["timelines"][0]
        self.assertEqual(t["status"],"PASS")
        self.assertEqual(t["metrics"]["delivered"],3)
        self.assertEqual(len(t["rows"]),4)
        self.assertIn("longest_idle_epochs",render_html(m))
        self.assertEqual(m["triage"]["defect_proposals"],[])

    def test_changed_fleet_log_or_build_never_green(self):
        p,r=self.fleet_run()
        (p/"native.log").write_text("tampered")
        m=collect(BUILD,fleets=[p])
        self.assertEqual(m["triage"]["runs"][0]["status"],"INVALID_OR_UNAVAILABLE")
        self.assertEqual(m["timelines"],[])
        p,r=self.fleet_run("wrong")
        r["runtime"]["build_id"]="f"*40
        fixture.dump(p/"report.json",r)
        self.assertEqual(collect(BUILD,fleets=[p])["triage"]["runs"][0]["status"],"INVALID_OR_UNAVAILABLE")

    def test_fleet_exact_log_limit_not_green(self):
        log=fleet.transcript(4)
        log+=" "*(FLEET_LIMIT-len(log.encode()))
        p,r=self.fleet_run(log=log)
        self.assertEqual(r["classification"],"PASS")  # owning parser alone
        self.assertEqual(collect(BUILD,fleets=[p])["triage"]["runs"][0]["status"],"INVALID_OR_UNAVAILABLE")

    def test_duplicate_json_inside_log_refused(self):
        p,_=self.fx.direct("duplicate")
        path=p/"engine.log"
        s=path.read_text().replace('"profile": "rebel"','"profile": "normal", "profile": "rebel"',1)
        self.assertNotEqual(s,path.read_text())
        path.write_text(s)
        m=collect(BUILD,runs=[p])
        self.assertEqual(m["triage"]["runs"][0]["status"],"INVALID_OR_UNAVAILABLE")

    def campaign_fixture(self, name="campaign", fail=False):
        p=self.root/name
        p.mkdir()
        seed=42
        budget=dict(trials=2,minimum_trials=1,steps_per_trial=4,total_steps=8,
                    total_seconds=180,process_seconds=45)
        f=exp.Frontier(seed,4)
        decision=dict(plan=exp.start_plan(4),state=["start"],action_variant=None,parent_trial=None)
        records=[]
        for i in range(2 if fail else 1):
            plan=decision["plan"]
            raw=exp_fixture.log_for(plan,fail=(1,"energy_bounds") if fail else None)
            trace=inspect_trace(int(fail),raw,"replay",seed,len(plan),"rebel",plan)
            self.assertEqual(trace["classification"],"FAIL" if fail else "PASS")
            path=p/f"trial-{i:02d}"
            path.mkdir()
            (path/"engine.log").write_bytes(raw.encode())
            record=dict(directory=path.name,decision=decision,kind="confirmation" if i else "exploration",
                        timeout_seconds=45,exit_code=int(fail),runtime_unchanged=True,
                        witness_matched=None,log_sha256=fixture.digest(raw.encode()),trace=trace)
            fixture.dump(path/"trial.json",record)
            records.append(record)
            if not fail:
                f.record_attempt(plan)
                f.observe(trace,i)
        summary=dict(schema=exp.SCHEMA,runtime=dict(build_id=BUILD,godot_sha256=HEX,project_sha256=HEX,file_count=12),
                     seed=seed,budget=budget,classification="FAIL" if fail else "PASS",
                     confirmation="REPRODUCED" if fail else "NOT_REQUESTED",reserved_steps=sum(len(r["decision"]["plan"]) for r in records),
                     trials=records,coverage=f.report_coverage(), stop="OBJECTIVE_FAILURE" if fail else "BUDGET_EXHAUSTED")
        fixture.dump(p/"campaign.json",summary)
        return p,summary

    def test_exploration_recomputes_edges_and_rejects_forged_aggregate(self):
        p,s=self.campaign_fixture()
        m=collect(BUILD,campaigns=[p])
        self.assertEqual(m["triage"]["runs"][-1]["status"],"PASS")
        self.assertGreater(m["triage"]["runs"][-1]["verified_edges"],0)
        s["coverage"]=[]
        fixture.dump(p/"campaign.json",s)
        m=collect(BUILD,campaigns=[p])
        self.assertEqual(m["triage"]["runs"][0]["status"],"INVALID_OR_UNAVAILABLE")
        self.assertFalse(m["timelines"])

    def test_campaign_impossible_deadline_or_refusal_cannot_pass(self):
        p,s=self.campaign_fixture()
        s["stop"]="runtime_changed_before_trial"
        fixture.dump(p/"campaign.json",s)
        self.assertEqual(collect(BUILD,campaigns=[p])["triage"]["runs"][0]["status"],"INVALID_OR_UNAVAILABLE")
        s["stop"]="BUDGET_EXHAUSTED"
        s["budget"]["total_seconds"]=1
        fixture.dump(p/"campaign.json",s)
        self.assertEqual(collect(BUILD,campaigns=[p])["triage"]["runs"][0]["status"],"INVALID_OR_UNAVAILABLE")

    def test_exploration_exact_failed_confirmation_stays_red(self):
        p,_=self.campaign_fixture(fail=True)
        m=collect(BUILD,campaigns=[p])
        self.assertEqual(m["triage"]["runs"][-1]["status"],"FAIL")
        self.assertEqual(m["triage"]["runs"][-1]["confirmation"],"REPRODUCED")
        self.assertEqual(m["triage"]["runs"][-1]["verified_edges"],0)

    def test_campaign_nonmatching_confirmation_not_green(self):
        p,s=self.campaign_fixture(fail=True)
        r=s["trials"][1]
        path=p/r["directory"]
        plan=r["decision"]["plan"]
        raw=exp_fixture.log_for(plan)
        trace=inspect_trace(0,raw,"replay",42,len(plan),"rebel",plan)
        self.assertEqual(trace["classification"],"PASS")
        (path/"engine.log").write_bytes(raw.encode())
        r.update(exit_code=0,log_sha256=fixture.digest(raw.encode()),trace=trace)
        s["confirmation"]="NOT_REPRODUCED"
        fixture.dump(path/"trial.json",r)
        fixture.dump(p/"campaign.json",s)
        m=collect(BUILD,campaigns=[p])
        t=next(t for t in m["timelines"] if t["role"]=="confirmation")
        self.assertEqual(t["status"],"REVIEW_REQUIRED")
        self.assertEqual(t["metrics"]["paired_reproduction"],"NOT_CONFIRMED")
        self.assertEqual(m["triage"]["runs"][-1]["status"],"FAIL")

    def rendered_fixture(self):
        f=render_fixture.RenderedEvidenceTests()
        f.setUp()
        self.addCleanup(f.doCleanups)
        p=f.root
        dest=p/"sandbox"/"frames"
        dest.parent.mkdir()
        f.frames.rename(dest)
        f.frames=dest
        log="\n".join(render.PREFIX+json.dumps(r) for r in f.rows)
        (p/"engine.log").write_bytes(log.encode())
        trace=f.inspect()
        report=trace|dict(schema=render.SCHEMA,reported_build_id=BUILD,runtime_unchanged=True,
                          runtime=dict(build_id=BUILD,godot_sha256=HEX,project_sha256=HEX,file_count=12),
                          exit_code=0,preset="low",resolution=[960,540],admission_reference=fixture.SECRET)
        fixture.dump(p/"report.json",report)
        return p

    def test_rendered_summary_without_private_adapter_or_images(self):
        p=self.rendered_fixture()
        m=collect(BUILD,renders=[p])
        self.assertEqual(m["triage"]["runs"][0]["status"],"PASS")
        self.assertEqual(len(m["timelines"][0]["rows"]),5)
        content=json.dumps(m)
        self.assertNotIn("Intel Iris Xe",content)
        self.assertNotIn(fixture.SECRET,content)
        self.assertIn("NOT_RUN",content)

    def test_rendered_unexpected_png_refused(self):
        p=self.rendered_fixture()
        (p/"sandbox/frames"/"extra.png").write_bytes(b"unexpected")
        m=collect(BUILD,renders=[p])
        self.assertEqual(m["triage"]["runs"][0]["status"],"INVALID_OR_UNAVAILABLE")

    def test_output_is_new_disjoint_and_inert(self):
        p,_=self.fleet_run()
        m=collect(BUILD,fleets=[p])
        with self.assertRaises(ValueError):
            write_dashboard(m,p/"inside", [p])
        out=self.root/"out"
        write_dashboard(m,out,[p])
        html=(out/"index.html").read_text(encoding="utf-8")
        self.assertIn("Content-Security-Policy",html)
        self.assertNotIn("<script",html)
        self.assertEqual(json.loads((out/"dashboard.json").read_text()),m)
        with self.assertRaises((ValueError,OSError)):
            write_dashboard(m,out,[p])

    def test_output_symlink_refused(self):
        p,_=self.fleet_run()
        m=collect(BUILD,fleets=[p])
        link=self.root/"link"
        target=self.root/"target"
        try:
            link.symlink_to(target,target_is_directory=True)
        except OSError:
            self.skipTest("symlink unavailable")
        with self.assertRaises(ValueError):
            write_dashboard(m,link,[p])
        self.assertFalse(target.exists())

    def test_escape_and_timeline_budget(self):
        p,_=self.fleet_run()
        with patch("dashboard_chaos.MAX_ROWS",2):
            m=collect(BUILD,fleets=[p])
        self.assertEqual(len(m["timelines"][0]["rows"]),2)
        self.assertTrue(m["truncated"])
        m["timelines"][0]["metrics"]["injection"]="<img src=x onerror=alert(1)>"
        html=render_html(m)
        self.assertNotIn("<img src=x",html)
        self.assertIn("&lt;img",html)

    def test_symlink_and_oversize_no_green(self):
        p,_=self.fleet_run()
        other=self.root/"copied"
        other.mkdir()
        try:
            (other/"report.json").symlink_to(p/"report.json")
        except OSError:
            self.skipTest("symlink not available")
        (other/"native.log").write_bytes((p/"native.log").read_bytes())
        self.assertEqual(collect(BUILD,fleets=[other])["triage"]["runs"][0]["status"],"INVALID_OR_UNAVAILABLE")
        with patch("triage_chaos.MAX_FILE",8):
            self.assertEqual(collect(BUILD,fleets=[p])["triage"]["runs"][0]["status"],"INVALID_OR_UNAVAILABLE")


if __name__ == "__main__":
    unittest.main()
