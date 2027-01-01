#!/usr/bin/env python3
"""Build a portable, read-only CHAOS evidence dashboard; never run a game."""
from __future__ import annotations

import argparse
from html import escape
from itertools import islice
import json
import math
from pathlib import Path
import tempfile

import chaos_exploration as exploration
import chaos_fleet_soak as fleet
import chaos_rendered as rendered
from chaos_replay import SCHEMA as OPENING, inspect_trace, is_int, observations_match, validate_plan
from triage_chaos import (Collector, Evidence, MAX_INPUTS, HEX40, build_report,
                          decode, digest, identity_ok, ishash, issue_inventory, require)

SCHEMA = "everward.chaos-dashboard/1"
MAX_ROWS = 4000
MAX_OUTPUT = 8 * 1024 * 1024
INVALID = "INVALID_OR_UNAVAILABLE"
ERRORS = (ValueError, OSError, KeyError, TypeError, IndexError, OverflowError, RecursionError)
VALID = ("PASS", "FAIL", "PASS_PREFIX", "REVIEW_REQUIRED")


class StrictEvidence(Evidence):
    def read(self, root, *parts):
        raw = super().read(root, *parts)
        if parts[-1] in ("engine.log", "native.log"):
            # Older owning parsers accept duplicate JSON keys. Reject them at
            # the dashboard boundary rather than change historic game gates.
            for line in raw.decode("utf-8", errors="strict").splitlines():
                prefix, _, payload = line.partition(" ")
                if prefix.startswith("CHAOS_") and payload.lstrip().startswith("{"):
                    decode(payload)
        return raw


def numeric(value):
    return value if type(value) in (int, float) and math.isfinite(value) else None


def opening_rows(trace):
    return [{"step": i+1, "action": a["action"], "wait_ticks": a["wait_ticks"],
             "result": obs["result"], "tick": obs["tick"], "energy_j": numeric(obs["energy_j"]),
             "storage_kg": numeric(obs["storage_kg"]), "failures": obs["failures"]}
            for i, (a, obs) in enumerate(zip(trace["plan"], trace["observations"]))]


