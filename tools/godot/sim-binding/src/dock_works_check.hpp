#pragma once
// Dock Works Mk I on a game with a finished dock (docs/DOCK_WORKS_MK1.md).
#include "space_dock_check.hpp"

inline std::string check_dock_works(const std::string& stands) {
    using namespace everward::binding; using namespace everward::simulation;
    const auto twice = [](const std::string& json) {SimCore again; assert(again.load_json(json)); assert(again.save_json() == json);};
    const auto run = [](SimCore& s, auto done, int most) {int n = 0; while (!done() && n < most) {assert(s.advance_ticks(5000000)); ++n;} assert(done());};
    SimCore s; assert(s.load_json(stands));
    assert(!s.order_survey(true) && !s.order_digging("cheese") && s.order_digging("iron"));
    s.keep_station(true); assert(s.ship_held());
    // The first digger, out of the dock's iron and the probe's.
    run(s, [&] {return s.make_blocker("digger").empty();}, 2000);
    const double before = s.iron_kg() + s.dock().iron_kg;
    assert(s.make_at_dock("digger") && std::abs(before - 50.0 - s.iron_kg() - s.dock().iron_kg) < 1e-9);
    assert(!s.make_at_dock("survey") && s.works().making == "digger");
    assert(s.advance_ticks(100000000)); const std::string making = s.save_json(); twice(making);
    run(s, [&] {return s.works().diggers == 1;}, 100);
    // Twice the digging, and what it is told to dig for.
    const auto dug = [&](const char* what) {
        assert(s.order_digging(what));
        const double iron = s.iron_kg() + s.dock().iron_kg; assert(s.advance_ticks(100000000));
        return s.iron_kg() + s.dock().iron_kg - iron;
    };
    assert(std::abs(dug("iron") - 0.4 * 100.0 * 0.60) < 0.1 && std::abs(dug("ice") - 0.4 * 100.0 * 0.05) < 0.1);
    assert(s.order_digging("both"));
    // Two survey probes share what is left to see.
    for (std::size_t i = 1; i <= 2; ++i) {
        run(s, [&] {return s.make_blocker("survey").empty();}, 3000);
        const double gas = s.free_flight()->gas_kg + s.dock().gas_kg;
        assert(s.make_at_dock("survey") && std::abs(gas - 30.0 - s.free_flight()->gas_kg - s.dock().gas_kg) < 1e-6);
        twice(s.save_json());
        run(s, [&] {return s.works().probes.size() == i;}, 200);
    }
    assert(s.order_survey(true)); const double begun = s.orbit_seconds();
    std::string under_way;
    run(s, [&] {if (s.works().seen[0] && under_way.empty()) under_way = s.save_json(); return s.works().all_seen();}, 5000);
    const double took = s.orbit_seconds() - begun;
    assert(!under_way.empty() && s.ship_held()); s.keep_station(false); assert(!s.ship_held());
    const std::string seen = s.save_json(); twice(under_way); twice(seen);
    // The same way on from a save.
    SimCore a, b; assert(a.load_json(under_way) && b.load_json(under_way));
    assert(a.advance_ticks(600000000)); for (int i = 0; i < 600; ++i) assert(b.advance_ticks(1000000));
    assert(a.save_json() == b.save_json());
    // Forged: made for nothing, a fourth digger, a probe two places on, more gas in the tank than ever was, works without a dock.
    for (int k = 0; k < 5; ++k) {
        auto f = deserialize_save_game(seen); auto& o = *f.probes[0].orbit;
        if (k == 0) {o.works.paid_iron_kg = 0.0; o.dock.given_iron_kg = 1e6;}
        if (k == 1) o.works.diggers = 4;
        if (k == 2) o.works.probes[0].to = 0, o.works.probes[0].left_s = 10.0;
        if (k == 3) o.works.paid_gas_kg = 61.0;
        if (k == 4) o.dock.pieces = 7;
        SimCore bad; if (bad.load_json(serialize_save_game(f))) {std::fprintf(stderr, "WORKS forged %d was accepted\n", k); std::abort();}
    }
    std::printf("DOCK_WORKS_NATIVE_PASS all four seen by two in %.1f h\n", took / 3600.0);
    return seen;
}
