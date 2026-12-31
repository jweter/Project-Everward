"""Replay contract, stable native oracle signatures, and bounded delta debugging.

This module never executes trace-provided commands or reads campaign saves.
"""
from __future__ import annotations

import hashlib
import json
import math
import os
from pathlib import Path
import re

ACTIONS = frozenset("O X H C Tab V N G W S A D Space B wait close_menu guidance save restore".split())
STEP_ORACLES = {"checkpoint_tick", "energy_bounds", "storage_bounds"}
END_ORACLES = {"opening_specimen", "checkpoint_roundtrip"}
RESULTS = {"attempted", "already closed", "unavailable", "saved", "refused", "restored", "failed", "no checkpoint"}
MAX_LOG = 8 * 1024 * 1024
MAX_STEPS = 200
MAX_TRIALS = 32
MAX_TOTAL_SECONDS = 600
SCHEMA = "everward.chaos-replay/1"


def require(ok, message):
    if not ok:
        raise ValueError(message)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def is_int(value, minimum=0, maximum=2**63-1):
    return type(value) is int and minimum <= value <= maximum


def real(value):
    return type(value) in (int, float) and math.isfinite(value)


def validate_plan(plan):
    require(isinstance(plan, list) and 1 <= len(plan) <= MAX_STEPS, "invalid plan length")
    for row in plan:
        require(isinstance(row, dict) and set(row) == {"action", "wait_ticks"}, "invalid action schema")
        action, ticks = row["action"], row["wait_ticks"]
        require(isinstance(action, str) and action in ACTIONS and is_int(ticks, 0, 60)
                and (ticks > 0 if action == "wait" else ticks == 0), "invalid action or wait duration")
    return plan


def encode_plan(plan):
    return ",".join(f"{row['action']}:{row['wait_ticks']}" for row in validate_plan(plan))


def fingerprint(oracle, action):
    # Exclude unstable step index, timestamps, paths and numeric values.
    return sha(f"{SCHEMA}|opening|{oracle}|{action}".encode())


