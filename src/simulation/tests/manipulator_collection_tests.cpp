#include "everward/simulation/manipulator_collection.hpp"
#include "everward/simulation/material_intake_layout.hpp"
#include "everward/simulation/carried_sample.hpp"

#include "everward/simulation/manipulator_grasp.hpp"

#undef NDEBUG
#include <cassert>
#include <cstdio>
#include <limits>
#include <string>
#include <vector>

namespace {

using everward::simulation::DamageAwareProbeRuntime;
using everward::simulation::ManipulatorArmContactSamples;
using everward::simulation::ManipulatorArmId;
using everward::simulation::ManipulatorRig;
using everward::simulation::ProbeWorldPose;
using everward::simulation::SampleCollectionResult;
using everward::simulation::StaticSphereBody;
using everward::simulation::Vector3d;
using everward::simulation::attempt_collect_grasped_target;
using everward::simulation::attempt_grasp_selected_target;
using everward::simulation::manipulator_arm_contact_samples;

ManipulatorRig deployed_rig(ManipulatorArmId id) {
    ManipulatorRig rig;
    rig.begin_deploy(id);
    rig.advance(ManipulatorRig::kDeployStowDurationS);
    return rig;
}

// Grasps a body at the arm's own current wrist position, mirroring
// manipulator_release_tests.cpp's grasped_rig helper.
ManipulatorRig grasped_rig(
    ManipulatorArmId id,
    const std::string& body_id,
    double sample_mass_kg,
    const std::string& material_id,
    std::vector<StaticSphereBody>& bodies) {
    ManipulatorRig rig = deployed_rig(id);
    const ManipulatorArmContactSamples samples = manipulator_arm_contact_samples(id, 1.0, {});
    bodies.push_back(StaticSphereBody{body_id, samples.wrist.center_m, 0.05, material_id, sample_mass_kg});
    const bool grasped = attempt_grasp_selected_target(rig, id, ProbeWorldPose{}, bodies, body_id);
    assert(grasped);
    return rig;
}

void test_collect_nothing_held_fails_closed() {
    ManipulatorRig rig = deployed_rig(ManipulatorArmId::Port);
    const std::vector<StaticSphereBody> bodies{};

    const auto result = attempt_collect_grasped_target(rig, ManipulatorArmId::Port, bodies);
    assert(!result.has_value());
}

void test_collect_deregistered_body_fails_closed() {
    std::vector<StaticSphereBody> bodies;
    ManipulatorRig rig = grasped_rig(ManipulatorArmId::Port, "sample", 12.0, "regolith", bodies);
    bodies.clear(); // simulate the held body vanishing from the registry

    const auto result = attempt_collect_grasped_target(rig, ManipulatorArmId::Port, bodies);
    assert(!result.has_value());
    assert(rig.arm(ManipulatorArmId::Port).grasped_target_body_id == "sample");
}

void test_collect_non_sample_body_fails_closed() {
    // sample_mass_kg defaults to 0.0 -- a plain reference/deposit body is not
    // manipulator-collectible.
    std::vector<StaticSphereBody> bodies;
    ManipulatorRig rig = grasped_rig(ManipulatorArmId::Port, "reference-body", 0.0, "", bodies);

    const auto result = attempt_collect_grasped_target(rig, ManipulatorArmId::Port, bodies);
    assert(!result.has_value());
    assert(rig.arm(ManipulatorArmId::Port).grasped_target_body_id == "reference-body");
}

void test_collect_sample_succeeds_and_releases_grasp() {
    std::vector<StaticSphereBody> bodies;
    ManipulatorRig rig = grasped_rig(ManipulatorArmId::Port, "sample", 12.5, "carbonaceous_chondrite_fragment", bodies);

    const auto result = attempt_collect_grasped_target(rig, ManipulatorArmId::Port, bodies);
    assert(result.has_value());
    assert(result->body_id == "sample");
    assert(result->material_id == "carbonaceous_chondrite_fragment");
    assert(result->mass_kg == 12.5);
    assert(rig.arm(ManipulatorArmId::Port).grasped_target_body_id.empty());

    // This module's own contract: it does not remove the body from the
    // registry or credit any storage itself -- that composition belongs to
    // the caller (see the header comment).
    assert(bodies.size() == 1);
    assert(bodies.front().body_id == "sample");
}

void test_collect_gate_stays_scoped_to_the_queried_arm() {
    std::vector<StaticSphereBody> bodies;
    ManipulatorRig rig = grasped_rig(ManipulatorArmId::Port, "sample", 5.0, "regolith", bodies);
    rig.begin_deploy(ManipulatorArmId::Starboard);
    rig.advance(ManipulatorRig::kDeployStowDurationS);

    const auto result = attempt_collect_grasped_target(rig, ManipulatorArmId::Starboard, bodies);
    assert(!result.has_value()); // Starboard holds nothing, regardless of Port's grasp
    assert(rig.arm(ManipulatorArmId::Port).grasped_target_body_id == "sample");
}

void test_runtime_overload_matches_free_function() {
    DamageAwareProbeRuntime runtime = DamageAwareProbeRuntime::make_canonical_ev0001();
    ManipulatorRig rig = deployed_rig(ManipulatorArmId::Port);

    const ManipulatorArmContactSamples samples = manipulator_arm_contact_samples(ManipulatorArmId::Port, 1.0, {});
    const Vector3d world_wrist = everward::simulation::contact_add(runtime.snapshot().position_m, samples.wrist.center_m);
    runtime.add_static_sphere_body({"sample", world_wrist, 0.05, "regolith", 8.0});
    runtime.select_target("sample");
    assert(attempt_grasp_selected_target(rig, runtime, ManipulatorArmId::Port));

    const auto result = attempt_collect_grasped_target(rig, runtime, ManipulatorArmId::Port);
    assert(result.has_value());
    assert(result->body_id == "sample");
    assert(result->mass_kg == 8.0);
    assert(rig.arm(ManipulatorArmId::Port).grasped_target_body_id.empty());

    // Confirms the runtime overload also does not itself deregister the body
    // or touch storage -- runtime.static_bodies() still reports it.
    assert(runtime.static_bodies().size() == 1);
    assert(runtime.material_inventory_kg().empty());
}


void test_physical_intake_transfer() {
    using namespace everward::simulation;
    auto runtime = DamageAwareProbeRuntime::make_canonical_ev0001();
    auto rig = deployed_rig(ManipulatorArmId::Port);
    const auto id = ManipulatorArmId::Port;
    const auto wrist = manipulator_arm_contact_samples(id, 1.0, {}).wrist.center_m;
    const auto world = contact_add(runtime.snapshot().position_m, wrist);
    runtime.add_static_sphere_body({"lot-opaque-01", world, 0.05, "lot-opaque-01", 2.0});
    runtime.select_target("lot-opaque-01");
    assert(attempt_grasp_selected_target(rig, runtime, id));
    MaterialIntakeSocket intake{wrist, 0.10, true};
    auto unchanged = [&] {
        assert(runtime.snapshot().storage_used_kg == 0.0);
        assert(runtime.static_bodies().size() == 1);
        assert(rig.arm(id).grasped_target_body_id == "lot-opaque-01");
    };
    rig.begin_deploy(ManipulatorArmId::Starboard);
    rig.advance(ManipulatorRig::kDeployStowDurationS);
    rig.begin_grasp(ManipulatorArmId::Starboard, "lot-opaque-01");
    assert(!deliver_grasped_sample_to_intake(rig, runtime, id, intake)); unchanged();
    rig.release_grasp(ManipulatorArmId::Starboard);
    auto closed = intake;
    closed.operational = false;
    assert(!deliver_grasped_sample_to_intake(rig, runtime, id, closed)); unchanged();
    auto far = intake;
    far.local_center_m.x += 1.0;
    assert(!deliver_grasped_sample_to_intake(rig, runtime, id, far)); unchanged();
    auto small = intake;
    small.capture_radius_m = 0.04;
    assert(!deliver_grasped_sample_to_intake(rig, runtime, id, small)); unchanged();
    auto bad = intake;
    bad.capture_radius_m = std::numeric_limits<double>::quiet_NaN();
    assert(!deliver_grasped_sample_to_intake(rig, runtime, id, bad)); unchanged();
    assert(!deliver_grasped_sample_to_intake(rig, runtime, ManipulatorArmId::Starboard, intake)); unchanged();
    runtime.update_static_sphere_body_position("lot-opaque-01", contact_add(world, {0, 0, 1}));
    assert(!deliver_grasped_sample_to_intake(rig, runtime, id, intake)); unchanged();
    runtime.update_static_sphere_body_position("lot-opaque-01", world);
    runtime.add_stored_material_kg(runtime.snapshot().storage_capacity_kg - 1, "existing");
    const auto before = runtime.snapshot().storage_used_kg;
    assert(!deliver_grasped_sample_to_intake(rig, runtime, id, intake));
    assert(runtime.snapshot().storage_used_kg == before && runtime.static_bodies().size() == 1);
    assert(rig.arm(id).grasped_target_body_id == "lot-opaque-01");
    runtime.consume_stored_material_kg("existing", before);
    const auto receipt = deliver_grasped_sample_to_intake(rig, runtime, id, intake);
    assert(receipt && receipt->mass_kg == 2.0 && receipt->material_id == "lot-opaque-01");
    assert(runtime.snapshot().storage_used_kg == 2.0);
    assert(runtime.material_inventory_kg().at("lot-opaque-01") == 2.0);
    assert(runtime.static_bodies().empty() && rig.arm(id).grasped_target_body_id.empty());
    assert(!deliver_grasped_sample_to_intake(rig, runtime, id, intake));
    assert(runtime.snapshot().storage_used_kg == 2.0);
}


void test_preview_intake_layout() {
    using namespace everward::simulation;
    const auto guard = make_hull_self_collision_guard();
    for (auto id : {ManipulatorArmId::Port, ManipulatorArmId::Starboard}) {
        const auto socket = preview_intake_socket(id, true);
        auto rig = ManipulatorRig(guard);
        rig.begin_deploy(id);
        rig.advance(ManipulatorRig::kDeployStowDurationS);
        assert(rig.arm(id).is_deployed);
        assert(!plan_preview_intake_delivery(id, rig.arm(id), guard, true));
        rig.begin_grasp(id, "sample");
        assert(!plan_preview_intake_delivery(id, rig.arm(id), guard, false));
        const auto path = plan_preview_intake_delivery(id, rig.arm(id), guard, true);
        assert(path && !path->empty());
        for (const auto& a : *path) {
            rig.command_joint_target_degrees(id, ManipulatorJoint::Shoulder, a.shoulder_degrees);
            rig.command_joint_target_degrees(id, ManipulatorJoint::Elbow, a.elbow_degrees);
            rig.command_joint_target_degrees(id, ManipulatorJoint::Wrist, a.wrist_degrees);
            for (int i = 0; i < 600; ++i) rig.advance(1.0 / 60.0);
        }
        const auto wrist = manipulator_arm_contact_samples(id, 1.0, rig.arm(id).angles).wrist.center_m;
        const auto delta = contact_subtract(wrist, socket.local_center_m);
        assert(contact_dot(delta, delta) < 1e-6);
        assert(guard(id, 1.0, rig.arm(id).angles));
        for (const auto& h : ProbeCompoundCollisionEnvelope{}.samples) {
            const auto d = contact_subtract(socket.local_center_m, h.local_center_m);
            const double clearance = h.radius_m + socket.capture_radius_m;
            assert(contact_dot(d,d) > clearance * clearance);
        }
        const ManipulatorRig::SelfCollisionGuard blocked =
            [](ManipulatorArmId, double, ManipulatorArmAngles) { return false; };
        assert(!plan_preview_intake_delivery(id, rig.arm(id), blocked, true));
    }
}


void test_carried_sample_path() {
    using namespace everward::simulation;
    for (auto id : {ManipulatorArmId::Port,ManipulatorArmId::Starboard}) {
        auto runtime = DamageAwareProbeRuntime::make_canonical_ev0001();
        ManipulatorRig rig;
        rig = ManipulatorRig(make_preview_payload_guard(runtime,rig));
        rig.begin_deploy(id);
        rig.advance(ManipulatorRig::kDeployStowDurationS);
        const auto initial = manipulator_arm_contact_samples(id,1,{}).wrist.center_m;
        const auto world = contact_add(runtime.snapshot().position_m,initial);
        runtime.add_static_sphere_body({"carried",world,0.06,"opaque-lot",0.42});
        runtime.select_target("carried");
        assert(attempt_grasp_selected_target(rig,runtime,id));
        assert(sync_carried_sample(runtime,rig,id));
        const auto guard = make_preview_payload_guard(runtime,rig);
        const auto socket = preview_intake_socket(id,true);
        const auto goal = contact_add(runtime.snapshot().position_m,socket.local_center_m);
        assert(preview_chamber_clear(socket.local_center_m,0.16,socket.local_center_m));
        assert(!preview_chamber_clear(contact_add(socket.local_center_m,{0.22,0,0.18}),0.01,socket.local_center_m));
        assert(!preview_chamber_clear(contact_add(socket.local_center_m,{0,0,0.39}),0.01,socket.local_center_m));
        runtime.add_static_sphere_body({"obstacle",goal,0.08,"",0});
        assert(!plan_preview_intake_delivery(id,rig.arm(id),guard,true));
        assert(runtime.material_inventory_kg().empty());
        assert(runtime.remove_static_sphere_body("obstacle"));
        // A specimen larger than the wrist must not get a free clearance pass.
        assert(runtime.remove_static_sphere_body("carried"));
        runtime.add_static_sphere_body({"carried",world,0.15,"opaque-lot",0.42});
        runtime.add_static_sphere_body({"edge",contact_add(goal,{0,0,-0.22}),0.08,"",0});
        assert(!manipulator_pose_intersects_environment(id,1,kIntakeDeliveryPose,
            ProbeWorldPose{runtime.snapshot().position_m,runtime.snapshot().attitude_degrees},
            {runtime.static_bodies().back()}));
        assert(!carried_sample_pose_clear(runtime,rig,id,1,kIntakeDeliveryPose));
        assert(runtime.remove_static_sphere_body("edge"));
        assert(runtime.remove_static_sphere_body("carried"));
        runtime.add_static_sphere_body({"carried",world,0.06,"opaque-lot",0.42});
        const auto path = plan_preview_intake_delivery(id,rig.arm(id),guard,true);
        assert(path && !path->empty());
        assert(!deliver_grasped_sample_to_intake(rig,runtime,id,socket));
        for (const auto& a : *path) {
            rig.command_joint_target_degrees(id,ManipulatorJoint::Shoulder,a.shoulder_degrees);
            rig.command_joint_target_degrees(id,ManipulatorJoint::Elbow,a.elbow_degrees);
            rig.command_joint_target_degrees(id,ManipulatorJoint::Wrist,a.wrist_degrees);
            for (int i=0;i<600;++i) {
                rig.advance(1.0/60.0);
                assert(guard(id,1,rig.arm(id).angles));
                assert(sync_carried_sample(runtime,rig,id));
                assert(runtime.material_inventory_kg().empty());
            }
        }
        const auto p = grasped_target_position(runtime,id,rig.arm(id));
        assert(p);
        const auto d = contact_subtract(runtime.static_bodies().front().center_m,p->world_position_m);
        assert(contact_dot(d,d)<1e-12);
        auto receipt = deliver_grasped_sample_to_intake(rig,runtime,id,socket);
        assert(receipt && receipt->mass_kg == 0.42);
        assert(runtime.material_inventory_kg().at("opaque-lot")==0.42);
        assert(runtime.static_bodies().empty());
        assert(!sync_carried_sample(runtime,rig,id));
    }
}

} // namespace

int main() {
    test_collect_nothing_held_fails_closed();
    test_collect_deregistered_body_fails_closed();
    test_collect_non_sample_body_fails_closed();
    test_collect_sample_succeeds_and_releases_grasp();
    test_collect_gate_stays_scoped_to_the_queried_arm();
    test_runtime_overload_matches_free_function();
    test_physical_intake_transfer();
    test_preview_intake_layout();
    test_carried_sample_path();

    std::puts("manipulator_collection_tests: all tests passed");
    return 0;
}