class DashboardCollector(Collector):
    def __init__(self, build):
        super().__init__(build)
        self.reader = StrictEvidence()
        self.timelines = []
        self.row_count = 0
        self.truncated = False
        self._verify_record = False
        self._record_ok = False

    def timeline(self, family, role, status, ev, rows=(), metrics=None):
        if status not in VALID:
            return
        # Count every omitted row, including whole timelines. Input count and
        # per-family protocol limits also bound the number of timelines.
        remaining = max(0, MAX_ROWS-self.row_count)
        selected = list(rows[:remaining]) if rows else []
        self.row_count += len(selected)
        omitted = len(rows)-len(selected)
        self.truncated |= omitted > 0
        self.timelines.append(dict(input=self.current, family=family, role=role,
                                   status=status, evidence=ev, metrics=metrics or {},
                                   rows=selected, omitted_rows=omitted))

    def godot(self, root, *, replay_context=None):
        report, trace, ev = super().godot(root, replay_context=replay_context)
        profile = report["profile"]
        if self._verify_record and replay_context is None and profile in ("normal","rebel"):
            try:
                manifest,_=self.reader.json(root,"replay-source.json")
                require(manifest["schema"]==OPENING and identity_ok(manifest["identity"],self.build,False)
                        and manifest["trace"]==trace and manifest["log_sha256"]==ev["log_sha256"]
                        and manifest["report_sha256"]==ev["report_sha256"]
                        and (manifest["profile"],manifest["seed"],manifest["steps"],manifest["exit_code"])
                        == (profile,report["seed"],report["steps"],report["exit_code"]),
                        "invalid recording manifest")
                self._record_ok=True
            except ERRORS:
                self._record_ok=False
        if profile in ("normal", "rebel", "replay"):
            self.timeline(profile, "replay" if replay_context else "source", trace["classification"],
                          ev, opening_rows(trace), {"oracle_ids":[o["id"] for o in trace["oracles"]]})
        else:
            # These suites include internal free-text diagnostics. Expose only
            # the verified status/hashes; keyed findings are in triage.
            self.timeline(profile, "source", trace["classification"], ev)
        return report, trace, ev

    def native_receipt(self, root, case, plan, entry=None):
        trace, ev = super().native_receipt(root, case, plan, entry)
        rows = [{"step": i+1, "action": o["action"], "tick": o["tick"],
                 "energy_j": o["energy_j"], "storage_kg": o["storage_kg"],
                 "checks": len(o["checks"]),
                 "failed_audits": [c["id"] for c in o["checks"] if not c["ok"]]}
                for i,o in enumerate(trace["observations"])]
        self.timeline("native", "source" if entry is not None else "replay",
                      trace["classification"], ev, rows, {"case":case,"checks":trace["checks"]})
        return trace, ev

    def paired_timelines(self, start, status_start, family):
        confirmations=[r for r in self.runs[status_start:]
                       if r["family"]==family and r["status"]=="EXACT_BASELINE_REPRODUCED"]
        for timeline in self.timelines[start:]:
            if timeline["role"]!="replay":
                continue
            case=timeline["metrics"].get("case")
            paired=any(r.get("case")==case for r in confirmations)
            timeline["metrics"]["paired_reproduction"]="EXACT_BASELINE_REPRODUCED" if paired else "NOT_CONFIRMED"
            if not paired:
                timeline["metrics"]["receipt_classification"]=timeline["status"]
                timeline["status"]="REVIEW_REQUIRED"

    def opening_pair(self, source, replay):
        start,status_start=len(self.timelines),len(self.runs)
        self._verify_record=True
        self._record_ok=False
        try:
            super().opening_pair(source,replay)
        finally:
            self._verify_record=False
        self.paired_timelines(start,status_start,"opening-replay")
        if not self._record_ok:
            # Preserve objective raw source failures, but do not credit a
            # successful record whose manifest is absent or inconclusive.
            for t in self.timelines[start:]:
                if t["role"]=="source":
                    t["metrics"]["record_manifest"]="UNAVAILABLE_OR_INVALID"
                    if t["status"]=="PASS":
                        t["metrics"]["receipt_classification"]="PASS"
                        t["status"]="REVIEW_REQUIRED"
            for r in self.runs[status_start:]:
                if r["family"] in ("normal","rebel") and r["status"]=="PASS":
                    r["status"]="REVIEW_REQUIRED"
                if r["status"]=="NOT_RUN_FOR_PASS":
                    r["status"]="RECORD_MANIFEST_UNAVAILABLE_OR_INVALID"

    def native_pair(self, source, replay):
        start,status_start=len(self.timelines),len(self.runs)
        super().native_pair(source,replay)
        self.paired_timelines(start,status_start,"native-replay")

    def fleet(self, root):
        report, rs = self.reader.json(root, "report.json")
        raw = self.reader.read(root, "native.log")
        runtime, budget = report["runtime"], report["budget"]
        require(report["schema"] == fleet.SCHEMA and report["runtime_unchanged"] is True
                and runtime["build_id"] == self.build
                and set(runtime) == {"build_id","binary_sha256","fixture_sha256"}
                and all(ishash(runtime[k]) for k in ("binary_sha256","fixture_sha256"))
                and len(raw)<fleet.MAX_LOG and report["log_sha256"] == digest(raw)
                and set(budget) == {"epochs","timeout_seconds","address_space_mib","log_bytes","checkpoint_bytes"}
                and is_int(budget["epochs"],1,fleet.MAX_EPOCHS)
                and is_int(budget["timeout_seconds"],1,300) and is_int(budget["address_space_mib"],128,1024)
                and budget["log_bytes"]==fleet.MAX_LOG and budget["checkpoint_bytes"]==fleet.MAX_SAVE,
                "invalid fleet identity or budget")
        trace = fleet.inspect(report["exit_code"],raw.decode("utf-8"),budget["epochs"])
        require(trace == report["trace"] and trace["classification"] == report["classification"]
                and report["reason"] == trace["reason"], "fleet receipt mismatch")
        ev = {"log_sha256":digest(raw),"report_sha256":rs,"runtime":runtime}
        self.status("fleet",trace["classification"],evidence=ev)
        rows = [{k:r[k] for k in ("index","tick","moved","delivered","sender","extracted_kg","energy_j","cache_kg","network_kg","save_bytes")}
                | {"failed_audits":[k for k,v in r["audits"].items() if not v]} for r in trace["observations"]]
        metrics = {k:trace[k] for k in ("epochs","moved","delivered","max_save_bytes","extraction_gain_kg","longest_idle_epochs","failures")}
        self.timeline("fleet","source",trace["classification"],ev,rows,metrics)

    def campaign(self, root):
        summary, ss = self.reader.json(root,"campaign.json")
        b = summary["budget"]
        seed = summary["seed"]
        require(summary["schema"]==exploration.SCHEMA and identity_ok(summary["runtime"],self.build,False)
                and is_int(seed,0,2**31-1) and is_int(b["trials"],1,exploration.MAX_TRIALS)
                and is_int(b["minimum_trials"],1,b["trials"])
                and is_int(b["steps_per_trial"],1,exploration.MAX_STEPS)
                and is_int(b["total_steps"],1,exploration.MAX_TOTAL_STEPS)
                and is_int(b["process_seconds"],1,exploration.MAX_PROCESS_SECONDS)
                and is_int(b["total_seconds"],1,exploration.MAX_SECONDS), "bad campaign metadata")
        trials=summary["trials"]
        require(isinstance(trials,list) and len(trials)<=b["trials"], "bad campaign count")
        frontier=exploration.Frontier(seed,b["steps_per_trial"])
        decision={"plan":exploration.start_plan(min(b["steps_per_trial"],b["total_steps"])),
                  "state":["start"],"action_variant":None,"parent_trial":None}
        reserved=0
        original_failure=None
        confirmed="NOT_REQUESTED"
        effective="PASS"
        for i, record in enumerate(trials):
            folder=f"trial-{i:02d}"
            saved,rs=self.reader.json(root,folder,"trial.json")
            require(saved==record and record["directory"]==folder and decision is not None
                    and record["decision"]==decision and is_int(record["timeout_seconds"],1,min(b["process_seconds"],b["total_seconds"])),
                    "trial manifest mismatch")
            plan=validate_plan(decision["plan"])
            reserved+=len(plan)
            require(reserved<=b["total_steps"],"campaign exceeds action budget")
            kind=record["kind"]
            require(kind==("confirmation" if original_failure is not None else "exploration")
                    and (original_failure is None or i==len(trials)-1), "unexpected trial kind")
            raw=self.reader.read(root,folder,"engine.log")
            require(record["log_sha256"]==digest(raw),"trial log hash mismatch")
            trace=inspect_trace(record["exit_code"],raw.decode("utf-8"),"replay",seed,len(plan),"rebel",plan)
            if record["runtime_unchanged"] is not True or record["trace"]["classification"]=="INCONCLUSIVE":
                # Runtime refusal/witness drift cannot earn coverage even if
                # the raw receipt alone appears successful.
                effective="FAIL" if original_failure is not None else "INCONCLUSIVE"
                require(i==len(trials)-1,"trial followed refusal")
                if original_failure is not None:
                    confirmed="INCONCLUSIVE"
                self.status("exploration-trial","INCONCLUSIVE",trial=i)
                break
            require(trace==record["trace"] and trace["classification"] in ("PASS","FAIL"),"trial trace mismatch")
            witness=(list(exploration.state_edges(trace)[-1][0])==decision["state"]
                     if trace["classification"]=="PASS" and decision["action_variant"] is not None else None)
            require(record["witness_matched"] is witness and witness is not False,"trial witness mismatch")
            ev={"log_sha256":digest(raw),"report_sha256":rs,"campaign_sha256":ss}
            self.status("exploration-trial",trace["classification"],trial=i,evidence=ev)
            self.timeline("exploration",kind,trace["classification"],ev,opening_rows(trace),{"trial":i})
            if original_failure is not None:
                confirmed="REPRODUCED" if observations_match(original_failure,trace) else "NOT_REPRODUCED"
                t=self.timelines[-1]
                t["metrics"]["paired_reproduction"]="EXACT_BASELINE_REPRODUCED" if confirmed=="REPRODUCED" else "NOT_CONFIRMED"
                if confirmed!="REPRODUCED":
                    t["metrics"]["receipt_classification"]=t["status"]
                    t["status"]="REVIEW_REQUIRED"
                break
            frontier.record_attempt(plan)
            if trace["classification"]=="FAIL":
                original_failure=trace
                effective="FAIL"
                confirmed="BUDGET_EXHAUSTED"
            else:
                frontier.observe(trace,i)
                decision=frontier.next_plan(b["total_steps"]-reserved) if b["total_steps"]>reserved else None
        if effective=="PASS" and len(trials)<b["minimum_trials"]:
            effective="INCONCLUSIVE"
        stop=summary["stop"]
        require((effective!="PASS" or stop=="BUDGET_EXHAUSTED" or
                 (stop=="FRONTIER_EXHAUSTED" and decision is None))
                and (effective!="FAIL" or stop=="OBJECTIVE_FAILURE"),"campaign stop disagrees")
        require(summary["reserved_steps"]==reserved and summary["coverage"]==frontier.report_coverage()
                and summary["classification"]==effective and summary["confirmation"]==confirmed,
                "campaign aggregate mismatch")
        self.status("exploration",effective,verified_edges=len(frontier.coverage),
                    trials=len(trials),confirmation=confirmed,campaign_sha256=ss)

    def rendered(self, root):
        report,rs=self.reader.json(root,"report.json")
        raw=self.reader.read(root,"engine.log")
        require(report["schema"]==rendered.SCHEMA and report["reported_build_id"]==self.build
                and report["runtime_unchanged"] is True and identity_ok(report["runtime"],self.build,False)
                and report["preset"] in rendered.PRESETS and tuple(report["resolution"]) in rendered.RESOLUTIONS,
                "invalid rendered metadata")
        # The owning reader needs files: supply bounded snapshots in a
        # temporary directory, never expose original PNGs in the dashboard.
        frames=Path(root)/"sandbox"/"frames"
        require(frames.is_dir() and not any(x.is_symlink() for x in (frames,*frames.parents)),
                "invalid capture directory")
        require({p.name for p in islice(frames.iterdir(),len(rendered.CAPTURES)+1)}
                == {n+".png" for n in rendered.CAPTURES}, "unexpected capture files")
        with tempfile.TemporaryDirectory(prefix="chaos-dashboard-frames-") as tmp:
            for name in rendered.CAPTURES:
                filename=name+".png"
                data=self.reader.read(root,"sandbox","frames",filename)
                require(len(data)<=rendered.MAX_PNG,"oversize capture")
                (Path(tmp)/filename).write_bytes(data)
            trace=rendered.inspect(report["exit_code"],raw.decode("utf-8"),Path(tmp),
                                   report["preset"],tuple(report["resolution"]))
        require(all(report.get(k)==v for k,v in trace.items() if k!="reason"),"rendered receipt mismatch")
        ev={"log_sha256":digest(raw),"report_sha256":rs}
        self.status("rendered",trace["classification"],evidence=ev)
        self.timeline("rendered","source",trace["classification"],ev,
                      [{k:r[k] for k in ("id","sha256","capture_wait_ms","sample_colors")} for r in trace["frames"]],
                      {"renderer_category":trace["renderer_category"],"failed_checks":trace["failed_checks"],
                       "subjective_acceptance":"NOT_RUN"})

    def collect_groups(self, groups):
        require(1<=len(groups)<=MAX_INPUTS,"input count budget")
        for method,args in groups:
            self.current+=1
            snapshot=(len(self.items),len(self.runs),len(self.timelines),self.row_count,self.truncated)
            try:
                method(*args)
            except ERRORS:
                a,b,c,self.row_count,self.truncated=snapshot
                del self.items[a:]
                del self.runs[b:]
                del self.timelines[c:]
                self.status("input",INVALID)
        return self


