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
struct SunStone { std::string_view id; double au, across_m, metal, needs; };
inline constexpr std::array<SunStone, 8> sun_stones{{
    {"pebble", 0.35, 180.0, 0.50, 0.0},   {"anvil", 0.85, 420.0, 0.70, 0.0},
    {"cinder", 0.25, 900.0, 0.60, 2e-11}, {"hollow", 0.80, 2400.0, 0.50, 2e-11},
    {"kiln", 0.20, 5200.0, 0.60, 5e-9},  {"shoal", 0.70, 15000.0, 0.50, 5e-9},
    {"forge", 0.30, 36000.0, 0.60, 1e-6}, {"elder", 0.90, 90000.0, 0.50, 1e-6}}};
inline constexpr double stone_kg_m3 = 3500.0, film_kg_m2 = 0.002, au_sphere_m2 = 2.812e23, star_w = 3.828e26;
inline constexpr double yard_kg = 20000.0;                 // a seed, unfolded
inline constexpr double yard_double_s_au = 430.0;          // one doubling, one astronomical unit out; quicker where there is more light
inline constexpr double yards_most_share = 0.5;            // of the stone: then they turn to mirrors by themselves
inline constexpr double seed_way_s = 1800.0;
inline constexpr double seed_iron_kg = 400.0, seed_more_iron_kg = 150.0, seed_heavy_kg = 24.0, seed_make_s = 2400.0;
inline constexpr int seed_center_level = 3;
inline constexpr double swarm_from_share = 1e-12, swarm_gain = 0.15;   // for every ten times more light, on every job at once
inline constexpr std::array<double, 4> swarm_marks{{5.0e-14, 1e-9, 1e-6, 1e-3}};   // all that people used in 2025; then a billionth, a millionth, a thousandth

inline double stone_metal_kg(const SunStone& s) { return stone_kg_m3 * 0.5235987755982988 * s.across_m * s.across_m * s.across_m * s.metal; }
inline double stone_share(const SunStone& s, double mirrors_kg) { return mirrors_kg / film_kg_m2 / (au_sphere_m2 * s.au * s.au); }
inline double stone_double_s(const SunStone& s) { return yard_double_s_au * s.au; }

struct StarYard {
    int stone{};
    double way_s{seed_way_s};        // until the seed is there
    double yards_kg{yard_kg}, mirrors_kg{};
    bool copying{true};              // the player's order: yards, or mirrors
    [[nodiscard]] const SunStone& at() const { return sun_stones[static_cast<std::size_t>(stone)]; }
    [[nodiscard]] double left_kg() const {
        const double all = stone_metal_kg(at()), left = all - yards_kg - mirrors_kg;
        return left > 1e-9 * all ? left : 0.0;
    }
    [[nodiscard]] double share() const { return stone_share(at(), mirrors_kg); }
    [[nodiscard]] bool done() const { return left_kg() <= 0.0; }
    // If they all turned to mirrors now.
    [[nodiscard]] double mirrors_in_s() const { return left_kg() / yards_kg * stone_double_s(at()) / 0.6931471805599453; }
};
struct StarSwarm {
    bool seed{};                     // one lies at the dock, ready to go
    std::vector<StarYard> yards;     // in the order they were sent
    [[nodiscard]] double share() const { double s = 0.0; for (const auto& y : yards) s += y.share(); return s; }
    [[nodiscard]] int out() const { return static_cast<int>(yards.size()) + seed; }
    [[nodiscard]] bool has(int stone) const { return std::any_of(yards.begin(), yards.end(), [&](const auto& y) { return y.stone == stone; }); }
    [[nodiscard]] double gain() const { const double s = share(); return s <= swarm_from_share ? 0.0 : swarm_gain * std::log10(s / swarm_from_share); }
    [[nodiscard]] int marks() const { const double s = share(); return static_cast<int>(std::count_if(swarm_marks.begin(), swarm_marks.end(), [&](double m) { return s >= m; })); }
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
inline void swarm_step_v1(StarSwarm& s, double dt) {
    for (auto& y : s.yards) {
        if (y.way_s > 0.0) { y.way_s = std::max(0.0, y.way_s - dt); continue; }
        const double left = y.left_kg();
        if (left <= 0.0) { y.copying = false; continue; }
        const double k = 0.6931471805599453 / stone_double_s(y.at()), room = yards_most_share * stone_metal_kg(y.at()) - y.yards_kg;
        if (room <= 0.0) y.copying = false;
        if (y.copying) y.yards_kg += std::min({room, left, y.yards_kg * std::expm1(k * dt)});
        else {
            const double made = y.yards_kg * k * dt;
            // The last of it exactly, so that what is left is nothing.
            y.mirrors_kg = made >= left * (1.0 - 1e-12) ? stone_metal_kg(y.at()) - y.yards_kg : y.mirrors_kg + made;
        }
    }
}
inline bool swarm_valid(const StarSwarm& s) {
    if (s.yards.size() > sun_stones.size()) return false;
    double before = 0.0;             // of those already there; the needs of each were met by all others at most
    std::array<bool, sun_stones.size()> seen{};
    for (const auto& y : s.yards) {
        if (y.stone < 0 || y.stone >= static_cast<int>(sun_stones.size()) || seen[static_cast<std::size_t>(y.stone)]) return false;
        seen[static_cast<std::size_t>(y.stone)] = true;
        if (!std::isfinite(y.way_s) || !std::isfinite(y.yards_kg) || !std::isfinite(y.mirrors_kg)) return false;
        const double all = stone_metal_kg(y.at());
        if (y.way_s < 0.0 || y.way_s > seed_way_s || y.yards_kg < yard_kg || y.mirrors_kg < 0.0 || y.yards_kg > yards_most_share * all * (1.0 + 1e-9) || y.yards_kg + y.mirrors_kg > all * (1.0 + 1e-9)) return false;
        if (y.way_s > 0.0 && (y.yards_kg != yard_kg || y.mirrors_kg != 0.0)) return false;
        if (before < y.at().needs * (1.0 - 1e-9)) return false;
        before += y.share();
    }
    return true;
}
// The least time it can have taken: nothing grows faster than yards that only make yards.
inline double swarm_least_s(const StarSwarm& s) {
    double most = 0.0;
    for (const auto& y : s.yards) most = std::max(most, seed_way_s - y.way_s + stone_double_s(y.at()) * std::log2(std::max(1.0, (y.yards_kg + y.mirrors_kg) / yard_kg)));
    return most;
}
}  // namespace everward::simulation
