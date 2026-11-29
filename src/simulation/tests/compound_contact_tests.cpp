#include "everward/simulation/compound_contact.hpp"
#include "everward/simulation/core.hpp"

#undef NDEBUG
#include <cassert>
#include <array>
#include <cmath>
#include <iostream>

using everward::simulation::EulerAttitudeDegrees;
using everward::simulation::SimulationCore;
using everward::simulation::ProbeCollisionSphereSample;
using everward::simulation::CompoundContactCandidate;
using everward::simulation::sweep_compound_probe_sample_against_body;
using everward::simulation::ProbeCompoundCollisionEnvelope;
using everward::simulation::StaticSphereBody;
using everward::simulation::Vector3d;
using everward::simulation::resolve_compound_contact;
using everward::simulation::rotate_local_contact_offset;
using everward::simulation::sweep_compound_probe_against_body;

static bool nearly_equal(double a, double b, double eps = 1e-6) {
    return std::fabs(a - b) <= eps;
}

int main() {
    const ProbeCompoundCollisionEnvelope envelope{};

    // Issue #441: the contact envelope MUST use the same local->world
    // attitude rotation as actual local-space thrust. Checking only yaw
    // misses the opposite roll/pitch sign bug on asymmetric hardware.
    {
        const Vector3d off_axis{0.45, 2.10, -0.75};
        const std::array<EulerAttitudeDegrees, 6> attitudes{{
            {0.0, 0.0, 0.0},
            {0.0, 0.0, 90.0},
            {0.0, 90.0, 0.0},
            {47.0, 23.0, -31.0},
            {-75.0, -35.0, 66.0},
            {130.0, 15.0, -110.0},
        }};
        for (const auto& attitude : attitudes) {
            SimulationCore core;
            core.adjust_attitude_degrees(attitude);
            core.adjust_local_velocity_mps(off_axis);
            const Vector3d world_thrust = core.snapshot().velocity_mps;
            const Vector3d world_contact = rotate_local_contact_offset(off_axis, attitude);
            assert(nearly_equal(world_thrust.x, world_contact.x, 1e-9));
            assert(nearly_equal(world_thrust.y, world_contact.y, 1e-9));
            assert(nearly_equal(world_thrust.z, world_contact.z, 1e-9));
        }

        // +90 roll sends local right DOWN in the established thrust/display
        // frame; +90 pitch raises the nose. Do not silently flip the
        // authoritative thruster convention to repair contact visuals.
        const Vector3d rolled = rotate_local_contact_offset(
            {0.0, 1.0, 0.0}, {0.0, 0.0, 90.0});
        assert(nearly_equal(rolled.x, 0.0));
        assert(nearly_equal(rolled.y, 0.0));
        assert(nearly_equal(rolled.z, -1.0));
        const Vector3d pitched = rotate_local_contact_offset(
            {1.0, 0.0, 0.0}, {0.0, 90.0, 0.0});
        assert(nearly_equal(pitched.x, 0.0));
        assert(nearly_equal(pitched.z, 1.0));

        // A right-hand antenna/arm offset must collide DOWNWARD when the
        // probe rolls +90. Prior contact rotation put the sample ABOVE
        // the hull and missed this physical obstacle entirely.
        const ProbeCollisionSphereSample arm_segment{{0.0, 3.0, 0.0}, 0.5};
        const StaticSphereBody target{"rolled-arm-contact", {0.0, 0.0, -3.0}, 0.75};
        CompoundContactCandidate hit{};
        const bool struck = sweep_compound_probe_sample_against_body(
            {-5.0, 0.0, 0.0}, {5.0, 0.0, 0.0}, {0.0, 0.0, 90.0},
            arm_segment, 4, target, hit);
        assert(struck);
        assert(hit.hit && hit.sample_index == 4);
        assert(nearly_equal(hit.sample_center_at_contact.z, -3.0, 1e-9));
    }

    // Nose-first travel should hit with the forward hull sample rather than an
    // oversized center sphere. A body centered at x=20 with radius 2 should be
    // touched when the probe root is near x=10.10: forward offset 6.55 + radii 3.35.
    {
        const StaticSphereBody body{"nose-target", {20.0, 0.0, 0.0}, 2.0};
        const auto hit = sweep_compound_probe_against_body(
            {0.0, 0.0, 0.0},
            {30.0, 0.0, 0.0},
            {},
            envelope,
            body);
        assert(hit.hit);
        assert(hit.sample_index == 0);
        assert(nearly_equal(hit.probe_root_at_contact.x, 10.10, 1e-5));
        assert(hit.normal.x < -0.999);

        const auto resolution = resolve_compound_contact(
            hit,
            {},
            envelope.samples[hit.sample_index],
            body,
            {30.0, 4.0, 0.0});
        assert(nearly_equal(resolution.resolved_probe_root.x, 10.099999, 2e-5));
        assert(nearly_equal(resolution.surface_point.x, 18.0, 1e-5));
        assert(resolution.normal_speed_mps > 29.9);
        assert(std::fabs(resolution.resolved_velocity.x) < 1e-6);
        assert(nearly_equal(resolution.resolved_velocity.y, 4.0));
    }

    // The radiator fans moved inboard when the envelope was set to the canonical sheet: 1.20 m off the
    // centreline instead of 3.00 m, because the sheet's 4.40 m radiator width is far narrower than the 7.80 m
    // deployed width the old samples were approximating (that width is the ARMS, which have their own contact
    // model). So a body straight off the beam now meets the central hull, not a radiator.
    {
        const StaticSphereBody body{"beam-target", {0.0, -10.0, 0.0}, 1.0};
        const auto hit = sweep_compound_probe_against_body(
            {0.0, 0.0, 0.0},
            {0.0, -12.0, 0.0},
            {},
            envelope,
            body);
        assert(hit.hit);
        assert(hit.sample_index == 1);   // central hull, radius 1.60
        assert(nearly_equal(hit.probe_root_at_contact.y, -7.40, 1e-5));
    }

    // A body level with a deployable array still contacts that array, which is the behaviour the old
    // single 8 m sphere could not represent honestly. The arrays rest TOP AND BOTTOM on the central truss
    // (sheet DSRP-01 item 6), so the body that reaches one is offset in z; it was offset laterally while
    // the envelope had them port and starboard. Turn the gimbal and this body would miss, which is the
    // whole reason the samples move.
    {
        const StaticSphereBody body{"dorsal-array-target", {-0.94, -10.0, 2.35}, 1.0};
        const auto hit = sweep_compound_probe_against_body(
            {0.0, 0.0, 0.0},
            {0.0, -12.0, 0.0},
            {},
            envelope,
            body);
        assert(hit.hit);
        assert(hit.sample_index == 3);   // dorsal array
        assert(nearly_equal(hit.probe_root_at_contact.y, -8.00, 1e-5));

        const auto resolution = resolve_compound_contact(
            hit,
            {},
            envelope.samples[hit.sample_index],
            body,
            {3.0, -12.0, 0.0});
        // Approached square-on, the contact normal is purely +Y, so the inbound +X speed survives untouched
        // and only the closing component is removed. A body NOT aligned with the fan would tilt the normal and
        // bleed some of that +X away, which is what the old off-axis wing sample used to demonstrate.
        assert(nearly_equal(resolution.resolved_velocity.x, 3.0, 1e-9));
        assert(std::fabs(resolution.resolved_velocity.y) < 1e-9);
    }

    // Attitude must rotate local-space collision samples with the probe. A 90
    // degree yaw moves the forward sample from +X to +Y.
    {
        // Taken from the envelope rather than written out again, so this stays true when the sheet's
        // dimensions change rather than silently testing a number the probe no longer has.
        const Vector3d nose = envelope.samples[0].local_center_m;
        const Vector3d rotated = rotate_local_contact_offset(
            nose,
            EulerAttitudeDegrees{90.0, 0.0, 0.0});
        assert(std::fabs(rotated.x) < 1e-6);
        assert(nearly_equal(rotated.y, nose.x));
        assert(std::fabs(rotated.z) < 1e-6);

        const StaticSphereBody body{"turned-nose", {0.0, 20.0, 0.0}, 2.0};
        const auto hit = sweep_compound_probe_against_body(
            {0.0, 0.0, 0.0},
            {0.0, 30.0, 0.0},
            EulerAttitudeDegrees{90.0, 0.0, 0.0},
            envelope,
            body);
        assert(hit.hit);
        assert(hit.sample_index == 0);
        assert(nearly_equal(hit.probe_root_at_contact.y, 10.10, 1e-5));
    }

    // Small debris must not tunnel through the axial module stack.
    for (const double x : {5.0, 3.3, 1.8, -1.8, -3.3, -5.0}) {
        const StaticSphereBody body{"module-target", {x, 0.0, 0.0}, 0.1};
        const auto hit = sweep_compound_probe_against_body(
            {0.0, -5.0, 0.0}, {0.0, 5.0, 0.0}, {}, envelope, body);
        assert(hit.hit);
    }

    // The agreed cross-agent observable (mailbox seq 1047/1049, 2026-11-29). The renderer measured the
    // same rotation independently on the imported GLB; this asserts the simulation half, so that an
    // adapter which inverts the sense fails on BOTH sides at once rather than looking right on each.
    {
        ProbeCompoundCollisionEnvelope envelope{};
        constexpr double pi = 3.14159265358979323846;

        // At rest: dorsal above, ventral below.
        const auto& rest_a = envelope.samples[envelope.kArraySampleA].local_center_m;
        const auto& rest_b = envelope.samples[envelope.kArraySampleB].local_center_m;
        assert(nearly_equal(rest_a.z, envelope.kArrayOffsetM, 1e-9));
        assert(nearly_equal(rest_b.z, -envelope.kArrayOffsetM, 1e-9));
        assert(nearly_equal(rest_a.y, 0.0, 1e-9));

        // At +pi/2 the dorsal array is to PORT, which is -y here. Port, not starboard: the sign is the
        // whole contract, and getting it backwards is invisible until something collides on the wrong
        // side of the probe.
        envelope.set_array_gimbals(pi / 2.0, pi / 2.0);
        const auto& turned_a = envelope.samples[envelope.kArraySampleA].local_center_m;
        const auto& turned_b = envelope.samples[envelope.kArraySampleB].local_center_m;
        assert(nearly_equal(turned_a.y, -envelope.kArrayOffsetM, 1e-9));   // dorsal -> port
        assert(nearly_equal(turned_a.z, 0.0, 1e-9));
        assert(nearly_equal(turned_b.y, envelope.kArrayOffsetM, 1e-9));    // ventral -> starboard
        assert(nearly_equal(turned_b.z, 0.0, 1e-9));

        // Independent motors: moving one array must not move the other.
        ProbeCompoundCollisionEnvelope split{};
        split.set_array_gimbals(pi / 2.0, 0.0);
        assert(nearly_equal(split.samples[split.kArraySampleA].local_center_m.y,
                            -split.kArrayOffsetM, 1e-9));
        assert(nearly_equal(split.samples[split.kArraySampleB].local_center_m.z,
                            -split.kArrayOffsetM, 1e-9));   // ventral still at rest, below

        // Turning an array never resizes it, and the station never moves along the body.
        for (int i = 0; i < 16; ++i) {
            ProbeCompoundCollisionEnvelope e{};
            e.set_array_gimbals(static_cast<double>(i) * pi / 8.0, static_cast<double>(i) * pi / 8.0);
            for (const std::size_t idx : {e.kArraySampleA, e.kArraySampleB}) {
                const auto& c = e.samples[idx].local_center_m;
                assert(nearly_equal(std::sqrt(c.y * c.y + c.z * c.z), e.kArrayOffsetM, 1e-9));
                assert(nearly_equal(c.x, e.kArrayStationM, 1e-9));
                assert(nearly_equal(e.samples[idx].radius_m, 1.00, 1e-9));
            }
        }
    }

    // Thermal radiator collision protection must coexist with the moving
    // dorsal/ventral SOLAR samples. Each hull-bonded radiator keeps its own
    // fixed sphere at the existing Godot renderer's port/starboard hub.
    // Previously the solar upgrade repurposed the two thermal sample slots
    // and silently left both visible thermal fans without collision.
    {
        ProbeCompoundCollisionEnvelope envelope{};
        assert(envelope.samples.size() == 12);
        const auto port_idx = envelope.kThermalRadiatorPortSample;
        const auto star_idx = envelope.kThermalRadiatorStarboardSample;
        const auto port_at_rest = envelope.samples[port_idx].local_center_m;
        const auto star_at_rest = envelope.samples[star_idx].local_center_m;
        assert(nearly_equal(port_at_rest.x, -3.30, 1e-9));
        assert(nearly_equal(port_at_rest.y, -1.20, 1e-9));
        assert(nearly_equal(star_at_rest.x, -3.30, 1e-9));
        assert(nearly_equal(star_at_rest.y, 1.20, 1e-9));

        constexpr double pi = 3.14159265358979323846;
        for (int i = 0; i < 16; ++i) {
            envelope.set_array_gimbals(static_cast<double>(i) * pi / 8.0,
                                        -static_cast<double>(i) * pi / 8.0);
            const auto p = envelope.samples[port_idx].local_center_m;
            const auto s = envelope.samples[star_idx].local_center_m;
            assert(nearly_equal(p.x, port_at_rest.x, 1e-9));
            assert(nearly_equal(p.y, port_at_rest.y, 1e-9));
            assert(nearly_equal(p.z, port_at_rest.z, 1e-9));
            assert(nearly_equal(s.x, star_at_rest.x, 1e-9));
            assert(nearly_equal(s.y, star_at_rest.y, 1e-9));
            assert(nearly_equal(s.z, star_at_rest.z, 1e-9));
        }

        // Off-centre debris hits the actual port and starboard radiator
        // hubs; neither should rely on the solar tracker being at rest.
        const StaticSphereBody port_body{"thermal-port-target", {-3.30, -3.00, 0.0}, 0.10};
        const auto hit_port = sweep_compound_probe_against_body(
            {0.0, 5.0, 0.0}, {0.0, -5.0, 0.0}, {}, envelope, port_body);
        assert(hit_port.hit);
        assert(hit_port.sample_index == port_idx);

        const StaticSphereBody star_body{"thermal-star-target", {-3.30, 3.00, 0.0}, 0.10};
        const auto hit_star = sweep_compound_probe_against_body(
            {0.0, -5.0, 0.0}, {0.0, 5.0, 0.0}, {}, envelope, star_body);
        assert(hit_star.hit);
        assert(hit_star.sample_index == star_idx);
    }

    std::cout << "Compound contact geometry tests passed\n";
    return 0;
}
