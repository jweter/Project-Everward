#pragma once
// Station Modules Mk I through the whole core (docs/STATION_MODULES_MK1.md): made, flown in by hand
// or by the tug alone, saved at every stage, and refused when forged.
#include "control_center_check.hpp"

// A great ship: its heart, twelve sections, the way home, and saves that cannot be (docs/GREAT_SHIPS_MK1.md).
// The star's light has to be on.
inline void check_great_ship(everward::binding::SimCore& s) {
    using namespace everward::binding; using namespace everward::simulation;
    const auto twice = [](const std::string& json) {SimCore again; assert(again.load_json(json)); assert(again.save_json() == json);};
    const auto run = [](SimCore& c, auto done, int most) {int n = 0; while (!done() && n < most) {assert(c.advance_ticks(20000000)); ++n;} assert(done());};
    run(s, [&] {return s.make_blocker("heart").empty();}, 20000);
    assert(!s.send_heart("rings") && !s.ask_section(0, "engine") && s.make_at_dock("heart") && !s.make_at_dock("heart")); twice(s.save_json());
    run(s, [&] {return s.works().station.great.heart;}, 800); twice(s.save_json());
    assert(!s.make_blocker("heart").empty() && !s.send_heart("ball") && s.send_heart("rings") && !s.send_heart("rings") && s.make_blocker("heart").starts_with("Finish")); twice(s.save_json());
    const std::array<const char*, 12> plan{{"engine", "garden", "reactor", "engine", "cooler", "reactor", "cooler", "cooler", "foundry", "foundry", "guard", "hangar"}};
    for (int i = 0; i < 12; ++i) assert(s.ask_section(i, plan[static_cast<std::size_t>(i)]));
    assert(!s.ask_section(-1, "engine") && !s.ask_section(12, "engine") && !s.ask_section(0, "sail") && s.drop_section(11) && s.ask_section(11, "hangar") && !s.great_sets_out("Atlas")); twice(s.save_json());
    run(s, [&] {const auto& g = s.works().station.great.ships[0]; return g.done() == 2 && g.work > 0.3;}, 4000);
    const std::string part = s.save_json(); twice(part);
    {   // The rest is more of the same: put in place, all but the end of the last one.
        auto g = deserialize_save_game(part); auto& it = g.probes[0].orbit->works.station.great.ships[0];
        while (it.orders.size() > 1) {it.built[static_cast<std::size_t>(it.orders[0].at)] = it.orders[0].kind; it.orders.erase(it.orders.begin());}
        it.work = 0.9; assert(s.load_json(serialize_save_game(g))); s.keep_station(true);
    }
    run(s, [&] {return s.works().station.great.ships[0].done() == 12;}, 4000);
    assert(!s.great_sets_out("") && s.great_sets_out("Atlas") && !s.great_sets_out("Atlas")); twice(s.save_json());
    run(s, [&] {return s.works().station.great.ships[0].home();}, 800); twice(s.save_json());
    assert(s.works().station.light_gain(2) > 1.0 + s.works().station.swarm.gain() + 0.06);
    for (int k = 0; k < 11; ++k) {
        auto g = deserialize_save_game(part); auto& w = g.probes[0].orbit->works; auto& y = w.station.great; auto& it = y.ships[0];
        if (k == 0) it.work = 1.5;
        if (k == 1) it.orders.push_back(it.orders[0]);
        if (k == 2) {it.name = "Atlas"; it.home_s = 1.0;}      // with open sections
        if (k == 3) y.heart = true;                            // two at once
        if (k == 4) y.ships.push_back(it);
        if (k == 5) it.way_s = 5.0;                            // built before it was there
        if (k == 6) w.station.swarm.yards[0].mirrors_kg = 0.0; // without the light
        if (k == 7) it.name = "Atlas";
        if (k == 8) {w.making = "heart"; w.make_s = 1.0;}
        if (k == 9) it.visited = true;                         // by nobody: it is not home
        if (k == 10) it.landed = true;
        SimCore bad;
        if (bad.load_json(serialize_save_game(g))) {std::fprintf(stderr, "GREAT forged %d was accepted\n", k); std::abort();}
    }
    for (int k = 0; k < 4; ++k) {      // at home, and nobody was ever aboard
        auto g = deserialize_save_game(s.save_json()); auto& o = *g.probes[0].orbit; auto& y = o.works.station.great;
        if (k == 0) y.away = 0;
        if (k == 1) {y.ships[0].visited = y.ships[0].landed = true; y.away = 0;}      // away, and the player is at home
        if (k == 2) y.ships[0].sailed = true;
        if (k == 3) y.away = 2;
        SimCore bad;
        if (bad.load_json(serialize_save_game(g))) {std::fprintf(stderr, "GREAT voyage forged %d was accepted\n", k); std::abort();}
    }
}

