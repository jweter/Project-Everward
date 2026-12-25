#pragma once
// Departure Mk I (docs/DEPARTURE_MK1.md), slice 1. Versioned gameplay balance (v1).
//
// What it takes to leave: climb clear of the basin rim, then fly level while the
// thrust carries whatever weight the growing speed does not carry yet. Airless
// body, constant thrust and gas flow, mass falling as the gas goes.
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
inline AscentPlan ascent_plan_v1(double dry_kg, double thrust_n, double flow_kg_s, double g) {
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
}  // namespace everward::simulation
