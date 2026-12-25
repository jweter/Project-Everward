#pragma once
// First Successor Mk I on a game whose main engine is mended (docs/FIRST_SUCCESSOR_MK1.md).
#include "freight_check.hpp"

inline std::string check_successor(const std::string& mended) {
    using namespace everward::binding; using namespace everward::simulation;
    const auto twice = [](const std::string& json) {SimCore again; assert(again.load_json(json)); assert(again.save_json() == json);};
    const auto run = [](SimCore& s, auto done, int most) {int n = 0; while (!done() && n < most) {assert(s.advance_ticks(20000000)); ++n;} assert(done());};
    SimCore s; assert(s.load_json(mended));
    s.keep_station(true);
    assert(!s.wake_successor() && !s.release_successor() && !s.design_successor("eye", "look", " "));
    assert(s.design_successor("eye", "look", "Ada") && !s.design_successor("hold", "look", "Eve"));
    twice(s.save_json());
    assert(!s.successor_waits_for().empty() && s.order_freight(0, 3));   // no heavy metal is left
    run(s, [&] {return s.works().child.piece_s > 0.0;}, 4000);
    const std::string begun = s.save_json(); twice(begun);
    run(s, [&] {return s.works().child.whole();}, 8000);
    assert(!s.release_successor() && s.iron_kg() > -1e-6);
    run(s, [&] {return s.wake_blocker().empty();}, 4000);
    const double tank = s.ship()->gas_kg;
    assert(s.wake_successor() && !s.wake_successor() && s.ship()->gas_kg <= tank && s.ship()->gas_kg >= works_leave_gas_kg - 1e-6);
    twice(s.save_json());
    assert(s.release_successor());
    run(s, [&] {return s.works().child.gone_s > 100.0;}, 100);
    const std::string gone = s.save_json(); twice(gone);
    // The same way on from a save, in one step and in many.
    SimCore a, b; assert(a.load_json(begun) && b.load_json(begun));
    assert(a.advance_ticks(600000000)); for (int i = 0; i < 600; ++i) assert(b.advance_ticks(1000000));
    assert(a.save_json() == b.save_json());
    // Forged: older than its dock, made of metal nobody fetched, awake in part, nameless.
    for (int k = 0; k < 4; ++k) {
        auto f = deserialize_save_game(gone); auto& c = f.probes[0].orbit->works.child;
        if (k == 0) c.gone_s = 1e9;
        if (k == 1) f.probes[0].orbit->works.trips[3] = 1;
        if (k == 2) c.pieces = 4;
        if (k == 3) c.name = "";
        SimCore bad; if (bad.load_json(serialize_save_game(f))) {std::fprintf(stderr, "SUCCESSOR forged %d was accepted\n", k); std::abort();}
    }
    std::printf("SUCCESSOR_NATIVE_PASS from the design to its leaving: %.1f h\n", (s.orbit_seconds() - [&] {SimCore m; m.load_json(mended); return m.orbit_seconds();}()) / 3600.0);
    return gone;
}
