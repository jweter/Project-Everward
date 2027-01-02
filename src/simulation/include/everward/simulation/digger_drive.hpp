#pragma once
// Digger Drive Mk I (docs/DIGGER_DRIVE_MK1.md). Versioned gameplay balance (v1).
//
// The player takes the wheel of a digger on the rock, goes where they like at the end of its cable,
// and shows it where to dig. Four seams of clean ice and bare iron lie within reach. A digger on one
// brings up twice as much, of what the seam is made of. Let go anywhere, it crawls back to its place.
#include "everward/simulation/dock_frame.hpp"

namespace everward::simulation {
inline constexpr double digger_drive_mps = 0.60, digger_turn_rps = 1.0;
inline constexpr double digger_cable_m = 22.0;            // from the foot of the dock
inline constexpr double digger_foot_m = 3.2;              // the dock itself
inline constexpr double digger_room_m = 2.6;              // from one digger to the next
inline constexpr double digger_half_m = 1.0;              // from its middle to a stone
inline constexpr double seam_rich = 2.0;

// Places round the foot of the dock: metres along the ring and out from it, laid down onto the ground.
struct DockSeam { double side_m, out_m, wide_m; bool ice; };
inline constexpr std::array<DockSeam, 4> dock_seams{{{-5.0, 14.0, 2.6, true}, {13.0, 9.0, 2.8, false}, {10.0, -10.0, 2.6, true}, {-13.0, -6.0, 2.8, false}}};
struct DockBoulder { double side_m, out_m, size_m; };
inline constexpr std::array<DockBoulder, 20> dock_boulders{{
    {9.6, -0.1, 1.7}, {-8.7, -10.7, 1.5}, {-13.8, 4.2, 1.35}, {7.1, 18.8, 1.25}, {-17.8, 11.7, 1.15}, {-12.4, 12, 1.05}, {13.5, -4.8, 1}, {-6.6, -21.2, 0.95}, {19.2, 9.3, 0.9}, {-17.9, -0.8, 0.85}, {-11.7, -19.3, 0.8}, {1.1, -11.8, 0.8}, {6.4, 11.8, 0.75}, {4.9, -8.2, 0.75}, {18.5, -4.1, 0.7}, {-8.5, 1.4, 0.7}, {-9.5, 7.5, 0.65}, {-2.8, -17.8, 0.65}, {-4.9, -4.1, 0.6}, {-2.6, -9, 0.6}}};
inline constexpr std::array<std::array<double, 2>, digger_most> digger_homes{{{-4.6, 4.4}, {5.2, 3.2}, {0.8, 7.4}}};

using Way = std::array<double, 3>;
inline Way cross3(const Way& a, const Way& b) { return {a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]}; }
inline double dot3(const Way& a, const Way& b) { return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]; }
inline Way unit3(Way a) { const double n = std::hypot(a[0], a[1], a[2]); for (auto& x : a) x /= n; return a; }
inline bool way_set(const Way& a) { return a[0] != 0.0 || a[1] != 0.0 || a[2] != 0.0; }
inline Way dock_field_way(double side_m, double out_m) {
    const auto f = dock_frame();
    Way p{};
    for (std::size_t k = 0; k < 3; ++k) p[k] = f.base[k] + f.side[k] * side_m + f.out[k] * out_m - rock_centre_m[k];
    return unit3(p);
}
// The same few places are asked for on every step, so they are worked out once.
inline const std::array<Way, dock_seams.size()>& dock_seam_ways() {
    static const auto ways = [] { std::array<Way, dock_seams.size()> w{}; for (std::size_t i = 0; i < w.size(); ++i) w[i] = dock_field_way(dock_seams[i].side_m, dock_seams[i].out_m); return w; }();
    return ways;
}
inline const std::array<Way, dock_boulders.size()>& dock_boulder_ways() {
    static const auto ways = [] { std::array<Way, dock_boulders.size()> w{}; for (std::size_t i = 0; i < w.size(); ++i) w[i] = dock_field_way(dock_boulders[i].side_m, dock_boulders[i].out_m); return w; }();
    return ways;
}
// Straight between two places on the ground.
inline double rock_apart_m(const Way& a, const Way& b) {
    const double p = rock_radius_m(a), q = rock_radius_m(b);
    return std::hypot(a[0] * p - b[0] * q, a[1] * p - b[1] * q, a[2] * p - b[2] * q);
}
inline Way digger_home(int i) {
    static const std::array<Way, digger_most> homes{dock_field_way(digger_homes[0][0], digger_homes[0][1]), dock_field_way(digger_homes[1][0], digger_homes[1][1]), dock_field_way(digger_homes[2][0], digger_homes[2][1])};
    return homes[static_cast<std::size_t>(i)];
}
inline Way digger_spot(const DockWorks& w, int i) { const auto& s = w.spots[static_cast<std::size_t>(i)].spot; return way_set(s) ? s : digger_home(i); }
inline Way digger_at(const DockWorks& w, int i) { const auto& s = w.spots[static_cast<std::size_t>(i)].at; return way_set(s) ? s : digger_spot(w, i); }
inline bool digger_away(const DockWorks& w, int i) { return way_set(w.spots[static_cast<std::size_t>(i)].at) && w.spots[static_cast<std::size_t>(i)].at != digger_spot(w, i); }
// It starts out facing away from the dock.
inline Way digger_nose(const DockWorks& w, int i) {
    const Way up = digger_at(w, i), foot = dock_field_way(0.0, 0.0);
    const double d = dot3(up, foot);
    return unit3({up[0] * d - foot[0], up[1] * d - foot[1], up[2] * d - foot[2]});
}
inline const DockSeam* dock_seam_at(const Way& way) {
    for (std::size_t i = 0; i < dock_seams.size(); ++i) if (rock_apart_m(way, dock_seam_ways()[i]) <= dock_seams[i].wide_m) return &dock_seams[i];
    return nullptr;
}
// Why a digger cannot stand there, "" when it can.
inline std::string digger_step_blocker(const Way& way, double slack_m = 0.0) {
    const double foot = rock_apart_m(way, dock_field_way(0.0, 0.0));
    if (foot > digger_cable_m + slack_m) return "Its cable ends here";
    if (foot < digger_foot_m - slack_m) return "The dock stands there";
    for (std::size_t i = 0; i < dock_boulders.size(); ++i) if (rock_apart_m(way, dock_boulder_ways()[i]) < dock_boulders[i].size_m + digger_half_m - slack_m) return "A boulder is in the way";
    return {};
}
inline bool digger_near_other(const DockWorks& w, int i, const Way& way) {
    for (int j = 0; j < w.diggers; ++j) if (j != i && rock_apart_m(way, digger_at(w, j)) < digger_room_m) return true;
    return false;
}

