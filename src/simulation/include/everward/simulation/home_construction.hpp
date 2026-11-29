#pragma once

// First buildable home-site transaction; depends on v3's persisted
// RegionStructureRecord and existing named-material/energy authorities.
// No independent Godot inventory, procedural resampling or free structures.
// Work in progress is intentionally session-only in this initial slice:
// only COMPLETED structures are committed to the campaign save.
#include "everward/simulation/clock.hpp"
#include "everward/simulation/generated_region.hpp"
#include "everward/simulation/impact_damage.hpp"
#include "everward/simulation/manipulator.hpp"
#include "everward/simulation/material_consumption.hpp"

#include <cmath>
#include <cstdint>
#include <limits>
#include <string>
#include <utility>

namespace everward::simulation {

struct HomeActionResult {
    bool accepted{false};
    std::string detail{};
};

class HomeConstructionSystem {
public:
    // Two regolith-to-alloy processing batches supply the first shed's
    // 12 kg structural feedstock; no undefined generic resource token.
    static constexpr double kShedAlloyKg = 12.0;
    static constexpr double kShedEnergyJ = 800'000.0;
    static constexpr double kShedBuildSeconds = 120.0;
    static constexpr std::int64_t kShedBuildTicks = 120 * SimulationClock::TicksPerSecond;
    static constexpr double kShedCapacityKg = 250.0;
    static constexpr double kShedRadiusM = 2.5;
    static constexpr double kMinPlacementRangeM = 6.0;
    static constexpr double kMaxPlacementRangeM = 30.0;
    static constexpr double kInventoryReachM = 8.0;
    static constexpr const char* kRequiredMaterial = "structural_alloy";

    [[nodiscard]] bool building() const noexcept { return active_; }
    [[nodiscard]] std::string pending_structure_id() const { return pending_id_; }

    // IMPORTANT: the current C++ probe position and structure position must
    // be supplied in the same region-local metre frame. The eventual
    // system/planet transforms belong to the navigation/spatial-model
    // integration; never silently compare to an arbitrary Godot camera.
    [[nodiscard]] HomeActionResult start_storage_shed(
            const DamageAwareProbeRuntime& probe,
            const ManipulatorRig& rig,
            const GeneratedRegionRecord& region,
            const RegionCoordinate& active_region,
            std::int64_t universe_seed,
            int generator_version,
            const std::string& persistent_token,
            const Vector3d& local_position_m) {
        if (active_) return {false, "a construction job is already running"};
        if (!(active_region == region.coordinate)) {
            return {false, "cannot build in a region the probe has not entered"};
        }
        validate_generated_regions({region}, universe_seed, generator_version);
        const std::string id = derive_region_structure_id(region.coordinate, persistent_token);
        const auto site = validate_site(probe, rig, region, universe_seed,
            generator_version, id, local_position_m);
        if (!site.accepted) return site;
        if (!plan_material_consumption(probe.material_inventory_kg(),
                kRequiredMaterial, kShedAlloyKg).can_consume) {
            return {false, "insufficient structural_alloy for storage shed"};
        }
        if (probe.snapshot().stored_energy_j + 1e-6 < kShedEnergyJ) {
            return {false, "insufficient stored energy for storage shed"};
        }
        if (probe.tick() > std::numeric_limits<std::int64_t>::max() - kShedBuildTicks) {
            return {false, "construction tick would overflow"};
        }
        active_ = true;
        pending_id_ = id;
        pending_region_id_ = region.region_id;
        pending_position_ = local_position_m;
        started_tick_ = probe.tick();
        return {true, "storage shed construction started"};
    }

