#include "everward/simulation/mining.hpp"

#undef NDEBUG
#include <cassert>
#include <cmath>
#include <string>

using namespace everward::simulation;

namespace {

ManipulatorRig ready_rig_with_port_tool() {
    ManipulatorRig rig;
    rig.begin_deploy(ManipulatorArmId::Port);
    rig.advance(ManipulatorRig::kDeployStowDurationS);
    assert(rig.arm(ManipulatorArmId::Port).is_deployed);
    rig.attach_tool(ManipulatorArmId::Port);
    return rig;
}

ResourceDeposit deposit_near_port_tool_tip(const ManipulatorRig& rig, double gap_m = 0.20) {
    const ManipulatorArmState& arm = rig.arm(ManipulatorArmId::Port);
    const ManipulatorArmSample tip = manipulator_tool_tip_contact_sample(
        ManipulatorArmId::Port,
        arm.deployment_fraction,
        arm.angles);

    ResourceDeposit deposit;
    deposit.body.body_id = "test-rock";
    deposit.body.radius_m = 0.50;
    deposit.body.center_m = {
        tip.center_m.x + deposit.body.radius_m + tip.radius_m + gap_m,
        tip.center_m.y,
        tip.center_m.z,
    };
    deposit.material_id = "iron_regolith";
    deposit.display_name = "Iron-bearing regolith";
    deposit.remaining_kg = 20.0;
    deposit.extraction_kg_per_cycle = 5.0;
    return deposit;
}

} // namespace

int main() {
    {
        ManipulatorRig rig = ready_rig_with_port_tool();
        MiningSystem mining;
        mining.add_deposit(deposit_near_port_tool_tip(rig));

        const MiningAttemptResult before_scan = mining.mine_once(
            "test-rock", rig, ProbeWorldPose{}, 0.0, 500.0);
        assert(!before_scan.accepted);
        assert(before_scan.detail.find("scan target first") != std::string::npos);

        mining.mark_surveyed("test-rock");
        assert(mining.is_surveyed("test-rock"));
        assert(mining.survey_summary("test-rock").find("MINING UNLOCKED") != std::string::npos);

        const MiningAttemptResult first = mining.mine_once(
            "test-rock", rig, ProbeWorldPose{}, 0.0, 500.0);
        assert(first.accepted);
        assert(std::fabs(first.extracted_kg - 5.0) < 1e-9);
        assert(std::fabs(first.stored_material_kg - 5.0) < 1e-9);
        assert(std::fabs(first.remaining_deposit_kg - 15.0) < 1e-9);
        assert(std::fabs(first.tool_surface_gap_m - 0.20) < 1e-6);
        assert(first.material_id == "iron_regolith");
    }

    {
        // A surveyed body still cannot be mined by remote control: physical
        // manipulator deployment/tool state is part of the requirement.
        ManipulatorRig rig;
        MiningSystem mining;
        ResourceDeposit deposit;
        deposit.body.body_id = "no-arm-rock";
        deposit.body.center_m = {2.0, 0.0, 0.0};
        deposit.body.radius_m = 0.5;
        deposit.display_name = "Test material";
        deposit.remaining_kg = 10.0;
        mining.add_deposit(deposit);
        mining.mark_surveyed("no-arm-rock");

        const MiningAttemptResult result = mining.mine_once(
            "no-arm-rock", rig, ProbeWorldPose{}, 0.0, 500.0);
        assert(!result.accepted);
        assert(result.detail.find("deploy a manipulator arm") != std::string::npos);
    }

    {
        ManipulatorRig rig = ready_rig_with_port_tool();
        MiningSystem mining;
        mining.add_deposit(deposit_near_port_tool_tip(rig, 3.0));
        mining.mark_surveyed("test-rock");

        const MiningAttemptResult result = mining.mine_once(
            "test-rock", rig, ProbeWorldPose{}, 0.0, 500.0);
        assert(!result.accepted);
        assert(result.detail.find("not in reach") != std::string::npos);
        assert(result.detail.find("tool-tip surface gap") != std::string::npos);
    }

    {
        ManipulatorRig rig = ready_rig_with_port_tool();
        MiningSystem mining;
        mining.add_deposit(deposit_near_port_tool_tip(rig));
        mining.mark_surveyed("test-rock");

        const MiningAttemptResult result = mining.mine_once(
            "test-rock", rig, ProbeWorldPose{}, 498.0, 500.0);
        assert(result.accepted);
        assert(std::fabs(result.extracted_kg - 2.0) < 1e-9);
        assert(std::fabs(result.stored_material_kg - 2.0) < 1e-9);
    }

    // The dry run and the real attempt must never disagree. The interface asks evaluate_mine() what is
    // available and shows the player that answer; mine_once() then decides what actually happens. If those two
    // could differ, the player would be told "blocked" by one authority and have the very same key accepted by
    // the other -- which is exactly the defect this split was built to remove (#384). Checked over every
    // refusal the gate can produce, not just the happy path.
    {
        struct Case {
            const char* name;
            bool surveyed;
            bool deploy_arm;
            double existing_storage_kg;
            double capacity_kg;
            bool expect_ready;
        };
        const Case cases[] = {
            {"unsurveyed", false, true, 0.0, 500.0, false},
            {"no arm deployed", true, false, 0.0, 500.0, false},
            {"storage full", true, true, 500.0, 500.0, false},
            {"ready to mine", true, true, 0.0, 500.0, true},
        };
        for (const Case& c : cases) {
            ManipulatorRig rig = c.deploy_arm ? ready_rig_with_port_tool() : ManipulatorRig{};
            MiningSystem mining;
            mining.add_deposit(deposit_near_port_tool_tip(ready_rig_with_port_tool()));
            if (c.surveyed) {
                mining.mark_surveyed("test-rock");
            }
            const ProbeWorldPose pose{};
            const MiningAttemptResult dry = mining.evaluate_mine(
                "test-rock", rig, pose, c.existing_storage_kg, c.capacity_kg);
            const MiningAttemptResult real = mining.mine_once(
                "test-rock", rig, pose, c.existing_storage_kg, c.capacity_kg);

            assert(dry.ready == c.expect_ready);
            // A dry run never extracts, whatever it reports.
            assert(!dry.accepted);
            assert(std::fabs(dry.extracted_kg) < 1e-12);
            // The two agree on whether it is possible...
            assert(dry.ready == real.ready);
            assert(dry.ready == real.accepted);
            // ...and a refusal gives the player the SAME words either way.
            if (!c.expect_ready) {
                assert(dry.detail == real.detail);
                assert(!dry.detail.empty());
            }
        }
    }

    // A dry run leaves the deposit untouched, so an interface may ask as often as it likes -- once a frame, for
    // every arm, while drawing a menu -- without quietly consuming the world.
    {
        ManipulatorRig rig = ready_rig_with_port_tool();
        MiningSystem mining;
        mining.add_deposit(deposit_near_port_tool_tip(rig));
        mining.mark_surveyed("test-rock");
        const double before = mining.remaining_deposit_kg("test-rock");
        for (int i = 0; i < 50; ++i) {
            const MiningAttemptResult probe = mining.evaluate_mine(
                "test-rock", rig, ProbeWorldPose{}, 0.0, 500.0);
            assert(probe.ready);
            assert(!probe.accepted);
        }
        assert(std::fabs(mining.remaining_deposit_kg("test-rock") - before) < 1e-12);
        // And the real attempt still works afterwards.
        assert(mining.mine_once("test-rock", rig, ProbeWorldPose{}, 0.0, 500.0).accepted);
        assert(mining.remaining_deposit_kg("test-rock") < before);
    }

    return 0;
}
