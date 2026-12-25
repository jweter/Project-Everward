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
    freight_step_v1(f, d, 1.0); assert(f.freighters[0].leg == FreightLeg::home && freight_keep_gas_kg(f) == freight_fuel_kg);   // no fuel, no trip
    d.gas_kg = 25.0; freight_step_v1(f, d, 1.0);
    assert(f.freighters[0].leg == FreightLeg::out && std::abs(d.gas_kg - 5.0) < 1e-12 && freight_keep_gas_kg(f) == 0.0);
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
