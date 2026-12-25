#pragma once
// Whole Flight Mk I (docs/WHOLE_FLIGHT_MK1.md). Versioned gameplay balance (v1).
//
// Welded, the wreck and its stern fly as one craft: the same flight as before (free_flight.hpp),
// on the stern's engine, with the weight of both. Its position is the point it turns about.
// Out there is a rock on the same orbit: solid, and shaped by one function that the picture
// is built from too, so that what the player sees is what the hull touches.
#include "everward/simulation/docking.hpp"

namespace everward::simulation {
inline constexpr double stern_dry_kg = 900.0;
// The stern's reactor heats the gas before any jet lets it go, so a kilogram does four times
// as much. Two doors behind the engine turn half its push round to brake with.
inline constexpr FlightCraft whole_craft{{2600.0, 420.0, 420.0}, 1300.0, 3000.0, 3.0, 1500.0, 3.6};
// With the main engine mended (docs/FREIGHT_MK1.md) it pushes the way it was built to, on a hotter jet.
inline constexpr FlightCraft whole_craft_mended{{11000.0, 420.0, 420.0}, 3200.0, 4500.0, 3.0, 1500.0, 3.6};
inline constexpr double whole_pivot_m = 2.9;      // from the middle of the wreck back to where it turns

inline FlightState whole_home(double gas_kg) {
    auto s = docked_state(gas_kg);
    for (std::size_t i = 0; i < 3; ++i) s.position_m[i] += stern_axis[i] * whole_pivot_m;
    return s;
}
inline std::array<double, 3> whole_point_m(const FlightState& s, double ahead_m) {
    const auto nose = flight_to_world(s.attitude, {1.0, 0.0, 0.0});
    return {s.position_m[0] + nose[0] * ahead_m, s.position_m[1] + nose[1] * ahead_m, s.position_m[2] + nose[2] * ahead_m};
}
inline std::array<double, 3> whole_front_m(const FlightState& s) { return whole_point_m(s, whole_pivot_m); }
inline std::array<double, 3> whole_stern_m(const FlightState& s) { return whole_point_m(s, whole_pivot_m - dock_centres_m); }

// The rock.
inline constexpr std::array<double, 3> rock_centre_m{150.0, -905.0, 96.0};
inline constexpr std::array<double, 3> rock_half_m{33.0, 21.0, 17.0};
inline constexpr double rock_reach_m = 16.0, rock_reach_mps = 0.35;
inline constexpr double rock_bounce = 0.2;
inline constexpr double rock_haul_m = 40.0;       // the hauler works the rock from this near
struct RockBowl { std::array<double, 3> way; double wide, deep; };   // unit direction, half-angle (rad), depth (m)
inline constexpr std::array<RockBowl, 9> rock_bowls{{
    {{0.2673, 0.5345, 0.8018}, 0.52, 3.6}, {{-0.8018, 0.5345, 0.2673}, 0.30, 2.2}, {{0.6667, 0.6667, -0.3333}, 0.26, 1.7},
    {{-0.3333, 0.6667, -0.6667}, 0.40, 2.6}, {{-0.4243, 0.5657, 0.7071}, 0.20, 1.5}, {{0.8571, 0.2857, 0.4286}, 0.22, 1.6},
    {{0.4286, -0.8571, 0.2857}, 0.46, 3.0}, {{-0.6667, -0.6667, 0.3333}, 0.28, 2.0}, {{0.0, 0.9600, -0.2800}, 0.17, 1.2}}};

// How far the ground is from the middle, that way. The way is a unit vector in flight axes.
inline double rock_radius_m(const std::array<double, 3>& way) {
    const auto& [x, y, z] = way;
    double r = 1.0 / std::sqrt(x * x / (rock_half_m[0] * rock_half_m[0]) + y * y / (rock_half_m[1] * rock_half_m[1]) + z * z / (rock_half_m[2] * rock_half_m[2]));
    // It was two rocks once: a waist, and shoulders that do not match.
    r *= 1.0 - 0.13 * std::exp(-(x - 0.12) * (x - 0.12) / 0.06) + 0.06 * std::sin(3.1 * x + 1.3 * y + 0.4) + 0.045 * std::sin(4.3 * y - 2.7 * z + 1.9) + 0.035 * std::sin(6.1 * z + 3.7 * x * y + 0.8);
    for (const auto& b : rock_bowls) {
        const double d = std::acos(std::clamp(x * b.way[0] + y * b.way[1] + z * b.way[2], -1.0, 1.0)) / b.wide;
        if (d < 1.9) r += d < 1.0 ? b.deep * (1.22 * d * d * (3.0 - 2.0 * d) * 0.5 + 0.61 * d * d - 1.0) : 0.22 * b.deep * (1.0 - (d - 1.0) / 0.9) * (1.0 - (d - 1.0) / 0.9);
    }
    return r;
}
struct RockTouch { double gap_m{1e18}; std::array<double, 3> out{}; };
// Clear space between the hull, a capsule along the ship, and the ground.
inline RockTouch rock_touch(const FlightState& s) {
    RockTouch t;
    for (int i = 0; i <= 8; ++i) {
        auto p = whole_point_m(s, whole_pivot_m + 1.0 - (dock_centres_m + 1.0 + stern_half_length_m - stern_radius_m) * i / 8.0);
        for (std::size_t k = 0; k < 3; ++k) p[k] -= rock_centre_m[k];
        const double far = std::hypot(p[0], p[1], p[2]);
        const std::array<double, 3> out = far > 1e-9 ? std::array<double, 3>{p[0] / far, p[1] / far, p[2] / far} : std::array<double, 3>{0.0, 0.0, 1.0};
        const double gap = far - rock_radius_m(out) - flight_hull_radius_m;
        if (gap < t.gap_m) t = {gap, out};
    }
    return t;
}
inline double rock_gap_m(const FlightState& s) { return rock_touch(s).gap_m; }
// Keeps the probe outside the rock. Returns how fast it struck, or 0.
inline double rock_contact_v1(FlightState& s) {
    double hardest = 0.0;
    // Moving off one point can bring another closer: a few goes settle it.
    for (int n = 0; n < 12; ++n) {
        const auto t = rock_touch(s);
        if (t.gap_m >= 0.0) break;
        double into = 0.0;
        for (std::size_t i = 0; i < 3; ++i) {s.position_m[i] += t.out[i] * (1e-6 - t.gap_m); into -= s.velocity_mps[i] * t.out[i];}
        if (into <= 0.0) continue;
        for (std::size_t i = 0; i < 3; ++i) s.velocity_mps[i] += t.out[i] * into * (1.0 + rock_bounce);
        hardest = std::max(hardest, into);
    }
    return hardest;
}
inline bool rock_reached(const FlightState& s) {
    return std::hypot(s.velocity_mps[0], s.velocity_mps[1], s.velocity_mps[2]) <= rock_reach_mps && rock_gap_m(s) <= rock_reach_m;
}

// The hauler leaves and comes back along the orbit, so the computer holds the ship level and still for it.
inline FlightState whole_level_step_v1(const FlightState& s, double dry_kg) {
    FlightAim aim;
    aim.rate_rps = turn_home_rps(s, 0.12);
    return flight_step_v1(s, {}, flight_schemes[1], dry_kg, &aim, whole_craft);
}
inline bool flight_still(const FlightState& s) {
    return std::hypot(s.velocity_mps[0], s.velocity_mps[1], s.velocity_mps[2]) < 0.03 && std::hypot(s.rate_rps[0], s.rate_rps[1], s.rate_rps[2]) < 0.01;
}
inline bool whole_level(const FlightState& s) {
    const auto w = dock_attitude();
    double dot = 0.0; for (std::size_t i = 0; i < 4; ++i) dot += w[i] * s.attitude[i];
    return std::abs(dot) > 0.9998 && flight_still(s);
}
}  // namespace everward::simulation