def inspect_trace(code, log, profile, seed, steps, goals, expected=None):
    """Strict ordered trace; unknown, incomplete or engine-error evidence is not a defect."""
    result = {"classification": "INCONCLUSIVE", "reason": "", "plan": [],
              "observations": [], "oracles": [], "receipt": None}
    try:
        require(code in (0, 1) and type(code) is int, "native exit unavailable")
        require(len(log.encode("utf-8")) <= MAX_LOG, "log exceeds evidence budget")
        require(not any(s in log for s in ("CHAOS_REFUSED", "SCRIPT ERROR", "Parse Error", "ERROR:")),
                "environment refusal or engine error")
        require(profile in ("normal", "rebel", "replay") and goals in ("normal", "rebel")
                and is_int(seed, 0, 2**31-1) and is_int(steps, 1, MAX_STEPS), "invalid replay context")
        started = ended = False
        pending = None
        step_ids = set()
        end_ids = set()
        for line in log.splitlines():
            prefix, sep, data = line.partition(" ")
            if prefix not in {"CHAOS_START", "CHAOS_ACTION", "CHAOS_ORACLE", "CHAOS_RESULT", "CHAOS_END"}:
                continue
            require(bool(sep) and not ended, "event after receipt or malformed event")
            row = json.loads(data)
            require(isinstance(row, dict), "invalid event")
            if prefix == "CHAOS_START":
                require(not started and row == {"profile": profile, "seed": seed, "steps": steps, "goals": goals}
                        and type(row["seed"]) is int and type(row["steps"]) is int, "wrong start")
                started = True
                continue
            require(started, "event before start")
            if prefix == "CHAOS_ACTION":
                require(pending is None and not result["oracles"] and len(result["plan"]) < steps
                        and is_int(row["index"]) and row["index"] == len(result["plan"]), "unexpected action")
                action = {"action": row["action"], "wait_ticks": row["wait_ticks"]}
                validate_plan([action])
                if expected is not None:
                    require(action == expected[row["index"]], "executed plan differs")
                result["plan"].append(action)
                pending = row["index"]
                step_ids.clear()
            elif prefix == "CHAOS_ORACLE":
                name, index, action = row["id"], row["index"], row["action"]
                require(type(index) is int, "invalid oracle index")
                if index == -1:
                    require(pending is None and goals == "normal" and result["observations"] and (len(result["plan"]) == steps or any(r["index"] >= 0 for r in result["oracles"])) and action == "end"
                            and name in END_ORACLES and name not in end_ids, "invalid final oracle")
                    end_ids.add(name)
                else:
                    require(pending is not None and index == pending and name in STEP_ORACLES
                            and name not in step_ids and action == result["plan"][-1]["action"]
                            and (name != "checkpoint_tick" or action == "restore"), "invalid step oracle")
                    step_ids.add(name)
                result["oracles"].append({"id": name, "index": index, "action": action,
                                          "fingerprint": fingerprint(name, action)})
            elif prefix == "CHAOS_RESULT":
                require(pending is not None and is_int(row["index"]) and row["index"] == pending
                        and row["result"] in RESULTS and is_int(row["tick"])
                        and is_int(row["failures"]) and row["failures"] == len(result["oracles"]),
                        "invalid result")
                action = result["plan"][-1]["action"]
                legal = {"save": {"saved", "refused"}, "restore": {"restored", "failed", "no checkpoint"},
                         "guidance": {"attempted", "unavailable"}, "close_menu": {"attempted", "already closed"}}
                require(row["result"] in legal.get(action, {"attempted"})
                        and ("checkpoint_tick" not in step_ids or row["result"] in ("restored", "failed")),
                        "action result mismatch")
                for field, oracle in (("energy_j", "energy_bounds"), ("storage_kg", "storage_bounds")):
                    value = row[field]
                    require((real(value) and value >= 0) or oracle in step_ids, "invalid native state")
                    require(real(value) or value is None or isinstance(value, str), "invalid failed state")
                result["observations"].append({key: row[key] for key in
                                               ("result", "tick", "energy_j", "storage_kg", "failures")})
                pending = None
            elif prefix == "CHAOS_END":
                require(pending is None and result["observations"] and len(result["plan"]) == len(result["observations"])
                        and is_int(row["failures"]) and row["failures"] == len(result["oracles"])
                        and is_int(row["checks"]) and is_int(row["saves"]) and is_int(row["restores"]),
                        "invalid final receipt")
                obs = result["observations"]
                restore_checks = sum(r["result"] in ("restored", "failed") for r in obs)
                require(row["checks"] == 2 * len(obs) + restore_checks + (2 if goals == "normal" else 0)
                        and row["saves"] == sum(r["result"] == "saved" for r in obs)
                        and row["restores"] == sum(r["result"] == "restored" for r in obs),
                        "receipt counters disagree")
                result["receipt"] = {key: row[key] for key in ("checks", "failures", "saves", "restores")}
                ended = True
        require(ended, "missing complete trace")
        if code == 0:
            require(not result["oracles"] and len(result["plan"]) == steps, "incomplete successful trace")
            result["classification"] = "PASS"
        else:
            require(bool(result["oracles"]), "failure without stable oracle")
            require(len(result["plan"]) == steps or any(r["index"] >= 0 for r in result["oracles"]),
                    "early exit without step failure")
            result["classification"] = "FAIL"
        if expected is not None:
            require(result["plan"] == expected[:len(result["plan"])], "plan mismatch")
    except (TypeError, ValueError, KeyError, IndexError, OverflowError) as exc:
        result.update(classification="INCONCLUSIVE", reason=str(exc))
    return result


