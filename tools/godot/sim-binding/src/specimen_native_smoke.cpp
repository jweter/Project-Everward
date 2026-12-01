#include "../src/everward_sim_core.hpp"
#include <cassert>
#include <cstdio>
using namespace everward::binding;
int main() {
    for (int arm : {0,1}) {
        SimCore sim;
        assert(sim.toggle_arm(arm));
        assert(sim.advance_ticks(5000000));
        assert(sim.arm_info(arm).deployed);
        const auto wrist = sim.arm_points(arm).at(2);
        assert(sim.add_specimen("sample",wrist.x,wrist.y,wrist.z,.06,"unknown-lot",.42));
        assert(!sim.add_specimen("sample",wrist.x,wrist.y,wrist.z,.06,"unknown-lot",.42));
        assert(sim.add_specimen("far",wrist.x+10,wrist.y,wrist.z,.06,"other",.42));
        assert(!sim.grasp_specimen(arm,"far"));
        assert(!sim.grasp_specimen(2,"sample"));
        assert(sim.grasp_specimen(arm,"sample"));
        assert(!sim.grasp_specimen(1-arm,"sample"));
        assert(!sim.move_sphere_body("sample",0,0,0));
        assert(!sim.set_velocity(1,0,0));
        assert(!sim.adjust_attitude(1,0,0));
        assert(sim.save_json().empty());
        assert(!sim.deliver_specimen(arm));
        auto path = sim.plan_specimen_delivery(arm);
        assert(path && !path->empty());
        for (auto a : *path) {
            assert(sim.set_joint_targets(arm,a.shoulder_degrees,a.elbow_degrees,a.wrist_degrees));
            for(int i=0;i<600;i++) {
                assert(sim.advance_ticks(SimCore::kFixedStepTicks));
                assert(sim.held_specimen(arm)=="sample");
                const auto p=sim.body_center("sample");
                assert(p);
                auto d=contact_subtract(*p,sim.arm_points(arm).at(2));
                assert(contact_dot(d,d)<1e-10);
                assert(sim.storage_used_kg()==0);
            }
        }
        assert(sim.deliver_specimen(arm));
        assert(!sim.deliver_specimen(arm));
        assert(!sim.body_center("sample"));
        assert(sim.held_specimen(arm).empty());
        assert(sim.inventory_kg("unknown-lot")==.42);
        const auto save=sim.save_json();
        assert(!save.empty());
        SimCore loaded;
        assert(loaded.load_json(save));
        assert(loaded.inventory_kg("unknown-lot")==.42);
        assert(!loaded.body_center("sample"));
    }
    for (int arm : {0,1}) {
        SimCore sim;
        assert(sim.toggle_arm(arm));
        assert(sim.advance_ticks(5000000));
        const auto w=sim.arm_points(arm).at(2);
        assert(sim.add_specimen("released",w.x,w.y,w.z,.06,"lot",.42));
        assert(sim.grasp_specimen(arm,"released"));
        assert(sim.release_specimen(arm));
        assert(!sim.toggle_arm(arm));
        assert(!sim.arm_toggle_plan(arm).refusal.empty());
        assert(!sim.set_velocity(1,0,0));
        assert(!sim.move_sphere_body("released",0,0,0));
        assert(sim.save_json().empty());
        assert(!sim.plan_arm_path(arm,20,20,20));
        // An unrelated overlapping body must still block withdrawal.
        assert(sim.add_sphere_body("unrelated",w.x,w.y,w.z,.06));
        assert(sim.set_joint_targets(arm,20,20,20));
        assert(sim.advance_ticks(SimCore::kFixedStepTicks));
        const auto blocked=sim.arm_points(arm).at(2);
        assert(contact_dot(contact_subtract(blocked,w),contact_subtract(blocked,w))<1e-12);
        assert(sim.move_sphere_body("unrelated",w.x+20,w.y,w.z));
        assert(sim.set_joint_targets(arm,20,20,20));
        assert(sim.advance_ticks(SimCore::kFixedStepTicks));
        const auto first=sim.arm_points(arm).at(2);
        const auto separation=contact_subtract(first,w);
        assert(contact_dot(separation,separation)>0);
        assert(sim.set_joint_targets(arm,0,0,0));
        assert(sim.advance_ticks(SimCore::kFixedStepTicks));
        const auto reverse=contact_subtract(sim.arm_points(arm).at(2),w);
        assert(contact_dot(reverse,reverse)>=contact_dot(separation,separation)-1e-12);
        assert(sim.set_joint_targets(arm,20,20,20));
        assert(sim.advance_ticks(10000000));
        const auto a=sim.arm_info(arm).angles;
        assert(a.shoulder_degrees>19.9 && a.elbow_degrees>19.9 && a.wrist_degrees>19.9);
        const auto p=sim.body_center("released");
        assert(p && contact_dot(contact_subtract(*p,w),contact_subtract(*p,w))<1e-12);
        assert(sim.storage_used_kg()==0);
        assert(!sim.save_json().empty());
        assert(sim.set_joint_targets(arm,0,0,0));
        assert(sim.advance_ticks(10000000));
        const auto after=contact_subtract(sim.arm_points(arm).at(2),w);
        assert(std::sqrt(contact_dot(after,after))>=.18-1e-9);
    }
    std::puts("SPECIMEN_NATIVE_PASS both_arms=2 mass=0.42 save_roundtrip=pass");
}
