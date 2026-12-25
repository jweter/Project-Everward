#pragma once
// Voyage Mk I (docs/VOYAGE_MK1.md). Versioned gameplay balance (v1).
//
// The probe goes itself to what its survey probes found. The player picks a place, turns the ship
// to the road the computer has worked out, and burns until it is fast enough. Then it coasts. The
// same burn again stops it there; the computer flies that one, and hands over a few hundred
// metres off. The first rock, with the dock on it, is the place at -1.
#include "everward/simulation/dock_works.hpp"
#include <cmath>
#include <numbers>

namespace everward::simulation {
inline constexpr int voyage_nowhere = -2;
inline constexpr double voyage_exhaust_mps = 4500.0;     // of the mended engine (whole_craft_mended), unless a better one is asked for
inline constexpr double voyage_brake_n = 3200.0;          // nose first: two doors turn the jet round (whole_craft_mended)
inline constexpr double voyage_seen_s = 25.0;            // so long before it brakes the place comes into view
inline constexpr double voyage_spare_kg = 25.0;          // to steer with, beyond the four burns there and back
inline constexpr double voyage_true = 0.30;              // drift across the road, as a share of the speed along it
inline constexpr double voyage_relief_kg = 100.0;        // what the dock sends after a ship that cannot get home

struct Voyage {
    int at{-1};                          // where the ship is, or was last
    int to{voyage_nowhere};              // where it is bound
    double left_s{};                     // of the way; 0 before it is on it
    std::array<double, 3> road{};        // the way out, a unit vector in flight axes
    std::array<double, 3> side{};        // where it will stand from the middle of the place: a unit vector
    bool reached{};                      // close to the ground here and still, once
    std::array<bool, 4> been{};
    std::array<double, 4> dug_kg{};      // rock the hauler brought aboard at each, ever
    double relief_s{};                   // until the gas from the dock is here; 0 when none is on its way
    [[nodiscard]] bool plotted() const { return to != voyage_nowhere; }
    [[nodiscard]] bool under_way() const { return left_s > 0.0; }
    [[nodiscard]] bool home() const { return at == -1 && !under_way(); }
    [[nodiscard]] bool any() const { return at != -1 || plotted() || been[0] || been[1] || been[2] || been[3]; }
};

inline OrbitBody voyage_place(int i) { return i < 0 ? OrbitBody{"dock", 0.0, 0.0, 0.0, 66.0, rock_ice_share, rock_iron_share, 0.0} : orbit_bodies[static_cast<std::size_t>(i)]; }
// Its own engine takes the short way round, in half the time a survey probe needs.
inline double voyage_way_s(int from, int to) { return 0.5 * survey_way_s(from, to); }
// The speed to gain at one end, and to lose at the other. Tilting the road costs the most.
inline double voyage_burn_mps(int from, int to, double orbit_mps) {
    const auto a = voyage_place(from), b = voyage_place(to);
    const double turn = std::abs(a.round_deg - b.round_deg), round = std::min(turn, 360.0 - turn);
    return 5.0 + 0.04 * round + 0.6 * std::abs(a.up_km - b.up_km) + orbit_mps * std::sin(std::abs(a.tilt_deg - b.tilt_deg) * std::numbers::pi / 360.0);
}
inline double voyage_burn_kg(double mps, double mass_kg, double exhaust_mps = voyage_exhaust_mps) { return mass_kg * (1.0 - std::exp(-mps / exhaust_mps)); }
// Gas for both burns of one way, for a ship of this weight.
inline double voyage_way_kg(int from, int to, double orbit_mps, double mass_kg, double exhaust_mps = voyage_exhaust_mps) { return voyage_burn_kg(2.0 * voyage_burn_mps(from, to, orbit_mps), mass_kg, exhaust_mps); }
// What must be aboard: there and back again, and some to steer with. Homeward, only the way.
inline double voyage_need_kg(int from, int to, double orbit_mps, double mass_kg, double exhaust_mps = voyage_exhaust_mps) {
    const double back = to < 0 ? 0.0 : voyage_way_kg(to, -1, orbit_mps, mass_kg, exhaust_mps);
    return voyage_way_kg(from, to, orbit_mps, mass_kg, exhaust_mps) + back + (to < 0 ? 0.0 : voyage_spare_kg);
}
inline bool voyage_known(const DockWorks& w, int to) { return to >= -1 && to < static_cast<int>(orbit_bodies.size()) && (to < 0 || w.seen[static_cast<std::size_t>(to)]); }

inline std::string voyage_blocker(const Voyage& v, const DockWorks& w, int to, double gas_kg, double dry_kg, double orbit_mps, bool hauler_home, double exhaust_mps = voyage_exhaust_mps) {
    if (!w.engine) return "The small jets are too weak for the way: mend the main engine first";
    if (!voyage_known(w, to)) return "Nobody has seen that place yet";
    if (v.under_way()) return "The ship is on its way";
    if (to == v.at) return "The ship is there";
    if (!hauler_home) return "Call the hauler home first";
    const double need = voyage_need_kg(v.at, to, orbit_mps, dry_kg + gas_kg, exhaust_mps);
    if (gas_kg + 1e-9 < need) return "It takes " + std::to_string(static_cast<int>(std::ceil(need))) + " kg of gas" + (to < 0 ? "" : " there and back") + ", and there are " + std::to_string(static_cast<int>(gas_kg)) + " kg on board";
    return {};
}
// Out from the ground the ship lies beside. away: from the middle of the place to the ship.
inline std::array<double, 3> voyage_road(int from, int to, std::array<double, 3> away) {
    const auto a = voyage_place(from), b = voyage_place(to);
    const double turn = (b.round_deg - a.round_deg) * std::numbers::pi / 180.0, tilt = (b.tilt_deg - a.tilt_deg) * std::numbers::pi / 180.0;
    std::array<double, 3> way{std::sin(turn) >= 0.0 ? 0.8 : -0.8, 0.4 * std::cos(turn), std::sin(tilt) + 0.02 * (b.up_km - a.up_km)};
    const auto unit = [](std::array<double, 3>& x) { const double n = std::hypot(x[0], x[1], x[2]); if (n > 1e-9) for (auto& y : x) y /= n; else x = {1.0, 0.0, 0.0}; };
    unit(way); unit(away);
    // At least 30 degrees clear of level ground.
    for (int i = 0; i < 40 && way[0] * away[0] + way[1] * away[1] + way[2] * away[2] < 0.5; ++i) { for (std::size_t k = 0; k < 3; ++k) way[k] += 0.15 * away[k]; unit(way); }
    return way;
}
inline double voyage_along_mps(const Voyage& v, const std::array<double, 3>& speed) { return v.road[0] * speed[0] + v.road[1] * speed[1] + v.road[2] * speed[2]; }
inline double voyage_across_mps(const Voyage& v, const std::array<double, 3>& speed) {
    const double along = voyage_along_mps(v, speed);
    return std::hypot(speed[0] - along * v.road[0], speed[1] - along * v.road[1], speed[2] - along * v.road[2]);
}
// Fast enough, and true enough, to be on the way.
inline bool voyage_fast(const Voyage& v, const std::array<double, 3>& speed, double orbit_mps) {
    const double along = voyage_along_mps(v, speed);
    return along >= voyage_burn_mps(v.at, v.to, orbit_mps) && voyage_across_mps(v, speed) <= voyage_true * along;
}
// How far off it is handed over, from the middle.
inline double voyage_stand_m(int place) { return 1.8 * voyage_place(place).across_m + 130.0; }

inline bool voyage_valid(const Voyage& v, const DockWorks& w) {
    const auto unit = [](const std::array<double, 3>& x) { return std::abs(std::hypot(x[0], x[1], x[2]) - 1.0) < 1e-6; };
    if (!voyage_known(w, v.at) || (v.any() && !w.engine)) return false;
    if (v.under_way() && v.reached) return false;
    if (v.at >= 0 && !v.been[static_cast<std::size_t>(v.at)]) return false;
    if (v.plotted() && (!voyage_known(w, v.to) || v.to == v.at || !unit(v.road) || !unit(v.side))) return false;
    if (!std::isfinite(v.left_s) || v.left_s < 0.0 || (v.under_way() && (!v.plotted() || v.left_s > voyage_way_s(v.at, v.to)))) return false;
    if (!std::isfinite(v.relief_s) || v.relief_s < 0.0 || (v.relief_s > 0.0 && (v.home() || v.relief_s > survey_way_s(-1, v.at)))) return false;
    for (std::size_t i = 0; i < v.been.size(); ++i)
        if (!std::isfinite(v.dug_kg[i]) || v.dug_kg[i] < 0.0 || (v.been[i] && !w.seen[i]) || (v.dug_kg[i] > 0.0 && !v.been[i])) return false;
    return true;
}
// The end of the way: straight in, nose first, and stopped where it stands off.
inline double voyage_brake_s(const Voyage& v, double orbit_mps, double mass_kg) { return voyage_burn_mps(v.at, v.to, orbit_mps) * mass_kg / voyage_brake_n; }
struct VoyageLeg { double out_m{}, mps{}; };             // from where it will stand, and how fast it comes in
inline VoyageLeg voyage_leg(const Voyage& v, double orbit_mps, double mass_kg) {
    const double slow = voyage_brake_n / mass_kg, brake = voyage_brake_s(v, orbit_mps, mass_kg), fast = voyage_burn_mps(v.at, v.to, orbit_mps);
    if (v.left_s <= brake) return {0.5 * slow * v.left_s * v.left_s, slow * v.left_s};
    return {0.5 * fast * brake + fast * std::min(v.left_s - brake, voyage_seen_s), fast};
}
// What it dug out there came to.
struct VoyageGot { double kg{}, ice{}, iron{}, heavy{}; };
inline VoyageGot voyage_got(const Voyage& v) {
    VoyageGot g;
    for (std::size_t i = 0; i < v.dug_kg.size(); ++i) {
        const double kg = v.dug_kg[i];
        g.kg += kg; g.ice += kg * orbit_bodies[i].ice; g.iron += kg * orbit_bodies[i].iron; g.heavy += kg * orbit_bodies[i].heavy;
    }
    return g;
}
}  // namespace everward::simulation