    [[nodiscard]] HomeActionResult finish_storage_shed(
            DamageAwareProbeRuntime& probe,
            const ManipulatorRig& rig,
            GeneratedRegionRecord& region,
            const RegionCoordinate& active_region,
            std::int64_t universe_seed,
            int generator_version) {
        if (!active_) return {false, "no construction job in progress"};
        if (!(active_region == region.coordinate)) {
            return {false, "construction cannot finish in another region"};
        }
        if (region.region_id != pending_region_id_ ||
            region.region_id != derive_region_id(region.coordinate)) {
            return {false, "construction must finish in its original region"};
        }
        if (probe.tick() < started_tick_ ||
            probe.tick() - started_tick_ < kShedBuildTicks) {
            return {false, "construction requires 120 seconds of simulation time"};
        }
        // Recheck all live guards AFTER time passes. Another operation may
        // have spent the alloy/energy, the arm may retract or an obstacle
        // may now occupy the site. No resource is debited on any failure.
        validate_generated_regions({region}, universe_seed, generator_version);
        const auto site = validate_site(probe, rig, region, universe_seed,
            generator_version, pending_id_, pending_position_);
        if (!site.accepted) {
            cancel();
            return {false, "construction interrupted: " + site.detail};
        }
        if (!plan_material_consumption(probe.material_inventory_kg(),
                kRequiredMaterial, kShedAlloyKg).can_consume ||
            probe.snapshot().stored_energy_j + 1e-6 < kShedEnergyJ) {
            cancel();
            return {false, "construction interrupted: material or energy shortfall"};
        }
        RegionStructureRecord shed;
        shed.structure_id = pending_id_;
        shed.kind = "storage_shed";
        shed.local_position_m = pending_position_;
        shed.storage_capacity_kg = kShedCapacityKg;
        // Preview validation is BEFORE both resource debits.
        auto preview = region;
        preview.structures.push_back(shed);
        validate_generated_regions({preview}, universe_seed, generator_version);

        probe.consume_stored_material_kg(kRequiredMaterial, kShedAlloyKg);
        probe.consume_stored_energy_j(kShedEnergyJ);
        region.structures.push_back(std::move(shed));
        cancel();
        return {true, "storage shed constructed, with exact saved regional address"};
    }

    void cancel() noexcept {
        active_ = false;
        pending_id_.clear();
        pending_region_id_.clear();
        started_tick_ = 0;
        pending_position_ = {};
    }

    // Transfer from the existing authoritative probe inventory into a
    // persistent home store. No material is conjured or transferred at range.
    [[nodiscard]] static HomeActionResult deposit(
            DamageAwareProbeRuntime& probe, GeneratedRegionRecord& region,
            const RegionCoordinate& active_region,
            const std::string& structure_id, const std::string& material_id,
            double kilograms) {
        if (!(active_region == region.coordinate)) {
            return {false, "cannot remotely access storage in another region"};
        }
        RegionStructureRecord* shed = find_shed(region, structure_id);
        if (shed == nullptr) return {false, "unknown storage shed"};
        const auto check = validate_transfer(probe, *shed, material_id, kilograms);
        if (!check.accepted) return check;
        if (!std::isfinite(shed->storage_capacity_kg) || shed->storage_capacity_kg <= 0.0) {
            return {false, "invalid storage capacity"};
        }
        double total = 0.0;
        for (const auto& [_, amount] : shed->stored_material_kg) {
            if (!std::isfinite(amount) || amount <= 0.0) {
                return {false, "invalid persisted storage inventory"};
            }
            total += amount;
        }
        if (total + kilograms > shed->storage_capacity_kg + 1e-9) {
            return {false, "storage shed is full"};
        }
        if (!plan_material_consumption(probe.material_inventory_kg(),
                material_id, kilograms).can_consume) {
            return {false, "insufficient named material in probe"};
        }
        probe.consume_stored_material_kg(material_id, kilograms);
        shed->stored_material_kg[material_id] += kilograms;
        return {true, "material deposited into home storage"};
    }

