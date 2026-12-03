#pragma once

#include "everward/simulation/impact_damage.hpp"
#include "everward/simulation/manipulator.hpp"
#include "everward/simulation/thermal_research.hpp"
#include "everward/simulation/phase_research.hpp"

#include <cmath>
#include <map>
#include <optional>
#include <stdexcept>
#include <string>
#include <utility>
#include <vector>

namespace everward::simulation {

// Trusted world-generation/collection input. Inventory IDs must be unique opaque
// lot IDs; no material name, composition, or fracture threshold is returned to
// the player. Registration is metadata only, never a source of inventory mass.
struct PrimitiveSampleProfile {
    std::string lot_id;
    std::string fragments_lot_id;
    std::string appearance;
    double fracture_force_n{};
    bool crush_supported{true};
    std::optional<double> electrical_resistance_ohm;
    std::optional<int> heat_capacity_j_kg_k;
};

enum class PrimitiveTest { Inspect, Crush, Electrical, Thermal };
enum class PrimitiveOutcome { Observed, Fractured, NoFracture };

// Trusted hardware/placement readback, not player-provided parameters.
// The adapter must establish visibility or a sample held in the test fixture;
// deployment alone does not establish contact or actual calibrated force.
struct PrimitiveTestEquipment {
    bool visible_in_optics{};
    bool secured_in_crusher{};
    double crusher_force_n{};
    bool electrical_contacts_engaged{};
    bool thermal_fixture_engaged{};
};

struct PrimitiveObservation {
    std::string lot_id;
    PrimitiveTest test{};
    PrimitiveOutcome outcome{};
    std::int64_t tick{};
    double sample_kg{};
    double energy_used_j{};
    std::optional<double> applied_force_n;
    std::string detail;
    std::string resulting_lot_id;
    std::optional<double> measured_resistance_ohm;
    std::optional<int> thermal_rise_millikelvin;
};

struct PrimitiveTestResult {
    bool accepted{};
    std::string refusal;
    std::optional<PrimitiveObservation> observation;
};

// Evidence projection: no hidden profile strength or material identity.
struct ScientificKnowledge {
    std::string lot_id;
    std::optional<std::string> optical_observation;
    std::optional<double> no_fracture_at_n;
    std::optional<double> fracture_at_n;
    std::optional<std::string> fragment_lot_id;
    std::size_t observation_count{};
    double experiment_energy_j{};
    std::optional<double> measured_resistance_ohm;
    std::optional<int> thermal_rise_millikelvin;
    std::optional<PhaseEvidence> phase_evidence;
};

class PrimitiveMaterialLab {
public:
    // Provisional gameplay tuning, not experimentally calibrated power costs.
    static constexpr double inspect_energy_j = 10.0;
    static constexpr double crush_energy_j = 100.0;
    static constexpr double electrical_energy_j = 5.0;
    static constexpr double electrical_test_voltage_v = 1.0;
    static constexpr double minimum_cpu_w = 25.0;
    static std::string thermal_detail() { return "Controlled heat pulse from 293.15 K; temperature rise recorded, phase change and composition unknown"; }
    static std::string electrical_detail() { return "Two-terminal resistance at 1 V; contact and geometry effects included; bulk conductivity and composition unknown"; }
    static constexpr double minimum_optics_w = 50.0;

    void register_sample(PrimitiveSampleProfile profile) {
        if ((profile.heat_capacity_j_kg_k && (*profile.heat_capacity_j_kg_k < 300 || *profile.heat_capacity_j_kg_k > 1200)) ||
            (profile.electrical_resistance_ohm && (!std::isfinite(*profile.electrical_resistance_ohm) || *profile.electrical_resistance_ohm < 10.0)) ||
            profile.lot_id.empty() || profile.appearance.empty() ||
            (profile.crush_supported && (profile.fragments_lot_id.empty() ||
            profile.lot_id == profile.fragments_lot_id ||
            !std::isfinite(profile.fracture_force_n) || profile.fracture_force_n <= 0.0)) ||
            (!profile.crush_supported && (!profile.fragments_lot_id.empty() || profile.fracture_force_n != 0.0)))
            throw std::invalid_argument("invalid sample profile");
        for (const auto& [id, existing] : profiles_) {
            if (id == profile.lot_id || id == profile.fragments_lot_id ||
                existing.fragments_lot_id == profile.lot_id ||
                (!profile.fragments_lot_id.empty() && existing.fragments_lot_id == profile.fragments_lot_id))
                throw std::invalid_argument("duplicate sample lot identity");
        }
        const auto id = profile.lot_id;
        profiles_.emplace(id, std::move(profile));
    }

