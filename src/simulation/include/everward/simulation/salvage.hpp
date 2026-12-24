#pragma once
// Salvage Mk I (docs/SALVAGE_MK1.md). Versioned gameplay balance (v1).
//
// The sections cut off the wreck slide down the talus and come to rest on the
// basin floor. The probe can park beside one, cut it up, melt the scrap in the
// sun furnace and cast parts from the metal. Mass is followed all the way:
// scrap never exceeds what a section holds, metal never exceeds scrap melted.
#include "everward/simulation/flight_core.hpp"
#include "everward/simulation/solar_power.hpp"
#include "everward/simulation/sun_furnace.hpp"
#include "everward/simulation/types.hpp"
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <map>
#include <string>
#include <string_view>
#include <vector>

namespace everward::simulation {
inline constexpr const char* salvage_scrap_lot = "scrap:hull";
inline constexpr const char* salvage_metal_lot = "metal:hull-alloy";
inline constexpr double salvage_hulk_radius_m = 0.55;
inline constexpr double salvage_hulk_z_m = -3.60;
inline constexpr double salvage_pass_kg = 3.0;
inline constexpr double salvage_pass_j = 1200.0;
inline constexpr double salvage_min_melt_kg = 1.0;
inline constexpr double salvage_max_melt_kg = 6.0;
// Aluminium alloy from 180 K to 930 K at 900 J/kg K, then 397 kJ/kg to melt it.
inline constexpr double salvage_melt_j_per_kg = 900.0 * 750.0 + 397000.0;

// How much of a section is structure this hearth can melt. The rest of an engine
// is niobium and steel, which it cannot.
inline double salvage_section_kg(std::string_view section) {
    if (section == "main-engine") return 105.0;
    if (section == "debris-shield") return 264.0;
    if (section == "main-tankage") return 225.0;
    return 0.0;
}
// Where a section can come to rest: level floor off the foot of the talus, clear of the ramp.
struct SalvageRest { double x, y; };
inline constexpr std::array<SalvageRest, 8> salvage_rests{{
    {-7.6, 9.8}, {12.4, 8.6}, {-11.4, 13.2}, {-6.2, 15.4}, {14.6, 11.8}, {-14.2, 8.8}, {18.6, 9.2}, {10.8, 15.0}}};
inline std::string salvage_body_id(std::string_view section) { return "wreck-" + std::string(section); }
inline std::string salvage_material_id(std::string_view section) { return "wreck:" + std::string(section); }
inline std::string salvage_section_of(const std::string& body_id) {
    for (const auto& s : strip_sections) if (body_id == salvage_body_id(s.id)) return s.id;
    return {};
}
inline bool salvage_reserved(const std::string& lot) { return lot.starts_with("scrap:") || lot.starts_with("metal:"); }

struct SalvagePart { const char* id; const char* name; double metal_kg; double energy_j; std::int64_t ticks; };
inline constexpr std::array<SalvagePart, 3> salvage_parts{{
    {"road-wheels", "Road wheels", 12.0, 5000.0, 120000000},
    {"gas-bottle", "Gas bottle", 6.0, 3000.0, 90000000},
    {"fan-array", "Fan array", 18.0, 6000.0, 150000000}}};
inline const SalvagePart* salvage_part(std::string_view id) {
    for (const auto& p : salvage_parts) if (id == p.id) return &p;
    return nullptr;
}
inline constexpr double fan_array_peak_w = kAwakeningFanPeakW;  // as much again as three full collectors
inline constexpr double road_wheels_max_mps = 1.1;  // 0.75 on the bare belts
inline constexpr double gas_bottle_jar_kg = 10.0;   // 4 in the tender's own jar

// One charge of scrap in the hearth. As with rock, how far it has melted follows
// from the light that fell since it went in.
struct SalvageMelt {
    double kg{};
    std::int64_t load_tick{};
    std::int64_t taken_tick{-1};
    bool operator==(const SalvageMelt&) const = default;
};
inline double salvage_melted(const SalvageMelt& m, std::int64_t tick) {
    return std::clamp(sun_furnace_heat_j(m.load_tick, tick) / (m.kg * salvage_melt_j_per_kg), 0.0, 1.0);
}
inline double salvage_melt_seconds_left(const SalvageMelt& m, std::int64_t tick) {
    return sun_furnace_seconds_for(m.kg * salvage_melt_j_per_kg - sun_furnace_heat_j(m.load_tick, tick), tick);
}
inline bool salvage_melt_valid(const SalvageMelt& m) {
    return std::isfinite(m.kg) && m.kg >= salvage_min_melt_kg - 1e-9 && m.kg <= salvage_max_melt_kg + 1e-9 && m.load_tick >= 0 &&
        (m.taken_tick == -1 || (m.taken_tick > m.load_tick && salvage_melted(m, m.taken_tick) >= 1.0));
}
struct Salvage {
    std::map<std::string, double> taken_kg{};       // section id -> scrap cut from it
    std::vector<SalvageMelt> melts{};
    std::map<std::string, std::int64_t> parts{};    // part id -> tick it was cast
    [[nodiscard]] bool empty() const { return taken_kg.empty() && melts.empty() && parts.empty(); }
    [[nodiscard]] double left_kg(const std::string& section) const {
        const auto it = taken_kg.find(section);
        return std::max(0.0, salvage_section_kg(section) - (it == taken_kg.end() ? 0.0 : it->second));
    }
    [[nodiscard]] const SalvageMelt* melt() const {
        return melts.empty() || melts.back().taken_tick >= 0 ? nullptr : &melts.back();
    }
    // The most scrap and metal that can be on board, from what was cut, melted and cast.
    [[nodiscard]] double scrap_kg() const {
        double kg = 0.0;
        for (const auto& [id, t] : taken_kg) kg += t;
        for (const auto& m : melts) kg -= m.kg;
        return kg;
    }
    [[nodiscard]] double metal_kg() const {
        double kg = 0.0;
        for (const auto& m : melts) if (m.taken_tick >= 0) kg += m.kg;
        for (const auto& [id, t] : parts) if (const auto* p = salvage_part(id)) kg -= p->metal_kg;
        return kg;
    }
    [[nodiscard]] double jar_max_kg(double own) const { return parts.contains("gas-bottle") ? gas_bottle_jar_kg : own; }
    bool operator==(const Salvage&) const = default;
};
}  // namespace everward::simulation
