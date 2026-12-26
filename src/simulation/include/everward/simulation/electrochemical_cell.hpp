#pragma once
// Genesis III/7: deterministic experimental cell, NOT installed ship battery.
// These tests make an empirical electrical response reproducible, with bounded
// model uncertainty; they do not identify any real electrochemical chemistry.
#include <array>
#include <cstdint>
#include <string>

namespace everward::simulation {

inline constexpr double cell_component_mass_kg = 0.02;  // four portions
inline constexpr double cell_assembly_energy_j = 80.0;
inline constexpr double cell_trial_energy_j = 5.0;       // clamped dry stack, nothing consumed
inline constexpr double cell_ocv_test_energy_j = 20.0;
inline constexpr double cell_charge_input_j = 200.0;
inline constexpr double cell_thermal_test_energy_j = 25.0;
inline std::string campaign_cell_lot(const std::string& positive) {
    return "campaign-cell:" + positive;
}
inline std::uint32_t cell_response_hash_v1(const std::array<std::string,4>& sources) {
    std::uint32_t h = 2166136261u;
    for (const auto& source : sources) {
        for (unsigned char c : source) { h ^= c; h *= 16777619u; }
        h ^= 0xff; h *= 16777619u; // role boundaries matter
    }
    return h;
}
struct CellResponseV1 {
    double open_circuit_v{};
    double internal_resistance_ohm{};
    double retained_charge_j{};
    double discharge_to_sink_j{};
    double max_temperature_k{};
};
inline CellResponseV1 cell_response_v1(const std::array<std::string,4>& sources) {
    const auto h = cell_response_hash_v1(sources);
    const double retained = 140.0 + static_cast<double>((h >> 16) % 31u);
    return {
        0.2 + static_cast<double>(h % 201u) / 100.0,
        5.0 + static_cast<double>((h >> 8) % 70u),
        retained,
        retained - 20.0 - static_cast<double>((h >> 24) % 21u),
        295.0 + static_cast<double>((h >> 5) % 40u)
    };
}
struct ExperimentalCell {
    std::string lot_id;
    // Positive electrode, negative electrode, electrolyte and separator.
    std::array<std::string,4> role_lots{};
    // 1: cells sealed before the response followed from the specimens' own tests.
    int response_model{2};
    std::int64_t assembled_tick{};
    std::int64_t measured_tick{}; // zero means not measured
    std::int64_t last_tick{};
    int cycles{};
    bool charged{};
    bool thermal_tested{};
    double open_circuit_v{};
    double internal_resistance_ohm{};
    double buffered_energy_j{};
    double cumulative_charge_input_j{};
    double cumulative_load_output_j{};
    double max_temperature_k{};
    std::string conductor_lot, insulator_lot;
    std::int64_t module_tick{}, installed_tick{};
    double module_mass_kg{}, base_capacity_j{};
};
inline constexpr double cell_min_ocv_v = 0.5;
inline constexpr double cell_max_resistance_ohm = 65.0;
inline constexpr double cell_max_temperature_k = 320.0;
inline constexpr double cell_min_efficiency = 0.55;
inline bool cell_candidate_qualified_v1(const ExperimentalCell& c) {
    return c.thermal_tested && !c.charged && c.cycles == 2 &&
        c.open_circuit_v >= cell_min_ocv_v && c.internal_resistance_ohm <= cell_max_resistance_ohm &&
        c.max_temperature_k <= cell_max_temperature_k &&
        c.cumulative_load_output_j / c.cumulative_charge_input_j >= cell_min_efficiency;
}
// The bench cycles charge the cell with 200 J, a small part of what it holds: they
// measure the share it gives back. The packed module, a little over half a kilogram,
// holds battery_pack_full_j when charged right up, and that share of it is usable.
// Around 100 J per gram, as in a lead-acid battery: fictional rock, everyday chemistry.
inline constexpr double battery_pack_full_j=80000.0;
inline constexpr double battery_pack_work_j=150.0;
inline constexpr double battery_install_work_j=50.0;
// What an installed module added before Dec 26 2026: 0.05% of the probe's own
// battery. Only the save loader uses it, to bring such a module up to date.
inline double battery_capacity_v1(const ExperimentalCell& c) {
    return c.cumulative_load_output_j/4.0;
}
inline double battery_capacity_v2(const ExperimentalCell& c) {
    return c.cumulative_charge_input_j>0.0 ? battery_pack_full_j*c.cumulative_load_output_j/c.cumulative_charge_input_j : 0.0;
}
inline std::string campaign_battery_lot(const std::string& cell) {return "campaign-battery:"+cell;}
inline bool battery_reserved(const std::string& lot) {return lot.starts_with("campaign-battery:") || lot.starts_with("campaign-cell:");}
}  // namespace everward::simulation
