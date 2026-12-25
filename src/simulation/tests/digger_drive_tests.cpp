// Digger Drive Mk I (digger_drive.hpp): a digger steered by hand over the rock, and what the ground there is worth.
#undef NDEBUG
#include "everward/simulation/digger_drive.hpp"
#include <cassert>
#include <cstdio>
using namespace everward::simulation;

int main() {
    // Every seam can be reached, no stone lies on one or on a digger's own patch, and the seams differ.
    for (const auto& s : dock_seams) {
        const auto way = dock_field_way(s.side_m, s.out_m);
        assert(digger_step_blocker(way).empty() && dock_seam_at(way) == &s);
        for (const auto& b : dock_boulders) assert(rock_apart_m(way, dock_field_way(b.side_m, b.out_m)) > s.wide_m + b.size_m);
    }
    for (int i = 0; i < digger_most; ++i) {
        assert(digger_step_blocker(digger_home(i)).empty() && !dock_seam_at(digger_home(i)));
        for (int j = 0; j < i; ++j) assert(rock_apart_m(digger_home(i), digger_home(j)) > digger_room_m);
    }
    // Nobody has touched one: what it digs is what it always was, to the bit.
    DockWorks w; w.diggers = 3; w.order = 1;
    const auto plain = dig_rate(w, 0.4);
    assert(plain.kgps == w.dig_kgps(0.4) && plain.ice == dig_orders[1].ice && plain.iron == dig_orders[1].iron && digger_spots_valid(w));
    // Driven, it digs nothing. It goes where it is steered, at its own speed, and stays on the ground.
    DiggerWheel wheel{0, digger_nose(w, 0)};
    const auto home = digger_at(w, 0);
    assert(dig_rate(w, 0.4, 0).kgps == 0.4 + 2 * digger_dig_kgps);
    wheel.forward = 1;
    for (int i = 0; i < 20; ++i) digger_drive_step_v1(w, wheel, 0.1);
    assert(std::abs(rock_apart_m(home, digger_at(w, 0)) - 2.0 * digger_drive_mps) < 0.15);
    double dot = 0.0, n = 0.0; for (std::size_t k = 0; k < 3; ++k) {dot += wheel.nose[k] * w.spots[0].at[k]; n += w.spots[0].at[k] * w.spots[0].at[k];}
    assert(std::abs(dot) < 1e-9 && std::abs(n - 1.0) < 1e-9);
    // Left turns left: up x nose is the left hand.
    wheel.forward = 0; wheel.turn = 1; const auto was = wheel.nose; digger_drive_step_v1(w, wheel, 0.1);
    const auto left = cross3(w.spots[0].at, was);
    assert(wheel.nose[0] * left[0] + wheel.nose[1] * left[1] + wheel.nose[2] * left[2] > 0.05);
    // Straight on it never leaves its cable, never climbs the dock, a stone or another digger, and always says why.
    for (int way = 0; way < 24; ++way) {
        DockWorks d; d.diggers = 3; DiggerWheel h{1, digger_nose(d, 1)}; h.turn = 1;
        for (int i = 0; i < way * 4; ++i) digger_drive_step_v1(d, h, 0.0625);
        h.turn = 0; h.forward = 1; bool stopped = false;
        for (int i = 0; i < 1200 && !stopped; ++i) {
            stopped = !digger_drive_step_v1(d, h, 0.1);
            assert(digger_spots_valid(d) && digger_step_blocker(digger_at(d, 1)).empty());
            for (int j = 0; j < 3; j += 2) assert(rock_apart_m(digger_at(d, 1), digger_at(d, j)) >= digger_room_m - 1e-9);
        }
        assert(stopped && !h.stopped.empty());
        h.forward = -1; assert(digger_drive_step_v1(d, h, 0.1) && h.stopped.empty());   // and it can back away
        for (int i = 0; i < 1000 && digger_away(d, 1); ++i) {digger_return_v1(d, -1, 0.1); assert(digger_spots_valid(d));}
        assert(!digger_away(d, 1));                                                     // and it finds home, round the stones
    }
    // Let go without a word, it crawls back to where it dug, and digs again.
    for (int i = 0; i < 1000 && digger_away(w, 0); ++i) digger_return_v1(w, -1, 0.1);
    assert(!digger_away(w, 0) && rock_apart_m(home, digger_at(w, 0)) < 1e-6 && dig_rate(w, 0.4).kgps == plain.kgps);
    // Shown a seam, it digs twice as much there, and what the seam is made of, whatever the order.
    for (const auto& s : dock_seams) {
        DockWorks d; d.diggers = 1; d.order = s.ice ? 2 : 1;
        d.spots[0].at = dock_field_way(s.side_m, s.out_m); assert(digger_dig_here(d, 0) && !digger_away(d, 0));
        const auto r = dig_rate(d, 0.0); const auto& kind = dig_orders[s.ice ? 1 : 2];
        assert(std::abs(r.kgps - seam_rich * digger_dig_kgps) < 1e-12 && std::abs(r.ice - kind.ice) < 1e-12 && std::abs(r.iron - kind.iron) < 1e-12);
        // Mixed with the dock's own arm the shares are weighed.
        const auto m = dig_rate(d, 0.4); const auto& o = dig_orders[d.order];
        assert(std::abs(m.kgps * m.ice - 0.4 * (kind.ice + o.ice)) < 1e-12 && dig_most_kgps(d, 0.4) >= m.kgps - 1e-12);
    }
    // Forged: off its cable, inside the dock, not on the ground at all, or one that was never made.
    for (int bad = 0; bad < 4; ++bad) {
        DockWorks d; d.diggers = 1;
        d.spots[bad == 3 ? 1 : 0].spot = bad == 0 ? std::array<double, 3>{0.0, 0.0, -1.0} : bad == 1 ? dock_field_way(0.0, 0.0) : bad == 2 ? std::array<double, 3>{0.0, 0.0, 3.0} : digger_home(1);
        assert(!digger_spots_valid(d));
    }
    // Whither: how far to the nearest seam, and which way to turn for it.
    const auto lead = seam_lead(dock_field_way(dock_seams[0].side_m, dock_seams[0].out_m), digger_nose(w, 0));
    assert(lead.seam == 0 && lead.far_m < 0.01);
    std::puts("digger drive tests passed");
}
