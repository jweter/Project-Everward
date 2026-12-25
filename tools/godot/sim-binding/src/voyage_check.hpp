#pragma once
// Voyage Mk I on a game whose main engine is mended (docs/VOYAGE_MK1.md).
#include "freight_check.hpp"

inline std::string check_voyage(const std::string& mended) {
    using namespace everward::binding; using namespace everward::simulation;
    const auto twice = [](const std::string& json) {SimCore again; assert(again.load_json(json)); assert(again.save_json() == json);};
    const auto run = [](SimCore& s, auto done, int most) {int n = 0; while (!done() && n < most) {assert(s.advance_ticks(20000000)); ++n;} assert(done());};
    SimCore s; assert(s.load_json(mended));
    assert(s.voyage().home() && !s.voyage().any() && mended.find("\"voyage\"") == std::string::npos);
    s.keep_station(true);
    run(s, [&] {return s.dock().gas_kg > 380.0;}, 4000);   // the dock fills the tank first, and itself after
    assert(!s.plot_voyage(-1, {0.0, 0.0, 1.0}) && !s.plot_voyage(7, {0.0, 0.0, 1.0}) && !s.plot_voyage(3, {0.0, 0.0, 0.0}) && !s.forget_voyage() && !s.call_relief());
    assert(s.plot_voyage(3, {0.0, 0.0, 2.0}) && s.voyage().plotted() && s.beside_rock());
    twice(s.save_json());
    assert(s.forget_voyage() && s.voyage().at == -1 && s.beside_rock() && !s.voyage().any());
    assert(s.plot_voyage(3, {0.0, 0.0, 2.0}));
    s.keep_station(false);
    // Turn to the road and burn, as a pilot would: the nose first, then the engine.
    const auto leave = [&](SimCore& c) {
        for (int i = 0; i < 60 * 600 && !c.voyage().under_way(); ++i) {
            const auto& f = *c.ship(); const auto& r = c.voyage().road;
            const auto to = flight_to_body(f.attitude, r);
            FlightCommand cmd;
            const double yaw = std::atan2(to[1], to[0]), tip = -std::atan2(to[2], std::hypot(to[0], to[1]));
            cmd.turn[2] = std::clamp(2.0 * yaw - 6.0 * f.rate_rps[2], -1.0, 1.0); cmd.turn[1] = std::clamp(2.0 * tip - 6.0 * f.rate_rps[1], -1.0, 1.0);
            if (to[0] > 0.995) cmd.push[0] = 1.0;
            c.set_flight_command(cmd);
            assert(c.advance_ticks(16667));
        }
        assert(c.voyage().under_way());
    };
    const double tank = s.ship()->gas_kg, home_gas = s.dock().gas_kg;
    leave(s);
    assert(s.ship_held() && !s.beside_rock() && !s.beside_ground() && !s.hauler_blocker("rock").empty() && !s.voyage_blocker(0).empty());
    const std::string on_way = s.save_json(); twice(on_way);
    // The same way from a save, in one step and in many. The dock works on without its ship.
    SimCore a, b; assert(a.load_json(on_way) && b.load_json(on_way));
    assert(a.advance_ticks(600000000)); for (int i = 0; i < 600; ++i) assert(b.advance_ticks(1000000));
    assert(a.save_json() == b.save_json() && a.dock().iron_kg + a.dock().gas_kg >= home_gas);
    run(s, [&] {return !s.voyage().under_way();}, 2000);
    assert(s.voyage().at == 3 && s.voyage().been[3] && !s.place_found() && flight_still(*s.ship()));
    const double way_kg = tank - s.ship()->gas_kg;
    assert(way_kg < voyage_need_kg(-1, 3, s.voyage_orbit_mps(), s.whole_dry_kg() + tank) * 0.6);
    // Up to the ground there.
    const auto close_in = [&](SimCore& c) {
        for (int i = 0; i < 60 * 1200 && !c.place_found(); ++i) {
            const auto& f = *c.ship(); const double gap = place_gap_m(f, c.voyage().at);
            std::array<double, 3> way{}; for (std::size_t k = 0; k < 3; ++k) way[k] = rock_centre_m[k] - f.position_m[k];
            const double n = std::hypot(way[0], way[1], way[2]), going = (f.velocity_mps[0] * way[0] + f.velocity_mps[1] * way[1] + f.velocity_mps[2] * way[2]) / n;
            FlightCommand cmd;
            if (gap < 14.0) cmd.brake = true; else cmd.push[0] = std::clamp((std::min(8.0, 0.06 * gap) - going) * 2.0, -1.0, 1.0);
            c.set_flight_command(cmd); assert(c.advance_ticks(16667));
        }
        assert(c.place_found());
    };
    close_in(s);
    s.set_flight_command({{}, {}, true});
    assert(s.beside_ground() && !s.beside_rock() && !s.dock_busy() && !s.hauler_blocker("gas").empty() && s.own_iron_kg() == 0.0);
    assert(s.hauler_blocker("rock").empty() && s.send_hauler("rock", false));
    const double iron = s.iron_kg(), heavy = s.works().heavy_kg();
    run(s, [&] {return !s.hauler().ordered && s.hauler().hold_kg <= 0.0;}, 2000);
    assert(std::abs(s.voyage().dug_kg[3] - hauler_hold_kg) < 1e-6 && std::abs(s.iron_kg() - iron - 0.71 * hauler_hold_kg) < 1e-6 && s.works().hauled_heavy_kg == 0.0);
    const std::string there = s.save_json(); twice(there);
    // Run dry out there: the dock sends gas after it.
    {
        SimCore dry; assert(dry.load_json(there)); assert(!dry.stranded() && !dry.call_relief());
        FlightCommand spin; spin.push[1] = 1.0;
        for (int i = 0; i < 60 * 9000 && !dry.stranded(); ++i) {spin.push[1] = (i / 1200) % 2 ? -1.0 : 1.0; dry.set_flight_command(spin); assert(dry.advance_ticks(16667));}
        assert(dry.stranded() && !dry.voyage_blocker(-1).empty() && dry.call_relief() && !dry.call_relief());
        dry.keep_station(true);
        twice(dry.save_json());
        run(dry, [&] {return dry.voyage().relief_s <= 0.0;}, 4000);
        assert(!dry.stranded() && dry.voyage_blocker(-1).empty());
        twice(dry.save_json());
    }
    // Home with it: the heavy metal is the dock's once the ship is beside it.
    assert(s.plot_voyage(-1, {-0.3, -0.9, 0.3}));
    leave(s);
    run(s, [&] {return !s.voyage().under_way();}, 2000);
    assert(s.voyage().home() && s.works().hauled_heavy_kg == 0.0 && !s.beside_rock());
    close_in(s);
    s.set_flight_command({{}, {}, true}); run(s, [&] {return s.beside_rock();}, 100);
    assert(s.advance_ticks(1000000));
    assert(std::abs(s.works().heavy_kg() - heavy - 0.09 * hauler_hold_kg) < 1e-6);
    const std::string home = s.save_json(); twice(home);
    // Forged: metal from nowhere, a place nobody went to, inside the ground there, away with the hauler out.
    for (int k = 0; k < 5; ++k) {
        auto f = deserialize_save_game(k == 2 || k == 3 ? there : k == 4 ? on_way : home); auto& o = *f.probes[0].orbit;
        if (k == 0) o.works.hauled_heavy_kg += 5.0;
        if (k == 1) o.voyage.dug_kg[2] = 50.0;
        if (k == 2) o.ship->position_m = rock_centre_m;
        if (k == 3) o.voyage.dug_kg[3] = 1e4;
        if (k == 4) o.hauler.ordered = true;
        SimCore bad; if (bad.load_json(serialize_save_game(f))) {std::fprintf(stderr, "VOYAGE forged %d was accepted\n", k); std::abort();}
    }
    std::printf("VOYAGE_NATIVE_PASS one way took %.0f kg of gas\n", way_kg);
    return there;
}
