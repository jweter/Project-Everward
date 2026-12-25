#pragma once
// Native checks for docking and life in orbit (docs/WHOLE_AGAIN_MK1.md), run by docking_native_smoke.cpp
// on a game saved in orbit beside the stern, with some 40 kg of gas (earned_eye/orbit_save.json).
#include "everward_sim_core.hpp"
#undef NDEBUG
#include <cassert>
#include <cmath>
#include <cstdio>
#include <string>

// Returns the game with both halves joined.
inline std::string check_docking(const std::string& beside) {
    using namespace everward::simulation;
    using everward::binding::SimCore;
    const auto twice = [](const std::string& j) {
        SimCore b;
        if (!b.load_json(j)) {
            try {(void)deserialize_save_game(j);} catch (const std::exception& e) {std::fprintf(stderr, "DOCKING save refused: %s\n", e.what());}
            std::abort();
        }
        assert(b.save_json() == j);
    };
    twice(beside);
    // The same game, back where the engine stopped.
    auto start = deserialize_save_game(beside);
    start.probes[0].orbit->flight.position_m = {};
    SimCore far; assert(far.load_json(serialize_save_game(start)));
    assert(far.free_flight() && far.departure_state().in_orbit && far.awakening_irradiance() == 1000.0);
    assert(far.dock_blocker().starts_with("Come within ") && !far.start_docking() && !far.undock());

    // Beside the break, turned the wrong way: the computer brings it in.
    auto g = deserialize_save_game(beside);
    auto& o = *g.probes[0].orbit;
    for (std::size_t i = 0; i < 3; ++i) o.flight.position_m[i] = stern_break_m(i) - stern_axis[i] * 3.0;
    o.flight.position_m[2] += 2.5; o.flight.velocity_mps = o.flight.rate_rps = {}; o.flight.attitude = {1.0, 0.0, 0.0, 0.0};
    SimCore s; assert(s.load_json(serialize_save_game(g)));
    assert(s.dock_blocker().empty() && s.start_docking() && s.docking());
    assert(s.advance_ticks(5000000) && s.docking());
    FlightCommand touch; touch.turn[2] = 1.0;
    s.set_flight_command(touch); assert(!s.docking());   // a hand on the controls has them
    s.set_flight_command({}); assert(s.advance_ticks(3000000) && s.start_docking());
    const double sun = s.solar_readout().generation_w, gas = s.free_flight()->gas_kg;
    int seconds = 0;
    while (!s.latched() && seconds < 120) {assert(s.advance_ticks(1000000)); ++seconds;}
    assert(s.latched() && s.stern_found() && !s.docking() && s.free_flight()->gas_kg < gas);
    twice(s.save_json());   // caught by the latches, not yet home
    while (!s.docked() && seconds < 150) {assert(s.advance_ticks(1000000)); ++seconds;}
    assert(s.docked() && s.stern_bump_mps() < 0.1);
    // One probe again: more sun, and the gas that was left in the tanks aft, all of it and no more.
    assert(std::abs(s.solar_readout().generation_w - sun - stern_fan_peak_w) < 1e-6);
    const double before = s.inventory_kg("propellant:gas") + s.stern_gas_kg();
    assert(s.advance_ticks(60000000) && s.stern_gas_kg() == 0.0 && std::abs(s.inventory_kg("propellant:gas") - before) < 1e-6);
    // Held: the controls do nothing, and cost nothing.
    FlightCommand push; push.push[0] = 1.0;
    s.set_flight_command(push); assert(s.advance_ticks(5000000) && s.docked() && std::abs(s.free_flight()->gas_kg - before) < 1e-6);
    s.set_flight_command({});
    const auto whole = s.save_json(); twice(whole);
    {
        SimCore again; assert(again.load_json(whole) && again.docked() && std::abs(again.solar_readout().generation_w - sun - stern_fan_peak_w) < 1e-6);
    }
    // Let go, and the fans are the stern's own again. Coming back is the same as before.
    assert(s.undock() && !s.latched() && std::abs(s.solar_readout().generation_w - sun) < 1e-6);
    assert(s.advance_ticks(20000000) && !s.latched() && stern_gap_m(*s.free_flight()) > 1.0);
    assert(s.start_docking());
    for (int i = 0; i < 90 && !s.docked(); ++i) assert(s.advance_ticks(1000000));
    assert(s.docked() && s.stern_gas_kg() == 0.0);

    // Forged: gas from nowhere, a launch without its tank, one that has not happened yet, a probe
    // inside the stern, latches that hold nothing, a scheme nobody made.
    for (int k = 0; k < 6; ++k) {
        auto f = deserialize_save_game(whole); auto& p = f.probes[0]; auto& q = *p.orbit;
        if (k == 0) q.flight.gas_kg += 5.0;
        if (k == 1) p.salvage.parts.erase("launch-tank");
        if (k == 2) q.launch_tick += 3600000000000;
        if (k == 3) q.latched = false;
        if (k == 4) q.flight.position_m[2] += 3.0;
        std::string j = serialize_save_game(f);
        if (k == 5) j.replace(j.find("flight-assist"), 13, "teleport-mode");
        SimCore bad; if (bad.load_json(j)) {std::fprintf(stderr, "DOCKING forged %d was accepted\n", k); std::abort();}
    }
    std::printf("DOCKING_NATIVE_PASS joined after %d s, %.0f kg of gas on board\n", seconds, before);
    return whole;
}
