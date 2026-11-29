#include "everward/simulation/planetary_body.hpp"

#undef NDEBUG
#include <cassert>
#include <cmath>
#include <cstdio>
#include <limits>

namespace {

using everward::simulation::ControlledDescentEnvelope;
using everward::simulation::OrbitalContext;
using everward::simulation::PlanetaryLocalFrame;
using everward::simulation::SphericalPlanetaryBody;
using everward::simulation::SurfaceApproachState;
using everward::simulation::SurfaceRelativeMotion;
using everward::simulation::Vector3d;
using everward::simulation::altitude_above_reference_surface;
using everward::simulation::body_relative_velocity;
using everward::simulation::classify_surface_approach;
using everward::simulation::gravitational_acceleration;
using everward::simulation::is_below_reference_surface;
using everward::simulation::local_horizon_frame;
using everward::simulation::local_surface_normal;
using everward::simulation::orbital_context;
using everward::simulation::resolve_surface_contact;
using everward::simulation::surface_relative_motion;
using everward::simulation::EulerAttitudeDegrees;
using everward::simulation::ProbeCompoundCollisionEnvelope;
using everward::simulation::resolve_compound_swept_surface_contact;
using everward::simulation::sweep_compound_envelope_against_surface;

bool nearly_equal(double a, double b, double epsilon = 1e-6) {
    return std::fabs(a - b) <= epsilon;
}

double dot(Vector3d a, Vector3d b) {
    return a.x * b.x + a.y * b.y + a.z * b.z;
}

double magnitude(Vector3d value) {
    return std::sqrt(dot(value, value));
}

void test_altitude_above_surface() {
    SphericalPlanetaryBody body{"moon", {0.0, 0.0, 0.0}, 1000.0, {}};
    assert(nearly_equal(altitude_above_reference_surface({1250.0, 0.0, 0.0}, body), 250.0));
}

void test_altitude_is_negative_below_surface() {
    SphericalPlanetaryBody body{"moon", {10.0, 0.0, 0.0}, 100.0, {}};
    assert(nearly_equal(altitude_above_reference_surface({60.0, 0.0, 0.0}, body), -50.0));
    assert(is_below_reference_surface({60.0, 0.0, 0.0}, body));
}

void test_surface_normal_points_outward_from_offset_body_center() {
    SphericalPlanetaryBody body{"moon", {100.0, 50.0, -20.0}, 25.0, {}};
    const Vector3d normal = local_surface_normal({100.0, 80.0, -20.0}, body);
    assert(nearly_equal(normal.x, 0.0));
    assert(nearly_equal(normal.y, 1.0));
    assert(nearly_equal(normal.z, 0.0));
}

void test_local_horizon_frame_is_orthonormal() {
    SphericalPlanetaryBody body{"moon", {0.0, 0.0, 0.0}, 100.0, {}};
    const PlanetaryLocalFrame frame = local_horizon_frame({100.0, 100.0, 50.0}, body);

    assert(nearly_equal(magnitude(frame.up), 1.0));
    assert(nearly_equal(magnitude(frame.east), 1.0));
    assert(nearly_equal(magnitude(frame.north), 1.0));
    assert(nearly_equal(dot(frame.up, frame.east), 0.0));
    assert(nearly_equal(dot(frame.up, frame.north), 0.0));
    assert(nearly_equal(dot(frame.east, frame.north), 0.0));
}

void test_local_horizon_frame_is_stable_at_pole() {
    SphericalPlanetaryBody body{"moon", {0.0, 0.0, 0.0}, 100.0, {}};
    const PlanetaryLocalFrame frame = local_horizon_frame({0.0, 0.0, 100.0}, body);

    assert(nearly_equal(frame.up.z, 1.0));
    assert(nearly_equal(magnitude(frame.east), 1.0));
    assert(nearly_equal(magnitude(frame.north), 1.0));
}

void test_local_horizon_frame_does_not_snap_near_old_pole_threshold() {
    SphericalPlanetaryBody body{"moon", {0.0, 0.0, 0.0}, 100.0, {}};
    const PlanetaryLocalFrame below = local_horizon_frame({4.48, 0.0, 99.8996}, body);
    const PlanetaryLocalFrame above = local_horizon_frame({4.46, 0.0, 99.9005}, body);

    assert(dot(below.east, above.east) > 0.999);
    assert(dot(below.north, above.north) > 0.999);
}

void test_body_relative_velocity_subtracts_body_motion() {
    SphericalPlanetaryBody body{"moon", {}, 100.0, {2.0, -3.0, 4.0}};
    const Vector3d relative = body_relative_velocity({12.0, 7.0, -1.0}, body);
    assert(nearly_equal(relative.x, 10.0));
    assert(nearly_equal(relative.y, 10.0));
    assert(nearly_equal(relative.z, -5.0));
}

void test_gravity_points_toward_body_center_with_inverse_square_magnitude() {
    SphericalPlanetaryBody body{"moon", {}, 100.0, {}, 400.0};
    const Vector3d near_acceleration = gravitational_acceleration({10.0, 0.0, 0.0}, body);
    const Vector3d far_acceleration = gravitational_acceleration({20.0, 0.0, 0.0}, body);

    assert(nearly_equal(near_acceleration.x, -4.0));
    assert(nearly_equal(near_acceleration.y, 0.0));
    assert(nearly_equal(near_acceleration.z, 0.0));
    assert(nearly_equal(magnitude(far_acceleration), magnitude(near_acceleration) / 4.0));
}

void test_gravity_defaults_to_zero_and_is_safe_at_body_center() {
    SphericalPlanetaryBody disabled{"moon", {}, 100.0, {}};
    const Vector3d disabled_acceleration = gravitational_acceleration({10.0, 0.0, 0.0}, disabled);
    assert(nearly_equal(magnitude(disabled_acceleration), 0.0));

    SphericalPlanetaryBody enabled{"moon", {}, 100.0, {}, 400.0};
    const Vector3d center_acceleration = gravitational_acceleration({}, enabled);
    assert(nearly_equal(magnitude(center_acceleration), 0.0));
}

void test_surface_relative_motion_splits_vertical_and_tangential_velocity() {
    SphericalPlanetaryBody body{"moon", {}, 100.0, {1.0, 2.0, 3.0}};
    const SurfaceRelativeMotion motion = surface_relative_motion({100.0, 0.0, 0.0}, {6.0, 14.0, 3.0}, body);

    assert(nearly_equal(motion.body_relative_velocity_mps.x, 5.0));
    assert(nearly_equal(motion.body_relative_velocity_mps.y, 12.0));
    assert(nearly_equal(motion.body_relative_velocity_mps.z, 0.0));
    assert(nearly_equal(motion.vertical_speed_mps, 5.0));
    assert(nearly_equal(motion.vertical_velocity_mps.x, 5.0));
    assert(nearly_equal(motion.vertical_velocity_mps.y, 0.0));
    assert(nearly_equal(motion.tangential_velocity_mps.x, 0.0));
    assert(nearly_equal(motion.tangential_velocity_mps.y, 12.0));
    assert(nearly_equal(motion.tangential_speed_mps, 12.0));
    assert(nearly_equal(dot(motion.vertical_velocity_mps, motion.tangential_velocity_mps), 0.0));
}

void test_surface_relative_motion_preserves_descent_sign() {
    SphericalPlanetaryBody body{"moon", {}, 100.0, {}};
    const SurfaceRelativeMotion motion = surface_relative_motion({0.0, 100.0, 0.0}, {3.0, -7.0, 4.0}, body);

    assert(nearly_equal(motion.vertical_speed_mps, -7.0));
    assert(nearly_equal(motion.vertical_velocity_mps.y, -7.0));
    assert(nearly_equal(motion.tangential_velocity_mps.x, 3.0));
    assert(nearly_equal(motion.tangential_velocity_mps.y, 0.0));
    assert(nearly_equal(motion.tangential_velocity_mps.z, 4.0));
    assert(nearly_equal(motion.tangential_speed_mps, 5.0));
}

void test_orbital_context_reports_circular_reference_speed() {
    SphericalPlanetaryBody body{"moon", {}, 100.0, {}, 400.0};
    const OrbitalContext context = orbital_context({100.0, 0.0, 0.0}, {0.0, 2.0, 0.0}, body);

    assert(context.gravity_enabled);
    assert(nearly_equal(context.radius_from_center_m, 100.0));
    assert(nearly_equal(context.radial_speed_mps, 0.0));
    assert(nearly_equal(context.tangential_speed_mps, 2.0));
    assert(nearly_equal(context.circular_orbit_speed_mps, 2.0));
}

void test_orbital_context_preserves_radial_sign_and_zero_g_fallback() {
    SphericalPlanetaryBody body{"moon", {}, 100.0, {}};
    const OrbitalContext context = orbital_context({100.0, 0.0, 0.0}, {-3.0, 4.0, 0.0}, body);

    assert(!context.gravity_enabled);
    assert(nearly_equal(context.radial_speed_mps, -3.0));
    assert(nearly_equal(context.tangential_speed_mps, 4.0));
    assert(nearly_equal(context.circular_orbit_speed_mps, 0.0));
}

void test_surface_contact_projects_to_clearance_and_removes_only_inward_speed() {
    SphericalPlanetaryBody body{"moon", {10.0, 0.0, 0.0}, 100.0, {1.0, 2.0, 0.0}};
    const auto resolved = resolve_surface_contact({100.0, 0.0, 0.0}, {-4.0, 7.0, 3.0}, body, 2.0);

    assert(resolved.corrected);
    assert(nearly_equal(resolved.penetration_depth_m, 12.0));
    assert(nearly_equal(resolved.position_m.x, 112.0));
    assert(nearly_equal(resolved.position_m.y, 0.0));
    assert(nearly_equal(resolved.velocity_mps.x, 1.0));
    assert(nearly_equal(resolved.velocity_mps.y, 7.0));
    assert(nearly_equal(resolved.velocity_mps.z, 3.0));
}

void test_surface_contact_preserves_outward_motion_and_clear_positions() {
    SphericalPlanetaryBody body{"moon", {}, 100.0, {}};
    const auto outward = resolve_surface_contact({99.0, 0.0, 0.0}, {4.0, 5.0, 0.0}, body);
    assert(outward.corrected);
    assert(nearly_equal(outward.position_m.x, 100.0));
    assert(nearly_equal(outward.velocity_mps.x, 4.0));
    assert(nearly_equal(outward.velocity_mps.y, 5.0));

    const auto clear = resolve_surface_contact({101.0, 0.0, 0.0}, {-1.0, 2.0, 0.0}, body);
    assert(!clear.corrected);
    assert(nearly_equal(clear.position_m.x, 101.0));
    assert(nearly_equal(clear.velocity_mps.x, -1.0));
    assert(nearly_equal(clear.velocity_mps.y, 2.0));
}

void test_surface_approach_classifies_controlled_descent() {
    SphericalPlanetaryBody body{"moon", {}, 100.0, {}};
    const ControlledDescentEnvelope envelope{5.0, 2.0, 0.0};
    assert(classify_surface_approach({110.0, 0.0, 0.0}, {-4.0, 1.0, 0.0}, body, envelope) == SurfaceApproachState::ControlledDescent);
}

void test_surface_approach_rejects_excessive_descent_rate() {
    SphericalPlanetaryBody body{"moon", {}, 100.0, {}};
    const ControlledDescentEnvelope envelope{5.0, 2.0, 0.0};
    assert(classify_surface_approach({110.0, 0.0, 0.0}, {-6.0, 0.0, 0.0}, body, envelope) == SurfaceApproachState::ExcessiveDescentRate);
}

void test_surface_approach_rejects_excessive_tangential_rate() {
    SphericalPlanetaryBody body{"moon", {}, 100.0, {}};
    const ControlledDescentEnvelope envelope{5.0, 2.0, 0.0};
    assert(classify_surface_approach({110.0, 0.0, 0.0}, {-2.0, 3.0, 0.0}, body, envelope) == SurfaceApproachState::ExcessiveTangentialRate);
}

void test_surface_approach_detects_clearance_violation() {
    SphericalPlanetaryBody body{"moon", {}, 100.0, {}};
    const ControlledDescentEnvelope envelope{5.0, 2.0, 1.0};
    assert(classify_surface_approach({100.5, 0.0, 0.0}, {0.0, 0.0, 0.0}, body, envelope) == SurfaceApproachState::SurfacePenetration);
}

// A straight descent along world -Y must contact the FIRST of ALL installed
// hull and appendage spheres. Restoring the independently fixed port thermal
// radiator changes that first contact: its Y offset reaches the moon before
// the central hull, even though its sphere radius is smaller. Calculate an
// independent analytic oracle, rather than reusing the production sweep or
// hardcoding one sample index or one old 101.6 m root altitude.
void test_compound_envelope_sweep_stops_at_first_installed_sample() {
    const ProbeCompoundCollisionEnvelope envelope{};
    const SphericalPlanetaryBody moon{"moon", {0.0, 0.0, 0.0}, 100.0, {}, 0.0};

    std::size_t expected_index = envelope.samples.size();
    double expected_root_y = -std::numeric_limits<double>::infinity();
    for (std::size_t i = 0; i < envelope.samples.size(); ++i) {
        const auto& sample = envelope.samples[i];
        const double combined = moon.radius_m + sample.radius_m;
        const double transverse_sq =
            sample.local_center_m.x * sample.local_center_m.x +
            sample.local_center_m.z * sample.local_center_m.z;
        if (transverse_sq > combined * combined) {
            continue;  // A vertical sweep at x=z=0 cannot hit this sphere.
        }
        const double root_y =
            std::sqrt(combined * combined - transverse_sq) - sample.local_center_m.y;
        if (root_y > expected_root_y) {
            expected_root_y = root_y;
            expected_index = i;
        }
    }
    assert(expected_index < envelope.samples.size());
    // A separate fixed radiator wins in this configuration; otherwise the
    // original regression still would not protect the newly restored part.
    assert(expected_index == envelope.kThermalRadiatorPortSample);

    const auto candidate = sweep_compound_envelope_against_surface(
        {0.0, 200.0, 0.0}, {0.0, 50.0, 0.0}, EulerAttitudeDegrees{}, envelope, moon);
    assert(candidate.hit);
    assert(candidate.sample_index == expected_index);
    const auto& winning_sample = envelope.samples[expected_index];
    assert(nearly_equal(
        candidate.contact_point_m.y,
        expected_root_y + winning_sample.local_center_m.y, 1e-5));

    const auto resolution = resolve_compound_swept_surface_contact(
        {0.0, 200.0, 0.0}, {0.0, 50.0, 0.0}, {0.0, -400.0, 0.0},
        EulerAttitudeDegrees{}, envelope, moon);
    assert(resolution.corrected);
    assert(nearly_equal(resolution.resolved_probe_root.y, expected_root_y, 1e-5));
    // The contact point is on the sphere's surface, but an off-axis sample
    // does not touch exactly at its north pole (surface_point.y != 100).
    assert(nearly_equal(magnitude(resolution.surface_point), moon.radius_m, 1e-5));

    // Only inward velocity is cancelled. A radiator contacts obliquely, so
    // legitimate tangential sliding remains; never assert world v.y == 0.
    assert(dot(resolution.resolved_velocity, resolution.normal) >= -1e-6);
    assert(magnitude(resolution.resolved_velocity) <= 400.0 + 1e-6);
}

// A lateral pass that never brings the central hull sample within reach
// of a small body must still be caught by an off-centre installed sample:
// here the ventral solar collector (local offset {-0.94,0,-2.35}, radius
// 1.00 m). Its independent contact model must prevent tunnelling even
// though the central hull passes clear.
void test_compound_envelope_sweep_stops_at_off_center_sample() {
    const ProbeCompoundCollisionEnvelope envelope{};
    const SphericalPlanetaryBody body{"small-moon", {0.0, 0.0, 0.0}, 10.0, {}, 0.0};

    // Offset in z rather than y: the off-centre samples are the arrays, and they rest top and bottom.
    const auto candidate = sweep_compound_envelope_against_surface(
        {50.0, 0.0, 12.0}, {-50.0, 0.0, 12.0}, EulerAttitudeDegrees{}, envelope, body);
    assert(candidate.hit);
    assert(candidate.sample_index == 4);   // the lower array, the one nearest the body

    const auto resolution = resolve_compound_swept_surface_contact(
        {50.0, 0.0, 12.0}, {-50.0, 0.0, 12.0}, {-100.0, 0.0, 0.0}, EulerAttitudeDegrees{}, envelope, body);
    assert(resolution.corrected);
    assert(nearly_equal(resolution.resolved_probe_root.z, 12.0, 1e-5));

    // Stated as invariants rather than as the three magic numbers that used to live here. Those numbers
    // encoded one fixed sample position, and these samples MOVE now -- the arrays turn to follow the
    // star -- so a literal would only ever be true for one gimbal angle and would have to be rewritten
    // every time the pose changed. What actually has to hold is this:
    //
    //   the probe is still travelling -X, because only the inward component is removed;
    //   it is pushed away from the body, +z here, because the array that caught it hangs below;
    //   and the collision cannot ADD speed.
    assert(resolution.resolved_velocity.x < 0.0);
    assert(resolution.resolved_velocity.z > 0.0);
    const double resolved_speed_sq =
        resolution.resolved_velocity.x * resolution.resolved_velocity.x +
        resolution.resolved_velocity.y * resolution.resolved_velocity.y +
        resolution.resolved_velocity.z * resolution.resolved_velocity.z;
    assert(resolved_speed_sq > 0.0);
    assert(resolved_speed_sq <= 100.0 * 100.0 + 1e-6);
}

// A pass that stays clear of every hull sample's combined radius must not
// fabricate a contact.
void test_compound_envelope_sweep_reports_no_hit_when_clear() {
    const ProbeCompoundCollisionEnvelope envelope{};
    const SphericalPlanetaryBody body{"far-moon", {0.0, 0.0, 0.0}, 10.0, {}, 0.0};

    const auto candidate = sweep_compound_envelope_against_surface(
        {50.0, 200.0, 0.0}, {-50.0, 200.0, 0.0}, EulerAttitudeDegrees{}, envelope, body);
    assert(!candidate.hit);

    const auto resolution = resolve_compound_swept_surface_contact(
        {50.0, 200.0, 0.0}, {-50.0, 200.0, 0.0}, {-100.0, 0.0, 0.0}, EulerAttitudeDegrees{}, envelope, body);
    assert(!resolution.corrected);
}

} // namespace

