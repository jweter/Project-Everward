#!/usr/bin/env python3
"""Run a bounded, deterministic coverage-guided opening campaign (headless)."""
from __future__ import annotations

import argparse
import os
from pathlib import Path
import time

from chaos_exploration import (Frontier, MAX_PROCESS_SECONDS, MAX_SECONDS, MAX_STEPS,
                               MAX_TOTAL_STEPS, MAX_TRIALS, SCHEMA, start_plan, state_edges)
from chaos_replay import (SCHEMA as REPLAY_SCHEMA, encode_plan, inspect_trace,
                          is_int, observations_match, require, runtime_identity, sha)
from replay_chaos import bounded_bytes, dump
from run_rendered_chaos import execute_bounded


def run(godot: Path, project: Path, out: Path, build_id: str, seed: int = 42,
        trials: int = 8, steps: int = 32, total_steps: int = 128,
        total_timeout: int = 180, process_timeout: int = 45, minimum_trials: int = 1):
    require(is_int(seed, 0, 2**31-1) and is_int(trials, 1, MAX_TRIALS)
            and is_int(minimum_trials, 1, trials)
            and is_int(steps, 1, MAX_STEPS) and is_int(total_steps, 1, MAX_TOTAL_STEPS)
            and is_int(total_timeout, 1, MAX_SECONDS)
            and is_int(process_timeout, 1, MAX_PROCESS_SECONDS), "invalid campaign budget")
    godot, project, out = godot.resolve(), project.resolve(), out.resolve()
    require(not out.exists() and not out.is_relative_to(project)
            and not project.is_relative_to(out), "new output must be disjoint from prepared project")
    deadline = time.monotonic() + total_timeout
    identity = runtime_identity(godot, project, build_id)
    out.mkdir(parents=True, exist_ok=False)
    frontier = Frontier(seed, steps)
    summary = {"schema": SCHEMA, "runtime": identity, "seed": seed,
               "budget": {"trials": trials, "minimum_trials": minimum_trials, "steps_per_trial": steps, "total_steps": total_steps,
                          "total_seconds": total_timeout, "process_seconds": process_timeout},
               "classification": "PASS", "stop": "", "confirmation": "NOT_REQUESTED",
               "reserved_steps": 0, "trials": [], "coverage": [],
               "visual": "NOT_RUN", "release_gate": "UNCHANGED"}

    def seconds_left():
        return min(process_timeout, int(deadline - time.monotonic()))

    def can_run(plan):
        return (len(summary["trials"]) < trials and
                summary["reserved_steps"] + len(plan) <= total_steps and seconds_left() >= 1)

    def unchanged():
        try:
            return runtime_identity(godot, project, build_id) == identity
        except (OSError, ValueError):
            return False

    def execute(decision, kind):
        plan = decision["plan"]
        if not can_run(plan):
            return None
        if not unchanged():
            return {"classification": "INCONCLUSIVE", "reason": "runtime_changed_before_trial"}
        timeout = seconds_left()
        if timeout < 1:
            return None
        index = len(summary["trials"])
        folder = out / f"trial-{index:02d}"
        folder.mkdir()
        sandbox = folder / "sandbox"
        sandbox.mkdir()
        (sandbox / ".everward-chaos-replay").write_bytes((REPLAY_SCHEMA+"\n").encode())
        env = os.environ.copy()
        for key in ("XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "APPDATA", "LOCALAPPDATA"):
            env[key] = str(sandbox)
        cmd = [str(godot), "--headless", "--path", str(project), "--log-file",
               str(sandbox/"godot.log"), "--script", "res://earned_eye/chaos_bot.gd", "--",
               "--profile=replay", f"--seed={seed}", f"--steps={len(plan)}", "--goals=rebel",
               f"--replay={encode_plan(plan)}", f"--sandbox={sandbox.as_posix()}"]
        summary["reserved_steps"] += len(plan)
        log = folder / "engine.log"
        code, reason = execute_bounded(cmd, env, log, timeout)
        runtime_ok = unchanged()
        raw = None
        try:
            raw = bounded_bytes(log)
            decoded = raw.decode("utf-8", errors="strict")
            result = inspect_trace(code, decoded, "replay", seed, len(plan), "rebel", plan)
        except (OSError, ValueError, RecursionError) as exc:
            result = {"classification": "INCONCLUSIVE", "reason": str(exc)}
        if reason or not runtime_ok:
            result.update(classification="INCONCLUSIVE", reason=reason or "runtime_changed_after_trial")
        witness_matched = None
        if result["classification"] == "PASS" and decision["action_variant"] is not None:
            # A fresh process must actually reach the selected abstract state;
            # a different state is evidence of drift, not success at that frontier.
            witness_matched = list(state_edges(result)[-1][0]) == decision["state"]
            if not witness_matched:
                result.update(classification="INCONCLUSIVE", reason="WITNESS_DIVERGED")
        record = {"directory": folder.name, "kind": kind, "decision": decision,
                  "timeout_seconds": timeout, "exit_code": code, "runtime_unchanged": runtime_ok,
                  "witness_matched": witness_matched,
                  "log_sha256": sha(raw) if raw is not None else None,
                  "trace": result}
        dump(folder/"trial.json", record)
        summary["trials"].append(record)
        return result

    decision = {"plan": start_plan(min(steps, total_steps)), "state": ["start"],
                "action_variant": None, "parent_trial": None}
    while decision is not None:
        plan = decision["plan"]
        frontier.record_attempt(plan)
        result = execute(decision, "exploration")
        if result is None:
            summary["stop"] = "BUDGET_EXHAUSTED"
            break
        if result["classification"] == "INCONCLUSIVE":
            summary.update(classification="INCONCLUSIVE", stop=result.get("reason") or "INVALID_EVIDENCE")
            break
        if result["classification"] == "FAIL":
            summary.update(classification="FAIL", stop="OBJECTIVE_FAILURE")
            # Re-run the same complete planned sequence, not a guessed prefix.
            # Consuming a confirmation trial also consumes all its planned steps.
            repeated = execute(decision, "confirmation")
            summary["confirmation"] = ("BUDGET_EXHAUSTED" if repeated is None else
                                       "REPRODUCED" if observations_match(result, repeated) else
                                       "INCONCLUSIVE" if repeated["classification"] == "INCONCLUSIVE" else
                                       "NOT_REPRODUCED")
            if repeated is not None and repeated["classification"] == "INCONCLUSIVE":
                summary["confirmation_reason"] = repeated.get("reason", "INVALID_EVIDENCE")
            break
        frontier.observe(result, len(summary["trials"])-1)
        remaining = total_steps-summary["reserved_steps"]
        if len(summary["trials"]) >= trials or remaining < 1 or seconds_left() < 1:
            summary["stop"] = "BUDGET_EXHAUSTED"
            break
        decision = frontier.next_plan(remaining)
        if decision is None:
            summary["stop"] = "FRONTIER_EXHAUSTED"
    if not summary["trials"] and summary["classification"] == "PASS":
        summary.update(classification="INCONCLUSIVE", stop="NO_EXECUTED_TRIAL")
    elif summary["classification"] == "PASS" and len(summary["trials"]) < minimum_trials:
        summary.update(classification="INCONCLUSIVE", stop="MINIMUM_TRIALS_NOT_MET")
    summary["coverage"] = frontier.report_coverage()
    dump(out/"campaign.json", summary)
    return summary


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--project", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--build-id", required=True)
    parser.add_argument("--seed", type=int, default=42)
    parser.add_argument("--trials", type=int, default=8)
    parser.add_argument("--minimum-trials", type=int, default=1, help="fail inconclusive unless at least this many trials pass")
    parser.add_argument("--steps", type=int, default=32)
    parser.add_argument("--total-steps", type=int, default=128)
    parser.add_argument("--total-timeout", type=int, default=180)
    parser.add_argument("--process-timeout", type=int, default=45)
    try:
        report = run(**vars(parser.parse_args()))
    except (OSError, ValueError) as exc:
        parser.error(str(exc))
    print("CHAOS_EXPLORATION", report["classification"], "trials=", len(report["trials"]),
          "edges=", len(report["coverage"]), "stop=", report["stop"])
    return 0 if report["classification"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
