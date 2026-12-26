#pragma once
// Far Family Mk I on a game whose first child has just left (docs/FAR_FAMILY_MK1.md).
#include "successor_check.hpp"

inline void check_family(const std::string& gone) {
    using namespace everward::simulation;
    using everward::binding::SimCore;
    const auto twice = [](const std::string& json) {SimCore again; assert(again.load_json(json)); assert(again.save_json() == json);};
    const auto run = [](SimCore& s, auto done, int most) {int n = 0; bool ok = false; while (!(ok = done()) && n < most) {assert(s.advance_ticks(20000000)); ++n;} assert(ok);};
    // A game saved before anybody wrote home: whoever is gone sets out when it is loaded.
    {
        auto f = deserialize_save_game(gone);
        assert(f.probes[0].orbit->works.family.children.size() == 1);
        f.probes[0].orbit->works.family = {}; f.probes[0].orbit->works.designs.clear(); f.probes[0].orbit->works.child.version = 0;
        SimCore s; assert(s.load_json(serialize_save_game(f)) && s.works().family.children.size() == 1 && s.works().family.children[0].name == "Ada");
        assert(s.works().child.version == 2 && s.works().family.children[0].version == 2 && s.works().designs[0].name.empty());
        twice(s.save_json());
    }
    // One that carries, told to build: it settles, and its parcels come into the stores of the dock.
    auto f = deserialize_save_game(gone);
    auto& w = f.probes[0].orbit->works;
    for (auto* better : {&w.child.better, &w.family.children[0].better}) *better = "hold";
    w.designs[0].better = "hold";
    for (auto* task : {&w.child.task, &w.family.children[0].task}) *task = "dock";
    SimCore s; assert(s.load_json(serialize_save_game(f)));
    const double from = s.orbit_seconds();
    run(s, [&] {return s.make_at_dock("ear");}, 4000);
    twice(s.save_json());
    run(s, [&] {return s.works().family.ear && s.works().family.letters.size() > 0 && s.works().family.letters[0].heard();}, 4000);
    assert(!s.make_at_dock("ear") && s.read_letter(0) && !s.read_letter(50) && s.tell_child(0, "through") == "decided");
    twice(s.save_json());
    run(s, [&] {return s.works().family.parcels >= 2;}, 8000);
    const std::string rich = s.save_json(); twice(rich);
    assert(s.works().family.got_iron_kg > 0.0 && s.dock().gas_kg >= 0.0);
    // The same way on from a save, in one step and in many.
    SimCore a, b; assert(a.load_json(rich) && b.load_json(rich));
    assert(a.advance_ticks(600000000)); for (int i = 0; i < 600; ++i) assert(b.advance_ticks(1000000));
    assert(a.save_json() == b.save_json());
    // The ring is free, and the next one can be designed; not under a name that is taken.
    assert(!s.design_successor("engine", "look", "Ada") && s.design_successor("engine", "look", "Eve", "Far Horizon"));
    assert(s.works().child.version == 3 && s.works().designs[1].from == 1);
    twice(s.save_json());
    for (int k = 0; k < 7; ++k) {
        auto bad = deserialize_save_game(rich); auto& g = bad.probes[0].orbit->works.family;
        if (k == 0) g.clock_s = 1e9;
        if (k == 1) g.children[0].name = "";
        if (k == 2) g.got_iron_kg = 1e6;
        if (k == 3) g.children[0].better = "wings";
        auto& all = bad.probes[0].orbit->works.designs;
        if (k == 4) all[0].from = 2;
        if (k == 5) g.children[0].version = 9;
        if (k == 6) all.push_back({"no/name", "eye", 1});
        SimCore c; if (c.load_json(serialize_save_game(bad))) {std::fprintf(stderr, "FAMILY forged %d was accepted\n", k); std::abort();}
    }
    std::printf("FAMILY_NATIVE_PASS two parcels after %.1f h, %d letters\n", (s.orbit_seconds() - from) / 3600.0, static_cast<int>(s.works().family.letters.size()));
}
