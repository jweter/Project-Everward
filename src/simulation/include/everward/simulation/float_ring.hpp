#pragma once
// Floating Ring Mk I (docs/FLOATING_RING_MK1.md). Versioned gameplay balance (v1).
//
// The first thing the player builds from what another people knew. The pale wreck held its bows
// with a field and never touched them. A ring of crystal blocks round the mouth of the main
// engine holds the jet the same way: the hottest gas touches nothing, so it may be hotter and
// leave faster. The field needs power. The blocks take a share of the jet's heat and can lose it
// only by glowing. Too hot, or without power, they let go and drop onto their seats, and the
// engine burns as it did before. Cool again, they rise by themselves.
#include "everward/simulation/free_flight.hpp"

namespace everward::simulation {
inline constexpr double ring_iron_kg = 60.0, ring_make_s = 60.0;
inline constexpr double ring_gain = 1.3;              // of push and of exhaust speed, so the gas burns no faster
inline constexpr double ring_field_w = 400.0;         // while it holds the jet
inline constexpr double ring_spare_j = 2000.0;        // below this the field gives up
inline constexpr double ring_proof_s = 3.0;           // held so long in all, and the computer counts on it
inline constexpr double ring_cold_k = 250.0;          // what its surroundings warm it to
inline constexpr double ring_limit_k = 1400.0, ring_back_k = 900.0;
inline constexpr double ring_heat_w = 5.0e6;          // an eighth of the jet
inline constexpr double ring_store_j_k = 48000.0;     // 60 kg of it, 800 J/kg K
inline constexpr double ring_glow_w_k4 = 5.670374419e-8 * 0.9 * 6.0;   // six square metres of it

struct FloatRing {
    bool asked{};
    double own_kg{}, dock_kg{};      // iron paid, from the ship and from the dock
    double made_s{};
    double temp_k{ring_cold_k};
    bool dropped{};                  // it lies on its seats
    double held_s{};                 // toward the proof
    [[nodiscard]] bool paid() const { return own_kg + dock_kg > 0.0; }
    [[nodiscard]] bool made() const { return made_s >= ring_make_s; }
    [[nodiscard]] bool proven() const { return held_s >= ring_proof_s; }
    [[nodiscard]] bool ready(double stored_j) const { return made() && !dropped && stored_j > ring_spare_j; }
    // 0 cold, 1 where it lets go.
    [[nodiscard]] double hot() const { return std::clamp((temp_k - ring_cold_k) / (ring_limit_k - ring_cold_k), 0.0, 1.0); }
};
inline double ring_glow_w(double k) { const auto four = [](double x) { return x * x * x * x; }; return ring_glow_w_k4 * (four(k) - four(ring_cold_k)); }

// Takes the iron once there is enough of it, the dock's first, then makes the ring. Returns what left the dock.
inline double ring_make_v1(FloatRing& r, double own_kg, double dock_kg, double dt) {
    if (!r.asked || r.made()) return 0.0;
    double from_dock = 0.0;
    if (!r.paid()) {
        if (own_kg + dock_kg < ring_iron_kg) return 0.0;
        from_dock = std::clamp(dock_kg, 0.0, ring_iron_kg);
        r.dock_kg = from_dock; r.own_kg = ring_iron_kg - from_dock;
    }
    r.made_s = std::min(ring_make_s, r.made_s + dt);
    return from_dock;
}
// One moment of it. pushing: the main engine burns ahead. Returns whether it holds the jet.
inline bool ring_step_v1(FloatRing& r, bool pushing, double stored_j, double dt) {
    if (!r.made()) return false;
    if (r.dropped && r.temp_k <= ring_back_k && stored_j > 2.0 * ring_spare_j) r.dropped = false;
    if (pushing && !r.ready(stored_j)) r.dropped = true;
    const bool holds = pushing && r.ready(stored_j);
    r.temp_k = std::max(ring_cold_k, r.temp_k + ((holds ? ring_heat_w : 0.0) - ring_glow_w(r.temp_k)) * dt / ring_store_j_k);
    if (holds) r.held_s = std::min(ring_proof_s, r.held_s + dt);
    if (r.temp_k >= ring_limit_k) { r.temp_k = ring_limit_k; r.dropped = true; }
    return holds;
}
inline FlightCraft ring_craft(FlightCraft c) { c.thrust_n[0] *= ring_gain; c.exhaust_mps *= ring_gain; return c; }
// For a way with one burn through the ring and one through the brake doors, which it does not help.
inline constexpr double ring_way_gain = 2.0 / (1.0 + 1.0 / ring_gain);

// known: the player has understood both the parts that never touched and the record that still shines.
inline bool ring_valid(const FloatRing& r, bool known) {
    for (const double x : {r.own_kg, r.dock_kg, r.made_s, r.held_s}) if (!std::isfinite(x) || x < 0.0) return false;
    if (!std::isfinite(r.temp_k) || r.temp_k < ring_cold_k || r.temp_k > ring_limit_k) return false;
    if (r.asked && !known) return false;
    if (r.paid() && (!r.asked || std::abs(r.own_kg + r.dock_kg - ring_iron_kg) > 1e-6)) return false;
    if (r.made_s > ring_make_s || r.held_s > ring_proof_s || (r.made_s > 0.0) != r.paid()) return false;
    return r.made() || (r.temp_k == ring_cold_k && !r.dropped && r.held_s == 0.0);
}
}  // namespace everward::simulation
