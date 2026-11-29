#include "everward/simulation/home_construction.hpp"
#include "everward/simulation/save_data.hpp"

#undef NDEBUG
#include <cassert>
#include <cmath>
#include <cstdio>
#include <string>
#include <utility>

namespace {
using namespace everward::simulation;

DamageAwareProbeRuntime ready_probe(double alloy_kg = 20.0) {
    auto probe = DamageAwareProbeRuntime::make_canonical_ev0001();
    if (alloy_kg > 0.0) probe.add_stored_material_kg(alloy_kg, "structural_alloy");
    return probe;
}

ManipulatorRig working_arm() {
    ManipulatorRig rig;
    rig.begin_deploy(ManipulatorArmId::Port);
    rig.advance(ManipulatorRig::kDeployStowDurationS);
    rig.attach_tool(ManipulatorArmId::Port);
    return rig;
}

GeneratedRegionRecord home_region() {
    GeneratedRegionRecord region;
    region.coordinate = {3, 1, -2};
    region.region_id = derive_region_id(region.coordinate);
    return region;
}

void test_requires_working_arm_and_named_material() {
    auto probe = ready_probe();
    auto region = home_region();
    ManipulatorRig stowed;
    HomeConstructionSystem constructor;
    auto result = constructor.start_storage_shed(
        probe, stowed, region, region.coordinate, 42, 1, "shed-001", {7.0, 0.0, 0.0});
    assert(!result.accepted && result.detail.find("deploy") != std::string::npos);
    assert(!constructor.building() && region.structures.empty());

    auto rig = working_arm();
    const auto wrong_region = constructor.start_storage_shed(
        probe, rig, region, RegionCoordinate{100, 0, 0}, 42, 1,
        "shed-elsewhere", {7.0, 0.0, 0.0});
    assert(!wrong_region.accepted && region.structures.empty());
    auto empty = ready_probe(0.0);
    result = constructor.start_storage_shed(
        empty, rig, region, region.coordinate, 42, 1, "shed-001", {7.0, 0.0, 0.0});
    assert(!result.accepted && result.detail.find("structural_alloy") != std::string::npos);
    assert(empty.snapshot().stored_energy_j == 500'000'000.0);
    assert(empty.snapshot().storage_used_kg == 0.0);
    assert(region.structures.empty());

    result = constructor.start_storage_shed(
        probe, rig, region, region.coordinate, 42, 1, "shed-001", {2.0, 0.0, 0.0});
    assert(!result.accepted && result.detail.find("6 to 30") != std::string::npos);
    result = constructor.start_storage_shed(
        probe, rig, region, region.coordinate, 42, 1, "shed-001", {31.0, 0.0, 0.0});
    assert(!result.accepted && result.detail.find("6 to 30") != std::string::npos);
    assert(region.structures.empty());
}

void test_completed_build_consumes_resources_and_requires_elapsed_ticks() {
    auto probe = ready_probe();
    auto rig = working_arm();
    auto region = home_region();
    HomeConstructionSystem constructor;
    const auto start = constructor.start_storage_shed(
        probe, rig, region, region.coordinate, 42, 1, "shed-001", {7.0, 0.0, 0.0});
    assert(start.accepted && constructor.building());
    const double before_energy = probe.snapshot().stored_energy_j;
    const double before_alloy = probe.material_inventory_kg().at("structural_alloy");
    assert(!constructor.start_storage_shed(
        probe, rig, region, region.coordinate, 42, 1, "another", {11.0, 0.0, 0.0}).accepted);
    auto early = constructor.finish_storage_shed(probe, rig, region, region.coordinate, 42, 1);
    assert(!early.accepted && constructor.building());
    assert(probe.snapshot().stored_energy_j == before_energy);
    assert(probe.material_inventory_kg().at("structural_alloy") == before_alloy);
    assert(region.structures.empty());
    probe.advance_wall_ticks(HomeConstructionSystem::kShedBuildTicks - 1);
    early = constructor.finish_storage_shed(probe, rig, region, region.coordinate, 42, 1);
    assert(!early.accepted);
    assert(probe.material_inventory_kg().at("structural_alloy") == before_alloy);
    probe.advance_wall_ticks(1);
    const auto built = constructor.finish_storage_shed(probe, rig, region, region.coordinate, 42, 1);
    assert(built.accepted && !constructor.building());
    assert(region.structures.size() == 1);
    assert(region.structures.front().structure_id ==
        derive_region_structure_id(region.coordinate, "shed-001"));
    assert(region.structures.front().storage_capacity_kg == 250.0);
    assert(probe.material_inventory_kg().at("structural_alloy") == before_alloy - 12.0);
    assert(probe.snapshot().stored_energy_j == before_energy - 800'000.0);
    assert(!constructor.finish_storage_shed(probe, rig, region, region.coordinate, 42, 1).accepted);
    const auto duplicate = constructor.start_storage_shed(
        probe, rig, region, region.coordinate, 42, 1, "shed-001", {7.0, 0.0, 0.0});
    assert(!duplicate.accepted && region.structures.size() == 1);
}

void test_mid_build_resource_shortfall_is_atomic() {
    auto probe = ready_probe();
    auto rig = working_arm();
    auto region = home_region();
    HomeConstructionSystem constructor;
    assert(constructor.start_storage_shed(
        probe, rig, region, region.coordinate, 42, 1, "shed-short", {7.0, 0.0, 0.0}).accepted);
    probe.consume_stored_material_kg("structural_alloy", 15.0);
    probe.advance_wall_ticks(HomeConstructionSystem::kShedBuildTicks);
    const auto energy_before = probe.snapshot().stored_energy_j;
    const auto cargo_before = probe.snapshot().storage_used_kg;
    const auto failed = constructor.finish_storage_shed(probe, rig, region, region.coordinate, 42, 1);
    assert(!failed.accepted && !constructor.building());
    assert(failed.detail.find("shortfall") != std::string::npos);
    assert(region.structures.empty());
    assert(probe.snapshot().storage_used_kg == cargo_before);
    assert(probe.snapshot().stored_energy_j == energy_before);
}

void test_deposit_leave_return_load_and_withdraw() {
    auto probe = ready_probe(20.0);
    probe.add_stored_material_kg(20.0, "raw_regolith");
    auto rig = working_arm();
    auto region = home_region();
    HomeConstructionSystem constructor;
    assert(constructor.start_storage_shed(
        probe, rig, region, region.coordinate, 42, 1, "home", {7.0, 0.0, 0.0}).accepted);
    probe.advance_wall_ticks(HomeConstructionSystem::kShedBuildTicks);
    assert(constructor.finish_storage_shed(probe, rig, region, region.coordinate, 42, 1).accepted);
    const auto id = derive_region_structure_id(region.coordinate, "home");
    assert(region.structures[0].stored_material_kg.empty());
    const double combined_before = probe.material_inventory_kg().at("raw_regolith");
    const auto remote_deposit = HomeConstructionSystem::deposit(
        probe, region, RegionCoordinate{-20, 5, 1}, id, "raw_regolith", 5.0);
    assert(!remote_deposit.accepted && region.structures[0].stored_material_kg.empty());
    const auto deposit = HomeConstructionSystem::deposit(
        probe, region, region.coordinate, id, "raw_regolith", 15.0);
    assert(deposit.accepted);
    assert(probe.material_inventory_kg().at("raw_regolith") == 5.0);
    assert(region.structures[0].stored_material_kg.at("raw_regolith") == 15.0);
    assert(combined_before == 20.0);

    // The player leaves, so the shed's inventory is not remotely accessible.
    probe.set_velocity_mps({1.0, 0.0, 0.0});
    probe.advance_wall_ticks(40 * SimulationClock::TicksPerSecond);
    probe.set_velocity_mps({0.0, 0.0, 0.0});
    assert(!HomeConstructionSystem::withdraw(probe, region, region.coordinate, id, "raw_regolith", 3.0).accepted);

    // Visit an unrelated coordinate. It must not generate our home or
    // change the identity of the canonical region on return.
    const auto elsewhere = generate_region_baseline(42, RegionCoordinate{50, 0, -10}, 1);
    assert(!elsewhere.empty() && elsewhere[0].body_id != region.region_id);

    SaveGameV1 saved{kSaveFormatVersion, probe.tick(), 42, 1,
        {capture_probe_save_data(probe, rig)}};
    saved.generated_regions.push_back(region);
    const auto loaded = deserialize_save_game(serialize_save_game(saved));
    assert(loaded.generated_regions.size() == 1);
    auto returned_home = loaded.generated_regions.at(0);
    auto restored_probe = restore_probe_runtime(loaded.probes.at(0), loaded.simulation_tick);
    assert(returned_home.structures.front().structure_id == id);
    assert(returned_home.structures.front().stored_material_kg.at("raw_regolith") == 15.0);
    assert(returned_home.structures.front().local_position_m.x == 7.0);

    restored_probe.set_velocity_mps({-1.0, 0.0, 0.0});
    restored_probe.advance_wall_ticks(40 * SimulationClock::TicksPerSecond);
    restored_probe.set_velocity_mps({0.0, 0.0, 0.0});
    assert(std::abs(restored_probe.snapshot().position_m.x) < 1e-6);
    assert(!HomeConstructionSystem::withdraw(
        restored_probe, returned_home, RegionCoordinate{-20, 5, 1},
        id, "raw_regolith", 3.0).accepted);
    const auto withdraw = HomeConstructionSystem::withdraw(
        restored_probe, returned_home, returned_home.coordinate, id, "raw_regolith", 3.0);
    assert(withdraw.accepted);
    assert(restored_probe.material_inventory_kg().at("raw_regolith") == 8.0);
    assert(returned_home.structures.front().stored_material_kg.at("raw_regolith") == 12.0);
    assert(restored_probe.material_inventory_kg().at("raw_regolith") +
        returned_home.structures.front().stored_material_kg.at("raw_regolith") == combined_before);
}

void test_transfer_rejects_invalid_mass_or_shortfall_without_mutation() {
    auto probe = ready_probe();
    auto rig = working_arm();
    auto region = home_region();
    HomeConstructionSystem constructor;
    assert(constructor.start_storage_shed(probe, rig, region, region.coordinate, 42, 1, "safe", {7, 0, 0}).accepted);
    probe.advance_wall_ticks(HomeConstructionSystem::kShedBuildTicks);
    assert(constructor.finish_storage_shed(probe, rig, region, region.coordinate, 42, 1).accepted);
    const auto id = region.structures.at(0).structure_id;
    const auto before = probe.snapshot().storage_used_kg;
    for (double kg : {0.0, -2.0, 1000.0}) {
        const auto result = HomeConstructionSystem::deposit(
            probe, region, region.coordinate, id, "structural_alloy", kg);
        assert(!result.accepted);
        assert(probe.snapshot().storage_used_kg == before);
        assert(region.structures.at(0).stored_material_kg.empty());
    }
    assert(!HomeConstructionSystem::withdraw(probe, region, region.coordinate, id, "structural_alloy", 3.0).accepted);
}

} // namespace

int main() {
    test_requires_working_arm_and_named_material();
    test_completed_build_consumes_resources_and_requires_elapsed_ticks();
    test_mid_build_resource_shortfall_is_atomic();
    test_deposit_leave_return_load_and_withdraw();
    test_transfer_rejects_invalid_mass_or_shortfall_without_mutation();
    std::puts("home_construction_tests: all tests passed");
    return 0;
}
