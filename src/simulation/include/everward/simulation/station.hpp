#pragma once
// Station Modules Mk I (docs/STATION_MODULES_MK1.md). Versioned gameplay balance (v1).
//
// A boom grows out of the dock. Every level of the control center opens one more place on it, and
// the player chooses what goes there. The dock makes a module and lets it out; then somebody has to
// put it in its place: the player at the controls of the tug, or the tug alone, which takes longer.
#include "everward/simulation/great_ship.hpp"
#include "everward/simulation/star_swarm.hpp"
#include <algorithm>
#include <array>
#include <cmath>
#include <cstddef>
#include <string>
#include <string_view>
#include <vector>

namespace everward::simulation {
inline constexpr std::array<std::string_view, 5> station_kinds{{"foundry", "laboratory", "hangar", "observatory", "receiver"}};
inline constexpr int station_places_most = 6;
inline constexpr double module_iron_kg = 300.0, module_more_iron_kg = 150.0, module_heavy_kg = 24.0, module_make_s = 1800.0;
inline constexpr double module_tow_s = 1800.0;             // the tug alone: slowly and carefully
inline constexpr double foundry_share = 0.002;             // heavy metal a foundry finds in a kilogram of common rock
inline constexpr double laboratory_gain = 0.5;             // programs, for each laboratory
inline constexpr std::size_t hangar_berths = 2;            // freighters, for each hangar
inline constexpr std::array<double, 4> observatory_share{{0.0, 0.5, 0.8, 1.0}};   // how well the sky is seen, by their number

// Sun Collectors Mk I (docs/SUN_COLLECTORS_MK1.md). A receiver spins mirrors of thin film and lets them
// go; they fly some way off and send it their light. What the light does is the player's choice.
inline constexpr std::array<std::string_view, 3> light_jobs{{"dig", "build", "study"}};
inline constexpr int collectors_each = 12;                 // that one receiver can take the light and the heat of
inline constexpr double collector_iron_kg = 80.0, collector_make_s = 600.0, collector_gain = 0.03;
inline constexpr double collector_area_m2 = 700.0, collector_arrives = 0.42, collector_sun_w_m2 = 1361.0;
inline constexpr double collector_w = collector_area_m2 * collector_sun_w_m2 * collector_arrives;   // at the dock, each
inline constexpr double collector_star_share = collector_area_m2 / 2.812e23;   // of all its star gives: the sphere one astronomical unit out

struct Station {
    std::vector<int> modules;        // of station_kinds, in the order of their places
    int adrift{-1};                  // the one that is out of the dock and not yet in its place
    double tow_s{-1.0};              // the tug is at it alone since; below zero while it is not
    int collectors{};                // that fly
    double spin_s{-1.0};             // on the next one; below zero while none is begun
    bool spinning{};                 // the player's order: go on making them
    int light{};                     // of light_jobs: where it goes
    StarSwarm swarm;                 // star_swarm.hpp: what flies round the sun itself
    GreatYard great;                 // great_ship.hpp: what is built near the sun with that light
    double foundry_kg{};             // heavy metal from common rock, all of it
    [[nodiscard]] int count(int kind) const { return static_cast<int>(std::count(modules.begin(), modules.end(), kind)); }
    [[nodiscard]] int collectors_most() const { return collectors_each * count(4); }
    [[nodiscard]] int collectors_paid() const { return collectors + (spin_s >= 0.0); }
    [[nodiscard]] double light_most() const { return 1.0 + collector_gain * collectors + swarm.gain() + great.gain_most(); }      // on whichever job, at the very most
    [[nodiscard]] double light_gain(int job) const { return 1.0 + (job == light ? collector_gain * collectors : 0.0) + swarm.gain() + great.gain(job); }
    [[nodiscard]] double sky_share() const { return observatory_share[static_cast<std::size_t>(std::min(3, count(3)))]; }
    [[nodiscard]] int out() const { return static_cast<int>(modules.size()) + (adrift >= 0); }   // that were made
};
inline int station_kind(std::string_view id) {
    for (std::size_t i = 0; i < station_kinds.size(); ++i) if (station_kinds[i] == id) return static_cast<int>(i);
    return -1;
}
inline int station_places(int center_level) { return std::clamp(center_level, 0, station_places_most); }
// The nth module takes more than the one before it.
inline double module_iron_at_kg(int n) { return module_iron_kg + module_more_iron_kg * (n - 1); }
inline double module_iron_total_kg(int n) { return module_iron_kg * n + module_more_iron_kg * n * (n - 1) / 2.0; }
inline bool station_valid(const Station& s) {
    const int kinds = static_cast<int>(station_kinds.size());
    if (s.modules.size() > static_cast<std::size_t>(station_places_most) || s.adrift < -1 || s.adrift >= kinds) return false;
    for (const int k : s.modules) if (k < 0 || k >= kinds) return false;
    if (!std::isfinite(s.tow_s) || (s.tow_s != -1.0 && (s.adrift < 0 || s.tow_s < 0.0 || s.tow_s >= module_tow_s))) return false;
    if (s.light < 0 || s.light >= static_cast<int>(light_jobs.size()) || s.collectors < 0 || s.collectors_paid() > s.collectors_most()) return false;
    if (!std::isfinite(s.spin_s) || (s.spin_s != -1.0 && (s.spin_s < 0.0 || s.spin_s >= collector_make_s))) return false;
    if (s.count(4) == 0 && (s.spinning || s.light != 0 || s.swarm.out() > 0)) return false;
    if (!swarm_valid(s.swarm) || !great_valid(s.great) || (s.great.out() > 0 && s.swarm.marks() < 1)) return false;
    return std::isfinite(s.foundry_kg) && s.foundry_kg >= 0.0 && (s.foundry_kg == 0.0 || s.count(0) > 0);
}
inline void station_place(Station& s) {
    s.modules.push_back(s.adrift); s.adrift = -1; s.tow_s = -1.0;
}
inline void station_step_v1(Station& s, double dug_kgps, double dt) {
    swarm_step_v1(s.swarm, dt);
    great_step_v1(s.great, s.swarm.share(), dt);
    s.foundry_kg += foundry_share * dug_kgps * s.count(0) * dt;
    if (s.tow_s < 0.0) return;
    s.tow_s += dt;
    if (s.tow_s + 1e-9 >= module_tow_s) station_place(s);
}

// The tug under the player's hand. Never part of a save: a loaded game finds the module where it
// was let out. Metres from its place, in the place's own axes: x along the boom, y across it, and
// z straight out. An axis nobody asks anything of is brought to rest by the tug itself.
inline constexpr double tug_push_mps2 = 0.16, tug_brake_mps2 = 0.10, tug_most_mps = 2.5;
inline constexpr double tug_latch_mps = 0.40, tug_latch_m = 0.45, tug_reach_m = 45.0, tug_wide_m = 2.4;
struct Tug {
    std::array<double, 3> at_m{{-7.0, 5.0, 26.0}}, velocity_mps{{0.25, -0.15, 0.0}};
    std::array<int, 3> push{};
    std::string stopped;             // what the last touch came to
    int knocks{};
    [[nodiscard]] double off_m() const { return std::hypot(at_m[0], at_m[1]); }
    [[nodiscard]] double speed_mps() const { return std::hypot(velocity_mps[0], velocity_mps[1], velocity_mps[2]); }
};
// True when the latches have closed.
inline bool tug_step_v1(Tug& t, double dt) {
    for (std::size_t i = 0; i < 3; ++i) {
        double& v = t.velocity_mps[i];
        if (t.push[i] != 0) v = std::clamp(v + t.push[i] * tug_push_mps2 * dt, -tug_most_mps, tug_most_mps);
        else v = v > 0.0 ? std::max(0.0, v - tug_brake_mps2 * dt) : std::min(0.0, v + tug_brake_mps2 * dt);
        t.at_m[i] += v * dt;
        if (std::abs(t.at_m[i]) > tug_reach_m) { t.at_m[i] = std::copysign(tug_reach_m, t.at_m[i]); v = 0.0; t.stopped = "That is as far as the tug goes"; }
    }
    if (t.at_m[2] > 0.0) return false;
    const double off = t.off_m(), hard = t.speed_mps();
    t.at_m[2] = 0.0;
    if (off <= tug_latch_m && hard <= tug_latch_mps) return true;
    t.stopped = off > tug_latch_m ? (off < tug_wide_m ? "Not quite over the latches" : "That is the boom, not its place") : "Too fast for the latches";
    t.velocity_mps[2] = std::max(0.25, 0.4 * std::abs(t.velocity_mps[2]));
    ++t.knocks;
    return false;
}
}  // namespace everward::simulation
