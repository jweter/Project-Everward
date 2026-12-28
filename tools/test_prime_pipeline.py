"""Regression tests for the staged Prime asset acceptance contract."""
import contextlib
import importlib.util
import io
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

SCRIPT = Path(__file__).parent / "blender" / "run_pipeline.py"
SPEC = importlib.util.spec_from_file_location("prime_run_pipeline", SCRIPT)
pipeline = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(pipeline)


class StagedAssetAcceptanceTest(unittest.TestCase):
    def execute(self, metrics_by_mode):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            workspace = root / "output"
            parts_dir = root / "parts"
            executable = root / "engine.exe"
            executable.touch()

            def generate(_blender, part, output):
                (output / (part + ".glb")).write_bytes(b"fixture")
                return True, "ASSET_BUILT " + part

            def run(command, label, cwd=None):
                for arg in command:
                    if str(arg).startswith("--out="):
                        mode_dir = Path(str(arg)[6:])
                        (mode_dir / "metrics.txt").write_text(
                            metrics_by_mode[mode_dir.name], encoding="utf-8")
                return subprocess.CompletedProcess(command, 0, "", "")

            args = [str(SCRIPT), "--blender", str(executable), "--godot",
                    str(executable), "--workspace", str(workspace),
                    "--parts", "radio_dish", "radiator", "--stage", "--accept"]
            with patch.object(sys, "argv", args), \
                 patch.object(pipeline, "PARTS_DIR", parts_dir), \
                 patch.object(pipeline, "generate", side_effect=generate), \
                 patch.object(pipeline, "validate", return_value=(True, {})), \
                 patch.object(pipeline, "run", side_effect=run), \
                 contextlib.redirect_stdout(io.StringIO()) as output:
                result = pipeline.main()
            report = json.loads((workspace / "pipeline_report.json").read_text())
            self.assertEqual(report["staged"], ["radio_dish", "radiator"])
            return result, report, output.getvalue()

    def test_rejects_partial_staged_assets_even_when_another_model_loaded(self):
        result, report, output = self.execute({
            "probeshot": "probe parts modelled=2/12 modelled=[radio_dish, hull] procedural=[radiator] ignored=[]",
            "visualtest": "PASS"})
        self.assertEqual(result, 1)
        self.assertEqual(report["accept"]["probeshot"]["missing_staged"], ["radiator"])
        self.assertIn("radiator", output)

    def test_accepts_all_staged_assets_with_unrelated_model_and_silent_visual_mode(self):
        result, _, _ = self.execute({
            "probeshot": "probe parts modelled=3/12 modelled=[radio_dish, radiator, hull] procedural=[] ignored=[]",
            "visualtest": "PASS"})
        self.assertEqual(result, 0)

    def test_rejects_uninstanced_asset(self):
        result, _, _ = self.execute({
            "probeshot": "probe parts modelled=1/12 modelled=[radio_dish] procedural=[] ignored=[radiator]",
            "visualtest": "PASS"})
        self.assertEqual(result, 1)

    def test_rejects_absent_manifest(self):
        result, _, _ = self.execute({"probeshot": "PASS", "visualtest": "PASS"})
        self.assertEqual(result, 1)


if __name__ == "__main__":
    unittest.main()
