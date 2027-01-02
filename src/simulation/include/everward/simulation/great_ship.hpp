#pragma once
// Great Ships Mk I (docs/GREAT_SHIPS_MK1.md). Versioned gameplay balance (v1).
//
// A ship of 1.2 km is built where its metal and its light are: at a stone near the sun. The dock makes
// only its heart, a mind and a reactor with arms. The player chooses the form, and what each of the
// twelve sections round the heart is to be; the builders make them one after the other.
//
// All forms have the same twelve places: the middles of the edges of a cube, which are also those of an
// octahedron and the middles of the quarters of three crossed rings.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstddef>
#include <string>
#include <string_view>
#include <vector>

namespace everward::simulation {
inline constexpr int great_sections = 12;
inline constexpr double great_half_m = 420.0;              // from the heart to a section's middle, along two axes
// What a section can be: the power it gives (or takes), the heat it makes (or sheds), and which of the
// light's jobs at home it helps: 0 dig, 1 build, 2 study, 3 a little of each, -1 none.
struct GreatKind { std::string_view id; double power, heat; int job; };
inline constexpr std::array<GreatKind, 7> great_kinds{{
    {"foundry", -3.0, 2.0, 1}, {"reactor", 6.0, 3.0, -1}, {"cooler", 0.0, -6.0, -1}, {"engine", -2.0, 2.0, -1},
    {"garden", -1.0, 1.0, 2}, {"hangar", -1.0, 1.0, 3}, {"guard", -2.0, 2.0, 0}}};
inline constexpr int great_foundry = 0, great_reactor = 1, great_cooler = 2, great_engine = 3, great_hangar = 5;
struct GreatForm { std::string_view id; int favours; };    // of great_kinds: counts twice in this form
inline constexpr std::array<GreatForm, 3> great_forms{{{"lattice", 0}, {"rings", 4}, {"facets", 6}}};
inline constexpr double heart_power = 4.0, heart_sheds = 3.0;
inline constexpr double section_kg = 4.0e9, section_j_kg = 2.0e7, section_handling_s = 2400.0, foundry_quicker = 0.25;
inline constexpr double great_gain = 0.03, great_gain_each = 0.01;
inline constexpr double heart_iron_kg = 1200.0, heart_more_iron_kg = 300.0, heart_heavy_kg = 72.0, heart_make_s = 3600.0;
inline constexpr double heart_way_s = 1800.0, great_home_s = 3600.0, great_light_w = 1.9e13;
inline constexpr double great_star_w = 3.828e26;

inline std::array<double, 3> great_place(int at) {         // in units of great_half_m
    const double a = at & 1 ? 1.0 : -1.0, b = at & 2 ? 1.0 : -1.0;
    return at < 4 ? std::array<double, 3>{0.0, a, b} : at < 8 ? std::array<double, 3>{a, 0.0, b} : std::array<double, 3>{a, b, 0.0};
}
struct GreatOrder { int at{}, kind{}; };
struct GreatShip {
    int form{};
    double way_s{heart_way_s};                             // until the heart is at the stone
    std::array<int, great_sections> built{};               // of great_kinds; -1 is empty
    std::vector<GreatOrder> orders;                        // the first is being made
    double work{};                                         // on it, 0 to 1
    std::string name;
    double home_s{-1.0};                                   // since it set out for the dock; below zero before that
    bool visited{};                                        // by a ship of the player's own
    bool landed{};                                         // and one was set down in a hall of it
    bool sailed{};                                         // it has carried the player to another world
    GreatShip() { built.fill(-1); }
    explicit GreatShip(int f) : form(f) { built.fill(-1); }
    [[nodiscard]] int done() const { return great_sections - static_cast<int>(std::count(built.begin(), built.end(), -1)); }
    [[nodiscard]] int count(int kind) const { return static_cast<int>(std::count(built.begin(), built.end(), kind)); }
    [[nodiscard]] int worth(int kind) const { return count(kind) * (great_forms[static_cast<std::size_t>(form)].favours == kind ? 2 : 1); }
    [[nodiscard]] bool home() const { return home_s >= great_home_s; }
    [[nodiscard]] double power_made() const { return heart_power + great_kinds[great_reactor].power * count(great_reactor); }
    [[nodiscard]] double power_used() const { double p = 0.0; for (const int k : built) if (k >= 0) p -= std::min(0.0, great_kinds[static_cast<std::size_t>(k)].power); return p; }
    [[nodiscard]] double heat_made() const { double h = 0.0; for (const int k : built) if (k >= 0) h += std::max(0.0, great_kinds[static_cast<std::size_t>(k)].heat); return h; }
    [[nodiscard]] double heat_shed() const { return heart_sheds - great_kinds[great_cooler].heat * count(great_cooler); }
    // How far beside the middle its engines push, all together; they push along z.
    [[nodiscard]] std::array<double, 2> push_off() const {
        std::array<double, 2> off{}; const int n = count(great_engine);
        for (int i = 0; i < great_sections && n > 0; ++i) if (built[static_cast<std::size_t>(i)] == great_engine) { const auto p = great_place(i); off[0] += p[0] / n; off[1] += p[1] / n; }
        return off;
    }
    [[nodiscard]] double gain(int job) const {
        double g = 0.0;
        for (std::size_t k = 0; k < great_kinds.size(); ++k) g += worth(static_cast<int>(k)) * (great_kinds[k].job == job ? great_gain : great_kinds[k].job == 3 ? great_gain_each : 0.0);
        return g;
    }
};
// What keeps it from setting out, in words; empty when nothing does.
inline std::vector<std::string_view> great_faults(const GreatShip& s) {
    std::vector<std::string_view> out;
    if (s.done() < great_sections) out.push_back("open");
    if (s.power_used() > s.power_made()) out.push_back("power");
    if (s.heat_made() > s.heat_shed()) out.push_back("heat");
    if (s.count(great_engine) < 2) out.push_back("engines");
    else if (const auto off = s.push_off(); std::hypot(off[0], off[1]) > 1e-6) out.push_back("askew");
    return out;
}
inline int great_kind(std::string_view id) { for (std::size_t i = 0; i < great_kinds.size(); ++i) if (great_kinds[i].id == id) return static_cast<int>(i); return -1; }
inline int great_form(std::string_view id) { for (std::size_t i = 0; i < great_forms.size(); ++i) if (great_forms[i].id == id) return static_cast<int>(i); return -1; }
// As it will be when every order is carried out.
inline GreatShip great_planned(GreatShip s) {
    for (const auto& o : s.orders) s.built[static_cast<std::size_t>(o.at)] = o.kind;
    s.orders.clear(); s.work = 0.0;
    return s;
}
// The light melts the metal, and hands put it together: whichever takes longer.
inline double section_light_s(double light_share) { return light_share > 0.0 ? section_kg * section_j_kg / (light_share * great_star_w) : 1e30; }
inline double section_hands_s(const GreatShip& s) { return section_handling_s / (1.0 + foundry_quicker * s.worth(great_foundry)); }
inline double section_s(const GreatShip& s, double light_share) { return std::max(section_light_s(light_share), section_hands_s(s)); }

struct GreatYard {
    bool heart{};                                          // one lies at the dock, ready to go
    std::vector<GreatShip> ships;                          // one of each form, one after the other
    int away{-1};                                          // the one that took the player to another world
    [[nodiscard]] int out() const { return static_cast<int>(ships.size()) + heart; }
    [[nodiscard]] bool has(int form) const { return std::any_of(ships.begin(), ships.end(), [&](const auto& s) { return s.form == form; }); }
    [[nodiscard]] double gain(int job) const { double g = 0.0; for (std::size_t i = 0; i < ships.size(); ++i) if (static_cast<int>(i) != away) g += ships[i].gain(job); return g; }
    // No choice of sections, now or before they were built anew, can have given more on any job.
    [[nodiscard]] double gain_most() const { double g = 0.0; for (const auto& s : ships) g += 2.0 * great_gain * s.done(); return g; }
    [[nodiscard]] bool at_work() const { return !ships.empty() && ships.back().home_s < 0.0; }
};
// How long it is on a way, against the probe with its tank: two engines are slower, four are quicker.
inline double great_slower(const GreatShip& s) { return std::clamp(3.0 / std::max(1, s.count(great_engine)), 0.5, 1.5); }
inline double heart_iron_at_kg(int n) { return heart_iron_kg + heart_more_iron_kg * (n - 1); }
inline double heart_iron_total_kg(int n) { return heart_iron_kg * n + heart_more_iron_kg * n * (n - 1) / 2.0; }
inline std::string heart_send_blocker(const GreatYard& y, int form) {
    if (form < 0 || form >= static_cast<int>(great_forms.size())) return "There is no such form";
    if (y.has(form)) return "You have a ship of this form";
    if (!y.heart) return "Make a heart at the dock first";
    return {};
}
inline bool heart_send(GreatYard& y, int form) {
    if (!heart_send_blocker(y, form).empty()) return false;
    y.heart = false; y.ships.emplace_back(form);
    return true;
}
// One order for each place. Asking anew changes what was asked; what is there already serves until
// the new section is ready. A section that is half made keeps its work: it is beams until then.
inline bool great_ask(GreatYard& y, int at, int kind) {
    if (!y.at_work() || at < 0 || at >= great_sections || kind < 0 || kind >= static_cast<int>(great_kinds.size())) return false;
    auto& s = y.ships.back();
    const auto it = std::find_if(s.orders.begin(), s.orders.end(), [&](const auto& o) { return o.at == at; });
    if (s.built[static_cast<std::size_t>(at)] == kind) {      // as it is: only an order not begun can go
        if (it == s.orders.end() || (it == s.orders.begin() && s.work > 0.0)) return false;
        s.orders.erase(it); return true;
    }
    if (it != s.orders.end()) { if (it->kind == kind) return false; it->kind = kind; return true; }
    s.orders.push_back({at, kind});
    return true;
}
// Takes an order back, as long as no work has gone into it.
inline bool great_drop(GreatYard& y, int at) {
    if (!y.at_work()) return false;
    auto& s = y.ships.back();
    for (std::size_t i = 0; i < s.orders.size(); ++i)
        if (s.orders[i].at == at && (i > 0 || s.work <= 0.0)) { s.orders.erase(s.orders.begin() + static_cast<std::ptrdiff_t>(i)); return true; }
    return false;
}
inline bool great_ready(const GreatShip& s) { return s.home_s < 0.0 && s.orders.empty() && great_faults(s).empty(); }
inline bool great_set_out(GreatYard& y, std::string_view name) {
    if (y.ships.empty() || name.empty() || !great_ready(y.ships.back())) return false;
    y.ships.back().name = name; y.ships.back().home_s = 0.0;
    return true;
}
inline void great_step_v1(GreatYard& y, double light_share, double dt) {
    for (auto& s : y.ships) {
        if (s.home_s >= 0.0) { s.home_s = std::min(great_home_s, s.home_s + dt); continue; }
        double left = dt;
        if (s.way_s > 0.0) { const double t = std::min(s.way_s, left); s.way_s -= t; left -= t; }
        while (left > 0.0 && s.way_s <= 0.0 && !s.orders.empty()) {
            const double all = section_s(s, light_share), need = (1.0 - s.work) * all;
            if (left + 1e-6 < need) { s.work += left / all; break; }
            left = std::max(0.0, left - need);
            s.built[static_cast<std::size_t>(s.orders.front().at)] = s.orders.front().kind;
            s.orders.erase(s.orders.begin()); s.work = 0.0;
        }
    }
}
// Names are checked by whoever knows what a name may be.
inline bool great_valid(const GreatYard& y) {
    if (y.out() > static_cast<int>(great_forms.size()) || (y.heart && y.at_work())) return false;
    if (y.away < -1 || y.away >= static_cast<int>(y.ships.size()) || (y.away >= 0 && !y.ships[static_cast<std::size_t>(y.away)].landed)) return false;
    const int kinds = static_cast<int>(great_kinds.size());
    for (std::size_t n = 0; n < y.ships.size(); ++n) {
        const auto& s = y.ships[n];
        if (s.form < 0 || s.form >= static_cast<int>(great_forms.size())) return false;
        for (std::size_t j = 0; j < n; ++j) if (y.ships[j].form == s.form) return false;
        if (!std::isfinite(s.way_s) || s.way_s < 0.0 || s.way_s > heart_way_s || !std::isfinite(s.work) || s.work < 0.0 || s.work >= 1.0 || (s.work > 0.0 && s.orders.empty())) return false;
        for (const int k : s.built) if (k < -1 || k >= kinds) return false;
        if (s.way_s > 0.0 && (s.done() > 0 || s.work > 0.0)) return false;
        std::array<bool, great_sections> asked{};
        for (const auto& o : s.orders) {
            if (o.at < 0 || o.at >= great_sections || o.kind < 0 || o.kind >= kinds || asked[static_cast<std::size_t>(o.at)]) return false;
            asked[static_cast<std::size_t>(o.at)] = true;
        }
        if (!std::isfinite(s.home_s) || (s.visited && !s.home()) || (s.landed && (!s.visited || s.count(great_hangar) == 0)) || (s.sailed && !s.landed)) return false;
        if (s.home_s == -1.0) { if (!s.name.empty() || n + 1 < y.ships.size()) return false; }
        else if (s.home_s < 0.0 || s.home_s > great_home_s || s.name.empty() || !s.orders.empty() || !great_faults(s).empty()) return false;
    }
    return true;
}
// The least time all that can have taken, with every section a foundry that counts twice.
inline double great_least_s(const GreatYard& y) {
    double t = 0.0;
    for (const auto& s : y.ships) t += heart_way_s - s.way_s + (s.done() + s.work) * section_handling_s / (1.0 + foundry_quicker * 2.0 * great_sections);
    return t;
}
}  // namespace everward::simulation
