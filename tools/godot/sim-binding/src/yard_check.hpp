#pragma once
// Shipyard Mk I on a game whose factory hall stands (docs/SHIPYARD_MK1.md).
#include "factory_check.hpp"

inline void check_yard(const std::string& hall) {
    using namespace everward::binding; using namespace everward::simulation;
    const auto twice = [](const std::string& json) {SimCore again; assert(again.load_json(json)); assert(again.save_json() == json);};
    const auto run = [](SimCore& s, auto done, int most) {int n = 0; while (!done() && n < most) {assert(s.advance_ticks(20000000)); ++n;} assert(done());};
    SimCore s; assert(s.load_json(hall)); s.keep_station(true);
    assert(!s.order_yard("spine") && !s.order_yard("castle") && !s.name_yard_ship("Anvil") && s.order_yard("bot"));
    twice(s.save_json());                                       // an order that still waits
    run(s, [&] {return s.works().yard.making == yard_bot;}, 8000);
    s.advance_ticks(300000000); const std::string half = s.save_json(); twice(half);
    run(s, [&] {return s.works().yard.bot;}, 200);
    assert(s.name_yard_ship("Anvil") && s.order_yard("spine") && !s.order_yard("engine"));
    run(s, [&] {return s.works().yard.has(yard_spine);}, 20000);
    assert(s.order_yard("hold")); run(s, [&] {return s.works().yard.holds() == 1;}, 20000);
    assert(s.dock().holds == 1 && s.works().yard.name == "Anvil");
    const double begun = s.orbit_seconds();
    const std::string held = s.save_json(); twice(held);
    // The same way on from a save, in one step and in many.
    SimCore a, b; assert(a.load_json(half) && b.load_json(half));
    assert(a.advance_ticks(2400000000)); for (int i = 0; i < 2400; ++i) assert(b.advance_ticks(1000000));
    assert(a.save_json() == b.save_json() && a.works().yard.bot);
    for (int k = 0; k < 5; ++k) {
        auto f = deserialize_save_game(held); auto& y = f.probes[0].orbit->works.yard;
        if (k == 0) y.on[yard_spine] = false;                    // containers on nothing
        if (k == 1) y.on[yard_engine] = true;
        if (k == 2) y.on[yard_cooler] = y.on[yard_engine] = y.on[yard_refinery] = y.on[yard_port] = y.on[yard_starboard] = true;   // metal nobody had
        if (k == 3) y.bot = false;
        if (k == 4) y.name = std::string(200, 'x');
        SimCore bad; if (bad.load_json(serialize_save_game(f))) {std::fprintf(stderr, "YARD forged %d was accepted\n", k); std::abort();}
    }
    std::printf("YARD_NATIVE_PASS bot, spine and containers by %.1f h in orbit\n", begun / 3600.0);
}
