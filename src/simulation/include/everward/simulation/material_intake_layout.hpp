#pragma once

#include "everward/simulation/material_intake.hpp"
#include "everward/simulation/manipulator_path_planner.hpp"

namespace everward::simulation {

// Provisional mirrored receiving sockets for the two currently simulated arms.
// Coordinates are fixed hardware geometry, not computed from the live wrist.
// The four-arm visual design remains separate from the current two-arm oracle.
inline constexpr double kIntakeCaptureRadiusM = 0.16;
inline constexpr ManipulatorArmAngles kIntakeDeliveryPose{40.0, 140.0, 0.0};

[[nodiscard]] inline MaterialIntakeSocket preview_intake_socket(
    ManipulatorArmId arm, bool installed_and_operational) noexcept {
    const double side = arm == ManipulatorArmId::Port ? -1.0 : 1.0;
    return {{1.8198, side * 1.4422, -1.8230}, kIntakeCaptureRadiusM,
            installed_and_operational};
}

// Pure waypoint query. The caller provides the current authoritative guard,
// including the live hull/environment, rather than assuming the preview is safe.
[[nodiscard]] inline std::optional<std::vector<ManipulatorArmAngles>> plan_preview_intake_delivery(
    ManipulatorArmId arm, const ManipulatorArmState& state,
    const ManipulatorRig::SelfCollisionGuard& guard, bool operational) {
    if (!operational || !state.is_deployed || state.is_deploying ||
        state.is_stowing || state.grasped_target_body_id.empty() || !guard)
        return std::nullopt;
    return plan_collision_free_joint_path(arm, state.deployment_fraction,
        state.angles, kIntakeDeliveryPose, guard);
}

} // namespace everward::simulation

