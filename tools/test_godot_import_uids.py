"""A clean candidate must stay clean after Godot's headless import."""

from pathlib import Path
import re
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[1]
WORLD = "tools/godot/world-spike"


def uid_errors(paths, read):
    errors = []
    owners = {}
    for path in sorted(paths):
        if not path.endswith((".gd", ".gdshader", ".gdextension")):
            continue
        sidecar = path + ".uid"
        if sidecar not in paths:
            errors.append(f"Missing {sidecar}. Import world-spike in Godot and add the generated file.")
            continue
        uid = read(sidecar).strip()
        if not re.fullmatch(r"uid://[a-z0-9]+", uid):
            errors.append(f"Malformed ID in {sidecar}")
        elif uid in owners:
            errors.append(f"Duplicate ID in {sidecar} and {owners[uid]}")
        else:
            owners[uid] = sidecar
    return errors


class GodotImportTests(unittest.TestCase):
    def test_candidate_has_tracked_script_ids(self):
        # Ignore untracked sidecars generated during local editor use. Only
        # tracked files will be present when the updater checks out main.
        result = subprocess.check_output(
            ["git", "ls-files", "-z", "--", WORLD], cwd=ROOT
        ).decode("utf-8")
        paths = set(result.split("\0")) - {""}
        self.assertIn(f"{WORLD}/earned_eye/earned_eye.gd", paths)
        self.assertEqual(uid_errors(paths, lambda path: (ROOT / path).read_text(encoding="utf-8")), [])

    def test_missing_even_with_local_copy(self):
        local = {"a.gd": "", "a.gd.uid": "uid://local"}
        self.assertIn("Missing a.gd.uid", uid_errors({"a.gd"}, local.get)[0])

    def test_invalid_and_duplicate(self):
        local = {"a.gd": "", "a.gd.uid": "uid://same", "b.gdshader": "",
                 "b.gdshader.uid": "uid://same\n", "c.gdextension": "", "c.gdextension.uid": ""}
        errors = uid_errors(local, local.get)
        self.assertEqual(len(errors), 2)
        self.assertIn("Duplicate", errors[0])
        self.assertIn("Malformed", errors[1])


if __name__ == "__main__":
    unittest.main()
