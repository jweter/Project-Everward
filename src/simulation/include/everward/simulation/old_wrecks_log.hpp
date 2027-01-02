#pragma once
// What the player has found out at the old wrecks (docs/OLD_WRECKS_MK1.md), as a save keeps it.
// Where the wrecks are and how they are looked at is in old_wrecks.hpp.
#include "everward/simulation/civilizations.hpp"
#include "everward/simulation/float_ring.hpp"
#include "everward/simulation/voyage.hpp"

namespace everward::simulation {
inline constexpr int wreck_place = 2;     // the great rock (orbit_bodies)
inline constexpr double wreck_look_s = 5.0;

// What can be found out there, each at its own spot. out: the way it can be looked at from.
struct WreckTrace { std::string_view id; int species; std::array<double, 3> at_m, out; bool record; };
inline constexpr std::size_t wreck_trace_count = 7, wreck_core = 5, wreck_arc = 6;
inline constexpr std::array<WreckTrace, wreck_trace_count> wreck_traces{{
    {"ribs", 0, {-44.0, -14.5, -11.0}, {0.0, -0.316, -0.949}, false},
    {"door", 0, {-58.0, -0.2, -5.6}, {0.0, 0.0, -1.0}, false},
    {"heart", 0, {-26.0, 3.0, -4.4}, {0.0, 0.0, -1.0}, true},
    {"joint", -1, {11.0, 0.0, 0.4}, {0.0, 0.0, -1.0}, false},
    {"room", 1, {30.0, 13.0, -9.0}, {0.0, 0.316, -0.949}, false},
    {"core", 1, {44.0, 0.0, -2.0}, {0.0, 0.0, -1.0}, true},
    {"arc", 1, {68.5, 0.0, -12.6}, {0.316, 0.0, -0.949}, false}}};

struct OldWrecks {
    std::array<double, wreck_trace_count> look_s{};
    std::array<bool, wreck_trace_count> answered{};      // only a record can be
    FloatRing ring{};                                    // built from what the pale one knew
    [[nodiscard]] bool knows_ring() const { return done(wreck_core) && done(wreck_arc); }
    [[nodiscard]] bool seen(std::size_t i) const { return look_s[i] >= wreck_look_s; }
    [[nodiscard]] bool done(std::size_t i) const { return seen(i) && (!wreck_traces[i].record || answered[i]); }
    [[nodiscard]] bool any() const { for (const double s : look_s) if (s > 0.0) return true; return false; }
    [[nodiscard]] int known() const { int n = 0; for (std::size_t i = 0; i < wreck_trace_count; ++i) n += done(i); return n; }
    [[nodiscard]] bool all() const { return known() == static_cast<int>(wreck_trace_count); }
};
inline bool wrecks_valid(const OldWrecks& w, const Voyage& v) {
    if (w.any() && !v.been[static_cast<std::size_t>(wreck_place)]) return false;
    for (std::size_t i = 0; i < wreck_trace_count; ++i) {
        if (!std::isfinite(w.look_s[i]) || w.look_s[i] < 0.0 || w.look_s[i] > wreck_look_s) return false;
        if (w.answered[i] && (!wreck_traces[i].record || !w.seen(i))) return false;
    }
    return ring_valid(w.ring, w.knows_ring());
}
}  // namespace everward::simulation
