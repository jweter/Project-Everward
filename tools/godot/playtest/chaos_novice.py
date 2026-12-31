"""Visible guidance evidence and deterministic novice-usability triage.

The known guided route is still the gameplay driver. This layer independently
checks what was actually presented and records candidate friction, not human
comprehension or rendered readability.
"""
from __future__ import annotations

import hashlib
import json
import math
import re

from chaos_guided import STEP_LIMIT, inspect_guided, integer, require

SCHEMA = "everward.chaos-novice/1"
PREFIX = "CHAOS_NOVICE "
MAX_TEXT = 8192
STALL_REPEATS = 4
MAX_FINDINGS = 100
FOCUS_FREE = {"eye", "view", "look", "Observe"}
PROGRESS_KEYS = {
    "milestones", "storage_kg", "energy_j", "gas_kg", "position", "heading",
    "observations", "known_lots", "fixture", "fixture_load_n", "phase",
    "phase_progress", "phase_input_j", "phase_temperature_k", "eye",
}


def string(value):
    return isinstance(value, str) and len(value) <= MAX_TEXT


def boolean(value):
    return type(value) is bool


def finite(value):
    return type(value) in (int, float) and math.isfinite(value)


def strings(value):
    return isinstance(value, list) and len(value) <= 64 and all(string(x) for x in value)


def validate_button(button):
    require(isinstance(button, dict) and set(button) == {"present", "visible", "disabled", "text", "hint"},
            "bad button shape")
    require(all(boolean(button[k]) for k in ("present", "visible", "disabled"))
            and string(button["text"]) and string(button["hint"]), "bad button values")
    require(button["present"] or not (button["visible"] or button["disabled"] or button["text"] or button["hint"]),
            "absent button has state")


def validate_card(card):
    require(isinstance(card, dict) and set(card) == {"routes", "notes", "context", "source_routes", "visible", "hint", "button"},
            "bad card shape")
    require(all(strings(card[k]) for k in ("routes", "notes", "source_routes"))
            and boolean(card["visible"]) and string(card["hint"]), "bad card values")
    require(isinstance(card["context"], list) and len(card["context"]) <= 64
            and all(isinstance(row, dict) and set(row) == {"topic", "text"}
                    and row["topic"] in ("Need", "Where", "First", "Blocked") and string(row["text"])
                    and row["text"] in card["notes"] for row in card["context"]), "bad presented context")
    validate_button(card["button"])


def validate_progress(p):
    require(isinstance(p, dict) and set(p) == PROGRESS_KEYS, "bad progress shape")
    require(all(integer(p[k]) for k in ("milestones", "observations", "known_lots"))
            and p["milestones"] <= 64, "bad progress counts")
    require(all(finite(p[k]) and p[k] >= 0 for k in (
        "storage_kg", "energy_j", "gas_kg", "fixture_load_n", "phase_progress", "phase_input_j", "phase_temperature_k")),
        "bad progress quantities")
    require(isinstance(p["position"], list) and len(p["position"]) == 3
            and all(finite(x) for x in p["position"]) and finite(p["heading"]), "bad motion")
    require(string(p["fixture"]) and string(p["phase"]) and boolean(p["eye"]), "bad progress state")


def progress_reasons(before, after, route):
    """Bounded read-only witnesses, not an exhaustive simulation-state hash."""
    reasons = []
    for key in ("milestones", "observations", "known_lots"):
        if after[key] > before[key]:
            reasons.append(key)
    for key in ("fixture", "phase", "eye"):
        if after[key] != before[key]:
            reasons.append(key)
    for key, threshold in (("storage_kg", .001), ("gas_kg", .001), ("fixture_load_n", 1.0)):
        if abs(after[key] - before[key]) >= threshold:
            reasons.append(key)
    if math.dist(before["position"], after["position"]) >= .05:
        reasons.append("movement")
    angle = (after["heading"] - before["heading"] + 180) % 360 - 180
    if abs(angle) >= 1:
        reasons.append("turn")
    if (after["phase_progress"] - before["phase_progress"] >= .001
            or after["phase_input_j"] - before["phase_input_j"] >= .1
            or (before["phase"] == after["phase"] and bool(before["phase"])
                and abs(after["phase_temperature_k"] - before["phase_temperature_k"]) >= .5)):
        reasons.append("process")
    if re.search(r"recharg|charge|sleep", route, re.I) and after["energy_j"] - before["energy_j"] >= 1:
        reasons.append("recharge")
    return reasons