// What comes up each second, and the shares of it. A digger that is not at its place digs nothing.
struct DigRate { double kgps{}, ice{}, iron{}; };
inline DigRate dig_rate(const DockWorks& w, double arms_kgps, int driven = -1) {
    const auto& o = dig_orders[w.order];
    const double waste = w.yard.refined();      // the refinery takes iron out of what was thrown away
    const double gain = w.center.dig_gain() * w.station.light_gain(0);
    double kgps = arms_kgps + w.yard.drill_kgps(), ice = 0.0, iron = 0.0, rich = 0.0;
    int plain = 0;
    for (int i = 0; i < w.diggers; ++i) {
        if (i == driven || digger_away(w, i)) continue;
        const auto* s = way_set(w.spots[static_cast<std::size_t>(i)].spot) ? dock_seam_at(digger_spot(w, i)) : nullptr;
        if (!s) { ++plain; continue; }
        const auto& kind = dig_orders[s->ice ? 1 : 2];
        rich += seam_rich * digger_dig_kgps; ice += seam_rich * digger_dig_kgps * kind.ice; iron += seam_rich * digger_dig_kgps * kind.iron;
    }
    kgps += digger_dig_kgps * plain;
    if (rich <= 0.0) return {gain * kgps, o.ice, o.iron + waste};
    const double all = kgps + rich;
    return {gain * all, (kgps * o.ice + ice) / all, (kgps * o.iron + iron) / all + waste};
}
// The most that can ever have come up each second: what a save is held to.
inline double dig_most_kgps(const DockWorks& w, double arms_kgps) {
    bool shown = false;
    for (const auto& s : w.spots) shown = shown || way_set(s.spot);
    return w.center.dig_gain() * w.station.light_most() * (arms_kgps + w.yard.drill_kgps() + (shown ? seam_rich : 1.0) * digger_dig_kgps * w.diggers);
}
inline bool digger_spots_valid(const DockWorks& w) {
    for (int i = 0; i < digger_most; ++i) {
        const auto& s = w.spots[static_cast<std::size_t>(i)];
        for (const auto& way : {s.at, s.spot}) {
            if (!way_set(way)) continue;
            if (i >= w.diggers || !std::isfinite(way[0] + way[1] + way[2]) || std::abs(dot3(way, way) - 1.0) > 1e-9 || !digger_step_blocker(way, 1e-6).empty()) return false;
        }
    }
    return true;
}

