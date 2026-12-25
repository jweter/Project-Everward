#pragma once
// Freight Mk I on a game whose survey is done (docs/FREIGHT_MK1.md): freighters, and the main engine mended.
#include "dock_works_check.hpp"

inline std::string check_freight(const std::string& seen) {
    using namespace everward::binding; using namespace everward::simulation;
    const auto twice = [](const std::string& json) {SimCore again; assert(again.load_json(json)); assert(again.save_json() == json);};
    const auto run = [](SimCore& s, auto done, int most) {int n = 0; while (!done() && n < most) {assert(s.advance_ticks(20000000)); ++n;} assert(done());};
    SimCore s; assert(s.load_json(seen));
    s.keep_station(true);
    assert(!s.order_freight(0, 3) && !s.make_blocker("engine").empty());
    run(s, [&] {return s.make_blocker("freighter").empty();}, 2000);
    assert(s.make_at_dock("freighter")); twice(s.save_json());
    run(s, [&] {return s.works().freighters.size() == 1;}, 100);
    assert(s.order_freight(0, 3) && !s.order_freight(1, 3) && !s.order_freight(0, 4) && !s.order_freight(-1, 3));
    // The dock keeps back the fuel for the trip, though the probe beside it has room for all of it.
    run(s, [&] {return s.works().freighters[0].leg == FreightLeg::out;}, 200);
    const double begun = s.orbit_seconds();
    std::string away;
    run(s, [&] {if (s.works().freighters[0].leg == FreightLeg::dig && away.empty()) away = s.save_json(); return s.works().trips[3] == 1;}, 2000);
    const double took = s.orbit_seconds() - begun;
    assert(!away.empty() && std::abs(took - freight_trip_s(3)) < 45.0 && std::abs(s.works().heavy_kg() - 36.0) < 1e-9);
    twice(away); twice(s.save_json());
    assert(s.order_freight(0, -1));
    run(s, [&] {return s.make_blocker("engine").empty();}, 2000);
    assert(s.make_at_dock("engine") && s.works().heavy_kg() == 0.0);
    twice(s.save_json());
    run(s, [&] {return s.works().engine;}, 100);
    const std::string mended = s.save_json(); twice(mended);
    // A short push, before it can reach the dock. A metre a second costs less gas than it did.
    const auto burn = [](const std::string& json) {
        SimCore c; assert(c.load_json(json)); c.keep_station(false); c.recall_hauler();
        for (int n = 0; n < 100 && c.ship_held(); ++n) assert(c.advance_ticks(20000000));
        assert(!c.ship_held());
        const auto v0 = c.ship()->velocity_mps;
        FlightCommand go; go.push = {1.0, 0.0, 0.0}; c.set_flight_command(go);
        assert(c.advance_ticks(200000));
        const auto v = c.ship()->velocity_mps;
        return std::array<double, 2>{std::hypot(v[0] - v0[0], v[1] - v0[1], v[2] - v0[2]), 0.2 * c.flight_gas_kgps()};
    };
    const auto cold = burn(seen), lit = burn(mended);
    assert(lit[0] > 3.0 * cold[0] && lit[1] / lit[0] < 0.85 * cold[1] / cold[0]);
    // The same way on from a save.
    SimCore a, b; assert(a.load_json(away) && b.load_json(away));
    assert(a.advance_ticks(600000000)); for (int i = 0; i < 600; ++i) assert(b.advance_ticks(1000000));
    assert(a.save_json() == b.save_json());
    // Forged: loads nobody had time to fetch, an engine out of nothing, a freighter to an unseen place.
    for (int k = 0; k < 4; ++k) {
        auto f = deserialize_save_game(mended); auto& w = f.probes[0].orbit->works;
        if (k == 0) w.trips[3] = 400;
        if (k == 1) w.trips[3] = 0;
        if (k == 2) w.seen[3] = false;
        if (k == 3) w.paid_iron_kg = 0.0, f.probes[0].orbit->dock.given_iron_kg = 1e6;
        SimCore bad; if (bad.load_json(serialize_save_game(f))) {std::fprintf(stderr, "FREIGHT forged %d was accepted\n", k); std::abort();}
    }
    std::printf("FREIGHT_NATIVE_PASS one load in %.1f h, a push of a fifth of a second: %.2f m/s, then %.2f m/s\n", took / 3600.0, cold[0], lit[0]);
    return mended;
}
