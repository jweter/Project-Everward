#pragma once
// Sun furnace Mk I (docs/SUN_FURNACE_MK1.md). Versioned gameplay balance (v1).
//
// A dish of the wreck's own reflective foil throws sunlight on a stone hearth
// out on the basin floor. The heat goes straight into the rock, so baking no
// longer drains the probe's battery. Same rock, same heat and same measured
// yield as the sealed fixture (bulk_degassing.hpp); only the heat source changes.
//
// A load stores when it went in and when it came out. How far it has baked
// follows from the light that fell in between, so nothing else is saved.
#include "everward/simulation/bulk_degassing.hpp"
#include "everward/simulation/core.hpp"
#include "everward/simulation/solar_power.hpp"
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <string>
#include <vector>

namespace everward::simulation {
inline constexpr const char* kSunFurnaceId = "basin-furnace";
inline constexpr const char* kSunFurnaceDishId = "basin-furnace-dish";
inline constexpr double sun_furnace_dish_m2 = 4.0;
inline constexpr double sun_furnace_capture = 0.6;      // mirror, aim and heat losses
inline constexpr double sun_furnace_build_kg = 8.0;
inline constexpr double sun_furnace_max_load_kg = 9.0;
inline constexpr double sun_furnace_min_load_kg = 0.5;  // one drill pass

struct SunFurnaceLoad {
    std::string outcrop_id{};
    double rock_kg{};
    std::int64_t load_tick{};
    std::int64_t taken_tick{-1};   // -1 while it is still in the hearth
    // Furnace tender Mk I: it took this load out, and its gas waits in the jar until collected.
    bool by_tender{false};
    std::int64_t collected_tick{-1};
    bool operator==(const SunFurnaceLoad&) const = default;
};
// Departure Mk I: rows of mirrors that throw light on the same hearth, each from
// the tick it was cast. An empty field is the furnace with its one dish.
struct SunMirrorRow { double area_m2{}; std::int64_t since_tick{}; };
using SunMirrors = std::vector<SunMirrorRow>;
inline double sun_furnace_area_m2(std::int64_t tick, const SunMirrors& field = {}) {
    double m2 = sun_furnace_dish_m2;
    for (const auto& r : field) if (tick >= r.since_tick) m2 += r.area_m2;
    return m2;
}
inline double sun_furnace_heat_w(std::int64_t tick, const SunMirrors& field = {}) {
    return sun_furnace_area_m2(tick, field) * sun_furnace_capture * awakening_irradiance_w_m2(tick);
}
// Seconds of full sun from the start of the light cycle to this tick: the exact
// integral of awakening_irradiance_w_m2, a triangle either side of noon.
inline double sun_furnace_full_sun_s(std::int64_t tick) {
    const auto days = tick / kAwakeningLightPeriodTicks;
    const double p = static_cast<double>(tick % kAwakeningLightPeriodTicks) / 1000000.0;
    const double today = p <= 150.0 ? p - p * p / 300.0 : p < 450.0 ? 75.0 : 75.0 + (p - 450.0) * (p - 450.0) / 300.0;
    return 150.0 * static_cast<double>(days) + today;
}
inline double sun_furnace_heat_j(std::int64_t from, std::int64_t to, const SunMirrors& field = {}) {
    const auto caught = [to](double m2, std::int64_t since) {
        return to <= since ? 0.0
            : m2 * sun_furnace_capture * 1000.0 * (sun_furnace_full_sun_s(to) - sun_furnace_full_sun_s(since));
    };
    double j = caught(sun_furnace_dish_m2, from);
    for (const auto& r : field) j += caught(r.area_m2, std::max(from, r.since_tick));
    return j;
}
inline double sun_furnace_need_j(const SunFurnaceLoad& l) { return bulk_degas_energy_j_v1(l.outcrop_id, l.rock_kg); }
inline double sun_furnace_gas_kg(const SunFurnaceLoad& l) { return bulk_degas_gas_kg_v1(l.outcrop_id, l.rock_kg); }
inline bool sun_furnace_gas_on_board(const SunFurnaceLoad& l) {
    return l.taken_tick >= 0 && (!l.by_tender || l.collected_tick >= 0);
}
// 0..1 of the heat this load needs, by this tick.
inline double sun_furnace_baked(const SunFurnaceLoad& l, std::int64_t tick, const SunMirrors& field = {}) {
    return std::clamp(sun_furnace_heat_j(l.load_tick, tick, field) / sun_furnace_need_j(l), 0.0, 1.0);
}
// Seconds from this tick until the dish has gathered this much heat, nights included.
inline double sun_furnace_seconds_for(double left, std::int64_t tick, const SunMirrors& field = {}) {
    if (left <= 0.0) return 0.0;
    std::int64_t lo = tick, hi = tick;
    do hi += kAwakeningLightPeriodTicks; while (sun_furnace_heat_j(tick, hi, field) < left);
    while (hi - lo > 1000000) {
        const auto mid = lo + (hi - lo) / 2;
        (sun_furnace_heat_j(tick, mid, field) < left ? lo : hi) = mid;
    }
    return static_cast<double>(hi - tick) / 1000000.0;
}
inline double sun_furnace_seconds_left(const SunFurnaceLoad& l, std::int64_t tick, const SunMirrors& field = {}) {
    return sun_furnace_seconds_for(sun_furnace_need_j(l) - sun_furnace_heat_j(l.load_tick, tick, field), tick, field);
}
inline bool sun_furnace_load_valid(const SunFurnaceLoad& l, const SunMirrors& field = {}) {
    return !l.outcrop_id.empty() && std::isfinite(l.rock_kg) && l.rock_kg >= sun_furnace_min_load_kg - 1e-9 &&
        l.rock_kg <= sun_furnace_max_load_kg + 1e-9 && l.load_tick >= 0 &&
        (l.by_tender ? l.taken_tick >= 0 && (l.collected_tick == -1 || l.collected_tick >= l.taken_tick) : l.collected_tick == -1) &&
        (l.taken_tick == -1 || (l.taken_tick > l.load_tick && sun_furnace_baked(l, l.taken_tick, field) >= 1.0));
}
}  // namespace everward::simulation
