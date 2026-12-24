#pragma once
// Flight Recovery Mk I slice 5C (docs/FLIGHT_RECOVERY_MK1.md). Owner decision
// 2026-12-23: make the first hop affordable by stripping the wreck to a
// flight core, not by changing gas yields, thrust or gravity.
//
// Three dead structural sections can be cut free with the port arm's tool.
// Each is cut once, in any order; cutting is a metered job on the battery and
// the removed structure ends up on the basin floor as a body that can be
// salvaged (salvage.hpp). Values are a versioned gameplay balance proposal (v1).
#include <array>
#include <cstdint>
#include <optional>
#include <string>
#include <string_view>

namespace everward::simulation {
inline constexpr double opening_wreck_mass_kg = 2500.0;  // ProbeState default; the crash-site wreck
inline constexpr double strip_power_w = 60.0;            // arm cutter and mount release

struct StripSection {
    const char* id;
    const char* name;
    double mass_kg;
    double energy_j;
};

inline constexpr std::array<StripSection,3> strip_sections{{
    {"main-engine", "Dead main-engine bell and gimbal", 420.0, 30000.0},
    {"debris-shield", "Crushed forward debris shield", 330.0, 24000.0},
    {"main-tankage", "Ruptured main-propellant tankage", 250.0, 18000.0},
}};

inline std::optional<StripSection> strip_section_v1(std::string_view id) {
    for (const auto& s : strip_sections) if (id == s.id) return s;
    return std::nullopt;
}
inline double strip_seconds_v1(const StripSection& s) { return s.energy_j / strip_power_w; }
inline double flight_core_mass_kg() {
    double m = opening_wreck_mass_kg;
    for (const auto& s : strip_sections) m -= s.mass_kg;
    return m;
}

// One completed cut. Interrupted cuts remove nothing and are not recorded.
struct StripRecord {
    std::string section_id;
    std::int64_t start_tick{}, end_tick{};
};
}  // namespace everward::simulation
