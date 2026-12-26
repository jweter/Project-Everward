#pragma once
// Flight Recovery Mk I, slice 2 (docs/FLIGHT_RECOVERY_MK1.md). Versioned
// gameplay balance proposal (v1). Some rock holds volatiles (bound water,
// trapped gas) that a heated sample releases. Headspace outgassing at 373 K
// measures the volatile mass fraction without consuming the specimen: the gas
// evolved in the test is below the storage balance's resolution.
#include "everward/simulation/material_source.hpp"
#include "everward/simulation/thermal_research.hpp"
#include <cmath>
#include <cstdint>
#include <string>
namespace everward::simulation {
inline constexpr double outgas_test_j = 200.0;
inline constexpr double outgas_resolution = 0.001;      // reported to 0.1 % of mass
inline constexpr double propellant_min_fraction = 0.02; // worth capturing as propellant
// Departure Mk I (docs/DEPARTURE_MK1.md): the basin's one body of buried ice, a
// little over half water. Every other rock keeps the hashed model below.
inline constexpr const char* kIceSeamId = "crash-crag-w";
inline constexpr double ice_seam_kg = 900.0;
inline constexpr double ice_seam_fraction = 0.55;
// Fixed per source: most rock is nearly dry (0-0.3 %); some holds 2-12 %.
inline double volatile_fraction_v1(const std::string& source_id) {
    if (material_source_key(source_id) == kIceSeamId) return ice_seam_fraction;
    std::uint32_t h = 2166136261u;
    for (unsigned char c : std::string("volatile-v1:") + material_source_key(source_id)) { h ^= c; h *= 16777619u; }
    const int r = static_cast<int>(h % 100u);
    return r < 55 ? (r % 4) * 0.001 : 0.02 + (r - 55) * 0.10 / 44.0;
}
inline double outgas_measured_fraction_v1(const std::string& source_id) {
    return std::round(volatile_fraction_v1(source_id) / outgas_resolution) * outgas_resolution;
}
// Slice 3: gas capture. The whole intact specimen is heated in the sealed
// fixture to 373.15 K; its volatiles are released and condensed into the
// propellant tank, and the degassed rock stays in storage (mass conserved).
inline constexpr double capture_peak_k = 373.15;
inline constexpr double capture_desorption_j_kg = 2.5e6;  // roughly water's heat of vaporisation
// The fixture's sealed melt heater, not the 100 W tray-job supply: at 100 W the
// CPU and sensors used as much again as the heat, and a 0.25 kg specimen could
// not finish on one 120 kJ battery (playtest reports 11 and 13, Dec 25 2026).
inline constexpr double capture_power_w = 1000.0;
inline const std::string propellant_lot = "propellant:gas";
inline bool propellant_reserved(const std::string& lot) { return lot.starts_with("propellant:"); }
inline double capture_gas_kg_v1(const std::string& source_id, double mass_kg) {
    return mass_kg * outgas_measured_fraction_v1(source_id);
}
inline double capture_energy_j_v1(const std::string& source_id, double mass_kg) {
    return mass_kg * campaign_heat_capacity_v1(material_source_key(source_id)) * (capture_peak_k - thermal_baseline_k)
        + capture_gas_kg_v1(source_id, mass_kg) * capture_desorption_j_kg;
}
// Leftovers of a crushed specimen can be baked too. Breaking the rock let the
// loosely trapped quarter of its gas escape; what is bound in the grains stays.
inline constexpr double crushed_gas_share = 0.75;
inline double leftover_gas_kg_v1(const std::string& source_id, double mass_kg, bool crushed) {
    return capture_gas_kg_v1(source_id, mass_kg) * (crushed ? crushed_gas_share : 1.0);
}
inline double leftover_energy_j_v1(const std::string& source_id, double mass_kg, bool crushed) {
    if (!crushed) return capture_energy_j_v1(source_id, mass_kg);
    return mass_kg * campaign_heat_capacity_v1(material_source_key(source_id)) * (capture_peak_k - thermal_baseline_k)
        + leftover_gas_kg_v1(source_id, mass_kg, true) * capture_desorption_j_kg;
}
}  // namespace everward::simulation
