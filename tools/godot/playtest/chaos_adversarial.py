"""Evidence contract for bounded adversarial native QA cases."""
from __future__ import annotations

import json
import math

PROFILE = "adversarial"
MAX_SECONDS = 600
MAX_SEED = 2**31 - 1
CASES = {
    "prerequisites": ("premature_launch", "premature_hop", "ground_without_drive",
                      "drill_without_bit", "fabricate_without_bench", "lab_without_changer",
                      "missing_worker", "dock_on_ground"),
    "cut_interrupt": ("start_cut", "busy_save_and_duplicate", "cancel_no_credit", "retry_one_cut"),
    "factory_lab": ("start_fabrication", "busy_fabrication", "cancel_fabrication",
                    "restart_fabrication", "stop_lab_orders"),
    "storage_pressure": ("fill_cache", "refuse_overflow", "duplicate_delivery", "recover_capacity"),
    "worker_conflict": ("reject_worker_order", "capture_worker", "conflicting_keys_menu",
                        "blind_control_refused"),
    "power_loss": ("depleted_fixture", "no_free_optics", "hibernate_isolation"),
    "orbit_guard": ("orbit_fixture", "relaunch_refused", "brake_in_orbit", "milestone_review"),
}
PREFIX = "CHAOS_ADVERSARIAL "


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def count(value):
    return type(value) is int and value >= 0


def finite(value):
    return type(value) in (int, float) and math.isfinite(value)


def inspect_adversarial(code, log: str, seed: int) -> dict:
    """A zero exit is insufficient: every case and required assertion must run.

    Preserve the last attempted operation even when a native hang, refusal, or
    exception cuts off the log. Explicit failed checks are gameplay FAIL only
    when a complete, internally consistent failure receipt exists.
    """
    summary = {"classification": "ENVIRONMENT_FAILURE", "reason": "",
               "case_order": [], "cases_completed": [], "checks": 0,
               "last_case": "", "last_attempt": "", "last_completed": "",
               "failed_checks": [], "attempt_order": []}
    started = ended = False
    current = pending = None
    seen = []
    case_failures = 0
    state_bounds_ok = True
    try:
        require(type(seed) is int and 0 <= seed <= MAX_SEED, "invalid seed")
        for line in log.splitlines():
            if not line.startswith(PREFIX):
                continue
            event = json.loads(line[len(PREFIX):])
            require(isinstance(event, dict), "non-object event")
            kind = event["event"]
            require(not ended, "event after end")
            if kind == "start":
                require(not started and type(event["seed"]) is int
                        and event["seed"] == seed and event["case_count"] == len(CASES),
                        "wrong or repeated start")
                started = True
                continue
            require(started, "event before start")
            if kind == "case_start":
                name = event["case"]
                require(current is None and name in CASES and name not in summary["case_order"],
                        "unknown, duplicate, or nested case")
                current = name
                seen = []
                case_failures = 0
                summary["case_order"].append(name)
                summary["last_case"] = name
            elif kind == "attempt":
                name = event["id"]
                require(current is not None and event["case"] == current and pending is None
                        and name in CASES[current] and name not in seen and count(event["tick"]),
                        "invalid or unpaired attempt")
                require(current == "prerequisites" or name == CASES[current][len(seen)],
                        "check order mismatch")
                pending = name
                summary["last_attempt"] = name
                summary["attempt_order"].append({"case": current, "id": name})
            elif kind == "result":
                require(current is not None and event["case"] == current and pending is not None
                        and event["id"] == pending and type(event["ok"]) is bool
                        and isinstance(event["detail"], str) and count(event["tick"])
                        and finite(event["energy_j"]) and finite(event["storage_kg"]), "invalid result")
                if not event["ok"]:
                    case_failures += 1
                    summary["failed_checks"].append({"case": current, "id": pending, "detail": event["detail"]})
                state_bounds_ok &= event["energy_j"] >= 0 and event["storage_kg"] >= 0
                seen.append(pending)
                summary["checks"] += 1
                summary["last_completed"] = pending
                pending = None
            elif kind == "case_end":
                require(current is not None and event["case"] == current and pending is None
                        and count(event["failures"]) and event["failures"] == case_failures,
                        "inconsistent case receipt")
                if not case_failures:
                    require(set(seen) == set(CASES[current]), "successful case missing required checks")
                summary["cases_completed"].append(current)
                current = None
            elif kind == "end":
                require(current is None and pending is None
                        and set(summary["cases_completed"]) == set(CASES)
                        and count(event["cases"]) and event["cases"] == len(CASES)
                        and count(event["checks"]) and event["checks"] == summary["checks"]
                        and count(event["failures"]) and event["failures"] == len(summary["failed_checks"]),
                        "inconsistent final receipt")
                ended = True
            else:
                raise ValueError("unknown event")
        require(started and ended, "missing start or end")
        if code == 1 and summary["failed_checks"]:
            summary.update(classification="FAIL", reason="adversarial native assertion failed")
        elif code == 0:
            require(not summary["failed_checks"] and state_bounds_ok
                    and summary["checks"] == sum(map(len, CASES.values())), "failed or incomplete checks")
            summary.update(classification="PASS", reason="")
        else:
            summary["reason"] = "unexpected process exit"
    except (ValueError, TypeError, KeyError, IndexError, OverflowError) as exc:
        summary["reason"] = str(exc)
    if code is None or code == 2 or "CHAOS_ADVERSARIAL_REFUSED" in log:
        summary.update(classification="ENVIRONMENT_FAILURE", reason="timeout, launch, fixture or isolation refusal")
    elif any(marker in log for marker in ("SCRIPT ERROR", "Parse Error", "ERROR:")):
        summary.update(classification="REVIEW_REQUIRED", reason="engine/script error")
    return summary
