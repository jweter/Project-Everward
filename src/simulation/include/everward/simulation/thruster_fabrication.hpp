#pragma once
#include <cmath>
#include <optional>

namespace everward::simulation {
// Versioned gameplay balance, not a real pressure-vessel design.
// The caller must derive qualification from authoritative lot evidence.
enum class ThrusterFeedEvidence { Unqualified, CastBlank, QcPassedPart };
struct ThrusterFabricationPlan {
    double input_kg;
    double nozzle_kg;
    double valve_kg;
    double scrap_kg;
    double energy_j;
};
inline std::optional<ThrusterFabricationPlan> plan_thruster_fabrication_v1(
    ThrusterFeedEvidence evidence, double available_kg, double available_j) {
    constexpr ThrusterFabricationPlan recipe{0.10, 0.06, 0.03, 0.01, 5000.0};
    if (evidence != ThrusterFeedEvidence::CastBlank &&
        evidence != ThrusterFeedEvidence::QcPassedPart) return std::nullopt;
    if (!std::isfinite(available_kg) || !std::isfinite(available_j) ||
        available_kg < recipe.input_kg || available_j < recipe.energy_j)
        return std::nullopt;
    return recipe;
}
} // namespace everward::simulation
