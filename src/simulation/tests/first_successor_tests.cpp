// First Successor Mk I (first_successor.hpp): a second probe, designed, built, woken and let go.
#undef NDEBUG
#include "everward/simulation/first_successor.hpp"
#include <cassert>
#include <cstdio>
using namespace everward::simulation;

// Sums of kilograms differ in the last digit from one compiler to the next.
static bool near(double a, double b) {return std::abs(a - b) < 1e-9;}

int main() {
    // A dock that has fetched enough heavy metal, with an engine mended.
    DockWorks w; SpaceDock d;
    d.print_s = builder_print_s; d.pieces = dock_pieces;
    w.probes = {{3, -1, 0.0}}; w.seen = {true, true, true, true};
    w.freighters = {{}}; w.trips = {0, 0, 0, 3}; w.engine = true;
    assert(works_valid(w) && w.heavy_kg() == 72.0);

    // The design: one step better, one first instruction, and a name.
    assert(!successor_name_ok("") && !successor_name_ok("   ") && !successor_name_ok("a\"b") && !successor_name_ok("ABCDEFGHIJKLMNOPQ") && successor_name_ok("Second Light"));
    assert(!successor_begin(w, "wings", "look", "Ada") && !successor_begin(w, "eye", "rest", "Ada") && !successor_begin(w, "eye", "look", ""));
    {DockWorks early = w; early.engine = false; assert(!successor_blocker(early).empty() && !successor_begin(early, "eye", "look", "Ada"));}
    assert(successor_blocker(w).empty() && successor_begin(w, "eye", "look", "Ada") && !successor_begin(w, "eye", "look", "Eve"));
    assert(works_valid(w) && w.child.begun() && w.cost_iron_kg() == engine_iron_kg + freighter_iron_kg + survey_iron_kg);

    // A piece starts only when all of it is there. The dock pays first, the probe the rest.
    d.iron_kg = successor_piece_iron_kg - 1.0;
    assert(!successor_wait(w, d, 0.0).empty() && successor_step_v1(w, d, 0.0, 1.0) == 0.0 && w.child.piece_s == 0.0);
    assert(successor_wait(w, d, 1.0).empty() && std::abs(successor_step_v1(w, d, 5.0, 1.0) - 1.0) < 1e-9);
    assert(near(d.iron_kg, 0.0)); assert(near(w.paid_iron_kg, 1.0)); assert(near(w.child.piece_s, 1.0));
    assert(near(w.heavy_kg(), 72.0 - successor_piece_heavy_kg)); assert(works_valid(w));
    // What is begun is finished without more, and then it waits.
    double t = 1.0;
    while (w.child.pieces == 0) {successor_step_v1(w, d, 0.0, 1.0); t += 1.0; assert(works_valid(w) && t < 1e5);}
    assert(t == successor_piece_s && w.child.piece_s == 0.0 && !w.child.whole());
    successor_step_v1(w, d, 0.0, 1.0); assert(w.child.piece_s == 0.0);
    // Nobody wakes half a probe.
    assert(!successor_wake_blocker(w, d, 1e3).empty() && !successor_wake(w, d, 1e3).ok);
    while (!w.child.whole()) {d.iron_kg = 600.0; successor_step_v1(w, d, 0.0, 10.0); assert(works_valid(w));}
    assert(near(w.heavy_kg(), 0.0) && !w.child.awake);
    for (int i = 0; i < 1000; ++i) successor_step_v1(w, d, 0.0, 10.0);
    assert(!w.child.awake && w.child.pieces == successor_pieces);
    // It leaves with a full tank, and only once it is awake.
    d.gas_kg = successor_gas_kg - 10.0;
    assert(!successor_release(w) && !successor_wake_blocker(w, d, 9.0).empty() && successor_wake_blocker(w, d, 10.0).empty());
    const auto woke = successor_wake(w, d, 10.0);
    assert(woke.ok && woke.gas_kg == 10.0 && w.child.awake && d.gas_kg == 0.0 && w.paid_gas_kg == 10.0 && works_valid(w));
    assert(!successor_wake(w, d, 1e3).ok && successor_release(w) && !successor_release(w) && w.child.gone_s == 0.0);
    successor_step_v1(w, d, 0.0, 2.5); assert(w.child.gone_s == 2.5 && works_valid(w));

    // One step better than its maker, in the one thing chosen, and no worse in the rest.
    const auto plain = successor_form(""), fast = successor_form("engine"), sharp = successor_form("eye"), wide = successor_form("hold");
    assert(plain.exhaust_mps == whole_craft_mended.exhaust_mps && plain.sight == 1.0 && plain.hold == 1.0);
    assert(fast.exhaust_mps > plain.exhaust_mps && fast.sight == 1.0 && sharp.sight > 1.0 && sharp.hold == 1.0 && wide.hold > 1.0 && wide.exhaust_mps == plain.exhaust_mps);
    assert(successor_reach_mps(fast) > successor_reach_mps(plain));

    // Forged.
    for (int k = 0; k < 9; ++k) {
        DockWorks b = w;
        if (k == 0) b.trips[3] = 2;                 // metal nobody fetched
        if (k == 1) b.child.name = "";
        if (k == 2) b.child.better = "wings";
        if (k == 3) b.child.pieces = 7;
        if (k == 4) b.child.pieces = 5;             // awake in part
        if (k == 5) b.child.awake = false;          // gone asleep
        if (k == 6) b.child.gone_s = -2.0;
        if (k == 7) b.child.piece_s = 5.0;          // more to do on a whole one
        if (k == 8) b.engine = false;
        assert(!works_valid(b));
    }
    std::printf("FIRST_SUCCESSOR_UNIT_OK built in %.0f min, reach %.0f m/s, with the better engine %.0f m/s\n", successor_pieces * successor_piece_s / 60.0, successor_reach_mps(plain), successor_reach_mps(fast));
}