def collect(build, *, runs=(), openings=(), natives=(), fleets=(), campaigns=(), renders=(), issues_json=None):
    c=DashboardCollector(build)
    groups=[(method,args) for method,entries in (
        (c.run,[(p,) for p in runs]),(c.opening_pair,openings),(c.native_pair,natives),
        (c.fleet,[(p,) for p in fleets]),(c.campaign,[(p,) for p in campaigns]),
        (c.rendered,[(p,) for p in renders])) for args in entries]
    c.collect_groups(groups)
    issues,snapshot=issue_inventory(c.reader,issues_json)
    triage=build_report(c,issues,snapshot)
    return {"schema":SCHEMA,"reported_build_id":build,"triage":triage,"timelines":c.timelines,
            "truncated":c.truncated,"timeline_rows":c.row_count,"input_groups":len(groups),
            "release_gate":"UNCHANGED","publication":"PROPOSAL_ONLY"}


def h(value):
    if value is None:
        return "—"
    if isinstance(value,(list,dict)):
        value=json.dumps(value,ensure_ascii=False,sort_keys=True,allow_nan=False)
    return escape(str(value),quote=True)


def table(rows):
    if not rows:
        return "<p>No timeline rows available.</p>"
    keys=list(dict.fromkeys(k for row in rows for k in row))
    return '<div class="tablewrap"><table><thead><tr>'+''.join(f"<th scope='col'>{h(k)}</th>" for k in keys)+'</tr></thead><tbody>'+''.join(
        '<tr>'+''.join(f"<td>{h(row.get(k))}</td>" for k in keys)+'</tr>' for row in rows)+'</tbody></table></div>'