    [[nodiscard]] const std::vector<PrimitiveObservation>& observations() const noexcept {
        return observations_;
    }

    [[nodiscard]] ScientificKnowledge knowledge(const std::string& lot) const {
        ScientificKnowledge out;
        out.lot_id = lot;
        for (const auto& o : observations_) {
            if (o.lot_id != lot) continue;
            ++out.observation_count;
            out.experiment_energy_j += o.energy_used_j;
            if (o.test == PrimitiveTest::Inspect && o.outcome == PrimitiveOutcome::Observed) out.optical_observation = o.detail;
            if (o.test == PrimitiveTest::Electrical) out.measured_resistance_ohm = o.measured_resistance_ohm;
            if (o.test == PrimitiveTest::Thermal) out.thermal_rise_millikelvin = o.thermal_rise_millikelvin;
            if (o.outcome == PrimitiveOutcome::NoFracture && o.applied_force_n &&
                (!out.no_fracture_at_n || *o.applied_force_n > *out.no_fracture_at_n))
                out.no_fracture_at_n = o.applied_force_n;
            if (o.outcome == PrimitiveOutcome::Fractured) {
                out.fracture_at_n = o.applied_force_n;
                out.fragment_lot_id = o.resulting_lot_id;
            }
        }
        return out;
    }

    // Restore evidence only; the enclosing checkpoint restores inventory and
    // energy independently. Never replay an experiment to reconstruct a log.
    void restore_observations(std::vector<PrimitiveObservation> journal, std::int64_t now) {
        std::map<std::string, double> mass_by_lot, strongest_negative;
        std::map<std::string, bool> inspected, fractured, electrical, thermal;
        std::int64_t previous = 0;
        for (const auto& o : journal) {
            const auto found = profiles_.find(o.lot_id);
            if (found == profiles_.end() || o.tick < previous || o.tick > now ||
                !std::isfinite(o.sample_kg) || o.sample_kg <= 0 || fractured[o.lot_id])
                throw std::invalid_argument("invalid research observation sequence");
            const auto& p = found->second;
            const auto [it, inserted] = mass_by_lot.emplace(o.lot_id, o.sample_kg);
            if (!inserted && it->second != o.sample_kg)
                throw std::invalid_argument("inconsistent specimen mass");
            previous = o.tick;
            if (o.test != PrimitiveTest::Electrical && o.measured_resistance_ohm) throw std::invalid_argument("unexpected electrical evidence");
            if (o.test != PrimitiveTest::Thermal && o.thermal_rise_millikelvin) throw std::invalid_argument("unexpected thermal evidence");
            if (o.test == PrimitiveTest::Inspect) {
                if (inspected[o.lot_id] || o.outcome != PrimitiveOutcome::Observed ||
                    o.applied_force_n || o.energy_used_j != inspect_energy_j ||
                    o.resulting_lot_id != o.lot_id ||
                    o.detail != p.appearance + "; composition unknown")
                    throw std::invalid_argument("invalid optical observation");
                inspected[o.lot_id] = true;
            } else if (o.test == PrimitiveTest::Electrical) {
                if (!inspected[o.lot_id] || electrical[o.lot_id] || !p.electrical_resistance_ohm ||
                    o.measured_resistance_ohm != p.electrical_resistance_ohm || o.applied_force_n ||
                    o.outcome != PrimitiveOutcome::Observed || o.energy_used_j != electrical_energy_j ||
                    o.resulting_lot_id != o.lot_id || o.detail != electrical_detail())
                    throw std::invalid_argument("invalid electrical observation");
                electrical[o.lot_id] = true;
            } else if (o.test == PrimitiveTest::Thermal) {
                if (!inspected[o.lot_id] || thermal[o.lot_id] || !p.heat_capacity_j_kg_k ||
                    o.thermal_rise_millikelvin != thermal_rise_mk(*p.heat_capacity_j_kg_k) ||
                    o.applied_force_n || o.outcome != PrimitiveOutcome::Observed ||
                    o.energy_used_j != thermal_test_energy_j(o.sample_kg) ||
                    o.resulting_lot_id != o.lot_id || o.detail != thermal_detail())
                    throw std::invalid_argument("invalid thermal observation");
                thermal[o.lot_id] = true;
            } else if (o.test == PrimitiveTest::Crush) {
                if (!p.crush_supported || !o.applied_force_n || !std::isfinite(*o.applied_force_n) ||
                    *o.applied_force_n <= strongest_negative[o.lot_id] ||
                    o.energy_used_j != crush_energy_j)
                    throw std::invalid_argument("invalid crushing observation");
                const bool broken = *o.applied_force_n >= p.fracture_force_n;
                if (o.outcome != (broken ? PrimitiveOutcome::Fractured : PrimitiveOutcome::NoFracture) ||
                    o.resulting_lot_id != (broken ? p.fragments_lot_id : o.lot_id) ||
                    o.detail != (broken ? "Fractured under applied load; composition and hardness unknown" :
                        "No fracture observed at applied load; higher loads untested"))
                    throw std::invalid_argument("inconsistent fracture evidence");
                if (broken) fractured[o.lot_id] = true;
                else strongest_negative[o.lot_id] = *o.applied_force_n;
            } else throw std::invalid_argument("unknown research experiment");
        }
        observations_ = std::move(journal);
    }