def observations_match(first, second):
    """Exact action/result/tick/receipt identity; small absolute float tolerances only."""
    if (first["classification"] not in ("PASS", "FAIL")
            or first["classification"] != second["classification"]
            or any(first[key] != second[key] for key in ("plan", "oracles", "receipt"))
            or len(first["observations"]) != len(second["observations"])):
        return False
    for a, b in zip(first["observations"], second["observations"]):
        if any(a[key] != b[key] for key in ("result", "tick", "failures")):
            return False
        for key, tolerance in (("energy_j", 1e-6), ("storage_kg", 1e-9)):
            x, y = a[key], b[key]
            if real(x) and real(y):
                if not math.isclose(x, y, rel_tol=0, abs_tol=tolerance):
                    return False
            elif x != y:
                return False
    return True


def runtime_identity(godot: Path, project: Path, build_id: str):
    """Hash executable and actual prepared project source/assets/native binary.

    Imported .godot cache is excluded (derived data); this is not a signed build attestation.
    Bound local file enumeration and bytes; refuse symlinks inside the test project.
    """
    require(isinstance(build_id, str) and re.fullmatch(r"[0-9a-f]{40}", build_id), "full commit build ID required")
    require(godot.is_file() and (project / "project.godot").is_file(), "prepared runtime required")
    total = 0
    count = 0
    def file_hash(path):
        nonlocal total, count
        count += 1
        require(count <= 10000, "runtime file-count budget exceeded")
        h = hashlib.sha256()
        with path.open("rb") as stream:
            while block := stream.read(1024 * 1024):
                total += len(block)
                require(total <= 2 * 1024**3, "runtime byte budget exceeded")
                h.update(block)
        return h.hexdigest()

    executable = file_hash(godot)
    manifest = []
    def unreadable(error):
        raise error
    for root, dirs, files in os.walk(project, onerror=unreadable):
        dirs[:] = sorted(d for d in dirs if d not in {".godot", ".git"})
        for folder in dirs:
            require(not (Path(root) / folder).is_symlink(), "project symlinks refused")
        for name in sorted(files):
            path = Path(root) / name
            require(not path.is_symlink() and path.is_file(), "project contains non-regular file")
            manifest.append((path.relative_to(project).as_posix(), file_hash(path)))
    project_sha = sha(json.dumps(sorted(manifest), separators=(",", ":")).encode())
    return {"build_id": build_id, "godot_sha256": executable, "project_sha256": project_sha,
            "file_count": count}


def reduce_plan(plan, target, trial, max_trials=MAX_TRIALS):
    """Chunk deletion; retain only a re-observed matching first step-oracle.

    trial returns PASS/FAIL/INCONCLUSIVE trace. Stop on inconclusive rather than
    treating unavailable evidence as non-reproduction. Caller enforces time budget.
    """
    validate_plan(plan)
    require(is_int(max_trials, 1, MAX_TRIALS), "invalid trial budget")
    current = list(plan)
    attempts = []
    partitions = 2
    complete = False
    while len(current) > 1 and len(attempts) < max_trials:
        width = math.ceil(len(current) / partitions)
        changed = False
        for start in range(0, len(current), width):
            if len(attempts) >= max_trials:
                break
            candidate = current[:start] + current[start + width:]
            if not candidate:
                continue
            evidence = trial(candidate)
            first = next((x for x in evidence.get("oracles", []) if x["index"] >= 0), None)
            status = evidence["classification"]
            reproduced = status == "FAIL" and first is not None and first["fingerprint"] == target
            attempts.append({"removed_start": start, "removed_count": min(width, len(current)-start),
                             "candidate_steps": len(candidate), "classification": status,
                             "fingerprint": first["fingerprint"] if first else None, "accepted": reproduced})
            if status not in ("PASS", "FAIL"):
                return current, attempts, "INCONCLUSIVE_TRIAL"
            if reproduced:
                observed = evidence.get("plan")
                current = observed if observed and observed == candidate[:len(observed)] else candidate
                partitions = max(2, partitions - 1)
                changed = True
                break
        if not changed:
            if len(attempts) >= max_trials:
                break
            if partitions >= len(current):
                complete = True
                break
            partitions = min(len(current), partitions * 2)
    return current, attempts, "ONE_MINIMAL" if complete or len(current) == 1 else "BUDGET_EXHAUSTED"
