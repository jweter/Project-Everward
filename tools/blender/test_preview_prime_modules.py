"""Blender-free geometry contracts; real GLB/render acceptance is separate."""
import importlib.util
import math
from pathlib import Path
import sys
import types
import unittest
from collections import Counter
from unittest.mock import Mock, patch

SCRIPT = Path(__file__).with_name("preview_prime_modules.py")


def load_generator():
    fake_bpy = types.ModuleType("bpy")
    fake_mathutils = types.ModuleType("mathutils")
    fake_mathutils.Vector = tuple
    fake_build = types.ModuleType("everward_build")
    fake_build.socket = Mock()
    fake_build.rod = Mock()
    with patch.dict(sys.modules, {"bpy": fake_bpy, "mathutils": fake_mathutils,
                                  "everward_build": fake_build}):
        spec = importlib.util.spec_from_file_location("prime_generator_test", SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
    return module, fake_build


class OpticalShroudTest(unittest.TestCase):
    def setUp(self):
        self.module, self.build = load_generator()

    def test_shroud_is_annular_and_has_no_front_disc(self):
        vertices, faces = self.module.hollow_sleeve_geometry(0, .32, .60, .50)
        self.assertEqual((len(vertices), len(faces)), (128, 128))
        front_faces = [face for face in faces if all(abs(vertices[i][1]) < 1e-8 for i in face)]
        self.assertEqual(len(front_faces), 32)
        for face in front_faces:
            self.assertGreaterEqual(min(math.hypot(vertices[i][0], vertices[i][2])
                                        for i in face), .50 - 1e-6)
        # The annular sleeve is watertight despite having a clear central tunnel.
        edges = Counter(tuple(sorted((face[k], face[(k + 1) % len(face)])))
                        for face in faces for k in range(len(face)))
        self.assertEqual(set(edges.values()), {2})

    def test_invalid_dimensions_are_rejected(self):
        for dims in ((0, .32, .60, 0), (0, .32, .50, .60), (.32, 0, .60, .50)):
            with self.subTest(dims=dims), self.assertRaises(ValueError):
                self.module.hollow_sleeve_geometry(*dims)

    def test_telescope_uses_open_shroud_with_visible_lens(self):
        axial = Mock()
        shroud = Mock()
        ring = Mock()
        with patch.object(self.module, "axial", axial), \
             patch.object(self.module, "hollow_sleeve", shroud), \
             patch.object(self.module, "ring", ring):
            self.module.telescope()
        shroud.assert_called_once_with("objective_shroud", 0, .32, .60, .50, "machined_alloy")
        self.assertIn((("lens", .025, .065, .46, "optics"), {}), axial.call_args_list)
        self.build.socket.assert_any_call("socket_fwd")
        self.build.socket.assert_any_call("socket_aft", (0, -2.7, 0))


if __name__ == "__main__":
    unittest.main()
