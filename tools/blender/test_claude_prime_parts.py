"""Non-Blender regression tests for splitting Claude's exact source snapshot."""
import importlib.util
from pathlib import Path
import unittest
import hashlib
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
FILE = HERE / "claude_prime_parts.py"
spec = importlib.util.spec_from_file_location("claude_prime_parts_for_test", FILE)
parts = importlib.util.module_from_spec(spec)
spec.loader.exec_module(parts)


class OriginalClaudePartsTest(unittest.TestCase):
    def test_expected_mesh_inventory(self):
        self.assertEqual(sum(parts.EXPECTED_MESHES.values()), 635)
        self.assertEqual(len(parts.EXPECTED_MESHES), 16)
        self.assertEqual(parts.EXPECTED_MESHES["radiator_dorsal"], 19)
        self.assertEqual(parts.EXPECTED_MESHES["radiator_ventral"], 19)

    def test_four_primary_arms_and_separate_optional_sample_arm(self):
        arms = {n for n in parts.PREFIXES if n.startswith("arm_")}
        self.assertEqual(arms, {
            "arm_port_upper", "arm_port_lower", "arm_starboard_upper",
            "arm_starboard_lower"
        })
        self.assertEqual(parts.EXPECTED_MESHES["sample_arm_optional"], 8)

    def test_classification_is_explicit_and_no_geometry_silent_fallback(self):
        self.assertEqual(parts.classify("optical_telescope"), "optical_telescope")
        self.assertEqual(parts.classify("telescope_aperture"), "optical_telescope")
        self.assertEqual(parts.classify("engine_bell_00"), "engine_bell")
        self.assertEqual(parts.classify("solar_wing_ventral_hub"), "radiator_ventral")
        self.assertEqual(parts.classify("sample_arm_yoke"), "sample_arm_optional")
        self.assertEqual(parts.classify("particle_sensor"), "sensor_boom")
        with self.assertRaises(ValueError):
            parts.classify("unknown_mesh")

    def test_bundled_blend_checksum(self):
        source = HERE.parents[1] / "assets" / "prime_gen1" / "source" / "probe001cl.blend"
        self.assertTrue(source.is_file())
        digest = hashlib.sha256(source.read_bytes()).hexdigest()
        self.assertEqual(digest, parts.SOURCE_SHA256)

    def test_every_mesh_gets_unique_nested_replacement_socket(self):
        from prime_component_contract import make_component_manifest
        source_names = ["computation_core", "computation_core_hatch_01", "computation_core_run_0"]
        manifest = make_component_manifest("computation_core", source_names)
        self.assertEqual(manifest["component_count"], 3)
        self.assertEqual(len({c["socket"] for c in manifest["components"]}), 3)
        self.assertTrue(all(c["replaceable"] and c["upgradeable"]
                            for c in manifest["components"]))
        self.assertEqual(next(c for c in manifest["components"]
                              if c["source_mesh"].endswith("hatch_01"))["kind"], "access_panel")
        again = make_component_manifest("computation_core", list(reversed(source_names)))
        self.assertEqual(manifest, again)

    def test_nested_part_ids_do_not_collide_across_modules(self):
        from prime_component_contract import make_component_manifest
        a = make_component_manifest("reactor_module", ["fastener_01"])
        b = make_component_manifest("computation_core", ["fastener_01"])
        self.assertNotEqual(a["components"][0]["component_id"],
                            b["components"][0]["component_id"])
        self.assertNotEqual(a["components"][0]["socket"], b["components"][0]["socket"])


if __name__ == "__main__":
    unittest.main()
