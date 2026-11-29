#pragma once

#include "everward/simulation/manipulator.hpp"
#include "everward/simulation/manipulator_hull_contact.hpp"
#include "everward/simulation/manipulator_tool_contact.hpp"
#include "everward/simulation/types.hpp"

#include <algorithm>
#include <cmath>
#include <cstdlib>
#include <stdexcept>
#include <string>
#include <unordered_map>

namespace everward::simulation {

// First playable mining foundation. Scanning is not flavor text: a resource
// body must be surveyed before its deposit can be extracted. Mining then
// requires a deployed manipulator with a tool physically close enough to the
// surveyed body's surface. The system is engine-independent; Unreal only
// presents commands and telemetry.
struct ResourceDeposit {
    StaticSphereBody body{};
    std::string material_id{"raw_regolith"};
    std::string display_name{"Raw regolith"};
    double remaining_kg{0.0};
    double extraction_kg_per_cycle{5.0};
};

struct MiningAttemptResult {
    // Something was actually extracted. Only a real attempt ever sets this.
    bool accepted{false};
    // Every gate passed, so an attempt made right now would be accepted. A dry run sets this and leaves
    // accepted false; a real attempt sets both. This exists so callers can ASK the simulation whether mining
    // is available instead of reimplementing its rules and drifting from them (#384).
    bool ready{false};
    ManipulatorArmId arm{ManipulatorArmId::Port};
    double extracted_kg{0.0};
    double stored_material_kg{0.0};
    double remaining_deposit_kg{0.0};
    double tool_surface_gap_m{0.0};
    // The mined deposit's material_id, set alongside extracted_kg on an
    // accepted attempt so the caller can route extracted mass into the
    // authoritative per-material inventory (SimulationCore::add_stored_material_kg)
    // instead of losing material identity at the storage boundary.
    std::string material_id;
    std::string detail;
};

class MiningSystem {
public:
    static constexpr double kGeneration1ToolWorkingReachM = 0.55;

    void add_deposit(ResourceDeposit deposit) {
        if (deposit.body.body_id.empty()) {
            throw std::invalid_argument("resource deposit body id must not be empty");
        }
        if (deposit.material_id.empty() || deposit.display_name.empty()) {
            throw std::invalid_argument("resource deposit material identity must not be empty");
        }
        if (!(deposit.body.radius_m > 0.0) || !std::isfinite(deposit.body.radius_m)) {
            throw std::invalid_argument("resource deposit radius must be finite and positive");
        }
        if (!std::isfinite(deposit.remaining_kg) || deposit.remaining_kg < 0.0) {
            throw std::invalid_argument("resource deposit remaining mass must be finite and non-negative");
        }
        if (!(deposit.extraction_kg_per_cycle > 0.0) || !std::isfinite(deposit.extraction_kg_per_cycle)) {
            throw std::invalid_argument("resource extraction rate must be finite and positive");
        }
        const std::string id = deposit.body.body_id;
        if (deposits_.contains(id)) {
            throw std::invalid_argument("resource deposit already registered: " + id);
        }
        deposits_.emplace(id, DepositState{std::move(deposit), false});
    }

    [[nodiscard]] bool has_deposit(const std::string& body_id) const noexcept {
        return deposits_.contains(body_id);
    }

    void mark_surveyed(const std::string& body_id) {
        auto it = deposits_.find(body_id);
        if (it == deposits_.end()) {
            throw std::runtime_error("scan target has no registered resource deposit: " + body_id);
        }
        it->second.surveyed = true;
    }

    [[nodiscard]] bool is_surveyed(const std::string& body_id) const noexcept {
        const auto it = deposits_.find(body_id);
        return it != deposits_.end() && it->second.surveyed;
    }

    [[nodiscard]] double stored_material_kg() const noexcept {
        return stored_material_kg_;
    }

    [[nodiscard]] double remaining_deposit_kg(const std::string& body_id) const noexcept {
        const auto it = deposits_.find(body_id);
        return it != deposits_.end() ? it->second.deposit.remaining_kg : 0.0;
    }

    [[nodiscard]] double extraction_kg_per_cycle(const std::string& body_id) const noexcept {
        const auto it = deposits_.find(body_id);
        return it != deposits_.end() ? it->second.deposit.extraction_kg_per_cycle : 0.0;
    }

    [[nodiscard]] std::string material_display_name(const std::string& body_id) const {
        const auto it = deposits_.find(body_id);
        return it != deposits_.end() ? it->second.deposit.display_name : std::string{};
    }

    [[nodiscard]] std::string survey_summary(const std::string& body_id) const {
        const auto it = deposits_.find(body_id);
        if (it == deposits_.end()) {
            return "scan complete: no extractable deposit registered";
        }
        const auto& deposit = it->second.deposit;
        return deposit.display_name + " // " +
            whole_kilograms(deposit.remaining_kg) + " kg estimated extractable // MINING UNLOCKED";
    }

