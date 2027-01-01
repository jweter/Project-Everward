#!/usr/bin/env python3
"""Run/replay bounded native CHAOS-05 cases using fixed repository fixtures."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import time

from chaos_conservation import (CASES, CONSERVATION_CASES, PERSISTENCE_CASES, MAX_LOG, MAX_TIMEOUT, MAX_TRIAL_SECONDS, SCHEMA,
                                canonical_plan, exact_match, inspect_conservation, require, validate_plan)

FIXTURES = tuple(f"tools/godot/world-spike/earned_eye/{name}_save.json"
                 for name in ("team", "workers", "orbit"))


def digest(path, limit):
    h = hashlib.sha256()
    size = 0
    with path.open("rb") as stream:
        while block := stream.read(1024*1024):
            size += len(block)
            require(size <= limit, "runtime identity file exceeds limit")
            h.update(block)
    return h.hexdigest()


def identity(binary, repo, build_id):
    require(isinstance(build_id, str) and re.fullmatch(r"[0-9a-f]{40}", build_id), "full commit build ID required")
    require(binary.is_file() and all((repo / path).is_file() for path in FIXTURES), "native binary and bundled repo fixtures required")
    return {"build_id": build_id, "binary_sha256": digest(binary, 256*1024*1024),
            "fixtures": {path: digest(repo / path, MAX_LOG) for path in FIXTURES}}


def read_bytes(path):
    with path.open("rb") as stream:
        raw = stream.read(MAX_LOG+1)
    require(len(raw) <= MAX_LOG, "evidence exceeds byte budget")
    return raw


def write_json(path, data):
    with path.open("x", encoding="utf-8") as stream:
        json.dump(data, stream, indent=2, allow_nan=False)
        stream.write("\n")


def execute(binary, repo, out, case, plan, seconds):
    """No shell, external save argument or trace-provided executable; one fresh process."""
    validate_plan(case, plan)
    out.mkdir(parents=True, exist_ok=False)
    cmd = [str(binary.resolve()), "--case", case, "--plan", ",".join(plan)]
    code = None
    reason = ""
    with (out/"native.log").open("wb") as stream:
        if seconds >= 1:
            try:
                code = subprocess.run(cmd, cwd=repo, stdout=stream, stderr=subprocess.STDOUT,
                                      timeout=seconds, check=False).returncode
            except (OSError, subprocess.TimeoutExpired) as exc:
                reason = str(exc)
        else:
            reason = "shared process budget exhausted"
    raw = read_bytes(out/"native.log")
    trace = inspect_conservation(code, raw.decode("utf-8", errors="replace"), case, plan)
    if reason:
        trace["reason"] = reason
    result = {"schema": SCHEMA, "exit_code": code, "log_sha256": hashlib.sha256(raw).hexdigest(),
              "trace": trace}
    write_json(out/"report.json", result)
    return result


def budgets(timeout, trial_timeout):
    require(type(timeout) is int and 1 <= timeout <= MAX_TIMEOUT and type(trial_timeout) is int
            and 1 <= trial_timeout <= MAX_TRIAL_SECONDS, "invalid shared or per-case budget")


def run_cases(binary, repo, out, build_id, cases=None, timeout=MAX_TIMEOUT, trial_timeout=MAX_TRIAL_SECONDS):
    budgets(timeout, trial_timeout)
    chosen = list(CONSERVATION_CASES) if cases is None else cases
    require(isinstance(chosen, list) and chosen and len(set(chosen)) == len(chosen)
            and all(case in CASES for case in chosen), "invalid case selection")
    runtime = identity(binary, repo, build_id)
    out.mkdir(parents=True, exist_ok=False)
    deadline = time.monotonic()+timeout
    results = {}
    for case in chosen:
        r = execute(binary, repo, out/case, case, canonical_plan(case),
                    min(trial_timeout, int(deadline-time.monotonic())))
        results[case] = {"classification": r["trace"]["classification"], "log_sha256": r["log_sha256"],
                         "report_sha256": digest(out/case/"report.json", MAX_LOG)}
    unchanged = identity(binary, repo, build_id)==runtime
    classification = ("PASS" if all(r["classification"]=="PASS" for r in results.values()) else
                      "FAIL" if all(r["classification"] in ("PASS", "FAIL") for r in results.values()) else "INCONCLUSIVE")
    manifest = {"schema": SCHEMA, "identity": runtime, "cases": results,
                "classification": classification if unchanged else "INCONCLUSIVE",
                "runtime_unchanged": unchanged, "visual": "NOT_RUN", "release_gate": "UNCHANGED"}
    write_json(out/"manifest.json", manifest)
    return manifest


def source_case(source, case, entry):
    raw = read_bytes(source/case/"native.log")
    report_raw = read_bytes(source/case/"report.json")
    require(hashlib.sha256(raw).hexdigest()==entry["log_sha256"]
            and hashlib.sha256(report_raw).hexdigest()==entry["report_sha256"], "source evidence digest mismatch")
    report = json.loads(report_raw)
    require(report["schema"]==SCHEMA and report["log_sha256"]==entry["log_sha256"], "wrong source report")
    original = inspect_conservation(report["exit_code"], raw.decode("utf-8", errors="replace"),
                                    case, canonical_plan(case))
    require(original==report["trace"] and original["classification"]==entry["classification"]
            and original["classification"] in ("PASS", "FAIL"), "original trace is not a complete validated case")
    return original


def replay_cases(binary, repo, source, out, build_id, cases=None, timeout=MAX_TIMEOUT,
                 trial_timeout=MAX_TRIAL_SECONDS):
    budgets(timeout, trial_timeout)
    require(not out.resolve().is_relative_to(source.resolve()), "replay output must be separate from source")
    runtime = identity(binary, repo, build_id)
    manifest = json.loads(read_bytes(source/"manifest.json"))
    require(manifest["schema"]==SCHEMA and manifest["identity"]==runtime and manifest["runtime_unchanged"] is True,
            "source runtime or build mismatch")
    chosen = list(manifest["cases"]) if cases is None else cases
    require(isinstance(chosen, list) and chosen and len(set(chosen))==len(chosen)
            and all(case in CASES and case in manifest["cases"] for case in chosen), "invalid replay case selection")
    originals = {case:source_case(source,case,manifest["cases"][case]) for case in chosen}
    out.mkdir(parents=True, exist_ok=False)
    deadline=time.monotonic()+timeout
    results={}
    for case, original in originals.items():
        # A failed baseline supplies its observed prefix, not unexecuted actions.
        r=execute(binary, repo, out/case, case, original["executed_plan"],
                  min(trial_timeout, int(deadline-time.monotonic())))
        observed=r["trace"]
        results[case]={"source_classification":original["classification"],
                       "classification":observed["classification"], "matched":exact_match(original,observed),
                       "actions":len(observed["executed_plan"]), "checks":observed["checks"],
                       "failure_fingerprints":[f["fingerprint"] for f in observed["failures"]]}
    unchanged=identity(binary,repo,build_id)==runtime
    reproduced=unchanged and all(r["matched"] for r in results.values())
    summary={"schema":SCHEMA,"identity":runtime,"runtime_unchanged":unchanged,
             "status":"REPRODUCED" if reproduced else "INCONCLUSIVE_OR_DIVERGED",
             "all_pass":reproduced and all(r["classification"]=="PASS" for r in results.values()),
             "cases":results,"visual":"NOT_RUN","release_gate":"UNCHANGED"}
    write_json(out/"replay-summary.json",summary)
    return summary


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    commands=parser.add_subparsers(dest="mode",required=True)
    for mode in ("record","replay"):
        sub=commands.add_parser(mode)
        sub.add_argument("--binary", type=Path, required=True)
        sub.add_argument("--repo", type=Path, required=True)
        sub.add_argument("--out", type=Path, required=True)
        sub.add_argument("--build-id", required=True)
        selection = sub.add_mutually_exclusive_group()
        selection.add_argument("--case", choices=CASES, action="append", dest="cases")
        selection.add_argument("--persistence", action="store_true", help="select all CHAOS-06 save/recovery cases")
        sub.add_argument("--timeout",type=int,default=MAX_TIMEOUT)
        sub.add_argument("--trial-timeout",type=int,default=MAX_TRIAL_SECONDS)
        if mode=="replay":
            sub.add_argument("--source",type=Path,required=True)
    config=vars(parser.parse_args()); mode=config.pop("mode")
    if config.pop("persistence"):
        config["cases"]=list(PERSISTENCE_CASES)
    try:
        result=run_cases(**config) if mode=="record" else replay_cases(**config)
    except (ValueError, OSError, TypeError, KeyError, OverflowError) as exc:
        parser.error(str(exc))
    print(json.dumps(result,allow_nan=False))
    return 0 if (result["classification"]=="PASS" if mode=="record" else result["all_pass"]) else 1


if __name__=="__main__":
    raise SystemExit(main())
