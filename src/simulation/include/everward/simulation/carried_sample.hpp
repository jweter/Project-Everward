#pragma once

#include "everward/simulation/material_intake_layout.hpp"

namespace everward::simulation {

// The held sample is a sphere centred on the wrist in the existing native
// grasp model. Read the live registry every time, including after planning.
// Do not use the old world position of the held sample as its own obstacle.
[[nodiscard]] inline bool carried_sample_pose_clear(
    const DamageAwareProbeRuntime& runtime, const ManipulatorRig& rig,
    ManipulatorArmId id, double deployment, ManipulatorArmAngles angles) {
    if (!std::isfinite(deployment) || deployment < 0.0 || deployment > 1.0 ||
        !std::isfinite(angles.shoulder_degrees) || !std::isfinite(angles.elbow_degrees) ||
        !std::isfinite(angles.wrist_degrees)) return false;
    const auto& held = rig.arm(id).grasped_target_body_id;
    const auto other = id == ManipulatorArmId::Port ? ManipulatorArmId::Starboard : ManipulatorArmId::Port;
    const auto& bodies = runtime.static_bodies();
    const auto& snap = runtime.snapshot();
    const auto points = manipulator_arm_contact_samples(id, deployment, angles);
    const auto finite = [](Vector3d p) {
        return std::isfinite(p.x) && std::isfinite(p.y) && std::isfinite(p.z);
    };
    const auto clear = [&](Vector3d a, double ar, Vector3d b, double br) {
        if (!finite(a) || !finite(b) || !std::isfinite(ar) || !std::isfinite(br) ||
            ar <= 0.0 || br <= 0.0) return false;
        const auto d = contact_subtract(a,b);
        return std::hypot(d.x,d.y,d.z) >= ar+br;
    };
    if (manipulator_pose_intersects_hull(id, deployment, angles, snap.compound_collision_envelope))
        return false;

    const StaticSphereBody* payload = nullptr;
    if (!held.empty()) {
        if (rig.arm(other).grasped_target_body_id == held) return false;
        const auto it = std::find_if(bodies.begin(), bodies.end(),
            [&](const StaticSphereBody& b) { return b.body_id == held; });
        if (it == bodies.end() || !std::isfinite(it->sample_mass_kg) ||
            it->sample_mass_kg <= 0.0 || !std::isfinite(it->radius_m) ||
            it->radius_m <= 0.0) return false;
        payload = &*it;
        for (const auto& hull : snap.compound_collision_envelope.samples)
            if (!clear(points.wrist.center_m, payload->radius_m,
                       hull.local_center_m,hull.radius_m)) return false;
        // The elbow is not the gripper. Oversized samples must not overlap it.
        if (!clear(points.wrist.center_m,payload->radius_m,
                   points.elbow.center_m,points.elbow.radius_m)) return false;
    }

    const auto world = [&](Vector3d p) {
        return contact_add(snap.position_m,rotate_local_contact_offset(p,snap.attitude_degrees));
    };
    const auto wrist = world(points.wrist.center_m);
    const auto elbow = world(points.elbow.center_m);
    for (const auto& b : bodies) {
        if (payload && b.body_id == held) continue;
        if (!clear(wrist,points.wrist.radius_m,b.center_m,b.radius_m) ||
            !clear(elbow,points.elbow.radius_m,b.center_m,b.radius_m) ||
            (payload && !clear(wrist,payload->radius_m,b.center_m,b.radius_m))) return false;
    }
    // Check against the other deployed arm's sampled envelope. This is not
    // a continuous mesh sweep or an installed chamber wall collision model.
    const auto& o = rig.arm(other);
    if (payload && o.deployment_fraction > 0.0) {
        const auto op = manipulator_arm_contact_samples(other,o.deployment_fraction,o.angles);
        if (!clear(points.wrist.center_m,payload->radius_m,op.wrist.center_m,op.wrist.radius_m) ||
            !clear(points.wrist.center_m,payload->radius_m,op.elbow.center_m,op.elbow.radius_m))
            return false;
    }
    return true;
}

// Axisymmetric approximation of the preview GLB's main chamber, rear cap,
// and mount flange (metres, +Z inward). External fittings and a structural
// bracket are NOT included, so this cannot certify production installation.
[[nodiscard]] inline bool preview_chamber_clear(
    Vector3d centre, double radius, Vector3d mouth) noexcept {
    const auto p = contact_subtract(centre,mouth);
    const double radial = std::hypot(p.x,p.y);
    if (!std::isfinite(radial) || !std::isfinite(p.z) ||
        !std::isfinite(radius) || radius <= 0.0) return false;
    const auto clear_band = [&](double inner,double outer,double lo,double hi) {
        const double dr = std::max({inner-radial,0.0,radial-outer});
        const double dz = std::max({lo-p.z,0.0,p.z-hi});
        return std::hypot(dr,dz) >= radius;
    };
    return clear_band(0.19,0.25,0.0,0.36) &&
           clear_band(0.0,0.25,0.36,0.42) &&
           clear_band(0.0,0.31,0.4225,0.4775);
}

// References must outlive the guard, like the native runtime/rig composition
// root. Both planner and fixed-step follower should use this same live guard.
[[nodiscard]] inline ManipulatorRig::SelfCollisionGuard make_carried_sample_guard(
    const DamageAwareProbeRuntime& runtime, const ManipulatorRig& rig) {
    return [&runtime,&rig](ManipulatorArmId id,double d,ManipulatorArmAngles a) {
        return carried_sample_pose_clear(runtime,rig,id,d,a);
    };
}

// Explicit preview configuration: evaluate both chamber shells, including
// the carried specimen. Keep this opt-in until mounting and actual full
// hardware geometry are validated. The same guard drives plan and follow.
[[nodiscard]] inline ManipulatorRig::SelfCollisionGuard make_preview_payload_guard(
    const DamageAwareProbeRuntime& runtime,const ManipulatorRig& rig) {
    return [&runtime,&rig](ManipulatorArmId id,double d,ManipulatorArmAngles a) {
        if (!carried_sample_pose_clear(runtime,rig,id,d,a)) return false;
        const auto pts = manipulator_arm_contact_samples(id,d,a);
        double wrist_radius = pts.wrist.radius_m;
        const auto& held = rig.arm(id).grasped_target_body_id;
        if (!held.empty()) {
            for (const auto& b : runtime.static_bodies())
                if (b.body_id == held) wrist_radius = std::max(wrist_radius,b.radius_m);
        }
        for (auto side : {ManipulatorArmId::Port,ManipulatorArmId::Starboard}) {
            const auto mouth = preview_intake_socket(side,true).local_center_m;
            if (!preview_chamber_clear(pts.elbow.center_m,pts.elbow.radius_m,mouth) ||
                !preview_chamber_clear(pts.wrist.center_m,wrist_radius,mouth)) return false;
        }
        return true;
    };
}

// Publish the physical position using the existing wrist kinematics. No cargo
// is created here. A failed clearance check leaves the body at its last pose.
[[nodiscard]] inline bool sync_carried_sample(
    DamageAwareProbeRuntime& runtime,const ManipulatorRig& rig,ManipulatorArmId id) {
    const auto& a = rig.arm(id);
    if (a.grasped_target_body_id.empty() ||
        !carried_sample_pose_clear(runtime,rig,id,a.deployment_fraction,a.angles)) return false;
    const auto p = grasped_target_position(runtime,id,a);
    if (!p) return false;
    runtime.update_static_sphere_body_position(p->body_id,p->world_position_m);
    return true;
}

} // namespace everward::simulation

