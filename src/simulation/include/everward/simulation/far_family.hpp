#pragma once
// Far Family Mk I (docs/FAR_FAMILY_MK1.md). Versioned gameplay balance (v1).
//
// What becomes of a child after it has left the dock. It goes from one far place to the next on the
// gas it has, looks, digs, builds or makes others, as its build and its task allow, and writes home.
// Words and pictures come in as fast as the distance and the dock's ear let them. Nobody steers it:
// it can be asked, and it answers.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <string>
#include <string_view>
#include <vector>

namespace everward::simulation {
// Far places, each farther out than the last. step_mps: what it costs to come from the one before
// (the first: from the dock). way_s: how long that takes. far_km: how far from home it is.
struct FarPlace { std::string_view id; double step_mps, way_s, far_km, ice, iron, heavy; };
inline constexpr std::array<FarPlace, 5> far_places{{
    {"shepherd", 320.0, 5400.0, 6000.0, 0.70, 0.04, 0.00},     // a small moon that keeps a ring in order
    {"hollow", 260.0, 5400.0, 14000.0, 0.22, 0.34, 0.00},      // grooved, light for its size
    {"plume", 240.0, 7200.0, 27000.0, 0.85, 0.02, 0.00},      // ice, with jets at one pole
    {"fire", 460.0, 9000.0, 52000.0, 0.20, 0.30, 0.05},       // lava, and frost where it is night
    {"last", 980.0, 14400.0, 190000.0, 0.30, 0.10, 0.00}}};    // dark and cold, and nothing goes round farther out
inline constexpr int far_count = static_cast<int>(far_places.size()), far_last = far_count - 1, far_plume = 2;

inline constexpr double far_tank_kg = 200.0, far_dry_kg = 972.0;     // first_successor.hpp checks both
inline constexpr double far_dig_kgps = 0.12;                         // of rock, for its own tank
inline constexpr double far_look_s = 1200.0, far_closer_s = 5400.0, far_ask_s = 14400.0;
inline constexpr double far_build_s = 10800.0, far_make_s = 14400.0, far_parcel_s = 14400.0, far_parcel_kg = 400.0;
inline constexpr double far_seen_leaving_s = 240.0;                  // until then it is still in sight of the dock
inline constexpr std::size_t family_most = 12, family_own_making = 8; // others stop making more at the second
inline constexpr int far_makes = 2;                                  // how many each of those makes
// The link. Its rate falls with the square of the distance.
inline constexpr double far_near_km = 6000.0, far_near_bps = 4.0, ear_gain = 1000.0;
inline constexpr double far_words_bits = 1500.0, far_picture_bits = 60000.0;
inline constexpr double light_kmps = 299792.458;
inline constexpr double ear_iron_kg = 160.0, ear_make_s = 600.0;

enum class FarLeg : int { way, look, fuel, ask, build, make, send, rest };
enum class FarNews : int { arrived, closer, asks, through, around, settles, dock, parcel, made, rests };
struct FarChild {
    std::string better, task, name;
    int parent{-1};                  // who made it; -1 is the player
    int at{-1}, to{0};               // -1 is the dock at home; to: only while under way
    FarLeg leg{FarLeg::way};
    double left_s{}, gas_kg{far_tank_kg};
    bool dock{};                     // it has built one where it is
    bool told_settle{}, closer{}, asked{}, scar{};
    int made{};
    int version{};                   // the design it is built to (ship_designs.hpp); 0 until it is written down
    [[nodiscard]] double pace() const { return better == "engine" ? 1.3 : 1.0; }
    [[nodiscard]] double hold() const { return better == "hold" ? 2.0 : 1.0; }
    [[nodiscard]] double exhaust_mps() const { return better == "engine" ? 6500.0 : 4500.0; }
};
struct FarLetter {
    int who{}; FarNews kind{}; int place{};
    double sent_s{}, bits{};         // bits: how much of it is here
    int other{-1};                   // the one that was made
    bool picture{}, read{};
    [[nodiscard]] double size() const { return far_words_bits + (picture ? far_picture_bits : 0.0); }
    [[nodiscard]] bool heard() const { return bits + 1e-6 >= far_words_bits; }
    [[nodiscard]] double shown() const { return picture ? std::clamp((bits - far_words_bits) / far_picture_bits, 0.0, 1.0) : 0.0; }
};
struct FarFamily {
    double clock_s{};                // since the first of them left
    bool ear{};                      // the dock's dish
    std::vector<FarChild> children;
    std::array<int, far_places.size()> seen_by{{-1, -1, -1, -1, -1}};   // who was there first
    std::array<bool, far_places.size()> deep{};                         // looked at closely
    std::vector<FarLetter> letters;
    std::int64_t parcels{};
    double got_gas_kg{}, got_iron_kg{}, got_heavy_kg{};
    [[nodiscard]] int own() const { return static_cast<int>(std::count_if(children.begin(), children.end(), [](const auto& c) { return c.parent < 0; })); }
    // Those there are, and those being made far away: each of them has its place kept.
    [[nodiscard]] std::size_t places_taken() const { return children.size() + static_cast<std::size_t>(std::count_if(children.begin(), children.end(), [](const auto& c) { return c.leg == FarLeg::make; })); }
    [[nodiscard]] bool dock_at(int p) const { return std::any_of(children.begin(), children.end(), [&](const auto& c) { return c.at == p && c.dock; }); }
    // The letter about the light beyond the last place has come in (docs/FAR_FAMILY_MK1.md).
    [[nodiscard]] bool light_told() const { return std::any_of(letters.begin(), letters.end(), [](const auto& l) { return l.kind == FarNews::arrived && l.place == far_last && l.heard(); }); }
    // Somebody has a dock there, or is building one.
    [[nodiscard]] bool taken(int p) const { return std::any_of(children.begin(), children.end(), [&](const auto& c) { return c.at == p && (c.dock || c.leg == FarLeg::build); }); }
};

inline double far_reach_mps(const FarChild& c, double gas_kg) { return c.exhaust_mps() * std::log(1.0 + gas_kg / far_dry_kg); }
// A dock gives it a second tank to throw away.
inline double far_full_kg(const FarFamily& f, int p) { return far_tank_kg * (p >= 0 && f.dock_at(p) ? 2.0 : 1.0); }
inline bool far_can_go_on(const FarFamily& f, const FarChild& c) {
    if (c.at >= far_last) return false;
    const double full = c.at < 0 || far_places[static_cast<std::size_t>(c.at)].ice > 0.0 ? far_full_kg(f, c.at) : 0.0;
    return far_reach_mps(c, std::max(c.gas_kg, full)) >= far_places[static_cast<std::size_t>(c.at + 1)].step_mps;
}
inline double far_way_s(const FarFamily& f, const FarChild& c, int to) {
    return far_places[static_cast<std::size_t>(to)].way_s / c.pace() * (to > 0 && f.deep[0] ? 0.75 : 1.0);   // through the gap in the ring
}
inline bool far_ground(int p) { return p >= 0 && far_places[static_cast<std::size_t>(p)].iron >= 0.2 && far_places[static_cast<std::size_t>(p)].ice > 0.0; }
inline double far_rate_bps(const FarFamily& f, int place) {
    const double km = place < 0 ? far_near_km : far_places[static_cast<std::size_t>(place)].far_km;
    return far_near_bps * (far_near_km / km) * (far_near_km / km) * (f.ear ? ear_gain : 1.0);
}
struct FarParcel { double gas_kg{}, iron_kg{}, heavy_kg{}; };
inline FarParcel far_parcel(const FarFamily& f, const FarChild& c) {
    const auto& p = far_places[static_cast<std::size_t>(c.at)];
    const bool deep = f.deep[static_cast<std::size_t>(c.at)];
    const double kg = far_parcel_kg * c.hold();
    // Caves with iron walls in the one, a vein of heavy metal in the other.
    return {kg * p.ice, kg * p.iron * (deep && p.id == "hollow" ? 1.5 : 1.0), kg * p.heavy * (deep && p.id == "fire" ? 2.0 : 1.0)};
}

inline void far_write(FarFamily& f, int who, FarNews kind, bool picture = false, int other = -1) {
    f.letters.push_back({who, kind, f.children[static_cast<std::size_t>(who)].at, f.clock_s, 0.0, other, picture, false});
}
inline void far_leave(FarFamily& f, std::string_view better, std::string_view task, std::string_view name, int parent, int from) {
    FarChild c; c.better = better; c.task = task; c.name = name; c.parent = parent; c.at = from;
    if (from < 0) {
        c.gas_kg = std::max(0.0, (far_dry_kg + far_tank_kg) / std::exp(far_places[0].step_mps / c.exhaust_mps()) - far_dry_kg);
        c.left_s = far_way_s(f, c, 0);
    } else { c.leg = FarLeg::rest; }    // it decides at once
    f.children.push_back(std::move(c));
}
// Names they give each other. None is used twice.
inline constexpr std::array<std::string_view, 14> far_names{{"Wick", "Tern", "Moss", "Flint", "Quill", "Rill", "Sable", "Ash", "Pip", "Juno", "Lark", "Bram", "Isle", "Fenn"}};
inline std::string far_name(const FarFamily& f, std::string_view in_ring) {
    for (const auto n : far_names)
        if (n != in_ring && std::none_of(f.children.begin(), f.children.end(), [&](const auto& c) { return c.name == n; })) return std::string(n);
    return "Fenn " + std::to_string(f.children.size());
}
// It gives each what it does not have itself.
inline std::string_view far_better(std::string_view maker, int nth) {
    if (maker == "engine") return nth == 0 ? "eye" : "hold";
    return nth == 0 ? "engine" : maker == "eye" ? "hold" : "eye";
}

// What it does now that it is free to choose.
inline void far_decide(FarFamily& f, std::size_t i) {
    auto& c = f.children[i];
    if (c.dock) {
        const bool more = c.task == "spread" && c.made < far_makes && f.places_taken() < family_own_making;
        c.leg = more ? FarLeg::make : FarLeg::send;
        c.left_s = more ? far_make_s : far_parcel_s;
        return;
    }
    if ((c.task != "look" || c.told_settle) && far_ground(c.at) && !f.taken(c.at)) {
        c.leg = FarLeg::build; c.left_s = far_build_s / c.hold();
        far_write(f, static_cast<int>(i), FarNews::settles);
        return;
    }
    if (far_can_go_on(f, c)) {
        const auto& next = far_places[static_cast<std::size_t>(c.at + 1)];
        if (far_reach_mps(c, c.gas_kg) >= next.step_mps) {
            c.gas_kg = std::max(0.0, (far_dry_kg + c.gas_kg) / std::exp(next.step_mps / c.exhaust_mps()) - far_dry_kg);
            c.leg = FarLeg::way; c.to = c.at + 1; c.left_s = far_way_s(f, c, c.to);
        } else {
            c.leg = FarLeg::fuel;
            c.left_s = (far_full_kg(f, c.at) - c.gas_kg) / (far_dig_kgps * far_places[static_cast<std::size_t>(c.at)].ice) * (c.scar ? 2.0 : 1.0);
        }
        return;
    }
    if (c.leg != FarLeg::rest) far_write(f, static_cast<int>(i), FarNews::rests);
    c.leg = FarLeg::rest; c.left_s = 0.0;
}
inline void far_plume_choice(FarFamily& f, std::size_t i, bool through) {
    auto& c = f.children[i];
    if (through) {f.deep[static_cast<std::size_t>(c.at)] = true; c.scar = true;}
    far_write(f, static_cast<int>(i), through ? FarNews::through : FarNews::around, through);
    far_decide(f, i);
}
// Returns what a parcel brought.
inline FarParcel far_finish(FarFamily& f, std::size_t i, std::string_view in_ring) {
    auto& c = f.children[i];
    const int who = static_cast<int>(i);
    switch (c.leg) {
        case FarLeg::way: {
            c.at = c.to; c.leg = FarLeg::look; c.left_s = far_look_s;
            auto& first = f.seen_by[static_cast<std::size_t>(c.at)];
            const bool is_first = first < 0;
            if (is_first) first = who;
            far_write(f, who, FarNews::arrived, is_first);
            return {};
        }
        case FarLeg::look: {
            const auto p = static_cast<std::size_t>(c.at);
            if (!f.deep[p] && (c.better == "eye" || c.closer)) {
                f.deep[p] = true;
                far_write(f, who, FarNews::closer, true);
            }
            c.closer = false;
            if (c.at == far_plume && !f.deep[p] && !c.asked) {
                c.asked = true; c.leg = FarLeg::ask; c.left_s = far_ask_s;
                far_write(f, who, FarNews::asks);
                return {};
            }
            far_decide(f, i);
            return {};
        }
        case FarLeg::fuel: c.gas_kg = far_full_kg(f, c.at); far_decide(f, i); return {};
        case FarLeg::ask: far_plume_choice(f, i, c.better == "engine"); return {};
        case FarLeg::build: c.dock = true; far_write(f, who, FarNews::dock); far_decide(f, i); return {};
        case FarLeg::make: {
            const auto better = far_better(c.better, c.made);
            const std::string name = far_name(f, in_ring), task = c.made == 0 ? "look" : "spread";
            ++c.made;
            const int from = c.at;
            far_write(f, who, FarNews::made, false, static_cast<int>(f.children.size()));
            far_leave(f, better, task, name, who, from);    // c is not used after this: the list may have moved
            far_decide(f, f.children.size() - 1);
            far_decide(f, i);
            return {};
        }
        case FarLeg::send: {
            const auto got = far_parcel(f, c);
            if (std::none_of(f.letters.begin(), f.letters.end(), [&](const auto& l) { return l.who == who && l.kind == FarNews::parcel; })) far_write(f, who, FarNews::parcel);
            ++f.parcels; f.got_gas_kg += got.gas_kg; f.got_iron_kg += got.iron_kg; f.got_heavy_kg += got.heavy_kg;
            far_decide(f, i);
            return got;
        }
        case FarLeg::rest: far_decide(f, i); return {};    // somebody may have built a dock there since
    }
    return {};
}
// Words come before pictures, and what was sent first before the rest.
inline void far_listen(FarFamily& f, double dt) {
    while (dt > 1e-12) {
        FarLetter* now = nullptr;
        for (auto& l : f.letters) if (!l.heard()) {now = &l; break;}
        if (!now) for (auto& l : f.letters) if (l.bits + 1e-6 < l.size()) {now = &l; break;}
        if (!now) return;
        const double rate = far_rate_bps(f, now->place), until = now->heard() ? now->size() : far_words_bits;
        const double take = std::min(dt, (until - now->bits) / rate);
        now->bits = std::min(until, now->bits + take * rate);
        if (until - now->bits < 1e-6) now->bits = until;
        dt -= std::max(take, 1e-9);
    }
}
inline FarParcel far_step_v1(FarFamily& f, std::string_view in_ring, double dt) {
    FarParcel got;
    if (f.children.empty()) return got;
    f.clock_s += dt;
    const std::size_t there = f.children.size();
    for (std::size_t i = 0; i < there; ++i) {
        f.children[i].left_s -= dt;
        if (f.children[i].left_s > 1e-9) continue;
        f.children[i].left_s = 0.0;
        const auto g = far_finish(f, i, in_ring);
        got.gas_kg += g.gas_kg; got.iron_kg += g.iron_kg; got.heavy_kg += g.heavy_kg;
    }
    far_listen(f, dt);
    return got;
}

// Ask one of them. The answer is a word for the game to put into its mouth.
inline std::string far_tell(FarFamily& f, int which, std::string_view what) {
    if (which < 0 || which >= static_cast<int>(f.children.size())) return {};
    const auto i = static_cast<std::size_t>(which);
    auto& c = f.children[i];
    if (what == "through" || what == "around") {
        if (c.leg != FarLeg::ask) return "decided";
        far_plume_choice(f, i, what == "through");
        return std::string(what);
    }
    if (what != "closer" && what != "settle") return {};
    if (c.leg == FarLeg::way) return "under_way";
    if (c.leg == FarLeg::ask) return "asking";
    if (c.leg == FarLeg::build || c.leg == FarLeg::make) return "busy";
    if (what == "closer") {
        if (f.deep[static_cast<std::size_t>(c.at)]) return "known";
        if (c.closer) return "at_it";
        c.closer = true; c.leg = FarLeg::look; c.left_s = far_closer_s;
        return "closer";
    }
    if (c.dock) return "settled";
    if (!far_ground(c.at)) return "no_ground";
    if (f.taken(c.at)) return "taken";
    if (c.task == "look" && far_can_go_on(f, c) && f.seen_by[static_cast<std::size_t>(c.at + 1)] < 0) return "later";
    c.told_settle = true;
    if (c.leg != FarLeg::look) far_decide(f, i);
    return "settle";
}
inline bool far_read(FarFamily& f, int letter) {
    if (letter < 0 || letter >= static_cast<int>(f.letters.size()) || !f.letters[static_cast<std::size_t>(letter)].heard()) return false;
    f.letters[static_cast<std::size_t>(letter)].read = true;
    return true;
}
inline bool far_valid(const FarFamily& f) {
    const auto real = [](double x, double most) { return std::isfinite(x) && x >= 0.0 && x <= most; };
    const int n = static_cast<int>(f.children.size());
    if (!real(f.clock_s, 1e12) || f.children.size() > family_most || f.letters.size() > 1000) return false;
    if (n == 0) return !f.ear && f.clock_s == 0.0 && f.letters.empty() && f.parcels == 0 && f.got_gas_kg == 0.0 && f.got_iron_kg == 0.0 && f.got_heavy_kg == 0.0;
    for (int i = 0; i < n; ++i) {
        const auto& c = f.children[static_cast<std::size_t>(i)];
        const int leg = static_cast<int>(c.leg);
        if (c.parent < -1 || c.parent >= i || c.at < -1 || c.at > far_last || leg < 0 || leg > static_cast<int>(FarLeg::rest)) return false;
        if (c.parent >= 0 && !f.children[static_cast<std::size_t>(c.parent)].dock) return false;
        if (!real(c.left_s, 200000.0) || !real(c.gas_kg, 2.0 * far_tank_kg + 1e-9) || c.made < 0 || c.made > far_makes) return false;
        if (c.leg == FarLeg::way ? c.to != c.at + 1 || c.to > far_last : c.at < 0) return false;
        if (c.at >= 0 && f.seen_by[static_cast<std::size_t>(c.at)] < 0) return false;
        if (c.leg == FarLeg::ask && c.at != far_plume) return false;
        if ((c.dock || c.leg == FarLeg::build) && !far_ground(c.at)) return false;
        if (!c.dock && (c.made > 0 || c.leg == FarLeg::make || c.leg == FarLeg::send)) return false;
        if (c.dock && (c.leg == FarLeg::way || c.leg == FarLeg::build)) return false;
        for (int j = 0; j < i; ++j) if (const auto& o = f.children[static_cast<std::size_t>(j)]; o.at == c.at && c.dock && o.dock) return false;
    }
    for (std::size_t p = 0; p < far_places.size(); ++p)
        if (f.seen_by[p] < -1 || f.seen_by[p] >= n || (f.deep[p] && f.seen_by[p] < 0) || (p > 0 && f.seen_by[p] >= 0 && f.seen_by[p - 1] < 0)) return false;
    for (const auto& l : f.letters) {
        const int kind = static_cast<int>(l.kind);
        if (l.who < 0 || l.who >= n || kind < 0 || kind > static_cast<int>(FarNews::rests) || l.place < 0 || l.place > far_last || f.seen_by[static_cast<std::size_t>(l.place)] < 0) return false;
        if (!real(l.sent_s, f.clock_s) || !real(l.bits, l.size()) || (l.read && !l.heard()) || l.other < -1 || l.other >= n || ((l.kind == FarNews::made) != (l.other >= 0))) return false;
    }
    // Each dock sends one parcel in its time, and none holds more than this.
    const double docks = static_cast<double>(std::count_if(f.children.begin(), f.children.end(), [](const auto& c) { return c.dock; }));
    const double most = 2.0 * far_parcel_kg * static_cast<double>(f.parcels) + 1e-6;
    return f.parcels >= 0 && static_cast<double>(f.parcels) * far_parcel_s <= docks * f.clock_s + 1.0
        && real(f.got_gas_kg, 0.22 * most + 1e-6) && real(f.got_iron_kg, 0.51 * most + 1e-6) && real(f.got_heavy_kg, 0.10 * most + 1e-6);
}
}  // namespace everward::simulation
