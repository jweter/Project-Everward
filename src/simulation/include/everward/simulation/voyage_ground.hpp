#pragma once
// The ground of every place the probe can stand beside (docs/VOYAGE_MK1.md). Each is one or two
// lumps of the first rock's own shape, stretched and turned. The picture is built from the same
// lumps. Wherever the ship is, that place's middle is at rock_centre_m in flight axes.
#include "everward/simulation/whole_flight.hpp"

namespace everward::simulation {
struct GroundLobe { std::array<double, 3> stretch, middle_m, turn_rad; };   // turned about x, y and z, in the order y, x, z
inline std::array<double, 3> lobe_axis(const GroundLobe& l, std::size_t k) {
    const double cx = std::cos(l.turn_rad[0]), sx = std::sin(l.turn_rad[0]), cy = std::cos(l.turn_rad[1]), sy = std::sin(l.turn_rad[1]), cz = std::cos(l.turn_rad[2]), sz = std::sin(l.turn_rad[2]);
    if (k == 0) return {cy * cz + sy * sx * sz, cx * sz, -sy * cz + cy * sx * sz};
    if (k == 1) return {-cy * sz + sy * sx * cz, cx * cz, sy * sz + cy * sx * cz};
    return {sy * cx, -sx, cy * cx};
}
inline constexpr std::array<GroundLobe, 1> ground_dock{{{{1.0, 1.0, 1.0}, {}, {}}}};
inline constexpr std::array<GroundLobe, 2> ground_ahead{{{{1.45, 1.95, 2.1}, {-26.9, 0.0, 0.0}, {}}, {{1.15, 1.35, 1.45}, {41.2, 5.2, 4.3}, {2.0, 0.7, 1.1}}}};
inline constexpr std::array<GroundLobe, 1> ground_low{{{{0.66, 0.80, 0.70}, {}, {}}}};
inline constexpr std::array<GroundLobe, 1> ground_high{{{{4.3, 5.6, 6.0}, {}, {}}}};
inline constexpr std::array<GroundLobe, 1> ground_steep{{{{1.20, 0.62, 0.50}, {}, {}}}};
struct Ground { const GroundLobe* lobes; std::size_t count; };
inline Ground ground_of(int place) {
    if (place == 0) return {ground_ahead.data(), 2};
    if (place == 1) return {ground_low.data(), 1};
    if (place == 2) return {ground_high.data(), 1};
    if (place == 3) return {ground_steep.data(), 1};
    return {ground_dock.data(), 1};
}
// Clear space from a point to one lump, straight toward its middle. p: from the middle of the place.
inline RockTouch lobe_touch(const GroundLobe& l, const std::array<double, 3>& p) {
    const std::array<double, 3> d{p[0] - l.middle_m[0], p[1] - l.middle_m[1], p[2] - l.middle_m[2]};
    const double far = std::hypot(d[0], d[1], d[2]);
    if (far < 1e-9) return {-rock_half_m[2] * l.stretch[2], {0.0, 0.0, 1.0}};
    std::array<double, 3> q{};
    for (std::size_t k = 0; k < 3; ++k) { const auto a = lobe_axis(l, k); q[k] = (a[0] * d[0] + a[1] * d[1] + a[2] * d[2]) / l.stretch[k]; }
    const double n = std::hypot(q[0], q[1], q[2]);
    return {far - rock_radius_m({q[0] / n, q[1] / n, q[2] / n}) * far / n, {d[0] / far, d[1] / far, d[2] / far}};
}
inline RockTouch ground_touch(int place, const std::array<double, 3>& p) {
    RockTouch t;
    const auto g = ground_of(place);
    for (std::size_t i = 0; i < g.count; ++i) if (const auto one = lobe_touch(g.lobes[i], p); one.gap_m < t.gap_m) t = one;
    return t;
}
// The outermost ground that way from the middle of the place.
inline double ground_radius_m(int place, const std::array<double, 3>& way) {
    double far = 1.2 * voyage_place(place).across_m;
    if (place < 0) return rock_radius_m(way);
    for (int i = 0; i < 200; ++i) {
        const double gap = ground_touch(place, {way[0] * far, way[1] * far, way[2] * far}).gap_m;
        if (gap < 1e-4) break;
        far -= 0.6 * gap;       // a slanting lump is nearer than its middle tells
        if (far <= 0.0) return 0.0;
    }
    return far;
}
inline RockTouch place_touch(const FlightState& s, int place) {
    if (place < 0) return rock_touch(s);
    RockTouch t;
    for (int i = 0; i <= 8; ++i) {
        auto p = whole_point_m(s, whole_pivot_m + 1.0 - (dock_centres_m + 1.0 + stern_half_length_m - stern_radius_m) * i / 8.0);
        for (std::size_t k = 0; k < 3; ++k) p[k] -= rock_centre_m[k];
        auto one = ground_touch(place, p);
        one.gap_m -= flight_hull_radius_m;
        if (one.gap_m < t.gap_m) t = one;
    }
    return t;
}
inline double place_gap_m(const FlightState& s, int place) { return place_touch(s, place).gap_m; }
// Keeps the probe outside the ground. Returns how fast it struck, or 0.
inline double place_contact_v1(FlightState& s, int place) {
    if (place < 0) return rock_contact_v1(s);
    double hardest = 0.0;
    for (int n = 0; n < 12; ++n) {
        const auto t = place_touch(s, place);
        if (t.gap_m >= 0.0) break;
        double into = 0.0;
        for (std::size_t i = 0; i < 3; ++i) {s.position_m[i] += t.out[i] * (1e-6 - t.gap_m); into -= s.velocity_mps[i] * t.out[i];}
        if (into <= 0.0) continue;
        for (std::size_t i = 0; i < 3; ++i) s.velocity_mps[i] += t.out[i] * into * (1.0 + rock_bounce);
        hardest = std::max(hardest, into);
    }
    return hardest;
}
inline bool place_reached(const FlightState& s, int place) {
    return std::hypot(s.velocity_mps[0], s.velocity_mps[1], s.velocity_mps[2]) <= rock_reach_mps && place_gap_m(s, place) <= rock_reach_m;
}

// The attitude with the nose along a way, and the deck as near to up as it gets.
inline std::array<double, 4> facing(const std::array<double, 3>& nose) {
    const double level = std::hypot(nose[0], nose[1]), yaw = 0.5 * std::atan2(nose[1], nose[0]), tip = -0.5 * std::atan2(nose[2], level);
    return {std::cos(yaw) * std::cos(tip), -std::sin(yaw) * std::sin(tip), std::cos(yaw) * std::sin(tip), std::sin(yaw) * std::cos(tip)};
}
// One step of a way under the computer: it turns the nose to the place, and brakes at the end.
// Returns false once it stands there. gas_kg is what the brake took.
struct VoyageStep { bool there{}; double gas_kg{}; };
inline VoyageStep voyage_step_v1(Voyage& v, FlightState& s, double orbit_mps, double dry_kg, double dt, double exhaust_mps = voyage_exhaust_mps) {
    VoyageStep out;
    const double mass = dry_kg + s.gas_kg, brake = voyage_brake_s(v, orbit_mps, mass);
    v.left_s = std::max(0.0, v.left_s - dt);
    if (v.left_s < brake) out.gas_kg = std::min(s.gas_kg, voyage_brake_n / exhaust_mps * dt);
    s.gas_kg -= out.gas_kg;
    const auto leg = voyage_leg(v, orbit_mps, dry_kg + s.gas_kg);
    const double off = voyage_stand_m(v.to) + leg.out_m;
    for (std::size_t i = 0; i < 3; ++i) { s.position_m[i] = rock_centre_m[i] + v.side[i] * off; s.velocity_mps[i] = -v.side[i] * leg.mps; }
    // Round to face it, unhurried.
    const auto to = facing({-v.side[0], -v.side[1], -v.side[2]});
    double dot = 0.0; for (std::size_t i = 0; i < 4; ++i) dot += to[i] * s.attitude[i];
    const double sign = dot < 0.0 ? -1.0 : 1.0, angle = 2.0 * std::acos(std::clamp(std::abs(dot), 0.0, 1.0)), part = angle > 1e-6 ? std::min(1.0, 0.10 * dt / angle) : 1.0;
    double n = 0.0;
    for (std::size_t i = 0; i < 4; ++i) { s.attitude[i] = s.attitude[i] * (1.0 - part) + sign * to[i] * part; n += s.attitude[i] * s.attitude[i]; }
    for (auto& x : s.attitude) x /= std::sqrt(n);
    s.rate_rps = {};
    if (v.left_s > 0.0) return out;
    out.there = true;
    v.at = v.to; v.to = voyage_nowhere; v.left_s = 0.0; v.reached = false;
    if (v.at >= 0) v.been[static_cast<std::size_t>(v.at)] = true;
    s.velocity_mps = {};
    return out;
}
}  // namespace everward::simulation
