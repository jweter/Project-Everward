#pragma once
// Dock Works Mk I (docs/DOCK_WORKS_MK1.md). Versioned gameplay balance (v1).
//
// The finished dock makes workers of its own: diggers that stay on the rock, and survey probes
// that go out to the lights nobody has looked at yet and stay there as eyes.
#include "everward/simulation/space_dock.hpp"
#include <array>
#include <string_view>
#include <vector>

namespace everward::simulation {
inline constexpr int digger_most = 3;
inline constexpr double digger_iron_kg = 50.0, digger_make_s = 300.0;
inline constexpr double works_leave_gas_kg = 20.0;        // the probe keeps this much to steer with
inline constexpr double digger_dig_kgps = 0.2;            // as much again as the dock's own arm
inline constexpr std::size_t survey_most = 2;
inline constexpr double survey_iron_kg = 45.0, survey_gas_kg = 30.0, survey_make_s = 420.0;
inline constexpr double survey_look_s = 900.0;             // it stays this long at each before it goes on

// What to go for. Shares of a kilogram of rock that become gas and iron.
struct DigOrder { std::string_view id; double ice, iron; };
inline constexpr std::array<DigOrder, 3> dig_orders{{{"both", rock_ice_share, rock_iron_share}, {"ice", 0.75, 0.05}, {"iron", 0.10, 0.60}}};
inline constexpr double dig_ice_most = 0.75, dig_iron_most = 0.60;

// Other things that go round this moon. Height over the dock's road, how far round from it, how
// far across it, and what a visitor finds: shares of ice, iron and heavy metal.
struct OrbitBody { std::string_view id; double up_km, round_deg, tilt_deg, across_m, ice, iron, heavy; };
inline constexpr std::array<OrbitBody, 4> orbit_bodies{{
    {"ahead", 0.4, 38.0, 2.0, 140.0, 0.62, 0.08, 0.00},       // a loose heap of dirty ice
    {"low", -3.1, 121.0, 1.0, 45.0, 0.00, 0.12, 0.00},        // a bare stone
    {"high", 9.5, 214.0, 11.0, 310.0, 0.18, 0.27, 0.01},      // the largest
    {"steep", 5.2, 303.0, 34.0, 70.0, 0.00, 0.71, 0.09}}};    // a splinter of some core: metal
// Seconds from one to another; -1 is the dock. Farther round and steeper takes longer.
inline double survey_way_s(int from, int to) {
    const auto at = [](int i) { return i < 0 ? OrbitBody{"dock", 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0} : orbit_bodies[static_cast<std::size_t>(i)]; };
    const auto a = at(from), b = at(to);
    const double turn = std::abs(a.round_deg - b.round_deg), round = std::min(turn, 360.0 - turn);
    return 1800.0 + 30.0 * round + 90.0 * std::abs(a.tilt_deg - b.tilt_deg) + 120.0 * std::abs(a.up_km - b.up_km);
}

struct SurveyProbe {
    int at{-1};                      // where it is, or was last; -1 is the dock
    int to{-1};                      // where it is bound; -1 for nowhere
    double left_s{};                 // until it is there, or until it has looked long enough
};
struct DockWorks {
    std::string making;              // "", "digger" or "survey"
    double make_s{};
    int diggers{};
    std::size_t order{};             // of dig_orders
    std::vector<SurveyProbe> probes;
    bool surveying{};                // the team's order: look at everything that is left
    std::array<bool, 4> seen{};
    double paid_iron_kg{}, paid_gas_kg{};   // of what it cost, from the probe; the rest came from the dock's stores
    [[nodiscard]] double cost_iron_kg() const {
        return digger_iron_kg * (diggers + (making == "digger")) + survey_iron_kg * (static_cast<double>(probes.size()) + (making == "survey"));
    }
    [[nodiscard]] double cost_gas_kg() const { return survey_gas_kg * (static_cast<double>(probes.size()) + (making == "survey")); }
    [[nodiscard]] double dig_kgps(double arm) const { return arm + digger_dig_kgps * diggers; }
    [[nodiscard]] bool all_seen() const { return seen[0] && seen[1] && seen[2] && seen[3]; }
};
inline bool works_valid(const DockWorks& w) {
    if (!w.making.empty() && w.making != "digger" && w.making != "survey") return false;
    if (!std::isfinite(w.make_s) || w.make_s < 0.0 || (w.making.empty() && w.make_s > 0.0) || w.make_s > (w.making == "digger" ? digger_make_s : survey_make_s)) return false;
    if (w.diggers < 0 || w.diggers + (w.making == "digger") > digger_most || w.probes.size() + (w.making == "survey") > survey_most || w.order >= dig_orders.size()) return false;
    if (!std::isfinite(w.paid_iron_kg) || w.paid_iron_kg < 0.0 || w.paid_iron_kg > w.cost_iron_kg() + 1e-9) return false;
    if (!std::isfinite(w.paid_gas_kg) || w.paid_gas_kg < 0.0 || w.paid_gas_kg > w.cost_gas_kg() + 1e-9) return false;
    const int far = static_cast<int>(orbit_bodies.size());
    for (std::size_t i = 0; i < w.probes.size(); ++i) {
        const auto& p = w.probes[i];
        if (p.at < -1 || p.at >= far || p.to < -1 || p.to >= far || !std::isfinite(p.left_s)) return false;
        if (p.at >= 0 && !w.seen[static_cast<std::size_t>(p.at)]) return false;
        if (p.to < 0 ? p.left_s < 0.0 || p.left_s > (p.at < 0 ? 0.0 : survey_look_s) : (p.to == p.at || p.left_s <= 0.0 || p.left_s > survey_way_s(p.at, p.to) || w.seen[static_cast<std::size_t>(p.to)])) return false;
        for (std::size_t j = 0; j < i; ++j) if (p.to >= 0 && w.probes[j].to == p.to) return false;
    }
    // Seen only by going there.
    bool any = false; for (const bool s : w.seen) any = any || s;
    if (any && std::none_of(w.probes.begin(), w.probes.end(), [](const auto& p) { return p.at >= 0; })) return false;
    return !w.surveying || !w.probes.empty();
}
// Why it cannot make one now, "" when it can.
inline std::string works_blocker(const DockWorks& w, std::string_view what, double iron_kg, double gas_kg) {
    if (!w.making.empty()) return "It is making " + std::string(w.making == "digger" ? "a digger" : "a survey probe") + " already";
    if (what == "digger") {
        if (w.diggers >= digger_most) return "There is room for three diggers, and it has them";
        if (iron_kg + 1e-9 < digger_iron_kg) return "A digger takes " + std::to_string(static_cast<int>(digger_iron_kg)) + " kg of iron";
        return {};
    }
    if (what != "survey") return "It cannot make that";
    if (w.probes.size() >= survey_most) return "Both survey probes are made";
    if (iron_kg + 1e-9 < survey_iron_kg) return "A survey probe takes " + std::to_string(static_cast<int>(survey_iron_kg)) + " kg of iron";
    if (gas_kg + 1e-9 < survey_gas_kg) return "A survey probe leaves with " + std::to_string(static_cast<int>(survey_gas_kg)) + " kg of gas in it";
    return {};
}
// Begins one. The dock's stores are used first; the return is what the probe gives.
struct WorksBill { double iron_kg{}, gas_kg{}; };
inline WorksBill works_begin(DockWorks& w, SpaceDock& d, std::string_view what) {
    const double iron = what == "digger" ? digger_iron_kg : survey_iron_kg, gas = what == "digger" ? 0.0 : survey_gas_kg;
    const WorksBill own{std::min(d.iron_kg, iron), std::min(d.gas_kg, gas)};
    d.iron_kg -= own.iron_kg; d.gas_kg -= own.gas_kg;
    w.making = what; w.make_s = 0.0;
    const WorksBill rest{iron - own.iron_kg, gas - own.gas_kg};
    w.paid_iron_kg += rest.iron_kg; w.paid_gas_kg += rest.gas_kg;
    return rest;
}
// Each goes to what is nearest to it and nobody else is bound for.
inline void works_step_v1(DockWorks& w, double dt) {
    if (!w.making.empty()) {
        w.make_s += dt;
        if (w.make_s + 1e-9 >= (w.making == "digger" ? digger_make_s : survey_make_s)) {
            if (w.making == "digger") ++w.diggers; else w.probes.push_back({});
            w.making.clear(); w.make_s = 0.0;
        }
    }
    for (auto& p : w.probes) {
        if (p.to >= 0) {
            p.left_s -= dt;
            if (p.left_s <= 1e-9) { p.at = p.to; p.to = -1; p.left_s = survey_look_s; w.seen[static_cast<std::size_t>(p.at)] = true; }
            continue;
        }
        p.left_s = std::max(0.0, p.left_s - dt);
        if (!w.surveying || p.left_s > 0.0) continue;
        for (int i = 0; i < static_cast<int>(orbit_bodies.size()); ++i) {
            if (w.seen[static_cast<std::size_t>(i)] || std::any_of(w.probes.begin(), w.probes.end(), [&](const auto& o) { return o.to == i; })) continue;
            if (p.to < 0 || survey_way_s(p.at, i) < p.left_s) { p.to = i; p.left_s = survey_way_s(p.at, i); }
        }
    }
}
}  // namespace everward::simulation
