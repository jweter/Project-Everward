// Shipyard Mk I (shipyard.hpp): what may be ordered, what an order waits for, and what each module does.
#undef NDEBUG
#include "everward/simulation/digger_drive.hpp"
#include "everward/simulation/dock_frame.hpp"
#include <cassert>
#include <cstdio>
#include <utility>
using namespace everward::simulation;

int main() {
    // The order of things.
    Shipyard y;
    assert(y.plain() && yard_valid(y, false) && !yard_order(y, false, yard_bot) && !yard_order(y, true, yard_spine) && !yard_order(y, true, 8) && yard_part("castle") == yard_none);
    assert(yard_order(y, true, yard_bot) && yard_valid(y, true) && !yard_valid(y, false));
    for (int i = yard_bot; i < static_cast<int>(yard_modules); ++i) assert(yard_part(yard_id(i)) == i);
    assert(yard_order(y, true, yard_none) && y.plain());

    // An order waits for its metal, the dock's first and then the probe's own, and begins by itself.
    DockWorks w; SpaceDock d; d.print_s = builder_print_s; d.pieces = dock_pieces;
    w.seen = {true, true, true, true}; w.probes.push_back({}); w.freighters.push_back({}); w.engine = true; w.factory.built = true;
    w.trips[3] = 1000; w.paid_iron_kg = 0.0;
    const double heavy = w.heavy_kg();
    assert(yard_order(w.yard, true, yard_bot) && yard_keeps_iron_kg(w, 0.0) == yard_bot_iron_kg && yard_keeps_iron_kg(w, 60.0) == 200.0);
    d.iron_kg = 200.0; yard_step_v1(w, d, 59.0, 1.0); assert(w.yard.making == yard_none && yard_waits_for(w, d, 59.0) == "259 kg of 260 kg of iron are here");
    yard_step_v1(w, d, 60.0, 1.0);
    assert(w.yard.making == yard_bot && d.iron_kg == 0.0 && w.paid_iron_kg == 60.0 && std::abs(heavy - w.heavy_kg() - yard_bot_heavy_kg) < 1e-9);
    // The next may be chosen while this is being built.
    assert(yard_order(w.yard, true, yard_spine) && !yard_order(w.yard, true, yard_hold) && w.yard.next == yard_spine);
    // All of it, in the order of the plan.
    const double arms = 0.2, rock = dig_rate(w, arms).kgps;
    const auto before = dig_rate(w, arms);
    double t = 0.0;
    for (int i = 0; i < static_cast<int>(yard_modules);) {
        d.iron_kg = d.iron_room_kg();
        if (w.yard.next == yard_none && w.yard.making != i && !w.yard.has(i)) assert(yard_order(w.yard, true, i));
        yard_step_v1(w, d, 400.0, 1.0); t += 1.0;
        assert(yard_valid(w.yard, true) && t < 1e6);
        if (w.yard.has(i)) ++i;
    }
    assert(w.yard.whole() && w.yard.least_s() <= t && t < w.yard.least_s() + 60.0);
    assert(d.iron_room_kg() == dock_iron_room_kg + yard_hold_iron_kg && d.gas_room_kg() == dock_gas_room_kg + yard_hold_gas_kg);
    const auto after = dig_rate(w, arms);
    assert(std::abs(after.kgps - rock - 2.0 * yard_drill_kgps) < 1e-12 && std::abs(after.iron - before.iron - yard_refined) < 1e-12 && after.ice == before.ice);
    for (const auto& o : dig_orders) assert(o.ice + o.iron + yard_refined <= 1.0);
    assert(std::abs(heavy - w.heavy_kg() - w.yard.cost_heavy_kg()) < 1e-9);

    // Both expansions can coexist: storage and mining effects must compose.
    const double combined_cost = w.cost_iron_kg();
    w.center.level = 1;
    w.center.done[0] = 1;
    w.center.done[3] = 1;
    center_work_v1(w, d, 0.0, 1.0);
    assert(d.holds == 1 && d.stores == 1);
    assert(d.iron_room_kg() == dock_iron_room_kg + yard_hold_iron_kg + program_store_iron_kg);
    assert(d.gas_room_kg() == dock_gas_room_kg + yard_hold_gas_kg + program_store_gas_kg);
    assert(std::abs(dig_rate(w, arms).kgps - 1.15 * after.kgps) < 1e-12);
    assert(w.cost_iron_kg() > combined_cost);

    // What the center studies by itself leaves the iron for a part that waits for it.
    {
        DockWorks x; SpaceDock y; y.pieces = dock_pieces; x.factory.built = true; x.center.level = 1; x.center.keeps = true;
        y.gas_kg = 400.0; y.iron_kg = yard_iron_kg(yard_bot) - 1.0;
        DockWorks free = x; SpaceDock same = y;
        center_work_v1(free, same, 0.0, 1.0);
        x.yard.next = yard_bot;
        center_work_v1(x, y, 0.0, 1.0);
        assert(free.center.study >= 0 && same.iron_kg < y.iron_kg);
        assert(x.center.study < 0 && y.iron_kg == yard_iron_kg(yard_bot) - 1.0);
    }

    // The child in the ring goes first.
    DockWorks c; c.factory.built = true; c.trips[3] = 1000; c.yard.next = yard_bot; c.child.better = "eye"; c.child.task = "look"; c.child.name = "Ada";
    if (c.child.begun()) {d.iron_kg = 500.0; yard_step_v1(c, d, 0.0, 1.0); assert(c.yard.making == yard_none && yard_keeps_iron_kg(c, 0.0) == 0.0 && yard_waits_for(c, d, 0.0).find("Ada") != std::string::npos);}

    // Forged.
    for (int k = 0; k < 8; ++k) {
        Shipyard b; b.bot = true; b.on[yard_spine] = true;
        assert(yard_valid(b, true));
        if (k == 0) b.bot = false;
        if (k == 1) b.on[yard_refinery] = true;                  // without the radiators
        if (k == 2) b.making = yard_spine;                       // twice
        if (k == 3) b.make_s = 5.0;                              // time on nothing
        if (k == 4) b.making = yard_hold, b.make_s = 1e9;
        if (k == 5) b.next = 99;
        if (k == 6) b.next = yard_engine;
        if (k == 7) b.making = -7;
        assert(!yard_valid(b, true));
    }

    // Where it stands: clear of the rock and of the dock, and nobody flies through it.
    const auto f = yard_frame(); const auto o = dock_frame();
    const auto dot = [](const auto& a, const auto& b) {return a[0] * b[0] + a[1] * b[1] + a[2] * b[2];};
    assert(std::abs(dot(f.up, f.side)) < 1e-9 && std::abs(dot(f.up, f.ahead)) < 1e-9 && std::abs(dot(f.ahead, f.ahead) - 1.0) < 1e-9);
    double nearest = 1e9, lowest = 1e9;
    const auto at = [&](double u, double a, double s) {std::array<double, 3> p{}; for (std::size_t i = 0; i < 3; ++i) p[i] = f.base[i] + f.up[i] * u + f.ahead[i] * a + f.side[i] * s; return p;};
    for (double a = -13.0; a <= 13.0; a += 1.0) {
        const auto p = at(yard_up_m, a, 0.0);
        dock_points(dock_pieces, [&](const auto& q) {nearest = std::min(nearest, std::hypot(p[0] - q[0], p[1] - q[1], p[2] - q[2]));});
        const std::array<double, 3> r{p[0] - rock_centre_m[0], p[1] - rock_centre_m[1], p[2] - rock_centre_m[2]};
        const double h = std::hypot(r[0], r[1], r[2]);
        lowest = std::min(lowest, h - rock_radius_m({r[0] / h, r[1] / h, r[2] / h}));
    }
    std::printf("yard: %.1f m from the dock, %.1f m above the rock, ahead . dock side %.2f\n", nearest, lowest, dot(f.ahead, o.side));
    assert(nearest > yard_ball_m + 3.0 && lowest > 8.0);
    FlightState s; const auto p = at(yard_up_m + 9.0, 1.0, 0.5);
    for (std::size_t i = 0; i < 3; ++i) {s.position_m[i] = p[i]; s.velocity_mps[i] = -2.0 * f.up[i];}
    double hit = 0.0;
    for (int i = 0; i < 400 && hit <= 0.0; ++i) {for (std::size_t k = 0; k < 3; ++k) s.position_m[k] += 0.02 * s.velocity_mps[k]; hit = yard_contact_v1(s);}
    assert(hit > 1.0 && yard_touch(s).gap_m > -1e-3);
    std::printf("SHIPYARD_UNIT_OK whole in %.1f h of work, %.0f kg of iron, %.0f kg of heavy metal\n", w.yard.least_s() / 3600.0, w.yard.cost_iron_kg(), w.yard.cost_heavy_kg());
}
