// Real Godot native SimCore boundary test. No rendering/Godot headers are
// needed: GDExtension, native parity and this fixture share SimCore.
#include "../../../tools/godot/sim-binding/src/everward_sim_core.hpp"

#undef NDEBUG
#include <cassert>
#include <cmath>
#include <cstdio>
#include <string>

namespace {
using namespace everward::simulation;
using everward::binding::SimCore;

SaveGameV1 campaign_with_home() {
    constexpr std::int64_t seed = 4321876;
    const RegionCoordinate address{5, -6, 11};
    const auto baseline = generate_region_baseline(seed, address, 1);
    assert(baseline.size() >= 2);
    GeneratedRegionRecord region;
    region.coordinate = address;
    region.region_id = derive_region_id(address);
    auto observation = make_unknown_target_knowledge(baseline[0].body_id);
    observation.level = KnowledgeLevel::Characterized;
    observation.confidence = 0.92;
    observation.best_instrument_resolution = 0.8;
    observation.active_scan_s = 120.0;
    observation.classification = "iron silicate fragment";
    region.observations.emplace(observation.target_id, observation);
    region.modifications.push_back({
        baseline[1].body_id, true, std::nullopt});
    RegionStructureRecord home;
    home.structure_id = derive_region_structure_id(address, "home");
    home.local_position_m = {18.25, -3.75, 102.5};
    home.storage_capacity_kg = 250.0;
    home.stored_material_kg = {
        {"raw_regolith", 27.5},
        {"structural_alloy", 3.0},
    };
    region.structures.push_back(home);

    SaveGameV1 save;
    save.universe_seed = seed;
    save.generation_algorithm_version = 1;
    save.probes.push_back(capture_probe_save_data(
        DamageAwareProbeRuntime::make_canonical_ev0001()));
    save.generated_regions.push_back(region);
    return save;
}

void assert_world_equal(const SaveGameV1& actual, const SaveGameV1& expected) {
    assert(actual.save_version == kSaveFormatVersion);
    assert(actual.universe_seed == expected.universe_seed);
    assert(actual.generation_algorithm_version == expected.generation_algorithm_version);
    assert(actual.generated_regions.size() == expected.generated_regions.size());
    assert(actual.generated_regions.size() == 1);
    const auto& a = actual.generated_regions.at(0);
    const auto& e = expected.generated_regions.at(0);
    assert(a.coordinate == e.coordinate);
    assert(a.region_id == e.region_id);
    assert(a.observations.size() == 1);
    assert(a.observations.at(e.observations.begin()->first).classification ==
        e.observations.begin()->second.classification);
    assert(a.modifications.size() == 1);
    assert(a.modifications[0].body_id == e.modifications[0].body_id);
    assert(a.modifications[0].removed);
    assert(a.structures.size() == 1);
    assert(a.structures[0].structure_id == e.structures[0].structure_id);
    assert(a.structures[0].local_position_m.x == 18.25);
    assert(a.structures[0].local_position_m.y == -3.75);
    assert(a.structures[0].local_position_m.z == 102.5);
    assert(a.structures[0].storage_capacity_kg == 250.0);
    assert(a.structures[0].stored_material_kg == e.structures[0].stored_material_kg);
    const auto physical = reconstruct_region_entities(
        actual.universe_seed, actual.generation_algorithm_version, a);
    const auto initial = generate_region_baseline(
        expected.universe_seed, a.coordinate, expected.generation_algorithm_version);
    assert(physical.size() == initial.size() - 1);
}

void test_godot_native_roundtrip_keeps_v3_world_facts() {
    const SaveGameV1 original = campaign_with_home();
    SimCore sim;
    assert(sim.load_json(serialize_save_game(original)));
    // Godot's F5/F6 path uses these same methods. A native binding that
    // round-trips only the probe but discards generated_regions loses home.
    const auto saved = deserialize_save_game(sim.save_json());
    assert_world_equal(saved, original);
    assert(sim.advance_ticks(100'000));
    assert_world_equal(deserialize_save_game(sim.save_json()), original);

    SimCore copy;
    assert(copy.load_json(sim.save_json()));
    assert_world_equal(deserialize_save_game(copy.save_json()), original);

    // reset must start a fresh campaign, not keep the previous loaded atlas.
    copy.reset();
    const auto fresh = deserialize_save_game(copy.save_json());
    assert(fresh.generated_regions.empty());
    assert(fresh.universe_seed == 0);
    assert(fresh.generation_algorithm_version == 1);
}

void test_invalid_world_save_fails_without_changing_live_campaign() {
    const SaveGameV1 original = campaign_with_home();
    SimCore sim;
    assert(sim.load_json(serialize_save_game(original)));
    const auto before = sim.save_json();
    auto invalid = original;
    invalid.generated_regions[0].structures[0].storage_capacity_kg = 1.0;
    assert(!sim.load_json(serialize_save_game(invalid)));
    assert(sim.save_json() == before);
}

void test_existing_v2_world_migrates_through_godot_bridge() {
    const SaveGameV1 original = campaign_with_home();
    JsonValue legacy = save_game_to_json(original);
    legacy.replace("save_version", JsonValue(static_cast<std::int64_t>(2)));
    JsonValue old_regions = JsonValue::make_array();
    for (const auto& region : legacy.require("generated_regions").as_array()) {
        JsonValue old_region = JsonValue::make_object();
        for (const auto& [key, value] : region.as_object()) {
            if (key != "structures") old_region.set(key, value);
        }
        old_regions.push_back(old_region);
    }
    legacy.replace("generated_regions", std::move(old_regions));
    SimCore sim;
    assert(sim.load_json(legacy.dump()));
    const auto current = deserialize_save_game(sim.save_json());
    assert(current.save_version == 3);
    assert(current.universe_seed == original.universe_seed);
    assert(current.generated_regions.size() == 1);
    assert(current.generated_regions[0].observations.size() == 1);
    assert(current.generated_regions[0].modifications.size() == 1);
    assert(current.generated_regions[0].structures.empty());
}
} // namespace

int main() {
    test_godot_native_roundtrip_keeps_v3_world_facts();
    test_invalid_world_save_fails_without_changing_live_campaign();
    test_existing_v2_world_migrates_through_godot_bridge();
    std::puts("godot_region_save_bridge_tests: all tests passed");
    return 0;
}
