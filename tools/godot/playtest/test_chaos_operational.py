import unittest
from unittest.mock import patch
import tempfile
from pathlib import Path

import test_chaos_triage as fixture
import test_chaos_novice as novice
from chaos_novice import inspect_novice
from operational_chaos import operational


class OperationalTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.fx = fixture.TriageTests()
        self.fx.root = self.root

    def test_wrong_profile_missing_receipts_and_build_never_green(self):
        rebel, replay = self.fx.pair()
        result = operational(fixture.BUILD, rebel, self.root/"absent", rebel, replay)
        self.assertEqual(result["profiles"]["normal"], "REVIEW_REQUIRED")
        self.assertEqual(result["profiles"]["novice"], "REVIEW_REQUIRED")
        self.assertEqual(result["profiles"]["rebel"], "FAIL")
        self.assertEqual(result["disposition"], "DEFECT_REVIEW")
        result = operational("f"*40, rebel, rebel, rebel, replay)
        self.assertEqual(result["disposition"], "EVIDENCE_REVIEW")
        self.assertNotIn("PASS", result["profiles"].values())

    def test_green_requires_novice_mode_and_exact_replay(self):
        rows = [
            dict(input=1, family="normal", status="PASS", evidence={}),
            dict(input=2, family="guided-workshop", status="PASS", evidence={"novice_mode": True}),
            dict(input=3, family="rebel", status="PASS", evidence={}),
            dict(input=3, family="opening-replay", status="EXACT_BASELINE_REPRODUCED"),
        ]
        model = dict(triage=dict(runs=rows, defect_proposals=[], friction_candidates=[]), truncated=False)
        with patch("operational_chaos.collect", return_value=model):
            args = (fixture.BUILD, None, None, None, None)
            self.assertEqual(operational(*args)["disposition"], "VERIFIED_EVIDENCE")
            rows[1]["evidence"]["novice_mode"] = False
            self.assertEqual(operational(*args)["disposition"], "EVIDENCE_REVIEW")
            rows[1]["evidence"]["novice_mode"] = True
            rows[3]["status"] = "NOT_RUN_FOR_PASS"
            self.assertEqual(operational(*args)["disposition"], "EVIDENCE_REVIEW")
            rows[3]["status"] = "EXACT_BASELINE_REPRODUCED"
            model["triage"]["friction_candidates"].append(dict(
                fingerprint="a"*64, code="REPEATED_WITHOUT_PROGRESS", disposition="FRICTION_REVIEW_ONLY"))
            self.assertEqual(operational(*args)["disposition"], "FRICTION_REVIEW")

    def test_novice_candidate_is_not_a_reproduced_defect(self):
        snapshot = novice.card("Review readiness", notes=["Missing drill bit"],
                               context=[{"topic":"Blocked","text":"Missing drill bit"}],
                               button=novice.button(disabled=True, hint="Missing drill bit"))
        raw = novice.encode(novice.failed_card(snapshot))
        p = self.fx.godot("novice", "guided-road", 1, raw,
                          inspect_novice(1, raw, "guided-road"), novice_mode=True)
        result = operational(fixture.BUILD, self.root/"none", p, self.root/"none", self.root/"none")
        self.assertEqual(result["profiles"]["novice"], "FAIL")
        self.assertEqual(result["disposition"], "DEFECT_REVIEW")
        self.assertEqual(result["admission"], "NOT_REQUESTED")
        self.assertEqual(result["publication"], "PROPOSAL_ONLY")
        self.assertEqual(result["release_gate"], "UNCHANGED")
        self.assertNotIn("Missing drill bit", str(result))


if __name__ == "__main__":
    unittest.main()
