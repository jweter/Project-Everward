#pragma once
// Hauler Mk I (docs/HAULER_MK1.md). Versioned gameplay balance (v1).
//
// The stern's own cargo lander. It sits folded in the aft bay with dry tanks. Filled from the
// probe's gas it goes down to the basin, cuts plates off the wreck's hull or pumps gas out of
// the furnace jar, and climbs back. Down and up it pays the launch's own price (ascent.hpp).
// The basin passes under the probe once per orbit, and it can only land and leave then.
#include "everward/simulation/ascent.hpp"
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <numbers>
#include <string>

namespace everward::simulation {
inline constexpr double hauler_dry_kg = 40.0;
inline constexpr double hauler_tank_kg = 40.0;
inline constexpr double hauler_hold_kg = 60.0;
inline constexpr double hauler_thrust_n = 240.0;
inline constexpr double hauler_exhaust_mps = 660.0;    // as every other jet of this gas
inline constexpr double hauler_spare = 1.10;           // it plans every burn a tenth dearer
inline constexpr double hauler_fill_kgps = 1.0;        // tanks, both ways
inline constexpr double hauler_cut_kgps = 0.1;
inline constexpr double hauler_give_kgps = 3.0;
inline constexpr double hauler_probe_keeps_kg = 10.0;  // gas it never takes from the probe
inline constexpr double hauler_way_s = 1200.0;         // from the bay to the ground, and back
inline constexpr double hauler_worth_kg = 5.0;         // a trip that brought less was the last
inline constexpr double hauler_jar_worth_kg = 50.0;    // with less in the jar, a trip for gas costs more than it brings
inline constexpr double launch_tank_room = 400.0;      // the probe's launch tank, as salvage.hpp has it

// The rock (whole_flight.hpp): hardly any pull, so a trip is a hop there and back. The ship
// melts the ice out of what it brings, and keeps the iron.
inline constexpr double rock_way_s = 90.0, rock_dig_kgps = 0.4;
inline constexpr double rock_trip_tank_kg = 5.0, rock_burn_kg = 1.5;   // gas it leaves with at least, and burns each way
inline constexpr double rock_ice_share = 0.45, rock_iron_share = 0.35;

inline double hauler_period_s(double orbit_mps) {
    return 2.0 * std::numbers::pi * (crash_world_radius_m + departure_end_height_m) / orbit_mps;
}
// Gas for one way, starting at this mass.
inline double hauler_burn_kg(double mass_kg, double g) {
    const double burn = ascent_burn_kg_v1(mass_kg, hauler_thrust_n, hauler_thrust_n / hauler_exhaust_mps, g);
    return burn < 0.0 ? burn : burn * hauler_spare;
}
// The most cargo this much gas carries up; negative when it cannot even lift itself.
inline double hauler_lift_kg(double tank_kg, double g) {
    const auto fits = [&](double kg) {
        const double burn = hauler_burn_kg(hauler_dry_kg + tank_kg + kg, g);
        return burn >= 0.0 && burn <= tank_kg;
    };
    if (tank_kg <= 0.0 || !fits(0.0)) return -1.0;
    if (fits(hauler_hold_kg)) return hauler_hold_kg;
    double low = 0.0, high = hauler_hold_kg;
    for (int i = 0; i < 40; ++i) (fits(0.5 * (low + high)) ? low : high) = 0.5 * (low + high);
    return low;
}

struct Hauler {
    std::string state{"docked"};     // docked | down | loading | below | up
    std::string cargo{"plates"};     // plates | gas | rock
    bool ordered{}, keep_going{};
    double gas_kg{};                 // in its own tank
    double hold_kg{};                // of its cargo
    double bay_plate_kg{};           // plates it has brought, stacked in the aft bay
    double jar_drawn_kg{};           // gas it took from the furnace jar, ever
    double burned_kg{};
    double rock_kg{};                // rock it has brought to the ship, ever
    double vented_kg{};              // gas from its ice that found no room
    double arrive_s{-1.0};           // seconds in orbit at which this leg ends
    std::int64_t trips{};
};
inline bool hauler_valid(const Hauler& h, double hold_kg = hauler_hold_kg) {
    for (const double x : {h.gas_kg, h.hold_kg, h.bay_plate_kg, h.jar_drawn_kg, h.burned_kg, h.rock_kg, h.vented_kg}) if (!std::isfinite(x) || x < 0.0) return false;
    if (h.gas_kg > hauler_tank_kg + 1e-9 || h.hold_kg > hold_kg + 1e-9 || !std::isfinite(h.arrive_s) || h.trips < 0) return false;
    if (h.cargo != "plates" && h.cargo != "gas" && h.cargo != "rock") return false;
    if (h.state == "down" || h.state == "up") return h.arrive_s >= 0.0;
    return h.state == "docked" || h.state == "loading" || h.state == "below";
}
// Why it cannot go now, "" when it can.
inline std::string hauler_blocker(const Hauler& h, double probe_gas_kg, bool joined, bool to_rock = false) {
    if (h.ordered) return "It is on a trip";
    if (!joined) return "Join the probe to its stern first";
    if (to_rock) {   // so little that the reserve can wait
        if (h.gas_kg + std::max(0.0, probe_gas_kg - 1.0) + 1e-9 < rock_trip_tank_kg) return "It needs " + std::to_string(static_cast<int>(rock_trip_tank_kg)) + " kg of gas for the trip";
        return {};
    }
    if (h.gas_kg + std::max(0.0, probe_gas_kg - hauler_probe_keeps_kg) + 1e-9 < hauler_tank_kg)
        return "It needs a full tank to get down and back: " + std::to_string(static_cast<int>(std::ceil(hauler_tank_kg - h.gas_kg + hauler_probe_keeps_kg))) + " kg of gas on board";
    return {};
}
struct HaulerWorld {
    double t{}, dt{}, g{}, period_s{};        // t: seconds since the engine stopped in orbit
    double probe_gas_kg{}, jar_kg{}, plate_left_kg{}, probe_room_kg{};
    bool joined{};
    double ice{rock_ice_share};               // of the rock it digs
    bool elsewhere{};                         // that is not the first rock: whoever asks keeps the account
    double rock_hold_kg{hauler_hold_kg};      // how much rock it carries at once
};
struct HaulerMoves { double gas_from_probe{}, gas_to_probe{}, gas_from_jar{}, plate_cut{}, rock_aboard{}; };

inline double hauler_next_pass_s(double t, double period_s) { return std::ceil(t / period_s) * period_s; }

inline HaulerMoves hauler_step_v1(Hauler& h, const HaulerWorld& w) {
    HaulerMoves m;
    const bool rock = h.cargo == "rock";
    if (h.state == "docked") {
        if (h.hold_kg > 0.0) {   // unload before anything else
            if (h.cargo == "plates") { h.bay_plate_kg += h.hold_kg; h.hold_kg = 0.0; }
            else if (rock && w.joined) {   // ice to gas, iron to the store, dust overboard
                const double kg = std::min(h.hold_kg, hauler_give_kgps * w.dt), gas = w.ice * kg;
                m.gas_to_probe = std::min(gas, std::max(0.0, w.probe_room_kg));
                h.vented_kg += gas - m.gas_to_probe; (w.elsewhere ? m.rock_aboard : h.rock_kg) += kg; h.hold_kg = kg < h.hold_kg ? h.hold_kg - kg : 0.0;
            }
            else if (!rock && w.joined) { m.gas_to_probe = std::clamp(std::min(h.hold_kg, hauler_give_kgps * w.dt), 0.0, std::max(0.0, w.probe_room_kg)); h.hold_kg -= m.gas_to_probe; }
            if (h.hold_kg > 0.0 && (rock || w.probe_room_kg > 0.0)) return m;
        }
        if (!h.ordered || !w.joined) return m;
        if (h.arrive_s >= 0.0) {   // just home from a trip
            h.arrive_s = -1.0;
            if (!h.keep_going) { h.ordered = false; return m; }
        }
        const double full = rock ? rock_trip_tank_kg : hauler_tank_kg;
        if (h.gas_kg < full - 1e-9) {
            m.gas_from_probe = std::clamp(std::min(full - h.gas_kg, hauler_fill_kgps * w.dt), 0.0, std::max(0.0, w.probe_gas_kg - (rock ? 1.0 : hauler_probe_keeps_kg)));
            h.gas_kg += m.gas_from_probe;
            if (m.gas_from_probe <= 0.0) h.ordered = h.keep_going = false;
            return m;
        }
        if (rock) {
            h.gas_kg -= rock_burn_kg; h.burned_kg += rock_burn_kg;
            h.arrive_s = w.t + rock_way_s; h.state = "down";
            return m;
        }
        // Off so that it touches down as the basin comes by.
        const double early = hauler_next_pass_s(w.t, w.period_s) - w.t - hauler_way_s;
        if (early > 0.0 || early < -w.dt) return m;
        const double burn = hauler_burn_kg(hauler_dry_kg + h.gas_kg, w.g);
        h.gas_kg -= burn; h.burned_kg += burn;
        h.arrive_s = w.t + hauler_way_s;
        h.state = "down";
    } else if (h.state == "down") {
        if (w.t >= h.arrive_s) { h.arrive_s = -1.0; h.state = "loading"; }
    } else if (h.state == "loading") {
        if (rock) {
            const double take = std::min(w.rock_hold_kg - h.hold_kg, rock_dig_kgps * w.dt);
            h.hold_kg += std::max(0.0, take);
            if (h.hold_kg >= w.rock_hold_kg - 1e-9) h.state = "below";
            return m;
        }
        // Its own tank first: that is what gets the cargo up.
        if (h.gas_kg < hauler_tank_kg - 1e-9 && w.jar_kg > 0.0) {
            m.gas_from_jar = std::min({hauler_tank_kg - h.gas_kg, hauler_fill_kgps * w.dt, w.jar_kg});
            h.gas_kg += m.gas_from_jar;
        } else {
            const double most = std::max(0.0, std::min(hauler_hold_kg, hauler_lift_kg(h.gas_kg, w.g)));
            const double there = h.cargo == "gas" ? w.jar_kg : w.plate_left_kg;
            const double take = std::clamp(std::min(most - h.hold_kg, (h.cargo == "gas" ? hauler_fill_kgps : hauler_cut_kgps) * w.dt), 0.0, std::max(0.0, there));
            if (take <= 1e-9) { h.state = "below"; return m; }
            h.hold_kg += take;
            (h.cargo == "gas" ? m.gas_from_jar : m.plate_cut) = take;
        }
        h.jar_drawn_kg += m.gas_from_jar;
    } else if (h.state == "below") {
        if (rock) {
            h.gas_kg = std::max(0.0, h.gas_kg - rock_burn_kg); h.burned_kg += rock_burn_kg;
            h.arrive_s = w.t + rock_way_s; h.state = "up";
            return m;
        }
        if (hauler_next_pass_s(w.t, w.period_s) - w.t > w.dt) return m;
        const double burn = hauler_burn_kg(hauler_dry_kg + h.gas_kg + h.hold_kg, w.g);
        h.gas_kg = std::max(0.0, h.gas_kg - burn); h.burned_kg += burn;
        h.arrive_s = w.t + hauler_way_s;
        h.state = "up";
    } else if (w.t >= h.arrive_s) {
        h.state = "docked";
        ++h.trips;
        if (h.hold_kg < hauler_worth_kg) h.keep_going = false;
    }
    return m;
}
}  // namespace everward::simulation