    // Would mining be accepted right now, and if not, why? Runs every gate a real attempt runs and changes
    // nothing. The interface quotes the reason this returns rather than reproducing these rules in engine
    // script: a hand-written copy drifts, and the player is then told "blocked" by one authority while the
    // other accepts the very same key (#384).
    [[nodiscard]] MiningAttemptResult evaluate_mine(
        const std::string& body_id,
        const ManipulatorRig& rig,
        ProbeWorldPose probe_pose,
        double existing_storage_kg,
        double storage_capacity_kg) const {
        MiningAttemptResult result;

        auto it = deposits_.find(body_id);
        if (it == deposits_.end()) {
            result.detail = "target has no registered resource deposit";
            return result;
        }
        const DepositState& state = it->second;
        result.remaining_deposit_kg = state.deposit.remaining_kg;

        if (!state.surveyed) {
            result.detail = "scan target first; mining requires a completed resource survey";
            return result;
        }
        if (state.deposit.remaining_kg <= 0.0) {
            result.detail = "surveyed deposit is exhausted";
            return result;
        }
        if (!std::isfinite(existing_storage_kg) || !std::isfinite(storage_capacity_kg) ||
            existing_storage_kg < 0.0 || storage_capacity_kg < 0.0) {
            result.detail = "invalid storage telemetry";
            return result;
        }

        const double total_stored = existing_storage_kg + stored_material_kg_;
        const double free_storage = std::max(0.0, storage_capacity_kg - total_stored);
        if (free_storage <= 0.0) {
            result.detail = "storage is full";
            return result;
        }

        bool found_ready_arm = false;
        double best_gap = 1.0e30;
        ManipulatorArmId best_arm = ManipulatorArmId::Port;

        for (ManipulatorArmId arm_id : {ManipulatorArmId::Port, ManipulatorArmId::Starboard}) {
            const ManipulatorArmState& arm = rig.arm(arm_id);
            if (!arm.is_deployed || arm.is_deploying || arm.is_stowing || !arm.tool_attached) {
                continue;
            }
            found_ready_arm = true;

            // Mining contact is defined by the visible tool tip, not the wrist
            // pivot behind it. This keeps authoritative reach feedback aligned
            // with what the player actually sees touching the target in Unreal.
            const ManipulatorArmSample local_tool_tip =
                manipulator_tool_tip_contact_sample(arm_id, arm.deployment_fraction, arm.angles);
            const Vector3d tool_tip_world = contact_add(
                probe_pose.position_m,
                rotate_local_contact_offset(local_tool_tip.center_m, probe_pose.attitude_degrees));
            const Vector3d delta = contact_subtract(tool_tip_world, state.deposit.body.center_m);
            const double center_distance = std::sqrt(contact_dot(delta, delta));
            const double surface_gap = center_distance -
                (state.deposit.body.radius_m + local_tool_tip.radius_m);

            if (surface_gap < best_gap) {
                best_gap = surface_gap;
                best_arm = arm_id;
            }
        }

        if (!found_ready_arm) {
            result.detail = "deploy a manipulator arm and attach its tool before mining";
            return result;
        }

        result.arm = best_arm;
        result.tool_surface_gap_m = best_gap;
        if (best_gap > kGeneration1ToolWorkingReachM) {
            result.detail = "mining tool is not in reach; tool-tip surface gap " +
                one_decimal(best_gap) + " m (need <= " + one_decimal(kGeneration1ToolWorkingReachM) + " m)";
            return result;
        }
        if (best_gap < -0.02) {
            result.detail = "mining tool geometry is penetrating the target; back out before extraction";
            return result;
        }
        if (std::min({state.deposit.extraction_kg_per_cycle, state.deposit.remaining_kg, free_storage}) <= 0.0) {
            result.detail = "no material could be extracted";
            return result;
        }

        result.ready = true;
        return result;
    }

    [[nodiscard]] MiningAttemptResult mine_once(
        const std::string& body_id,
        const ManipulatorRig& rig,
        ProbeWorldPose probe_pose,
        double existing_storage_kg,
        double storage_capacity_kg) {
        // Every refusal comes from the dry run, so the reason a player is shown before pressing the key is
        // byte-identical to the reason they get after pressing it. They cannot disagree because there is only
        // one copy of the rules.
        MiningAttemptResult result = evaluate_mine(
            body_id, rig, probe_pose, existing_storage_kg, storage_capacity_kg);
        if (!result.ready) {
            return result;
        }

        DepositState& state = deposits_.find(body_id)->second;
        const double total_stored = existing_storage_kg + stored_material_kg_;
        const double free_storage = std::max(0.0, storage_capacity_kg - total_stored);
        const double extracted = std::min({
            state.deposit.extraction_kg_per_cycle,
            state.deposit.remaining_kg,
            free_storage,
        });

        state.deposit.remaining_kg -= extracted;
        stored_material_kg_ += extracted;

        result.accepted = true;
        result.extracted_kg = extracted;
        result.material_id = state.deposit.material_id;
        result.stored_material_kg = stored_material_kg_;
        result.remaining_deposit_kg = state.deposit.remaining_kg;
        result.detail = "MINED " + one_decimal(extracted) + " kg " + state.deposit.display_name +
            " // cargo " + one_decimal(total_stored + extracted) + "/" +
            one_decimal(storage_capacity_kg) + " kg // deposit " +
            one_decimal(state.deposit.remaining_kg) + " kg remaining";
        return result;
    }

private:
    struct DepositState {
        ResourceDeposit deposit{};
        bool surveyed{false};
    };

    [[nodiscard]] static std::string whole_kilograms(double value) {
        return std::to_string(static_cast<long long>(std::llround(value)));
    }

    [[nodiscard]] static std::string one_decimal(double value) {
        const long long scaled = static_cast<long long>(std::llround(value * 10.0));
        const bool negative = scaled < 0;
        const long long magnitude = std::llabs(scaled);
        const long long whole = magnitude / 10;
        const long long fraction = magnitude % 10;
        return std::string(negative ? "-" : "") + std::to_string(whole) + "." + std::to_string(fraction);
    }

    std::unordered_map<std::string, DepositState> deposits_{};
    double stored_material_kg_{0.0};
};

} // namespace everward::simulation
