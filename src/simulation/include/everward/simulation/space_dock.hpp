#pragma once
// Space Dock Mk I (docs/SPACE_DOCK_MK1.md). Versioned gameplay balance (v1).
//
// The first thing the probe builds that is not a part of itself. The stern's workshop makes a
// builder out of iron from the rock. The builder carries one piece at a time over to the rock and
// welds it on: a foot, a ring of six arcs, and a head with lamps, tanks and a digging arm.
// Finished, the dock digs by itself, and hands over what it has when the probe comes beside it.
#include "everward/simulation/control_center.hpp"
#include "everward/simulation/hauler.hpp"
#include "everward/simulation/shipyard.hpp"

namespace everward::simulation {
inline constexpr double builder_iron_kg = 40.0, builder_print_s = 180.0, builder_print_w = 60.0;
inline constexpr int dock_pieces = 8;
inline constexpr double dock_piece_kg = 30.0;
inline constexpr double dock_way_s = 40.0, dock_weld_s = 160.0;                  // over there, at work, and back again
inline constexpr double dock_piece_s = dock_way_s + dock_weld_s + dock_way_s;
inline constexpr double dock_dig_kgps = 0.2;                                     // rock, once it is finished
inline constexpr double dock_gas_room_kg = 400.0, dock_iron_room_kg = 600.0;
inline constexpr double dock_give_kgps = 3.0;

struct SpaceDock {
    bool working{};                  // the player's order: build
    double print_s{};                // of the builder; builder_print_s when it is made
    int pieces{};                    // welded on
    double piece_s{};                // into the piece it is on; 0 while it waits in the workshop
    double gas_kg{}, iron_kg{};      // in the dock's own stores
    double given_gas_kg{}, given_iron_kg{};   // handed to the probe, ever
    int silos{};                     // store rooms the factory added; the count itself is in the works
    int holds{};                     // cargo containers of the ship in the yard; counted there
    int stores{};                    // steps of the control center's program for them; counted there
    [[nodiscard]] double gas_room_kg() const { return dock_gas_room_kg * (1 + silos) + program_store_gas_kg * stores + yard_hold_gas_kg * holds; }
    [[nodiscard]] double iron_room_kg() const { return dock_iron_room_kg * (1 + silos) + program_store_iron_kg * stores + yard_hold_iron_kg * holds; }
    [[nodiscard]] bool builder() const { return print_s >= builder_print_s; }
    [[nodiscard]] bool done() const { return pieces >= dock_pieces; }
    [[nodiscard]] double iron_used_kg() const { return (print_s > 0.0 ? builder_iron_kg : 0.0) + dock_piece_kg * (pieces + (piece_s > 0.0 ? 1 : 0)); }
};
struct DockWorld { double dt{}, iron_kg{}, gas_room_kg{}; bool near{}, power{}; double dig_kgps{dock_dig_kgps}, ice{rock_ice_share}, iron{rock_iron_share}, keep_gas_kg{}, keep_iron_kg{}; };   // near: the probe is beside the rock, and still

inline bool dock_valid(const SpaceDock& d) {
    for (const double x : {d.print_s, d.piece_s, d.gas_kg, d.iron_kg, d.given_gas_kg, d.given_iron_kg}) if (!std::isfinite(x) || x < 0.0) return false;
    if (d.print_s > builder_print_s || d.pieces < 0 || d.pieces > dock_pieces || d.piece_s >= dock_piece_s) return false;
    if ((d.pieces > 0 || d.piece_s > 0.0) && !d.builder()) return false;
    if (d.done() && (d.piece_s > 0.0 || d.working)) return false;
    if (!d.done() && d.gas_kg + d.iron_kg + d.given_gas_kg + d.given_iron_kg > 0.0) return false;
    return d.silos >= 0 && d.stores >= 0 && d.holds >= 0 && d.gas_kg <= d.gas_room_kg() + 1e-9 && d.iron_kg <= d.iron_room_kg() + 1e-9;
}
// Why building cannot go on now, "" when it can.
inline std::string dock_wait(const SpaceDock& d, double iron_kg, bool near) {
    if (d.done()) return "The dock is finished";
    if (d.piece_s > 0.0 || (d.print_s > 0.0 && !d.builder())) return {};   // what it has begun it can finish
    if (!near) return "Bring the probe up beside the rock first";
    const double need = d.print_s > 0.0 ? dock_piece_kg : builder_iron_kg;
    if (iron_kg + 1e-9 < need) return "It takes " + std::to_string(static_cast<int>(need)) + " kg of iron: send the hauler to the rock";
    return {};
}
// Iron is spent by what is begun: iron_used_kg() is the account.
inline void dock_build_v1(SpaceDock& d, const DockWorld& w) {
    if (d.done()) {
        const double kg = w.dig_kgps * w.dt;
        d.gas_kg = std::min(d.gas_room_kg(), d.gas_kg + w.ice * kg);
        d.iron_kg = std::min(d.iron_room_kg(), d.iron_kg + w.iron * kg);
        if (!w.near) return;
        const double gas = std::clamp(std::min(std::max(0.0, d.gas_kg - w.keep_gas_kg), dock_give_kgps * w.dt), 0.0, std::max(0.0, w.gas_room_kg)), iron = std::min(std::max(0.0, d.iron_kg - w.keep_iron_kg), dock_give_kgps * w.dt);
        d.gas_kg -= gas; d.given_gas_kg += gas; d.iron_kg -= iron; d.given_iron_kg += iron;
        return;
    }
    if (d.piece_s > 0.0) {           // out there it carries on, whatever the order
        d.piece_s += w.dt;
        if (d.piece_s + 1e-9 >= dock_piece_s) { d.piece_s = 0.0; if (++d.pieces == dock_pieces) d.working = false; }
        return;
    }
    if (!d.working || !dock_wait(d, w.iron_kg, w.near).empty()) return;
    if (!d.builder()) { if (w.power) d.print_s = std::min(builder_print_s, d.print_s + w.dt); }
    else d.piece_s = w.dt;
}
// The piece is on the hull of the dock from the end of its weld, not from when the builder is home.
inline int dock_standing(const SpaceDock& d) { return d.pieces + (d.piece_s >= dock_way_s + dock_weld_s ? 1 : 0); }
}  // namespace everward::simulation
