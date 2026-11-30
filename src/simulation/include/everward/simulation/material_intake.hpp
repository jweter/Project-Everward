#pragma once

#include "everward/simulation/manipulator_collection.hpp"
#include "everward/simulation/manipulator_move.hpp"

#include <algorithm>
#include <cmath>
#include <optional>
#include <utility>

namespace everward::simulation {

// Transaction coordinator for intake delivery. The collection primitive
// retains its original responsibility: release a grasp and return a receipt.

// The receiving socket is authored by the probe's installed hardware, in
// simulation-local metres. It is not a player-supplied docking coordinate.
// capture_radius_m bounds the complete sample sphere, not just its centre.
struct MaterialIntakeSocket {
    Vector3d local_center_m{};
    double capture_radius_m{};
    bool operational{false};
};

// Native transfer boundary: the arm must actually carry the registered
// sample to the installed intake. No gravity assumption, no teleport credit,
// and no duplicate cargo account. The legacy collection helper remains
// available for the historical adapter until it adopts this explicit gate.
[[nodiscard]] inline std::optional<SampleCollectionResult> deliver_grasped_sample_to_intake(
    ManipulatorRig& rig, DamageAwareProbeRuntime& runtime,
    ManipulatorArmId id, const MaterialIntakeSocket& intake) {
    const auto finite = [](Vector3d v) {
        return std::isfinite(v.x) && std::isfinite(v.y) && std::isfinite(v.z);
    };
    if (!intake.operational || !finite(intake.local_center_m) ||
        !std::isfinite(intake.capture_radius_m) || intake.capture_radius_m <= 0.0)
        return std::nullopt;

    const auto& arm = rig.arm(id);
    const auto& held = arm.grasped_target_body_id;
    if (held.empty() || !arm.is_deployed || arm.is_deploying || arm.is_stowing)
        return std::nullopt;
    const auto other = id == ManipulatorArmId::Port ? ManipulatorArmId::Starboard : ManipulatorArmId::Port;
    if (rig.arm(other).grasped_target_body_id == held) return std::nullopt;

    const auto& bodies = runtime.static_bodies();
    const auto found = std::find_if(bodies.begin(), bodies.end(), [&](const StaticSphereBody& b) {
        return b.body_id == held;
    });
    if (found == bodies.end() || found->material_id.empty() ||
        !std::isfinite(found->sample_mass_kg) || found->sample_mass_kg <= 0.0 ||
        !std::isfinite(found->radius_m) || found->radius_m <= 0.0 ||
        found->radius_m > intake.capture_radius_m || !finite(found->center_m))
        return std::nullopt;

    const auto& state = runtime.snapshot();
    if (!std::isfinite(state.storage_used_kg) || !std::isfinite(state.storage_capacity_kg) ||
        found->sample_mass_kg > state.storage_capacity_kg - state.storage_used_kg)
        return std::nullopt;
    const auto wrist = grasped_target_position(runtime, id, arm);
    const auto socket = contact_add(state.position_m,
        rotate_local_contact_offset(intake.local_center_m, state.attitude_degrees));
    const double room = intake.capture_radius_m - found->radius_m;
    const auto fits = [&](Vector3d p) {
        const auto delta = contact_subtract(p, socket);
        const double distance = std::hypot(delta.x, delta.y, delta.z);
        return std::isfinite(distance) && distance <= room;
    };
    if (!wrist || !fits(wrist->world_position_m) || !fits(found->center_m))
        return std::nullopt;

    // Prepare all mutations against copies, so refusal leaves the actual
    // grasp, body registry, storage and event stream untouched.
    try {
        auto staged_runtime = runtime;
        auto staged_rig = rig;
        const auto result = attempt_collect_grasped_target(staged_rig, staged_runtime, id);
        if (!result || !staged_runtime.remove_static_sphere_body(result->body_id))
            return std::nullopt;
        staged_runtime.add_stored_material_kg(result->mass_kg, result->material_id);
        runtime = std::move(staged_runtime);
        rig = std::move(staged_rig);
        return result;
    } catch (const std::exception&) {
        return std::nullopt;
    }
}

} // namespace everward::simulation