inline void check_station(const std::string& mended) {
    using namespace everward::binding; using namespace everward::simulation;
    const auto twice = [](const std::string& json) {SimCore again; assert(again.load_json(json)); assert(again.save_json() == json);};
    const auto run = [](SimCore& s, auto done, int most) {int n = 0; while (!done() && n < most) {assert(s.advance_ticks(20000000)); ++n;} assert(done());};
    SimCore s; assert(s.load_json(mended));
    s.keep_station(true);
    assert(!s.fly_tug() && !s.send_tug() && !s.steer_tug(1, 0, 0));
    run(s, [&] {return s.make_blocker("center").empty();}, 4000);
    assert(!s.make_at_dock("foundry") && s.make_at_dock("center")); run(s, [&] {return s.works().center.level == 1;}, 200);
    if (s.works().heavy_kg() < module_heavy_kg) assert(s.order_freight(0, 3));   // from the iron splinter
    run(s, [&] {return s.make_blocker("foundry").empty();}, 8000);
    assert(s.make_at_dock("foundry")); twice(s.save_json());
    run(s, [&] {return s.works().station.adrift == 0;}, 200);
    const std::string adrift = s.save_json(); twice(adrift);
    // By hand: over the place first, then gently in.
    assert(s.fly_tug());
    const auto toward = [](double at, double v, double aim) {const double want = std::clamp((aim - at) * 0.15, -0.6, 0.6); return want > v + 0.03 ? 1 : want < v - 0.03 ? -1 : 0;};
    int n = 0;
    for (; s.tug() && n < 20000; ++n) {
        const auto& t = *s.tug();
        const bool over = t.off_m() < 0.3;
        s.steer_tug(toward(t.at_m[0], t.velocity_mps[0], 0.0), toward(t.at_m[1], t.velocity_mps[1], 0.0), over ? (t.velocity_mps[2] > -0.28 ? -1 : 0) : 0);
        assert(s.advance_ticks(50000));
    }
    assert(s.works().station.modules == std::vector<int>{0} && s.works().station.adrift == -1);
    const double flown = n * 0.05;
    run(s, [&] {return s.works().station.foundry_kg > 0.01;}, 400); twice(s.save_json());
    // The tug alone comes to the same, later; a load lets go of its controls.
    SimCore b; assert(b.load_json(adrift)); b.keep_station(true);
    assert(b.fly_tug() && b.advance_ticks(4000000) && b.load_json(b.save_json()) && !b.tug());
    b.keep_station(true); assert(b.send_tug() && !b.send_tug()); assert(b.advance_ticks(100000000)); twice(b.save_json());
    run(b, [&] {return b.works().station.modules.size() == 1;}, 100);
    // A sun station: its mirrors are made, save at every stage, and their light goes where it is sent.
    assert(!s.spin_collectors(true) && !s.send_light("dig"));
    run(s, [&] {return s.make_blocker("center").empty();}, 8000); assert(s.make_at_dock("center")); run(s, [&] {return s.works().center.level == 2;}, 400);
    run(s, [&] {return s.make_blocker("receiver").empty();}, 8000); assert(s.make_at_dock("receiver")); run(s, [&] {return s.works().station.adrift == 4;}, 400);
    assert(s.send_tug()); run(s, [&] {return s.works().station.count(4) == 1;}, 200);
    assert(s.spin_collectors(true) && !s.send_light("moon") && s.send_light("build")); twice(s.save_json());
    run(s, [&] {return s.works().station.spin_s > 0.0;}, 8000); twice(s.save_json());
    run(s, [&] {return s.works().station.collectors == 2;}, 8000); twice(s.save_json());
    const double dug = s.dig_now().kgps; assert(s.send_light("dig") && std::abs(s.dig_now().kgps / dug - 1.0 - 2.0 * collector_gain) < 1e-9);
    const std::string whole = s.save_json();
    // A seed for the sun: the first stone, all of it, and the next that its light can push to.
    assert(s.make_blocker("seed").starts_with("Level 3") && !s.send_seed("pebble"));
    run(s, [&] {return s.works().station.collectors == collectors_each;}, 8000); s.spin_collectors(false);
    run(s, [&] {return s.make_blocker("center").empty();}, 20000); assert(s.make_at_dock("center")); run(s, [&] {return s.works().center.level == 3;}, 800);
    run(s, [&] {return s.make_blocker("seed").empty();}, 20000); assert(s.make_at_dock("seed")); twice(s.save_json());
    run(s, [&] {return s.works().station.swarm.seed;}, 400); twice(s.save_json());
    assert(!s.make_blocker("seed").empty() && !s.send_seed("moon") && !s.send_seed("cinder") && s.send_seed("pebble") && !s.send_seed("pebble")); twice(s.save_json());
    run(s, [&] {return s.works().station.swarm.yards[0].yards_kg > 50.0 * yard_kg;}, 400); twice(s.save_json());
    assert(s.order_yards("pebble", false) && !s.order_yards("cinder", false)); run(s, [&] {return s.works().station.swarm.yards[0].mirrors_kg > 1e6;}, 400);
    const std::string half = s.save_json(); twice(half);
    assert(s.order_yards("pebble", true)); run(s, [&] {return s.works().station.swarm.yards[0].done();}, 4000);
    assert(!s.order_yards("pebble", true) && s.works().station.swarm.share() > 3e-11 && s.works().station.light_gain(2) > 1.2); twice(s.save_json());
    // The build list, its order, and lists that cannot be (docs/BUILD_LIST_MK1.md).
    {
        SimCore l; assert(l.load_json(half)); l.keep_station(true);
        assert(!l.list_build("castle") && l.list_build("center") && l.list_build("seed") && l.list_sooner(1) && !l.list_sooner(2) && !l.list_drop(5) && l.list_work(true)); twice(l.save_json());
        run(l, [&] {return l.works().station.swarm.seed;}, 20000);
        assert(l.works().list.what == std::vector<std::string>{"center"}); twice(l.save_json());
        for (int k = 0; k < 3; ++k) {
            auto g = deserialize_save_game(l.save_json()); auto& w = g.probes[0].orbit->works;
            if (k == 0) w.list.what.assign(build_list_most + 1, "center");
            if (k == 1) w.list.what = {"castle"};
            if (k == 2) w.list.what = {"engine"};
            SimCore bad; assert(!bad.load_json(serialize_save_game(g)));
        }
    }
    for (int k = 0; k < 7; ++k) {
        auto g = deserialize_save_game(half); auto& w = g.probes[0].orbit->works; auto& y = w.station.swarm.yards;
        if (k == 0) y[0].mirrors_kg = 1e12;
        if (k == 1) y[0].yards_kg = 0.0;
        if (k == 2) y.push_back({2, 0.0});      // without the light to push it
        if (k == 3) y.push_back(y[0]);
        if (k == 4) y.push_back({1, 0.0, 1e11, 0.0});   // it had no time for that
        if (k == 5) w.station.collectors = 3;
        if (k == 6) {w.station.swarm.seed = true; w.making = "seed";}   // two at once
        SimCore bad;
        if (bad.load_json(serialize_save_game(g))) {std::fprintf(stderr, "SWARM forged %d was accepted\n", k); std::abort();}
    }
    for (int k = 0; k < 5; ++k) {
        auto g = deserialize_save_game(whole); auto& t = g.probes[0].orbit->works.station;
        if (k == 0) t.modules = {0, 4, 4};
        if (k == 1) t.foundry_kg = 5000.0;
        if (k == 2) t.adrift = 1;
        if (k == 3) t.collectors = 13;
        if (k == 4) t.spin_s = collector_make_s;
        SimCore bad;
        if (bad.load_json(serialize_save_game(g))) {std::fprintf(stderr, "STATION forged %d was accepted\n", k); std::abort();}
    }
    check_great_ship(s);
    std::printf("STATION_NATIVE_PASS flown in by hand in %.0f s\n", flown);
}
