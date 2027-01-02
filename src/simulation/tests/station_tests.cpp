// Station Modules Mk I (docs/STATION_MODULES_MK1.md): what a module takes, where it goes, what it does.
#undef NDEBUG
#include "everward/simulation/dock_works.hpp"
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
        if (i == 0) f.station.modules = {4};
        if (i == 1) f.station.tow_s = 4.0;
        if (i == 2) {f.station.adrift = 1; f.station.tow_s = module_tow_s;}
        if (i == 3) f.station.foundry_kg = -1.0;
        if (i == 4) {f.station.modules = {1}; f.station.foundry_kg = 1.0;}
        if (i == 5) f.hauled_heavy_kg = 0.0;
        assert(!works_valid(f));
    }
    std::puts("STATION_PASS");
}