    [[nodiscard]] static HomeActionResult withdraw(
            DamageAwareProbeRuntime& probe, GeneratedRegionRecord& region,
            const RegionCoordinate& active_region,
            const std::string& structure_id, const std::string& material_id,
            double kilograms) {
        if (!(active_region == region.coordinate)) {
            return {false, "cannot remotely access storage in another region"};
        }
        RegionStructureRecord* shed = find_shed(region, structure_id);
        if (shed == nullptr) return {false, "unknown storage shed"};
        const auto check = validate_transfer(probe, *shed, material_id, kilograms);
        if (!check.accepted) return check;
        const auto it = shed->stored_material_kg.find(material_id);
        if (it == shed->stored_material_kg.end() || !std::isfinite(it->second) ||
            it->second <= 0.0 || it->second + 1e-9 < kilograms) {
            return {false, "insufficient named material in storage shed"};
        }
        if (probe.snapshot().storage_used_kg + kilograms >
                probe.snapshot().storage_capacity_kg + 1e-9) {
            return {false, "probe cargo is full"};
        }
        probe.add_stored_material_kg(kilograms, material_id);
        it->second -= kilograms;
        if (it->second <= 1e-9) shed->stored_material_kg.erase(it);
        return {true, "material withdrawn from home storage"};
    }

private:
    [[nodiscard]] static bool finite(const Vector3d& v) {
        return std::isfinite(v.x) && std::isfinite(v.y) && std::isfinite(v.z);
    }
    [[nodiscard]] static double distance(const Vector3d& a, const Vector3d& b) {
        return std::hypot(std::hypot(a.x - b.x, a.y - b.y), a.z - b.z);
    }
    [[nodiscard]] static bool arm_ready(const ManipulatorRig& rig) {
        for (const auto id : {ManipulatorArmId::Port, ManipulatorArmId::Starboard}) {
            const auto& arm = rig.arm(id);
            if (arm.is_deployed && !arm.is_deploying &&
                !arm.is_stowing && arm.tool_attached) return true;
        }
        return false;
    }
    [[nodiscard]] static HomeActionResult validate_site(
            const DamageAwareProbeRuntime& probe, const ManipulatorRig& rig,
            const GeneratedRegionRecord& region,
            std::int64_t seed, int version, const std::string& id,
            const Vector3d& position) {
        if (!finite(position) || !finite(probe.snapshot().position_m)) {
            return {false, "construction positions must be finite"};
        }
        const double reach = distance(position, probe.snapshot().position_m);
        if (reach < kMinPlacementRangeM || reach > kMaxPlacementRangeM) {
            return {false, "storage shed must be placed 6 to 30 metres from probe"};
        }
        if (!arm_ready(rig)) {
            return {false, "deploy a manipulator arm and attach a tool"};
        }
        for (const auto& existing : region.structures) {
            if (existing.structure_id == id) {
                return {false, "storage shed ID already exists"};
            }
            if (distance(existing.local_position_m, position) < 2.0 * kShedRadiusM) {
                return {false, "construction overlaps another structure"};
            }
        }
        // Respect already-mined/removed rocks: only currently reconstructed
        // physical bodies obstruct a site, not the immutable baseline.
        for (const auto& rock : reconstruct_region_entities(seed, version, region)) {
            if (distance(rock.center_m, position) < rock.radius_m + kShedRadiusM) {
                return {false, "construction overlaps generated physical body"};
            }
        }
        return {true, "site validated"};
    }

    [[nodiscard]] static RegionStructureRecord* find_shed(
            GeneratedRegionRecord& region, const std::string& id) {
        for (auto& structure : region.structures) {
            if (structure.structure_id == id && structure.kind == "storage_shed") return &structure;
        }
        return nullptr;
    }

    [[nodiscard]] static HomeActionResult validate_transfer(
            const DamageAwareProbeRuntime& probe,
            const RegionStructureRecord& shed,
            const std::string& material_id, double kg) {
        if (material_id.empty() || !std::isfinite(kg) || kg <= 0.0) {
            return {false, "transfer requires a named positive finite material mass"};
        }
        if (!finite(probe.snapshot().position_m) || !finite(shed.local_position_m) ||
            distance(probe.snapshot().position_m, shed.local_position_m) > kInventoryReachM) {
            return {false, "approach the storage shed before transferring cargo"};
        }
        return {true, "transfer eligible"};
    }

    bool active_{false};
    std::string pending_id_{};
    std::string pending_region_id_{};
    Vector3d pending_position_{};
    std::int64_t started_tick_{0};
};

} // namespace everward::simulation
