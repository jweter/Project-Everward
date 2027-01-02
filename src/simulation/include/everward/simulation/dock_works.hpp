#pragma once
// Dock Works Mk I (docs/DOCK_WORKS_MK1.md). Versioned gameplay balance (v1).
//
// The finished dock makes workers of its own: diggers that stay on the rock, and survey probes
// that go out to the lights nobody has looked at yet and stay there as eyes. Freighters then
// fetch what is worth having out there (docs/FREIGHT_MK1.md): the metal that mends the main engine.
#include "everward/simulation/far_family.hpp"
#include "everward/simulation/ship_designs.hpp"
#include "everward/simulation/shipyard.hpp"
#include "everward/simulation/space_dock.hpp"
#include "everward/simulation/station.hpp"
#include <algorithm>
#include <array>
#include <cstdint>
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

inline constexpr std::size_t freighter_most = 2;
inline constexpr double freighter_iron_kg = 80.0, freighter_gas_kg = 40.0, freighter_make_s = 480.0;
inline constexpr double freight_fuel_kg = 20.0, freight_load_kg = 400.0, freight_dig_s = 500.0;
inline constexpr double engine_heavy_kg = 36.0, engine_iron_kg = 150.0, engine_make_s = 900.0;

// Factory Mk I (docs/FACTORY_MK1.md): a hall on the ring that keeps as many of each as it was told
// to, and sends the freighters where they are wanted. It has room for a small fleet.
inline constexpr double factory_iron_kg = 300.0, factory_heavy_kg = 24.0, factory_make_s = 900.0;
inline constexpr double factory_pace = 2.0;                // with the hall the dock makes things in half the time
inline constexpr std::size_t fleet_most = 8;
// A store room holds as much again as the dock had at first, so that a fleet's loads have a place.
inline constexpr int silo_most = 4;
inline constexpr double silo_iron_kg = 120.0, silo_make_s = 600.0;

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
enum class FreightLeg : int { home, out, dig, back };
struct Freighter {
    int bound{-1};                   // the player's order: a body, or -1 to rest at the dock
    FreightLeg leg{FreightLeg::home};
    int body{-1};                    // where this trip goes
    double left_s{};                 // of this leg
};
// The first child (docs/FIRST_SUCCESSOR_MK1.md; what is done with it is in first_successor.hpp).
inline constexpr int successor_pieces = 6;
inline constexpr double successor_piece_iron_kg = 150.0, successor_piece_heavy_kg = 12.0, successor_piece_s = 480.0;
inline constexpr double successor_gas_kg = 200.0;
inline constexpr std::size_t successor_name_most = 16;
inline constexpr std::array<std::string_view, 3> successor_betters{{"engine", "eye", "hold"}};
inline constexpr std::array<std::string_view, 3> successor_tasks{{"look", "dock", "spread"}};
struct Successor {
    std::string better, task, name;  // its maker's three choices; all empty until it is designed
    int pieces{};                    // welded together
    double piece_s{};                // into the piece being made
    bool awake{};
    double gone_s{-1.0};             // since it left; below zero while it is here
    int version{};                   // the design it is built to (ship_designs.hpp)
    [[nodiscard]] bool begun() const { return !name.empty(); }
    [[nodiscard]] bool whole() const { return pieces >= successor_pieces; }
    [[nodiscard]] int paid_pieces() const { return pieces + (piece_s > 0.0 ? 1 : 0); }
};
// Letters, digits, spaces, hyphens and full stops, and not only spaces.
inline bool successor_name_ok(std::string_view name) {
    if (name.empty() || name.size() > successor_name_most || name.front() == ' ' || name.back() == ' ') return false;
    return std::all_of(name.begin(), name.end(), [](char c) { return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == ' ' || c == '-' || c == '.'; });
}
inline bool successor_valid(const Successor& c) {
    if (!std::isfinite(c.piece_s) || !std::isfinite(c.gone_s)) return false;
    if (!c.begun()) return c.better.empty() && c.task.empty() && c.pieces == 0 && c.piece_s == 0.0 && !c.awake && c.gone_s == -1.0;
    if (!successor_name_ok(c.name) || std::find(successor_betters.begin(), successor_betters.end(), c.better) == successor_betters.end()
        || std::find(successor_tasks.begin(), successor_tasks.end(), c.task) == successor_tasks.end()) return false;
    if (c.pieces < 0 || c.pieces > successor_pieces || c.piece_s < 0.0 || c.piece_s >= successor_piece_s || (c.whole() && c.piece_s > 0.0)) return false;
    return (!c.awake || c.whole()) && (c.gone_s == -1.0 || (c.gone_s >= 0.0 && c.awake));
}

