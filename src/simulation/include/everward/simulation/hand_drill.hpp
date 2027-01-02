#pragma once
// Hand on the drill Mk I (docs/HAND_ON_THE_DRILL_MK1.md): the player leans on the tool while
// it cuts. Left alone the tool creeps, as it always did. Real drills cut better the harder they
// are pressed, because big chips cost less energy than dust, but only up to the founder point:
// past it the cuttings choke the bit, it heats and it binds. Where that point lies depends on
// the rock and wanders from layer to layer, so it has to be felt for. Nothing is ever lost by
// trying: a bind costs a moment, and hands off is the old drill again.
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <string>

namespace everward::simulation {
inline constexpr double hand_press_per_s = 0.55;     // how fast the force climbs while held, of full force
inline constexpr double hand_ease_per_s = 1.10;      // and falls when let go
inline constexpr double hand_gain = 23.0;            // how much faster than creeping the best bite cuts
inline constexpr double hand_choked = 5.0;           // what is left of that once the bit chokes
inline constexpr double hand_good_bite = 0.75;       // a bite this close to the founder point makes chips
inline constexpr double hand_heat_per_s = 0.55;      // as soon as it is past the point,
inline constexpr double hand_heat_slope = 5.0;       // and more the further past
inline constexpr double hand_cool_per_s = 0.60;
inline constexpr double hand_bind_s = 1.2;
inline constexpr double hand_bind_cost = 0.25;       // of the extra rock, for each bind
inline constexpr double hand_clean_share = 0.80;
inline constexpr double hand_layers_per_kg = 4.0;
// A second probe beside this one can blow the cuttings out of the hole (docs/BETTER_TOGETHER_MK1.md).
// A clean hole chokes later, so the green reaches further up for a moment.
inline constexpr double hand_puff_s = 1.6;
inline constexpr double hand_puff_wait_s = 2.4;      // until the next one helps
inline constexpr double hand_puff_cools = 0.5;
inline constexpr double hand_puff_founder = 1.25;
inline constexpr double hand_puff_share = 0.5;       // extra rock for chips cut in a clean hole

// Force at which this rock chokes the bit, at a depth counted in kilograms taken out so far.
// The same rock has the same layers every time. Always between 0.35 and 0.90 of full force.
[[nodiscard]] inline double hand_founder(const std::string& rock, double toughness_n, double depth_kg) {
    const auto layer = [&](std::int64_t n) {
        std::uint32_t h = 2166136261u;
        for (unsigned char c : rock) { h ^= c; h *= 16777619u; }
        h ^= static_cast<std::uint32_t>(n); h *= 16777619u; h ^= h >> 13; h *= 1274126177u; h ^= h >> 16;
        return static_cast<double>(h % 1001u) / 500.0 - 1.0;
    };
    const double at = std::max(0.0, depth_kg) * hand_layers_per_kg, whole = std::floor(at), part = at - whole;
    const auto n = static_cast<std::int64_t>(whole);
    const double blend = part * part * (3.0 - 2.0 * part);
    const double tough = std::clamp((toughness_n - 350.0) / 650.0, 0.0, 1.0);
    return 0.50 + 0.25 * tough + 0.15 * (layer(n) + (layer(n + 1) - layer(n)) * blend);
}

struct HandDrill {
    bool held{false};
    double force{0.0};       // 0 to 1 of what the arm can press
    double heat{0.0};        // 0 to 1, where it binds
    double bound_s{0.0};     // seconds left of a bind
    double founder{0.0};     // where the rock chokes the bit now, 0 while nothing is cut
    double speed{1.0};       // times faster than creeping
    // This pass:
    double good{0.0};        // share of the pass cut in chips, 0 to 1
    int binds{0};
    bool touched{false};
    double puff_s{0.0};      // seconds the hole stays clean
    double puff_wait_s{0.0};
    int puffs{0};            // in this pass
    double cleared{0.0};     // share of the pass cut in chips in a clean hole

    // The other player's puff. It also frees a bit that is stuck.
    bool puff() {
        if (puff_wait_s > 0.0) return false;
        puff_s = hand_puff_s;
        puff_wait_s = hand_puff_wait_s;
        heat = std::max(0.0, heat - hand_puff_cools);
        bound_s = 0.0;
        ++puffs;
        return true;
    }
    void blow_over(double dt) {
        puff_s = std::max(0.0, puff_s - dt);
        puff_wait_s = std::max(0.0, puff_wait_s - dt);
    }

    void new_pass() { good = 0.0; binds = 0; touched = false; puffs = 0; cleared = 0.0; }
    // Between two passes the force only eases, so a steady hand is in the rock again at once.
    void rest(double dt) {
        held = false;
        blow_over(dt);
        bound_s = std::max(0.0, bound_s - dt);
        force = std::max(0.0, force - hand_ease_per_s * dt);
        heat = std::max(0.0, heat - hand_cool_per_s * dt);
        speed = 1.0;
    }
    void let_go() { *this = HandDrill{}; }
    [[nodiscard]] bool bound() const { return bound_s > 0.0; }
    // How many times the usual rock this pass brings up: 1 hands off, 2 at best, 2.5 with a friend.
    [[nodiscard]] double yield() const {
        return touched ? 1.0 + std::clamp(good + hand_puff_share * cleared - hand_bind_cost * binds, 0.0, 1.0 + hand_puff_share) : 1.0;
    }
    [[nodiscard]] bool clean() const { return touched && binds == 0 && good >= hand_clean_share; }
};

// One step of the hand. Returns how many times faster than creeping the tool cuts now.
[[nodiscard]] inline double hand_drill_step(HandDrill& h, double founder, double dt) {
    if (h.puff_s > 0.0) founder = std::min(0.95, founder * hand_puff_founder);
    h.blow_over(dt);
    h.founder = founder;
    if (h.bound_s > 0.0) {
        h.bound_s = std::max(0.0, h.bound_s - dt);
        h.force = 0.0;
        h.heat = std::max(0.0, h.heat - hand_cool_per_s * dt);
        return h.speed = 1.0;
    }
    h.force = std::clamp(h.force + (h.held ? hand_press_per_s : -hand_ease_per_s) * dt, 0.0, 1.0);
    h.touched = h.touched || h.held;
    const double over = h.force - founder;
    if (over > 0.0) h.heat += (hand_heat_per_s + hand_heat_slope * over) * dt;
    else h.heat = std::max(0.0, h.heat - hand_cool_per_s * dt);
    if (h.heat >= 1.0) {
        h.heat = 0.5;
        h.force = 0.0;
        h.bound_s = hand_bind_s;
        ++h.binds;
        return h.speed = 1.0;
    }
    const double bite = h.force / founder;
    return h.speed = over > 0.0 ? 1.0 + hand_choked : 1.0 + hand_gain * bite * bite;
}

// The share of the pass just cut counts as chips when the bite was good.
inline void hand_drill_cut(HandDrill& h, double share) {
    if (h.force <= h.founder && h.force >= hand_good_bite * h.founder) {
        h.good = std::min(1.0, h.good + share);
        if (h.puff_s > 0.0) h.cleared = std::min(1.0, h.cleared + share);
    }
}
}  // namespace everward::simulation
