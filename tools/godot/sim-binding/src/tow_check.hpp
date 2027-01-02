#pragma once
// Native checks for the tow (docs/NO_LOST_PROGRESS.md), run by docking_native_smoke.cpp: an empty
// tank in orbit is never the end of a game, wherever the probe drifts.
#include "everward_sim_core.hpp"
#undef NDEBUG
#include <cassert>
#include <cmath>
#include <cstdio>
#include <string>

// Leaves so much gas in the tank of a saved game.
inline void leave_gas(everward::simulation::ProbeSaveData& p, double kg) {
    auto& all = p.probe.material_inventory_kg;
    p.probe.storage_used_kg += kg - all["propellant:gas"];
    if (kg > 0.0) all["propellant:gas"] = kg; else all.erase("propellant:gas");
    p.orbit->flight.gas_kg = kg;
    if (p.orbit->ship) p.orbit->ship->gas_kg = kg;
}

// beside: a game saved in orbit, the halves still apart.
inline void check_tow_to_stern(const std::string& beside) {
    using namespace everward::simulation;
    using everward::binding::SimCore;
    int longest = 0;
    SimCore full; assert(full.load_json(beside) && !full.adrift() && !full.call_tow());
    // Ahead, far behind, beyond the engine, above, and drifting off at speed.
    const std::array<std::array<double, 3>, 5> places{{{0.0, 0.0, 0.0}, {-4000.0, 900.0, 0.0}, {244.0, -19.0, 22.0}, {236.0, -30.0, 30.0}, {60.0, 300.0, -80.0}}};
    for (std::size_t k = 0; k < places.size(); ++k) {
        auto g = deserialize_save_game(beside); auto& p = g.probes[0]; auto& o = *p.orbit;
        o.flight.position_m = places[k]; o.flight.velocity_mps = {k == 4 ? 9.0 : 0.0, 0.0, 0.0}; o.flight.rate_rps = {0.0, 0.0, 0.3};
        leave_gas(p, 0.0); o.stern_gas_kg = stern_gas_full_kg;
        SimCore s; const auto j = serialize_save_game(g);
        if (!s.load_json(j)) {try {(void)deserialize_save_game(j);} catch (const std::exception& e) {std::fprintf(stderr, "TOW save %zu refused: %s\n", k, e.what());} std::abort();}
        assert(s.adrift() && !s.start_docking() && s.call_tow() && s.towing() && !s.adrift() && !s.call_tow());
        int seconds = 0;
        while (!s.docked() && seconds < 400) {
            assert(s.advance_ticks(1000000)); ++seconds;
            assert(stern_gap_m(*s.free_flight()) > -1e-6 || s.latched());
            FlightCommand touch; touch.push[0] = 1.0; touch.turn[2] = 1.0;   // a hand on the keys spoils nothing
            s.set_flight_command(touch);
            if (seconds == 20) {SimCore again; assert(again.load_json(s.save_json()) && (again.adrift() || again.latched() || again.free_flight()->gas_kg > 0.0));}
        }
        if (!s.docked()) std::fprintf(stderr, "TOW from place %zu never ends\n", k);
        assert(s.docked() && !s.towing());
        longest = std::max(longest, seconds);
        assert(s.advance_ticks(60000000));
        assert(s.hauler_blocker("plates").empty());   // enough is left for the next step
        SimCore again; assert(again.load_json(s.save_json()) && again.docked());
    }
    std::printf("TOW_TO_STERN_PASS at most %d s\n", longest);
}

// welded: one hull again, and the rock not reached yet.
inline void check_tow_to_rock(const std::string& welded) {
    using namespace everward::simulation;
    using everward::binding::SimCore;
    int longest = 0;
    for (int k = 0; k < 6; ++k) {
        SimCore first; assert(first.load_json(welded) && first.advance_ticks(1000000) && first.ship());
        auto g = deserialize_save_game(first.save_json()); auto& p = g.probes[0]; auto& o = *p.orbit;
        if (k == 1) {o.ship->position_m = {-3000.0, 2000.0, 500.0}; o.ship->velocity_mps = {-12.0, 4.0, 0.0};}
        if (k == 2) o.ship->position_m = {150.0, -1400.0, 96.0};
        if (k == 3) o.ship->position_m = {200.0, -905.0, 96.0};   // beside it, and no gas to send the hauler
        if (k == 4) {o.ship->position_m = {rock_centre_m[0] + 100.0, rock_centre_m[1], rock_centre_m[2]}; o.ship->velocity_mps = {-10.0, 0.0, 0.0};}   // coasting right at it
        if (k == 5) o.ship->position_m = {-500.0, -905.0, 96.0};   // only the hauler has gas, which the ship cannot burn
        leave_gas(p, k == 2 ? 3.0 : 0.0); o.hauler.gas_kg = k == 5 ? 8.0 : 0.0;
        SimCore s; assert(s.load_json(serialize_save_game(g)));
        assert(!s.hauler_blocker("rock").empty() && s.adrift() && s.call_tow() && s.towing());
        int seconds = 0;
        while (s.towing() && seconds < 400) {
            assert(s.advance_ticks(1000000)); ++seconds;
            SimCore kept; if (!kept.load_json(s.save_json())) {std::fprintf(stderr, "TOW %d: a save after %d s does not load\n", k, seconds); std::abort();}
        }
        if (s.towing()) {std::fprintf(stderr, "TOW %d: never arrives\n", k); std::abort();}
        assert(s.beside_rock() && s.rock_found());
        longest = std::max(longest, seconds);
        assert(s.advance_ticks(60000000) && s.hauler_blocker("rock").empty() && !s.adrift() && s.iron_kg() > 0.0);
        SimCore again; assert(again.load_json(s.save_json()) && again.beside_rock());
        assert(s.send_hauler("rock", false));
    }
    // The body the player left behind lies right across the way: round it, and not stuck on it.
    for (const double side : {0.0, 1.0}) {
        FlightState old; old.position_m = {rock_centre_m[0] + 150.0, rock_centre_m[1], rock_centre_m[2]};
        FlightState ship = old; ship.position_m[0] += 150.0; ship.position_m[1] += side;
        int steps = 0; bool met = false;
        for (; steps < static_cast<int>(400.0 / flight_step_s) && !tow_to_rock_v1(ship, 5.0, tow_dock_m); ++steps)
            if (legacy_contact_v1(ship, old) > 0.0) {met = true; tow_round_v1(ship);}
        if (!met || rock_gap_m(ship) > rock_haul_m) {std::fprintf(stderr, "TOW: stuck on the old body, met %d, %.0f m off\n", met, rock_gap_m(ship)); std::abort();}
    }
    std::printf("TOW_TO_ROCK_PASS at most %d s\n", longest);
}
