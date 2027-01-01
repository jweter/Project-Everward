"""Validate the original real-game save suite plus the explicit CHAOS-06 receipts."""
from __future__ import annotations

import json
import re

PROFILE = "persistence-ui"
SCHEMA = "everward.chaos-persistence/1"
MAX_SECONDS = 900
MAX_LOG = 4*1024*1024
# Original named-save suite: 47 check sites, including one 30-iteration loop.
MIN_ORIGINAL_CHECKS = 76
PREFIX = "CHAOS_PERSISTENCE_UI "
CHECKS = ("late_named_checkpoint", "repeat_named_load", "fresh_session_restore",
          "truncated_outer_refused", "truncated_native_refused", "future_version_refused",
          "valid_files_survive")


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def inspect_persistence_ui(code, log):
    out = {"classification": "ENVIRONMENT_FAILURE", "reason": "", "checks": 0,
           "failures": [], "suite_checks": 0, "suite_failures": None, "last_attempt": ""}
    try:
        require(type(code) is int and code in (0, 1) and "CHAOS_PERSISTENCE_UI_REFUSED" not in log,
                "process absent, timed out or refused")
        require(len(log.encode("utf-8")) <= MAX_LOG, "oversize evidence")
        started = ended = False
        pending = None
        unexpected_errors = []
        expected_json_errors = 0
        for line in log.splitlines():
            if not line.startswith(PREFIX):
                if "SCRIPT ERROR" in line or "Parse Error" in line or "ERROR:" in line:
                    # Only this intentionally malformed outer JSON is passed
                    # to the real static Godot parser. Permit its one precise
                    # diagnostic, in that action; no general error allowlist.
                    if (pending == "truncated_outer_refused" and expected_json_errors == 0
                            and re.match(r"^ERROR: Parse JSON failed\. Error at line \d+:", line)):
                        expected_json_errors += 1
                    else:
                        unexpected_errors.append(line[:256])
                continue
            row = json.loads(line[len(PREFIX):])
            require(isinstance(row, dict) and not ended, "unexpected event")
            kind = row["event"]
            if kind == "start":
                require(not started and row["schema"] == SCHEMA, "invalid start")
                started = True
            elif kind == "attempt":
                i = out["checks"]
                require(started and pending is None and i < len(CHECKS)
                        and type(row["index"]) is int and row["index"] == i and row["id"] == CHECKS[i],
                        "invalid or out-of-order attempt")
                pending = row["id"]
                out["last_attempt"] = pending
            elif kind == "result":
                require(started and pending is not None and row["id"] == pending
                        and type(row["index"]) is int and row["index"] == out["checks"]
                        and type(row["ok"]) is bool, "invalid or unpaired result")
                if not row["ok"]:
                    out["failures"].append(pending)
                out["checks"] += 1
                pending = None
            elif kind == "end":
                require(started and pending is None and type(row["checks"]) is int
                        and row["checks"] == out["checks"]
                        and type(row["failures"]) is int and row["failures"] == len(out["failures"])
                        and type(row["suite_checks"]) is int and row["suite_checks"] >= len(CHECKS)
                        and type(row["suite_failures"]) is int
                        and len(out["failures"]) <= row["suite_failures"] <= row["suite_checks"],
                        "inconsistent final receipt")
                out["suite_checks"] = row["suite_checks"]
                out["suite_failures"] = row["suite_failures"]
                ended = True
            else:
                raise ValueError("unknown event")
        require(started and ended, "missing completed save suite")
        receipts = re.findall(r"^SAVE_GAMES_(PASS|FAIL) checks=(\d+)\s*$", log, re.M)
        require(len(receipts) == 1 and int(receipts[0][1]) == out["suite_checks"], "missing or wrong original suite receipt")
        failed = out["suite_failures"] > 0
        require((code == 1) == failed and (receipts[0][0] == "FAIL") == failed,
                "native exit and suite result disagree")
        if unexpected_errors:
            out.update(classification="REVIEW_REQUIRED", reason="engine/script error in save suite",
                       engine_errors=unexpected_errors[:20])
        elif failed:
            out["classification"] = "FAIL"
        else:
            require(out["checks"] == len(CHECKS) and out["suite_checks"] >= MIN_ORIGINAL_CHECKS+len(CHECKS),
                    "incomplete successful CHAOS or original save suite receipt")
            out["classification"] = "PASS"
    except (ValueError, TypeError, KeyError, IndexError) as exc:
        out["reason"] = str(exc)
    return out
