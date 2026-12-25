#pragma once
// Change of Body Mk I (docs/CHANGE_OF_BODY_MK1.md). Versioned gameplay balance (v1).
//
// A second probe hangs in the ring of the dock, whole and dark. Wake it, and it is somebody else
// (first_successor.hpp). Or move into it: then it is the player who opens its eye, in a body that
// is lighter, holds less gas and does one thing better. The old body stays behind as a machine
// that does what it was told, and the player can change between the two from then on.
#include "everward/simulation/dock_frame.hpp"
#include "everward/simulation/first_successor.hpp"

namespace everward::simulation {
// Its jets are the old ones; the engine is smaller and has far less to push.
inline FlightCraft body_craft(std::string_view better) {
    FlightCraft c = whole_craft_mended;
    c.thrust_n[0] = 6000.0;
    c.torque_nm = 800.0;
    c.exhaust_mps = successor_form(better).exhaust_mps;
    return c;
}
inline double body_rock_hold_kg(std::string_view better) { return hauler_hold_kg * successor_form(better).hold; }

// Why the player cannot move, "" when they can. own_gas_kg: what the old body can give.
inline std::string body_blocker(const DockWorks& w, const SpaceDock& d, double own_gas_kg) {
    if (!w.child.begun()) return "There is no other body";
    if (w.body.begun()) return "You have moved once. This one is for somebody else";
    return successor_wake_blocker(w, d, own_gas_kg);
}
inline SuccessorWoke body_take(DockWorks& w, SpaceDock& d, double own_gas_kg) {
    if (!body_blocker(w, d, own_gas_kg).empty()) return {};
    const auto woke = successor_wake(w, d, own_gas_kg);
    if (woke.ok) { w.body = std::move(w.child); w.child = {}; }
    return woke;
}

// Where it hangs: its middle in the middle of the ring, nose outward.
inline constexpr double body_ahead_m = 0.75;      // where it turns, ahead of its middle
inline FlightState body_in_ring(double gas_kg) {
    const auto o = dock_frame();
    FlightState s;
    for (std::size_t i = 0; i < 3; ++i) s.position_m[i] = o.base[i] + o.up[i] * dock_ring_up_m + o.out[i] * body_ahead_m;
    // From the axes (nose, left, deck up) as columns.
    const auto &x = o.out, &y = o.side, &z = o.up;
    const double w = 0.5 * std::sqrt(std::max(0.0, 1.0 + x[0] + y[1] + z[2]));
    if (w > 1e-3) s.attitude = {w, (y[2] - z[1]) / (4.0 * w), (z[0] - x[2]) / (4.0 * w), (x[1] - y[0]) / (4.0 * w)};
    else s.attitude = facing(o.out);
    double n = 0.0; for (const double q : s.attitude) n += q * q;
    for (auto& q : s.attitude) q /= std::sqrt(n);
    s.gas_kg = gas_kg;
    return s;
}

// Slow enough to be left: its own jets stop the rest.
inline bool slow_enough_to_leave(const FlightState& s) {
    return std::hypot(s.velocity_mps[0], s.velocity_mps[1], s.velocity_mps[2]) < 0.15 && std::hypot(s.rate_rps[0], s.rate_rps[1], s.rate_rps[2]) < 0.05;
}
// Still in the ring, where the next one is to hang.
inline bool in_ring(const FlightState& s) {
    const auto o = dock_frame();
    double far = 0.0;
    for (std::size_t i = 0; i < 3; ++i) far += std::pow(s.position_m[i] - o.base[i] - o.up[i] * dock_ring_up_m, 2);
    return far < 144.0;
}

inline constexpr double hull_core_m = dock_centres_m + 1.0 + stern_half_length_m - stern_radius_m;   // of the capsule in rock_touch
inline constexpr double hull_long_m = hull_core_m + 2.0 * flight_hull_radius_m;
// Clear space between two hulls.
inline RockTouch legacy_touch(const FlightState& s, const FlightState& old) {
    const auto a = whole_point_m(s, whole_pivot_m + 1.0), b = whole_point_m(s, whole_pivot_m + 1.0 - hull_core_m);
    const auto c = whole_point_m(old, whole_pivot_m + 1.0), d = whole_point_m(old, whole_pivot_m + 1.0 - hull_core_m);
    const auto less = [](const std::array<double, 3>& p, const std::array<double, 3>& q) { return std::array<double, 3>{p[0] - q[0], p[1] - q[1], p[2] - q[2]}; };
    const auto dot = [](const std::array<double, 3>& p, const std::array<double, 3>& q) { return p[0] * q[0] + p[1] * q[1] + p[2] * q[2]; };
    const auto u = less(b, a), v = less(d, c), r = less(a, c);
    const double uu = dot(u, u), vv = dot(v, v), uv = dot(u, v), ur = dot(u, r), vr = dot(v, r), flat = uu * vv - uv * uv;
    double g = flat > 1e-9 * uu * vv ? std::clamp((uv * vr - ur * vv) / flat, 0.0, 1.0) : 0.5;
    double h = (uv * g + vr) / vv;
    if (h < 0.0 || h > 1.0) { h = std::clamp(h, 0.0, 1.0); g = std::clamp((uv * h - ur) / uu, 0.0, 1.0); }
    std::array<double, 3> out{};
    for (std::size_t i = 0; i < 3; ++i) out[i] = r[i] + u[i] * g - v[i] * h;
    const double far = std::hypot(out[0], out[1], out[2]);
    if (far > 1e-9) for (auto& x : out) x /= far; else out = {0.0, 0.0, 1.0};
    return {far - 2.0 * flight_hull_radius_m, out};
}
// Keeps them apart. Returns how fast it struck, or 0. The old one is held still by its own jets.
inline double legacy_contact_v1(FlightState& s, const FlightState& old) {
    double hardest = 0.0;
    for (int n = 0; n < 12; ++n) {
        const auto t = legacy_touch(s, old);
        if (t.gap_m >= 0.0) break;
        double into = 0.0;
        for (std::size_t i = 0; i < 3; ++i) { s.position_m[i] += t.out[i] * (1e-6 - t.gap_m); into -= s.velocity_mps[i] * t.out[i]; }
        if (into <= 0.0) continue;
        for (std::size_t i = 0; i < 3; ++i) s.velocity_mps[i] += t.out[i] * into * (1.0 + rock_bounce);
        hardest = std::max(hardest, into);
    }
    return hardest;
}
}  // namespace everward::simulation
