#pragma once
// Departure Mk I (docs/DEPARTURE_MK1.md), slice 1. Versioned gameplay balance (v1).
//
// What it takes to leave: climb clear of the basin rim, then fly level while the
// thrust carries whatever weight the growing speed does not carry yet. Airless
// body, constant thrust and gas flow, mass falling as the gas goes.
#include "everward/simulation/last_answers.hpp"
#include <algorithm>
#include <cmath>

namespace everward::simulation {
inline constexpr double crash_world_radius_m = 90000.0;
inline constexpr double ascent_rim_m = 60.0;     // the basin rim, with room to spare
inline constexpr double ascent_max_gas_kg = 2000.0;
inline constexpr double ascent_step_s = 0.25;

struct AscentPlan {
    bool valid{};
    double gas_kg{}, burn_s{}, orbit_mps{};
};
inline double orbital_speed_mps(double g) { return std::sqrt(g * crash_world_radius_m); }

// Gas burnt by a wreck of this take-off mass on its way to orbital speed;
// negative when its thrust cannot carry it there.
inline double ascent_burn_kg_v1(double take_off_kg, double thrust_n, double flow_kg_s, double g) {
    for (const double x : {take_off_kg, thrust_n, flow_kg_s, g}) if (!std::isfinite(x) || x <= 0.0) return -1.0;
    const double n = thrust_n / (take_off_kg * g);
    if (n <= 1.0) return -1.0;
    // Boost, then coast up to the rim: the speed for it, dearer the closer thrust is to weight.
    double t = std::sqrt(2.0 * g * ascent_rim_m) / std::sqrt(1.0 - 1.0 / n) * take_off_kg / thrust_n;
    const double orbit = orbital_speed_mps(g);
    for (double v = 0.0; v < orbit;) {
        const double mass = take_off_kg - flow_kg_s * t;
        if (mass <= 0.0) return -1.0;
        const double push = thrust_n / mass, up = g - v * v / crash_world_radius_m;
        if (push <= up) return -1.0;
        const double along = std::sqrt(push * push - up * up);
        const double dt = std::min(ascent_step_s, (orbit - v) / along);
        v = dt < ascent_step_s ? orbit : v + along * dt;
        t += dt;
    }
    return flow_kg_s * t;
}
// The gas a launch needs, counting that the gas has to be lifted as well.
inline AscentPlan ascent_plan_search_v1(double dry_kg, double thrust_n, double flow_kg_s, double g) {
    AscentPlan p;
    for (const double x : {dry_kg, thrust_n, flow_kg_s, g}) if (!std::isfinite(x) || x <= 0.0) return p;
    // More gas on board never makes the burn cheaper, so step up to the first load that is enough.
    double gas = 0.0;
    for (int i = 0; i < 400; ++i) {
        const double burnt = ascent_burn_kg_v1(dry_kg + gas, thrust_n, flow_kg_s, g);
        if (burnt < 0.0 || burnt > ascent_max_gas_kg) return p;
        if (burnt - gas < 1e-9) break;
        gas = burnt;
    }
    if (ascent_burn_kg_v1(dry_kg + gas, thrust_n, flow_kg_s, g) - gas > 1e-3) return p;
    return {true, gas, gas / flow_kg_s, orbital_speed_mps(g)};
}
// The same answer, looked up when it was only just worked out.
inline AscentPlan ascent_plan_v1(double dry_kg, double thrust_n, double flow_kg_s, double g) {
    thread_local LastAnswers<AscentPlan, 4> kept;
    return kept({dry_kg, thrust_n, flow_kg_s, g}, [&] { return ascent_plan_search_v1(dry_kg, thrust_n, flow_kg_s, g); });
}
// The launch flies on two nozzles: the installed thruster and one cast to match
// it, on the same gas. That doubles thrust and flow, so no thruster is too weak.
inline constexpr double launch_nozzles = 2.0;
inline AscentPlan departure_plan_v1(double dry_kg, double thrust_n, double flow_kg_s, double g) {
    return ascent_plan_v1(dry_kg, launch_nozzles * thrust_n, launch_nozzles * flow_kg_s, g);
}
// Where the wreck is at a moment of the burn, for the view and the instruments: a
// smooth climb well over the peaks round the basin in the first sixth and a slow
// rise after it, while the speed grows to orbital speed. The gas and the time are the plan's; only the
// shape in between is drawn.
inline constexpr double departure_end_height_m = 2000.0;
inline constexpr double departure_clear_height_m = 160.0;   // the highest peak stands about 130 m over the floor
inline constexpr double departure_clear_share = 0.16;
struct DepartureState { double height_m{}, along_m{}, speed_mps{}; bool in_orbit{}; };
inline DepartureState departure_state_v1(const AscentPlan& p, double seconds) {
    if (!p.valid || p.burn_s <= 0.0) return {};
    const double u = std::clamp(seconds / p.burn_s, 0.0, 1.0);
    const double climb = std::clamp(u / departure_clear_share, 0.0, 1.0), ease = climb * climb * (3.0 - 2.0 * climb);
    return {departure_clear_height_m * ease + (departure_end_height_m - departure_clear_height_m) * u * u, p.orbit_mps * p.burn_s * u * u / 2.0, p.orbit_mps * u, u >= 1.0};
}
}  // namespace everward::simulation
