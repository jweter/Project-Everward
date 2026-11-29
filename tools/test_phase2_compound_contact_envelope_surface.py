from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
SIM = ROOT / "src/simulation/include/everward/simulation"
TYPES = SIM / "types.hpp"
COMPOUND_CONTACT = SIM / "compound_contact.hpp"
RUNTIME = SIM / "software_policy.hpp"


class Phase2CompoundContactEnvelopeSurfaceTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.types = TYPES.read_text(encoding="utf-8")
        cls.compound_contact = COMPOUND_CONTACT.read_text(encoding="utf-8")
        cls.runtime = RUNTIME.read_text(encoding="utf-8")

    def test_prime_contact_shape_has_twelve_engine_independent_samples(self) -> None:
        self.assertIn("struct ProbeCollisionSphereSample", self.types)
        self.assertIn("struct ProbeCompoundCollisionEnvelope", self.types)
        self.assertIn("static constexpr std::size_t SampleCount = 12", self.types)
        # Both independently moving solar collectors AND both fixed thermal
        # radiator hubs must participate in the authoritative compound hull.
        self.assertIn("kArraySampleA = 3", self.types)
        self.assertIn("kArraySampleB = 4", self.types)
        self.assertIn("kThermalRadiatorPortSample = 10", self.types)
        self.assertIn("kThermalRadiatorStarboardSample = 11", self.types)
        self.assertIn("ProbeCompoundCollisionEnvelope compound_collision_envelope", self.types)

    def test_shape_covers_canonical_hull_and_the_array_rest_pose(self) -> None:
        for token in (
            "{{6.55, 0.0, 0.0}, 1.35}",
            "{{0.0, 0.0, 0.0}, 1.60}",
            "{{-6.40, 0.0, 0.0}, 1.50}",
            "{{kArrayStationM, 0.0, kArrayOffsetM}, 1.00}",
            "{{kArrayStationM, 0.0, -kArrayOffsetM}, 1.00}",
            "{{2.20, 0.0, 0.0}, 0.90}",
            "{{3.30, 0.0, 0.0}, 0.90}",
            "{{4.40, 0.0, 0.0}, 0.90}",
            "{{-2.20, 0.0, 0.0}, 1.35}",
            "{{-4.40, 0.0, 0.0}, 1.35}",
            "{{-3.30, -1.20, 0.0}, 1.00}",  # fixed port thermal radiator
            "{{-3.30, 1.20, 0.0}, 1.00}",   # fixed starboard thermal radiator
        ):
            self.assertIn(token, self.types)


    def test_array_samples_follow_the_live_gimbal(self) -> None:
        # The arrays turn to follow the star, so the two samples that represent them are rewritten from
        # the live angle instead of being fixed. A constant pair can only ever be right at one angle.
        self.assertIn("void set_array_gimbal(double gimbal_rad) noexcept", self.types)
        self.assertIn("kArrayStationM = -0.94", self.types)
        self.assertIn("kArrayOffsetM = 2.35", self.types)
        self.assertIn("samples[kArraySampleA].local_center_m", self.types)
        self.assertIn("samples[kArraySampleB].local_center_m", self.types)
        # The thermal fans do NOT track the sun; only solar samples may have
        # their local centres updated by the motor state.
        self.assertNotIn("samples[kThermalRadiatorPortSample].local_center_m =", self.types)
        self.assertNotIn("samples[kThermalRadiatorStarboardSample].local_center_m =", self.types)
    def test_legacy_eight_meter_sphere_is_now_diagnostic_only(self) -> None:
        # The compound-envelope solver has landed (see the wiring test below),
        # so the single 8 m radius is no longer the swept-collision input; it
        # is retained purely as a coarse diagnostic/telemetry figure.
        self.assertIn("Legacy single-sphere radius", self.types)
        self.assertIn("collision_envelope_radius_m{8.0}", self.types)
        self.assertIn("solver no longer", self.types)
        self.assertIn("consumes this value", self.types)

    def test_compound_envelope_solver_is_wired_into_probe_runtime(self) -> None:
        # This is the actual migration off the single bounding sphere: the
        # authoritative swept-contact solver in ProbeRuntime must consume the
        # twelve-sample compound envelope (rotated by attitude) rather than the
        # legacy collision_envelope_radius_m scalar.
        self.assertIn("sweep_compound_probe_against_body", self.runtime)
        self.assertIn("resolve_compound_contact", self.runtime)
        self.assertIn("core_.snapshot().compound_collision_envelope", self.runtime)
        self.assertIn("state.attitude_degrees", self.runtime)
        self.assertNotIn("core_.snapshot().collision_envelope_radius_m", self.runtime)


if __name__ == "__main__":
    unittest.main()
