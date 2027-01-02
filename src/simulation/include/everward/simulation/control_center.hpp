#pragma once
// Control Center Mk I (docs/CONTROL_CENTER_MK1.md). Versioned gameplay balance (v1).
//
// A room with windows on top of the finished dock. It is never finished: every level makes it
// larger and lets its programs go further, and each program makes one side of the work better for
// good. Its aerial reaches the crash site, so the workers left there can be steered from up here.
#include <array>
#include <cmath>
#include <cstddef>
#include <string>
#include <string_view>

namespace everward::simulation {
inline constexpr int center_level_most = 50;               // a bound for saves, not a goal
inline constexpr double center_iron_kg = 160.0, center_heavy_kg = 36.0, center_make_s = 1800.0;   // earning the metal is the goal, not the wait
inline constexpr double program_iron_kg = 60.0, program_gas_kg = 20.0, program_study_s = 900.0;
inline constexpr int program_steps_per_level = 2;
inline constexpr int center_keeps_level = 2;               // from here on it can go on studying by itself
inline constexpr double program_dig_gain = 0.15, program_build_gain = 0.25, program_freight_gain = 0.20, program_study_gain = 0.25;
inline constexpr double program_store_iron_kg = 300.0, program_store_gas_kg = 200.0;
inline constexpr std::array<std::string_view, 5> center_programs{{"dig", "build", "freight", "stores", "study"}};

struct ControlCenter {
    int level{};
    std::array<int, 5> done{};       // steps of each program
    int study{-1};                   // the program under study, of center_programs
    double study_s{};
    bool keeps{};                    // the player's order: always take up the next one
    [[nodiscard]] double dig_gain() const { return 1.0 + program_dig_gain * done[0]; }
    [[nodiscard]] double build_gain() const { return 1.0 + program_build_gain * done[1]; }
    [[nodiscard]] double freight_gain() const { return 1.0 + program_freight_gain * done[2]; }
    [[nodiscard]] int stores() const { return done[3]; }
    [[nodiscard]] double study_gain() const { return 1.0 + program_study_gain * done[4]; }
    [[nodiscard]] int steps_most() const { return program_steps_per_level * level; }
    // All steps paid for, counted so that the first weighs one, the second two, and so on.
    [[nodiscard]] double paid_steps() const {
        double n = 0.0;
        for (std::size_t i = 0; i < done.size(); ++i) {const double k = done[i] + (study == static_cast<int>(i)); n += k * (k + 1.0) / 2.0;}
        return n;
    }
};
inline double center_level_iron_kg(int level) { return center_iron_kg * level * level; }
inline double center_level_s(int level) { return center_make_s * level; }
inline double center_level_heavy_kg(int level) { return level < 3 ? 0.0 : center_heavy_kg * (level - 2); }
// Everything that so many levels took.
inline double center_iron_total_kg(int levels) { return center_iron_kg * levels * (levels + 1) * (2 * levels + 1) / 6.0; }
inline double center_heavy_total_kg(int levels) { return levels < 3 ? 0.0 : center_heavy_kg * (levels - 2) * (levels - 1) / 2.0; }
inline int program_index(std::string_view id) {
    for (std::size_t i = 0; i < center_programs.size(); ++i) if (center_programs[i] == id) return static_cast<int>(i);
    return -1;
}
inline double program_step_iron_kg(const ControlCenter& c, int p) { return program_iron_kg * (c.done[static_cast<std::size_t>(p)] + 1); }
inline double program_step_gas_kg(const ControlCenter& c, int p) { return program_gas_kg * (c.done[static_cast<std::size_t>(p)] + 1); }
inline double program_step_s(const ControlCenter& c, int p) { return program_study_s * (c.done[static_cast<std::size_t>(p)] + 1); }
inline bool center_valid(const ControlCenter& c) {
    if (c.level < 0 || c.level > center_level_most || !std::isfinite(c.study_s) || c.study_s < 0.0) return false;
    for (const int n : c.done) if (n < 0 || n > c.steps_most()) return false;
    if (c.keeps && c.level < center_keeps_level) return false;
    if (c.study < 0) return c.study == -1 && c.study_s == 0.0;
    return c.study < static_cast<int>(center_programs.size()) && c.done[static_cast<std::size_t>(c.study)] < c.steps_most() && c.study_s < program_step_s(c, c.study);
}
// Why a program cannot be taken up now, "" when it can.
inline std::string program_blocker(const ControlCenter& c, int p, double iron_kg, double gas_kg) {
    if (p < 0 || p >= static_cast<int>(center_programs.size())) return "There is no such program";
    if (c.level < 1) return "Build the control center first";
    if (c.study == p) return "It is being worked out now";
    if (c.done[static_cast<std::size_t>(p)] >= c.steps_most()) return "Level " + std::to_string(c.level + 1) + " of the center takes this further";
    if (c.study >= 0) return "One program at a time";
    const auto kg = [](double x) { return std::to_string(static_cast<int>(x)) + " kg"; };
    if (iron_kg + 1e-9 < program_step_iron_kg(c, p)) return "The next step takes " + kg(program_step_iron_kg(c, p)) + " of iron";
    if (gas_kg + 1e-9 < program_step_gas_kg(c, p)) return "The next step takes " + kg(program_step_gas_kg(c, p)) + " of gas";
    return {};
}
inline void center_step_v1(ControlCenter& c, double dt) {
    if (c.study < 0) return;
    c.study_s += dt * c.study_gain();
    if (c.study_s + 1e-9 < program_step_s(c, c.study)) return;
    ++c.done[static_cast<std::size_t>(c.study)];
    c.study = -1; c.study_s = 0.0;
}
// What it takes up by itself: the one with the fewest steps behind it. -1 for none.
inline int center_next(const ControlCenter& c) {
    int best = -1;
    for (int p = 0; p < static_cast<int>(center_programs.size()); ++p)
        if (c.done[static_cast<std::size_t>(p)] < c.steps_most() && (best < 0 || c.done[static_cast<std::size_t>(p)] < c.done[static_cast<std::size_t>(best)])) best = p;
    return best;
}
// The least time all of it can have taken: what a save is held to.
inline double center_least_s(const ControlCenter& c, double make_pace, double study_pace = 1.0, double lent_s = 0.0) {
    double study = c.study_s;
    for (const int n : c.done) study += program_study_s * n * (n + 1) / 2.0;
    return std::max(study / c.study_gain() / study_pace - lent_s, center_make_s * c.level * (c.level + 1) / 2.0 / make_pace);
}
}  // namespace everward::simulation
