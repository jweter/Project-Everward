// Control Center Mk I (control_center.hpp): levels, programs, what each is good for, forged states.
#undef NDEBUG
#include "everward/simulation/digger_drive.hpp"
#include <cassert>
#include <cstdio>
using namespace everward::simulation;

int main() {
    SpaceDock d; d.print_s = builder_print_s; d.pieces = dock_pieces;
    DockWorks w;
    // Nothing is worked out before there is a room to do it in.
    assert(works_valid(w) && !program_blocker(w.center, 0, 1e6, 1e6).empty());
    assert(!works_blocker(w, "center", 159.0, 0.0).empty() && works_blocker(w, "center", 160.0, 0.0).empty());
    d.iron_kg = 220.0;
    const auto bill = works_begin(w, d, "center");
    assert(bill.iron_kg == 0.0 && std::abs(d.iron_kg - 60.0) < 1e-9 && w.cost_iron_kg() == 160.0 && works_valid(w));
    for (int i = 0; i < 7201; ++i) works_step_v1(w, 1.0);
    assert(w.center.level == 1 && w.making.empty() && w.cost_iron_kg() == 160.0 && works_valid(w));
    // One step of one program; the dock pays first and the probe the rest.
    d.gas_kg = 5.0;
    assert(!program_blocker(w.center, 0, 59.0, 20.0).empty() && !program_blocker(w.center, 0, 60.0, 19.0).empty() && program_blocker(w.center, 0, 60.0, 20.0).empty());
    const auto paid = program_begin(w, d, 0);
    assert(std::abs(paid.gas_kg - 15.0) < 1e-9 && paid.iron_kg < 1e-9 && w.cost_iron_kg() == 220.0 && w.cost_gas_kg() == 20.0 && works_valid(w));
    assert(!program_blocker(w.center, 1, 1e6, 1e6).empty() && !program_blocker(w.center, 0, 1e6, 1e6).empty());
    const double plain = dig_rate(w, dock_dig_kgps).kgps, most = dig_most_kgps(w, dock_dig_kgps);
    for (int i = 0; i < 3601; ++i) center_work_v1(w, d, 0.0, 1.0);
    assert(w.center.done[0] == 1 && w.center.study == -1 && w.cost_iron_kg() == 220.0 && works_valid(w));
    assert(std::abs(dig_rate(w, dock_dig_kgps).kgps - 1.15 * plain) < 1e-12 && std::abs(dig_most_kgps(w, dock_dig_kgps) - 1.15 * most) < 1e-12);
    // The next step costs more, and a level lets a program go two steps further.
    assert(program_step_iron_kg(w.center, 0) == 120.0 && program_step_gas_kg(w.center, 0) == 40.0);
    w.center.done[0] = 2; assert(works_valid(w) && program_blocker(w.center, 0, 1e6, 1e6).find("Level 2") == 0);
    w.center.done[0] = 3; assert(!works_valid(w));
    w.center.done[0] = 1;
    // What the others are good for.
    DockWorks fast = w; fast.center.level = 2; fast.center.done = {0, 4, 4, 1, 4};
    assert(works_pace(fast) == 2.0 && fast.center.study_gain() == 2.0 && works_valid(fast));
    fast.making = "digger"; works_step_v1(fast, 150.0); assert(fast.diggers == 1);
    fast.probes = {{}}; fast.surveying = true; works_step_v1(fast, 1.0);
    const double way = fast.probes[0].left_s; works_step_v1(fast, 10.0); assert(std::abs(way - fast.probes[0].left_s - 18.0) < 1e-9);
    SpaceDock wide = d; center_work_v1(fast, wide, 0.0, 1.0);
    assert(wide.stores == 1 && wide.iron_room_kg() == dock_iron_room_kg + program_store_iron_kg && wide.gas_room_kg() == dock_gas_room_kg + program_store_gas_kg);
    // From level 2 on it goes on by itself, evenly, and never into debt.
    DockWorks k; k.center.level = 1; k.center.keeps = true; assert(!works_valid(k));
    k.center.level = 2; assert(works_valid(k));
    SpaceDock s = d; s.iron_kg = 900.0; s.gas_kg = 400.0;
    const double before = s.iron_kg + s.gas_kg;
    for (int i = 0; i < 60000; ++i) {center_work_v1(k, s, 0.0, 1.0); assert(works_valid(k) && s.iron_kg >= 0.0 && s.gas_kg >= 0.0);}
    assert(k.center.done == (std::array<int, 5>{2, 2, 2, 2, 2}) && k.center.study == -1 && s.iron_kg < 1e-9);   // and then it waits for iron
    assert(k.paid_iron_kg == 0.0 && k.paid_gas_kg == 0.0 && std::abs(before - s.iron_kg - s.gas_kg - 80.0 * k.center.paid_steps()) < 1e-6);
    // A probe beside the dock has all the iron: that is used too, but not what the next level takes.
    DockWorks o; o.center.level = 2; o.center.keeps = true;
    SpaceDock bare = d; bare.iron_kg = 10.0; bare.gas_kg = 400.0;
    center_work_v1(o, bare, 1489.0, 1.0); assert(o.center.study == -1 && bare.iron_kg == 10.0);
    center_work_v1(o, bare, 1490.0, 1.0); assert(o.center.study == 0 && bare.iron_kg == 0.0 && bare.gas_kg == 380.0 && o.paid_iron_kg == 50.0 && works_valid(o));
    // The factory's list and a child in the ring go first.
    DockWorks b = k; b.center.study = -1; b.center.study_s = 0.0; b.engine = true; b.child.name = "Ada"; b.child.better = "eye"; b.child.task = "look";
    SpaceDock full = d; full.iron_kg = 600.0; full.gas_kg = 400.0;
    center_work_v1(b, full, 0.0, 1.0); assert(b.center.study == -1);
    b.child = {}; center_work_v1(b, full, 0.0, 1.0); assert(b.center.study >= 0);
    // Heavy metal from the third level on.
    DockWorks h; h.center.level = 2;
    assert(works_blocker(h, "center", 1e6, 0.0).find("heavy metal") != std::string::npos);
    h.hauled_heavy_kg = 36.0; assert(works_blocker(h, "center", 1440.0, 0.0).empty());
    h.making = "center"; assert(h.heavy_kg() == 0.0 && works_valid(h)); h.hauled_heavy_kg = 35.0; assert(!works_valid(h));
    assert(center_heavy_total_kg(4) == 108.0 && center_iron_total_kg(3) == 2240.0);
    // Forged.
    for (int i = 0; i < 6; ++i) {
        DockWorks f; f.center.level = 1;
        if (i == 0) f.center.level = -1;
        if (i == 1) f.center.study = 5;
        if (i == 2) f.center.study_s = 1.0;
        if (i == 3) {f.center.study = 0; f.center.study_s = 3600.0;}
        if (i == 4) f.center.done[4] = -1;
        if (i == 5) f.center.level = center_level_most + 1;
        assert(!works_valid(f));
    }
    assert(center_least_s(w.center, 1.0) >= 7200.0);
    std::puts("CONTROL_CENTER_PASS");
}