def render_html(model):
    triage=model["triage"]
    parts=['''<!doctype html><html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'; object-src 'none'">
<title>Everward | CHAOS evidence</title><style>
:root{color-scheme:dark;--bg:#10171e;--panel:#1a2630;--line:#3b4b57;--ink:#f1f5f7;--muted:#b6c8d3;--accent:#89dfd3}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--ink);font:15px/1.55 system-ui,sans-serif}
main{max-width:1350px;margin:auto;padding:28px}header{border-bottom:1px solid var(--line);padding-bottom:20px}
h1{font-size:32px;line-height:1.2;margin:0 0 10px}h2{font-size:24px;margin:30px 0 10px}h3{font-size:18px;margin:12px 0}
p{margin:8px 0}code,pre{font-family:ui-monospace,monospace;overflow-wrap:anywhere}pre{white-space:pre-wrap;background:#111b23;padding:14px;border-radius:8px}
nav{display:flex;gap:12px;flex-wrap:wrap;margin:16px 0}a{color:var(--accent)}a:focus,summary:focus{outline:2px solid var(--accent);outline-offset:4px}
.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(165px,1fr));gap:12px;margin-top:20px}
.metric,details,.note{background:var(--panel);border:1px solid var(--line);border-radius:10px;padding:15px}.metric strong{display:block;font-size:28px}
.muted{color:var(--muted)}.tablewrap{overflow:auto;max-width:100%}table{border-collapse:collapse;width:100%;font-size:14px}th,td{text-align:left;vertical-align:top;padding:9px;border-bottom:1px solid var(--line);overflow-wrap:anywhere;max-width:460px}
th{color:var(--muted);font-size:13px}summary{cursor:pointer;font-weight:650}details{margin:10px 0}
.pass{color:#9be3b0}.fail{color:#ffadaf}.review{color:#ffd889}.note{border-left:4px solid #ffd889}footer{color:var(--muted);margin-top:30px}
@media(max-width:600px){main{padding:16px}h1{font-size:26px}}
</style></head><body><main><header><h1>Everward · CHAOS evidence</h1>
<p class="muted">Development only · local, read-only report</p>''',
        f"<p>Reported build <code>{h(model['reported_build_id'])}</code></p>",
        '<nav aria-label="Report sections"><a href="#runs">Run receipts</a><a href="#timelines">Replay timelines</a><a href="#defects">Defect proposals</a><a href="#friction">Friction review</a></nav></header>',
        '<div class="grid">']
    for label,value in (("Input groups",model["input_groups"]),("Objective proposals",len(triage["defect_proposals"])),
                        ("Friction candidates",len(triage["friction_candidates"])),("Timeline rows",model["timeline_rows"])):
        parts.append(f'<div class="metric"><strong>{h(value)}</strong>{h(label)}</div>')
    parts.append('</div><p class="note">Report generation is not a gameplay pass. Original red gates remain red. Receipt checks do not attest artifact origin, live GPU admission, subjective quality or release readiness.</p>')
    if model["truncated"]:
        parts.append('<p class="note">Timeline row limit reached. Omitted rows remain in original artifacts; the index is incomplete.</p>')
    parts.append('<section id="runs"><h2>Run receipts</h2>'+table(triage["runs"])+'</section>')
    parts.append('<section id="timelines"><h2>Replay timelines</h2><p class="muted">Expand a validated receipt; source and replay are separate. Read original evidence by digest. No actions are executed here.</p>')
    for t in model["timelines"]:
        status=t["status"]
        css="pass" if status=="PASS" else "fail" if status=="FAIL" else "review"
        parts.append(f'<details><summary>Input {h(t["input"])} · {h(t["family"])} · {h(t["role"])} · <span class="{css}">{h(status)}</span></summary>')
        parts.append('<h3>Evidence and metrics</h3>'+table([t["evidence"]])+table([t["metrics"]] if t["metrics"] else []))
        parts.append(f'<p>{h(len(t["rows"]))} shown · {h(t["omitted_rows"])} omitted</p>'+table(t["rows"])+'</details>')
    if not model["timelines"]:
        parts.append("<p>No validated timeline evidence.</p>")
    parts.append('</section>')
    for key,ident,title in (("defect_proposals","defects","Defect proposals"),("friction_candidates","friction","Friction review")):
        parts.append(f'<section id="{ident}"><h2>{title}</h2>')
        if not triage[key]:
            parts.append("<p>None in the supplied validated evidence.</p>")
        for row in triage[key]:
            parts.append(f'<details><summary>{h(row["title"])} · {h(row["disposition"])}</summary>')
            parts.append(table([{k:row[k] for k in ("fingerprint","deduplication","evidence_count","matching_issues")}]))
            parts.append(table(row["observations"]))
            if row.get("body_markdown"):
                parts.append('<h3>Review and reproduction text (not submitted)</h3><pre>'+h(row["body_markdown"])+'</pre>')
            parts.append('</details>')
        parts.append('</section>')
    parts.append('<footer>Offline evidence index. Open dashboard.json for machine-readable receipts. No issue submission, save access or engine execution.</footer></main></body></html>')
    return "".join(parts)