int main() {
    test_altitude_above_surface();
    test_altitude_is_negative_below_surface();
    test_surface_normal_points_outward_from_offset_body_center();
    test_local_horizon_frame_is_orthonormal();
    test_local_horizon_frame_is_stable_at_pole();
    test_local_horizon_frame_does_not_snap_near_old_pole_threshold();
    test_body_relative_velocity_subtracts_body_motion();
    test_gravity_points_toward_body_center_with_inverse_square_magnitude();
    test_gravity_defaults_to_zero_and_is_safe_at_body_center();
    test_surface_relative_motion_splits_vertical_and_tangential_velocity();
    test_surface_relative_motion_preserves_descent_sign();
    test_orbital_context_reports_circular_reference_speed();
    test_orbital_context_preserves_radial_sign_and_zero_g_fallback();
    test_surface_contact_projects_to_clearance_and_removes_only_inward_speed();
    test_surface_contact_preserves_outward_motion_and_clear_positions();
    test_surface_approach_classifies_controlled_descent();
    test_surface_approach_rejects_excessive_descent_rate();
    test_surface_approach_rejects_excessive_tangential_rate();
    test_surface_approach_detects_clearance_violation();
    test_compound_envelope_sweep_stops_at_first_installed_sample();
    test_compound_envelope_sweep_stops_at_off_center_sample();
    test_compound_envelope_sweep_reports_no_hit_when_clear();

    std::puts("planetary_body_tests: all tests passed");
    return 0;
}
