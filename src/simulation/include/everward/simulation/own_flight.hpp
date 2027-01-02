#pragma once
// Own Flight Mk I (docs/SHIP_DESIGN_MK1.md). Versioned gameplay balance (v1).
//
// The ships the player drew and had built, out of their berth. One of them at a time is flown from
// afar while the probe holds still beside the dock. How it flies follows from its drawing alone: the
// same flight rules as the probe's, with its own mass, engine, jets and spin. The others stay where
// they were left. Round the rock lies a course of hoops to measure a ship on.
#include "everward/simulation/change_of_body.hpp"
#include "everward/simulation/digger_drive.hpp"
#include "everward/simulation/own_ship.hpp"

namespace everward::simulation {
inline constexpr double own_fill_m = 150.0;            // from the rock's middle: the dock's hoses reach this far
inline constexpr double own_moored_m = 5.0;            // and the hose of a mooring this far
inline constexpr double own_fill_least = 0.05;         // of its tanks: with less it does not leave
inline constexpr double own_signal_m = 1500.0, own_lost_m = 3000.0;   // the signal grows weak; the tug goes after it
inline constexpr double own_tow_least_s = 60.0, own_tow_mps = 4.0, own_tow_over_m = 60.0;
inline constexpr int trial_gates = 8;
inline constexpr double trial_far_m = 80.0, trial_high_m = 72.0, trial_room_m = 8.0;

inline std::array<double, 4> attitude_from(const Way& x, const Way& y, const Way& z) {
    std::array<double, 4> q{};
    const double t = x[0] + y[1] + z[2];
    if (t > 0.0) q = {1.0 + t, y[2] - z[1], z[0] - x[2], x[1] - y[0]};
    else if (x[0] >= y[1] && x[0] >= z[2]) q = {y[2] - z[1], 1.0 + x[0] - y[1] - z[2], y[0] + x[1], z[0] + x[2]};
    else if (y[1] >= z[2]) q = {z[0] - x[2], y[0] + x[1], 1.0 + y[1] - x[0] - z[2], z[1] + y[2]};
    else q = {x[1] - y[0], z[0] + x[2], z[1] + y[2], 1.0 + z[2] - x[0] - y[1]};
    double n = 0.0; for (const double v : q) n += v * v;
    for (auto& v : q) v /= std::sqrt(n);
    return q;
}
// A ship beside the yard, its nose the way the heavy ship's points, and the middle of its length there.
inline FlightState own_beside_yard(const DrawingNumbers& n, double side_m, double up_m, double gas_kg) {
    const auto o = yard_frame();
    FlightState s;
    for (std::size_t i = 0; i < 3; ++i) s.position_m[i] = o.base[i] + o.up[i] * (yard_up_m + up_m) + o.side[i] * side_m + o.ahead[i] * (0.5 * n.long_m - n.middle_m);
    s.attitude = attitude_from(o.ahead, {-o.side[0], -o.side[1], -o.side[2]}, o.up);
    s.gas_kg = gas_kg;
    return s;
}
inline constexpr double berth_side_m = 9.5, berth_side_more_m = 3.6, berth_over_m = 2.0, berth_over_more_m = 3.4;   // more: for each of its size
struct BerthPlace { double side_m, up_m; };
// A wide form needs more room than a line.
inline BerthPlace own_berth_place(const ShipDrawing& d, const DrawingNumbers& n) {
    BerthPlace p{berth_side_m + berth_side_more_m * d.size, berth_over_m + berth_over_more_m * d.size};
    if (d.form != "line") { const double wide = own_shape(d, n).wide_m; p.side_m = std::max(p.side_m, berth_side_m - 2.0 + wide); p.up_m = std::max(p.up_m, berth_over_m + wide); }
    return p;
}
inline FlightState own_in_berth(const ShipDrawing& d, const DrawingNumbers& n, double gas_kg) {
    const auto p = own_berth_place(d, n);
    return own_beside_yard(n, p.side_m, p.up_m, gas_kg);
}
// Where the tug puts them: in a row beyond the berth, in the order they were built. At another world it
// is the place in the hall that the ship left.
inline constexpr double out_tow_least_s = 20.0, out_tow_mps = 40.0;
inline FlightState own_mooring(const std::vector<OwnShip>& all, std::size_t which) {
    if (const auto& from = all[which].from) { auto at = *from; at.gas_kg = all[which].at.gas_kg; return at; }
    double side = 36.0;
    for (std::size_t i = 0; i < which; ++i) side += 2.0 * all[i].shape.wide_m + 4.0;
    const auto& s = all[which];
    return own_beside_yard(s.numbers, side + s.shape.wide_m, s.drawing.form == "line" ? 2.0 : std::max(2.0, s.shape.wide_m - 4.0), s.at.gas_kg);
}
inline double own_tow_time_s(const std::vector<OwnShip>& all, std::size_t which) {
    const auto to = own_mooring(all, which); const auto& a = all[which].at.position_m;
    const double far = std::hypot(to.position_m[0] - a[0], to.position_m[1] - a[1], to.position_m[2] - a[2]);
    return all[which].from ? std::max(out_tow_least_s, far / out_tow_mps) : std::max(own_tow_least_s, far / own_tow_mps);
}
// Where it is now. On the tug it goes up, over and down again.
inline FlightState own_now(const std::vector<OwnShip>& all, std::size_t which) {
    const auto& s = all[which];
    if (!s.towed()) return s.at;
    const auto to = own_mooring(all, which);
    const double u = std::clamp(s.tow_s / own_tow_time_s(all, which), 0.0, 1.0), t = u * u * (3.0 - 2.0 * u);
    const auto over = yard_frame().side;
    FlightState p = to;
    double dot = 0.0, n = 0.0;
    for (std::size_t i = 0; i < 4; ++i) dot += to.attitude[i] * s.at.attitude[i];
    for (std::size_t i = 0; i < 4; ++i) { p.attitude[i] = (1.0 - t) * s.at.attitude[i] * (dot < 0.0 ? -1.0 : 1.0) + t * to.attitude[i]; n += p.attitude[i] * p.attitude[i]; }
    for (auto& q : p.attitude) q /= std::sqrt(n);
    for (std::size_t i = 0; i < 3; ++i) p.position_m[i] = (1.0 - t) * s.at.position_m[i] + t * to.position_m[i] + over[i] * (s.from ? 0.0 : own_tow_over_m * 4.0 * t * (1.0 - t));
    return p;
}
// ---- touching
inline Way own_ball_m(const FlightState& s, const OwnShape::Ball& b) {
    auto p = flight_to_world(s.attitude, b.at);
    for (std::size_t i = 0; i < 3; ++i) p[i] += s.position_m[i];
    return p;
}
inline double own_apart_m(const Way& a, const Way& b) { return std::hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]); }
// The dock's hoses reach all round the rock, and every mooring has its own, however long the row grows.
inline bool own_at_hoses(const std::vector<OwnShip>& all, std::size_t which, const Way& rock_m) {
    const auto& at = all[which].at.position_m;
    return own_apart_m(at, rock_m) <= own_fill_m || own_apart_m(at, own_mooring(all, which).position_m) <= own_moored_m;
}
// How near it is to balls of this size. each(f) calls f(point) for every one.
template <class Each> inline RockTouch own_touch(const FlightState& s, const OwnShape& shape, double ball_m, Each&& each) {
    RockTouch t;
    std::vector<Way> at; at.reserve(shape.balls.size());
    for (const auto& b : shape.balls) at.push_back(own_ball_m(s, b));
    each([&](const Way& p) {
        if (own_apart_m(p, s.position_m) > shape.reach_m + ball_m + 1.0) return;
        for (std::size_t i = 0; i < at.size(); ++i) {
            const double far = own_apart_m(at[i], p), gap = far - shape.balls[i].r - ball_m;
            if (gap < t.gap_m) t = {gap, far > 1e-9 ? Way{(at[i][0] - p[0]) / far, (at[i][1] - p[1]) / far, (at[i][2] - p[2]) / far} : Way{0.0, 0.0, 1.0}};
        }
    });
    return t;
}
inline RockTouch own_rock_touch(const FlightState& s, const OwnShape& shape) {
    RockTouch t;
    if (own_apart_m(s.position_m, rock_centre_m) > 50.0 + shape.reach_m) return t;
    for (const auto& b : shape.balls) {
        auto p = own_ball_m(s, b);
        for (std::size_t k = 0; k < 3; ++k) p[k] -= rock_centre_m[k];
        const double far = std::hypot(p[0], p[1], p[2]);
        if (far > 45.0 + b.r) continue;
        const Way out = far > 1e-9 ? Way{p[0] / far, p[1] / far, p[2] / far} : Way{0.0, 0.0, 1.0};
        const double gap = far - rock_radius_m(out) - b.r;
        if (gap < t.gap_m) t = {gap, out};
    }
    return t;
}
// The boom of the station modules (docs/STATION_MODULES_MK1.md), as station_boom.gd draws it: from the
// upper left of the dock's ring outward, two places at each joint. Balls of boom_ball_m along it,
// and where a module sits or may come to sit.
inline constexpr double boom_ball_m = 2.0;
template <class F> inline void boom_points(int places, F&& f) {
    if (places <= 0) return;
    const auto o = dock_frame();
    const Way along = unit3({-0.935, 0.262, -0.240});                       // side, up, out
    Way front{-along[0] * along[2], -along[1] * along[2], 1.0 - along[2] * along[2]}; front = unit3(front);
    Way above = cross3(front, along); if (above[1] < 0.0) for (auto& x : above) x = -x;
    const auto at = [&](const Way& p) {
        Way w{};
        for (std::size_t k = 0; k < 3; ++k) w[k] = o.base[k] + o.side[k] * p[0] + o.up[k] * (dock_ring_up_m + p[1]) + o.out[k] * p[2];
        f(w);
    };
    const Way root{-dock_ring_m * 0.707, dock_ring_m * 0.707, 0.0};
    const auto joint = [&](double far, const Way& way, double off) { at({root[0] + along[0] * far + way[0] * off, root[1] + along[1] * far + way[1] * off, root[2] + along[2] * far + way[2] * off}); };
    const double end = 4.6 + 5.6 * ((places + 1) / 2 - 1);
    for (double far = 2.0; far <= end + 0.01; far += 2.6) joint(far, front, 0.0);
    for (int i = 0; i < places; ++i) joint(4.6 + 5.6 * (i / 2), i % 2 == 0 ? front : above, 2.4);
}
// The probe, or the other body, against a ship that lies there.
inline RockTouch probe_own_touch(const FlightState& probe, const FlightState& s, const OwnShape& shape) {
    RockTouch t;
    if (own_apart_m(probe.position_m, s.position_m) > shape.reach_m + 25.0) return t;
    for (const auto& b : shape.balls) if (const auto one = balls_touch(probe, b.r, [&](auto&& f) { f(own_ball_m(s, b)); }); one.gap_m < t.gap_m) t = one;
    return t;
}

