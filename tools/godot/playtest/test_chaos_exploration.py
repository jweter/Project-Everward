"""Coverage exploration tests; receipt fixtures are synthetic, not game QA."""
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from chaos_replay import inspect_trace, sha
from test_chaos_replay import trace
from chaos_exploration import Frontier, action, start_plan, state_edges
import run_chaos_exploration as runner

BUILD = "a" * 40
SEED = 42


def log_for(plan, fail=None):
    raw = trace(plan, profile="replay", seed=SEED, fail=fail)
    rows = []
    saved = False
    saves = restores = 0
    for line in raw.splitlines():
        prefix, data = line.split(" ", 1)
        row = json.loads(data)
        if prefix == "CHAOS_RESULT":
            name = plan[row["index"]]["action"]
            if name == "save":
                row["result"] = "saved"
                saved = True
                saves += 1
            elif name == "restore":
                row["result"] = "restored" if saved else "no checkpoint"
                restores += int(saved)
        elif prefix == "CHAOS_END":
            row["saves"] = saves
            row["restores"] = restores
            row["checks"] += restores
        rows.append(prefix + " " + json.dumps(row))
    return "\n".join(rows)


def evidence(plan, raw=None):
    return inspect_trace(0, raw or log_for(plan), "replay", SEED, len(plan), "rebel", plan)


class FrontierTests(unittest.TestCase):
    def test_only_observed_transitions_and_wait_classes(self):
        plan = [action("wait", 1), action("wait", 2), action("wait", 60)]
        edges = state_edges(evidence(plan))
        self.assertEqual(len(edges), 3)
        self.assertEqual(edges[0][0], ("start",))
        self.assertEqual(edges[0][1], ("wait", "short"))
        self.assertEqual(edges[-1][1], ("wait", "long"))
        bad = evidence(plan, log_for(plan).replace("CHAOS_END", "UNKNOWN_END"))
        self.assertEqual(state_edges(bad), [])

    def test_state_abstraction_not_raw_numbers(self):
        plan = [action("W"), action("X")]
        raw = log_for(plan)
        a = state_edges(evidence(plan, raw))
        b = state_edges(evidence(plan, raw.replace('"energy_j": 20.0', '"energy_j": 100.0')))
        self.assertEqual(a, b)
        c = state_edges(evidence(plan, raw.replace('"storage_kg": 0.0', '"storage_kg": 1.0')))
        self.assertNotEqual(a, c)

    def test_frontier_deterministic_and_adapts_only_to_valid_evidence(self):
        f = Frontier(SEED, 6)
        g = Frontier(SEED, 6)
        plan = start_plan(6)
        for frontier in (f, g):
            frontier.record_attempt(plan)
            frontier.observe(evidence(plan), 0)
        self.assertEqual(f.next_plan(6), g.next_plan(6))
        candidate = f.next_plan(6)
        self.assertIsNotNone(candidate)
        self.assertNotEqual(candidate["plan"], plan)
        self.assertEqual(candidate["plan"][:-1], f.witnesses[tuple(candidate["state"])]["plan"])
        f.record_attempt(candidate["plan"])
        self.assertNotEqual(f.next_plan(6)["plan"], candidate["plan"])
        old = set(f.coverage)
        f.observe({"classification": "INCONCLUSIVE"}, 1)
        self.assertEqual(f.coverage, old)
        self.assertLessEqual(len(f.next_plan(1)["plan"]), 1)

    def test_new_observed_state_changes_next_plan(self):
        plan = [action("W")]*4
        raw = log_for(plan)
        rows = []
        for line in raw.splitlines():
            prefix, data = line.split(" ", 1)
            row = json.loads(data)
            if prefix == "CHAOS_RESULT" and row["index"] >= 2:
                row["storage_kg"] = 1.0
            rows.append(prefix + " " + json.dumps(row))
        a, b = Frontier(SEED, 6), Frontier(SEED, 6)
        for frontier, receipt in ((a, raw), (b, "\n".join(rows))):
            frontier.record_attempt(plan)
            frontier.observe(evidence(plan, receipt), 0)
        self.assertNotEqual(a.next_plan(6)["plan"], b.next_plan(6)["plan"])
        self.assertNotEqual(a.next_plan(6)["state"], b.next_plan(6)["state"])

    def test_shortest_witness_not_random_raw_state(self):
        f = Frontier(SEED, 6)
        plan = [action("W"), action("W"), action("W")]
        f.observe(evidence(plan), 0)
        self.assertLess(max(len(w["plan"]) for w in f.witnesses.values()), 3)
        self.assertGreater(len(f.coverage), 0)


class CampaignTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.project = self.root / "project"
        self.project.mkdir()
        (self.project / "project.godot").touch()
        self.godot = self.root / "godot"
        self.godot.write_bytes(b"fake")
        self.out = self.root / "out"

    def run_campaign(self, **kwargs):
        config = dict(godot=self.godot, project=self.project, out=self.out,
                      build_id=BUILD, seed=SEED, trials=3, steps=4,
                      total_steps=12, total_timeout=30, process_timeout=5)
        config.update(kwargs)
        return runner.run(**config)

    def fake(self, cmd, env, log, timeout):
        self.assertIn("--headless", cmd)
        sandbox = log.parent / "sandbox"
        self.assertEqual(env["APPDATA"], str(sandbox))
        self.assertEqual((sandbox / ".everward-chaos-replay").read_bytes(),
                         b"everward.chaos-replay/1\n")
        wire = next(x for x in cmd if x.startswith("--replay="))[9:]
        plan = [action(name, int(ticks)) for name, ticks in (x.split(":") for x in wire.split(","))]
        log.write_text(log_for(plan), encoding="utf-8")
        return 0, ""

    def test_campaign_fresh_receipts_and_budget(self):
        with patch.object(runner, "execute_bounded", side_effect=self.fake) as child:
            result = self.run_campaign(total_steps=5)
        self.assertEqual(result["classification"], "PASS")
        self.assertLessEqual(result["reserved_steps"], 5)
        self.assertEqual(child.call_count, len(result["trials"]))
        self.assertGreater(len(result["coverage"]), 0)
        for trial in result["trials"]:
            raw = (self.out / trial["directory"] / "engine.log").read_bytes()
            self.assertEqual(trial["log_sha256"], sha(raw))
        self.assertEqual(result, json.loads((self.out/"campaign.json").read_text()))

    def test_invalid_budget_or_overlap_before_launch(self):
        with patch.object(runner, "execute_bounded") as child:
            for config in ({"trials": 17}, {"steps": True}, {"total_steps": 257},
                           {"total_timeout": 601}, {"process_timeout": 121},
                           {"out": self.project/"inside"}, {"out": self.root}):
                with self.subTest(config=config), self.assertRaises(ValueError):
                    self.run_campaign(**config)
            child.assert_not_called()

    def test_minimum_trial_requirement_prevents_false_ci_green(self):
        with patch.object(runner, "execute_bounded", side_effect=self.fake):
            result = self.run_campaign(total_steps=4, minimum_trials=3)
        self.assertEqual(result["classification"], "INCONCLUSIVE")
        self.assertEqual(result["stop"], "MINIMUM_TRIALS_NOT_MET")
        self.assertEqual(len(result["trials"]), 1)

    def test_wrong_executed_plan_and_child_limit_fail_closed(self):
        def wrong(cmd, env, log, timeout):
            self.fake(cmd, env, log, timeout)
            log.write_text(log.read_text().replace('"action": "O"', '"action": "X"'))
            return 0, ""
        with patch.object(runner, "execute_bounded", side_effect=wrong):
            result = self.run_campaign()
        self.assertEqual(result["classification"], "INCONCLUSIVE")
        self.assertEqual(result["coverage"], [])
        def exceeded(cmd, env, log, timeout):
            self.fake(cmd, env, log, timeout)
            return None, "log_limit_or_read_error"
        with patch.object(runner, "execute_bounded", side_effect=exceeded):
            result = self.run_campaign(out=self.root/"other")
        self.assertEqual(result["classification"], "INCONCLUSIVE")
        self.assertEqual(result["stop"], "log_limit_or_read_error")
        self.assertEqual(result["coverage"], [])

    def test_deeply_nested_malformed_log_gets_receipt(self):
        def malformed(cmd, env, log, timeout):
            log.write_text("CHAOS_START " + "["*100000 + "]"*100000)
            return 0, ""
        with patch.object(runner, "execute_bounded", side_effect=malformed):
            result = self.run_campaign()
        self.assertEqual(result["classification"], "INCONCLUSIVE")
        self.assertEqual(result["coverage"], [])
        self.assertTrue((self.out/"trial-00"/"trial.json").exists())

    def test_invalid_evidence_cannot_grow_corpus(self):
        def bad(cmd, env, log, timeout):
            log.write_text("CHAOS_START {}")
            return 0, ""
        with patch.object(runner, "execute_bounded", side_effect=bad) as child:
            result = self.run_campaign()
        self.assertEqual(result["classification"], "INCONCLUSIVE")
        self.assertEqual(result["coverage"], [])
        self.assertEqual(child.call_count, 1)

    def test_replayed_witness_drift_is_inconclusive(self):
        calls = 0
        def drift(cmd, env, log, timeout):
            nonlocal calls
            calls += 1
            value = self.fake(cmd, env, log, timeout)
            if calls > 1:
                log.write_text(log.read_text().replace('"storage_kg": 0.0', '"storage_kg": 1.0'))
            return value
        with patch.object(runner, "execute_bounded", side_effect=drift):
            result = self.run_campaign()
        self.assertEqual(result["classification"], "INCONCLUSIVE")
        self.assertEqual(result["stop"], "WITNESS_DIVERGED")
        self.assertEqual(len(result["trials"]), 2)
        baseline = state_edges(result["trials"][0]["trace"])
        self.assertEqual(len(result["coverage"]), len(set(baseline)))

    def test_zero_process_budget_after_hash_is_inconclusive(self):
        with patch.object(runner, "execute_bounded") as child, patch.object(
                runner.time, "monotonic", side_effect=[0, 100]):
            result = self.run_campaign()
        self.assertEqual(result["classification"], "INCONCLUSIVE")
        self.assertEqual(result["stop"], "NO_EXECUTED_TRIAL")
        child.assert_not_called()

    def test_runtime_change_fails_closed(self):
        def changed(cmd, env, log, timeout):
            value = self.fake(cmd, env, log, timeout)
            (self.project/"project.godot").write_text("changed")
            return value
        with patch.object(runner, "execute_bounded", side_effect=changed):
            result = self.run_campaign()
        self.assertEqual(result["classification"], "INCONCLUSIVE")
        self.assertEqual(result["coverage"], [])

    def test_confirmed_failure_stays_red(self):
        def failure(cmd, env, log, timeout):
            wire = next(x for x in cmd if x.startswith("--replay="))[9:]
            plan = [action(name, int(ticks)) for name,ticks in (x.split(":") for x in wire.split(","))]
            log.write_text(log_for(plan, fail=(0,"energy_bounds")))
            return 1, ""
        with patch.object(runner, "execute_bounded", side_effect=failure):
            result = self.run_campaign()
        self.assertEqual(result["classification"], "FAIL")
        self.assertEqual(result["confirmation"], "REPRODUCED")
        self.assertEqual(result["coverage"], [])
        self.assertEqual(len(result["trials"]), 2)

    def test_failure_no_confirmation_on_action_budget(self):
        def fault(cmd, env, log, timeout):
            wire = next(x for x in cmd if x.startswith("--replay="))[9:]
            plan = [action(name, int(ticks)) for name,ticks in (x.split(":") for x in wire.split(","))]
            log.write_text(log_for(plan, fail=(0,"energy_bounds")))
            return 1, ""
        with patch.object(runner, "execute_bounded", side_effect=fault) as child:
            result = self.run_campaign(total_steps=5)
        self.assertEqual(result["classification"], "FAIL")
        self.assertEqual(result["confirmation"], "BUDGET_EXHAUSTED")
        self.assertEqual(result["reserved_steps"],4)
        self.assertEqual(child.call_count,1)

    def test_failure_no_confirmation_if_budget_exhausted(self):
        def failure(cmd, env, log, timeout):
            wire = next(x for x in cmd if x.startswith("--replay="))[9:]
            plan = [action(name,int(ticks)) for name,ticks in (x.split(":") for x in wire.split(","))]
            log.write_text(log_for(plan, fail=(0,"energy_bounds")))
            return 1,""
        with patch.object(runner,"execute_bounded",side_effect=failure) as child:
            result = self.run_campaign(trials=1)
        self.assertEqual(result["classification"], "FAIL")
        self.assertEqual(result["confirmation"], "BUDGET_EXHAUSTED")
        self.assertEqual(child.call_count, 1)


if __name__ == "__main__":
    unittest.main()
