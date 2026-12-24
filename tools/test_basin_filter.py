"""Source guard for the embedded basin shader; not a GPU quality test."""
import re
import unittest
from pathlib import Path


class BasinFilterTest(unittest.TestCase):
    def test_uniform_derivative(self):
        source = (Path(__file__).parent /
                  "godot/world-spike/earned_eye/ground_material.gd").read_text(encoding="utf-8")
        code = re.sub(r"//[^\n]*", "", source)
        code = re.sub(r"\s+", "", code)
        before, branch, after = code.partition("if(high>9.0){")
        self.assertTrue(branch, "Update guard when changing the ledge threshold")
        self.assertIn("floatbed_width=max(0.35,fwidth(high)*1.5);", before)
        self.assertNotIn("fwidth(high)", after)
        self.assertIn("floatwide=bed_width;", after)


if __name__ == "__main__":
    unittest.main()
