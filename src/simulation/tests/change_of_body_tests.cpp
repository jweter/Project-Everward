// Change of Body Mk I (change_of_body.hpp): the player moves into the probe the dock has built.
#undef NDEBUG
#include "everward/simulation/change_of_body.hpp"
#include <cassert>
#include <cstdio>
using namespace everward::simulation;

static bool near(double a, double b) {return std::abs(a - b) < 1e-9;}
static bool near(const std::array<double, 3>& a, const std::array<double, 3>& b, double most) {return std::hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]) < most;}

int main() {
    // A dock with a second probe in its ring, whole and dark.
    DockWorks w; SpaceDock d;
    d.print_s = builder_print_s; d.pieces = dock_pieces;
    w.probes = {{3, -1, 0.0}}; w.seen = {true, true, true, true};
    w.freighters = {{}}; w.trips = {0, 0, 0, 3}; w.engine = true;
    assert(!body_blocker(w, d, 1e3).empty());                  // nothing there to move into
    assert(successor_begin(w, "hold", "look", "Ada") && !body_blocker(w, d, 1e3).empty());
    while (!w.child.whole()) {d.iron_kg = 600.0; successor_step_v1(w, d, 0.0, 10.0);}
    const double iron = w.cost_iron_kg(), heavy = w.heavy_kg();

    // It takes a full tank, like waking it does. Somebody who is awake is not a body to move into.
    d.gas_kg = successor_gas_kg - 10.0;
    assert(!body_blocker(w, d, 9.0).empty() && body_blocker(w, d, 10.0).empty());
    {DockWorks one = w; SpaceDock k = d; assert(successor_wake(one, k, 10.0).ok && !body_blocker(one, k, 1e3).empty() && !body_take(one, k, 1e3).ok);}
    const auto took = body_take(w, d, 10.0);
    assert(took.ok && near(took.gas_kg, 10.0) && near(d.gas_kg, 0.0) && near(w.paid_gas_kg, 10.0));
    assert(w.body.name == "Ada" && w.body.better == "hold" && !w.child.begun() && works_valid(w));
    // What it cost stays spent, and the ring is free for another.
    assert(near(w.cost_iron_kg(), iron) && near(w.heavy_kg(), heavy) && successor_blocker(w).empty());
    assert(successor_begin(w, "eye", "dock", "Eve") && works_valid(w));
    // Once is enough: the next one is for somebody else.
    {DockWorks two = w; SpaceDock k = d; two.trips[3] = 9; while (!two.child.whole()) {k.iron_kg = 600.0; successor_step_v1(two, k, 0.0, 10.0);} k.gas_kg = 400.0;
     assert(!body_blocker(two, k, 1e3).empty() && successor_wake(two, k, 0.0).ok && works_valid(two));}

    // It hangs in the middle of the ring, nose outward, touching nothing.
    const auto s = body_in_ring(successor_gas_kg);
    const auto o = dock_frame();
    assert(near(flight_to_world(s.attitude, {1.0, 0.0, 0.0}), o.out, 1e-9) && near(flight_to_world(s.attitude, {0.0, 0.0, 1.0}), o.up, 1e-9));
    assert(flight_still(s) && s.gas_kg == successor_gas_kg && dock_touch(s, dock_pieces + 1).gap_m > 3.0 && rock_gap_m(s) > 5.0);

    // Lighter than the old one, and quicker for it. The better engine wastes less gas.
    const auto plain = body_craft("eye"), fast = body_craft("engine");
    assert(plain.thrust_n[0] / (successor_dry_kg + successor_gas_kg) > 1.2 * whole_craft_mended.thrust_n[0] / 3400.0);
    assert(fast.exhaust_mps > plain.exhaust_mps && near(plain.exhaust_mps, whole_craft_mended.exhaust_mps) && fast.thrust_n == plain.thrust_n);
    assert(voyage_need_kg(-1, 3, 104.0, 1172.0, fast.exhaust_mps) < voyage_need_kg(-1, 3, 104.0, 1172.0) && voyage_need_kg(-1, 2, 104.0, 1172.0) < successor_gas_kg);

    // The old one floats where it was left, and is solid.
    LegacyBody old{whole_home(0.0), 120.0, true};
    assert(near(old.dig_kgps(), legacy_dig_kgps)); old.digs = false; assert(old.dig_kgps() == 0.0);
    FlightState by = old.at; by.position_m[2] += 10.0;
    assert(near(legacy_touch(by, old.at).gap_m, 10.0 - 2.0 * flight_hull_radius_m));
    assert(legacy_contact_v1(by, old.at) == 0.0);
    by.position_m[2] = old.at.position_m[2] + 2.5; by.velocity_mps = {0.0, 0.0, -0.5};
    assert(near(legacy_contact_v1(by, old.at), 0.5) && by.velocity_mps[2] > 0.0 && legacy_touch(by, old.at).gap_m > -1e-9);
    // Across it, nose to its side, and end to end.
    const double yaw = 0.25 * std::numbers::pi;
    FlightState cross = old.at; cross.attitude = {std::cos(yaw), 0.0, 0.0, std::sin(yaw)}; cross.position_m[2] += 3.0;
    old.at.attitude = {1.0, 0.0, 0.0, 0.0};
    assert(near(legacy_touch(cross, old.at).gap_m, 3.0 - 2.0 * flight_hull_radius_m));
    FlightState ahead = old.at; ahead.position_m[0] += 20.0;
    assert(near(legacy_touch(ahead, old.at).gap_m, 20.0 - hull_long_m));

    // Forged.
    for (int k = 0; k < 6; ++k) {
        DockWorks b = w;
        if (k == 0) b.body.pieces = 5;
        if (k == 1) b.body.better = "wings";
        if (k == 2) b.body.awake = false;
        if (k == 3) b.body.gone_s = 4.0;
        if (k == 4) b.trips[3] = 2;
        if (k == 5) b.engine = false;
        assert(!works_valid(b));
    }
    std::printf("CHANGE_OF_BODY_UNIT_OK the new one weighs %.0f kg empty\n", successor_dry_kg);
    {   // Leaving one for the other: almost still, and out of the ring.
        FlightState s = body_in_ring(100.0);
        assert(in_ring(s) && slow_enough_to_leave(s));
        const auto out = dock_frame().out;
        for (std::size_t i = 0; i < 3; ++i) s.position_m[i] += 13.0 * out[i];
        assert(!in_ring(s));
        s.velocity_mps = {0.2, 0.0, 0.0}; assert(!slow_enough_to_leave(s));
        s.velocity_mps = {}; s.rate_rps = {0.0, 0.1, 0.0}; assert(!slow_enough_to_leave(s));
    }
}
