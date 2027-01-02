#pragma once
// Great Visit Mk I (docs/GREAT_SHIPS_MK1.md). Versioned gameplay balance (v1).
//
// A great ship that is home carries the signal and the gas on: the player's own ships fly out to it,
// round it, between its rings, and fill their tanks before its halls. Its hull here is the middle line
// of each section with one thickness; great_hull.gd draws the same lines.
#include "everward/simulation/dock_frame.hpp"
#include "everward/simulation/great_ship.hpp"
#include "everward/simulation/own_flight.hpp"

namespace everward::simulation {
inline constexpr double great_off_m = 3200.0;              // from the dock's foot
inline constexpr std::array<Way, 3> great_berths{{{-0.62, 0.34, -0.71}, {0.66, 0.42, -0.62}, {0.10, 0.78, 0.62}}};   // side, up, out
inline constexpr double great_signal_m = 1900.0, great_lost_m = 3000.0;    // from its heart
inline constexpr double great_heart_r_m = 125.0, great_beam_r_m = 72.0, great_knot_r_m = 120.0, great_band_r_m = 62.0, great_arm_r_m = 16.0, great_tip_m = 720.0;
inline constexpr std::array<double, 3> great_ring_m{{510.0, 600.0, 690.0}};
// The hall of a hangar: a room right through the section, open on both sides, on the outer side of the hull.
inline constexpr double hall_through_m = 65.0, hall_high_m = 60.0, hall_along_m = 50.0, hall_wall_m = 8.0;   // half, whole, half, thick
inline constexpr std::array<double, 3> hall_floor_m{{78.0, 68.0, 12.0}};   // from the middle line, for each form
inline constexpr double hall_still_mps = 1.5, hall_still_rps = 0.15;       // slower than this the arms take hold
inline constexpr double great_hose_m = 150.0, great_near_m = 200.0;        // from the hull of a hangar; from any hull

struct GreatBerth { Way at; std::array<Way, 3> axes; };    // where the heart is, and the hull's own x, y and z
inline GreatBerth great_berth(std::size_t which) {
    const auto o = dock_frame(); const auto way = unit3(great_berths[which]);
    const double a = 0.38, b = 1.25 + 2.1 * static_cast<double>(which), c = 0.16;
    const double ca = std::cos(a), sa = std::sin(a), cb = std::cos(b), sb = std::sin(b), cc = std::cos(c), sc = std::sin(c);
    // Turned about y, then x, then z, in the dock's axes.
    const std::array<Way, 3> in{{{cb * cc + sb * sa * sc, ca * sc, -sb * cc + cb * sa * sc}, {-cb * sc + sb * sa * cc, ca * cc, sb * sc + cb * sa * cc}, {sb * ca, -sa, cb * ca}}};
    GreatBerth g{};
    for (std::size_t k = 0; k < 3; ++k) {
        g.at[k] = o.base[k] + great_off_m * (o.side[k] * way[0] + o.up[k] * way[1] + o.out[k] * way[2]);
        for (std::size_t i = 0; i < 3; ++i) g.axes[i][k] = o.side[k] * in[i][0] + o.up[k] * in[i][1] + o.out[k] * in[i][2];
    }
    return g;
}
inline Way great_local(const GreatBerth& g, const Way& p) {
    Way out{};
    for (std::size_t i = 0; i < 3; ++i) for (std::size_t k = 0; k < 3; ++k) out[i] += (p[k] - g.at[k]) * g.axes[i][k];
    return out;
}
inline Way great_world(const GreatBerth& g, const Way& v) {
    Way out{};
    for (std::size_t i = 0; i < 3; ++i) for (std::size_t k = 0; k < 3; ++k) out[k] += v[i] * g.axes[i][k];
    return out;
}
// How far a point is from the hull, and the way out, in the hull's own axes.
inline RockTouch great_hull_gap(int form, const Way& p) {
    RockTouch t;
    const auto from = [&](const Way& c, double r) {        // the nearest point of a middle line, and how thick it is there
        const Way d{p[0] - c[0], p[1] - c[1], p[2] - c[2]}; const double far = std::hypot(d[0], d[1], d[2]);
        if (far - r < t.gap_m) t = {far - r, far > 1e-9 ? Way{d[0] / far, d[1] / far, d[2] / far} : Way{0.0, 0.0, 1.0}};
    };
    if (form == 2) {                                       // closed: nothing gets in
        const double s = 1.0 / std::sqrt(3.0), gap = (std::abs(p[0]) + std::abs(p[1]) + std::abs(p[2]) - great_tip_m) * s;
        return {gap, {std::copysign(s, p[0]), std::copysign(s, p[1]), std::copysign(s, p[2])}};
    }
    from({0.0, 0.0, 0.0}, great_heart_r_m);
    for (int i = 0; i < great_sections; ++i) {
        const auto q = great_place(i); const auto way = unit3(q);
        const double along = std::clamp(p[0] * way[0] + p[1] * way[1] + p[2] * way[2], 0.0, form == 1 ? great_ring_m[static_cast<std::size_t>(i / 4)] : great_half_m * std::numbers::sqrt2);
        from({way[0] * along, way[1] * along, way[2] * along}, great_arm_r_m);
        if (form == 0) {
            Way c{q[0] * great_half_m, q[1] * great_half_m, q[2] * great_half_m};
            const auto k = static_cast<std::size_t>(i / 4);
            c[k] = std::clamp(p[k], -great_half_m, great_half_m);
            from(c, great_beam_r_m);
        }
    }
    if (form == 0) from({std::copysign(great_half_m, p[0]), std::copysign(great_half_m, p[1]), std::copysign(great_half_m, p[2])}, great_knot_r_m);
    if (form == 1) for (std::size_t k = 0; k < 3; ++k) {   // the ring of places 4k to 4k+3 lies across axis k
        Way c = p; c[k] = 0.0;
        const double far = std::hypot(c[0], c[1], c[2]), r = great_ring_m[k];
        if (far < 1e-9) c[(k + 1) % 3] = r; else for (auto& x : c) x *= r / far;
        from(c, great_band_r_m);
    }
    return t;
}
// Where a section's middle is, in the hull's own axes.
inline Way great_section_m(int form, int at) {
    const auto q = great_place(at);
    const double far = form == 1 ? great_ring_m[static_cast<std::size_t>(at / 4)] / std::numbers::sqrt2 : form == 2 ? great_tip_m * 0.5 : great_half_m;
    return {q[0] * far, q[1] * far, q[2] * far};
}
// Where a hall is: the middle of its floor, and its own axes: through it, up (away from the heart), along the section.
struct GreatHall { Way floor; std::array<Way, 3> axes; };
inline GreatHall great_hall(int form, int at) {
    GreatHall h{}; const auto k = static_cast<std::size_t>(at / 4);
    const auto up = unit3(great_place(at)); Way axis{}; axis[k] = 1.0;
    const auto other = cross3(up, axis);
    h.axes = form == 0 ? std::array<Way, 3>{other, up, axis} : std::array<Way, 3>{axis, up, other};
    h.floor = great_section_m(form, at);
    for (std::size_t i = 0; i < 3; ++i) h.floor[i] += up[i] * hall_floor_m[static_cast<std::size_t>(form)];
    return h;
}
inline Way hall_local(const GreatHall& h, const Way& p) {
    Way out{};
    for (std::size_t i = 0; i < 3; ++i) for (std::size_t k = 0; k < 3; ++k) out[i] += (p[k] - h.floor[k]) * h.axes[i][k];
    return out;
}
inline bool hall_holds(const GreatHall& h, const Way& p) {
    const auto q = hall_local(h, p);
    return std::abs(q[0]) <= hall_through_m && q[1] >= 0.0 && q[1] <= hall_high_m && std::abs(q[2]) <= hall_along_m;
}
// Its floor, its roof and its two walls.
inline RockTouch hall_gap(const GreatHall& h, const Way& at) {
    const auto p = hall_local(h, at); RockTouch t;
    const double w = 0.5 * hall_wall_m, x = hall_through_m, z = hall_along_m + hall_wall_m;
    const std::array<std::array<Way, 2>, 4> slabs{{{{{0.0, -w, 0.0}, {x, w, z}}}, {{{0.0, hall_high_m + w, 0.0}, {x, w, z}}},
        {{{0.0, 0.5 * hall_high_m, -hall_along_m - w}, {x, 0.5 * hall_high_m + hall_wall_m, w}}}, {{{0.0, 0.5 * hall_high_m, hall_along_m + w}, {x, 0.5 * hall_high_m + hall_wall_m, w}}}}};
    for (const auto& s : slabs) {
        Way d{}, out{}; double most = -1e18, sum = 0.0; std::size_t side = 0;
        for (std::size_t k = 0; k < 3; ++k) { d[k] = p[k] - s[0][k]; const double q = std::abs(d[k]) - s[1][k]; if (q > most) { most = q; side = k; } if (q > 0.0) { sum += q * q; out[k] = std::copysign(q, d[k]); } }
        const double gap = most > 0.0 ? std::sqrt(sum) : most;
        if (gap >= t.gap_m) continue;
        if (most > 0.0) for (auto& v : out) v /= gap; else out[side] = std::copysign(1.0, d[side]);
        t.gap_m = gap;
        for (std::size_t i = 0; i < 3; ++i) t.out[i] = out[0] * h.axes[0][i] + out[1] * h.axes[1][i] + out[2] * h.axes[2][i];
    }
    return t;
}
// The hull with the halls that stand on it.
inline RockTouch great_gap(const GreatShip& s, const Way& p) {
    auto t = great_hull_gap(s.form, p);
    for (int k = 0; k < great_sections; ++k) if (s.built[static_cast<std::size_t>(k)] == great_hangar) if (const auto one = hall_gap(great_hall(s.form, k), p); one.gap_m < t.gap_m) t = one;
    return t;
}
// The section in whose hall a point is, -1 for none.
inline int great_in_hall(const GreatShip& s, const Way& p) {
    for (int k = 0; k < great_sections; ++k) if (s.built[static_cast<std::size_t>(k)] == great_hangar && hall_holds(great_hall(s.form, k), p)) return k;
    return -1;
}
struct HallPlace { int ship{-1}, at{-1}; };
inline HallPlace great_aboard(const GreatYard& y, const Way& p) {
    for (std::size_t i = 0; i < y.ships.size(); ++i) if (y.ships[i].home() && own_apart_m(p, great_berth(i).at) < 1000.0) if (const int k = great_in_hall(y.ships[i], great_local(great_berth(i), p)); k >= 0) return {static_cast<int>(i), k};
    return {};
}
inline bool slow_for_arms(const FlightState& s) { return std::hypot(s.velocity_mps[0], s.velocity_mps[1], s.velocity_mps[2]) <= hall_still_mps && std::hypot(s.rate_rps[0], s.rate_rps[1], s.rate_rps[2]) <= hall_still_rps; }
// The mouth of a hall that is nearest to a point, its middle, in the hull's own axes. Returns its section, -1 when it has no hall.
inline int great_mouth(const GreatShip& s, const Way& p, Way& mouth) {
    double far = 1e18; int at = -1;
    for (int k = 0; k < great_sections; ++k) if (s.built[static_cast<std::size_t>(k)] == great_hangar) {
        const auto h = great_hall(s.form, k);
        for (const double side : {-1.0, 1.0}) {
            Way m{}; for (std::size_t i = 0; i < 3; ++i) m[i] = h.floor[i] + h.axes[1][i] * 0.5 * hall_high_m + h.axes[0][i] * side * hall_through_m;
            if (const double d = own_apart_m(m, p); d < far) { far = d; mouth = m; at = k; }
        }
    }
    return at;
}
inline RockTouch great_touch(const GreatBerth& g, const GreatShip& big, const FlightState& s, const OwnShape& shape) {
    RockTouch t;
    if (own_apart_m(s.position_m, g.at) > 1000.0 + shape.reach_m) return t;
    for (const auto& b : shape.balls) {
        const auto one = great_gap(big, great_local(g, own_ball_m(s, b)));
        if (one.gap_m - b.r < t.gap_m) t = {one.gap_m - b.r, great_world(g, one.out)};
    }
    return t;
}
// The great ship whose signal is the best here, -1 when the rock's own is.
inline int great_signal(const GreatYard& y, const Way& p, const Way& rock_m) {
    int best = -1; double far = own_apart_m(p, rock_m) * great_signal_m / own_signal_m;
    for (std::size_t i = 0; i < y.ships.size(); ++i) if (y.ships[i].home()) if (const double d = own_apart_m(p, great_berth(i).at); d < far) { far = d; best = static_cast<int>(i); }
    return best;
}
inline bool own_weak(const GreatYard& y, const Way& p, const Way& rock_m) {
    const int g = great_signal(y, p, rock_m);
    return g < 0 ? own_apart_m(p, rock_m) > own_signal_m : own_apart_m(p, great_berth(static_cast<std::size_t>(g)).at) > great_signal_m;
}
inline bool own_lost(const GreatYard& y, const Way& p, const Way& rock_m) {
    if (own_apart_m(p, rock_m) <= own_lost_m) return false;
    for (std::size_t i = 0; i < y.ships.size(); ++i) if (y.ships[i].home() && own_apart_m(p, great_berth(i).at) <= great_lost_m) return false;
    return true;
}
// At another world: only the ship that carried them there is near, and no rock, dock or tug of home.
inline double out_far_m(const GreatYard& y, const Way& p) { return own_apart_m(p, great_berth(static_cast<std::size_t>(y.away)).at); }
inline bool out_valid(const GreatYard& y, const std::vector<OwnShip>& all, bool there) {
    int out = 0;
    for (const auto& s : all) if (s.from) {
        if (++out > 1 || !there || y.away < 0 || s.from->velocity_mps != Way{} || s.from->rate_rps != Way{}) return false;
        if (great_aboard(y, s.from->position_m).ship != y.away || out_far_m(y, s.at.position_m) > great_lost_m + 200.0) return false;
    }
    return true;
}
// Does the hull stand between this point and something far off that way?
inline bool great_hides(const GreatYard& y, const Way& p, const Way& way) {
    const auto berth = great_berth(static_cast<std::size_t>(y.away)); const auto& big = y.ships[static_cast<std::size_t>(y.away)];
    for (double far = 0.0; far < 2.0 * great_lost_m;) {
        const double gap = great_gap(big, great_local(berth, {p[0] + way[0] * far, p[1] + way[1] * far, p[2] + way[2] * far})).gap_m;
        if (gap <= 0.0) return true;
        far += std::max(gap, 2.0);
    }
    return false;
}
// How long a nose has to be held on a place to see all of it. A dish sees with radar too.
inline constexpr double look_s = 24.0;
inline double look_time_s(const ShipDrawing& d) { return look_s * (std::any_of(d.outside.begin(), d.outside.end(), [](const auto& f) { return drawing_base(f.part) == "dish"; }) ? 0.5 : 1.0); }
// The great ship beside which it is, -1 for none; hangar: and before one of its halls.
inline int great_beside(const GreatYard& y, const Way& p, bool hangar) {
    for (std::size_t i = 0; i < y.ships.size(); ++i) {
        const auto& s = y.ships[i];
        if (!s.home()) continue;
        const auto at = great_local(great_berth(i), p);
        if (great_gap(s, at).gap_m > great_near_m) continue;
        if (!hangar) return static_cast<int>(i);
        for (int k = 0; k < great_sections; ++k) if (s.built[static_cast<std::size_t>(k)] == great_hangar && own_apart_m(at, great_section_m(s.form, k)) <= great_hose_m + great_half_m * 0.5) return static_cast<int>(i);
    }
    return -1;
}
}  // namespace everward::simulation