def inspect_novice(code, log: str, profile: str) -> dict:
    """Correlate each visible-card and target receipt to the underlying walk.

    Missing, extra, stale or mismatched observations cannot turn a guided
    success into novice success. Structural findings are objective failures;
    repeated no-progress/unknown-action patterns are candidates for review,
    not proof of a softlock or that the game's text is incomprehensible.
    """
    guided = inspect_guided(code, log, profile)
    novice = {"schema": SCHEMA, "classification": "ENVIRONMENT_FAILURE", "reason": "",
              "observed_cards": 0, "observed_targets": 0, "observed_results": 0,
              "progress_actions": 0, "no_witness_actions": 0, "findings": [],
              "findings_truncated": False, "failure_occurrences": 0, "candidate_occurrences": 0, "last_observation": None}
    report = dict(guided, guided_classification=guided["classification"], novice=novice)
    if code is None or code == 2 or "CHAOS_GUIDED_REFUSED" in log:
        novice["reason"] = "timeout, launch or isolation refusal"
        return report
    if guided["classification"] == "REVIEW_REQUIRED":
        novice.update(classification="REVIEW_REQUIRED", reason="engine/script error")
        return report

    started = ended = False
    pending = None
    expected = None
    guided_end = None
    repeat_key = None
    repeat_count = 0
    recent = []
    milestones_seen = 0
    findings = {}

    def finding(kind, severity, observation, detail):
        novice["failure_occurrences" if severity == "failure" else "candidate_occurrences"] += 1
        card = observation["card"]
        fingerprint_payload = [kind, card["routes"], card["button"]["text"]]
        fingerprint = hashlib.sha256(json.dumps(fingerprint_payload, ensure_ascii=False,
                                                separators=(",", ":")).encode()).hexdigest()
        if fingerprint in findings:
            item = findings[fingerprint]
            item["occurrences"] += 1
            item["last_step"] = observation["step"]
            return
        if len(findings) >= MAX_FINDINGS:
            novice["findings_truncated"] = True
            return
        item = {"code": kind, "severity": severity, "fingerprint": fingerprint,
                "first_step": observation["step"], "last_step": observation["step"],
                "occurrences": 1, "detail": detail, "card": card,
                "before": observation["before"]}
        if "target" in observation:
            item["target"] = observation["target"]
        if "result" in observation:
            item["result"] = observation["result"]
        findings[fingerprint] = item
        novice["findings"].append(item)

    try:
        for line in log.splitlines():
            if line.startswith("CHAOS_GUIDED "):
                event = json.loads(line[len("CHAOS_GUIDED "):])
                kind = event["event"]
                if kind == "start":
                    require(not started and expected is None, "duplicate guided start")
                    expected = ("start", event)
                elif kind == "decision":
                    require(started and not ended and pending is None and expected is None, "missing prior novice receipt")
                    expected = ("card", event)
                elif kind == "milestone":
                    milestones_seen += 1
                elif kind == "result":
                    require(pending is not None and "target" in pending and expected is None, "guided result without novice target")
                    expected = ("result", event)
                elif kind == "end":
                    require(started and not ended and expected is None, "guided end without prior novice receipt")
                    guided_end = event
                    expected = ("end", event)
                # Milestones, failures, resume and post-orbit receipts are
                # independently validated by inspect_guided.
                continue
            if not line.startswith(PREFIX):
                continue
            event = json.loads(line[len(PREFIX):])
            require(isinstance(event, dict) and not ended, "late or non-object novice event")
            kind = event["event"]
            if kind == "target":
                require(expected is None and pending is not None and "target" not in pending, "unexpected novice target")
                require(integer(event["step"]) and event["step"] == pending["step"]
                        and integer(event["tick"]) and event["tick"] >= pending["tick"]
                        and boolean(event["on_screen"]) and boolean(event["focus_required"])
                        and event["focus_required"] == (pending["module"] not in FOCUS_FREE)
                        and string(event["screen"]), "bad target receipt")
                validate_button(event["focus"])
                pending["target"] = event
                novice["observed_targets"] += 1
                if event["focus_required"] and (not event["on_screen"] or not event["focus"]["visible"]):
                    finding("TARGET_NOT_VISIBLE", "failure", pending, "NEXT opened without a visible, in-panel focused control")
                continue

            require(expected is not None and expected[0] == kind, "unexpected or missing novice event")
            _, partner = expected
            expected = None
            if kind == "start":
                require(not started and event["schema"] == SCHEMA and event["profile"] == profile
                        and event["step_limit"] == STEP_LIMIT, "incorrect novice start")
                started = True
            elif kind == "card":
                require(integer(event["step"]) and event["step"] == partner["step"] == novice["observed_cards"] + 1
                        and event["step"] <= STEP_LIMIT and integer(event["tick"]) and event["tick"] == partner["tick"],
                        "bad card step or tick")
                card = event["card"]
                validate_card(card)
                validate_progress(event["before"])
                require(event["before"]["milestones"] == milestones_seen, "card milestone count differs from observed milestones")
                paths = card["routes"]
                shown = "NEXT: " + paths[0] if len(paths) == 1 else ""
                require(partner["guidance"] == shown, "action text not derived from presented NEXT")
                pending = {"step": event["step"], "tick": event["tick"], "module": partner["module"],
                           "card": card, "before": event["before"]}
                novice["last_observation"] = pending
                novice["observed_cards"] += 1
                if not card["visible"] or not paths or len(paths) == 1 and not paths[0].strip():
                    finding("NEXT_MISSING", "failure", pending, "No named visible NEXT action")
                elif len(paths) != 1:
                    finding("NEXT_AMBIGUOUS", "failure", pending, "Multiple visible NEXT paths compete")
                elif paths != card["source_routes"]:
                    finding("NEXT_DISPLAY_MISMATCH", "failure", pending, "Presented path differs from authored NEXT")
                button = card["button"]
                if not button["visible"] or not button["text"].strip():
                    finding("NEXT_BUTTON_MISSING", "failure", pending, "No named visible guide button")
                elif button["disabled"]:
                    finding("NEXT_BUTTON_DISABLED", "failure", pending, "Guide button is disabled")
                    if not (button["hint"].strip() or card["hint"].strip() or any(
                            row["text"].strip() and row["topic"] in ("Need", "First", "Blocked") for row in card["context"])):
                        finding("BLOCKER_UNEXPLAINED", "failure", pending, "Disabled guide exposes no visible need, setup or reason")
                blockers = " ".join([button["hint"], card["hint"], *(
                    row["text"] for row in card["context"] if row["topic"] in ("Need", "First", "Blocked"))])
                # Only a candidate: natural language varies, and an acquisition
                # route might be explained elsewhere. No hidden prerequisite
                # graph is used to invent a missing part or declare a softlock.
                missing_part = re.search(r"\b(?:need(?:s|ed)?|missing|requires?|shortfall|not enough)\b", blockers, re.I) and re.search(
                    r"\b(?:part|component|drill|bit|tool|specimen|rock|ore|ingot|stock|materials?)\b", blockers, re.I)
                acquisition = any(row["topic"] == "Where" and row["text"].strip() for row in card["context"]) or re.search(
                    r"\b(?:acquire|collect|mine|drill|cast|fabricate|build|make|recover|salvage|fit|install|fetch|find|drive|go to)\b",
                    " ".join(paths + [r["text"] for r in card["context"] if r["topic"] == "First"]), re.I)
                if missing_part and not acquisition and (button["disabled"] or any(r["topic"] == "Blocked" for r in card["context"])):
                    finding("ACQUISITION_HINT_UNCLEAR", "candidate", pending,
                            "Presented missing-material/component context does not name an acquisition action or location")
            elif kind == "result":
                require(pending is not None and integer(event["step"]) and event["step"] == partner["step"] == pending["step"]
                        and integer(event["tick"]) and event["tick"] == partner["tick"] >= pending["target"]["tick"]
                        and string(event["action"]) and event["action"] == partner["action"], "bad action receipt")
                validate_progress(event["after"])
                require(event["after"]["energy_j"] == partner["energy_j"]
                        and event["after"]["storage_kg"] == partner["storage_kg"]
                        and pending["before"]["milestones"] <= event["after"]["milestones"] == milestones_seen,
                        "progress contradicts guided result")
                reasons = progress_reasons(pending["before"], event["after"], " ".join(pending["card"]["routes"]))
                pending["result"] = {**event, "progress_witnesses": reasons}
                novice["observed_results"] += 1
                novice["progress_actions" if reasons else "no_witness_actions"] += 1
                focus = pending["target"]["focus"]
                if event["action"] == "nothing to press":
                    finding("ACTION_NOT_FOUND", "candidate", pending, "Known route adapter found no actionable control")
                    if pending["target"]["focus_required"] and focus["present"] and focus["disabled"]:
                        finding("TARGET_DISABLED", "candidate", pending, "Focused control disabled; inspect its hint and card")
                key = (tuple(pending["card"]["routes"]), event["action"])
                repeat_count = repeat_count + 1 if key == repeat_key and not reasons else (0 if reasons else 1)
                repeat_key = key
                recent = [] if reasons else (recent + [key])[-2 * STALL_REPEATS:]
                if repeat_count >= STALL_REPEATS:
                    finding("REPEATED_WITHOUT_PROGRESS", "candidate", pending,
                            f"At least {STALL_REPEATS} consecutive same actions without a scoped progress witness")
                if len(recent) == 2 * STALL_REPEATS and recent[0] != recent[1] and len(set(recent)) == 2 and all(
                        recent[i] == recent[i % 2] for i in range(len(recent))):
                    finding("ALTERNATING_WITHOUT_PROGRESS", "candidate", pending,
                            "Two actions alternate for eight decisions without a scoped progress witness")
                pending = None
            elif kind == "end":
                require(integer(event["steps"]) and event["steps"] == partner["steps"] == novice["observed_cards"]
                        and integer(event["failures"]) and event["failures"] == partner["failures"],
                        "inconsistent novice end")
                ended = True
            else:
                raise ValueError("unknown novice event")

        require(started and ended and expected is None and guided_end is not None, "missing novice start/end or paired receipt")
        require(novice["observed_cards"] == guided["decisions"]
                and novice["observed_results"] == guided["completed"], "inconsistent guided and novice counts")
        require(guided["classification"] in ("PASS", "FAIL"), "underlying guided evidence invalid")
        require(guided["classification"] != "PASS" or (
            pending is None and novice["observed_cards"] == novice["observed_targets"] == novice["observed_results"] > 0),
            "incomplete successful novice walk")
        hard = novice["failure_occurrences"] > 0
        novice.update(classification="FAIL" if hard or guided["classification"] == "FAIL" else "PASS",
                      reason="visible guidance assertion or guided route failed" if hard or guided["classification"] == "FAIL" else "")
    except (ValueError, KeyError, TypeError, OverflowError) as exc:
        novice["reason"] = str(exc)
    # A successful underlying route cannot mask invalid novice evidence.
    report["classification"] = novice["classification"]
    report["reason"] = novice["reason"]
    return report