// ---- the course round the rock: over the yard, round one end, underneath, round the other end
inline Way trial_gate_m(int gate) {
    const double a = std::numbers::pi * (0.5 - 2.0 * gate / trial_gates);
    const auto o = yard_frame();
    Way p{};
    for (std::size_t i = 0; i < 3; ++i) p[i] = rock_centre_m[i] + o.ahead[i] * trial_far_m * std::cos(a) + o.up[i] * trial_high_m * std::sin(a);
    return p;
}
inline Way trial_way(int gate) {
    const double a = std::numbers::pi * (0.5 - 2.0 * gate / trial_gates);
    const auto o = yard_frame();
    Way p{};
    for (std::size_t i = 0; i < 3; ++i) p[i] = o.ahead[i] * trial_far_m * std::sin(a) - o.up[i] * trial_high_m * std::cos(a);
    return unit3(p);
}
inline double trial_gate_r_m(const OwnShip& s) { return trial_room_m + s.shape.wide_m; }

// The player at the controls. Never part of a save: in a loaded game the ship comes to rest by itself.
struct OwnWheel {
    std::size_t which{};
    FlightCommand command{};
    int gate{-1};                                      // the next hoop, -1 while nobody counts
    int passed{};
    double trial_s{}, last_s{}, bump_mps{}, gas_kgps{};
    int look{-1};                                      // the place on the world below that the nose is held on
    bool held{};                                       // by the arms of a hall, until it is pushed or turned
    [[nodiscard]] bool asked() const { for (std::size_t i = 0; i < 3; ++i) if (command.push[i] != 0.0 || command.turn[i] != 0.0) return true; return false; }
};
// True when it went through the hoop it had to go through.
inline bool trial_step_v1(OwnWheel& w, OwnShip& s, const Way& before, double dt) {
    if (w.gate < 0) return false;
    if (w.passed > 0) w.trial_s += dt;
    const auto g = trial_gate_m(w.gate), way = trial_way(w.gate);
    const auto ahead = [&](const Way& p) { return (p[0] - g[0]) * way[0] + (p[1] - g[1]) * way[1] + (p[2] - g[2]) * way[2]; };
    if (!(ahead(before) < 0.0 && ahead(s.at.position_m) >= 0.0) || own_apart_m(s.at.position_m, g) > trial_gate_r_m(s)) return false;
    ++w.passed;
    w.gate = w.passed % trial_gates;
    if (w.passed <= trial_gates) return true;
    w.last_s = w.trial_s;
    if (w.trial_s >= trial_least_s && (s.best_s == 0.0 || w.trial_s < s.best_s)) s.best_s = w.trial_s;
    w.gate = -1; w.passed = 0;
    return true;
}
// One flight step of one ship, flown or coming to rest. contact(state) keeps it out of things.
template <class Contact> inline void own_step_v1(OwnShip& s, OwnWheel* w, const FlightScheme& k, Contact&& contact) {
    const double had = s.at.gas_kg;
    const auto before = s.at.position_m;
    const auto craft = own_craft(s.numbers);
    FlightCommand c{{}, {}, true};
    if (w) c = w->command;
    s.at = flight_step_v1(s.at, c, k, s.numbers.dry_kg, nullptr, craft);
    const double hit = contact(s.at);
    if (w) {
        if (hit > 0.0) w->bump_mps = hit;
        w->gas_kgps = (had - s.at.gas_kg) / flight_step_s;
        trial_step_v1(*w, s, before, flight_step_s);
        return;
    }
    if (std::hypot(s.at.velocity_mps[0], s.at.velocity_mps[1], s.at.velocity_mps[2]) < 0.02 && std::hypot(s.at.rate_rps[0], s.at.rate_rps[1], s.at.rate_rps[2]) < 0.002) s.at.velocity_mps = s.at.rate_rps = {};
    else if (s.at.gas_kg <= 0.0) s.tow_s = 0.0;        // nothing to stop it with: the tug goes after it
}
}  // namespace everward::simulation
