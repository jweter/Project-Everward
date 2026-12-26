#pragma once
// Factory Mk I on a game whose main engine is mended (docs/FACTORY_MK1.md).
#include "freight_check.hpp"

inline std::string check_factory(const std::string& mended) {
    using namespace everward::binding; using namespace everward::simulation;
    const auto twice = [](const std::string& json) {SimCore again; assert(again.load_json(json)); assert(again.save_json() == json);};
    const auto run = [](SimCore& s, auto done, int most) {int n = 0; while (!done() && n < most) {assert(s.advance_ticks(20000000)); ++n;} assert(done());};
    SimCore s; assert(s.load_json(mended));
    s.keep_station(true);
    assert(!s.make_blocker("factory").empty() && !s.set_factory_working(true) && !s.order_factory("digger", -1, 1));
    assert(s.order_freight(0, 3));
    run(s, [&] {return s.make_blocker("factory").empty();}, 4000);
    assert(s.make_at_dock("factory")); twice(s.save_json());
    run(s, [&] {return s.works().factory.built;}, 100);
    assert(s.order_factory("digger", -1, 3) && s.order_factory("survey", -1, 2) && s.order_factory("freighter", 3, 2) && s.order_factory("freighter", 0, 2) && !s.order_factory("freighter", 2, 5));
    assert(s.set_factory_working(true) && !s.order_freight(0, -1));
    const double begun = s.orbit_seconds();
    std::string half;
    run(s, [&] {if (half.empty() && s.works().freighters.size() == 2) half = s.save_json(); return factory_missing(s.works()).what.empty() && s.works().making.empty();}, 8000);
    const double took = s.orbit_seconds() - begun;
    assert(s.works().diggers == 3 && s.works().probes.size() == 2 && s.works().freighters.size() == 4 && !half.empty());
    twice(half); const std::string whole = s.save_json(); twice(whole);
    // The same way on from a save, in one step and in many.
    SimCore a, b; assert(a.load_json(half) && b.load_json(half));
    assert(a.advance_ticks(600000000)); for (int i = 0; i < 600; ++i) assert(b.advance_ticks(1000000));
    assert(a.save_json() == b.save_json());
    // Forged: a hall nobody had the metal for, a list for a place nobody has seen, more ships than berths.
    // Store rooms: a store beyond the first room is only believed when they stand.
    assert(s.order_factory("silo", -1, 1)); run(s, [&] {return s.works().silos == 1;}, 4000);
    run(s, [&] {return s.dock().gas_kg > dock_gas_room_kg + 1.0;}, 8000); twice(s.save_json());
    {auto f = deserialize_save_game(s.save_json()); f.probes[0].orbit->works.silos = 0; SimCore bad; assert(!bad.load_json(serialize_save_game(f)));}
    for (int k = 0; k < 3; ++k) {
        auto f = deserialize_save_game(whole); auto& w = f.probes[0].orbit->works;
        if (k == 0) w.trips[3] = 1;
        if (k == 1) w.factory.routes[0] = 7;
        if (k == 2) w.freighters.resize(9);
        SimCore bad; if (bad.load_json(serialize_save_game(f))) {std::fprintf(stderr, "FACTORY forged %d was accepted\n", k); std::abort();}
    }
    std::printf("FACTORY_NATIVE_PASS nine machines, seven of them new, in %.1f h by themselves\n", took / 3600.0);
    return whole;
}
