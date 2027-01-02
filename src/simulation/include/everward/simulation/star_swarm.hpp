#pragma once
// Star Swarm Mk I (docs/STAR_SWARM_MK1.md). Versioned gameplay balance (v1).
//
// Mirrors in their own road round the sun. The dock makes a seed: one small yard that can make another
// like itself out of a stone and the light there. Sent to a stone near the sun, it doubles and doubles.
// The player says when the yards stop making yards and begin to make mirrors: what has become a yard
// is no mirror any more, but few yards take for ever.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstddef>
#include <string>
#include <string_view>
#include <vector>

namespace everward::simulation {
// How far from the sun, how wide, how much of it is metal, and the share of the star's light that has
// to be caught before a seed can be pushed there.
// `cools` is the share of its metal that can be yards before the stone itself gets too hot; 0: never.
struct SunStone { std::string_view id; double au, across_m, metal, needs, cools{}; };
inline constexpr std::array<SunStone, 10> sun_stones{{
    {"pebble", 0.35, 180.0, 0.50, 0.0},   {"anvil", 0.85, 420.0, 0.70, 0.0},
    {"cinder", 0.25, 900.0, 0.60, 2e-11}, {"hollow", 0.80, 2400.0, 0.50, 2e-11},
    {"kiln", 0.20, 5200.0, 0.60, 5e-9},  {"shoal", 0.70, 15000.0, 0.50, 5e-9},
    {"forge", 0.30, 36000.0, 0.60, 1e-6}, {"elder", 0.90, 90000.0, 0.50, 1e-6},
    {"ember", 0.28, 110000.0, 0.60, 1e-3, 1e-3}, {"hermit", 0.60, 250000.0, 0.50, 1e-3, 1e-3}}};
inline constexpr double stone_kg_m3 = 3500.0, film_kg_m2 = 0.002, au_sphere_m2 = 2.812e23, star_w = 3.828e26;
inline constexpr double yard_kg = 20000.0;                 // a seed, unfolded
inline constexpr double yard_double_s_au = 430.0;          // one doubling, one astronomical unit out; quicker where there is more light
inline constexpr double yards_most_share = 0.5;            // of the stone: then they turn to mirrors by themselves
// Star Heat Mk I (docs/STAR_HEAT_MK1.md): a great stone has little surface for what is in it. Fins carry the heat away.
inline constexpr double fins_cool = 20.0;                  // yards that one part of fins keeps cool
inline constexpr double fins_ahead = 4.0;                  // an order of fins ends when they are enough for so many times the yards
inline constexpr double seed_way_s = 1800.0;
inline constexpr double seed_iron_kg = 400.0, seed_more_iron_kg = 150.0, seed_heavy_kg = 24.0, seed_make_s = 2400.0;
inline constexpr int seed_center_level = 3;
inline constexpr double swarm_from_share = 1e-12, swarm_gain = 0.15;   // for every ten times more light, on every job at once
inline constexpr std::array<double, 5> swarm_marks{{5.0e-14, 1e-9, 1e-6, 1e-3, 1e-2}};   // all that people used in 2025; then a billionth, a millionth, a thousandth, a hundredth

// Star Beam Mk I (docs/STAR_BEAM_MK1.md): mirrors become a lens that holds the light together behind a star sail.
// Four times as wide, it pushes four times as far, and the sail gets twice as fast.
inline constexpr int lens_most = 4;
inline constexpr double lens_first_m = 1e6, lens_make_s = 1800.0;
inline double lens_wide_m(int rings) { return rings <= 0 ? 0.0 : lens_first_m * std::pow(4.0, rings - 1); }
inline double lens_film_kg(int rings) { return film_kg_m2 * 0.7853981633974483 * lens_wide_m(rings) * lens_wide_m(rings); }
inline double lens_ring_kg(int n) { return lens_film_kg(n) - lens_film_kg(n - 1); }

inline double stone_metal_kg(const SunStone& s) { return stone_kg_m3 * 0.5235987755982988 * s.across_m * s.across_m * s.across_m * s.metal; }
inline double stone_share(const SunStone& s, double mirrors_kg) { return mirrors_kg / film_kg_m2 / (au_sphere_m2 * s.au * s.au); }
inline double stone_double_s(const SunStone& s) { return yard_double_s_au * s.au; }

struct StarYard {
    int stone{};
    double way_s{seed_way_s};        // until the seed is there
    double yards_kg{yard_kg}, mirrors_kg{};
    bool copying{true};              // the player's order: yards, or mirrors
    double fins_kg{};                // never yards or mirrors again
    bool finning{};                  // fins first; then the order above goes on
    double lens_kg{};                // of its mirrors, now in the lens
    [[nodiscard]] const SunStone& at() const { return sun_stones[static_cast<std::size_t>(stone)]; }
    [[nodiscard]] double left_kg() const {
        const double all = stone_metal_kg(at()), left = all - yards_kg - mirrors_kg - fins_kg - lens_kg;
        return left > 1e-9 * all ? left : 0.0;
    }
    [[nodiscard]] double cool_kg() const { return at().cools > 0.0 ? at().cools * stone_metal_kg(at()) + fins_cool * fins_kg : stone_metal_kg(at()); }
    [[nodiscard]] double pace() const { return std::min(1.0, cool_kg() / yards_kg); }      // too hot, they work slower
    [[nodiscard]] bool hot() const { return !done() && yards_kg > cool_kg() * (1.0 + 1e-9); }
    [[nodiscard]] double fins_want_kg() const { return at().cools > 0.0 ? std::max(0.0, (fins_ahead * yards_kg - cool_kg()) / fins_cool) : 0.0; }
    [[nodiscard]] bool can_fin() const { return way_s <= 0.0 && !done() && !finning && yards_kg > 0.5 * cool_kg() && fins_want_kg() > 0.0 && fins_want_kg() < left_kg(); }
    [[nodiscard]] double share() const { return stone_share(at(), mirrors_kg); }
    [[nodiscard]] double made_share() const { return stone_share(at(), mirrors_kg + lens_kg); }
    [[nodiscard]] bool done() const { return left_kg() <= 0.0; }
    // If they all turned to mirrors now.
    [[nodiscard]] double mirrors_in_s() const { return left_kg() / (yards_kg * pace()) * stone_double_s(at()) / 0.6931471805599453; }
};
struct StarSwarm {
    bool seed{};                     // one lies at the dock, ready to go
    std::vector<StarYard> yards;     // in the order they were sent
    int lens{};                      // rings of it that are ready
    double lens_s{};                 // left for the next, 0 when none is made
    [[nodiscard]] int lens_paid() const { return lens + (lens_s > 0.0); }
    [[nodiscard]] double made_share() const { double s = 0.0; for (const auto& y : yards) s += y.made_share(); return s; }
    [[nodiscard]] double share() const { double s = 0.0; for (const auto& y : yards) s += y.share(); return s; }
    [[nodiscard]] int out() const { return static_cast<int>(yards.size()) + seed; }
    [[nodiscard]] bool has(int stone) const { return std::any_of(yards.begin(), yards.end(), [&](const auto& y) { return y.stone == stone; }); }
    [[nodiscard]] double gain() const { const double s = share(); return s <= swarm_from_share ? 0.0 : swarm_gain * std::log10(s / swarm_from_share); }
    [[nodiscard]] int marks() const { const double s = made_share(); return static_cast<int>(std::count_if(swarm_marks.begin(), swarm_marks.end(), [&](double m) { return s >= m; })); }
};
inline int sun_stone(std::string_view id) {
    for (std::size_t i = 0; i < sun_stones.size(); ++i) if (sun_stones[i].id == id) return static_cast<int>(i);
    return -1;
}
inline double seed_iron_at_kg(int n) { return seed_iron_kg + seed_more_iron_kg * (n - 1); }
inline double seed_iron_total_kg(int n) { return seed_iron_kg * n + seed_more_iron_kg * n * (n - 1) / 2.0; }
// Why the seed cannot be sent there, "" when it can.
inline std::string seed_blocker(const StarSwarm& s, int stone) {
    if (stone < 0 || stone >= static_cast<int>(sun_stones.size())) return "There is no such stone";
    if (s.has(stone)) return "Your yards are there";
    if (s.share() < sun_stones[static_cast<std::size_t>(stone)].needs) return "It takes more light to push a seed there";
    if (!s.seed) return "Make a seed at the dock first";
    return {};
}
inline bool seed_send(StarSwarm& s, int stone) {
    if (!seed_blocker(s, stone).empty()) return false;
    s.seed = false; s.yards.push_back({stone});
    return true;
}
// The stone with the most mirrors gives them.
inline int lens_from(const StarSwarm& s) {
    int best = -1;
    for (std::size_t i = 0; i < s.yards.size(); ++i) if (best < 0 || s.yards[i].mirrors_kg > s.yards[static_cast<std::size_t>(best)].mirrors_kg) best = static_cast<int>(i);
    return best;
}
inline std::string lens_blocker(const StarSwarm& s) {
    if (s.lens_s > 0.0) return "The mirrors are on their way to it";
    if (s.lens >= lens_most) return "It is as wide as a sail can use";
    const int from = lens_from(s);
    if (from < 0 || s.yards[static_cast<std::size_t>(from)].mirrors_kg < lens_ring_kg(s.lens + 1)) return "It takes more mirrors from one stone";
    return {};
}
inline bool lens_begin(StarSwarm& s) {
    if (!lens_blocker(s).empty()) return false;
    auto& y = s.yards[static_cast<std::size_t>(lens_from(s))];
    y.mirrors_kg -= lens_ring_kg(s.lens + 1); y.lens_kg += lens_ring_kg(s.lens + 1); s.lens_s = lens_make_s;
    return true;
}
inline void swarm_step_v1(StarSwarm& s, double dt) {
    if (s.lens_s > 0.0) { s.lens_s = std::max(0.0, s.lens_s - dt); if (s.lens_s <= 0.0) ++s.lens; }
    for (auto& y : s.yards) {
        if (y.way_s > 0.0) { y.way_s = std::max(0.0, y.way_s - dt); continue; }
        const double left = y.left_kg();
        if (left <= 0.0) { y.copying = false; continue; }
        const double k = 0.6931471805599453 / stone_double_s(y.at()), room = yards_most_share * stone_metal_kg(y.at()) - y.yards_kg;
        if (room <= 0.0) y.copying = false;
        const double work = y.yards_kg * y.pace() * k * dt;
        if (y.finning) {
            const double want = std::min(y.fins_want_kg(), left);
            y.fins_kg += std::min(want, work);
            if (work >= want) y.finning = false;
        } else if (y.copying) {
            // Up to where it gets too hot they double; from there on they only add.
            const double free = std::max(0.0, y.cool_kg() - y.yards_kg), grown = y.yards_kg * std::expm1(k * dt);
            const double more = grown <= free ? grown : free + y.cool_kg() * k * std::max(0.0, dt - (free > 0.0 ? std::log1p(free / y.yards_kg) / k : 0.0));
            y.yards_kg += std::min({room, left, more});
        } else {
            const double made = work;
            // The last of it exactly, so that what is left is nothing.
            y.mirrors_kg = made >= left * (1.0 - 1e-12) ? stone_metal_kg(y.at()) - y.yards_kg - y.fins_kg - y.lens_kg : y.mirrors_kg + made;
        }
    }
}
inline bool swarm_valid(const StarSwarm& s) {
    if (s.yards.size() > sun_stones.size()) return false;
    double film = 0.0, before = 0.0;             // of those already there; the needs of each were met by all others at most
    std::array<bool, sun_stones.size()> seen{};
    for (const auto& y : s.yards) {
        if (y.stone < 0 || y.stone >= static_cast<int>(sun_stones.size()) || seen[static_cast<std::size_t>(y.stone)]) return false;
        seen[static_cast<std::size_t>(y.stone)] = true;
        if (!std::isfinite(y.way_s) || !std::isfinite(y.yards_kg) || !std::isfinite(y.mirrors_kg) || !std::isfinite(y.fins_kg) || !std::isfinite(y.lens_kg) || y.lens_kg < 0.0) return false;
        const double all = stone_metal_kg(y.at());
        if (y.way_s < 0.0 || y.way_s > seed_way_s || y.yards_kg < yard_kg || y.mirrors_kg < 0.0 || y.yards_kg > yards_most_share * all * (1.0 + 1e-9) || y.yards_kg + y.mirrors_kg + y.fins_kg + y.lens_kg > all * (1.0 + 1e-9)) return false;
        // Fins are only made where they help, and never more than an order of them for the most yards there are.
        if (y.fins_kg < 0.0 || ((y.fins_kg > 0.0 || y.finning) && y.at().cools <= 0.0) || fins_cool * y.fins_kg > fins_ahead * y.yards_kg * (1.0 + 1e-9)) return false;
        if (y.way_s > 0.0 && (y.yards_kg != yard_kg || y.mirrors_kg != 0.0 || y.fins_kg != 0.0 || y.finning || y.lens_kg != 0.0)) return false;
        if (before < y.at().needs * (1.0 - 1e-9)) return false;
        before += y.made_share(); film += y.lens_kg;
    }
    if (s.lens < 0 || s.lens_paid() > lens_most || !std::isfinite(s.lens_s) || s.lens_s < 0.0 || s.lens_s > lens_make_s) return false;
    return std::abs(film - lens_film_kg(s.lens_paid())) <= 1e-9 * lens_film_kg(s.lens_paid());
}
// The least time it can have taken: nothing grows faster than yards that only make yards.
inline double swarm_least_s(const StarSwarm& s) {
    double most = 0.0;
    for (const auto& y : s.yards) most = std::max(most, seed_way_s - y.way_s + stone_double_s(y.at()) * std::log2(std::max(1.0, (y.yards_kg + y.mirrors_kg + y.fins_kg + y.lens_kg) / yard_kg)));
    return most;
}
}  // namespace everward::simulation
