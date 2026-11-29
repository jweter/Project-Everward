#include "everward/simulation/save_data.hpp"

#undef NDEBUG
#include <cassert>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <map>
#include <stdexcept>
#include <string>

namespace {

using everward::simulation::ComponentIntegritySnapshot;
using everward::simulation::DamageAwareProbeRuntime;
using everward::simulation::EulerAttitudeDegrees;
using everward::simulation::GeneratedRegionRecord;
using everward::simulation::JsonValue;
using everward::simulation::ManipulatorArmId;
using everward::simulation::ManipulatorRig;
using everward::simulation::PolicyActionKind;
using everward::simulation::PolicyConditionKind;
using everward::simulation::PowerSubsystem;
using everward::simulation::ProbeSaveData;
using everward::simulation::ProbeStateSnapshot;
using everward::simulation::RegionCoordinate;
using everward::simulation::RegionEntityModificationRecord;
using everward::simulation::RegionStructureRecord;
using everward::simulation::derive_region_structure_id;
using everward::simulation::chart_generated_region;
using everward::simulation::SaveGameV1;
using everward::simulation::SaveMigrationResult;
using everward::simulation::SaveMigrationStep;
using everward::simulation::apply_ordered_save_migrations;
using everward::simulation::derive_region_id;
using everward::simulation::generate_region_baseline;
using everward::simulation::kSaveFormatVersion;
using everward::simulation::make_unknown_target_knowledge;
using everward::simulation::migrate_save_json_to_current;
using everward::simulation::reconstruct_region_entities;
using everward::simulation::SimulationCore;
using everward::simulation::SoftwarePolicy;
using everward::simulation::SoftwarePolicyRule;
using everward::simulation::SphericalPlanetaryBody;
using everward::simulation::StaticSphereBody;
using everward::simulation::Vector3d;
using everward::simulation::capture_probe_save_data;
using everward::simulation::deserialize_save_game;
using everward::simulation::restore_manipulator_rig;
using everward::simulation::restore_probe_runtime;
using everward::simulation::serialize_save_game;

bool nearly_equal(double a, double b, double eps = 1e-9) {
    return std::abs(a - b) <= eps;
}

bool vectors_equal(const Vector3d& a, const Vector3d& b) {
    return nearly_equal(a.x, b.x) && nearly_equal(a.y, b.y) && nearly_equal(a.z, b.z);
}

bool attitudes_equal(const EulerAttitudeDegrees& a, const EulerAttitudeDegrees& b) {
    return nearly_equal(a.yaw, b.yaw) && nearly_equal(a.pitch, b.pitch) && nearly_equal(a.roll, b.roll);
}

DamageAwareProbeRuntime build_representative_runtime() {
    DamageAwareProbeRuntime runtime = DamageAwareProbeRuntime::make_canonical_ev0001();

    runtime.add_static_sphere_body(
        StaticSphereBody{"rock", Vector3d{12.0, 3.0, -1.0}, 1.5, "iron_bearing_silicate_regolith", 40.0});
    runtime.select_target("rock");
    runtime.set_planetary_body(SphericalPlanetaryBody{
        "moon", Vector3d{0.0, 0.0, -500.0}, 80.0, Vector3d{1.0, 0.0, 0.0}, 3.0e5});

    runtime.set_velocity_mps(Vector3d{1.5, -0.5, 0.25});
    runtime.adjust_attitude_degrees(EulerAttitudeDegrees{30.0, 10.0, -15.0});

    runtime.allocate_power(PowerSubsystem::Propulsion, 100.0);
    runtime.allocate_power(PowerSubsystem::Thermal, 50.0);

    runtime.start_scan("rock", 10.0);
    runtime.advance_wall_ticks(2'000'000); // 2 s: scan progresses, energy/thermal integrate.

    runtime.set_subsystem_integrity(PowerSubsystem::Propulsion, 0.7);
    runtime.set_subsystem_integrity(PowerSubsystem::Thermal, 0.4);

    runtime.add_stored_material_kg(12.5, "iron_bearing_silicate_regolith");

    SoftwarePolicy policy;
    policy.id = "basic-survival-test";
    policy.enabled = true;
    SoftwarePolicyRule rule;
    rule.id = "shed-sensors-on-low-energy";
    rule.condition = PolicyConditionKind::EnergyFractionBelow;
    rule.threshold = 0.2;
    rule.action = PolicyActionKind::SetPowerAllocation;
    rule.subsystem = PowerSubsystem::Sensors;
    rule.action_watts = 0.0;
    policy.rules.push_back(rule);
    runtime.install_policy(policy);

    return runtime;
}

void test_round_trip_preserves_full_probe_state() {
    const DamageAwareProbeRuntime original = build_representative_runtime();

    const ProbeSaveData captured = capture_probe_save_data(original);
    const SaveGameV1 save{1, original.tick(), 0, 1, {captured}};
    const std::string json_text = serialize_save_game(save);

    const SaveGameV1 parsed = deserialize_save_game(json_text);
    assert(parsed.save_version == kSaveFormatVersion);
    assert(parsed.simulation_tick == original.tick());
    assert(parsed.probes.size() == 1);

    const DamageAwareProbeRuntime restored = restore_probe_runtime(parsed.probes[0], parsed.simulation_tick);

    const ProbeStateSnapshot& want = original.snapshot();
    const ProbeStateSnapshot& got = restored.snapshot();

    assert(restored.tick() == original.tick());
    assert(got.probe_id == want.probe_id);
    assert(got.generation == want.generation);
    assert(vectors_equal(got.position_m, want.position_m));
    assert(vectors_equal(got.velocity_mps, want.velocity_mps));
    assert(attitudes_equal(got.attitude_degrees, want.attitude_degrees));
    assert(nearly_equal(got.mass_kg, want.mass_kg));
    assert(got.has_contact_history == want.has_contact_history);
    assert(nearly_equal(got.stored_energy_j, want.stored_energy_j));
    assert(nearly_equal(got.energy_capacity_j, want.energy_capacity_j));
    assert(nearly_equal(got.energy_generation_w, want.energy_generation_w));
    assert(got.is_energy_depleted == want.is_energy_depleted);
    assert(nearly_equal(got.temperature_k, want.temperature_k));
    assert(got.is_overheated == want.is_overheated);
    assert(nearly_equal(got.storage_used_kg, want.storage_used_kg));
    assert(nearly_equal(got.storage_capacity_kg, want.storage_capacity_kg));
    assert(got.material_inventory_kg.size() == want.material_inventory_kg.size());
    for (const auto& [material_id, kilograms] : want.material_inventory_kg) {
        assert(got.material_inventory_kg.contains(material_id));
        assert(nearly_equal(got.material_inventory_kg.at(material_id), kilograms));
    }
    // Slice 11 foundation: build_representative_runtime()'s start_scan("rock", 10.0)
    // followed by a 2 s advance already populates target_knowledge for "rock"
    // via observe_active_scan_progress(); round trip must preserve it exactly.
    assert(!want.target_knowledge.empty());
    assert(got.target_knowledge.size() == want.target_knowledge.size());
    for (const auto& [target_id, target_state] : want.target_knowledge) {
        assert(got.target_knowledge.contains(target_id));
        const auto& got_state = got.target_knowledge.at(target_id);
        assert(got_state.target_id == target_state.target_id);
        assert(got_state.level == target_state.level);
        assert(nearly_equal(got_state.passive_observation_s, target_state.passive_observation_s));
        assert(nearly_equal(got_state.active_scan_s, target_state.active_scan_s));
        assert(nearly_equal(got_state.confidence, target_state.confidence));
        assert(nearly_equal(got_state.best_instrument_resolution, target_state.best_instrument_resolution));
        assert(got_state.classification == target_state.classification);
    }
    assert(got.can_scan == want.can_scan);
    assert(got.can_thrust == want.can_thrust);
    assert(got.sensors_operational == want.sensors_operational);
    assert(got.propulsion_operational == want.propulsion_operational);
    assert(got.computation_operational == want.computation_operational);
    assert(got.thermal_operational == want.thermal_operational);
    assert(got.is_scanning == want.is_scanning);
    assert(got.active_scan_target_id == want.active_scan_target_id);
    assert(nearly_equal(got.scan_remaining_s, want.scan_remaining_s));
    assert(nearly_equal(got.power_capacity_w, want.power_capacity_w));
    assert(nearly_equal(got.power_allocated_sensors_w, want.power_allocated_sensors_w));
    assert(nearly_equal(got.power_allocated_propulsion_w, want.power_allocated_propulsion_w));
    assert(nearly_equal(got.power_allocated_computation_w, want.power_allocated_computation_w));
    assert(nearly_equal(got.power_allocated_thermal_w, want.power_allocated_thermal_w));

    const ComponentIntegritySnapshot& want_integrity = original.component_integrity();
    const ComponentIntegritySnapshot& got_integrity = restored.component_integrity();
    assert(nearly_equal(got_integrity.sensors, want_integrity.sensors));
    assert(nearly_equal(got_integrity.propulsion, want_integrity.propulsion));
    assert(nearly_equal(got_integrity.computation, want_integrity.computation));
    assert(nearly_equal(got_integrity.thermal, want_integrity.thermal));

    assert(restored.static_bodies().size() == original.static_bodies().size());
    assert(restored.static_bodies().at(0).body_id == "rock");
    assert(vectors_equal(restored.static_bodies().at(0).center_m, original.static_bodies().at(0).center_m));
    assert(nearly_equal(restored.static_bodies().at(0).radius_m, original.static_bodies().at(0).radius_m));
    assert(restored.static_bodies().at(0).material_id == original.static_bodies().at(0).material_id);
    assert(restored.static_bodies().at(0).material_id == "iron_bearing_silicate_regolith");
    assert(nearly_equal(restored.static_bodies().at(0).sample_mass_kg, original.static_bodies().at(0).sample_mass_kg));
    assert(nearly_equal(restored.static_bodies().at(0).sample_mass_kg, 40.0));

    assert(original.planetary_body().has_value());
    assert(restored.planetary_body().has_value());
    assert(restored.planetary_body()->body_id == original.planetary_body()->body_id);
    assert(vectors_equal(restored.planetary_body()->center_m, original.planetary_body()->center_m));
    assert(nearly_equal(restored.planetary_body()->radius_m, original.planetary_body()->radius_m));
    assert(vectors_equal(restored.planetary_body()->velocity_mps, original.planetary_body()->velocity_mps));
    assert(nearly_equal(
        restored.planetary_body()->gravitational_parameter_m3_s2,
        original.planetary_body()->gravitational_parameter_m3_s2));

    const auto* want_policy = original.active_policy();
    const auto* got_policy = restored.active_policy();
    assert(want_policy != nullptr && got_policy != nullptr);
    assert(got_policy->id == want_policy->id);
    assert(got_policy->enabled == want_policy->enabled);
    assert(got_policy->rules.size() == want_policy->rules.size());
    assert(got_policy->rules.at(0).id == want_policy->rules.at(0).id);
    assert(got_policy->rules.at(0).condition == want_policy->rules.at(0).condition);
    assert(nearly_equal(got_policy->rules.at(0).threshold, want_policy->rules.at(0).threshold));
    assert(got_policy->rules.at(0).action == want_policy->rules.at(0).action);
    assert(got_policy->rules.at(0).subsystem == want_policy->rules.at(0).subsystem);
    assert(nearly_equal(got_policy->rules.at(0).action_watts, want_policy->rules.at(0).action_watts));

    const auto want_selection = original.selected_target_status();
    const auto got_selection = restored.selected_target_status();
    assert(want_selection.has_selection && got_selection.has_selection);
    assert(got_selection.body_id == want_selection.body_id);
}

void test_round_trip_with_no_policy_or_selection() {
    DamageAwareProbeRuntime runtime = DamageAwareProbeRuntime::make_canonical_ev0001();
    runtime.advance_wall_ticks(500'000);

    const ProbeSaveData captured = capture_probe_save_data(runtime);
    assert(!captured.policy.has_value());
    assert(captured.selected_target_id.empty());

    const std::string json_text = serialize_save_game(SaveGameV1{1, runtime.tick(), 0, 1, {captured}});
    const SaveGameV1 parsed = deserialize_save_game(json_text);
    const DamageAwareProbeRuntime restored = restore_probe_runtime(parsed.probes.at(0), parsed.simulation_tick);

    assert(restored.active_policy() == nullptr);
    assert(!restored.selected_target_status().has_selection);
}

JsonValue migrate_fixture_v1_to_v2(const JsonValue& source) {
    JsonValue migrated = source;
    migrated.replace("save_version", JsonValue(static_cast<std::int64_t>(2)));
    migrated.set("migration_fixture_v2", JsonValue("applied"));
    return migrated;
}

JsonValue migrate_fixture_v2_to_v3(const JsonValue& source) {
    JsonValue migrated = source;
    migrated.replace("save_version", JsonValue(static_cast<std::int64_t>(3)));
    migrated.set("migration_fixture_v3", JsonValue("applied"));
    return migrated;
}

JsonValue broken_fixture_migration(const JsonValue& source) {
    JsonValue migrated = source;
    migrated.set("migration_fixture_broken", JsonValue(true));
    return migrated;
}

void test_json_replace_requires_existing_field() {
    JsonValue object = JsonValue::parse(R"({"save_version":1})");
    object.replace("save_version", JsonValue(static_cast<std::int64_t>(2)));
    assert(object.require("save_version").as_int64() == 2);

    bool threw = false;
    try {
        object.replace("missing", JsonValue(true));
    } catch (const std::runtime_error&) {
        threw = true;
    }
    assert(threw);
}

void test_ordered_migration_framework_applies_contiguous_steps() {
    const JsonValue source = JsonValue::parse(
        R"({"save_version":1,"simulation_tick":"0","probes":[]})");

    const SaveMigrationResult migrated = apply_ordered_save_migrations(
        source,
        3,
        {
            SaveMigrationStep{1, 2, &migrate_fixture_v1_to_v2},
            SaveMigrationStep{2, 3, &migrate_fixture_v2_to_v3},
        });

    assert(migrated.source_version == 1);
    assert(migrated.target_version == 3);
    assert((migrated.applied_target_versions == std::vector<int>{2, 3}));

    const JsonValue canonical = JsonValue::parse(migrated.canonical_json);
    assert(canonical.require("save_version").as_int64() == 3);
    assert(canonical.require("migration_fixture_v2").as_string() == "applied");
    assert(canonical.require("migration_fixture_v3").as_string() == "applied");
}

void test_migration_framework_rejects_gap() {
    const JsonValue source = JsonValue::parse(
        R"({"save_version":1,"simulation_tick":"0","probes":[]})");

    bool threw = false;
    try {
        (void)apply_ordered_save_migrations(
            source,
            3,
            {SaveMigrationStep{2, 3, &migrate_fixture_v2_to_v3}});
    } catch (const std::runtime_error&) {
        threw = true;
    }
    assert(threw);
}

void test_migration_framework_rejects_duplicate_source_version() {
    const JsonValue source = JsonValue::parse(
        R"({"save_version":1,"simulation_tick":"0","probes":[]})");

    bool threw = false;
    try {
        (void)apply_ordered_save_migrations(
            source,
            2,
            {
                SaveMigrationStep{1, 2, &migrate_fixture_v1_to_v2},
                SaveMigrationStep{1, 2, &migrate_fixture_v1_to_v2},
            });
    } catch (const std::runtime_error&) {
        threw = true;
    }
    assert(threw);
}

void test_migration_framework_rejects_noncontiguous_registration() {
    const JsonValue source = JsonValue::parse(
        R"({"save_version":1,"simulation_tick":"0","probes":[]})");

    bool threw = false;
    try {
        (void)apply_ordered_save_migrations(
            source,
            3,
            {SaveMigrationStep{1, 3, &migrate_fixture_v1_to_v2}});
    } catch (const std::runtime_error&) {
        threw = true;
    }
    assert(threw);
}

void test_migration_framework_validates_transform_target_version() {
    const JsonValue source = JsonValue::parse(
        R"({"save_version":1,"simulation_tick":"0","probes":[]})");

    bool threw = false;
    try {
        (void)apply_ordered_save_migrations(
            source,
            2,
            {SaveMigrationStep{1, 2, &broken_fixture_migration}});
    } catch (const std::runtime_error&) {
        threw = true;
    }
    assert(threw);
}

void test_migration_framework_rejects_backward_migration() {
    const JsonValue source = JsonValue::parse(
        R"({"save_version":2,"simulation_tick":"0","probes":[]})");

    bool threw = false;
    try {
        (void)apply_ordered_save_migrations(source, 1, {});
    } catch (const std::runtime_error&) {
        threw = true;
    }
    assert(threw);
}

void test_current_save_migration_boundary_is_deterministic_noop() {
    const ProbeSaveData data = capture_probe_save_data(DamageAwareProbeRuntime::make_canonical_ev0001());
    const std::string json_text = serialize_save_game(SaveGameV1{kSaveFormatVersion, 42, 0, 1, {data}});

    const SaveMigrationResult migrated = migrate_save_json_to_current(json_text);
    assert(migrated.source_version == kSaveFormatVersion);
    assert(migrated.target_version == kSaveFormatVersion);
    assert(migrated.applied_target_versions.empty());

    const SaveGameV1 parsed = deserialize_save_game(migrated.canonical_json);
    assert(parsed.save_version == kSaveFormatVersion);
    assert(parsed.simulation_tick == 42);
    assert(parsed.probes.size() == 1);
}

void test_legacy_save_without_registered_migration_fails_closed() {
    const std::string legacy_save = R"({"save_version": 0, "simulation_tick": "0", "probes": []})";
    bool threw = false;
    try {
        (void)migrate_save_json_to_current(legacy_save);
    } catch (const std::runtime_error&) {
        threw = true;
    }
    assert(threw);
}

void test_unsupported_save_version_fails_closed() {
    const std::string future_save =
        R"({"save_version": )" + std::to_string(kSaveFormatVersion + 1) + R"(, "simulation_tick": 0, "probes": []})";
    bool threw = false;
    try {
        (void)deserialize_save_game(future_save);
    } catch (const std::runtime_error&) {
        threw = true;
    }
    assert(threw);
}

void test_missing_required_field_fails_closed() {
    const std::string missing_tick = R"({"save_version": 1, "probes": []})";
    bool threw = false;
    try {
        (void)deserialize_save_game(missing_tick);
    } catch (const std::runtime_error&) {
        threw = true;
    }
    assert(threw);
}

void test_malformed_json_fails_closed() {
    bool threw_unterminated = false;
    try {
        (void)JsonValue::parse("{\"save_version\": 1,");
    } catch (const std::runtime_error&) {
        threw_unterminated = true;
    }
    assert(threw_unterminated);

    bool threw_trailing = false;
    try {
        (void)JsonValue::parse("{}garbage");
    } catch (const std::runtime_error&) {
        threw_trailing = true;
    }
    assert(threw_trailing);
}

void test_large_tick_values_round_trip_losslessly() {
    // 2^53 + 1: the first positive integer a double cannot represent
    // exactly. Ticks are a microsecond-resolution int64 counter, so a
    // sufficiently long-running campaign can reach this range; the save
    // format must not silently round it to a neighboring even value.
    constexpr std::int64_t kLargeTick = 9'007'199'254'740'993LL;

    ProbeSaveData data = capture_probe_save_data(DamageAwareProbeRuntime::make_canonical_ev0001());
    data.probe.has_contact_history = true;
    data.probe.last_contact_body_id = "far-future-contact";
    data.probe.last_contact_point_m = Vector3d{1.0, 2.0, 3.0};
    data.probe.last_contact_surface_normal = Vector3d{0.0, 0.0, 1.0};
    data.probe.last_contact_relative_velocity_mps = Vector3d{0.1, 0.0, 0.0};
    data.probe.last_contact_normal_speed_mps = 0.1;
    data.probe.last_contact_tick = kLargeTick;

    const std::string json_text = serialize_save_game(SaveGameV1{1, kLargeTick, 0, 1, {data}});
    const SaveGameV1 parsed = deserialize_save_game(json_text);
    assert(parsed.simulation_tick == kLargeTick);
    assert(parsed.probes.at(0).probe.last_contact_tick == kLargeTick);

    const DamageAwareProbeRuntime restored = restore_probe_runtime(parsed.probes.at(0), parsed.simulation_tick);
    assert(restored.tick() == kLargeTick);
    assert(restored.snapshot().last_contact_tick == kLargeTick);
}

void test_generation_out_of_range_fails_closed() {
    const ProbeSaveData data = capture_probe_save_data(DamageAwareProbeRuntime::make_canonical_ev0001());
    std::string json_text = serialize_save_game(SaveGameV1{1, 0, 0, 1, {data}});

    const std::string needle = "\"generation\": 1";
    const std::size_t pos = json_text.find(needle);
    assert(pos != std::string::npos);
    json_text.replace(pos, needle.size(), "\"generation\": -1");

    bool threw = false;
    try {
        (void)deserialize_save_game(json_text);
    } catch (const std::runtime_error&) {
        threw = true;
    }
    assert(threw);
}

void test_restored_contact_history_is_not_reassessed() {
    // Reproduces a real damaging contact (well above the 25 kJ light-impact
    // threshold at the canonical 2500 kg mass) via saved state, rather than
    // through the live collision solver, since this is a save/load-only
    // scenario: after loading, the persisted contact must already read as
    // assessed so it is not charged against integrity a second time.
    ProbeSaveData data = capture_probe_save_data(DamageAwareProbeRuntime::make_canonical_ev0001());
    data.probe.has_contact_history = true;
    data.probe.last_contact_body_id = "asteroid";
    data.probe.last_contact_point_m = Vector3d{5.0, 0.0, 0.0};
    data.probe.last_contact_surface_normal = Vector3d{1.0, 0.0, 0.0};
    data.probe.last_contact_relative_velocity_mps = Vector3d{-10.0, 0.0, 0.0};
    data.probe.last_contact_normal_speed_mps = 10.0;
    data.probe.last_contact_tick = 500;
    data.integrity = ComponentIntegritySnapshot{0.8, 0.8, 0.8, 0.8};

    DamageAwareProbeRuntime restored = restore_probe_runtime(data, 500);
    assert(nearly_equal(restored.component_integrity().sensors, 0.8));
    assert(nearly_equal(restored.component_integrity().propulsion, 0.8));
    assert(nearly_equal(restored.component_integrity().computation, 0.8));
    assert(nearly_equal(restored.component_integrity().thermal, 0.8));

    restored.advance_wall_ticks(0);

    // If the assessment watermark were not restored, whichever subsystem
    // the contact normal maps to would have dropped below 0.8 here.
    assert(nearly_equal(restored.component_integrity().sensors, 0.8));
    assert(nearly_equal(restored.component_integrity().propulsion, 0.8));
    assert(nearly_equal(restored.component_integrity().computation, 0.8));
    assert(nearly_equal(restored.component_integrity().thermal, 0.8));
    assert(restored.last_impact().has_value() == false);
}

void test_manipulator_arm_state_round_trips() {
    DamageAwareProbeRuntime runtime = DamageAwareProbeRuntime::make_canonical_ev0001();

    ManipulatorRig rig;
    rig.begin_deploy(ManipulatorArmId::Port);
    rig.advance(ManipulatorRig::kDeployStowDurationS);
    rig.command_joint_target_degrees(ManipulatorArmId::Port, everward::simulation::ManipulatorJoint::Elbow, 45.0);
    rig.advance(1.0);
    rig.attach_tool(ManipulatorArmId::Port);
    rig.begin_grasp(ManipulatorArmId::Port, "rock");

    const ProbeSaveData data = capture_probe_save_data(runtime, rig);
    const std::string json_text = serialize_save_game(SaveGameV1{1, runtime.tick(), 0, 1, {data}});
    const SaveGameV1 parsed = deserialize_save_game(json_text);

    const ManipulatorRig restored_rig = restore_manipulator_rig(parsed.probes.at(0));
    const auto& port = restored_rig.arm(ManipulatorArmId::Port);
    assert(port.is_deployed);
    assert(!port.is_deploying && !port.is_stowing);
    assert(nearly_equal(port.deployment_fraction, 1.0));
    assert(port.tool_attached);
    assert(port.grasped_target_body_id == "rock");
    assert(nearly_equal(port.angles.elbow_degrees, rig.arm(ManipulatorArmId::Port).angles.elbow_degrees));

    const auto& starboard = restored_rig.arm(ManipulatorArmId::Starboard);
    assert(!starboard.is_deployed);
    assert(nearly_equal(starboard.deployment_fraction, 0.0));
    assert(!starboard.tool_attached);
    assert(starboard.grasped_target_body_id.empty());
}

void test_manipulator_arm_out_of_range_angle_fails_closed() {
    const ProbeSaveData data = capture_probe_save_data(DamageAwareProbeRuntime::make_canonical_ev0001());
    std::string json_text = serialize_save_game(SaveGameV1{1, 0, 0, 1, {data}});

    const std::string needle = "\"shoulder_degrees\": 0";
    const std::size_t pos = json_text.find(needle);
    assert(pos != std::string::npos);
    json_text.replace(pos, needle.size(), "\"shoulder_degrees\": 999");

    const SaveGameV1 parsed = deserialize_save_game(json_text);
    bool threw = false;
    try {
        (void)restore_manipulator_rig(parsed.probes.at(0));
    } catch (const std::invalid_argument&) {
        threw = true;
    }
    assert(threw);
}

void test_restore_rejects_inconsistent_snapshot() {
    ProbeStateSnapshot bad_mass = DamageAwareProbeRuntime::make_canonical_ev0001().snapshot();
    bad_mass.mass_kg = -1.0;
    bool threw_mass = false;
    try {
        (void)SimulationCore::restore_from_snapshot(bad_mass, 0);
    } catch (const std::invalid_argument&) {
        threw_mass = true;
    }
    assert(threw_mass);

    ProbeStateSnapshot bad_energy_generation = DamageAwareProbeRuntime::make_canonical_ev0001().snapshot();
    bad_energy_generation.energy_generation_w = -1.0;
    bool threw_energy_generation = false;
    try {
        (void)SimulationCore::restore_from_snapshot(bad_energy_generation, 0);
    } catch (const std::invalid_argument&) {
        threw_energy_generation = true;
    }
    assert(threw_energy_generation);

    ProbeStateSnapshot bad_thermal_capacity = DamageAwareProbeRuntime::make_canonical_ev0001().snapshot();
    bad_thermal_capacity.thermal_capacity_j_per_k = 0.0;
    bool threw_thermal_capacity = false;
    try {
        (void)SimulationCore::restore_from_snapshot(bad_thermal_capacity, 0);
    } catch (const std::invalid_argument&) {
        threw_thermal_capacity = true;
    }
    assert(threw_thermal_capacity);

    ProbeStateSnapshot bad_cooling = DamageAwareProbeRuntime::make_canonical_ev0001().snapshot();
    bad_cooling.passive_cooling_w_per_k = -1.0;
    bool threw_cooling = false;
    try {
        (void)SimulationCore::restore_from_snapshot(bad_cooling, 0);
    } catch (const std::invalid_argument&) {
        threw_cooling = true;
    }
    assert(threw_cooling);

    ProbeStateSnapshot bad_max_temperature = DamageAwareProbeRuntime::make_canonical_ev0001().snapshot();
    bad_max_temperature.max_operating_temperature_k = 0.0;
    bool threw_max_temperature = false;
    try {
        (void)SimulationCore::restore_from_snapshot(bad_max_temperature, 0);
    } catch (const std::invalid_argument&) {
        threw_max_temperature = true;
    }
    assert(threw_max_temperature);

    ProbeStateSnapshot bad_scan = DamageAwareProbeRuntime::make_canonical_ev0001().snapshot();
    bad_scan.is_scanning = true;
    bad_scan.active_scan_target_id.clear();
    bool threw_scan = false;
    try {
        (void)SimulationCore::restore_from_snapshot(bad_scan, 0);
    } catch (const std::invalid_argument&) {
        threw_scan = true;
    }
    assert(threw_scan);

    bool threw_negative_tick = false;
    try {
        (void)SimulationCore::restore_from_snapshot(
            DamageAwareProbeRuntime::make_canonical_ev0001().snapshot(), -1);
    } catch (const std::invalid_argument&) {
        threw_negative_tick = true;
    }
    assert(threw_negative_tick);

    ProbeStateSnapshot bad_inventory_sum = DamageAwareProbeRuntime::make_canonical_ev0001().snapshot();
    bad_inventory_sum.storage_used_kg = 10.0;
    bad_inventory_sum.material_inventory_kg["raw_regolith"] = 4.0;
    bool threw_inventory_sum = false;
    try {
        (void)SimulationCore::restore_from_snapshot(bad_inventory_sum, 0);
    } catch (const std::invalid_argument&) {
        threw_inventory_sum = true;
    }
    assert(threw_inventory_sum);

    ProbeStateSnapshot bad_inventory_entry = DamageAwareProbeRuntime::make_canonical_ev0001().snapshot();
    bad_inventory_entry.storage_used_kg = 10.0;
    bad_inventory_entry.material_inventory_kg[""] = 10.0;
    bool threw_inventory_entry = false;
    try {
        (void)SimulationCore::restore_from_snapshot(bad_inventory_entry, 0);
    } catch (const std::invalid_argument&) {
        threw_inventory_entry = true;
    }
    assert(threw_inventory_entry);

    ProbeStateSnapshot bad_knowledge_key = DamageAwareProbeRuntime::make_canonical_ev0001().snapshot();
    bad_knowledge_key.target_knowledge["rock"] =
        everward::simulation::make_unknown_target_knowledge("a-different-id");
    bool threw_knowledge_key = false;
    try {
        (void)SimulationCore::restore_from_snapshot(bad_knowledge_key, 0);
    } catch (const std::invalid_argument&) {
        threw_knowledge_key = true;
    }
    assert(threw_knowledge_key);

    ProbeStateSnapshot bad_knowledge_confidence = DamageAwareProbeRuntime::make_canonical_ev0001().snapshot();
    {
        auto rock_knowledge = everward::simulation::make_unknown_target_knowledge("rock");
        rock_knowledge.confidence = 1.5;
        bad_knowledge_confidence.target_knowledge["rock"] = rock_knowledge;
    }
    bool threw_knowledge_confidence = false;
    try {
        (void)SimulationCore::restore_from_snapshot(bad_knowledge_confidence, 0);
    } catch (const std::invalid_argument&) {
        threw_knowledge_confidence = true;
    }
    assert(threw_knowledge_confidence);
}

void test_legacy_save_without_material_inventory_infers_single_entry() {
    using everward::simulation::detail::probe_state_from_json;
    using everward::simulation::detail::probe_state_to_json;

    DamageAwareProbeRuntime runtime = DamageAwareProbeRuntime::make_canonical_ev0001();
    runtime.add_stored_material_kg(30.0, "iron_bearing_silicate_regolith");

    JsonValue full = probe_state_to_json(runtime.snapshot());
    JsonValue without_inventory = JsonValue::make_object();
    for (const auto& [key, field] : full.as_object()) {
        if (key != "material_inventory_kg") {
            without_inventory.set(key, field);
        }
    }

    const ProbeStateSnapshot restored = probe_state_from_json(without_inventory);
    assert(restored.material_inventory_kg.size() == 1);
    assert(restored.material_inventory_kg.contains("raw_regolith"));
    assert(nearly_equal(restored.material_inventory_kg.at("raw_regolith"), 30.0));

    // restore_from_snapshot must accept the inferred breakdown: the whole
    // point of inferring it during deserialization is to keep the
    // sum-must-equal-storage_used_kg invariant satisfied for a pre-existing
    // save without a schema migration.
    (void)SimulationCore::restore_from_snapshot(restored, 0);

    // A legacy save with nothing stored infers an empty breakdown rather than
    // a spurious zero-kilogram entry.
    JsonValue empty_full = probe_state_to_json(DamageAwareProbeRuntime::make_canonical_ev0001().snapshot());
    JsonValue empty_without_inventory = JsonValue::make_object();
    for (const auto& [key, field] : empty_full.as_object()) {
        if (key != "material_inventory_kg") {
            empty_without_inventory.set(key, field);
        }
    }
    const ProbeStateSnapshot restored_empty = probe_state_from_json(empty_without_inventory);
    assert(restored_empty.material_inventory_kg.empty());
}

void test_legacy_save_without_planetary_body_field_infers_no_body() {
    using everward::simulation::probe_save_data_from_json;
    using everward::simulation::probe_save_data_to_json;

    const ProbeSaveData data =
        capture_probe_save_data(DamageAwareProbeRuntime::make_canonical_ev0001());
    assert(!data.planetary_body.has_value());

    const JsonValue full = probe_save_data_to_json(data);
    assert(full.require("planetary_body").is_null());

    // This build's own writer always emits the key (null when absent); a
    // save missing the key entirely (captured before this field existed)
    // must round-trip identically rather than throwing on a missing field.
    JsonValue without_field = JsonValue::make_object();
    for (const auto& [key, field] : full.as_object()) {
        if (key != "planetary_body") {
            without_field.set(key, field);
        }
    }

    const ProbeSaveData restored_from_missing_key = probe_save_data_from_json(without_field);
    assert(!restored_from_missing_key.planetary_body.has_value());

    const ProbeSaveData restored_from_null = probe_save_data_from_json(full);
    assert(!restored_from_null.planetary_body.has_value());
}

void test_restoration_objective_cycle_round_trips_losslessly() {
    using everward::simulation::RestorationObjectiveCycle;
    using everward::simulation::RestorationObjectiveCycleState;
    using everward::simulation::trigger_next_restoration_cycle;

    DamageAwareProbeRuntime runtime = DamageAwareProbeRuntime::make_canonical_ev0001();

    RestorationObjectiveCycle cycle;
    assert(trigger_next_restoration_cycle(cycle));
    runtime.set_subsystem_integrity(PowerSubsystem::Propulsion, 0.4);
    everward::simulation::advance_restoration_cycle(cycle, runtime);
    runtime.set_subsystem_integrity(PowerSubsystem::Propulsion, 1.0);
    everward::simulation::advance_restoration_cycle(cycle, runtime);
    assert(cycle.state == RestorationObjectiveCycleState::Completed);
    assert(cycle.completed_cycles == 1);
    // A second, still-open cycle: triggered but not yet completed, so its
    // damage-observed latch is captured too.
    assert(trigger_next_restoration_cycle(cycle));
    runtime.set_subsystem_integrity(PowerSubsystem::Sensors, 0.6);
    everward::simulation::advance_restoration_cycle(cycle, runtime);
    assert(cycle.state == RestorationObjectiveCycleState::Active);
    assert(cycle.damage_observed_this_cycle);

    const ProbeSaveData captured = capture_probe_save_data(runtime, ManipulatorRig{}, cycle);
    const std::string json_text = serialize_save_game(SaveGameV1{1, runtime.tick(), 0, 1, {captured}});
    const SaveGameV1 parsed = deserialize_save_game(json_text);

    const RestorationObjectiveCycle& restored = parsed.probes.at(0).restoration_objective_cycle;
    assert(restored.state == cycle.state);
    assert(restored.completed_cycles == cycle.completed_cycles);
    assert(restored.damage_observed_this_cycle == cycle.damage_observed_this_cycle);
}

void test_legacy_save_without_restoration_objective_cycle_infers_fresh_idle_cycle() {
    using everward::simulation::RestorationObjectiveCycleState;
    using everward::simulation::probe_save_data_from_json;
    using everward::simulation::probe_save_data_to_json;

    const ProbeSaveData data =
        capture_probe_save_data(DamageAwareProbeRuntime::make_canonical_ev0001());
    assert(data.restoration_objective_cycle.state == RestorationObjectiveCycleState::Idle);
    assert(data.restoration_objective_cycle.completed_cycles == 0);

    const JsonValue full = probe_save_data_to_json(data);
    assert(full.require("restoration_objective_cycle").require("state").as_string() == "idle");

    // A save captured before this field existed must round-trip as a fresh
    // Idle cycle (0 completed) rather than throwing on the missing key.
    JsonValue without_field = JsonValue::make_object();
    for (const auto& [key, field] : full.as_object()) {
        if (key != "restoration_objective_cycle") {
            without_field.set(key, field);
        }
    }

    const ProbeSaveData restored = probe_save_data_from_json(without_field);
    assert(restored.restoration_objective_cycle.state == RestorationObjectiveCycleState::Idle);
    assert(restored.restoration_objective_cycle.completed_cycles == 0);
    assert(!restored.restoration_objective_cycle.damage_observed_this_cycle);
}

void test_restoration_reward_round_trips_losslessly() {
    using everward::simulation::advance_progression_reward;
    using everward::simulation::ProgressionRewardState;
    using everward::simulation::RestorationObjectiveCycle;
    using everward::simulation::RestorationObjectiveCycleState;
    using everward::simulation::trigger_next_restoration_cycle;

    DamageAwareProbeRuntime runtime = DamageAwareProbeRuntime::make_canonical_ev0001();

    RestorationObjectiveCycle cycle;
    assert(trigger_next_restoration_cycle(cycle));
    runtime.set_subsystem_integrity(PowerSubsystem::Propulsion, 0.4);
    everward::simulation::advance_restoration_cycle(cycle, runtime);
    runtime.set_subsystem_integrity(PowerSubsystem::Propulsion, 1.0);
    everward::simulation::advance_restoration_cycle(cycle, runtime);
    assert(cycle.state == RestorationObjectiveCycleState::Completed);
    assert(cycle.completed_cycles == 1);

    ProgressionRewardState reward_state;
    // Review P2: the reward is deposited in the runtime that is saved, not in a detached map,
    // so the persisted counter and the persisted storage describe the same reward.
    const double used_before_kg = runtime.snapshot().storage_used_kg;
    assert(advance_progression_reward(reward_state, cycle, runtime) == 1);
    assert(reward_state.rewarded_cycles == 1);
    assert(runtime.snapshot().storage_used_kg ==
           used_before_kg + everward::simulation::kRestorationRewardKg);

    const ProbeSaveData captured =
        capture_probe_save_data(runtime, ManipulatorRig{}, cycle, reward_state);
    const std::string json_text = serialize_save_game(SaveGameV1{1, runtime.tick(), 0, 1, {captured}});
    const SaveGameV1 parsed = deserialize_save_game(json_text);

    const ProgressionRewardState& restored = parsed.probes.at(0).restoration_reward;
    assert(restored.rewarded_cycles == reward_state.rewarded_cycles);
}

void test_legacy_save_without_restoration_reward_infers_no_reward_paid() {
    using everward::simulation::probe_save_data_from_json;
    using everward::simulation::probe_save_data_to_json;

    const ProbeSaveData data =
        capture_probe_save_data(DamageAwareProbeRuntime::make_canonical_ev0001());
    assert(data.restoration_reward.rewarded_cycles == 0);

    const JsonValue full = probe_save_data_to_json(data);
    assert(full.require("restoration_reward").require("rewarded_cycles").as_int64() == 0);

    // A save captured before this field existed must round-trip as "no
    // reward has ever been paid" rather than throwing on the missing key.
    JsonValue without_field = JsonValue::make_object();
    for (const auto& [key, field] : full.as_object()) {
        if (key != "restoration_reward") {
            without_field.set(key, field);
        }
    }

    const ProbeSaveData restored = probe_save_data_from_json(without_field);
    assert(restored.restoration_reward.rewarded_cycles == 0);
}

void test_material_processing_job_round_trips_losslessly() {
    using everward::simulation::MaterialProcessingJobState;
    using everward::simulation::MaterialProcessingJobStatus;
    using everward::simulation::MaterialProcessingStage;
    using everward::simulation::MaterialProcessingSystem;

    DamageAwareProbeRuntime runtime = DamageAwareProbeRuntime::make_canonical_ev0001();
    const auto recipe = MaterialProcessingSystem::canonical_generation1_recipes()[0];
    runtime.add_stored_material_kg(recipe.input_kg, "raw_regolith");

    MaterialProcessingSystem system;
    system.register_recipe(recipe);
    assert(system.start(recipe.recipe_id, runtime, ManipulatorRig{}).accepted);
    system.advance(runtime, recipe.time_required_s / 2.0);
    assert(system.status().state == MaterialProcessingJobState::Running);

    const ProbeSaveData captured = capture_probe_save_data(
        runtime,
        ManipulatorRig{},
        everward::simulation::RestorationObjectiveCycle{},
        everward::simulation::ProgressionRewardState{},
        system.status());
    const std::string json_text = serialize_save_game(SaveGameV1{1, runtime.tick(), 0, 1, {captured}});
    const SaveGameV1 parsed = deserialize_save_game(json_text);

    const MaterialProcessingJobStatus& restored = parsed.probes.at(0).material_processing_job;
    assert(restored.state == system.status().state);
    assert(restored.recipe_id == system.status().recipe_id);
    assert(restored.stage == MaterialProcessingStage::Processing);
    assert(restored.elapsed_s == system.status().elapsed_s);
    assert(restored.material_consumed_kg == system.status().material_consumed_kg);
    assert(restored.energy_consumed_j == system.status().energy_consumed_j);

    // The restored job resumes and still completes, finishing the recipe's
    // exact total input/output -- the persisted mid-run progress was not
    // lost or double-counted across the save/load boundary.
    MaterialProcessingSystem resumed_system;
    resumed_system.register_recipe(recipe);
    resumed_system.restore_status(restored);
    resumed_system.advance(runtime, recipe.time_required_s / 2.0);
    assert(resumed_system.status().state == MaterialProcessingJobState::Completed);
    assert(runtime.material_inventory_kg().at("structural_alloy") == recipe.output_kg);
}

void test_legacy_save_without_material_processing_job_infers_fresh_idle_job() {
    using everward::simulation::MaterialProcessingJobState;
    using everward::simulation::probe_save_data_from_json;
    using everward::simulation::probe_save_data_to_json;

    const ProbeSaveData data =
        capture_probe_save_data(DamageAwareProbeRuntime::make_canonical_ev0001());
    assert(data.material_processing_job.state == MaterialProcessingJobState::Idle);

    const JsonValue full = probe_save_data_to_json(data);
    assert(full.require("material_processing_job").require("state").as_string() == "idle");

    // A save captured before this field existed must round-trip as a fresh
    // Idle job rather than throwing on the missing key.
    JsonValue without_field = JsonValue::make_object();
    for (const auto& [key, field] : full.as_object()) {
        if (key != "material_processing_job") {
            without_field.set(key, field);
        }
    }

    const ProbeSaveData restored = probe_save_data_from_json(without_field);
    assert(restored.material_processing_job.state == MaterialProcessingJobState::Idle);
    assert(restored.material_processing_job.recipe_id.empty());
}

void test_legacy_save_without_target_knowledge_infers_empty() {
    using everward::simulation::detail::probe_state_from_json;
    using everward::simulation::detail::probe_state_to_json;

    DamageAwareProbeRuntime runtime = DamageAwareProbeRuntime::make_canonical_ev0001();
    runtime.start_scan("rock", 10.0);
    runtime.advance_wall_ticks(1'000'000); // 1 s: target_knowledge["rock"] now populated.
    assert(!runtime.target_knowledge().empty());

    const JsonValue full = probe_state_to_json(runtime.snapshot());
    JsonValue without_knowledge = JsonValue::make_object();
    for (const auto& [key, field] : full.as_object()) {
        if (key != "target_knowledge") {
            without_knowledge.set(key, field);
        }
    }

    // Unlike material_inventory_kg (which must sum to storage_used_kg), an
    // absent target_knowledge field has one unambiguous reading: nothing was
    // ever observed. No inference beyond an empty map is required.
    const ProbeStateSnapshot restored = probe_state_from_json(without_knowledge);
    assert(restored.target_knowledge.empty());
    (void)SimulationCore::restore_from_snapshot(restored, 0);
}

void test_world_identity_round_trips_losslessly() {
    constexpr std::int64_t kSeed = 9'007'199'254'740'993LL;
    const ProbeSaveData data =
        capture_probe_save_data(DamageAwareProbeRuntime::make_canonical_ev0001());
    const SaveGameV1 source{1, 77, kSeed, 3, {data}};

    const SaveGameV1 parsed = deserialize_save_game(serialize_save_game(source));
    assert(parsed.universe_seed == kSeed);
    assert(parsed.generation_algorithm_version == 3);
    assert(parsed.simulation_tick == 77);
}

void test_missing_world_identity_fails_closed() {
    const std::string missing_identity =
        R"({"save_version":1,"simulation_tick":"0","probes":[]})";
    bool threw = false;
    try {
        (void)deserialize_save_game(missing_identity);
    } catch (const std::runtime_error&) {
        threw = true;
    }
    assert(threw);
}

void test_invalid_generation_algorithm_version_fails_closed() {
    const std::string invalid =
        R"({"save_version":1,"simulation_tick":"0","universe_seed":"42","generation_algorithm_version":0,"probes":[]})";

    bool threw = false;
    try {
        (void)deserialize_save_game(invalid);
    } catch (const std::runtime_error&) {
        threw = true;
    }
    assert(threw);
}

void test_duplicate_persisted_probe_ids_fail_closed() {
    ProbeSaveData first =
        capture_probe_save_data(DamageAwareProbeRuntime::make_canonical_ev0001());
    ProbeSaveData duplicate = first;

    const std::string json_text =
        serialize_save_game(SaveGameV1{1, 0, 1234, 1, {first, duplicate}});

    bool threw = false;
    try {
        (void)deserialize_save_game(json_text);
    } catch (const std::runtime_error& error) {
        threw = std::string(error.what()).find("duplicate persisted probe_id") != std::string::npos;
    }
    assert(threw);
}

void test_empty_persisted_probe_id_fails_closed() {
    ProbeSaveData data =
        capture_probe_save_data(DamageAwareProbeRuntime::make_canonical_ev0001());
    data.probe.probe_id.clear();

    const std::string json_text =
        serialize_save_game(SaveGameV1{1, 0, 1234, 1, {data}});

    bool threw = false;
    try {
        (void)deserialize_save_game(json_text);
    } catch (const std::runtime_error& error) {
        threw = std::string(error.what()).find("probe_id must not be empty") != std::string::npos;
    }
    assert(threw);
}

void test_distinct_probe_ids_can_share_one_campaign_save() {
    ProbeSaveData first =
        capture_probe_save_data(DamageAwareProbeRuntime::make_canonical_ev0001());
    ProbeSaveData second = first;
    second.probe.probe_id = "EV-0002";
    second.probe.generation = 2;

    const SaveGameV1 parsed = deserialize_save_game(
        serialize_save_game(SaveGameV1{1, 99, 1234, 1, {first, second}}));

    assert(parsed.probes.size() == 2);
    assert(parsed.probes.at(0).probe.probe_id == "EV-0001");
    assert(parsed.probes.at(1).probe.probe_id == "EV-0002");
}

void test_probe_lineage_records_round_trip() {
    using everward::simulation::ProbeLineageRecord;

    ProbeSaveData first =
        capture_probe_save_data(DamageAwareProbeRuntime::make_canonical_ev0001());
    ProbeSaveData second = first;
    second.probe.probe_id = "EV-0002";
    second.probe.generation = 2;

    SaveGameV1 source{1, 99, 1234, 1, {first, second}};
    source.lineages = {
        {"EV-0001", "prime", "", 1},
        {"EV-0002", "prime", "EV-0001", 2},
    };

    const SaveGameV1 parsed =
        deserialize_save_game(serialize_save_game(source));

    assert(parsed.lineages.size() == 2);
    assert(parsed.lineages.at(0).probe_id == "EV-0001");
    assert(parsed.lineages.at(0).lineage_id == "prime");
    assert(parsed.lineages.at(0).parent_probe_id.empty());
    assert(parsed.lineages.at(0).generation == 1);
    assert(parsed.lineages.at(1).probe_id == "EV-0002");
    assert(parsed.lineages.at(1).parent_probe_id == "EV-0001");
    assert(parsed.lineages.at(1).generation == 2);
}

void test_legacy_save_without_lineages_field_infers_empty() {
    const ProbeSaveData data =
        capture_probe_save_data(DamageAwareProbeRuntime::make_canonical_ev0001());
    const JsonValue full =
        everward::simulation::save_game_to_json(SaveGameV1{kSaveFormatVersion, 0, 1234, 1, {data}});
    assert(full.require("lineages").as_array().empty());

    // This build's own writer always emits the key; a save missing the key
    // entirely (captured before lineage records existed) must still parse
    // rather than throwing on a missing field.
    JsonValue without_field = JsonValue::make_object();
    for (const auto& [key, field] : full.as_object()) {
        if (key != "lineages") {
            without_field.set(key, field);
        }
    }

    const SaveGameV1 parsed = everward::simulation::save_game_from_json(without_field);
    assert(parsed.lineages.empty());
}

void test_legacy_static_body_without_material_id_infers_no_composition() {
    using everward::simulation::detail::static_body_from_json;
    using everward::simulation::detail::static_body_to_json;

    const StaticSphereBody body{"rock", Vector3d{12.0, 3.0, -1.0}, 1.5, "iron_bearing_silicate_regolith"};
    const JsonValue full = static_body_to_json(body);
    assert(full.require("material_id").as_string() == "iron_bearing_silicate_regolith");

    // This build's own writer always emits the key; a save captured before
    // Slice 11's composition classification existed has no entry for it at
    // all, and must read back as "no known composition" (matching a plain
    // reference body that was never given one) rather than throwing on a
    // missing field.
    JsonValue without_field = JsonValue::make_object();
    for (const auto& [key, field] : full.as_object()) {
        if (key != "material_id") {
            without_field.set(key, field);
        }
    }

    const StaticSphereBody restored = static_body_from_json(without_field);
    assert(restored.body_id == "rock");
    assert(restored.material_id.empty());
}

void test_legacy_static_body_without_sample_mass_kg_infers_not_collectible() {
    using everward::simulation::detail::static_body_from_json;
    using everward::simulation::detail::static_body_to_json;

    const StaticSphereBody body{"rock", Vector3d{12.0, 3.0, -1.0}, 1.5, "iron_bearing_silicate_regolith", 40.0};
    const JsonValue full = static_body_to_json(body);
    assert(nearly_equal(full.require("sample_mass_kg").as_double(), 40.0));

    // A save captured before Slice 12's manipulator collection existed has
    // no entry for it at all, and must read back as "not manipulator-
    // collectible" (0.0, matching every pre-existing reference/deposit body)
    // rather than throwing on a missing field.
    JsonValue without_field = JsonValue::make_object();
    for (const auto& [key, field] : full.as_object()) {
        if (key != "sample_mass_kg") {
            without_field.set(key, field);
        }
    }

    const StaticSphereBody restored = static_body_from_json(without_field);
    assert(restored.body_id == "rock");
    assert(nearly_equal(restored.sample_mass_kg, 0.0));
}

void test_static_body_velocity_round_trips_and_legacy_defaults_to_rest() {
    using everward::simulation::detail::static_body_from_json;
    using everward::simulation::detail::static_body_to_json;
    StaticSphereBody body{"rock", Vector3d{1.0, 2.0, 3.0}, 1.5};
    body.velocity_mps = {4.0, -5.0, 0.25};
    const JsonValue full = static_body_to_json(body);
    const StaticSphereBody restored = static_body_from_json(full);
    assert(restored.velocity_mps.x == 4.0 && restored.velocity_mps.y == -5.0 && restored.velocity_mps.z == 0.25);
    JsonValue legacy = JsonValue::make_object();
    for (const auto& [key, field] : full.as_object()) if (key != "velocity_mps") legacy.set(key, field);
    const StaticSphereBody legacy_restored = static_body_from_json(legacy);
    assert(legacy_restored.velocity_mps.x == 0.0 && legacy_restored.velocity_mps.y == 0.0 && legacy_restored.velocity_mps.z == 0.0);
}

void test_lineage_referencing_unpersisted_probe_fails_closed() {
    const ProbeSaveData data =
        capture_probe_save_data(DamageAwareProbeRuntime::make_canonical_ev0001());
    SaveGameV1 source{1, 0, 1234, 1, {data}};
    source.lineages = {{"EV-0002", "prime", "", 1}};

    const std::string json_text = serialize_save_game(source);
    bool threw = false;
    try {
        (void)deserialize_save_game(json_text);
    } catch (const std::runtime_error& error) {
        threw = std::string(error.what()).find("unknown persisted probe_id") != std::string::npos;
    }
    assert(threw);
}

void test_generated_region_round_trips_losslessly() {
    const ProbeSaveData data = capture_probe_save_data(DamageAwareProbeRuntime::make_canonical_ev0001());
    const RegionCoordinate coordinate{4, -9, 12};
    const auto baseline = generate_region_baseline(2024, coordinate, 1);
    assert(baseline.size() >= 2);

    GeneratedRegionRecord region;
    region.coordinate = coordinate;
    region.region_id = derive_region_id(coordinate);
    region.observations.emplace(baseline.at(0).body_id, make_unknown_target_knowledge(baseline.at(0).body_id));
    region.modifications.push_back(RegionEntityModificationRecord{baseline.at(1).body_id, true, std::nullopt});

    SaveGameV1 source{kSaveFormatVersion, 10, 2024, 1, {data}};
    source.generated_regions = {region};

    const SaveGameV1 parsed = deserialize_save_game(serialize_save_game(source));
    assert(parsed.generated_regions.size() == 1);
    const GeneratedRegionRecord& round_tripped = parsed.generated_regions.at(0);
    assert(round_tripped.region_id == region.region_id);
    assert(round_tripped.coordinate.x == coordinate.x);
    assert(round_tripped.coordinate.y == coordinate.y);
    assert(round_tripped.coordinate.z == coordinate.z);
    assert(round_tripped.observations.size() == 1);
    assert(round_tripped.observations.at(baseline.at(0).body_id).target_id == baseline.at(0).body_id);
    assert(round_tripped.modifications.size() == 1);
    assert(round_tripped.modifications.at(0).body_id == baseline.at(1).body_id);
    assert(round_tripped.modifications.at(0).removed);
}

void test_generated_region_does_not_serialize_full_baseline() {
    const ProbeSaveData data = capture_probe_save_data(DamageAwareProbeRuntime::make_canonical_ev0001());
    const RegionCoordinate coordinate{20, 20, 20};
    const auto baseline = generate_region_baseline(31415, coordinate, 1);
    assert(baseline.size() >= 3);

    // Persist only one entity's observation; the rest of the baseline is
    // left entirely unmentioned, matching docs/SAVE_FORMAT.md's "do not
    // store a copy of the entire unmodified generated universe" rule.
    GeneratedRegionRecord region;
    region.coordinate = coordinate;
    region.region_id = derive_region_id(coordinate);
    region.observations.emplace(baseline.at(0).body_id, make_unknown_target_knowledge(baseline.at(0).body_id));

    SaveGameV1 source{kSaveFormatVersion, 0, 31415, 1, {data}};
    source.generated_regions = {region};
    const std::string json_text = serialize_save_game(source);

    // The persisted JSON must not mention any of the other baseline
    // entities' ids -- proving the save carries only the delta, not the
    // full region -- while regeneration from (seed, coordinate,
    // algorithm_version) still recovers every one of them.
    for (std::size_t i = 1; i < baseline.size(); ++i) {
        assert(json_text.find(baseline.at(i).body_id) == std::string::npos);
    }

    const SaveGameV1 parsed = deserialize_save_game(json_text);
    const auto reconstructed = reconstruct_region_entities(31415, 1, parsed.generated_regions.at(0));
    assert(reconstructed.size() == baseline.size());
}

void test_legacy_v1_save_migrates_regions_and_structures_to_v3() {
    // A genuine save captured before issue #270 existed: no
    // "generated_regions" key at all, matching exactly what this build's
    // own pre-#270 writer would have produced.
    const std::string legacy_v1_save =
        R"({"save_version":1,"simulation_tick":"0","universe_seed":"5","generation_algorithm_version":1,"probes":[]})";

    const SaveMigrationResult migrated = migrate_save_json_to_current(legacy_v1_save);
    assert(migrated.source_version == 1);
    assert(migrated.target_version == kSaveFormatVersion);
    assert((migrated.applied_target_versions == std::vector<int>{2, 3}));

    const SaveGameV1 parsed = deserialize_save_game(legacy_v1_save);
    assert(parsed.save_version == kSaveFormatVersion);
    assert(parsed.generated_regions.empty());
}

void test_generated_regions_field_required_at_current_version() {
    const std::string missing_field = R"({"save_version":)" + std::to_string(kSaveFormatVersion) +
        R"(,"simulation_tick":"0","universe_seed":"1","generation_algorithm_version":1,"probes":[],"lineages":[]})";

    bool threw = false;
    try {
        (void)deserialize_save_game(missing_field);
    } catch (const std::runtime_error& error) {
        threw = std::string(error.what()).find("missing required field: generated_regions") != std::string::npos;
    }
    assert(threw);
}

void test_generated_region_id_mismatched_with_coordinate_fails_closed() {
    const ProbeSaveData data = capture_probe_save_data(DamageAwareProbeRuntime::make_canonical_ev0001());
    GeneratedRegionRecord region;
    region.coordinate = RegionCoordinate{1, 1, 1};
    region.region_id = derive_region_id(RegionCoordinate{2, 2, 2}); // Deliberately wrong.

    SaveGameV1 source{kSaveFormatVersion, 0, 1, 1, {data}};
    source.generated_regions = {region};

    bool threw = false;
    try {
        (void)deserialize_save_game(serialize_save_game(source));
    } catch (const std::runtime_error& error) {
        threw = std::string(error.what()).find("does not match its own coordinate") != std::string::npos;
    }
    assert(threw);
}

void test_generated_region_unknown_modification_entity_fails_closed() {
    const ProbeSaveData data = capture_probe_save_data(DamageAwareProbeRuntime::make_canonical_ev0001());
    const RegionCoordinate coordinate{30, 30, 30};
    GeneratedRegionRecord region;
    region.coordinate = coordinate;
    region.region_id = derive_region_id(coordinate);
    region.modifications.push_back(RegionEntityModificationRecord{"fabricated-body-id", true, std::nullopt});

    SaveGameV1 source{kSaveFormatVersion, 0, 1, 1, {data}};
    source.generated_regions = {region};

    bool threw = false;
    try {
        (void)deserialize_save_game(serialize_save_game(source));
    } catch (const std::runtime_error& error) {
        threw = std::string(error.what()).find("entity generation would never produce") != std::string::npos;
    }
    assert(threw);
}

void test_completed_scan_receipt_and_archived_knowledge_survive_round_trip() {
    DamageAwareProbeRuntime runtime = DamageAwareProbeRuntime::make_canonical_ev0001();
    runtime.add_static_sphere_body(
        StaticSphereBody{"bootstrap", Vector3d{12.0, 3.0, -1.0}, 1.5, "regolith", 0.0});
    runtime.add_static_sphere_body(
        StaticSphereBody{"collected_sample", Vector3d{18.0, 4.0, -1.0}, 1.0, "iron", 1.0});
    runtime.start_scan("bootstrap", 0.25);
    runtime.advance_wall_ticks(500'000);
    runtime.start_scan("collected_sample", 0.25);
    runtime.advance_wall_ticks(500'000);
    const auto Observed = runtime.target_knowledge_state("collected_sample");
    assert(Observed.has_value() &&
           Observed->level != everward::simulation::KnowledgeLevel::Unknown);
    runtime.remove_static_sphere_body("collected_sample");
    assert(runtime.target_knowledge_state("collected_sample").has_value());

    ProbeSaveData captured = capture_probe_save_data(runtime);
    captured.last_completed_scan_target_id = "collected_sample";
    captured.bootstrap_resource_surveyed = true;
    SaveGameV1 save{kSaveFormatVersion, runtime.tick(), 0, 1, {captured}};
    const SaveGameV1 parsed = deserialize_save_game(serialize_save_game(save));
    const ProbeSaveData& Loaded = parsed.probes.at(0);
    assert(Loaded.last_completed_scan_target_id == "collected_sample");
    assert(Loaded.bootstrap_resource_surveyed);
    assert(everward::simulation::validated_completed_scan_receipt_target_id(Loaded) ==
           "collected_sample");

    // An unknown bookmark is ignored, not allowed to impersonate a science
    // discovery or replace an otherwise valid one. A removed *known* body
    // remains an allowable historical target.
    ProbeSaveData Invalid = Loaded;
    Invalid.last_completed_scan_target_id = "never_observed";
    assert(everward::simulation::validated_completed_scan_receipt_target_id(Invalid).empty());
    const DamageAwareProbeRuntime Restored =
        restore_probe_runtime(Loaded, parsed.simulation_tick);
    assert(Restored.target_knowledge_state("collected_sample").has_value());
    // Removed samples remain scientifically discoverable but are still
    // absent from the physical registry after restoring a save.
    bool BodyStillRegistered = false;
    for (const StaticSphereBody& Body : Restored.static_bodies()) {
        BodyStillRegistered |= Body.body_id == "collected_sample";
    }
    assert(!BodyStillRegistered);

    // Earlier version-2 probe records don't have either additive field;
    // absence is NOT evidence of a completed scan or a surveyed deposit.
    const JsonValue CurrentProbe = everward::simulation::probe_save_data_to_json(captured);
    JsonValue OlderProbe = JsonValue::make_object();
    for (const auto& [Key, Value] : CurrentProbe.as_object()) {
        if (Key != "last_completed_scan_target_id" &&
            Key != "bootstrap_resource_surveyed") {
            OlderProbe.set(Key, Value);
        }
    }
    const ProbeSaveData Older = everward::simulation::probe_save_data_from_json(OlderProbe);
    assert(Older.last_completed_scan_target_id.empty());
    assert(!Older.bootstrap_resource_surveyed);
}

void test_storage_shed_and_charted_home_survive_save_and_return() {
    const ProbeSaveData data = capture_probe_save_data(
        DamageAwareProbeRuntime::make_canonical_ev0001());
    constexpr std::int64_t seed = 27590;
    const RegionCoordinate home_coord{7, -2, 5};
    const auto original_baseline = generate_region_baseline(seed, home_coord, 1);
    GeneratedRegionRecord home;
    home.coordinate = home_coord;
    home.region_id = derive_region_id(home_coord);
    // The fully charted minor-body atlas is retained, not regenerated as
    // "unknown" when the player leaves this region and later comes back.
    for (const auto& body : original_baseline) {
        auto knowledge = make_unknown_target_knowledge(body.body_id);
        knowledge.level = everward::simulation::KnowledgeLevel::Characterized;
        knowledge.classification = "spectral-mapped";
        knowledge.active_scan_s = 30.0;
        knowledge.confidence = 0.95;
        knowledge.best_instrument_resolution = 0.9;
        home.observations.emplace(body.body_id, std::move(knowledge));
    }
    RegionStructureRecord shack;
    shack.structure_id = derive_region_structure_id(home_coord, "home-001");
    shack.kind = "storage_shed";
    shack.local_position_m = {12.25, -2.5, 87.0};
    shack.storage_capacity_kg = 220.0;
    shack.stored_material_kg = {
        {"iron_bearing_silicate_regolith", 41.5},
        {"carbonaceous_regolith", 20.0}};
    home.structures.push_back(shack);
    SaveGameV1 campaign{kSaveFormatVersion, 100, seed, 1, {data}};
    campaign.generated_regions.push_back(home);
    const auto saved = serialize_save_game(campaign);
    const SaveGameV1 restored = deserialize_save_game(saved);
    assert(restored.save_version == 3);
    assert(restored.generated_regions.size() == 1);
    const auto& returned_home = restored.generated_regions.front();
    assert(returned_home.coordinate == home_coord);
    assert(returned_home.region_id == home.region_id);
    assert(returned_home.structures.size() == 1);
    const auto& returned_shed = returned_home.structures.front();
    assert(returned_shed.structure_id == shack.structure_id);
    assert(returned_shed.kind == "storage_shed");
    assert(vectors_equal(returned_shed.local_position_m, shack.local_position_m));
    assert(returned_shed.storage_capacity_kg == 220.0);
    assert(returned_shed.stored_material_kg == shack.stored_material_kg);
    assert(returned_home.observations.size() == original_baseline.size());
    const auto chart = chart_generated_region(seed, 1, returned_home);
    assert(chart.known_bodies == original_baseline.size());
    assert(chart.characterized_bodies == original_baseline.size());
    assert(chart.fully_charted());
    const auto regenerated = reconstruct_region_entities(seed, 1, returned_home);
    assert(regenerated.size() == original_baseline.size());
    for (std::size_t i = 0; i < regenerated.size(); ++i) {
        assert(regenerated[i].body_id == original_baseline[i].body_id);
        assert(vectors_equal(regenerated[i].center_m, original_baseline[i].center_m));
    }
    // Travel to a different region, regenerate it, return and reload. The
    // home is saved as player-created world state, not as a random rock.
    const auto away = generate_region_baseline(seed, RegionCoordinate{-20, 5, 1}, 1);
    assert(!away.empty() && away.front().body_id != regenerated.front().body_id);
    const auto twice_restored = deserialize_save_game(serialize_save_game(restored));
    assert(twice_restored.generated_regions.front().structures.front().structure_id == shack.structure_id);
}

void test_v2_save_migrates_prior_regions_without_losing_observations() {
    // Reproduce a genuine v2 representation: a region with observations
    // but no structures property. The migration must keep its observations
    // and generated identity rather than resetting the entire atlas.
    const RegionCoordinate coord{-4, 0, 9};
    const auto baseline = generate_region_baseline(42, coord, 1);
    GeneratedRegionRecord region;
    region.coordinate = coord;
    region.region_id = derive_region_id(coord);
    region.observations.emplace(
        baseline.front().body_id, make_unknown_target_knowledge(baseline.front().body_id));
    SaveGameV1 source{kSaveFormatVersion, 0, 42, 1, {}};
    source.generated_regions = {region};
    JsonValue v2 = everward::simulation::save_game_to_json(source);
    v2.replace("save_version", JsonValue(static_cast<std::int64_t>(2)));
    JsonValue old_regions = JsonValue::make_array();
    for (const auto& current_region : v2.require("generated_regions").as_array()) {
        JsonValue old_region = JsonValue::make_object();
        for (const auto& [key, value] : current_region.as_object()) {
            if (key != "structures") old_region.set(key, value);
        }
        old_regions.push_back(std::move(old_region));
    }
    v2.replace("generated_regions", std::move(old_regions));
    const auto migration = migrate_save_json_to_current(v2.dump());
    assert(migration.source_version == 2);
    assert(migration.target_version == 3);
    assert((migration.applied_target_versions == std::vector<int>{3}));
    const auto restored = deserialize_save_game(v2.dump());
    assert(restored.generated_regions.size() == 1);
    assert(restored.generated_regions.front().region_id == region.region_id);
    assert(restored.generated_regions.front().observations.size() == 1);
    assert(restored.generated_regions.front().structures.empty());
}

void test_current_v3_region_missing_structures_fails_closed() {
    SaveGameV1 source{kSaveFormatVersion, 0, 7, 1, {}};
    GeneratedRegionRecord region;
    region.coordinate = {1, 2, 3};
    region.region_id = derive_region_id(region.coordinate);
    source.generated_regions.push_back(region);
    JsonValue current = everward::simulation::save_game_to_json(source);
    JsonValue damaged_regions = JsonValue::make_array();
    for (const auto& current_region : current.require("generated_regions").as_array()) {
        JsonValue damaged = JsonValue::make_object();
        for (const auto& [key, value] : current_region.as_object()) {
            if (key != "structures") damaged.set(key, value);
        }
        damaged_regions.push_back(std::move(damaged));
    }
    current.replace("generated_regions", std::move(damaged_regions));
    bool rejected = false;
    try { (void)deserialize_save_game(current.dump()); }
    catch (const std::runtime_error& error) {
        rejected = std::string(error.what()).find("missing required field: structures") != std::string::npos;
    }
    assert(rejected);
}

} // namespace

int main() {
    test_round_trip_preserves_full_probe_state();
    test_round_trip_with_no_policy_or_selection();
    test_completed_scan_receipt_and_archived_knowledge_survive_round_trip();
    test_json_replace_requires_existing_field();
    test_ordered_migration_framework_applies_contiguous_steps();
    test_migration_framework_rejects_gap();
    test_migration_framework_rejects_duplicate_source_version();
    test_migration_framework_rejects_noncontiguous_registration();
    test_migration_framework_validates_transform_target_version();
    test_migration_framework_rejects_backward_migration();
    test_current_save_migration_boundary_is_deterministic_noop();
    test_legacy_save_without_registered_migration_fails_closed();
    test_unsupported_save_version_fails_closed();
    test_missing_required_field_fails_closed();
    test_malformed_json_fails_closed();
    test_large_tick_values_round_trip_losslessly();
    test_generation_out_of_range_fails_closed();
    test_restored_contact_history_is_not_reassessed();
    test_manipulator_arm_state_round_trips();
    test_manipulator_arm_out_of_range_angle_fails_closed();
    test_restore_rejects_inconsistent_snapshot();
    test_legacy_save_without_material_inventory_infers_single_entry();
    test_legacy_save_without_target_knowledge_infers_empty();
    test_legacy_save_without_planetary_body_field_infers_no_body();
    test_restoration_objective_cycle_round_trips_losslessly();
    test_legacy_save_without_restoration_objective_cycle_infers_fresh_idle_cycle();
    test_restoration_reward_round_trips_losslessly();
    test_legacy_save_without_restoration_reward_infers_no_reward_paid();
    test_material_processing_job_round_trips_losslessly();
    test_legacy_save_without_material_processing_job_infers_fresh_idle_job();
    test_world_identity_round_trips_losslessly();
    test_missing_world_identity_fails_closed();
    test_invalid_generation_algorithm_version_fails_closed();
    test_empty_persisted_probe_id_fails_closed();
    test_duplicate_persisted_probe_ids_fail_closed();
    test_distinct_probe_ids_can_share_one_campaign_save();
    test_probe_lineage_records_round_trip();
    test_legacy_save_without_lineages_field_infers_empty();
    test_legacy_static_body_without_material_id_infers_no_composition();
    test_legacy_static_body_without_sample_mass_kg_infers_not_collectible();
    test_static_body_velocity_round_trips_and_legacy_defaults_to_rest();
    test_lineage_referencing_unpersisted_probe_fails_closed();
    test_generated_region_round_trips_losslessly();
    test_generated_region_does_not_serialize_full_baseline();
    test_legacy_v1_save_migrates_regions_and_structures_to_v3();
    test_generated_regions_field_required_at_current_version();
    test_generated_region_id_mismatched_with_coordinate_fails_closed();
    test_generated_region_unknown_modification_entity_fails_closed();
    test_storage_shed_and_charted_home_survive_save_and_return();
    test_v2_save_migrates_prior_regions_without_losing_observations();
    test_current_v3_region_missing_structures_fails_closed();

    std::puts("save_data_tests: all tests passed");
    return 0;
}
