// Station Modules Mk I (docs/STATION_MODULES_MK1.md): what a module takes, where it goes, what it does.
#undef NDEBUG
#include "everward/simulation/digger_drive.hpp"
#include <cassert>
#include <cstdio>
using namespace everward::simulation;

int main() {
    DockWorks w; SpaceDock d; d.print_s = builder_print_s; d.pieces = dock_pieces;
    w.hauled_heavy_kg = 1000.0;
    assert(works_blocker(w, "foundry", 1e6, 0.0).find("control center") != std::string::npos);
    w.center.level = 2;
    assert(works_blocker(w, "castle", 1e6, 1e6) == "It cannot make that");
    assert(!works_blocker(w, "foundry", 299.0, 0.0).empty() && works_blocker(w, "foundry", 300.0, 0.0).empty());
    d.iron_kg = 300.0;
    const double heavy = w.heavy_kg(), iron = w.cost_iron_kg();
    works_begin(w, d, "foundry");
    assert(d.iron_kg == 0.0 && w.cost_iron_kg() == iron + 300.0 && w.heavy_kg() == heavy - module_heavy_kg && works_valid(w));
    for (int i = 0; i < 1801; ++i) works_step_v1(w, 1.0);
    // Out of the dock, but no use to anyone until it is in its place.
    assert(w.station.adrift == 0 && w.station.modules.empty() && w.cost_iron_kg() == iron + 300.0 && works_valid(w));
    assert(works_blocker(w, "hangar", 1e6, 0.0) == "Put the foundry in its place first");
    station_step_v1(w.station, 1.0, 100.0); assert(w.station.foundry_kg == 0.0);
    w.station.tow_s = 0.0;
    for (int i = 0; i < 1799; ++i) station_step_v1(w.station, 0.0, 1.0);
    assert(w.station.modules.empty()); station_step_v1(w.station, 0.0, 1.0);
    assert(w.station.modules.size() == 1 && w.station.adrift == -1 && w.station.tow_s == -1.0 && works_valid(w));
    station_step_v1(w.station, 1.0, 1000.0); assert(std::abs(w.station.foundry_kg - 2.0) < 1e-9 && std::abs(w.heavy_kg() - (heavy - 22.0)) < 1e-9);
    // The second takes more, and the third waits for a level.
    assert(!works_blocker(w, "hangar", 449.0, 0.0).empty() && works_blocker(w, "hangar", 450.0, 0.0).empty());
    w.station.modules.push_back(2); assert(w.freighters_most() == freighter_most + 2 && works_valid(w) && module_iron_total_kg(2) == 750.0);
    assert(works_blocker(w, "laboratory", 1e6, 0.0).find("Level 3") == 0);
    w.station.modules.push_back(1); assert(!works_valid(w)); w.center.level = 3; assert(works_valid(w));
    // A laboratory makes the programs half again as fast.
    w.center.study = 0; center_work_v1(w, d, 0.0, 100.0); assert(std::abs(w.center.study_s - 150.0) < 1e-9);
    w.center.level = 50; for (int i = 0; i < 3; ++i) w.station.modules.push_back(1);
    assert(works_blocker(w, "foundry", 1e6, 0.0) == "Every place on the boom is taken");

    // Every observatory sees the sky better than the one before, and three see it as well as can be.
    Station sky; double seen = 0.0; assert(sky.sky_share() == 0.0);
    for (int i = 0; i < 3; ++i) {sky.modules.push_back(station_kind("observatory")); assert(sky.sky_share() > seen && station_valid(sky)); seen = sky.sky_share();}
    assert(seen == 1.0); sky.modules.push_back(3); assert(sky.sky_share() == 1.0);

    // A sun station spins its mirrors itself, and the light goes where the player sends it.
    DockWorks g; SpaceDock e; e.print_s = builder_print_s; e.pieces = dock_pieces; g.center.level = 2; g.hauled_heavy_kg = 1000.0;
    collectors_step_v1(g, e, 1e6, 1.0); assert(g.station.spin_s == -1.0 && collectors_wait(g, 1e6) == "Build a sun station first");
    g.station.modules = {4}; e.iron_kg = 50.0;
    collectors_step_v1(g, e, 0.0, 1.0); assert(g.station.spin_s == -1.0);            // nobody asked for it
    g.station.spinning = true;
    collectors_step_v1(g, e, center_level_iron_kg(3) + 29.0, 1.0); assert(g.station.spin_s == -1.0 && e.iron_kg == 50.0);   // the next level keeps its iron
    const double was = g.cost_iron_kg(), paid = g.paid_iron_kg;
    collectors_step_v1(g, e, center_level_iron_kg(3) + 30.0, 1.0);
    assert(g.station.spin_s == 0.0 && e.iron_kg == 0.0 && g.cost_iron_kg() == was + collector_iron_kg && g.paid_iron_kg == paid + 30.0 && works_valid(g));
    for (int i = 0; i < 600; ++i) collectors_step_v1(g, e, 0.0, 1.0);
    assert(g.station.collectors == 1 && g.station.spin_s == -1.0 && works_valid(g));
    assert(std::abs(dig_rate(g, 1.0).kgps - 1.03) < 1e-9 && works_pace(g) == 1.0 && g.study_pace() == 1.0);
    g.station.light = 1; assert(dig_rate(g, 1.0).kgps == 1.0 && std::abs(works_pace(g) - 1.03) < 1e-9 && std::abs(dig_most_kgps(g, 1.0) - 1.03) < 1e-9);
    g.station.light = 2; assert(works_pace(g) == 1.0 && std::abs(g.study_pace() - 1.03) < 1e-9);
    for (int i = 0; i < 20000; ++i) collectors_step_v1(g, e, 1e6, 1.0);
    assert(g.station.collectors == collectors_each && g.station.spin_s == -1.0 && works_valid(g));   // no more than it can take

    // A seed for the sun: what it takes, where its yards can go, and what the player's order does.
    assert(works_blocker(g, "seed", 1e6, 0.0).find("Level 3") == 0); g.center.level = 3;
    g.station.collectors = 11; assert(works_blocker(g, "seed", 1e6, 0.0).find("Learn on your own mirrors") == 0); g.station.collectors = 12;
    assert(!works_blocker(g, "seed", 399.0, 0.0).empty() && works_blocker(g, "seed", 400.0, 0.0).empty());
    const double metal = g.heavy_kg(), took = g.cost_iron_kg();
    e.iron_kg = 400.0; works_begin(g, e, "seed"); assert(works_valid(g) && g.cost_iron_kg() == took + 400.0 && g.heavy_kg() == metal - seed_heavy_kg);
    for (int i = 0; i < 2401; ++i) works_step_v1(g, 1.0);
    auto& flock = g.station.swarm;
    assert(flock.seed && g.cost_iron_kg() == took + 400.0 && works_valid(g) && works_blocker(g, "seed", 1e6, 0.0) == "A seed is ready: send it");
    assert(!seed_send(flock, 2) && seed_send(flock, 0) && !flock.seed && works_valid(g));
    const double before = works_pace_most(g);
    for (int i = 0; i < 1800; ++i) swarm_step_v1(flock, 1.0);
    assert(flock.yards[0].way_s == 0.0 && flock.yards[0].yards_kg == yard_kg);
    for (int i = 0; i < 1505; ++i) swarm_step_v1(flock, 1.0);                          // ten doublings of 150.5 s
    assert(std::abs(flock.yards[0].yards_kg / yard_kg - 1024.0) < 0.1 && flock.share() == 0.0 && works_valid(g));
    StarSwarm patient = flock, hasty = flock; hasty.yards[0].copying = false;
    const double left = hasty.yards[0].mirrors_in_s();
    int late = 0; for (; !hasty.yards[0].done(); ++late) swarm_step_v1(hasty, 1.0);
    assert(std::abs(late - left) < 2.0);
    // Left alone, the yards stop at half of the stone. That is quicker, and leaves fewer mirrors.
    int soon = 0; for (; !patient.yards[0].done(); ++soon) swarm_step_v1(patient, 1.0);
    assert(soon < late && patient.share() < 0.51 * stone_share(sun_stones[0], stone_metal_kg(sun_stones[0])) && hasty.share() > 0.9 * stone_share(sun_stones[0], stone_metal_kg(sun_stones[0])));
    const double end = hasty.share(); swarm_step_v1(hasty, 1000.0); assert(hasty.share() == end && swarm_valid(hasty) && swarm_valid(patient));
    assert(swarm_least_s(hasty) <= seed_way_s + 1505.0 + late && swarm_least_s(patient) <= seed_way_s + 1505.0 + soon);
    // Its light helps with every kind of work at once, and pushes the next seed farther.
    flock = hasty; assert(works_pace_most(g) > before * 1.2 && dig_rate(g, 1.0).kgps > 1.2 && works_valid(g));
    assert(seed_blocker(flock, 2) == "Make a seed at the dock first" && seed_blocker(flock, 4) == "It takes more light to push a seed there");
    // The far goal of the first slices: one part in a thousand of the star.
    StarSwarm all; for (int i = 0; i < 8; i += 2) { all.seed = true; assert(seed_send(all, i)); auto& y = all.yards.back(); int s = 0; for (; !y.done(); ++s) { y.copying = y.yards_kg < 0.05 * stone_metal_kg(y.at()); swarm_step_v1(all, 1.0); } assert(s < 4 * 3600 && swarm_valid(all)); }
    all.seed = true; assert(seed_send(all, 7)); for (int i = 0; i < 12 * 3600; ++i) swarm_step_v1(all, 1.0);
    assert(all.share() > 1e-3 && all.marks() == 4 && all.gain() > 1.3 && all.gain() < 1.5);
    // Star Heat Mk I: a great stone holds its heat. Too many yards slow each other down, until fins cool them.
    all.seed = true; assert(seed_send(all, 8));
    auto run_to = [](StarSwarm& w, auto done) { int s = 0; for (; !done(w.yards.back()) && s < 200000; ++s) swarm_step_v1(w, 1.0); assert(s < 200000 && swarm_valid(w)); return s; };
    run_to(all, [](const auto& y) { return y.hot(); });
    assert(all.yards.back().pace() > 0.98 && !all.yards[0].can_fin());
    StarSwarm warm = all, cool = all;
    for (int i = 0; i < 121; ++i) swarm_step_v1(warm, 1.0);
    assert(warm.yards.back().yards_kg < 1.75 * all.yards.back().yards_kg && warm.yards.back().pace() < 0.62 && swarm_valid(warm));
    warm.yards.back().copying = false; const double slow = warm.yards.back().mirrors_in_s(); assert(slow > 40.0 * 3600.0);
    cool.yards.back().finning = true; run_to(cool, [](const auto& y) { return !y.finning; });
    assert(!cool.yards.back().hot() && std::abs(cool.yards.back().cool_kg() / cool.yards.back().yards_kg - 4.0) < 1e-6 && cool.yards.back().copying);
    run_to(cool, [](const auto& y) { return y.hot(); }); assert(cool.yards.back().can_fin()); cool.yards.back().finning = true;
    run_to(cool, [](const auto& y) { return y.hot() && !y.finning; }); cool.yards.back().copying = false;
    assert(cool.yards.back().mirrors_in_s() < 4.0 * 3600.0);
    run_to(cool, [](const auto& y) { return y.done(); });
    assert(cool.share() > 1e-2 && cool.marks() == 5 && cool.yards.back().fins_kg < 0.002 * stone_metal_kg(sun_stones[8]));
    // Star Beam Mk I: mirrors become a lens. What they once caught still counts for the marks, and for the seeds that left.
    { StarSwarm few; few.seed = true; seed_send(few, 0); assert(lens_blocker(few) == "It takes more mirrors from one stone" && !lens_begin(few)); }
    { StarSwarm beam = cool; const double caught = beam.share();
      for (int n = 1; n <= lens_most; ++n) {
          assert(lens_begin(beam) && !lens_begin(beam) && swarm_valid(beam));
          for (int i = 0; i < 1801; ++i) swarm_step_v1(beam, 1.0);
          assert(beam.lens == n && beam.lens_s == 0.0 && swarm_valid(beam));
      }
      assert(!lens_begin(beam) && beam.share() < caught && std::abs(beam.made_share() - caught) < 1e-12 && beam.marks() == 5 && lens_wide_m(4) == 64e6);
      StarSwarm bad = beam; bad.lens = 3; assert(!swarm_valid(bad)); bad = beam; bad.lens = 5; assert(!swarm_valid(bad)); bad = beam; bad.yards.back().lens_kg = 0.0; assert(!swarm_valid(bad)); }
    { StarSwarm bad = cool; bad.yards.back().fins_kg *= 400.0; assert(!swarm_valid(bad)); bad = cool; bad.yards[0].fins_kg = 1.0; assert(!swarm_valid(bad)); }
    g.station.modules = {4, 4}; for (int i = 0; i < 3602; ++i) collectors_step_v1(g, e, 1e6, 1.0);
    assert(g.station.collectors >= 23 && works_valid(g));                                            // two spindles, twice as fast
    g.station.modules = {4}; assert(!works_valid(g));
    g.station = {}; g.station.light = 1; assert(!works_valid(g));

    // Build List Mk I (docs/BUILD_LIST_MK1.md): one after the other, and the freighters fetch for it.
    {
        DockWorks l; SpaceDock y; y.print_s = builder_print_s; y.pieces = dock_pieces; y.gas_kg = 400.0;
        assert(!build_list_add(l, "foundry") && !build_list_work(l, true));
        l.center.level = 2; l.engine = true; l.hauled_heavy_kg = engine_heavy_kg;
        assert(!build_list_add(l, "castle") && !build_list_add(l, "engine") && build_list_add(l, "foundry") && build_list_add(l, "center") && build_list_add(l, "hangar") && works_valid(l));
        const auto cost = build_costs(l);
        assert(cost.size() == 3 && cost[0].iron_kg == 300.0 && cost[2].iron_kg == 450.0 && cost[1].iron_kg == center_level_iron_kg(3) && cost[1].heavy_kg == center_level_heavy_kg(3));
        assert(build_list_sooner(l, 1) && !build_list_sooner(l, 0) && l.list.what[0] == "center" && build_list_sooner(l, 1) && !build_list_drop(l, 3) && build_list_drop(l, 1) && l.list.what.size() == 2);
        // At rest nothing happens. Then those that lie idle and those with a route both fetch what is short.
        l.seen = {true, true, true, true}; l.probes.push_back({}); l.probes[0].at = 0;
        l.freighters.resize(2); l.freighters[1].bound = 0; y.iron_kg = 600.0;
        assert(build_list_fetch(l, y) == -1 && freight_next(l, y, l.freighters[0]) == -1 && factory_keeps(l).iron_kg == 0.0);
        build_list_work(l, true);
        const int dense = build_list_fetch(l, y);
        assert(dense >= 0 && orbit_bodies[static_cast<std::size_t>(dense)].heavy > 0.0 && factory_keeps(l).iron_kg == 300.0 && freight_keep_gas_kg(l, y) == 2.0 * freight_fuel_kg);
        freight_step_v1(l, y, 1.0);
        assert(l.freighters[0].body == dense && l.freighters[0].bound == -1 && l.freighters[1].bound == 0 && works_valid(l));
        // One load on its way home is enough of it, so the second keeps its own route.
        if (freight_load_kg * orbit_bodies[static_cast<std::size_t>(dense)].heavy >= module_heavy_kg) assert(l.freighters[1].body == 0);
        int t = 0;
        for (; l.list.what.size() == 2 && t < 200000; ++t) { y.gas_kg = 400.0; freight_step_v1(l, y, 1.0); build_list_step_v1(l, y, 0.0); }
        assert(l.making == "foundry" && l.list.what.front() == "hangar" && works_valid(l));
        for (int i = 0; i < 1801; ++i) works_step_v1(l, 1.0);
        y.iron_kg = 600.0; build_list_step_v1(l, y, 0.0);
        assert(l.making.empty() && build_list_wait(l, y, 0.0) == "Put the foundry in its place first");      // the player's part
        // It says so when the stores can never hold enough.
        DockWorks big; big.center.level = 3; big.hauled_heavy_kg = 1000.0; build_list_add(big, "center"); build_list_work(big, true);
        assert(build_list_wait(big, y, 0.0).find("the stores hold 600 kg") != std::string::npos);
        big.list.what.assign(build_list_most, "silo"); assert(!build_list_add(big, "center") && works_valid(big));
        big.list.what = {"hangar", "hangar", "foundry", "foundry", "foundry", "foundry"}; assert(build_list_blocker(big, "hangar") == "Every place on the boom is taken" && !build_list_add(big, "silo") && build_list_add(big, "center"));
        big.list.what.assign(build_list_most, "silo");
        big.list.what.push_back("silo"); assert(!works_valid(big));
        big.list.what = {"castle"}; assert(!works_valid(big));
        big.list.what = {"silo"}; big.center.level = 0; assert(!works_valid(big));
    }

    // The tug by hand. Left alone it comes to rest; flown gently it latches; otherwise it is pushed off.
    Tug t; for (int i = 0; i < 400; ++i) assert(!tug_step_v1(t, 0.05));
    assert(t.speed_mps() == 0.0);
    const auto in = [](double x, double speed) {Tug k; k.at_m = {x, 0.0, 1.0}; k.velocity_mps = {0.0, 0.0, -speed}; k.push = {0, 0, 0};
        for (int i = 0; i < 2000; ++i) {if (k.at_m[2] > 0.0 && k.knocks == 0) k.velocity_mps[2] = -speed; if (tug_step_v1(k, 0.02)) return 1; if (k.knocks) return k.velocity_mps[2] > 0.0 && !k.stopped.empty() ? -1 : 0;}
        return 0;};
    assert(in(0.0, 0.3) == 1 && in(0.4, 0.3) == 1 && in(0.6, 0.3) == -1 && in(0.0, 0.6) == -1 && in(5.0, 0.3) == -1);
    Tug far; far.push = {1, 1, 1}; for (int i = 0; i < 4000; ++i) tug_step_v1(far, 0.05);
    for (const double x : far.at_m) assert(x <= tug_reach_m);
    // Forged.
    for (int i = 0; i < 6; ++i) {
        DockWorks f; f.center.level = 2; f.hauled_heavy_kg = 1000.0; f.station.modules = {0};
        assert(works_valid(f));
        if (i == 0) f.station.modules = {5};
        if (i == 1) f.station.tow_s = 4.0;
        if (i == 2) {f.station.adrift = 1; f.station.tow_s = module_tow_s;}
        if (i == 3) f.station.foundry_kg = -1.0;
        if (i == 4) {f.station.modules = {1}; f.station.foundry_kg = 1.0;}
        if (i == 5) f.hauled_heavy_kg = 0.0;
        assert(!works_valid(f));
    }
    std::puts("STATION_PASS");
}
