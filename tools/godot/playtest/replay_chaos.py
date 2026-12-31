#!/usr/bin/env python3
"""Record/replay/reduce an opening CHAOS run without loading player data."""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import time

from chaos_replay import (MAX_LOG, MAX_TRIALS, MAX_TOTAL_SECONDS, SCHEMA,
                          inspect_trace, is_int, observations_match, reduce_plan,
                          require, runtime_identity, sha)
from run_chaos import run, run_replay


def bounded_bytes(path):
    with path.open("rb") as stream:
        data = stream.read(MAX_LOG + 1)
    require(len(data) <= MAX_LOG, "evidence exceeds byte limit")
    return data


def dump(path, data):
    # Exclusive creation ensures the baseline and prior trial receipts never change.
    with path.open("x", encoding="utf-8") as stream:
        json.dump(data, stream, indent=2, allow_nan=False)
        stream.write("\n")


def outside_project(project, path):
    require(not path.resolve().is_relative_to(project.resolve()), "output must be outside prepared project")


def record(godot, project, out, build_id, profile, seed, steps, timeout):
    outside_project(project, out)
    require(profile in ("normal", "rebel") and is_int(seed, 0, 2**31-1), "invalid record profile or seed")
    identity = runtime_identity(godot, project, build_id)
    report = run(godot, project, out, profile, seed, steps, timeout, build_id)
    raw = bounded_bytes(out / "engine.log")
    trace = inspect_trace(report["exit_code"], raw.decode("utf-8", errors="replace"),
                          profile, seed, steps, profile)
    if report["classification"] != trace["classification"]:
        trace.update(classification="INCONCLUSIVE", reason="original launcher and strict replay trace disagree")
    if runtime_identity(godot, project, build_id) != identity:
        trace.update(classification="INCONCLUSIVE", reason="prepared runtime changed during record")
    manifest = {"schema": SCHEMA, "identity": identity, "log_sha256": sha(raw),
                "report_sha256": sha(bounded_bytes(out / "report.json")), "profile": profile,
                "seed": seed, "steps": steps, "exit_code": report["exit_code"], "trace": trace}
    dump(out / "replay-source.json", manifest)
    return manifest


def load_source(source, identity):
    manifest = json.loads(bounded_bytes(source / "replay-source.json"))
    require(manifest["schema"] == SCHEMA and manifest["identity"] == identity, "source runtime/build mismatch")
    raw = bounded_bytes(source / "engine.log")
    report_raw = bounded_bytes(source / "report.json")
    require(sha(raw) == manifest["log_sha256"] and sha(report_raw) == manifest["report_sha256"],
            "original evidence digest mismatch")
    report = json.loads(report_raw)
    profile, seed, steps = (manifest[k] for k in ("profile", "seed", "steps"))
    require(profile in ("normal", "rebel") and report["schema"] == "everward.chaos/1"
            and (report["profile"], report["seed"], report["steps"], report["exit_code"], report["reported_build_id"])
            == (profile, seed, steps, manifest["exit_code"], identity["build_id"]), "original report mismatch")
    trace = inspect_trace(manifest["exit_code"], raw.decode("utf-8", errors="replace"),
                          profile, seed, steps, profile)
    require(trace == manifest["trace"] and trace["classification"] in ("PASS", "FAIL") and report["classification"] == trace["classification"],
            "source must contain validated complete replayable evidence")
    return manifest, trace


