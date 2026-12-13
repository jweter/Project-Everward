"""Deterministic fixtures for the offline visualtest comparison."""

from copy import deepcopy
import unittest

from godot.playtest.frame_pacing import compare, summarize


class FramePacingTests(unittest.TestCase):
    def setUp(self):
        self.report = {
            "schema": "everward.godot.evidence/1", "mode": "visualtest", "verdict": "PASS",
            "build": {"known": True, "dirty": False, "commit": "a" * 40},
            "extension": {"loaded": True, "md5": "1" * 32},
            "engine": {"renderer": "test", "display": "windows", "hash": "a" * 40},
            "host": {"os": "Windows", "memory": {"physical": 16000000000}},
            "frame_pacing": {
                "window": "visualtest/steady-arm-v1", "cpu": "test", "driver": "vulkan",
                "vsync": 1, "resolution": [1280, 720], "fps_limit": 60, "physics_hz": 60,
                "intervals_us": [20000] * 200, "static_peak_bytes": 1048576,
            },
        }

    def test_hitch_survives_aggregation(self):
        baseline = summarize(self.report)
        self.report["frame_pacing"]["intervals_us"][5] = 480000
        current = summarize(self.report)
        self.assertEqual(current["metrics"]["p99_ms"], 20)
        self.assertEqual(current["metrics"]["slowest_1pct_fps"], 4)
        self.assertEqual(current["metrics"]["worst_ms"], 480)
        self.assertAlmostEqual(current["metrics"]["fps"], 200 / 4.46)
        self.assertCountEqual(compare(baseline, current)["slower_or_larger"],
                              ["fps", "slowest_1pct_fps", "worst_ms"])

    def test_no_startup_or_headless_evidence(self):
        for section, field, value in [
            ("engine", "display", "headless"), ("build", "dirty", True),
            ("extension", "md5", ""), ("frame_pacing", "intervals_us", []),
            ("frame_pacing", "intervals_us", [0]), ("frame_pacing", "intervals_us", [True])
        ]:
            case = deepcopy(self.report)
            case[section][field] = value
            with self.assertRaises(ValueError):
                summarize(case)
        self.report["mode"] = "openingtest"
        with self.assertRaises(ValueError):
            summarize(self.report)

    def test_failed_current_is_still_failed(self):
        baseline = summarize(self.report)
        self.report["verdict"] = "FAIL"
        current = summarize(self.report)
        self.assertEqual(compare(baseline, current)["slower_or_larger"], [])
        self.assertEqual(current["visual_verdict"], "FAIL")
        with self.assertRaises(ValueError):
            compare(current, baseline)

    def test_reject_unmatched_render_settings(self):
        baseline = summarize(self.report)
        self.report["frame_pacing"]["resolution"] = [1920, 1080]
        with self.assertRaises(ValueError):
            compare(baseline, summarize(self.report))


if __name__ == "__main__":
    unittest.main()
