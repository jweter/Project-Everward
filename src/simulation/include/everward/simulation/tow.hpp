#pragma once
// Tow Mk I (docs/NO_LOST_PROGRESS.md). Versioned gameplay balance (v1).
//
// An empty tank in orbit is never the end of a game. The hauler, the stern's small lander, comes
// after the probe and pushes it home: to the front of the break while the halves are apart, to
// the rock once they are one.
#include "everward/simulation/whole_flight.hpp"

namespace everward::simulation {
inline constexpr double tow_empty_kg = 0.05;      // as good as nothing in the tank
inline constexpr double tow_gas_kg = 10.0;        // from the stern's tanks, so that the computer can dock
inline constexpr double tow_front_m = 7.0;        // where it lets go, in front of the break
inline constexpr double tow_wide_m = 8.0;         // how far out it goes round the stern
inline constexpr double tow_rock_m = 13.0, tow_dock_m = 34.0;   // from the rock's ground: a bare one, and one with a dock on it

inline double tow_len(const std::array<double, 3>& v) { return std::hypot(v[0], v[1], v[2]); }
// Far away it goes faster, so that nobody waits much longer than a minute.
inline double tow_fast_mps(double far_m) { return std::max(1.5, far_m / 50.0); }
inline void tow_push_v1(FlightState& s, const std::array<double, 3>& way, double fast) {
    const double far = tow_len(way), want = std::min(fast, 0.25 * far + 0.15), most = std::max(0.5, fast / 6.0) * flight_step_s;
    std::array<double, 3> dv{};
    for (std::size_t i = 0; i < 3; ++i) dv[i] = (far > 1e-9 ? way[i] / far * want : 0.0) - s.velocity_mps[i];
    const double turn = tow_len(dv), share = turn > most ? most / turn : 1.0;
    for (std::size_t i = 0; i < 3; ++i) {s.velocity_mps[i] += dv[i] * share; s.position_m[i] += s.velocity_mps[i] * flight_step_s; s.rate_rps[i] = 0.0;}
}
// One step toward the front of the break, round the stern and not through it. True once it is there.
inline bool tow_to_break_v1(FlightState& s, double fast) {
    const auto d = dock_offset(s);
    std::array<double, 3> out{0.0, 0.0, 1.0}, way{};
    if (d.off_line_m > 0.1) for (std::size_t i = 0; i < 3; ++i) out[i] = d.off_m[i] / d.off_line_m;
    const bool beside = d.along_m > -3.0;
    if (beside && d.off_line_m < tow_wide_m - 2.0) for (std::size_t i = 0; i < 3; ++i) way[i] = out[i] * (tow_wide_m - d.off_line_m);
    else for (std::size_t i = 0; i < 3; ++i) way[i] = stern_axis[i] * (-tow_front_m - d.along_m) - d.off_m[i] + (beside ? out[i] * tow_wide_m : 0.0);
    if (!beside && tow_len(way) < 1.0 && tow_len(s.velocity_mps) < 0.6) return true;
    tow_push_v1(s, way, fast);
    return false;
}
// It knocked against something on the way to the rock: a push to the side, always the same one, takes it round.
inline void tow_round_v1(FlightState& s) {
    const double x = rock_centre_m[0] - s.position_m[0], y = rock_centre_m[1] - s.position_m[1], z = rock_centre_m[2] - s.position_m[2];
    // Square to the way, and as near to straight up as that gets; right above or below the rock, along x.
    const double far = std::max(std::hypot(x, y, z), 1e-9), flat = std::hypot(x, y);
    const std::array<double, 3> side = flat > 0.05 * far ? std::array<double, 3>{-x * z / (flat * far), -y * z / (flat * far), flat / far} : std::array<double, 3>{1.0, 0.0, 0.0};
    for (std::size_t i = 0; i < 3; ++i) s.velocity_mps[i] += 2.0 * side[i];
}
// One step toward the rock. True once it lies still beside it.
inline bool tow_to_rock_v1(FlightState& s, double fast, double gap_m) {
    const double left = rock_gap_m(s) - gap_m;
    if (left < 1.0 && tow_len(s.velocity_mps) < 0.6) {s.velocity_mps = s.rate_rps = {}; return true;}
    std::array<double, 3> way{};
    for (std::size_t i = 0; i < 3; ++i) way[i] = rock_centre_m[i] - s.position_m[i];
    const double far = tow_len(way);
    for (auto& x : way) x *= std::max(left, 0.0) / std::max(far, 1e-9);
    tow_push_v1(s, way, fast);
    return false;
}
}  // namespace everward::simulation
