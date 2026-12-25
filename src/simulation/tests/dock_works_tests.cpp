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