// Where a digger is, and where it digs (docs/DIGGER_DRIVE_MK1.md; the ground is in digger_drive.hpp).
// Unit ways from the middle of the rock. All zero: its own patch at the foot of the dock.
struct DiggerSpot { std::array<double, 3> at{}, spot{}; };
struct Factory {
    bool built{}, working{};
    int diggers{}, probes{}, silos{};   // how many to keep
    std::array<int, 4> routes{};     // how many freighters to keep on the way to each body
    [[nodiscard]] int freighters() const { return routes[0] + routes[1] + routes[2] + routes[3]; }
    [[nodiscard]] bool plain() const { return !built && !working && diggers == 0 && probes == 0 && silos == 0 && freighters() == 0; }
};
// Build List Mk I (docs/BUILD_LIST_MK1.md): what the dock takes up one after the other by itself, and
// what the freighters fetch for.
inline constexpr std::size_t build_list_most = 8;
struct BuildList {
    std::vector<std::string> what;
    bool working{};
    [[nodiscard]] bool plain() const { return what.empty() && !working; }
};
struct DockWorks {
    std::string making;              // "", "digger", "survey", "freighter", "engine", "factory", "silo", "ear", "center", "seed" or one of station_kinds
    double make_s{};
    int diggers{};
    std::size_t order{};             // of dig_orders
    std::array<DiggerSpot, digger_most> spots{};
    std::vector<SurveyProbe> probes;
    bool surveying{};                // the team's order: look at everything that is left
    std::array<bool, 4> seen{};
    std::vector<Freighter> freighters;
    std::array<std::int64_t, 4> trips{};    // loads brought home from each body
    bool engine{};                   // the main engine is mended
    double hauled_heavy_kg{};        // heavy metal the probe itself brought home (voyage.hpp)
    Factory factory;
    int silos{};                     // store rooms that stand
    Shipyard yard;                   // the ship behind the dock (shipyard.hpp)
    ControlCenter center;            // control_center.hpp
    Station station;                 // station.hpp
    BuildList list;
    Successor child;
    FarFamily family;                // those that have left (far_family.hpp)
    Successor body;                  // the one the player moved into (change_of_body.hpp)
    std::vector<ShipDesign> designs; // version 2 and on
    // Children the player let go before the one in the ring, or before the last that left it.
    [[nodiscard]] int gone_before() const { return std::max(0, family.own() - (child.gone_s >= 0.0 ? 1 : 0)); }
    double paid_iron_kg{}, paid_gas_kg{};   // of what it cost, from the probe; the rest came from the dock's stores
    [[nodiscard]] int center_paid() const { return center.level + (making == "center"); }
    [[nodiscard]] int modules_paid() const { return station.out() + (station_kind(making) >= 0); }
    [[nodiscard]] int seeds_paid() const { return station.swarm.out() + (making == "seed"); }
    [[nodiscard]] int hearts_paid() const { return station.great.out() + (making == "heart"); }
    [[nodiscard]] double cost_iron_kg() const {
        return digger_iron_kg * (diggers + (making == "digger")) + survey_iron_kg * (static_cast<double>(probes.size()) + (making == "survey"))
             + freighter_iron_kg * (static_cast<double>(freighters.size()) + (making == "freighter")) + (engine || making == "engine" ? engine_iron_kg : 0.0)
             + (factory.built || making == "factory" ? factory_iron_kg : 0.0) + silo_iron_kg * (silos + (making == "silo"))
             + (family.ear || making == "ear" ? ear_iron_kg : 0.0)
             + yard.cost_iron_kg()
             + center_iron_total_kg(center_paid()) + program_iron_kg * center.paid_steps() + module_iron_total_kg(modules_paid()) + collector_iron_kg * station.collectors_paid() + seed_iron_total_kg(seeds_paid()) + heart_iron_total_kg(hearts_paid())
             + successor_piece_iron_kg * (child.paid_pieces() + body.paid_pieces() + successor_pieces * gone_before());
    }
    [[nodiscard]] double cost_gas_kg() const { return survey_gas_kg * (static_cast<double>(probes.size()) + (making == "survey")) + freighter_gas_kg * (static_cast<double>(freighters.size()) + (making == "freighter")) + (child.awake ? successor_gas_kg : 0.0) + (body.awake ? successor_gas_kg : 0.0) + successor_gas_kg * gone_before() + program_gas_kg * center.paid_steps() + yard.tanked_kg; }
    // Heavy metal at the dock: what came, less what the engine and the child took.
    [[nodiscard]] double heavy_kg() const {
        double kg = hauled_heavy_kg - (engine || making == "engine" ? engine_heavy_kg : 0.0) - (factory.built || making == "factory" ? factory_heavy_kg : 0.0);
        kg += family.got_heavy_kg - center_heavy_total_kg(center_paid()) + station.foundry_kg - module_heavy_kg * modules_paid() - seed_heavy_kg * seeds_paid() - heart_heavy_kg * hearts_paid();
        kg -= yard.cost_heavy_kg();
        kg -= successor_piece_heavy_kg * (child.paid_pieces() + body.paid_pieces() + successor_pieces * gone_before());
        for (std::size_t i = 0; i < trips.size(); ++i) kg += static_cast<double>(trips[i]) * freight_load_kg * orbit_bodies[i].heavy;
        return std::abs(kg) < 1e-9 ? 0.0 : kg;
    }
    [[nodiscard]] std::size_t freighters_most() const { return (factory.built ? fleet_most : freighter_most) + hangar_berths * static_cast<std::size_t>(station.count(2)); }
    [[nodiscard]] double study_pace() const { return (1.0 + laboratory_gain * station.count(1)) * station.light_gain(2); }
    [[nodiscard]] double study_pace_most() const { return (1.0 + laboratory_gain * station.count(1)) * station.light_most(); }
    [[nodiscard]] double dig_kgps(double arm) const { return arm + digger_dig_kgps * diggers; }
    [[nodiscard]] bool all_seen() const { return seen[0] && seen[1] && seen[2] && seen[3]; }
};
// Everybody who has no version yet gets one: those the children made, and all of them in a game
// from before there were versions. One like its maker is built to its maker's design.
inline void designs_fill(DockWorks& w) {
    const auto lay = [&](std::string name, std::string_view better, int from) {
        w.designs.push_back({std::move(name), std::string(better), from});
        return design_number(w.designs.size() - 1);
    };
    if (w.body.begun() && w.body.version == 0) w.body.version = lay("", w.body.better, 1);
    for (auto& c : w.family.children) {
        if (c.version != 0) continue;
        if (c.parent < 0) { c.version = lay("", c.better, 1); continue; }
        const int from = w.family.children.at(static_cast<std::size_t>(c.parent)).version;
        const auto same = std::find_if(w.designs.begin(), w.designs.end(), [&](const auto& d) { return d.better == c.better && d.from == from; });
        const auto* maker = design_of(w.designs, from);
        c.version = maker && maker->better == c.better ? from : same != w.designs.end() ? design_number(static_cast<std::size_t>(same - w.designs.begin()))
                  : lay(design_suggestion(w.designs, c.better), c.better, from);
    }
    if (!w.child.begun() || w.child.version != 0) return;
    for (const auto& c : w.family.children) if (w.child.gone_s >= 0.0 && c.name == w.child.name) w.child.version = c.version;
    if (w.child.version == 0) w.child.version = lay("", w.child.better, 1);
}
inline bool designs_valid(const DockWorks& w) {
    if (w.designs.size() > designs_most) return false;
    for (std::size_t i = 0; i < w.designs.size(); ++i) {
        const auto& d = w.designs[i];
        if ((!d.name.empty() && (!successor_name_ok(d.name) || design_named(w.designs, d.name) != design_number(i))) || d.from < 1 || d.from >= design_number(i)
            || std::find(successor_betters.begin(), successor_betters.end(), d.better) == successor_betters.end()) return false;
    }
    const auto fits = [&](const auto& c) { const auto* d = design_of(w.designs, c.version); return d && d->better == c.better; };
    return (!w.child.begun() || fits(w.child)) && (!w.body.begun() || fits(w.body)) && std::all_of(w.family.children.begin(), w.family.children.end(), fits);
}
inline double works_make_s(const DockWorks& w) {
    const std::string_view what = w.making;
    return what == "digger" ? digger_make_s : what == "survey" ? survey_make_s : what == "freighter" ? freighter_make_s : what == "engine" ? engine_make_s : what == "factory" ? factory_make_s : what == "silo" ? silo_make_s : what == "ear" ? ear_make_s : what == "center" ? center_level_s(w.center.level + 1) : station_kind(what) >= 0 ? module_make_s : what == "seed" ? seed_make_s : what == "heart" ? heart_make_s : 0.0;
}
// There, a load dug, and home again.
inline double freight_trip_s(int body) { return 2.0 * survey_way_s(-1, body) + freight_dig_s; }
inline double freight_leg_s(FreightLeg leg, int body) { return leg == FreightLeg::home ? 0.0 : leg == FreightLeg::dig ? freight_dig_s : survey_way_s(-1, body); }
inline bool freight_valid(const DockWorks& w) {
    const int far = static_cast<int>(orbit_bodies.size());
    if (w.freighters.size() + (w.making == "freighter") > w.freighters_most() || w.heavy_kg() < 0.0 || (w.engine && w.making == "engine")) return false;
    for (std::size_t i = 0; i < w.trips.size(); ++i)
        if (w.trips[i] < 0 || w.trips[i] > 1000000 || (w.trips[i] > 0 && (w.freighters.empty() || !w.seen[i]))) return false;
    for (const auto& f : w.freighters) {
        const int leg = static_cast<int>(f.leg);
        if (f.bound < -1 || f.bound >= far || f.body < -1 || f.body >= far || leg < 0 || leg > 3 || !std::isfinite(f.left_s) || f.left_s < 0.0) return false;
        if (f.bound >= 0 && !w.seen[static_cast<std::size_t>(f.bound)]) return false;
        if (f.leg == FreightLeg::home ? f.body != -1 || f.left_s > 0.0 : f.body < 0 || !w.seen[static_cast<std::size_t>(f.body)] || f.left_s > freight_leg_s(f.leg, f.body)) return false;
    }
    return true;
}
inline bool factory_valid(const DockWorks& w) {
    const auto& f = w.factory;
    if (w.silos < 0 || w.silos + (w.making == "silo") > silo_most) return false;
    if (!f.built) return f.plain() && w.silos == 0 && w.making != "silo" && (w.making != "factory" || w.engine);
    if (f.silos < 0 || f.silos > silo_most) return false;
    if (!w.engine || w.making == "factory" || f.diggers < 0 || f.diggers > digger_most || f.probes < 0 || f.probes > static_cast<int>(survey_most)) return false;
    for (std::size_t i = 0; i < f.routes.size(); ++i) if (f.routes[i] < 0 || f.routes[i] > static_cast<int>(w.freighters_most()) || (f.routes[i] > 0 && !w.seen[i])) return false;
    return f.freighters() <= static_cast<int>(w.freighters_most());
}
inline bool build_list_takes(std::string_view what) { return what == "center" || what == "silo" || what == "seed" || station_kind(what) >= 0; }
inline bool works_valid(const DockWorks& w) {
    if (!w.list.plain() && (w.center.level < 1 || w.list.what.size() > build_list_most || !std::all_of(w.list.what.begin(), w.list.what.end(), [](const auto& x) { return build_list_takes(x); }))) return false;
    if (!w.making.empty() && works_make_s(w) <= 0.0) return false;
    if (!station_valid(w.station) || w.modules_paid() > station_places(w.center.level) || (w.station.adrift >= 0 && station_kind(w.making) >= 0)) return false;
    if (const auto& s = w.station.swarm; w.seeds_paid() > 0 && (w.center.level < seed_center_level || w.station.collectors < collectors_each || w.seeds_paid() > static_cast<int>(sun_stones.size()) || (s.seed && w.making == "seed"))) return false;
    if (w.making == "heart" && (w.station.swarm.marks() < 1 || w.station.great.heart || w.station.great.at_work())) return false;
    if (w.hearts_paid() > static_cast<int>(great_forms.size())) return false;
    for (const auto& s : w.station.great.ships) if (!s.name.empty() && !successor_name_ok(s.name)) return false;
    if (!center_valid(w.center) || (w.making == "center" && w.center.level >= center_level_most)) return false;
    if (!std::isfinite(w.hauled_heavy_kg) || w.hauled_heavy_kg < 0.0) return false;
    for (const auto& d : w.yard.drawings) if (!successor_name_ok(d.name)) return false;
    if (w.yard.berth && !successor_name_ok(w.yard.berth->drawing.name)) return false;
    for (const auto& s : w.yard.ships) if (!successor_name_ok(s.drawing.name)) return false;
    if (w.yard.swarm && !successor_name_ok(w.yard.swarm->drawing.name)) return false;
    if (!yard_valid(w.yard, w.factory.built) || (!w.yard.name.empty() && (!w.yard.bot || !successor_name_ok(w.yard.name)))) return false;
    if (!far_valid(w.family) || (w.child.gone_s >= 0.0 && w.family.own() < 1) || (!w.engine && !w.family.children.empty())) return false;
    for (const auto& c : w.family.children)
        if (!successor_name_ok(c.name) || std::find(successor_betters.begin(), successor_betters.end(), c.better) == successor_betters.end()
            || std::find(successor_tasks.begin(), successor_tasks.end(), c.task) == successor_tasks.end()) return false;
    // The place in the ring stays taken until the next is designed, or until you moved into one.
    if (!w.family.children.empty() && !w.child.begun() && !w.body.begun()) return false;
    if (w.making == "ear" && (w.family.ear || w.family.children.empty())) return false;
    if (!designs_valid(w)) return false;
    if (!successor_valid(w.child) || (w.child.begun() && !w.engine)) return false;
    if (!successor_valid(w.body) || (w.body.begun() && (!w.engine || !w.body.awake || w.body.gone_s != -1.0))) return false;
    if (!std::isfinite(w.make_s) || w.make_s < 0.0 || w.make_s > works_make_s(w) || !freight_valid(w) || !factory_valid(w)) return false;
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
    if (!w.making.empty()) return "It is making " + std::string(w.making == "digger" ? "a digger" : w.making == "survey" ? "a survey probe" : w.making == "freighter" ? "a freighter" : w.making == "factory" ? "the factory hall" : w.making == "silo" ? "a store room" : w.making == "ear" ? "a dish to listen with" : w.making == "center" ? "the control center" : w.making == "foundry" ? "a foundry" : w.making == "laboratory" ? "a laboratory" : w.making == "hangar" ? "a hangar" : w.making == "observatory" ? "an observatory" : w.making == "receiver" ? "a sun station" : w.making == "seed" ? "a seed for the sun" : w.making == "heart" ? "the heart of a great ship" : "the parts for the main engine") + " already";
    if (what == "digger") {
        if (w.diggers >= digger_most) return "There is room for three diggers, and it has them";
        if (iron_kg + 1e-9 < digger_iron_kg) return "A digger takes " + std::to_string(static_cast<int>(digger_iron_kg)) + " kg of iron";
        return {};
    }
    const auto kg = [](double x) { return std::to_string(static_cast<int>(x)) + " kg"; };
    if (what == "freighter") {
        if (w.freighters.size() >= w.freighters_most()) return w.factory.built ? "The ring has no berth for another freighter" : "Both freighters are made";
        if (iron_kg + 1e-9 < freighter_iron_kg) return "A freighter takes " + kg(freighter_iron_kg) + " of iron";
        if (gas_kg + 1e-9 < freighter_gas_kg) return "A freighter takes " + kg(freighter_gas_kg) + " of gas";
        return {};
    }
    if (what == "engine") {
        if (w.engine) return "The main engine is mended";
        if (w.heavy_kg() + 1e-9 < engine_heavy_kg) return "The main engine takes " + kg(engine_heavy_kg) + " of heavy metal: have a freighter bring it";
        if (iron_kg + 1e-9 < engine_iron_kg) return "The main engine takes " + kg(engine_iron_kg) + " of iron";
        return {};
    }
    if (what == "factory") {
        if (w.factory.built) return "The factory hall stands";
        if (!w.engine) return "Mend the main engine first";
        if (w.heavy_kg() + 1e-9 < factory_heavy_kg) return "The factory hall takes " + kg(factory_heavy_kg) + " of heavy metal for its tools: have a freighter bring it";
        if (iron_kg + 1e-9 < factory_iron_kg) return "The factory hall takes " + kg(factory_iron_kg) + " of iron";
        return {};
    }
    if (what == "silo") {
        if (!w.factory.built) return "Only the factory makes store rooms";
        if (w.silos >= silo_most) return "The ring has no place for another store room";
        if (iron_kg + 1e-9 < silo_iron_kg) return "A store room takes " + kg(silo_iron_kg) + " of iron";
        return {};
    }
    if (what == "ear") {
        if (w.family.ear) return "The dish stands";
        if (w.family.children.empty()) return "Nobody is out there to listen to";
        if (iron_kg + 1e-9 < ear_iron_kg) return "The dish takes " + kg(ear_iron_kg) + " of iron";
        return {};
    }
    if (what == "center") {
        const int next = w.center.level + 1;
        const std::string it = next == 1 ? "The control center" : "Level " + std::to_string(next);
        if (next > center_level_most) return "The control center is as large as it can be";
        if (w.heavy_kg() + 1e-9 < center_level_heavy_kg(next)) return it + " takes " + kg(center_level_heavy_kg(next)) + " of heavy metal: have a freighter bring it";
        if (iron_kg + 1e-9 < center_level_iron_kg(next)) return it + " takes " + kg(center_level_iron_kg(next)) + " of iron";
        return {};
    }
    if (station_kind(what) >= 0) {
        const int next = w.station.out() + 1;
        if (w.center.level < 1) return "Build the control center first";
        if (w.station.adrift >= 0) return "Put the " + std::string(w.station.adrift == 4 ? "sun station" : station_kinds[static_cast<std::size_t>(w.station.adrift)]) + " in its place first";
        if (next > station_places_most) return "Every place on the boom is taken";
        if (next > station_places(w.center.level)) return "Level " + std::to_string(w.center.level + 1) + " of the control center opens the next place";
        if (w.heavy_kg() + 1e-9 < module_heavy_kg) return "The next module takes " + kg(module_heavy_kg) + " of heavy metal: have a freighter bring it";
        if (iron_kg + 1e-9 < module_iron_at_kg(next)) return "The next module takes " + kg(module_iron_at_kg(next)) + " of iron";
        return {};
    }
    if (what == "seed") {
        const auto& s = w.station.swarm;
        if (w.station.count(4) < 1) return "Build a sun station first";
        if (w.center.level < seed_center_level) return "Level " + std::to_string(seed_center_level) + " of the control center can work a seed out";
        if (w.station.collectors < collectors_each) return "Learn on your own mirrors first: " + std::to_string(w.station.collectors) + " of " + std::to_string(collectors_each) + " fly";
        if (s.seed) return "A seed is ready: send it";
        if (s.yards.size() >= sun_stones.size()) return "Your yards are at every stone";
        if (w.heavy_kg() + 1e-9 < seed_heavy_kg) return "A seed takes " + kg(seed_heavy_kg) + " of heavy metal: have a freighter bring it";
        if (iron_kg + 1e-9 < seed_iron_at_kg(s.out() + 1)) return "A seed takes " + kg(seed_iron_at_kg(s.out() + 1)) + " of iron";
        return {};
    }
    if (what == "heart") {
        const auto& g = w.station.great;
        if (w.station.swarm.marks() < 1) return "It takes as much light as all people on Earth use: more mirrors round the sun";
        if (g.heart) return "A heart is ready: choose the form of the ship";
        if (g.at_work()) return "Finish the great ship you are building first";
        if (g.ships.size() >= great_forms.size()) return "You have a great ship of every form";
        if (w.heavy_kg() + 1e-9 < heart_heavy_kg) return "A heart takes " + kg(heart_heavy_kg) + " of heavy metal: have a freighter bring it";
        if (iron_kg + 1e-9 < heart_iron_at_kg(g.out() + 1)) return "A heart takes " + kg(heart_iron_at_kg(g.out() + 1)) + " of iron";
        return {};
    }
    if (what != "survey") return "It cannot make that";
    if (w.probes.size() >= survey_most) return "Both survey probes are made";
    if (iron_kg + 1e-9 < survey_iron_kg) return "A survey probe takes " + std::to_string(static_cast<int>(survey_iron_kg)) + " kg of iron";
    if (gas_kg + 1e-9 < survey_gas_kg) return "A survey probe leaves with " + std::to_string(static_cast<int>(survey_gas_kg)) + " kg of gas in it";
    return {};
}
// The dock's stores are used first; the return is what the probe gives.
struct WorksBill { double iron_kg{}, gas_kg{}; };
inline WorksBill works_pay(DockWorks& w, SpaceDock& d, double iron, double gas) {
    const WorksBill own{std::min(d.iron_kg, iron), std::min(d.gas_kg, gas)};
    d.iron_kg -= own.iron_kg; d.gas_kg -= own.gas_kg;
    const WorksBill rest{iron - own.iron_kg, gas - own.gas_kg};
    w.paid_iron_kg += rest.iron_kg; w.paid_gas_kg += rest.gas_kg;
    return rest;
}
// Begins one.
inline WorksBill works_begin(DockWorks& w, SpaceDock& d, std::string_view what) {
    const double iron = what == "digger" ? digger_iron_kg : what == "survey" ? survey_iron_kg : what == "freighter" ? freighter_iron_kg : what == "factory" ? factory_iron_kg : what == "silo" ? silo_iron_kg : what == "ear" ? ear_iron_kg : what == "center" ? center_level_iron_kg(w.center.level + 1) : station_kind(what) >= 0 ? module_iron_at_kg(w.station.out() + 1) : what == "seed" ? seed_iron_at_kg(w.station.swarm.out() + 1) : what == "heart" ? heart_iron_at_kg(w.station.great.out() + 1) : engine_iron_kg;
    const double gas = what == "survey" ? survey_gas_kg : what == "freighter" ? freighter_gas_kg : 0.0;
    w.making = what; w.make_s = 0.0;
    return works_pay(w, d, iron, gas);
}
// Takes up the next step of a program. What it costs must be there (program_blocker).
inline WorksBill program_begin(DockWorks& w, SpaceDock& d, int p) {
    const double iron = program_step_iron_kg(w.center, p), gas = program_step_gas_kg(w.center, p);
    w.center.study = p; w.center.study_s = 0.0;
    return works_pay(w, d, iron, gas);
}
inline double works_pace(const DockWorks& w) { return (w.factory.built ? factory_pace : 1.0) * w.center.build_gain() * w.station.light_gain(1); }
inline double works_pace_most(const DockWorks& w) { return (w.factory.built ? factory_pace : 1.0) * w.center.build_gain() * w.station.light_most(); }
// Each goes to what is nearest to it and nobody else is bound for.
inline void works_step_v1(DockWorks& w, double dt) {
    if (!w.making.empty()) {
        w.make_s += dt * works_pace(w);
        if (w.make_s + 1e-9 >= works_make_s(w)) {
            if (w.making == "digger") ++w.diggers;
            else if (w.making == "survey") w.probes.push_back({});
            else if (w.making == "freighter") w.freighters.push_back({});
            else if (w.making == "factory") w.factory.built = true;
            else if (w.making == "silo") ++w.silos;
            else if (w.making == "ear") w.family.ear = true;
            else if (w.making == "center") ++w.center.level;
            else if (const int kind = station_kind(w.making); kind >= 0) w.station.adrift = kind;
            else if (w.making == "seed") w.station.swarm.seed = true;
            else if (w.making == "heart") w.station.great.heart = true;
            else w.engine = true;
            w.making.clear(); w.make_s = 0.0;
        }
    }
    for (auto& p : w.probes) {
        if (p.to >= 0) {
            p.left_s -= dt * w.center.freight_gain();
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
// Why a freighter cannot be sent there, "" when it can. Rest (-1) is always open to it.
inline std::string freight_blocker(const DockWorks& w, std::size_t which, int body) {
    if (which >= w.freighters.size()) return "There is no such freighter";
    if (body < -1 || body >= static_cast<int>(orbit_bodies.size())) return "There is no such place";
    if (body >= 0 && !w.seen[static_cast<std::size_t>(body)]) return "Nobody has looked at that yet";
    return {};
}
inline bool freight_order(DockWorks& w, std::size_t which, int body) {
    if (!freight_blocker(w, which, body).empty()) return false;
    w.freighters[which].bound = body;
    return true;
}
// What each thing on the build list will take, when those before it are made.
struct BuildCost { double iron_kg{}, heavy_kg{}, make_s{}; };
inline std::vector<BuildCost> build_costs(const DockWorks& w) {
    std::vector<BuildCost> out;
    int level = w.center_paid(), modules = w.modules_paid(), seeds = w.seeds_paid();
    for (const auto& x : w.list.what) {
        if (x == "center") { ++level; out.push_back({center_level_iron_kg(level), center_level_heavy_kg(level), center_make_s * level}); }
        else if (x == "silo") out.push_back({silo_iron_kg, 0.0, silo_make_s});
        else if (x == "seed") out.push_back({seed_iron_at_kg(++seeds), seed_heavy_kg, seed_make_s});
        else out.push_back({module_iron_at_kg(++modules), module_heavy_kg, module_make_s});
    }
    return out;
}
inline bool build_list_on(const DockWorks& w) { return w.list.working && !w.list.what.empty(); }
// A child that grows in the ring comes before all of it.
inline double build_list_keeps_iron_kg(const DockWorks& w) { return !build_list_on(w) || (w.child.begun() && !w.child.whole()) ? 0.0 : build_costs(w).front().iron_kg; }
// Where the freighters go for it: -1 when nothing is short, or nobody knows a place that has it.
// What is on its way home already counts, so they do not all go for the same last load.
inline int build_list_fetch(const DockWorks& w, const SpaceDock& d) {
    if (!build_list_on(w) || (w.child.begun() && !w.child.whole())) return -1;
    const auto cost = build_costs(w).front();
    double heavy = w.heavy_kg(), iron = d.iron_kg;
    for (const auto& f : w.freighters) if (f.leg != FreightLeg::home) {
        heavy += freight_load_kg * orbit_bodies[static_cast<std::size_t>(f.body)].heavy; iron += freight_load_kg * orbit_bodies[static_cast<std::size_t>(f.body)].iron;
    }
    const bool dense = heavy + 1e-9 < cost.heavy_kg;
    if (!dense && iron + 1e-9 >= std::min(cost.iron_kg, d.iron_room_kg())) return -1;
    int best = -1; double most = 0.0;
    for (std::size_t i = 0; i < orbit_bodies.size(); ++i) if (w.seen[i]) {
        const double rate = (dense ? orbit_bodies[i].heavy : orbit_bodies[i].iron) / freight_trip_s(static_cast<int>(i));
        if (rate > most) { most = rate; best = static_cast<int>(i); }
    }
    return best;
}
// Where the next one that lies at the dock goes: for the list, or else where the player sends it.
inline int freight_next(const DockWorks& w, const SpaceDock& d, const Freighter& f) { const int to = build_list_fetch(w, d); return to >= 0 ? to : f.bound; }
// What the dock holds back from the probe so that those waiting can leave.
inline double freight_keep_gas_kg(const DockWorks& w, const SpaceDock& d) {
    double kg = 0.0;
    for (const auto& f : w.freighters) if (f.leg == FreightLeg::home && freight_next(w, d, f) >= 0) kg += freight_fuel_kg;
    return kg;
}
inline std::int64_t freight_trips(const DockWorks& w) { return w.trips[0] + w.trips[1] + w.trips[2] + w.trips[3]; }
struct FreightGot { double ice{}, iron{}; };
inline FreightGot freight_got(const DockWorks& w) {
    FreightGot g;
    for (std::size_t i = 0; i < w.trips.size(); ++i) {
        const double kg = static_cast<double>(w.trips[i]) * freight_load_kg;
        g.ice += kg * orbit_bodies[i].ice; g.iron += kg * orbit_bodies[i].iron;
    }
    return g;
}
// The time all freighters together have spent on their trips.
inline double freight_busy_s(const DockWorks& w) {
    double s = 0.0;
    for (std::size_t i = 0; i < w.trips.size(); ++i) s += static_cast<double>(w.trips[i]) * freight_trip_s(static_cast<int>(i));
    for (const auto& f : w.freighters) if (f.leg != FreightLeg::home) {
        const double way = survey_way_s(-1, f.body);
        s += (f.leg == FreightLeg::out ? way : f.leg == FreightLeg::dig ? way + freight_dig_s : 2.0 * way + freight_dig_s) - f.left_s;
    }
    return s;
}
// There and back for as long as it is told to. What the dock has no room for is thrown away.
inline void freight_step_v1(DockWorks& w, SpaceDock& d, double dt) {
    for (auto& f : w.freighters) {
        if (f.leg == FreightLeg::home) {
            const int to = freight_next(w, d, f);
            if (to < 0 || d.gas_kg + 1e-9 < freight_fuel_kg) continue;
            d.gas_kg = std::max(0.0, d.gas_kg - freight_fuel_kg);
            f.body = to; f.leg = FreightLeg::out; f.left_s = survey_way_s(-1, f.body);
            continue;
        }
        f.left_s -= dt * w.center.freight_gain();
        if (f.left_s > 1e-9) continue;
        if (f.leg != FreightLeg::back) {
            f.leg = f.leg == FreightLeg::out ? FreightLeg::dig : FreightLeg::back;
            f.left_s = freight_leg_s(f.leg, f.body);
            continue;
        }
        const auto& b = orbit_bodies[static_cast<std::size_t>(f.body)];
        ++w.trips[static_cast<std::size_t>(f.body)];
        d.gas_kg = std::min(d.gas_room_kg(), d.gas_kg + freight_load_kg * b.ice);
        d.iron_kg = std::min(d.iron_room_kg(), d.iron_kg + freight_load_kg * b.iron);
        f = {f.bound, FreightLeg::home, -1, 0.0};
    }
}
// ---- Factory Mk I
struct FactoryNeed { std::string_view what; double iron_kg{}, gas_kg{}; };
// What is missing from the player's list, first things first: what digs, what looks, what hauls, what holds.
inline FactoryNeed factory_missing(const DockWorks& w) {
    const auto& f = w.factory;
    if (!f.built || !f.working) return {};
    if (w.diggers + (w.making == "digger") < f.diggers) return {"digger", digger_iron_kg, 0.0};
    if (static_cast<int>(w.probes.size()) + (w.making == "survey") < f.probes) return {"survey", survey_iron_kg, survey_gas_kg};
    if (static_cast<int>(w.freighters.size()) + (w.making == "freighter") < f.freighters()) return {"freighter", freighter_iron_kg, freighter_gas_kg};
    if (w.silos + (w.making == "silo") < f.silos) return {"silo", silo_iron_kg, 0.0};
    return {};
}
// The next probe is worth more than any machine: while one grows in the ring, the iron is for it.
inline bool factory_gives_way(const DockWorks& w) { return w.child.begun() && !w.child.whole(); }
// The dock keeps this much for the factory and the build list when the probe lies beside it.
inline FactoryNeed factory_keeps(const DockWorks& w) {
    if (factory_gives_way(w)) return {};
    auto need = factory_missing(w);
    need.iron_kg += build_list_keeps_iron_kg(w);
    return need;
}
// What it waits for, "" when it has nothing to wait for.
inline std::string factory_wait(const DockWorks& w, const SpaceDock& d) {
    const auto need = factory_missing(w);
    if (need.what.empty() || !w.making.empty()) return {};
    if (factory_gives_way(w)) return "The iron goes to " + w.child.name + " first";
    return works_blocker(w, need.what, d.iron_kg, d.gas_kg - freight_keep_gas_kg(w, d));
}
inline bool factory_order(DockWorks& w, std::string_view what, int body, int n) {
    if (!w.factory.built) return false;
    DockWorks next = w;
    if (what == "digger") next.factory.diggers = n;
    else if (what == "survey") next.factory.probes = n;
    else if (what == "silo") next.factory.silos = n;
    else if (what == "freighter" && body >= 0 && body < static_cast<int>(orbit_bodies.size())) next.factory.routes[static_cast<std::size_t>(body)] = n;
    else return false;
    if (!factory_valid(next)) return false;
    w.factory = next.factory;
    return true;
}
// Starting it takes over what is already there, so nothing is sent home by surprise.
inline bool factory_work(DockWorks& w, bool on) {
    auto& f = w.factory;
    if (!f.built) return false;
    if (on && f.diggers == 0 && f.probes == 0 && f.silos == 0 && f.freighters() == 0) {
        f.diggers = w.diggers; f.probes = static_cast<int>(w.probes.size()); f.silos = w.silos;
        for (const auto& s : w.freighters) if (s.bound >= 0) ++f.routes[static_cast<std::size_t>(s.bound)];
    }
    f.working = on;
    return true;
}
// While it works, the list decides where freighters go. One that is called off finishes its trip.
inline void factory_step_v1(DockWorks& w, SpaceDock& d) {
    d.silos = w.silos;
    if (!w.factory.built || !w.factory.working) return;
    auto open = w.factory.routes;
    for (auto& s : w.freighters) if (s.bound >= 0 && --open[static_cast<std::size_t>(s.bound)] < 0) { ++open[static_cast<std::size_t>(s.bound)]; s.bound = -1; }
    for (auto& s : w.freighters) if (s.bound < 0)
        for (std::size_t i = 0; i < open.size(); ++i) if (open[i] > 0) { --open[i]; s.bound = static_cast<int>(i); break; }
    const auto need = factory_missing(w);
    if (need.what.empty() || !w.making.empty() || !factory_wait(w, d).empty()) return;
    works_begin(w, d, need.what);
}
// ---- Build List Mk I. What the first on it waits for, "" when the dock can take it up.
inline std::string build_list_wait(const DockWorks& w, const SpaceDock& d, double own_iron_kg) {
    if (w.list.what.empty()) return {};
    if (w.child.begun() && !w.child.whole()) return "The metal goes to " + w.child.name + " first";
    const auto& next = w.list.what.front();
    const auto why = works_blocker(w, next, d.iron_kg + std::max(0.0, own_iron_kg), d.gas_kg);
    const double iron = build_costs(w).front().iron_kg;
    // More than the stores can ever hold: then waiting does not help, so it says what does.
    if (why.ends_with("of iron") && iron > d.iron_room_kg() + std::max(0.0, own_iron_kg))
        return why + ", and the stores hold " + std::to_string(static_cast<int>(d.iron_room_kg())) + " kg. Make more room, or bring the probe beside the rock to add its own";
    return why;
}
// Why one more of it cannot go on the list, "" when it can. What it will still wait for is no reason.
inline std::string build_list_blocker(const DockWorks& w, std::string_view what) {
    if (!build_list_takes(what)) return "It cannot make that";
    if (w.center.level < 1) return "Build the control center first";
    if (w.list.what.size() >= build_list_most) return "The list is full";
    const auto listed = [&](auto is) { return static_cast<int>(std::count_if(w.list.what.begin(), w.list.what.end(), is)); };
    if (station_kind(what) >= 0 && w.modules_paid() + listed([](const auto& x) { return station_kind(x) >= 0; }) >= station_places_most) return "Every place on the boom is taken";
    if (what == "silo" && !w.factory.built) return "Only the factory makes store rooms";
    if (what == "silo" && w.silos + (w.making == "silo") + listed([](const auto& x) { return x == "silo"; }) >= silo_most) return "The ring has no place for another";
    if (what == "seed" && w.seeds_paid() + listed([](const auto& x) { return x == "seed"; }) >= static_cast<int>(sun_stones.size())) return "There is one for every stone";
    return {};
}
inline bool build_list_add(DockWorks& w, std::string_view what) {
    if (!build_list_blocker(w, what).empty()) return false;
    w.list.what.emplace_back(what);
    return true;
}
// One step toward the front, or off the list.
inline bool build_list_sooner(DockWorks& w, int i) {
    if (i < 1 || i >= static_cast<int>(w.list.what.size())) return false;
    std::swap(w.list.what[static_cast<std::size_t>(i)], w.list.what[static_cast<std::size_t>(i - 1)]);
    return true;
}
inline bool build_list_drop(DockWorks& w, int i) {
    if (i < 0 || i >= static_cast<int>(w.list.what.size())) return false;
    w.list.what.erase(w.list.what.begin() + i);
    return true;
}
inline bool build_list_work(DockWorks& w, bool on) {
    if (w.center.level < 1) return false;
    w.list.working = on;
    return true;
}
// The factory's machines come first: they are small, and they help with the rest.
inline void build_list_step_v1(DockWorks& w, SpaceDock& d, double own_iron_kg) {
    if (!build_list_on(w) || !w.making.empty() || !build_list_wait(w, d, own_iron_kg).empty()) return;
    const std::string what = w.list.what.front();
    w.list.what.erase(w.list.what.begin());
    works_begin(w, d, what);
}
// ---- Shipyard Mk I. An order begins by itself when its metal is there. A child in the ring goes first.
inline bool yard_gives_way(const DockWorks& w) { return w.child.begun() && !w.child.whole(); }
// What the dock holds back for it when the probe lies beside it. The probe's own iron counts as well.
inline double yard_keeps_iron_kg(const DockWorks& w, double own_iron_kg) {
    const auto& y = w.yard;
    if ((y.swarm_busy() || y.berth_busy()) && !yard_gives_way(w)) return std::max(0.0, std::min(berth_reserve_kg, y.growing_kg()) - std::max(0.0, own_iron_kg));
    return y.next == yard_none || y.making != yard_none || yard_gives_way(w) ? 0.0 : std::max(0.0, yard_iron_kg(y.next) - std::max(0.0, own_iron_kg));
}
inline std::string yard_waits_for(const DockWorks& w, const SpaceDock& d, double own_iron_kg) {
    if (w.yard.next != yard_none && w.yard.making == yard_none && yard_gives_way(w)) return "The metal goes to " + w.child.name + " first";
    return yard_wait(w.yard, d.iron_kg + std::max(0.0, own_iron_kg), w.heavy_kg());
}
// What a thing that grows waits for, "" when it does grow.
inline std::string growing_waits_for(const DockWorks& w, const SpaceDock& d, double own_iron_kg) {
    const auto& y = w.yard;
    if (y.making != yard_none || y.next != yard_none) return "The builder bot is busy with " + std::string(yard_words(y.making != yard_none ? y.making : y.next));
    if (yard_gives_way(w)) return "The metal goes to " + w.child.name + " first";
    if (w.heavy_kg() < 0.01) return "It waits for heavy metal";
    if (d.iron_kg + std::max(0.0, own_iron_kg) < 0.01) return "It waits for iron";
    return {};
}
// What the ship in the berth waits for, "" when it grows or is ready.
inline std::string berth_waits_for(const DockWorks& w, const SpaceDock& d, double own_iron_kg) {
    const auto& y = w.yard;
    if (!y.berth || y.berth->ready()) return {};
    if (y.swarm_busy()) return "The swarm goes first";
    return growing_waits_for(w, d, own_iron_kg);
}
inline std::string swarm_waits_for(const DockWorks& w, const SpaceDock& d, double own_iron_kg) {
    return !w.yard.swarm || w.yard.swarm->ready() ? std::string{} : growing_waits_for(w, d, own_iron_kg);
}
// As much of it as the time and the metal allow.
template <class Growing> inline void grow_step_v1(Growing& b, DockWorks& w, SpaceDock& d, double own_iron_kg, double dt) {
    const double iron = d.iron_kg + std::max(0.0, own_iron_kg), heavy = w.heavy_kg();
    const double left = b.work_s - b.done_s;
    double t = std::min(dt, left);
    if (b.iron_kg > 0.0) t = std::min(t, std::max(0.0, iron - 1e-6) * b.work_s / b.iron_kg);
    if (b.heavy_kg > 0.0) t = std::min(t, std::max(0.0, heavy - 1e-6) * b.work_s / b.heavy_kg);
    if (t <= 0.0) return;
    const double kg = b.iron_kg * t / b.work_s, from_dock = std::min(d.iron_kg, kg);
    d.iron_kg -= from_dock; w.paid_iron_kg += kg - from_dock;
    b.done_s = t >= left ? b.work_s : b.done_s + t;
}
inline void berth_step_v1(DockWorks& w, SpaceDock& d, double own_iron_kg, double dt) {
    auto& y = w.yard;
    if (yard_gives_way(w)) return;
    // What is finished teaches the yard how to make the next one better.
    if (y.swarm_busy()) { grow_step_v1(*y.swarm, w, d, own_iron_kg, dt); if (y.swarm->ready()) y.practise(y.swarm->drawing, nullptr, y.swarm->count); }
    else if (y.berth_busy()) { grow_step_v1(*y.berth, w, d, own_iron_kg, dt); if (y.berth->ready()) y.practise(y.berth->drawing, y.berth->was ? &y.berth->was->drawing : nullptr, 1.0); }
}
// At the dock their tanks are filled with what the dock can spare.
inline void swarm_fill_v1(DockWorks& w, SpaceDock& d, double spare_kg) {
    auto& y = w.yard;
    if (!y.swarm || !y.swarm->ready() || y.swarm->stage != "dock" || y.swarm->gas_kg >= y.swarm->each.gas_kg) return;
    const double want = y.swarm->count * (y.swarm->each.gas_kg - y.swarm->gas_kg), kg = std::min(want, std::max(0.0, spare_kg));
    d.gas_kg -= kg; y.tanked_kg += kg;
    y.swarm->gas_kg = kg >= want ? y.swarm->each.gas_kg : y.swarm->gas_kg + kg / y.swarm->count;
}
inline void yard_step_v1(DockWorks& w, SpaceDock& d, double own_iron_kg, double dt) {
    auto& y = w.yard;
    yard_build_v1(y, dt);
    d.holds = y.holds();
    berth_step_v1(w, d, own_iron_kg, dt);
    if (y.next == yard_none || y.making != yard_none || !yard_waits_for(w, d, own_iron_kg).empty()) return;
    const double iron = yard_iron_kg(y.next), from_dock = std::min(d.iron_kg, iron);
    d.iron_kg -= from_dock; w.paid_iron_kg += iron - from_dock;
    y.making = y.next; y.next = yard_none; y.make_s = 0.0;
}

// ---- Control Center Mk I. What it takes up by itself it pays from the dock's stores, of which the
// factory and waiting freighters come first. A probe beside the dock has all its iron, so that is
// used too, but never what the next level of the center takes. A child in the ring goes first.
inline void center_work_v1(DockWorks& w, SpaceDock& d, double own_iron_kg, double dt) {
    center_step_v1(w.center, dt * w.study_pace());
    d.stores = w.center.stores();
    if (!w.center.keeps || w.center.study >= 0 || (w.child.begun() && !w.child.whole())) return;
    const auto need = factory_keeps(w);
    const int next = center_next(w.center);
    // What the player ordered for the yard comes first as well.
    const double ship = w.yard.next != yard_none && w.yard.making == yard_none ? yard_iron_kg(w.yard.next) : w.yard.berth_busy() || w.yard.swarm_busy() ? berth_reserve_kg : 0.0;
    const double spare = std::max(0.0, d.iron_kg - need.iron_kg - std::max(0.0, ship - std::max(0.0, own_iron_kg)));
    const double own = std::max(0.0, own_iron_kg - std::max(ship, center_level_iron_kg(w.center.level + 1)) - build_list_keeps_iron_kg(w));
    if (next < 0 || !program_blocker(w.center, next, spare + own, d.gas_kg - need.gas_kg - freight_keep_gas_kg(w, d)).empty()) return;
    const double iron = program_step_iron_kg(w.center, next), gas = program_step_gas_kg(w.center, next);
    const double from_dock = std::min(spare, iron);
    d.iron_kg -= from_dock; d.gas_kg -= gas;
    w.paid_iron_kg += iron - from_dock;
    w.center.study = next; w.center.study_s = 0.0;
}

// ---- Sun Collectors Mk I. A receiver spins them by itself, one after the other, as the control center
// does its programs: from what the factory and the next level leave. Every receiver has its own spindle.
inline std::string collectors_wait(const DockWorks& w, double spare_kg) {
    const auto& t = w.station;
    if (t.count(4) == 0) return "Build a sun station first";
    if (t.spin_s >= 0.0) return {};
    if (t.collectors >= t.collectors_most()) return "These sun stations can take no more light";
    if (w.child.begun() && !w.child.whole()) return "The metal goes to " + w.child.name + " first";
    if (spare_kg + 1e-9 < collector_iron_kg) return "The next mirror takes " + std::to_string(static_cast<int>(collector_iron_kg)) + " kg of iron";
    return {};
}
inline double collectors_spare_kg(const DockWorks& w, const SpaceDock& d) { return std::max(0.0, d.iron_kg - factory_keeps(w).iron_kg); }
inline double collectors_own_kg(const DockWorks& w, double own_iron_kg) { return std::max(0.0, own_iron_kg - std::max(center_level_iron_kg(w.center.level + 1), build_list_keeps_iron_kg(w))); }
inline void collectors_step_v1(DockWorks& w, SpaceDock& d, double own_iron_kg, double dt) {
    auto& t = w.station;
    if (t.spin_s >= 0.0) {
        t.spin_s += dt * t.count(4);
        if (t.spin_s + 1e-9 >= collector_make_s) { t.spin_s = -1.0; ++t.collectors; }
    }
    if (!t.spinning || t.spin_s >= 0.0) return;
    const double spare = collectors_spare_kg(w, d);
    if (!collectors_wait(w, spare + collectors_own_kg(w, own_iron_kg)).empty()) return;
    const double from_dock = std::min(spare, collector_iron_kg);
    d.iron_kg -= from_dock; w.paid_iron_kg += collector_iron_kg - from_dock;
    t.spin_s = 0.0;
}
}  // namespace everward::simulation
