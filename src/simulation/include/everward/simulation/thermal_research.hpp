#pragma once
#include "everward/simulation/material_source.hpp"
#include <cstdint>
#include <string>

namespace everward::simulation {
// Provisional single-pulse calorimeter model; no phase transition or
// environmental temperature is inferred. The fixture returns to baseline.
inline constexpr double thermal_baseline_k = 293.15;
inline constexpr double thermal_pulse_j_per_kg = 1000.0;
inline constexpr double thermal_overhead_j = 5.0;
inline constexpr double thermal_minimum_power_w = 25.0;
inline double thermal_test_energy_j(double mass_kg) {
    return thermal_overhead_j + thermal_pulse_j_per_kg * mass_kg;
}
inline int campaign_heat_capacity_v1(const std::string& source_id) {
    const std::string source=material_source_key(source_id);
    std::uint32_t h = 2166136261u;
    for (unsigned char c : std::string("thermal-v1:") + source) { h ^= c; h *= 16777619u; }
    return 300 + static_cast<int>(h % 901u);
}
inline int thermal_rise_mk(int heat_capacity_j_kg_k) {
    return (1000000 + heat_capacity_j_kg_k / 2) / heat_capacity_j_kg_k;
}
} // namespace everward::simulation