    // Public readiness is deliberately limited to the blocker, not the
    // predicted observation. All checks here depend on observed equipment
    // state and inventory, never on the hidden fracture threshold.
    [[nodiscard]] std::string blocker(const std::string& lot_id, PrimitiveTest test,
        const DamageAwareProbeRuntime& runtime, const ManipulatorRig& rig,
        const PrimitiveTestEquipment& equipment) const {
        if (test != PrimitiveTest::Inspect && test != PrimitiveTest::Crush && test != PrimitiveTest::Electrical && test != PrimitiveTest::Thermal)
            return "unknown experiment";
        const auto found = profiles_.find(lot_id);
        if (found == profiles_.end()) return "unknown sample";
        if (test == PrimitiveTest::Crush && !found->second.crush_supported)
            return "campaign crusher and material response not integrated";
        const auto& state = runtime.snapshot();
        const auto stored = state.material_inventory_kg.find(lot_id);
        if (stored == state.material_inventory_kg.end() || stored->second <= 1e-9)
            return "sample not in inventory";
        if (!state.computation_operational ||
            state.power_allocated_computation_w < minimum_cpu_w)
            return "computation unavailable";
        const double energy = test == PrimitiveTest::Inspect ? inspect_energy_j : test == PrimitiveTest::Electrical ? electrical_energy_j : test == PrimitiveTest::Thermal ? thermal_test_energy_j(stored->second) : crush_energy_j;
        if (state.stored_energy_j < energy) return "insufficient stored energy";
        if (test == PrimitiveTest::Inspect) {
            if (!equipment.visible_in_optics || !state.sensors_operational ||
                state.power_allocated_sensors_w < minimum_optics_w)
                return "powered optics and sample visibility required";
        } else if (test == PrimitiveTest::Electrical) {
            if (!found->second.electrical_resistance_ohm) return "electrical response not modeled";
            bool inspected = false;
            for (const auto& o : observations_) if (o.lot_id == lot_id) {
                if (o.test == PrimitiveTest::Electrical) return "electrical observation already recorded";
                if (o.test == PrimitiveTest::Inspect) inspected = true;
            }
            if (!inspected) return "optical characterization required";
            const auto& arm = rig.arm(ManipulatorArmId::Port);
            if (!equipment.electrical_contacts_engaged || !arm.is_deployed || arm.is_deploying || arm.is_stowing || !arm.tool_attached)
                return "seat intact specimen at zero load for electrical contacts";
        } else if (test == PrimitiveTest::Thermal) {
            if (!found->second.heat_capacity_j_kg_k) return "thermal response not modeled";
            bool inspected = false;
            for (const auto& o : observations_) if (o.lot_id == lot_id) {
                if (o.test == PrimitiveTest::Thermal) return "thermal observation already recorded";
                if (o.test == PrimitiveTest::Inspect) inspected = true;
            }
            if (!inspected) return "optical characterization required";
            if (!state.thermal_operational || state.power_allocated_thermal_w < thermal_minimum_power_w)
                return "powered thermal circuit required";
            const auto& arm = rig.arm(ManipulatorArmId::Port);
            if (!equipment.thermal_fixture_engaged || !arm.is_deployed || arm.is_deploying || arm.is_stowing || !arm.tool_attached)
                return "seat intact specimen in zero-load thermal fixture";
        } else {
            const auto& arm = rig.arm(ManipulatorArmId::Port);
            if (!equipment.secured_in_crusher || !arm.is_deployed || arm.is_deploying ||
                arm.is_stowing || !arm.tool_attached || !std::isfinite(equipment.crusher_force_n) ||
                equipment.crusher_force_n <= 0.0)
                return "working port tool and secured sample required";
            // Reserve the output identity before testing either kind of
            // specimen. A conditional blocker would leak its hidden strength.
            if (state.material_inventory_kg.contains(found->second.fragments_lot_id))
                return "fragment lot identity already occupied";
        }
        return {};
    }

