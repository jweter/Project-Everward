"""Cheap, Blender-free preflight regression tests for the mounting preview.

These deliberately test only errors before geometry is created. A real headless
Blender export, GLB reimport, visual inspection, and Godot acceptance remain
separate mandatory evidence before production use.
"""
import importlib.util
from pathlib import Path
import sys
import tempfile
import types
import unittest
from unittest.mock import Mock, patch


SCRIPT = Path(__file__).with_name("detail_radiator_mount.py")


def load_with_blender_stub():
    bpy = types.ModuleType("bpy")
    bpy.ops = types.SimpleNamespace(wm=types.SimpleNamespace(open_mainfile=Mock()))
    bpy.context = types.SimpleNamespace(scene=types.SimpleNamespace(objects={
        "socket_mount": types.SimpleNamespace(type="EMPTY")
    }))
    bpy.data = types.SimpleNamespace(materials={name: object() for name in (
        "machined_alloy", "bronze_accent", "radiator_mesh"
    )})
    mathutils = types.ModuleType("mathutils")
    mathutils.Vector = object
    with patch.dict(sys.modules, {"bpy": bpy, "mathutils": mathutils}):
        spec = importlib.util.spec_from_file_location("radiator_mount_under_test", SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
    return module, bpy


class MountPreflightTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.source = self.root / "candidate.blend"
        self.source.write_bytes(b"stub only, not a real Blender file")
        self.output = self.root / "output"
        self.module, self.bpy = load_with_blender_stub()

    def invoke(self, source=None, output=None):
        with patch.object(sys, "argv", ["blender", "--", "--input",
                                        str(source or self.source), "--output",
                                        str(output or self.output)]):
            self.module.main()

    def test_missing_input_fails_before_touching_scene(self):
        with self.assertRaises(FileNotFoundError):
            self.invoke(source=self.root / "absent.blend")
        self.bpy.ops.wm.open_mainfile.assert_not_called()
        self.assertFalse(self.output.exists())

    def test_wrong_extension_rejected(self):
        wrong = self.root / "not_a_blend.txt"
        wrong.write_text("not a scene")
        with self.assertRaises(FileNotFoundError):
            self.invoke(source=wrong)
        self.bpy.ops.wm.open_mainfile.assert_not_called()

    def test_source_cannot_be_overwritten(self):
        source = self.root / "radiator_fan.blend"
        source.write_bytes(b"original")
        with self.assertRaises(ValueError):
            self.invoke(source=source, output=self.root)
        self.assertEqual(source.read_bytes(), b"original")
        self.bpy.ops.wm.open_mainfile.assert_not_called()

    def test_existing_candidate_artifacts_are_not_overwritten(self):
        self.output.mkdir()
        existing = self.output / "radiator_fan.glb"
        existing.write_bytes(b"accepted candidate")
        with self.assertRaises(FileExistsError):
            self.invoke()
        self.assertEqual(existing.read_bytes(), b"accepted candidate")
        self.bpy.ops.wm.open_mainfile.assert_not_called()

    def test_mount_socket_is_required(self):
        self.bpy.context.scene.objects.clear()
        with self.assertRaisesRegex(RuntimeError, "socket_mount"):
            self.invoke()
        self.assertFalse(self.output.exists())

    def test_materials_are_required(self):
        self.bpy.data.materials.pop("radiator_mesh")
        with self.assertRaisesRegex(RuntimeError, "radiator_mesh"):
            self.invoke()
        self.assertFalse(self.output.exists())


if __name__ == "__main__":
    unittest.main()
