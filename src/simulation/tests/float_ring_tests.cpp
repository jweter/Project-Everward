// Floating Ring Mk I (float_ring.hpp): made, holding, too hot, let go, back again.
#undef NDEBUG
#include "everward/simulation/old_wrecks.hpp"
#include <cassert>
#include <cstdio>
#include <limits>
using namespace everward::simulation;

int main() {
    constexpr double dt = 1.0 / 60.0, full = 50000.0;
    // Nothing before it is asked for; then the iron, the dock's first, and the time.
    FloatRing r;
    assert(ring_make_v1(r, 500.0, 500.0, dt) == 0.0 && !r.paid() && ring_valid(r, false));
    r.asked = true;
    assert(ring_valid(r, true) && !ring_valid(r, false));
    assert(ring_make_v1(r, 30.0, 29.0, dt) == 0.0 && !r.paid());
    assert(ring_make_v1(r, 40.0, 25.0, dt) == 25.0 && r.own_kg == 35.0 && r.dock_kg == 25.0);
    assert(!ring_step_v1(r, true, full, dt) && ring_valid(r, true));
    while (!r.made()) assert(ring_make_v1(r, 0.0, 0.0, dt) == 0.0);
    assert(ring_valid(r, true));

    // It holds for about eleven seconds from cold. Then it lets go, and only cold does it rise.
    double held = 0.0;
    while (ring_step_v1(r, true, full, dt)) { held += dt; assert(held < 60.0); }
    std::printf("held %.1f s\n", held);
    assert(held > 9.0 && held < 13.0 && r.dropped && r.proven() && ring_valid(r, true) && r.hot() > 0.98);
    double rest = 0.0;
    while (!ring_step_v1(r, true, full, dt)) { rest += dt; assert(rest < 300.0); }   // pushing on does not keep it hot
    std::printf("rested %.1f s\n", rest);
    assert(rest > 25.0 && rest < 90.0 && r.temp_k < ring_back_k + 10.0);
    // Half a minute of burning in pulses never overheats it, as the computer does on a crossing.
    FloatRing p = r; p.temp_k = ring_cold_k;
    for (int k = 0; k < 20; ++k) { for (int i = 0; i < 120; ++i) assert(ring_step_v1(p, true, full, dt)); for (int i = 0; i < 1800; ++i) ring_step_v1(p, false, full, dt); }
    assert(!p.dropped);

    // Without power it lets go as well, and comes back with it.
    FloatRing q = p; q.temp_k = ring_cold_k;
    assert(!ring_step_v1(q, true, ring_spare_j, dt) && q.dropped && ring_valid(q, true));
    assert(!ring_step_v1(q, true, 1.5 * ring_spare_j, dt) && q.dropped);
    assert(ring_step_v1(q, true, 3.0 * ring_spare_j, dt) && !q.dropped);

    // The same gas, more speed: 30% more of both, and the small jets stay as they were.
    const auto plain = whole_craft_mended, good = ring_craft(plain);
    FlightState a; a.gas_kg = 300.0; FlightState b = a;
    FlightCommand ahead; ahead.push[0] = 1.0;
    for (int i = 0; i < 300; ++i) { a = flight_step_v1(a, ahead, flight_schemes[1], 3400.0, nullptr, plain); b = flight_step_v1(b, ahead, flight_schemes[1], 3400.0, nullptr, good); }
    assert(std::abs(a.gas_kg - b.gas_kg) < 1e-9 && std::abs(b.velocity_mps[0] / a.velocity_mps[0] - ring_gain) < 1e-9 && good.thrust_n[1] == plain.thrust_n[1]);
    // Nor do they get more from their gas, also while the ring holds: sideways, turning, and backwards.
    for (int k = 0; k < 3; ++k) {
        FlightCommand both = ahead, alone; (k == 0 ? both.push[1] : k == 1 ? both.turn[2] : both.push[0]) = k == 2 ? -1.0 : 1.0;
        alone = both; if (k < 2) alone.push[0] = 0.0;
        const auto used = [&](const FlightCraft& c, const FlightCommand& cmd) { FlightState f; f.gas_kg = 300.0; return 300.0 - flight_step_v1(f, cmd, flight_schemes[1], 3400.0, nullptr, c).gas_kg; };
        assert(used(good, alone) == used(plain, alone) && std::abs(used(good, both) - used(plain, both)) < 1e-9);
    }
    assert(ring_way_gain > 1.0 && ring_way_gain < ring_gain);

    // What no game can have led to.
    const auto bad = [&](auto change) { auto f = p; change(f); return !ring_valid(f, true); };
    assert(bad([](FloatRing& f) { f.own_kg += 1.0; }) && bad([](FloatRing& f) { f.asked = false; }) && bad([](FloatRing& f) { f.temp_k = 100.0; }) && bad([](FloatRing& f) { f.temp_k = 2000.0; }));
    assert(bad([](FloatRing& f) { f.made_s = 10.0; }) && bad([](FloatRing& f) { f.held_s = 4.0; }) && bad([](FloatRing& f) { f.temp_k = std::numeric_limits<double>::quiet_NaN(); }) && bad([](FloatRing& f) { f.own_kg = f.dock_kg = 0.0; }));

    // Known only from both: the bows that never touched, and the record that still shines.
    OldWrecks w; Voyage v; v.been[static_cast<std::size_t>(wreck_place)] = true;
    w.look_s[wreck_arc] = w.look_s[wreck_core] = wreck_look_s; w.ring.asked = true;
    assert(!w.knows_ring() && !wrecks_valid(w, v));
    w.answered[wreck_core] = true;
    assert(w.knows_ring() && wrecks_valid(w, v));
    std::puts("FLOAT_RING_PASS");
}
