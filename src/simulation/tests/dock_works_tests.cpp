// Dock Works Mk I (dock_works.hpp): diggers, and survey probes that share out what is left to see.
#undef NDEBUG
#include "everward/simulation/dock_works.hpp"
#include <cassert>
#include <cstdio>
using namespace everward::simulation;

int main() {
    // What it takes, and one thing at a time.
    DockWorks w;
    assert(works_valid(w) && !works_blocker(w, "digger", 49.0, 0.0).empty() && works_blocker(w, "digger", 50.0, 0.0).empty());
    assert(!works_blocker(w, "survey", 45.0, 29.0).empty() && works_blocker(w, "survey", 45.0, 30.0).empty() && !works_blocker(w, "castle", 1e3, 1e3).empty());
    w.making = "digger";
    assert(works_valid(w) && !works_blocker(w, "survey", 1e3, 1e3).empty() && w.cost_iron_kg() == 50.0);
    for (int i = 0; i < 2999; ++i) works_step_v1(w, 0.1);
    assert(w.diggers == 0); works_step_v1(w, 0.1); works_step_v1(w, 0.1);
    assert(w.diggers == 1 && w.making.empty() && w.cost_iron_kg() == 50.0 && w.dig_kgps(0.2) == 0.4);
    w.diggers = 3; assert(!works_blocker(w, "digger", 1e3, 0.0).empty() && works_valid(w));
    // One probe alone sees all four, nearest first, and only when it is told to.
    w.probes.push_back({});
    works_step_v1(w, 1.0); assert(w.probes[0].to == -1);
    w.surveying = true;
    double alone = 0.0;
    while (!w.all_seen()) { works_step_v1(w, 1.0); alone += 1.0; assert(works_valid(w) && alone < 1e5); if (alone == 1.0) assert(w.probes[0].to == 0); }
    works_step_v1(w, 1.0); assert(w.probes[0].to == -1);
    // It stays for a look before it goes on.
    DockWorks look; look.probes = {{}}; look.surveying = true;
    while (!look.seen[0]) works_step_v1(look, 1.0);
    for (int i = 0; i < 890; ++i) {works_step_v1(look, 1.0); assert(look.probes[0].to == -1 && works_valid(look));}
    for (int i = 0; i < 12; ++i) works_step_v1(look, 1.0);
    assert(look.probes[0].to >= 0);
    // Two share the work and never go for the same one.
    DockWorks two; two.probes = {{}, {}}; two.surveying = true;
    double both = 0.0;
    while (!two.all_seen()) { works_step_v1(two, 1.0); both += 1.0; assert(works_valid(two) && (two.probes[0].to < 0 || two.probes[0].to != two.probes[1].to)); }
    assert(both < 0.75 * alone);
    // Called off, one on its way still arrives, and goes no farther.
    DockWorks off; off.probes = {{}}; off.surveying = true; works_step_v1(off, 1.0); off.surveying = false;
    for (int i = 0; i < 20000; ++i) works_step_v1(off, 1.0);
    assert(off.seen[0] && !off.seen[1] && !off.seen[3] && off.probes[0].to == -1 && works_valid(off));
    // Orders move the shares, and never past what a forged save is held to.
    for (const auto& o : dig_orders) assert(o.ice <= dig_ice_most && o.iron <= dig_iron_most && o.ice + o.iron < 1.0);
    // A freighter goes only where somebody has looked, and brings a load of what is there.
    SpaceDock d; d.print_s = builder_print_s; d.pieces = dock_pieces;
    DockWorks f = off; f.freighters.push_back({});
    assert(works_valid(f) && !freight_blocker(f, 0, 3).empty() && freight_blocker(f, 0, 0).empty() && !freight_blocker(f, 1, 0).empty() && !freight_blocker(f, 0, 9).empty());
    assert(!freight_order(f, 0, 3) && freight_order(f, 0, 0) && f.freighters[0].bound == 0);
    freight_step_v1(f, d, 1.0); assert(f.freighters[0].leg == FreightLeg::home && freight_keep_gas_kg(f, d) == freight_fuel_kg);   // no fuel, no trip
    d.gas_kg = 25.0; freight_step_v1(f, d, 1.0);
    assert(f.freighters[0].leg == FreightLeg::out && std::abs(d.gas_kg - 5.0) < 1e-12 && freight_keep_gas_kg(f, d) == 0.0);
    double trip = 0.0; while (freight_trips(f) == 0) {freight_step_v1(f, d, 1.0); trip += 1.0; assert(works_valid(f) && trip < 1e5);}
    assert(std::abs(trip - freight_trip_s(0)) < 2.0 && std::abs(d.gas_kg - 5.0 - 0.62 * freight_load_kg) < 1e-9 && std::abs(d.iron_kg - 0.08 * freight_load_kg) < 1e-9 && f.heavy_kg() == 0.0);
    // It goes on until it is told to rest, and finishes the trip it is on.
    freight_step_v1(f, d, 1.0); assert(f.freighters[0].leg == FreightLeg::out);
    assert(freight_order(f, 0, -1)); while (f.freighters[0].leg != FreightLeg::home) freight_step_v1(f, d, 1.0);
    freight_step_v1(f, d, 1.0); assert(freight_trips(f) == 2 && f.freighters[0].leg == FreightLeg::home);
    // A new order on the way counts from the next trip.
    assert(freight_order(f, 0, 0)); freight_step_v1(f, d, 1.0); f.seen[3] = true; assert(freight_order(f, 0, 3) && f.freighters[0].body == 0);
    while (f.freighters[0].body != 3) freight_step_v1(f, d, 1.0);
    while (f.trips[3] == 0) freight_step_v1(f, d, 1.0);
    assert(std::abs(f.heavy_kg() - 0.09 * freight_load_kg) < 1e-9 && f.trips[0] == 3 && d.gas_kg <= dock_gas_room_kg);
    // One load from the splinter is enough for the main engine, and nothing else has that metal.
    assert(!works_blocker(off, "engine", 1e3, 1e3).empty() && works_blocker(f, "engine", 150.0, 0.0).empty() && !works_blocker(f, "engine", 149.0, 0.0).empty());
    f.making = "engine"; assert(f.heavy_kg() == 0.0 && works_valid(f));
    for (int i = 0; i < 901; ++i) works_step_v1(f, 1.0);
    assert(f.engine && f.making.empty() && works_valid(f) && !works_blocker(f, "engine", 1e3, 1e3).empty());
    assert(works_blocker(f, "freighter", 80.0, 40.0).empty() && !works_blocker(f, "freighter", 80.0, 39.0).empty() && !works_blocker(f, "freighter", 79.0, 40.0).empty());
    assert(std::abs(freight_got(f).ice - freight_load_kg * 3 * 0.62) < 1e-9 && freight_busy_s(f) > 3 * freight_trip_s(0));
    for (int k = 0; k < 6; ++k) {
        DockWorks b = f;
        if (k == 0) b.trips[3] = 0;                       // an engine out of nothing
        if (k == 1) b.freighters[0].bound = 2;            // to a place nobody has seen
        if (k == 2) b.freighters.resize(3);
        if (k == 3) b.freighters[0].left_s = 1e9;
        if (k == 4) b.freighters.clear();
        if (k == 5) b.trips[1] = -1;
        assert(!works_valid(b));
    }
    // The factory hall: after the engine, with heavy metal of its own. Then it makes what the list says.
    assert(!works_blocker(f, "factory", 1e3, 1e3).empty() && !factory_order(f, "digger", -1, 1) && !factory_work(f, true));
    f.trips[3] = 2; assert(works_blocker(f, "factory", 300.0, 0.0).empty() && !works_blocker(f, "factory", 299.0, 0.0).empty());
    d.iron_kg = 300.0; works_begin(f, d, "factory");
    assert(works_valid(f) && std::abs(f.heavy_kg() - 12.0) < 1e-9 && d.iron_kg == 0.0);
    while (!f.factory.built) works_step_v1(f, 1.0);
    assert(works_valid(f) && f.freighters_most() == fleet_most);
    f.freighters[0].bound = 3;
    assert(factory_work(f, true) && f.factory.routes[3] == 1 && factory_missing(f).what.empty());      // it takes over what is there
    assert(!factory_order(f, "freighter", 1, 1) && !factory_order(f, "freighter", 0, 9) && !factory_order(f, "digger", -1, 4) && !factory_order(f, "digger", -1, -1) && !factory_order(f, "castle", -1, 1));
    assert(factory_order(f, "freighter", 0, 2) && factory_order(f, "digger", -1, 1) && factory_missing(f).what == "digger" && !factory_wait(f, d).empty());
    d.iron_kg = 60.0; factory_step_v1(f, d); assert(f.making == "digger" && d.iron_kg == 10.0 && factory_missing(f).what == "freighter");
    int took = 0; while (f.diggers == 0) {works_step_v1(f, 1.0); ++took;}
    assert(took == 150);                                                                                // half the time
    double fleet = 0.0;
    while (f.freighters.size() < 3) {d.iron_kg = std::min(dock_iron_room_kg, d.iron_kg + 0.1); d.gas_kg = std::min(dock_gas_room_kg, d.gas_kg + 0.1);
        works_step_v1(f, 1.0); factory_step_v1(f, d); freight_step_v1(f, d, 1.0); fleet += 1.0; assert(works_valid(f) && fleet < 1e5);}
    factory_step_v1(f, d);
    int near = 0; for (const auto& s : f.freighters) near += s.bound == 0;
    assert(near == 2 && factory_missing(f).what.empty());
    assert(factory_order(f, "freighter", 0, 1)); factory_step_v1(f, d);                                 // one too many: it rests
    int rest = 0; for (const auto& s : f.freighters) rest += s.bound == -1;
    assert(rest == 1 && works_valid(f));
    // Store rooms: the last on the list. Each holds as much again, and the haul then has a place.
    DockWorks r = f; SpaceDock e = d; e.iron_kg = 200.0; r.freighters.clear(); r.trips = {0, 0, 0, 2}; r.freighters.push_back({3, FreightLeg::back, 3, 1.0}); r.factory.routes = {0, 0, 0, 1};
    assert(!factory_order(r, "silo", -1, silo_most + 1) && factory_order(r, "silo", -1, 1) && factory_missing(r).what == "silo");
    factory_step_v1(r, e); assert(r.making == "silo" && e.iron_kg == 80.0 && works_valid(r));
    while (r.silos == 0) works_step_v1(r, 1.0);
    factory_step_v1(r, e); assert(e.iron_room_kg() == 2.0 * dock_iron_room_kg && e.gas_room_kg() == 2.0 * dock_gas_room_kg && works_valid(r));
    e.iron_kg = 590.0; r.freighters[0] = {3, FreightLeg::back, 3, 1.0}; freight_step_v1(r, e, 1.0); assert(e.iron_kg == 590.0 + 0.71 * freight_load_kg);
    {DockWorks b = r; b.silos = 5; assert(!works_valid(b)); b = r; b.factory = {}; assert(!works_valid(b));}
    // The next probe comes first.
    DockWorks g = f; assert(factory_order(g, "digger", -1, 2)); g.child.better = "eye"; g.child.task = "look"; g.child.name = "Ada"; g.trips[3] += 3;
    d.iron_kg = 500.0; factory_step_v1(g, d); assert(g.making.empty() && factory_wait(g, d).find("Ada") != std::string::npos && factory_keeps(g).what.empty());
    for (int k = 0; k < 5; ++k) {
        DockWorks b = f;
        if (k == 0) b.trips[3] = 1;                       // tools out of nothing
        if (k == 1) b.factory.built = false;
        if (k == 2) b.factory.routes[1] = 1;              // nobody has seen that
        if (k == 3) b.factory.routes[0] = 8;
        if (k == 4) b.freighters.resize(9);
        assert(!works_valid(b));
    }
    // Forged.
    for (int k = 0; k < 7; ++k) {
        DockWorks b = off;
        if (k == 0) b.seen[2] = true, b.probes.clear();
        if (k == 1) b.probes[0].at = 2;
        if (k == 2) b.probes[0].to = 1, b.probes[0].left_s = 1e6;
        if (k == 3) b.making = "castle";
        if (k == 4) b.diggers = 4;
        if (k == 5) b.paid_iron_kg = 500.0;
        if (k == 6) b.order = 3;
        assert(!works_valid(b));
    }
    std::printf("DOCK_WORKS_UNIT_OK alone %.1f h, two %.1f h\n", alone / 3600.0, both / 3600.0);
}
