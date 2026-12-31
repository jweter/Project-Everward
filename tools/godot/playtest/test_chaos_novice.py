"""Contract regressions; generated traces never count as real gameplay."""
import copy
import json
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

from chaos_guided import PROFILES
from chaos_novice import PREFIX, SCHEMA, inspect_novice, progress_reasons
from run_chaos import run_guided
from test_chaos_guided import events as guided_events

G = "CHAOS_GUIDED "


def state(milestones=0, energy=10, storage=1):
    return dict(milestones=milestones, energy_j=energy, storage_kg=storage, gas_kg=0,
                position=[0, 0, -1], heading=0, observations=0, known_lots=0,
                fixture="", fixture_load_n=0, phase="", phase_progress=0,
                phase_input_j=0, phase_temperature_k=0, eye=False)


def button(**changes):
    return dict(present=True, visible=True, disabled=False, text="Go", hint="") | changes


def card(route="Scan", **changes):
    return dict(routes=[route], source_routes=[route], notes=[], context=[], visible=True,
                hint="", button=button()) | changes


def records(profile="guided-road"):
    """Interleave the independently-valid old route with novice evidence."""
    count = 0
    for e in guided_events(profile):
        yield G, e
        kind = e["event"]
        if kind == "start":
            yield PREFIX, dict(e, schema=SCHEMA)
        elif kind == "decision":
            yield PREFIX, dict(event="card", step=e["step"], tick=e["tick"],
                               card=card(e["guidance"][6:]), before=state(count))
            yield PREFIX, dict(event="target", step=e["step"], tick=e["tick"],
                               focus=button(), on_screen=True, focus_required=False, screen="Ship")
        elif kind == "milestone":
            count += 1
        elif kind == "result":
            yield PREFIX, dict(event="result", step=e["step"], tick=e["tick"], action=e["action"],
                               after=state(count, e["energy_j"], e["storage_kg"]))
        elif kind == "end":
            yield PREFIX, dict(event="end", steps=e["steps"], failures=e["failures"])


def encode(rows):
    return "\n".join(prefix + json.dumps(event) for prefix, event in rows) + "\n"


def mutate(rows, kind, changes, step=1, prefix=PREFIX):
    out = copy.deepcopy(rows)
    for channel, event in out:
        if channel == prefix and event["event"] == kind and event.get("step", 1) == step:
            event.update(changes)
            break
    return out


def failed_card(snapshot):
    shown = "NEXT: " + snapshot["routes"][0] if len(snapshot["routes"]) == 1 else ""
    return [(G, dict(event="start", profile="guided-road", step_limit=1600)),
            (PREFIX, dict(event="start", profile="guided-road", step_limit=1600, schema=SCHEMA)),
            (G, dict(event="decision", step=1, guidance=shown, module="look", tick=1)),
            (PREFIX, dict(event="card", step=1, tick=1, card=snapshot, before=state())),
            (G, dict(event="failure", message="guide failed", failures=1)),
            (G, dict(event="end", steps=1, loads=0, lowest_j=7, reached=[], failures=1)),
            (PREFIX, dict(event="end", steps=1, failures=1))]


def friction_trace(routes, advancing=False):
    start = failed_card(card())[:2]
    rows = list(start)
    for i, route in enumerate(routes, 1):
        tick = 2*i
        before = state(energy=100-i, storage=1+i*.01 if advancing else 1)
        after = state(energy=99-i, storage=before["storage_kg"]+.01 if advancing else 1)
        rows.extend([
            (G, dict(event="decision", step=i, guidance="NEXT: "+route, module="look", tick=tick)),
            (PREFIX, dict(event="card", step=i, tick=tick, card=card(route), before=before)),
            (PREFIX, dict(event="target", step=i, tick=tick, focus=button(), on_screen=True,
                          focus_required=False, screen="Ship")),
            (G, dict(event="result", step=i, action="used the keys", tick=tick+1,
                     energy_j=after["energy_j"], storage_kg=after["storage_kg"], failures=0)),
            (PREFIX, dict(event="result", step=i, tick=tick+1, action="used the keys", after=after)),
        ])
    rows.extend([(G, dict(event="failure", message="walk stopped", failures=1)),
                 (G, dict(event="end", steps=len(routes), loads=0, lowest_j=7, reached=[], failures=1)),
                 (PREFIX, dict(event="end", steps=len(routes), failures=1))])
    return rows