def write_dashboard(model,out,inputs):
    out=Path(out).absolute()
    require(not any(p.is_symlink() for p in (out,*out.parents)),"symlink output refused")
    out=out.resolve()
    require(not out.exists() and all(not out.is_relative_to(Path(p).resolve())
            and not Path(p).resolve().is_relative_to(out) for p in inputs),"output must be new and disjoint")
    raw=json.dumps(model,ensure_ascii=False,indent=2,allow_nan=False).encode("utf-8")+b"\n"
    html=render_html(model).encode("utf-8")
    require(len(raw)<=MAX_OUTPUT and len(html)<=MAX_OUTPUT,"dashboard output budget")
    out.mkdir(parents=True,exist_ok=False)
    for name,data in (("dashboard.json",raw),("index.html",html)):
        with (out/name).open("xb") as stream:
            stream.write(data)


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--build-id",required=True)
    p.add_argument("--out",type=Path,required=True)
    for flag in ("run","fleet","campaign","rendered"):
        p.add_argument("--"+flag,type=Path,action="append",default=[])
    for flag in ("opening","native"):
        p.add_argument("--"+flag,type=Path,action="append",nargs=2,default=[],metavar=("SOURCE","REPLAY"))
    p.add_argument("--issues-json",type=Path)
    a=p.parse_args()
    try:
        paths=[*a.run,*a.fleet,*a.campaign,*a.rendered,*(v for pair in a.opening+a.native for v in pair)]
        if a.issues_json:
            paths.append(a.issues_json)
        model=collect(a.build_id,runs=a.run,openings=a.opening,natives=a.native,
                      fleets=a.fleet,campaigns=a.campaign,renders=a.rendered,issues_json=a.issues_json)
        write_dashboard(model,a.out,paths)
    except ERRORS as exc:
        p.error(f"dashboard refused input or output ({type(exc).__name__}); original evidence unchanged")
    print(f"CHAOS_DASHBOARD groups={model['input_groups']} rows={model['timeline_rows']} PROPOSAL_ONLY")
    return 0


if __name__=="__main__":
    raise SystemExit(main())
