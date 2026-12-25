#pragma once
// Space Dock Mk I on a game that flew to the rock (docs/SPACE_DOCK_MK1.md).
#include "whole_flight_check.hpp"

inline std::string check_space_dock(const std::string& there) {
    using namespace everward::binding; using namespace everward::simulation;
    const auto twice = [](const std::string& json) {SimCore again; assert(again.load_json(json)); assert(again.save_json() == json);};
    SimCore s; assert(s.load_json(there));
    // Without iron there is no builder.
    assert(!s.order_dock(true) && s.dock_build_blocker().find("40 kg") != std::string::npos);
    // One team: the hauler brings, the builder builds, and both go on until it stands.
    assert(s.send_hauler("rock", true));
    int n = 0;
    while (!s.order_dock(true) && n < 2000) {assert(s.advance_ticks(1000000)); ++n;}
    assert(s.dock().working && s.ship_held());
    FlightCommand c; c.push[0] = 1.0; s.set_flight_command(c);
    std::string printing, welding;
    double least = s.iron_kg();
    const double begun = s.orbit_seconds();
    n = 0;
    while (!s.dock().done() && n < 20000) {
        assert(s.advance_ticks(1000000)); ++n;
        least = std::min(least, s.iron_kg());
        if (printing.empty() && s.dock().print_s > 90.0) printing = s.save_json();
        if (welding.empty() && s.dock().pieces == 3 && s.dock().piece_s > 100.0) welding = s.save_json();
    }
    assert(s.dock().done() && least >= -1e-9 && !printing.empty() && !welding.empty());
    const double took = s.orbit_seconds() - begun;
    s.recall_hauler(); s.set_flight_command({});
    n = 0; while (s.ship_held() && n < 5000) {assert(s.advance_ticks(1000000)); ++n;}
    assert(!s.ship_held() && !s.order_dock(true));
    for (const auto& json : {printing, welding, s.save_json()}) twice(json);
    // A builder loaded half-way through a piece finishes that piece.
    SimCore half; assert(half.load_json(welding));
    assert(half.advance_ticks(static_cast<std::int64_t>(dock_piece_s) * 1000000) && half.dock().pieces >= 4);
    // Beside the dock its iron and gas come over by themselves; out of reach it keeps them.
    const double iron = s.iron_kg();
    assert(s.advance_ticks(600000000) && s.iron_kg() > iron + 35.0 && s.dock().iron_kg < 1.0);
    twice(s.save_json());
    const std::string stands = s.save_json();
    // Fly off backwards, and it goes on without us.
    FlightCommand away; away.push[0] = -1.0; s.set_flight_command(away);
    assert(s.advance_ticks(25000000)); s.set_flight_command({}); assert(s.advance_ticks(300000000));
    assert(!s.beside_rock() && s.dock().iron_kg > 10.0 && s.dock().gas_kg > 10.0);
    twice(s.save_json());
    // Forged: a dock from too little iron, one that dug before it stood, one with stores from nowhere, a ship in a beam.
    for (int k = 0; k < 4; ++k) {
        auto f = deserialize_save_game(k == 1 ? welding : stands); auto& o = *f.probes[0].orbit;
        if (k == 0) {o.hauler.rock_kg = 100.0; o.dock.given_iron_kg = 0.0;}
        if (k == 1) o.dock.iron_kg = 5.0;
        if (k == 2) o.dock.given_iron_kg += 550000.0;
        if (k == 3) {const auto d = dock_frame(); for (std::size_t i = 0; i < 3; ++i) o.ship->position_m[i] = d.base[i] + d.up[i] * 4.0;}
        SimCore bad; if (bad.load_json(serialize_save_game(f))) {std::fprintf(stderr, "DOCK forged %d was accepted\n", k); std::abort();}
    }
    std::printf("SPACE_DOCK_NATIVE_PASS built in %.0f min, %lld loads of rock\n", took / 60.0, static_cast<long long>(s.hauler().trips));
    return stands;
}
