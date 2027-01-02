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
    // Drawings: kept, changed under a new name, refused, and saved with the rest.
    auto own = drawing_starts()[0]; own.name = "Heron";
    assert(s.keep_drawing(own, "") && !s.keep_drawing(own, "")); own.name = "Kite"; own.size = 0.7; own.form = "ring";
    assert(s.keep_drawing(own, "Heron") && s.works().yard.drawings.size() == 1 && s.works().yard.drawings[0].name == "Kite");
    {SimCore early; assert(early.load_json(hall) && !early.keep_drawing(own, ""));}
    const std::string drawn = s.save_json(); twice(drawn);
    for (int k = 0; k < 5; ++k) {
        auto f = deserialize_save_game(drawn); auto& all = f.probes[0].orbit->works.yard.drawings;
        if (k == 0) all.push_back(all[0]);
        if (k == 1) all[0].size = 50.0;
        if (k == 2) all[0].body[0] = "castle";
        if (k == 3) all[0].name = "<b>";
        if (k == 4) all[0].form = "knot";
        SimCore bad; if (bad.load_json(serialize_save_game(f))) {std::fprintf(stderr, "DRAWING forged %d was accepted\n", k); std::abort();}
    }
    assert(s.drop_drawing("Kite") && !s.drop_drawing("Kite") && s.works().yard.drawings.empty());
    // A ship of the player's own: laid down, called off, grown while metal comes, and saved on the way.
    {
        SimCore t; assert(t.load_json(held)); t.keep_station(true);
        auto dart = drawing_starts().back(); dart.name = "Dart";
        auto hollow = dart; hollow.name = "Hollow"; hollow.body.erase(hollow.body.begin() + 1); hollow.outside.clear();
        assert(!t.begin_ship("Dart") && t.keep_drawing(dart, "") && t.keep_drawing(hollow, "") && !t.begin_ship("Hollow") && !t.call_off_ship());
        assert(t.begin_ship("Dart") && !t.begin_ship("Dart") && t.call_off_ship() && t.begin_ship("Dart"));
        const double iron = t.works().yard.cost_iron_kg();
        run(t, [&] {return t.works().yard.berth->share() > 0.3;}, 20000);
        assert(!t.call_off_ship() && t.drop_drawing("Dart"));
        const std::string grown = t.save_json(); twice(grown);
        for (int k = 0; k < 4; ++k) {
            auto f = deserialize_save_game(grown); auto& b = f.probes[0].orbit->works.yard.berth;
            if (k == 0) b->done_s = b->work_s * 2.0;
            if (k == 1) b = berth_for(drawing_starts()[6], berth_for(drawing_starts()[6]).work_s);   // a large ship out of nothing
            if (k == 2) b->drawing.body.pop_back();
            if (k == 3) b->drawing.name = "<b>";
            SimCore bad; if (bad.load_json(serialize_save_game(f))) {std::fprintf(stderr, "BERTH forged %d was accepted\n", k); std::abort();}
        }
        SimCore one, many; assert(one.load_json(grown) && many.load_json(grown));
        assert(one.advance_ticks(200000000)); for (int i = 0; i < 200; ++i) assert(many.advance_ticks(1000000));
        assert(one.save_json() == many.save_json());
        run(t, [&] {return t.works().yard.berth->ready();}, 20000); twice(t.save_json());
        assert(std::abs(t.works().yard.cost_iron_kg() - iron - berth_for(dart).iron_kg) < 1e-6);
        // Out of the berth, flown, saved on the way, let go, and fetched by the tug.
        run(t, [&] {return t.own_ship_blocker(-1).empty();}, 20000);
        assert(!t.fly_own_ship(0) && !t.tow_own_ship(0) && t.fly_own_ship(-1) && !t.works().yard.berth && t.works().yard.ships.size() == 1);
        assert(std::abs(t.works().yard.cost_iron_kg() - iron - berth_for(dart).iron_kg) < 1e-6);
        const auto& own1 = t.works().yard.ships[0]; const auto left = own1.at.position_m;
        assert(own1.at.gas_kg > 0.0 && t.steer_own_ship({{1.0, 0.0, 0.0}, {0.0, 0.0, 0.3}, false}) && t.advance_ticks(6000000));
        assert(own_apart_m(left, own1.at.position_m) > 5.0 && own1.at.gas_kg < own1.numbers.gas_kg);
        const std::string flying = t.save_json(); twice(flying);
        for (int k = 0; k < 6; ++k) {
            auto f = deserialize_save_game(flying); auto& y = f.probes[0].orbit->works.yard; auto& o = y.ships[0];
            if (k == 0) o.at.gas_kg = o.numbers.gas_kg * 2.0;
            if (k == 1) y.tanked_kg = 0.0;
            if (k == 2) y.tanked_kg = 1e7;
            if (k == 3) o.at.attitude = {2.0, 0.0, 0.0, 0.0};
            if (k == 4) o.best_s = 1.0;
            if (k == 5) y.ships.assign(own_ships_most + 1, o);
            SimCore bad; if (bad.load_json(serialize_save_game(f))) {std::fprintf(stderr, "OWN SHIP forged %d was accepted\n", k); std::abort();}
        }
        {SimCore p, q; assert(p.load_json(flying) && q.load_json(flying) && !p.own_wheel());       // nobody at the wheel: it comes to rest
         assert(p.advance_ticks(60000000)); for (int i = 0; i < 60; ++i) assert(q.advance_ticks(1000000));
         assert(p.save_json() == q.save_json() && p.works().yard.ships[0].still() && p.fly_own_ship(0));}
        assert(t.let_go_own_ship() && !t.let_go_own_ship() && t.tow_own_ship(0) && !t.tow_own_ship(0) && !t.fly_own_ship(0)); twice(t.save_json());
        run(t, [&] {return !t.works().yard.ships[0].towed();}, 100);
        assert(own_apart_m(t.works().yard.ships[0].at.position_m, own_mooring(t.works().yard.ships, 0).position_m) < 1e-9); twice(t.save_json());
        // Makes: building teaches, and what is not known yet cannot be built.
        const int tank = drawing_kind("tank"), mind = drawing_kind("mind"); const double made = 0.3 * 0.3;
        assert(std::abs(t.works().yard.practice[static_cast<std::size_t>(tank)] - made) < 1e-12 && t.works().yard.newest(tank) == 1);
        auto better = dart; better.body[2] = "tank2"; better.name = "Other";
        assert(better.body[2].size() == 5 && t.refit_blocker(0, dart) == "Nothing about it is new" && !t.refit_ship(0, better) && !t.refit_ship(1, better));
        {auto f = deserialize_save_game(t.save_json()); auto& y = f.probes[0].orbit->works.yard; y.practice[static_cast<std::size_t>(tank)] = 3.0; y.practice[static_cast<std::size_t>(mind)] = 2.9;
         assert(t.load_json(serialize_save_game(f)));}
        const double flown = t.works().yard.cost_iron_kg(); const auto lay = t.works().yard.ships[0].at.position_m;
        assert(t.works().yard.newest(tank) == 2 && t.refit_ship(0, better) && t.works().yard.ships.empty() && t.works().yard.berth->drawing.name == "Dart");
        assert(t.call_off_ship() && t.works().yard.ships.size() == 1 && t.works().yard.ships[0].at.position_m == lay && !t.works().yard.ships[0].towed() && t.refit_ship(0, better));
        assert(std::abs(t.works().yard.cost_iron_kg() - flown) < 1e-9 && t.works().yard.berth->work_s < berth_for(dart).work_s);   // only the tank is made
        t.advance_ticks(200000000); const std::string refit = t.save_json(); twice(refit);
        for (int k = 0; k < 6; ++k) {
            auto f = deserialize_save_game(refit); auto& y = f.probes[0].orbit->works.yard; auto& was = *y.berth->was;
            if (k == 0) y.practice[static_cast<std::size_t>(tank)] = 1.0;       // nobody taught it that
            if (k == 1) was.drawing.name = "Someone";
            if (k == 2) was.major = 0;
            if (k == 3) was.since_s = -5.0;
            if (k == 4) was.past.push_back({was.drawing, 1, 0, 1.0, 0.0});       // a past that is no older
            if (k == 5) was.drawing.body[1] = "castle";
            SimCore bad; if (bad.load_json(serialize_save_game(f))) {std::fprintf(stderr, "REFIT forged %d was accepted\n", k); std::abort();}
        }
        run(t, [&] {return t.works().yard.berth->ready();}, 20000);
        for (const double kept : {0.0, 5.0}) {                // what it still had in its tanks is enough to leave with
            auto f = deserialize_save_game(t.save_json()); f.probes[0].orbit->dock.gas_kg = 0.0; f.probes[0].orbit->works.yard.berth->was->at.gas_kg = kept;
            SimCore dry; assert(dry.load_json(serialize_save_game(f)));
            if (dry.own_ship_blocker(-1).empty() != (kept > 0.0)) {std::fprintf(stderr, "REFIT with %.0f kg left: %s\n", kept, dry.own_ship_blocker(-1).c_str()); std::abort();}
        }
        assert(std::abs(t.works().yard.practice[static_cast<std::size_t>(mind)] - 2.9) < 1e-12 && std::abs(t.works().yard.practice[static_cast<std::size_t>(tank)] - 3.0 - made) < 1e-12);
        run(t, [&] {return t.own_ship_blocker(-1).empty();}, 20000); assert(t.fly_own_ship(-1));
        {const auto& o = t.works().yard.ships[0];
         assert(o.major == 1 && o.minor == 1 && o.past.size() == 1 && o.past[0].drawing == dart && o.past[0].minor == 0 && o.since_s > o.past[0].since_s && o.past[0].since_s > 0.0);
         assert(std::abs(t.works().yard.cost_iron_kg() - flown - o.numbers.iron_kg + drawing_numbers(dart).iron_kg) < 1e-6);}
        twice(t.save_json());
        // Larger, and so a new design. It is rebuilt again and again, and the first of it is never forgotten.
        for (int k = 0; k < 9; ++k) {
            assert(t.tow_own_ship(0)); run(t, [&] {return !t.works().yard.ships[0].towed();}, 100);
            better.size = k % 2 ? 0.3 : 0.32; assert(t.refit_ship(0, better)); run(t, [&] {return t.own_ship_blocker(-1).empty();}, 20000); assert(t.fly_own_ship(-1));
        }
        assert(t.works().yard.ships[0].major == 10 && t.works().yard.ships[0].past.size() == ship_chapters_most && t.works().yard.ships[0].past[0].drawing == dart); twice(t.save_json());
    }
    // A swarm: made together before the ship in the berth, filled, saved on the way, and melted down.
    {
        SimCore t; assert(t.load_json(held)); t.keep_station(true);
        ShipDrawing mite, prime; for (const auto& d : drawing_starts()) { if (d.name == "Mite") mite = d; if (d.name == "Prime") prime = d; }
        mite.name = "Gnat"; prime.name = "Mine";
        assert(!t.begin_swarm("Gnat", 4) && t.keep_drawing(mite, "") && t.keep_drawing(prime, "") && !t.begin_swarm("Mine", 1) && !t.begin_swarm("Gnat", 0) && !t.begin_swarm("Gnat", swarm_most + 1) && !t.melt_swarm());
        assert(t.begin_swarm("Gnat", 12) && !t.begin_swarm("Gnat", 12) && !t.send_swarm(45.0) && !t.call_swarm());
        const double iron = t.works().yard.cost_iron_kg();
        run(t, [&] {return t.works().yard.swarm->share() > 0.3;}, 20000);
        const std::string some = t.save_json(); twice(some);
        {SimCore p, q; assert(p.load_json(some) && q.load_json(some) && p.advance_ticks(200000000)); for (int i = 0; i < 200; ++i) assert(q.advance_ticks(1000000)); assert(p.save_json() == q.save_json());}
        run(t, [&] {const auto& s = *t.works().yard.swarm; return s.ready() && s.gas_kg >= s.each.gas_kg;}, 20000);
        assert(std::abs(t.works().yard.cost_iron_kg() - iron - 12 * drawing_numbers(mite).iron_kg) < 1e-6);
        const std::string full = t.save_json(); twice(full);
        for (int k = 0; k < 6; ++k) {
            auto f = deserialize_save_game(full); auto& y = f.probes[0].orbit->works.yard; auto& s = *y.swarm;
            if (k == 0) s.gas_kg = s.each.gas_kg * 2.0;
            if (k == 1) y.tanked_kg = y.lent_kg = 0.0;
            if (k == 2) s.stage = "out";                          // round another world, with the ship at home
            if (k == 3) s.stage = "aboard";
            if (k == 4) s.count = swarm_most + 1;
            if (k == 5) s.drawing.size = 1.0;
            bool bad_one = false; try {SimCore bad; bad_one = bad.load_json(serialize_save_game(f));} catch (const std::exception&) {}
            if (bad_one) {std::fprintf(stderr, "SWARM forged %d was accepted\n", k); std::abort();}
        }
        assert(t.melt_swarm() && !t.works().yard.swarm); twice(t.save_json());
        assert(t.begin_swarm("Gnat", 2));
    }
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