class NoviceTests(unittest.TestCase):
    def test_all_legacy_routes_correlate(self):
        for profile in PROFILES:
            result = inspect_novice(0, encode(records(profile)), profile)
            self.assertEqual(result["classification"], "PASS", result)
            n = result["novice"]
            self.assertEqual(n["observed_cards"], n["observed_results"])
            self.assertEqual(n["observed_targets"], result["completed"])
            self.assertTrue(n["progress_actions"])
            self.assertFalse(n["findings"])

    def test_missing_forged_and_misordered_receipts_cannot_pass(self):
        rows = list(records())
        for candidate in (
            [r for r in rows if r[0] == G],
            rows[:-1], rows[1:], rows + [rows[1]], rows[:3] + rows[4:],
            mutate(rows, "card", {"tick": 999}),
            mutate(rows, "card", {"before": state(milestones=1)}),
            mutate(rows, "target", {"focus_required": True}),
            mutate(rows, "result", {"action": "forged"}),
            mutate(rows, "result", {"after": state(energy=999)}),
            mutate(rows, "result", {"after": state(energy=float("nan"))}),
            mutate(rows, "card", {"card": card("different from decision")}),
            mutate(rows, "card", {"card": card("eye", context=[{"topic":"Where","text":"invented"}])}),
            mutate(rows, "card", {"step": True}),
        ):
            with self.subTest(candidate=len(candidate)):
                self.assertEqual(inspect_novice(0, encode(candidate), "guided-road")["classification"],
                                 "ENVIRONMENT_FAILURE")
        self.assertEqual(inspect_novice(0, encode(rows) + PREFIX + "{bad", "guided-road")["classification"],
                         "ENVIRONMENT_FAILURE")

    def test_card_absent_ambiguous_mismatch_and_disabled(self):
        cases = (
            (card(routes=[], source_routes=["Scan"]), "NEXT_MISSING"),
            (card(routes=["Scan", "Collect"]), "NEXT_AMBIGUOUS"),
            (card(source_routes=["Harvest"]), "NEXT_DISPLAY_MISMATCH"),
            (card(visible=False), "NEXT_MISSING"),
            (card(button=button(visible=False)), "NEXT_BUTTON_MISSING"),
            (card(button=button(disabled=True)), "BLOCKER_UNEXPLAINED"),
        )
        for snapshot, expected in cases:
            with self.subTest(expected=expected):
                result = inspect_novice(1, encode(failed_card(snapshot)), "guided-road")
                self.assertEqual(result["classification"], "FAIL", result)
                self.assertIn(expected, {f["code"] for f in result["novice"]["findings"]})
                self.assertEqual(result["novice"]["observed_results"], 0)

    def test_blocker_acquisition_candidate_does_not_invent_location(self):
        hint = "Missing drill bit"
        snapshot = card("Review readiness", notes=[hint], context=[{"topic":"Blocked","text":hint}],
                        button=button(disabled=True, hint=hint))
        report = inspect_novice(1, encode(failed_card(snapshot)), "guided-road")
        codes = {f["code"] for f in report["novice"]["findings"]}
        self.assertIn("ACQUISITION_HINT_UNCLEAR", codes)
        self.assertNotIn("BLOCKER_UNEXPLAINED", codes)
        snapshot["context"].append({"topic":"Where","text":"Western rock"})
        snapshot["notes"].append("Western rock")
        report = inspect_novice(1, encode(failed_card(snapshot)), "guided-road")
        self.assertNotIn("ACQUISITION_HINT_UNCLEAR", {f["code"] for f in report["novice"]["findings"]})

    def test_broken_card_cannot_pass_even_with_complete_old_walk(self):
        rows = list(records())
        rows = mutate(rows, "card", {"card": card("eye", button=button(disabled=True, hint="power"))})
        result = inspect_novice(0, encode(rows), "guided-road")
        self.assertEqual(result["guided_classification"], "PASS")
        self.assertEqual(result["classification"], "FAIL")

    def test_target_offscreen_objective_failure(self):
        rows = list(records())
        rows = mutate(rows, "decision", {"module": "goal_research"}, prefix=G)
        rows = mutate(rows, "target", {"focus_required": True, "on_screen": False})
        result = inspect_novice(0, encode(rows), "guided-road")
        self.assertEqual(result["classification"], "FAIL")
        self.assertIn("TARGET_NOT_VISIBLE", {f["code"] for f in result["novice"]["findings"]})

    def test_same_action_no_progress_deduplicated(self):
        rows = friction_trace(["Scan"]*7)
        result = inspect_novice(1, encode(rows), "guided-road")
        findings = result["novice"]["findings"]
        self.assertEqual(len(findings), 1, findings)
        self.assertEqual(findings[0]["code"], "REPEATED_WITHOUT_PROGRESS")
        self.assertEqual(findings[0]["severity"], "candidate")
        self.assertEqual(findings[0]["first_step"], 4)
        self.assertEqual(findings[0]["last_step"], 7)
        self.assertEqual(findings[0]["occurrences"], 4)
        self.assertEqual(len(findings[0]["fingerprint"]), 64)
        again = inspect_novice(1, encode(rows), "guided-road")
        self.assertEqual(again["novice"]["findings"], findings)

    def test_alternating_stall_but_real_work_is_not_stall(self):
        for route, code in ((["Scan", "Collect"]*4, "ALTERNATING_WITHOUT_PROGRESS"),
                            (["Mine"]*8, "REPEATED_WITHOUT_PROGRESS")):
            result = inspect_novice(1, encode(friction_trace(route)), "guided-road")
            self.assertIn(code, {f["code"] for f in result["novice"]["findings"]})
            result = inspect_novice(1, encode(friction_trace(route, advancing=True)), "guided-road")
            self.assertFalse(result["novice"]["findings"], result)
            self.assertEqual(result["novice"]["progress_actions"], 8)

    def test_noop_disabled_focus_candidate(self):
        rows = friction_trace(["Research"])
        rows = mutate(rows, "decision", {"module":"goal_research"}, prefix=G)
        rows = mutate(rows, "target", {"focus_required":True,"focus":button(disabled=True,hint="Missing tool")})
        rows = mutate(rows, "result", {"action":"nothing to press"})
        rows = mutate(rows, "result", {"action":"nothing to press"}, prefix=G)
        result = inspect_novice(1, encode(rows), "guided-road")
        self.assertEqual({f["code"] for f in result["novice"]["findings"]}, {"ACTION_NOT_FOUND","TARGET_DISABLED"})

    def test_energy_drain_not_progress_and_recharge_only_when_named(self):
        before = state(energy=10)
        self.assertEqual(progress_reasons(before, state(energy=9), "Recharge"), [])
        self.assertEqual(progress_reasons(before, state(energy=11), "Scan"), [])
        self.assertEqual(progress_reasons(before, state(energy=11), "Recharge"), ["recharge"])
        self.assertEqual(progress_reasons(before | {"heading":359}, before | {"heading":0.5}, "Turn"), ["turn"])
        self.assertEqual(progress_reasons(before, before | {"phase_progress":.02}, "Observe"), ["process"])
        self.assertEqual(progress_reasons(before, before | {"phase_input_j":1}, "Observe"), ["process"])
        cooling=before | {"phase":"phase research | cooling | lot-1","phase_temperature_k":400}
        self.assertEqual(progress_reasons(cooling,cooling | {"phase_temperature_k":399}, "Observe"), ["process"])

    def test_environment_and_engine_error_never_success(self):
        log = encode(records())
        for status, suffix, expected in ((None, "", "ENVIRONMENT_FAILURE"), (2, "", "ENVIRONMENT_FAILURE"),
                                         (0, "ERROR: native failure", "REVIEW_REQUIRED")):
            self.assertEqual(inspect_novice(status, log+suffix, "guided-road")["classification"], expected)

    def test_launcher_opt_in_isolated_and_exact_receipt(self):
        with tempfile.TemporaryDirectory() as temp:
            root=Path(temp)
            (root/"project.godot").touch()
            out=root/"new"
            def process(cmd, **kw):
                self.assertIn("--chaos-novice", cmd)
                self.assertIn("--chaos-guided", cmd)
                self.assertIn("--workshop", cmd)
                self.assertTrue((out/"sandbox"/".everward-chaos-guided").is_file())
                self.assertFalse(any(v.startswith("--from-save") for v in cmd))
                self.assertEqual(kw["timeout"], 3600)
                kw["stdout"].write(encode(records("guided-workshop")))
                return subprocess.CompletedProcess(cmd, 0)
            with patch("run_chaos.subprocess.run", side_effect=process):
                result=run_guided(root/"godot",root,out,"guided-workshop",3600,"fixture",novice=True)
            self.assertEqual(result["classification"], "PASS")
            self.assertTrue(result["novice_mode"])
            self.assertEqual(result, json.loads((out/"report.json").read_text()))


if __name__ == "__main__":
    unittest.main()
