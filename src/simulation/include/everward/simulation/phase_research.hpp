#pragma once
#include "everward/simulation/material_source.hpp"
#include "everward/simulation/thermal_research.hpp"
#include <algorithm>
#include <cmath>
#include <optional>

namespace everward::simulation {
// Fictional, reversible, sealed single-component phase model.
// No chemistry, atmosphere, shape or real material identity is implied.
inline constexpr double phase_limit_k = 423.15;
inline constexpr double phase_process_power_w = 1000.0; // separate battery draw, not standby allocation
inline constexpr double phase_rejection_w = 1000.0; // ideal passive sink; no energy recovery
inline int campaign_melt_temperature_v1(const std::string& source_id) {
    const std::string source=material_source_key(source_id);
    std::uint32_t h = 2166136261u;
    for (unsigned char c : std::string("phase-v1:") + source) { h ^= c; h *= 16777619u; }
    return 320 + static_cast<int>(h % 181u);
}
inline constexpr double phase_latent_j_kg = 25000.0;
struct PhasePlan {
    double mass_kg{}, cp{}, melt_k{};
    double sensible_j() const { return mass_kg * cp * (std::min(melt_k,phase_limit_k)-thermal_baseline_k); }
    double latent_j() const { return melt_k <= phase_limit_k ? mass_kg * phase_latent_j_kg : 0.0; }
    double target_j() const { return sensible_j()+latent_j(); }
    bool melts() const { return melt_k <= phase_limit_k; }
    double peak_k() const { return std::min(melt_k,phase_limit_k); }
};
inline PhasePlan campaign_phase_plan(const std::string& source_id,double mass) {
    const std::string source=material_source_key(source_id);
    return {mass,static_cast<double>(campaign_heat_capacity_v1(source)),static_cast<double>(campaign_melt_temperature_v1(source))};
}
struct PhaseEvidence {
    std::int64_t start_tick{}, end_tick{};
    bool melted{};
    double peak_k{}, input_j{};
};
struct PhaseCycle {
    PhasePlan plan;
    std::int64_t start_tick{};
    double input_j{}, enthalpy_j{};
    bool cooling{}, aborted{};
    double temperature_k() const {
        return thermal_baseline_k + std::min(enthalpy_j,plan.sensible_j())/(plan.mass_kg*plan.cp);
    }
    double liquid_fraction() const {
        return plan.latent_j()>0 ? std::clamp((enthalpy_j-plan.sensible_j())/plan.latent_j(),0.0,1.0) : 0.0;
    }
    double heat_request(double seconds) const {
        return cooling ? 0.0 : std::min(phase_process_power_w*seconds,std::max(0.0,plan.target_j()-input_j));
    }
    void accept_heat(double joules) {
        input_j += joules;
        enthalpy_j += joules;
        if (input_j >= plan.target_j()-1e-8) { input_j=plan.target_j(); enthalpy_j=input_j; cooling=true; }
    }
    void abort() { aborted=true; cooling=true; }
    void cool(double seconds) { enthalpy_j=std::max(0.0,enthalpy_j-phase_rejection_w*seconds); }
    bool finished() const { return cooling && enthalpy_j == 0.0; }
};
} // namespace everward::simulation
