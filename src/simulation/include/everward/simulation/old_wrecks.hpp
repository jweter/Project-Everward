#pragma once
// Old Wrecks Mk I (docs/OLD_WRECKS_MK1.md). Versioned gameplay balance (v1).
//
// Above the great rock two ships have drifted together since long before the player. One was
// grown, the other was set out of crystal that never touched. The player comes close, holds still,
// looks, and answers the two records that still run by counting the way each people counted.
// What is solid here is what the picture is built from, limb by limb.
#include "everward/simulation/old_wrecks_log.hpp"
#include "everward/simulation/voyage_ground.hpp"
#include <string_view>
#include <vector>

namespace everward::simulation {
inline constexpr std::array<double, 3> wreck_middle_m{0.0, 0.0, 380.0};   // from the middle of that rock
inline constexpr double wreck_reach_m = 40.0;       // the eye makes out a detail from here
inline constexpr double wreck_still_mps = 0.35;
inline constexpr double wreck_facing = 0.985;       // the nose within ten degrees of it
inline constexpr double wreck_side = 0.17;          // and on the side it can be seen from
inline constexpr double wreck_pause_s = 2.0;        // so long without a flash, and the answer is complete
inline constexpr int wreck_flash_most = 12;

// A chain of points with a thickness at each, from the middle of the two wrecks, in flight axes.
struct WreckPoint { double x, y, z, r; };
struct WreckLimb { std::string_view kind; int species; std::array<WreckPoint, 7> at; std::size_t count; };
namespace wreck_detail {
inline WreckLimb chain(std::string_view kind, int species, std::initializer_list<WreckPoint> list) {
    WreckLimb l{kind, species, {}, list.size()};
    std::size_t i = 0; for (const auto& p : list) l.at[i++] = p;
    return l;
}
inline std::vector<WreckLimb> build() {
    std::vector<WreckLimb> out;
    constexpr double deg = std::numbers::pi / 180.0;
    // The grown one: a head like a wedge, one long body, and three ribbed bows round it.
    out.push_back(chain("crown", 0, {{-102, -10, -11, 0.7}, {-92, -8, -9, 3.0}, {-82, -6, -7, 4.4}, {-76, -4.5, -5.5, 3.6}}));
    out.push_back(chain("spine", 0, {{-78, -5, -6, 3.4}, {-62, -1, -2, 4.4}, {-44, 2, 0, 5.0}, {-26, 3, 0, 4.6}, {-10, 2, 0, 3.6}, {3, 1, 2, 2.8}, {12, 0, 3.5, 3.2}}));
    const auto bow = [&](double round, std::initializer_list<std::array<double, 3>> steps) {   // x, how far out, how thick
        WreckLimb l{"bow", 0, {}, steps.size()};
        std::size_t i = 0;
        for (const auto& s : steps) { const double t = (s[0] + 44.0) / 30.0; l.at[i++] = {s[0], 2.0 - std::abs(t) * 1.2 + s[1] * std::cos(round * deg), -0.6 * std::abs(t) + s[1] * std::sin(round * deg), s[2]}; }
        out.push_back(l);
    };
    bow(210.0, {{-70, 3, 1.5}, {-60, 13, 2.0}, {-44, 18, 2.5}, {-27, 15.5, 2.3}, {-15, 8, 1.7}, {-9, 2.5, 1.2}});
    bow(330.0, {{-70, 3, 1.5}, {-60, 13, 2.0}, {-44, 18, 2.5}, {-27, 15.5, 2.3}, {-15, 8, 1.7}, {-9, 2.5, 1.2}});
    bow(90.0, {{-70, 3, 1.5}, {-61, 12, 2.0}, {-52, 16.5, 1.3}});        // this one was shot through
    bow(90.0, {{-21, 13.5, 1.1}, {-15, 8, 1.7}, {-9, 2.5, 1.2}});
    // Sinews from the body to the bows, leaning back.
    const auto sinew = [&](double round, double x, double far) {
        const double c = std::cos(round * deg), s = std::sin(round * deg), y = 2.0 - 0.06 * std::abs(x + 44.0);
        out.push_back(chain("sinew", 0, {{x - 5.0, y + 3.0 * c, 3.0 * s, 1.0}, {x - 1.5, y + 0.55 * far * c, 0.55 * far * s, 0.45}, {x, y + far * c, far * s, 0.8}}));
    };
    for (const double round : {210.0, 330.0}) { sinew(round, -58, 13); sinew(round, -46, 17); sinew(round, -34, 16.5); sinew(round, -22, 12.5); }
    sinew(90.0, -58, 13);
    // The one of crystal: bows set end to end with air between, a ring, and what hangs inside them.
    const std::array<double, 3> c{44.0, 0.0, 8.0};
    for (int i = 0; i < 5; ++i) {
        WreckLimb l{"arc", 1, {}, 5};
        for (std::size_t k = 0; k < 5; ++k) { const double a = (-40.0 + 54.0 * i + 11.0 * k) * deg; l.at[k] = {c[0] + 32.0 * std::cos(a), c[1], c[2] + 32.0 * std::sin(a), k == 0 || k == 4 ? 0.9 : k == 2 ? 2.7 : 2.2}; }
        out.push_back(l);
    }
    for (int i = 0; i < 3; ++i) {
        WreckLimb l{"arc", 1, {}, 5};
        for (std::size_t k = 0; k < 5; ++k) { const double a = (-15.0 + 73.0 * i + 16.0 * k) * deg; l.at[k] = {c[0], c[1] + 23.0 * std::cos(a), c[2] + 23.0 * std::sin(a), k == 0 || k == 4 ? 0.7 : k == 2 ? 2.0 : 1.6}; }
        out.push_back(l);
    }
    for (int i = 0; i < 4; ++i) {
        WreckLimb l{"ring", 1, {}, 7};
        for (std::size_t k = 0; k < 7; ++k) { const double a = (90.0 * i + 15.0 * k) * deg; l.at[k] = {c[0] + 15.0 * std::cos(a), c[1] + 15.0 * std::sin(a) * std::cos(25.0 * deg), c[2] + 15.0 * std::sin(a) * std::sin(25.0 * deg), 0.35}; }
        out.push_back(l);
    }
    const auto crystal = [&](std::string_view kind, double x, double y, double z, double half, double r) { out.push_back(chain(kind, 1, {{x, y, z - half, 0.25 * r}, {x, y, z, r}, {x, y, z + half, 0.25 * r}})); };
    out.push_back(chain("knot", 0, {{18.6, 0, -11.2, 1.2}, {15, 0, -6, 2.1}, {12.9, 0, -0.5, 2.8}, {12, 0, 4.5, 2.8}, {12.2, 0, 11, 1.4}}));   // what grew round the broken bow
    crystal("core", 44, 0, 8, 11, 4.6);
    crystal("room", 30, 13, -4, 6.5, 3.8);
    crystal("shard", 57, -9, 1, 5, 1.9); crystal("shard", 35, -10, 19, 4.5, 1.7); crystal("shard", 53, 10, 22, 5.5, 2.0); crystal("shard", 60, 8, 6, 3.5, 1.3); crystal("shard", 31, -8, 2, 3, 1.1);
    return out;
}
}  // namespace wreck_detail
inline const std::vector<WreckLimb>& wreck_limbs() { static const auto limbs = wreck_detail::build(); return limbs; }

// The player's lamp just now, never saved.
struct WreckLamp { int flashes{}; double dark_s{}; int at{-1}; int wrong{}; };

inline std::array<double, 3> wreck_to_flight_m(const std::array<double, 3>& p) { return {rock_centre_m[0] + wreck_middle_m[0] + p[0], rock_centre_m[1] + wreck_middle_m[1] + p[1], rock_centre_m[2] + wreck_middle_m[2] + p[2]}; }
// Clear space from a point, from the middle of the wrecks, to the nearest limb.
inline RockTouch wreck_point_touch(const std::array<double, 3>& p) {
    RockTouch t;
    for (const auto& l : wreck_limbs()) for (std::size_t i = 0; i + 1 < l.count; ++i) {
        const auto &a = l.at[i], &b = l.at[i + 1];
        const std::array<double, 3> ab{b.x - a.x, b.y - a.y, b.z - a.z}, ap{p[0] - a.x, p[1] - a.y, p[2] - a.z};
        const double u = std::clamp((ap[0] * ab[0] + ap[1] * ab[1] + ap[2] * ab[2]) / (ab[0] * ab[0] + ab[1] * ab[1] + ab[2] * ab[2]), 0.0, 1.0);
        const std::array<double, 3> d{ap[0] - u * ab[0], ap[1] - u * ab[1], ap[2] - u * ab[2]};
        const double far = std::hypot(d[0], d[1], d[2]), gap = far - (a.r + u * (b.r - a.r));
        if (gap < t.gap_m) t = {gap, far > 1e-9 ? std::array<double, 3>{d[0] / far, d[1] / far, d[2] / far} : std::array<double, 3>{0.0, 0.0, -1.0}};
    }
    return t;
}
inline bool wreck_near(const FlightState& s) {
    const auto m = wreck_to_flight_m({});
    return std::hypot(s.position_m[0] - m[0], s.position_m[1] - m[1], s.position_m[2] - m[2]) < 150.0;
}
inline RockTouch wreck_touch(const FlightState& s) {
    RockTouch t;
    if (!wreck_near(s)) return t;
    const auto m = wreck_to_flight_m({});
    for (int i = 0; i <= 8; ++i) {
        auto p = whole_point_m(s, whole_pivot_m + 1.0 - (dock_centres_m + 1.0 + stern_half_length_m - stern_radius_m) * i / 8.0);
        for (std::size_t k = 0; k < 3; ++k) p[k] -= m[k];
        auto one = wreck_point_touch(p);
        one.gap_m -= flight_hull_radius_m;
        if (one.gap_m < t.gap_m) t = one;
    }
    return t;
}
// Keeps the probe outside the wrecks. Returns how fast it struck, or 0.
inline double wreck_contact_v1(FlightState& s) {
    double hardest = 0.0;
    for (int n = 0; n < 12; ++n) {
        const auto t = wreck_touch(s);
        if (t.gap_m >= 0.0) break;
        double into = 0.0;
        for (std::size_t i = 0; i < 3; ++i) { s.position_m[i] += t.out[i] * (1e-6 - t.gap_m); into -= s.velocity_mps[i] * t.out[i]; }
        if (into <= 0.0) continue;
        for (std::size_t i = 0; i < 3; ++i) s.velocity_mps[i] += t.out[i] * into * (1.0 + rock_bounce);
        hardest = std::max(hardest, into);
    }
    return hardest;
}

struct WreckView { double far_m{}, facing{}; bool side{}, steady{}; [[nodiscard]] bool good() const { return far_m <= wreck_reach_m && facing >= wreck_facing && side && steady; } };
inline WreckView wreck_view(const FlightState& s, std::size_t i) {
    const auto& t = wreck_traces[i];
    const auto at = wreck_to_flight_m(t.at_m), eye = whole_front_m(s), nose = flight_to_world(s.attitude, {1.0, 0.0, 0.0});
    const std::array<double, 3> d{at[0] - eye[0], at[1] - eye[1], at[2] - eye[2]};
    WreckView v;
    v.far_m = std::max(1e-9, std::hypot(d[0], d[1], d[2]));
    v.facing = (d[0] * nose[0] + d[1] * nose[1] + d[2] * nose[2]) / v.far_m;
    v.side = -(d[0] * t.out[0] + d[1] * t.out[1] + d[2] * t.out[2]) / v.far_m > wreck_side;
    v.steady = std::hypot(s.velocity_mps[0], s.velocity_mps[1], s.velocity_mps[2]) <= wreck_still_mps;
    return v;
}
// What the eye rests on: the one nearest the middle of the picture. -1 for none.
inline int wreck_looked_at(const FlightState& s) {
    int best = -1; double most = 0.0;
    if (!wreck_near(s)) return -1;
    for (std::size_t i = 0; i < wreck_trace_count; ++i) if (const auto v = wreck_view(s, i); v.good() && v.facing > most) { most = v.facing; best = static_cast<int>(i); }
    return best;
}
// A flash of the lamp at a record that runs. False when there is none to answer.
inline bool wreck_flash(WreckLamp& lamp, const OldWrecks& w, int at) {
    if (at < 0 || !wreck_traces[static_cast<std::size_t>(at)].record || !w.seen(static_cast<std::size_t>(at)) || w.answered[static_cast<std::size_t>(at)]) return false;
    if (lamp.at != at) lamp = {0, 0.0, at, 0};
    lamp.flashes = std::min(lamp.flashes + 1, wreck_flash_most);
    lamp.dark_s = 0.0;
    return true;
}
inline void wrecks_step_v1(OldWrecks& w, WreckLamp& lamp, const FlightState& s, double dt) {
    const int at = wreck_looked_at(s);
    if (at >= 0) { auto& t = w.look_s[static_cast<std::size_t>(at)]; t = std::min(wreck_look_s, t + dt); }
    if (lamp.at < 0) return;
    if (at != lamp.at) { lamp = {}; return; }              // looked away
    if (lamp.flashes == 0) return;
    lamp.dark_s += dt;
    if (lamp.dark_s < wreck_pause_s) return;
    const auto i = static_cast<std::size_t>(at);
    if (lamp.flashes == species_v1[static_cast<std::size_t>(wreck_traces[i].species)].count_base) { w.answered[i] = true; lamp = {}; }
    else { lamp.flashes = 0; lamp.dark_s = 0.0; ++lamp.wrong; }
}
}  // namespace everward::simulation
