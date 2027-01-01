#pragma once
// Control Center Mk I through the whole core (docs/CONTROL_CENTER_MK1.md): built, studied, saved,
// and what it is good for still believed after a load. Starts from a game whose engine is mended.
#include "factory_check.hpp"

inline void check_control_center(const std::string& mended) {
    using namespace everward::binding; using namespace everward::simulation;
    const auto twice = [](const std::string& json) {SimCore again; assert(again.load_json(json)); assert(again.save_json() == json);};
    const auto run = [](SimCore& s, auto done, int most) {int n = 0; while (!done() && n < most) {assert(s.advance_ticks(20000000)); ++n;} assert(done());};
    SimCore s; assert(s.load_json(mended));
    s.keep_station(true);
    assert(!s.study_program("dig") && !s.keep_studying(true) && s.works().center.level == 0);
    run(s, [&] {return s.make_blocker("center").empty();}, 4000);
    assert(s.make_at_dock("center")); twice(s.save_json());
    run(s, [&] {return s.works().center.level == 1;}, 500); twice(s.save_json());
    assert(!s.study_program("castle"));
    const double before = s.dig_now().kgps;
    run(s, [&] {return s.program_blocker(0).empty();}, 4000);
    assert(s.study_program("dig") && !s.study_program("build"));
    assert(s.advance_ticks(100000000)); const std::string half = s.save_json(); twice(half);
    // The same way on from a save, in one step and in many.
    SimCore a, b; assert(a.load_json(half) && b.load_json(half));
    assert(a.advance_ticks(600000000)); for (int i = 0; i < 600; ++i) assert(b.advance_ticks(1000000));
    assert(a.save_json() == b.save_json());
    run(s, [&] {return s.works().center.done[0] == 1;}, 300);
    assert(std::abs(s.dig_now().kgps - before * (1.0 + program_dig_gain)) < 1e-9);
    run(s, [&] {return s.program_blocker(3).empty();}, 4000);
    assert(s.study_program("stores"));
    // Saved on every step about the end of it, so that the room in the stores is never in doubt.
    int saved = 0;
    while (s.works().center.done[3] == 0) {
        const bool near_end = s.works().center.study_s > program_study_s - 1.5;
        assert(s.advance_ticks(near_end ? 20000 : 1000000));
        if (near_end && ++saved % 10 == 0) twice(s.save_json());
    }
    const std::string whole = s.save_json(); twice(whole);
    assert(s.dock().iron_room_kg() == dock_iron_room_kg + program_store_iron_kg);
    run(s, [&] {return s.make_blocker("center").empty();}, 8000);
    assert(s.make_at_dock("center")); run(s, [&] {return s.works().center.level == 2;}, 900);
    assert(s.keep_studying(true)); run(s, [&] {return s.works().center.done[1] == 1;}, 8000); twice(s.save_json());
    for (int k = 0; k < 4; ++k) {
        auto f = deserialize_save_game(whole); auto& c = f.probes[0].orbit->works.center;
        if (k == 0) {c.level = 20; f.probes[0].orbit->works.hauled_heavy_kg = 1e6;}   // nobody ever had that much iron
        if (k == 1) c.level = 9;
        if (k == 2) {c.done[3] = 0; f.probes[0].orbit->dock.iron_kg = 700.0;}   // more than there is room for
        if (k == 3) {c.study = 1; c.study_s = -4.0;}
        SimCore bad;
        if (bad.load_json(serialize_save_game(f))) {std::fprintf(stderr, "CONTROL CENTER forged %d was accepted\n", k); std::abort();}
    }
    std::puts("CONTROL_CENTER_NATIVE_PASS");
}