def replay(godot, project, source, out, build_id, reduce=False,
           max_trials=MAX_TRIALS, total_timeout=MAX_TOTAL_SECONDS, process_timeout=120):
    outside_project(project, out)
    require(not out.resolve().is_relative_to(source.resolve()) and out.resolve() != source.resolve(),
            "replay output must be separate from source")
    require(is_int(max_trials, 1, MAX_TRIALS) and is_int(total_timeout, 1, MAX_TOTAL_SECONDS)
            and is_int(process_timeout, 1, 300), "invalid trial or time budget")
    identity = runtime_identity(godot, project, build_id)
    manifest, original = load_source(source, identity)
    out.mkdir(parents=True, exist_ok=False)
    deadline = time.monotonic() + total_timeout
    trial_number = 0
    evidence_paths = []

    def execute(plan, goals):
        nonlocal trial_number
        seconds = min(process_timeout, int(deadline - time.monotonic()))
        if seconds < 1:
            return {"classification": "INCONCLUSIVE", "reason": "total process budget exhausted", "oracles": []}
        trial_number += 1
        folder = out / f"trial-{trial_number:02d}"
        report = run_replay(godot, project, folder, plan, manifest["seed"], goals, seconds, build_id)
        evidence_paths.append(folder.name)
        return report

    summary = {"schema": SCHEMA, "identity": identity, "source_log_sha256": manifest["log_sha256"],
               "source_classification": original["classification"], "source_plan": original["plan"],
               "status": "NOT_REPRODUCED", "reduction": "NOT_REQUESTED", "attempts": [],
               "candidate": None, "confirmed": False, "trial_dirs": evidence_paths}
    baseline = execute(original["plan"], manifest["profile"])
    if observations_match(original, baseline):
        summary.update(status="REPRODUCED", confirmed=True, candidate=original["plan"])
        if reduce:
            target = next((item for item in original["oracles"] if item["index"] >= 0), None)
            if original["classification"] != "FAIL" or target is None:
                summary["reduction"] = "NO_REDUCIBLE_STEP_ORACLE"
            else:
                summary["target"] = target["fingerprint"]
                candidate, attempts, status = reduce_plan(
                    original["plan"], target["fingerprint"], lambda plan: execute(plan, "rebel"), max_trials)
                summary.update(candidate=candidate, attempts=attempts, reduction=status, confirmed=False)
                confirmation = execute(candidate, "rebel")
                first = next((row for row in confirmation.get("oracles", []) if row["index"] >= 0), None)
                if confirmation["classification"] == "FAIL" and first and first["fingerprint"] == target["fingerprint"]:
                    summary["confirmed"] = True
                else:
                    summary["reduction"] = "UNCONFIRMED_CANDIDATE"
    elif baseline["classification"] == "INCONCLUSIVE":
        summary["status"] = "INCONCLUSIVE"
    if runtime_identity(godot, project, build_id) != identity:
        summary.update(status="INCONCLUSIVE", reduction="RUNTIME_CHANGED", confirmed=False)
    dump(out / "replay-summary.json", summary)
    return summary


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="mode", required=True)
    for mode in ("record", "replay"):
        sub = commands.add_parser(mode)
        sub.add_argument("--godot", type=Path, required=True)
        sub.add_argument("--project", type=Path, required=True)
        sub.add_argument("--out", type=Path, required=True)
        sub.add_argument("--build-id", required=True)
        if mode == "record":
            sub.add_argument("--profile", choices=("normal", "rebel"), default="rebel")
            sub.add_argument("--seed", type=int, default=42)
            sub.add_argument("--steps", type=int, default=24)
            sub.add_argument("--timeout", type=int, default=120)
        else:
            sub.add_argument("--source", type=Path, required=True)
            sub.add_argument("--reduce", action="store_true")
            sub.add_argument("--max-trials", type=int, default=MAX_TRIALS)
            sub.add_argument("--total-timeout", type=int, default=MAX_TOTAL_SECONDS)
            sub.add_argument("--process-timeout", type=int, default=120)
    config = vars(parser.parse_args())
    mode = config.pop("mode")
    try:
        result = record(**config) if mode == "record" else replay(**config)
    except (OSError, ValueError, TypeError, KeyError, OverflowError) as exc:
        parser.error(str(exc))
    print(json.dumps(result, allow_nan=False))
    # A reproduced defect remains a failing test, never a green result.
    if mode == "record":
        return 0 if result["trace"]["classification"] == "PASS" else 1
    return 0 if result["status"] == "REPRODUCED" and result["confirmed"] and result["source_classification"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
