"""Fail-closed evidence contract for the existing guided-start player."""
from __future__ import annotations

import json
import math

PROFILES = ("guided-road", "guided-resume", "guided-workshop")
STEP_LIMIT = 1600
# Independent acceptance contract: the workshop route must actually reach its
# industry milestones, not just report a successful exit or shorter road.
ROAD = ("eye", "specimen", "collector", "lens", "first filter", "true colour",
        "drive", "basin", "new rock", "far rock", "ice seam", "drill bit",
        "thruster", "furnace", "tender", "tank filled", "first flight", "scrap",
        "first mirrors", "tender sled", "last mirrors", "launch nozzle",
        "launch tank", "launch gas", "orbit", "the stern")
WORKSHOP = ("eye", "specimen", "collector", "drive", "basin", "new rock",
            "drill bit", "storage cache", "research station", "mining bot",
            "probe retains drill", "bot at work", "fabricator", "survey bot",
            "hard rock", "cache wall", "hard bit", "wider trays", "mended arm",
            "lens", "sharper eye", "first filter", "true colour", "thruster",
            "furnace", "tender", "tank filled", "first flight", "far rock",
            "ice seam", "fine eye", "scrap", "road wheels", "gas bottle",
            "fan array", "first mirrors", "tender sled", "last mirrors",
            "launch nozzle", "launch tank", "launch gas", "orbit", "the stern")


def number(value):
    return type(value) in (int, float) and math.isfinite(value) and value >= 0


def integer(value):
    return type(value) is int and value >= 0


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def inspect_guided(code, log: str, profile: str) -> dict:
    """Validate ordered evidence and retain the latest completed/attempted step.

    A deliberate harness failure can leave one decision without a result.
    A clean pass cannot. Timeouts, missing records, malformed JSON and short
    routes are never passes even if the process returned zero.
    """
    summary = {"classification": "ENVIRONMENT_FAILURE", "reason": "",
               "decisions": 0, "completed": 0, "last_guidance": "",
               "last_module": "", "last_action": "", "milestones": [],
               "reloads_observed": 0, "surface_reloads": 0, "orbital_reloads": [],
               "failures": [], "post_orbit": False}
    expected = WORKSHOP if profile == "guided-workshop" else ROAD
    pending = False
    started = ended = post = post_finished = False
    last_resume = 0
    end = {}
    prefix = "CHAOS_GUIDED "
    try:
        require(profile in PROFILES, "unknown guided profile")
        for line in log.splitlines():
            if not line.startswith(prefix):
                continue
            event = json.loads(line[len(prefix):])
            require(isinstance(event, dict), "non-object evidence")
            kind = event["event"]
            require(not ended, "event after end")
            if kind == "start":
                require(not started and event["profile"] == profile
                        and event["step_limit"] == STEP_LIMIT, "wrong or repeated start")
                started = True
                continue
            require(started, "event before start")
            if kind == "decision":
                require(not pending and not post, "unpaired or late decision")
                require(integer(event["step"]) and event["step"] == summary["decisions"] + 1
                        and event["step"] <= STEP_LIMIT, "decision index")
                require(isinstance(event["guidance"], str)
                        and isinstance(event["module"], str)
                        and integer(event["tick"]), "invalid decision")
                summary["decisions"] += 1
                summary["last_guidance"] = event["guidance"]
                summary["last_module"] = event["module"]
                pending = True
            elif kind == "milestone":
                name = event["name"]
                require(pending and name in expected and name not in summary["milestones"]
                        and integer(event["tick"]), "invalid milestone")
                summary["milestones"].append(name)
            elif kind == "result":
                require(pending and integer(event["step"])
                        and event["step"] == summary["decisions"], "unpaired result")
                require(isinstance(event["action"], str) and bool(event["action"])
                        and integer(event["tick"]) and number(event["energy_j"])
                        and number(event["storage_kg"]) and integer(event["failures"])
                        and event["failures"] == len(summary["failures"]), "invalid result")
                summary["completed"] += 1
                summary["last_action"] = event["action"]
                pending = False
            elif kind == "resume":
                require(profile == "guided-resume" and not pending and not post
                        and integer(event["step"]) and event["step"] == summary["completed"]
                        and event["step"] > last_resume and event["step"] % 4 == 0
                        and integer(event["loads"]) and event["loads"] == summary["reloads_observed"] + 1
                        and integer(event["tick"]), "invalid checkpoint reload")
                last_resume = event["step"]
                summary["reloads_observed"] += 1
                summary["surface_reloads"] += 1
            elif kind == "failure":
                require(isinstance(event["message"], str) and bool(event["message"])
                        and integer(event["failures"])
                        and event["failures"] == len(summary["failures"]) + 1, "invalid failure")
                summary["failures"].append(event["message"])
            elif kind == "post_orbit_start":
                require(not post and not pending and "the stern" in summary["milestones"],
                        "post-orbit phase without stern")
                post = True
            elif kind == "post_orbit_reload":
                stages = ("docked", "hauler", "dock") if profile == "guided-resume" else ("docked",)
                stage = event["stage"]
                prior = summary["orbital_reloads"]
                require(post and not post_finished and stage in stages and stage not in prior
                        and (not prior or stages.index(stage) > stages.index(prior[-1]))
                        and integer(event["loads"]) and event["loads"] == summary["reloads_observed"] + 1
                        and integer(event["tick"]), "invalid orbital reload")
                prior.append(stage)
                summary["reloads_observed"] += 1
            elif kind == "post_orbit_result":
                require(post and not post_finished and type(event["ok"]) is bool,
                        "unpaired post-orbit result")
                post_finished = True
                summary["post_orbit"] = event["ok"]
            elif kind == "end":
                require(integer(event["steps"]) and event["steps"] == summary["decisions"]
                        and integer(event["loads"]) and event["loads"] == summary["reloads_observed"]
                        and number(event["lowest_j"]) and event["reached"] == summary["milestones"]
                        and integer(event["failures"]) and event["failures"] == len(summary["failures"]),
                        "inconsistent final receipt")
                end = event
                ended = True
            else:
                raise ValueError("unknown evidence event")
        require(started and ended, "missing start or end")
        if code == 1 and summary["failures"]:
            summary.update(classification="FAIL", reason="guided player assertion failed")
        elif code == 0:
            require(not pending and summary["completed"] == summary["decisions"] > 0
                    and not summary["failures"] and end["lowest_j"] > 1.0,
                    "incomplete or failed decisions")
            # First filter may be obtained early or late, as the native test allows.
            without_filter = lambda names: [n for n in names if n != "first filter"]
            require("first filter" in summary["milestones"]
                    and without_filter(summary["milestones"]) == without_filter(expected),
                    "incomplete or out-of-order milestone route")
            require(post_finished and summary["post_orbit"] and
                    "docked" in summary["orbital_reloads"], "post-orbit checks incomplete")
            require(profile != "guided-resume" or
                    (summary["surface_reloads"] > 0 and end["loads"] >= 20),
                    "resume route missing successful reloads")
            summary.update(classification="PASS", reason="")
        else:
            summary["reason"] = "unexpected process exit"
    except (ValueError, KeyError, TypeError, OverflowError) as exc:
        summary["reason"] = str(exc)
    if code is None or code == 2 or "CHAOS_GUIDED_REFUSED" in log:
        summary.update(classification="ENVIRONMENT_FAILURE", reason="timeout, launch or isolation refusal")
    elif any(marker in log for marker in ("SCRIPT ERROR", "Parse Error", "ERROR:")):
        summary.update(classification="REVIEW_REQUIRED", reason="engine/script error")
    return summary