    [[nodiscard]] PrimitiveTestResult run(const std::string& lot_id, PrimitiveTest test,
        DamageAwareProbeRuntime& runtime, const ManipulatorRig& rig,
        const PrimitiveTestEquipment& equipment) {
        auto reason = blocker(lot_id, test, runtime, rig, equipment);
        if (!reason.empty()) return refuse(std::move(reason));
        const auto& profile = profiles_.at(lot_id);
        const auto& state = runtime.snapshot();
        const double mass = state.material_inventory_kg.at(lot_id);
        const double energy = test == PrimitiveTest::Inspect ? inspect_energy_j : test == PrimitiveTest::Electrical ? electrical_energy_j : test == PrimitiveTest::Thermal ? thermal_test_energy_j(mass) : crush_energy_j;
        PrimitiveObservation observation;
        observation.lot_id = lot_id;
        observation.test = test;
        observation.tick = runtime.tick();
        observation.sample_kg = mass;
        observation.energy_used_j = energy;
        observation.resulting_lot_id = lot_id;
        if (test == PrimitiveTest::Inspect) {
            observation.outcome = PrimitiveOutcome::Observed;
            observation.detail = profile.appearance + "; composition unknown";
        } else if (test == PrimitiveTest::Electrical) {
            observation.outcome = PrimitiveOutcome::Observed;
            observation.measured_resistance_ohm = profile.electrical_resistance_ohm;
            observation.detail = electrical_detail();
        } else if (test == PrimitiveTest::Thermal) {
            observation.outcome = PrimitiveOutcome::Observed;
            observation.thermal_rise_millikelvin = thermal_rise_mk(*profile.heat_capacity_j_kg_k);
            observation.detail = thermal_detail();
        } else {
            observation.applied_force_n = equipment.crusher_force_n;
            if (equipment.crusher_force_n >= profile.fracture_force_n) {
                observation.outcome = PrimitiveOutcome::Fractured;
                observation.detail = "Fractured under applied load; composition and hardness unknown";
                observation.resulting_lot_id = profile.fragments_lot_id;
            } else {
                observation.outcome = PrimitiveOutcome::NoFracture;
                observation.detail = "No fracture observed at applied load; higher loads untested";
            }
        }

        // Stage both debits and the resulting lot credit through existing
        // runtime mutators. A refused experiment never becomes evidence;
        // a completed negative result does spend energy.
        auto staged = runtime;
        if (observation.outcome == PrimitiveOutcome::Fractured) {
            staged.consume_stored_material_kg(lot_id, mass);
            staged.add_stored_material_kg(mass, observation.resulting_lot_id);
        }
        staged.consume_stored_energy_j(energy);
        auto next_log = observations_;
        next_log.push_back(observation);
        PrimitiveTestResult result{true, {}, observation};
        runtime = std::move(staged);
        observations_ = std::move(next_log);
        return result;
    }

private:
    [[nodiscard]] static PrimitiveTestResult refuse(std::string reason) {
        return {false, std::move(reason), std::nullopt};
    }
    std::map<std::string, PrimitiveSampleProfile> profiles_;
    std::vector<PrimitiveObservation> observations_;
};

} // namespace everward::simulation
