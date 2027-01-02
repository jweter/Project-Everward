#pragma once
// Warming Mk I (docs/WARMING_MK1.md). Versioned gameplay balance (v1).
//
// A cold, dry world warmed by its own iron. Mills throw tiny iron rods into the air, which let
// sunlight in and hold the warmth back. Once it is warm enough, the carbon that lies frozen in its
// ground comes out and warms it further by itself. Then its ice melts, and things can grow there.
// The rods keep falling out, so the mills have to go on. Stepped once a game minute, looked at or not.
#include "everward/simulation/lost_colonies.hpp"
#include "everward/simulation/new_ground.hpp"

#include <array>
#include <string>
#include <vector>

namespace everward::simulation {
inline constexpr double warm_apart_m = 60.0;
inline constexpr int warm_mills_full = 6, warm_mills_most = 8;            // of a world
inline constexpr double warm_rods_s = 60.0, warm_out_s = 110.0, warm_back_s = 900.0, warm_melt_s = 90.0;   // in minutes: how quickly each follows
inline constexpr double warm_rod_share = 0.56;                            // of the way, by the rods of six mills; the rest is its own carbon
inline constexpr double warm_thawed = 0.5;                                // from here on there is water in its ground
inline constexpr int warm_rise_min = 90;                                  // and so long it takes to gather in the low places (docs/LAKES_MK1.md)

struct WarmMill { double x{}, z{}; };
inline constexpr std::int64_t warm_set_min = 4; inline constexpr int warm_sets_most = 2;      // minutes the rover takes to make the parts of a mill out of red dust; how many it carries
struct WarmMills {                                                        // at one landing place
    std::vector<WarmMill> at{};
    std::int64_t from{};                                                  // the minute since when it has been making parts
    [[nodiscard]] int sets(std::int64_t now) const { return static_cast<int>(std::clamp<std::int64_t>((now - from) / warm_set_min, 0, warm_sets_most)); }
    void take(std::int64_t now) { from = std::max(from, now - warm_sets_most * warm_set_min) + warm_set_min; }
};
struct NewWarmth {
    std::int64_t step{};
    double rods{}, freed{}, thaw{};                                       // 1 is what six mills keep up; 0 to 1 of its carbon; of its ice near the ground
    bool open{};                                                          // its ice has melted once
    int risen{};                                                          // minutes since then, up to warm_rise_min
    [[nodiscard]] bool any() const { return step > 0; }
};
inline bool warm_world(const NewWorldFacts& w) { return w.kind == new_rust; }
// Where it ends with six mills, and how much carbon that takes. Each world has its own.
inline double warm_goal_c(const NewWorldFacts& w) { return 11.0 + 4.0 * w.tone; }
inline double warm_way_c(const NewWorldFacts& w) { return warm_goal_c(w) - w.mean_c; }
inline double warm_store_bar(const NewWorldFacts& w) {
    const double want = (1.0 - warm_rod_share) * warm_way_c(w);
    double low = 0.0, high = 12.0;
    for (int n = 0; n < 50; ++n) { const double x = 0.5 * (low + high); (new_blanket_c(w.carbon_bar + x, w.air_bar + x) - new_blanket_c(w.carbon_bar, w.air_bar) < want ? low : high) = x; }
    return high;
}
inline double warm_by_c(const NewWorldFacts& w, const NewWarmth& h) {
    const double gas = h.freed * warm_store_bar(w);
    return h.rods * warm_rod_share * warm_way_c(w) + new_blanket_c(w.carbon_bar + gas, w.air_bar + gas) - new_blanket_c(w.carbon_bar, w.air_bar);
}
// The facts of a world as it is now. Who it is, its ground and its time never change.
inline NewWorldFacts warm_facts(NewWorldFacts w, const NewWarmth& h) {
    if (!h.any() || !warm_world(w)) return w;
    const double by = warm_by_c(w, h), gas = h.freed * warm_store_bar(w);
    w.mean_c += by; w.carbon_bar += gas; w.air_bar += gas;
    w.swing_c = 46.0 / (1.0 + 7.0 * w.air_bar); w.thaw = h.thaw; w.opened = h.open;
    w.sea_share = (0.10 + 0.12 * w.hue) * h.risen / warm_rise_min;
    return w;
}
inline void warm_minute_v1(const NewWorldFacts& w, int mills, NewWarmth& h) {
    using world_detail::smooth;
    ++h.step;
    h.rods += (static_cast<double>(mills) / warm_mills_full - h.rods) / warm_rods_s;
    const double by = warm_by_c(w, h), out = smooth(0.24, 0.80, by / warm_way_c(w));
    h.freed = std::clamp(h.freed + (out - h.freed) / (out > h.freed ? warm_out_s : warm_back_s), 0.0, 1.0);
    const double melt = smooth(-4.0, 6.0, w.mean_c + by);
    h.thaw = std::clamp(h.thaw + (melt - h.thaw) / (melt > h.thaw ? warm_melt_s : warm_back_s), 0.0, 1.0);
    h.open = h.open || h.thaw >= warm_thawed;
    if (h.open && h.risen < warm_rise_min) ++h.risen;
}
inline bool warm_valid(const NewWorldFacts& w, int mills, const NewWarmth& h) {
    const auto share = [](double v, double most) { return std::isfinite(v) && v >= 0.0 && v <= most; };
    if (h.step < 0 || mills > warm_mills_most || (mills > 0 && !h.any())) return false;
    if (!h.any()) return h.rods == 0.0 && h.freed == 0.0 && h.thaw == 0.0 && !h.open && h.risen == 0;
    return warm_world(w) && mills > 0 && h.risen >= 0 && h.risen <= (h.open ? warm_rise_min : 0) && share(h.rods, static_cast<double>(warm_mills_most) / warm_mills_full) && share(h.freed, 1.0) && share(h.thaw, 1.0) && (h.open || h.thaw < warm_thawed);
}
// Why no mill can stand there. Empty: one can.
inline std::string warm_blocker(const NewPlace& p, const WarmMills& m, int all, double x, double z, const ColonyPlace* house = nullptr) {
    if (!warm_world(p.facts)) return "Mills are for cold worlds with iron in their dust";
    if (all >= warm_mills_most) return "There are mills enough on this world";
    if (std::hypot(x, z) < 25.0) return "Too near the lander";
    if (std::hypot(x, z) > new_roam_m - 10.0) return "Too far out";
    if (!new_can_be(p.ground, x, z) || new_slope(p.ground, x, z) > 0.30) return "The ground is not level enough";
    for (const auto& a : m.at) if (std::hypot(a.x - x, a.z - z) < warm_apart_m) return "Too near another mill. Each needs clean wind";
    if (house) {   // docs/LOST_COLONIES_MK1.md
        bool near = std::hypot(house->x - x, house->z - z) < 24.0 || std::hypot(house->guest[0] - x, house->guest[1] - z) < 16.0;
        for (const auto& t : house->stems) near = near || std::hypot(t.x - x, t.z - z) < 14.0;
        if (near) return "Somebody lived here. Leave them room";
    }
    for (const auto& t : p.sights) if (std::hypot(t.x - x, t.z - z) < 16.0) return "Too near something worth keeping";
    return {};
}
// For a new one only: where water will stand one day. A place with a house on it stays dry.
inline std::string warm_ground_blocker(const NewPlace& p, const WarmMills& m, int all, double x, double z, const ColonyPlace* house = nullptr) {
    if (auto why = warm_blocker(p, m, all, x, z, house); !why.empty()) return why;
    return !house && p.ground.drop != 0.0 && new_height(p.ground, x, z) < 0.6 ? "Too low. Water will stand here once the ice melts" : "";
}
inline constexpr double warm_mill_wide_m = 1.9;
// Where the next one goes up: nine metres ahead of the rover, where its eye can see it, or as near to ahead as the ground allows.
inline std::array<double, 2> warm_mill_spot(const NewPlace& p, const WarmMills& m, int all, double x, double z, double yaw, const ColonyPlace* house = nullptr) {
    for (const double off : {0.0, 0.3, -0.3, 0.6, -0.6, 1.1, -1.1, 1.7, -1.7, 2.4, -2.4, 3.14159})
        if (const double a = x + 9.0 * std::cos(yaw + off), b = z - 9.0 * std::sin(yaw + off); warm_ground_blocker(p, m, all, a, b, house).empty()) return {a, b};
    return {x, z};
}
}  // namespace everward::simulation
