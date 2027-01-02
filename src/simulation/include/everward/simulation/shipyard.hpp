#pragma once
// Shipyard Mk I (docs/SHIPYARD_MK1.md). Versioned gameplay balance (v1).
//
// Behind the dock a builder bot puts together a ship far larger than the probe, one module at a
// time. The player says what comes next. Every module works for the dock from the day it is on.
#include "everward/simulation/own_ship.hpp"
#include "everward/simulation/ship_drawing.hpp"
#include "everward/simulation/swarm.hpp"
#include <algorithm>
#include <array>
#include <cmath>
#include <cstddef>
#include <optional>
#include <string>
#include <string_view>

namespace everward::simulation {
inline constexpr double yard_bot_iron_kg = 260.0, yard_bot_heavy_kg = 36.0, yard_bot_s = 1800.0;
enum YardPart : int { yard_bot = -2, yard_none = -1, yard_spine = 0, yard_hold, yard_port, yard_starboard, yard_cooler, yard_refinery, yard_bridge, yard_engine };
// What a save calls this ship and its parts. The family name is a working name (docs/SHIPYARD_MK1.md).
inline constexpr std::string_view yard_family = "extractor";
inline constexpr int yard_design = 1;
struct YardModule { std::string_view id; double iron_kg, heavy_kg, make_s; int needs; };
inline constexpr std::size_t yard_modules = 8;
inline constexpr std::array<YardModule, yard_modules> yard_plan{{
    {"spine", 500.0, 36.0, 5400.0, yard_none},
    {"hold", 450.0, 0.0, 3600.0, yard_spine},
    {"port", 400.0, 72.0, 7200.0, yard_spine},
    {"starboard", 400.0, 72.0, 7200.0, yard_spine},
    {"cooler", 300.0, 48.0, 3600.0, yard_spine},
    {"refinery", 450.0, 84.0, 7200.0, yard_cooler},         // what runs hot needs the radiators first
    {"bridge", 300.0, 60.0, 5400.0, yard_spine},
    {"engine", 600.0, 180.0, 10800.0, yard_cooler}}};
inline constexpr double yard_drill_kgps = 0.5;              // rock, for each of the two long arms
inline constexpr double yard_refined = 0.12;                // of all rock: iron that was thrown away before
inline constexpr double yard_hold_gas_kg = 400.0, yard_hold_iron_kg = 600.0;

// A ship of the player's own in the berth beside the yard (docs/SHIP_DESIGN_MK1.md). It keeps the
// drawing it was begun from, whatever becomes of that drawing later. It grows from the nose aft, and
// takes its metal as it grows, so no ship is too large for the dock's stores.
struct Berth {
    ShipDrawing drawing;
    double iron_kg{}, heavy_kg{}, work_s{};     // all of it; from the drawing
    double done_s{};
    std::optional<OwnShip> was{};               // the ship that is being rebuilt; the metal and work are then only what it needs besides its own
    [[nodiscard]] bool ready() const { return done_s >= work_s; }
    [[nodiscard]] double share() const { return ready() ? 1.0 : done_s / work_s; }
};
inline constexpr double berth_reserve_kg = 100.0;           // iron the dock holds back for a ship that grows
// Which parts of a ship are new when it was this one before: along the body, then what hangs outside.
inline std::vector<bool> drawing_new_parts(const ShipDrawing& d, const ShipDrawing* was) {
    std::vector<std::string> left;
    if (was && was->size == d.size) { left = was->body; for (const auto& f : was->outside) left.push_back(f.part); }
    std::vector<bool> fresh;
    const auto look = [&](const std::string& id) { const auto at = std::find(left.begin(), left.end(), id); fresh.push_back(at == left.end()); if (at != left.end()) left.erase(at); };
    for (const auto& id : d.body) look(id);
    for (const auto& f : d.outside) look(f.part);
    return fresh;
}
inline const std::string& drawing_nth(const ShipDrawing& d, std::size_t i) { return i < d.body.size() ? d.body[i] : d.outside[i - d.body.size()].part; }
inline constexpr double refit_least_s = 900.0;              // to take it in, and off and on again
// Its own old parts are melted down for the new ones. What is left over goes to the dock when it leaves the berth.
inline Berth berth_for(const ShipDrawing& d, double done_s = 0.0, std::optional<OwnShip> was = {}) {
    const auto n = drawing_numbers(d);
    if (!was) return {d, n.iron_kg, n.heavy_kg, n.work_s, done_s, {}};
    const auto fresh = drawing_new_parts(d, &was->drawing);
    double kept = 0.0, parts = 0.0; const double room = d.size * d.size * d.size;
    for (std::size_t i = 0; i < fresh.size(); ++i) { const auto* p = drawing_part(drawing_nth(d, i)); const double kg = (p->iron_kg + p->heavy_kg) * room; parts += kg; if (!fresh[i]) kept += kg; }
    if (d.form == was->drawing.form && d.size == was->drawing.size) { double old = was->numbers.dry_kg; for (const auto& id : was->drawing.body) old -= (drawing_part(id)->iron_kg + drawing_part(id)->heavy_kg) * room; for (const auto& f : was->drawing.outside) old -= (drawing_part(f.part)->iron_kg + drawing_part(f.part)->heavy_kg) * room; kept += std::max(0.0, std::min(old, n.dry_kg - parts)); }   // the beams
    return {d, std::max(0.0, n.iron_kg - was->numbers.iron_kg), std::max(0.0, n.heavy_kg - was->numbers.heavy_kg), std::max(std::min(refit_least_s, 0.25 * n.work_s), drawing_work_s_per_kg * (n.dry_kg - kept)), done_s, std::move(was)};
}
inline bool berth_valid(const Berth& b) {
    return drawing_refused(b.drawing).empty() && drawing_faults(b.drawing).empty() && std::isfinite(b.done_s) && b.done_s >= 0.0 && b.work_s > 0.0 && b.done_s <= b.work_s
        && (!b.was || (own_ship_valid(*b.was) && !b.was->towed() && b.was->still() && b.was->drawing.name == b.drawing.name && !(b.was->drawing == b.drawing)));
}

struct Shipyard {
    bool bot{};
    std::optional<Berth> berth;
    std::vector<OwnShip> ships;          // out of the berth, in the order they left it (own_flight.hpp)
    double tanked_kg{};                  // gas the dock has put into them, ever
    std::optional<Swarm> swarm;          // very small craft, made together (swarm.hpp)
    double lent_kg{};                    // gas the ship gave them on its way, ever
    std::array<double, drawing_part_count> practice{};      // of each kind of part, how many the yard has built: one of half the size counts for a quarter
    std::array<bool, yard_modules> on{};
    int next{yard_none};             // the player's order; it waits for its metal
    int making{yard_none};           // paid for, and being built
    double make_s{};
    std::string name;                // what the player calls the ship
    std::vector<ShipDrawing> drawings;   // the player's own ships, on paper (docs/SHIP_DESIGN_MK1.md)
    [[nodiscard]] bool has(int part) const { return part == yard_bot ? bot : part >= 0 && part < static_cast<int>(yard_modules) && on[static_cast<std::size_t>(part)]; }
    [[nodiscard]] bool paid(int part) const { return has(part) || making == part; }
    [[nodiscard]] bool plain() const { return !bot && next == yard_none && making == yard_none; }
    [[nodiscard]] int count() const { return static_cast<int>(std::count(on.begin(), on.end(), true)); }
    [[nodiscard]] bool whole() const { return count() == static_cast<int>(yard_modules); }
    [[nodiscard]] int holds() const { return has(yard_hold) ? 1 : 0; }
    [[nodiscard]] double drill_kgps() const { return yard_drill_kgps * (has(yard_port) + has(yard_starboard)); }
    [[nodiscard]] double refined() const { return has(yard_refinery) ? yard_refined : 0.0; }
    template <class F> [[nodiscard]] double sum(double of_bot, bool begun, F&& f) const {
        double x = bot || (begun && making == yard_bot) ? of_bot : 0.0;
        for (std::size_t i = 0; i < yard_modules; ++i) if (on[i] || (begun && making == static_cast<int>(i))) x += f(yard_plan[i]);
        return x;
    }
    template <class F> [[nodiscard]] double of_ships(F&& f) const { double x = berth && berth->was ? f(berth->was->numbers) : 0.0; for (const auto& s : ships) x += f(s.numbers); return x; }
    // The newest make of this kind that the yard has worked out.
    [[nodiscard]] int newest(int kind) const { int m = 1; for (const double p : drawing_practice) m += kind >= 0 && practice[static_cast<std::size_t>(kind)] >= p - 1e-9; return m; }
    [[nodiscard]] bool knows(const ShipDrawing& d) const {
        for (std::size_t i = 0; i < d.body.size() + d.outside.size(); ++i) if (const auto& id = drawing_nth(d, i); drawing_make(id) > newest(drawing_kind(id))) return false;
        return true;
    }
    void practise(const ShipDrawing& d, const ShipDrawing* was, double count) {
        const auto fresh = drawing_new_parts(d, was);
        for (std::size_t i = 0; i < fresh.size(); ++i) if (fresh[i]) practice[static_cast<std::size_t>(drawing_kind(drawing_nth(d, i)))] += count * std::min(1.0, d.size * d.size);
    }
    [[nodiscard]] double cost_iron_kg() const { return of_ships([](const auto& n) { return n.iron_kg; }) + (swarm ? swarm->iron_kg * swarm->share() : 0.0) + sum(yard_bot_iron_kg, true, [](const auto& m) { return m.iron_kg; }) + (berth ? berth->iron_kg * berth->share() : 0.0); }
    [[nodiscard]] double cost_heavy_kg() const { return of_ships([](const auto& n) { return n.heavy_kg; }) + (swarm ? swarm->heavy_kg * swarm->share() : 0.0) + sum(yard_bot_heavy_kg, true, [](const auto& m) { return m.heavy_kg; }) + (berth ? berth->heavy_kg * berth->share() : 0.0); }
    // The least time all of it can have taken: what a save is held to.
    [[nodiscard]] double least_s() const { return of_ships([](const auto& n) { return n.work_s; }) + (swarm ? swarm->done_s : 0.0) + make_s + sum(yard_bot_s, false, [](const auto& m) { return m.make_s; }) + (berth ? berth->done_s : 0.0); }
    // The bot has one pair of hands: what the player ordered for the heavy ship goes first.
    // A swarm is small work, so it goes before the ship in the berth.
    [[nodiscard]] bool swarm_busy() const { return bot && swarm && !swarm->ready() && making == yard_none && next == yard_none; }
    [[nodiscard]] bool berth_busy() const { return bot && berth && !berth->ready() && making == yard_none && next == yard_none && !swarm_busy(); }
    [[nodiscard]] double growing_kg() const { return swarm_busy() ? swarm->iron_kg * (1.0 - swarm->share()) : berth_busy() ? berth->iron_kg * (1.0 - berth->share()) : 0.0; }   // iron that still has to go in
};
inline double yard_iron_kg(int part) { return part == yard_bot ? yard_bot_iron_kg : part >= 0 ? yard_plan[static_cast<std::size_t>(part)].iron_kg : 0.0; }
inline double yard_heavy_kg(int part) { return part == yard_bot ? yard_bot_heavy_kg : part >= 0 ? yard_plan[static_cast<std::size_t>(part)].heavy_kg : 0.0; }
inline double yard_make_s(int part) { return part == yard_bot ? yard_bot_s : part >= 0 ? yard_plan[static_cast<std::size_t>(part)].make_s : 0.0; }
inline std::string_view yard_id(int part) { return part == yard_bot ? "bot" : part >= 0 && part < static_cast<int>(yard_modules) ? yard_plan[static_cast<std::size_t>(part)].id : ""; }
inline int yard_part(std::string_view id) {
    if (id == "bot") return yard_bot;
    for (std::size_t i = 0; i < yard_modules; ++i) if (yard_plan[i].id == id) return static_cast<int>(i);
    return yard_none;
}
inline std::string_view yard_words(int part) {
    constexpr std::array<std::string_view, yard_modules> words{{"the spine", "the cargo containers", "the port drill arm", "the starboard drill arm", "the radiators", "the refinery", "the bridge", "the engine"}};
    return part == yard_bot ? "the builder bot" : part >= 0 && part < static_cast<int>(yard_modules) ? words[static_cast<std::size_t>(part)] : "nothing";
}
// Why this cannot be ordered, "" when it can. Metal is no reason: an order waits for it.
inline std::string yard_blocker(const Shipyard& y, bool hall, int part) {
    if (part != yard_bot && (part < 0 || part >= static_cast<int>(yard_modules))) return "There is no such module";
    if (!hall) return "The yard needs the tools of the factory hall";
    if (y.has(part)) return "That is built";
    if (y.making == part) return "It is being built now";
    if (part == yard_bot) return {};
    if (!y.paid(yard_bot)) return "Build the builder bot first";
    const int needs = yard_plan[static_cast<std::size_t>(part)].needs;
    if (needs != yard_none && !y.paid(needs)) return "It needs " + std::string(yard_words(needs)) + " first";
    return {};
}
inline bool yard_valid(const Shipyard& y, bool hall) {
    const int most = static_cast<int>(yard_modules);
    if (y.next < yard_bot || y.next >= most || y.making < yard_bot || y.making >= most || !std::isfinite(y.make_s) || y.make_s < 0.0) return false;
    if (y.making == yard_none ? y.make_s != 0.0 : y.has(y.making) || y.make_s >= yard_make_s(y.making)) return false;
    if (!hall && !y.plain()) return false;
    if (!y.bot && (y.count() > 0 || y.making >= 0 || !y.drawings.empty() || y.berth || y.swarm || !y.ships.empty())) return false;
    if (y.berth && !berth_valid(*y.berth)) return false;
    if (!drawings_valid(y.drawings)) return false;
    for (const double p : y.practice) if (!std::isfinite(p) || p < 0.0 || p > 1e5) return false;
    for (const auto& s : y.ships) if (!y.knows(s.drawing)) return false;
    if ((y.berth && (!y.knows(y.berth->drawing) || (y.berth->was && !y.knows(y.berth->was->drawing)))) || (y.swarm && !y.knows(y.swarm->drawing))) return false;
    if (y.ships.size() > own_ships_most || !std::isfinite(y.tanked_kg) || y.tanked_kg < 0.0) return false;
    double aboard = 0.0;
    for (const auto& s : y.ships) { if (!own_ship_valid(s)) return false; aboard += s.at.gas_kg; }
    if (y.berth && y.berth->was) aboard += y.berth->was->at.gas_kg;
    if (y.swarm) { if (!swarm_valid(*y.swarm)) return false; aboard += y.swarm->count * y.swarm->gas_kg; }
    if (!std::isfinite(y.lent_kg) || y.lent_kg < 0.0 || aboard > y.tanked_kg + y.lent_kg + 1e-6) return false;             // their gas came from somewhere
    // On only after what it needs was on.
    for (int i = 0; i < most; ++i) if (y.paid(i) && yard_plan[static_cast<std::size_t>(i)].needs != yard_none && !y.has(yard_plan[static_cast<std::size_t>(i)].needs)) return false;
    return y.next == yard_none || yard_blocker(y, hall, y.next).empty();
}
// Takes an order, or calls it off. What is paid for is finished, whatever happens to the order.
inline bool yard_order(Shipyard& y, bool hall, int part) {
    if (part != yard_none && !yard_blocker(y, hall, part).empty()) return false;
    y.next = part;
    return true;
}
// What the order waits for, "" when it waits for nothing.
inline std::string yard_wait(const Shipyard& y, double iron_kg, double heavy_kg) {
    if (y.next == yard_none) return {};
    if (y.making != yard_none) return std::string(yard_words(y.making)) + " comes first";
    const auto kg = [](double x) { return std::to_string(static_cast<int>(x + 1e-6)) + " kg"; };
    if (heavy_kg + 1e-9 < yard_heavy_kg(y.next)) return kg(std::max(0.0, heavy_kg)) + " of " + kg(yard_heavy_kg(y.next)) + " of heavy metal are here";
    if (iron_kg + 1e-9 < yard_iron_kg(y.next)) return kg(std::max(0.0, iron_kg)) + " of " + kg(yard_iron_kg(y.next)) + " of iron are here";
    return {};
}
// Returns true when something was finished.
inline bool yard_build_v1(Shipyard& y, double dt) {
    if (y.making == yard_none) return false;
    y.make_s += dt;
    if (y.make_s + 1e-9 < yard_make_s(y.making)) return false;
    if (y.making == yard_bot) y.bot = true; else y.on[static_cast<std::size_t>(y.making)] = true;
    y.making = yard_none; y.make_s = 0.0;
    return true;
}
}  // namespace everward::simulation
