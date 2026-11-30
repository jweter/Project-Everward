#pragma once

#include "everward/simulation/impact_damage.hpp"
#include "everward/simulation/manipulator.hpp"
#include "everward/simulation/manipulator_move.hpp"
#include "everward/simulation/types.hpp"

#include <algorithm>
#include <cmath>
#include <utility>
#include <optional>
#include <string>
#include <vector>

namespace everward::simulation {

// Slice 12 (PHASE2_VERTICAL_SLICE_PLAN.md) "resource/sample loop" initial
// scope: "manipulator/tool acquisition" of a sampled object, as opposed to
// mining.hpp's repeated-cycle tool-beam extraction from a deposit. A sample
// is a bounded object collected once, in full, the moment it is grasped --
// there is no partial extraction, survey gate, or extraction-per-cycle
// concept here, unlike mining.
//
// This module intentionally only computes the eligibility check and the
// mutation of ManipulatorRig's own grasp state (rig.release_grasp), the same
// division of responsibility manipulator_release.hpp already established:
// removing the collected body from the registered-body list and crediting
// authoritative storage are a different owner's mutations
// (DamageAwareProbeRuntime::remove_static_sphere_body /
// add_stored_material_kg), composed by the caller from this function's
// result -- exactly how the Unreal adapter already composes
// grasped_target_position() (a different owner's read) with
// update_static_sphere_body_position() (the runtime's own mutation) for the
// "move" sub-slice. No second forward-kinematics, placement, or storage-
// crediting path is invented here.

struct SampleCollectionResult {
    std::string body_id;
    std::string material_id;
    double mass_kg{0.0};
};

// Fails closed (nullopt, no mutation) whenever the queried arm holds
// nothing, the held body is no longer registered (a deregistered grasp,
// mirroring attempt_release_grasped_target's own deregistered-grasp
// fail-closed case), or the held body has no positive sample_mass_kg -- a
// plain reference/navigation body or an ordinary mining deposit target is
// not manipulator-collectible. Only once genuinely eligible does this
// release the grasp (the collected object leaves the arm the same instant
// it leaves the world) and report what to credit.
[[nodiscard]] inline std::optional<SampleCollectionResult> attempt_collect_grasped_target(
    ManipulatorRig& rig,
    ManipulatorArmId id,
    const std::vector<StaticSphereBody>& bodies) {
    const std::string held_id = rig.arm(id).grasped_target_body_id;
    if (held_id.empty()) return std::nullopt;

    const auto found = std::find_if(bodies.begin(), bodies.end(), [&held_id](const StaticSphereBody& body) {
        return body.body_id == held_id;
    });
    if (found == bodies.end()) return std::nullopt;
    if (!(found->sample_mass_kg > 0.0)) return std::nullopt;

    const SampleCollectionResult result{found->body_id, found->material_id, found->sample_mass_kg};
    rig.release_grasp(id);
    return result;
}

// Runtime convenience overload mirroring attempt_release_grasped_target's
// DamageAwareProbeRuntime overload: reads the current registered-body list
// rather than requiring the caller to unpack it first. Still does not itself
// remove the body or credit storage -- see this module's header comment for
// why that composition stays at the caller (the runtime, not this
// engine-independent module, owns both of those mutation boundaries).
[[nodiscard]] inline std::optional<SampleCollectionResult> attempt_collect_grasped_target(
    ManipulatorRig& rig,
    const DamageAwareProbeRuntime& runtime,
    ManipulatorArmId id) {
    return attempt_collect_grasped_target(rig, id, runtime.static_bodies());
}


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