struct DiggerWheel {
    int which{-1};
    Way nose{};                      // level with the ground, unit
    int forward{}, turn{};           // the keys; turn 1 is left
    std::string stopped{};           // why it does not go on
};
// So many metres on over the ground, uphill and down.
inline Way way_ahead(const Way& up, const Way& nose, double metres) {
    const auto turn = [&](double a) {
        Way p{};
        for (std::size_t k = 0; k < 3; ++k) p[k] = up[k] * std::cos(a) + nose[k] * std::sin(a);
        return unit3(p);
    };
    const double level = metres / rock_radius_m(up), far = rock_apart_m(up, turn(level));
    return far > 0.0 ? turn(level * std::abs(metres) / far) : up;
}
inline Way level3(const Way& nose, const Way& up) {
    const double d = dot3(nose, up);
    return unit3({nose[0] - up[0] * d, nose[1] - up[1] * d, nose[2] - up[2] * d});
}
inline Way turned3(const Way& nose, const Way& up, double angle) {
    const Way left = cross3(up, nose);
    Way p{};
    for (std::size_t k = 0; k < 3; ++k) p[k] = nose[k] * std::cos(angle) + left[k] * std::sin(angle);
    return level3(p, up);
}
// One step under the player's hand. False when it was told to go and could not.
inline bool digger_drive_step_v1(DockWorks& w, DiggerWheel& h, double dt) {
    const Way up = digger_at(w, h.which);
    if (h.turn != 0) h.nose = turned3(h.nose, up, h.turn * digger_turn_rps * dt);
    if (h.forward == 0) return true;
    const Way to = way_ahead(up, h.nose, h.forward * digger_drive_mps * dt);
    h.stopped = digger_step_blocker(to);
    if (h.stopped.empty() && digger_near_other(w, h.which, to)) h.stopped = "Another digger is in the way";
    if (!h.stopped.empty()) return false;
    w.spots[static_cast<std::size_t>(h.which)].at = to;
    h.nose = level3(h.nose, to);
    return true;
}
// Nobody at the wheel: each one that is away crawls back, round what is in its way.
inline void digger_return_v1(DockWorks& w, int driven, double dt) {
    for (int i = 0; i < w.diggers; ++i) {
        if (i == driven || !digger_away(w, i)) continue;
        auto& s = w.spots[static_cast<std::size_t>(i)];
        const Way goal = digger_spot(w, i), up = s.at;
        const double step = digger_drive_mps * dt;
        if (rock_apart_m(up, goal) <= step) { s.at = way_set(s.spot) ? s.spot : Way{}; continue; }
        const Way nose = level3(goal, up);
        for (const double off : {0.0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2, 1.6, -1.6, 2.0, -2.0}) {
            const Way to = way_ahead(up, turned3(nose, up, off), step);
            if (!digger_step_blocker(to).empty() || digger_near_other(w, i, to)) continue;
            s.at = to;
            break;
        }
    }
}
// Why it cannot dig where it stands, "" when it can.
inline std::string digger_dig_blocker(const DockWorks& w, int i) {
    for (int j = 0; j < w.diggers; ++j) if (j != i && rock_apart_m(digger_at(w, i), digger_spot(w, j)) < digger_room_m) return "Another digger works here";
    return {};
}
inline bool digger_dig_here(DockWorks& w, int i) {
    if (!digger_dig_blocker(w, i).empty()) return false;
    auto& s = w.spots[static_cast<std::size_t>(i)];
    s.spot = s.at = digger_at(w, i);
    return true;
}
// The nearest seam that nobody digs: how far, and how much to turn for it (left is positive).
struct SeamLead { int seam{-1}; double far_m{}, turn_rad{}; };
inline SeamLead seam_lead(const Way& at, const Way& nose, const DockWorks* w = nullptr, int driven = -1) {
    SeamLead best;
    for (std::size_t i = 0; i < dock_seams.size(); ++i) {
        const auto& s = dock_seams[i];
        const Way& way = dock_seam_ways()[i];
        bool taken = false;
        for (int j = 0; w && j < w->diggers; ++j) taken = taken || (j != driven && dock_seam_at(digger_spot(*w, j)) == &s);
        const double far = rock_apart_m(at, way);
        if (taken || (best.seam >= 0 && far >= best.far_m)) continue;
        best = {static_cast<int>(i), far, 0.0};
        if (far < 1e-6) continue;
        const Way to = level3(way, at);
        best.turn_rad = std::atan2(dot3(to, cross3(at, nose)), dot3(to, nose));
    }
    return best;
}
}  // namespace everward::simulation
