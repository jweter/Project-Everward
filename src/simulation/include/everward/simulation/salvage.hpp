#pragma once
// Salvage Mk I (docs/SALVAGE_MK1.md). Versioned gameplay balance (v2: lighter
// launch parts and bigger cuts, docs/TWO_HOURS_TO_ORBIT.md).
//
// The sections cut off the wreck slide down the talus and come to rest on the
// basin floor. The probe can park beside one, cut it up, melt the scrap in the
// sun furnace and cast parts from the metal. Mass is followed all the way:
// scrap never exceeds what a section holds, metal never exceeds scrap melted.
#include "everward/simulation/flight_core.hpp"
#include "everward/simulation/flyer.hpp"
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
inline constexpr double salvage_pass_kg = 6.0;
inline constexpr double salvage_pass_j = 2400.0;
// Straight onto the tender's sled, with its wide blade (docs/DEPARTURE_MK1.md).
inline constexpr double salvage_sled_pass_kg = 12.0;
inline constexpr double salvage_sled_pass_j = 2400.0;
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
inline constexpr std::array<SalvagePart, 12> salvage_parts{{
    {"road-wheels", "Road wheels", 12.0, 5000.0, 120000000},
    {"gas-bottle", "Gas bottle", 6.0, 3000.0, 90000000},
    {"fan-array", "Fan array", 18.0, 6000.0, 150000000},
    {"flyer", "Flyer", flyer_dry_kg, 4000.0, 120000000},
    {"tender-sled", "Tender sled", 4.0, 4000.0, 120000000},
    {"mirror-row-1", "First mirrors", 1.2, 2000.0, 60000000},
    {"mirror-row-2", "Second row", 2.4, 2000.0, 60000000},
    {"mirror-row-3", "Third row", 4.8, 3000.0, 90000000},
    {"mirror-row-4", "Fourth row", 9.6, 4000.0, 120000000},
    {"mirror-row-5", "Last row", 10.8, 4000.0, 120000000},
    {"launch-tank", "Launch tank", 12.0, 5000.0, 150000000},
    {"launch-nozzle", "Launch nozzle", 8.0, 5000.0, 150000000}}};
// Each row roughly doubles the field, so every row takes about as long as the last.
struct MirrorRowSpec { const char* id; double area_m2; };
// Foil a tenth of a millimetre thick (0.27 kg/m2) with a wire edge: there is no wind here to bend it.
inline constexpr double mirror_kg_per_m2 = 0.3;
inline constexpr std::array<MirrorRowSpec, 5> mirror_rows{{
    {"mirror-row-1", 4.0}, {"mirror-row-2", 8.0}, {"mirror-row-3", 16.0}, {"mirror-row-4", 32.0}, {"mirror-row-5", 36.0}}};
inline constexpr double salvage_field_melt_kg_per_m2 = 1.5;  // more light melts a bigger charge
inline constexpr double salvage_field_melt_max_kg = 54.0;
inline const SalvagePart* salvage_part(std::string_view id) {
    for (const auto& p : salvage_parts) if (id == p.id) return &p;
    return nullptr;
}
inline constexpr double fan_array_peak_w = kAwakeningFanPeakW;  // as much again as three full collectors
inline constexpr double road_wheels_max_mps = 1.1;  // 0.75 on the bare belts
inline constexpr double launch_tank_kg = 400.0;     // stands at the furnace; a launch takes about 230 to 320
inline constexpr double gas_bottle_jar_kg = 10.0;   // 4 in the tender's own jar

// One charge of scrap in the hearth. As with rock, how far it has melted follows
// from the light that fell since it went in.
struct SalvageMelt {
    double kg{};
    std::int64_t load_tick{};
    std::int64_t taken_tick{-1};
    bool operator==(const SalvageMelt&) const = default;
};
inline double salvage_melted(const SalvageMelt& m, std::int64_t tick, const SunMirrors& field = {}) {
    return std::clamp(sun_furnace_heat_j(m.load_tick, tick, field) / (m.kg * salvage_melt_j_per_kg), 0.0, 1.0);
}
inline double salvage_melt_seconds_left(const SalvageMelt& m, std::int64_t tick, const SunMirrors& field = {}) {
    return sun_furnace_seconds_for(m.kg * salvage_melt_j_per_kg - sun_furnace_heat_j(m.load_tick, tick, field), tick, field);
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
    // The hauler cuts plates and melts nothing, so niobium and steel serve it too:
    // all that is left of the section counts, not only what the hearth can use.
    [[nodiscard]] double plate_left_kg(const std::string& section) const {
        const auto spec = strip_section_v1(section);
        const auto it = taken_kg.find(section);
        return spec ? std::max(0.0, spec->mass_kg - (it == taken_kg.end() ? 0.0 : it->second)) : 0.0;
    }
    // What was cut beyond the meltable part, which only the hauler can have done.
    [[nodiscard]] double beyond_melting_kg() const {
        double kg = 0.0;
        for (const auto& [id, t] : taken_kg) kg += std::max(0.0, t - salvage_section_kg(id));
        return kg;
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
    [[nodiscard]] SunMirrors mirrors() const {
        SunMirrors field;
        for (const auto& r : mirror_rows) if (const auto it = parts.find(r.id); it != parts.end()) field.push_back({r.area_m2, it->second});
        return field;
    }
    [[nodiscard]] double max_melt_kg(std::int64_t tick) const {
        return std::clamp(salvage_field_melt_kg_per_m2 * sun_furnace_area_m2(tick, mirrors()), salvage_max_melt_kg, salvage_field_melt_max_kg);
    }
    [[nodiscard]] double jar_max_kg(double own) const { return parts.contains("launch-tank") ? launch_tank_kg : parts.contains("gas-bottle") ? gas_bottle_jar_kg : own; }
    bool operator==(const Salvage&) const = default;
};
inline bool salvage_melt_valid(const SalvageMelt& m, const Salvage& s) {
    return std::isfinite(m.kg) && m.kg >= salvage_min_melt_kg - 1e-9 && m.load_tick >= 0 && m.kg <= s.max_melt_kg(m.load_tick) + 1e-9 &&
        (m.taken_tick == -1 || (m.taken_tick > m.load_tick && salvage_melted(m, m.taken_tick, s.mirrors()) >= 1.0));
}
}  // namespace everward::simulation
