// Space Dock Mk I (space_dock.hpp, dock_frame.hpp): a builder made of the rock's iron, and what it builds.
#undef NDEBUG
#include "everward/simulation/dock_frame.hpp"
#include <cassert>
#include <cmath>
#include <cstdio>
using namespace everward::simulation;

namespace {
void run(SpaceDock& d, double seconds, double iron, bool near = true, bool power = true) {
    for (double t = 0.0; t < seconds; t += 0.1) dock_build_v1(d, {0.1, iron - d.iron_used_kg(), 1000.0, near, power});
}
}  // namespace

int main() {
    // Nothing without an order, without iron, or away from the rock.
    SpaceDock d;
    run(d, 100.0, 500.0); assert(d.print_s == 0.0);
    d.working = true;
    run(d, 100.0, 30.0); assert(d.print_s == 0.0 && dock_wait(d, 30.0, true).find("40 kg") != std::string::npos);
    run(d, 100.0, 500.0, false); assert(d.print_s == 0.0 && !dock_wait(d, 500.0, false).empty());
    // The builder first, for its iron, and it waits for power.
    run(d, 60.0, 500.0); assert(d.print_s > 59.0 && !d.builder() && d.iron_used_kg() == builder_iron_kg);
    const double begun = d.print_s; run(d, 60.0, 500.0, true, false); assert(d.print_s == begun);
    // What is begun needs no more iron.
    run(d, 125.0, 40.0); assert(d.builder() && d.pieces == 0 && d.piece_s == 0.0);
    assert(dock_valid(d));
    // One piece at a time, each for its iron. Iron for two makes two.
    run(d, 3.0 * dock_piece_s, 40.0 + 2.0 * dock_piece_kg); assert(d.pieces == 2 && d.piece_s == 0.0 && d.working);
    // A piece it has in hand it finishes, though the order is taken back and the probe leaves.
    run(d, 50.0, 500.0); d.working = false;
    assert(d.piece_s > 0.0 && dock_valid(d) && dock_standing(d) == 2);
    run(d, dock_way_s + dock_weld_s - 48.0, 500.0, false); assert(d.pieces == 2 && dock_standing(d) == 3);
    run(d, dock_piece_s, 500.0, false); assert(d.pieces == 3 && d.piece_s == 0.0);
    // The rest, and then it is over by itself.
    d.working = true; run(d, 5.0 * dock_piece_s + 10.0, 500.0);
    assert(d.done() && !d.working && dock_valid(d) && std::abs(d.iron_used_kg() - 280.0) < 1e-9);
    // It digs alone, up to what it holds, and gives only to a probe beside it.
    SpaceDock alone = d; run(alone, 1000.0, 500.0, false);
    assert(alone.gas_kg > 85.0 && alone.gas_kg < 95.0 && alone.given_gas_kg == d.given_gas_kg && alone.iron_kg > 65.0);
    SpaceDock full = alone; run(full, 20000.0, 500.0, false); assert(full.gas_kg == dock_gas_room_kg && full.iron_kg == dock_iron_room_kg && dock_valid(full));
    run(alone, 60.0, 500.0); assert(alone.gas_kg < 0.1 && alone.given_gas_kg > 90.0 && alone.given_iron_kg > 70.0);
    // Forged.
    for (int k = 0; k < 7; ++k) {
        SpaceDock b = d;
        if (k == 0) b.pieces = 9;
        if (k == 1) b.print_s = 10.0;
        if (k == 2) b.piece_s = 5.0;
        if (k == 3) b.gas_kg = 401.0;
        if (k == 4) {b.pieces = 7; b.gas_kg = 1.0;}
        if (k == 5) b.working = true;
        if (k == 6) b.given_iron_kg = std::nan("");
        assert(!dock_valid(b));
    }
    // It stands on the ground, upright, clear of the rock, with room for the probe inside the ring.
    const auto f = dock_frame();
    double dot = 0.0, len = 0.0; for (std::size_t i = 0; i < 3; ++i) {dot += f.up[i] * f.out[i]; len += f.side[i] * f.side[i];}
    assert(std::abs(dot) < 1e-12 && std::abs(len - 1.0) < 1e-12);
    int points = 0; double lowest = 1e9;
    dock_points(dock_pieces, [&](const std::array<double, 3>& p) {
        std::array<double, 3> v{}; for (std::size_t i = 0; i < 3; ++i) v[i] = p[i] - rock_centre_m[i];
        const double far = std::hypot(v[0], v[1], v[2]); for (auto& x : v) x /= far;
        if (points++ >= 5) lowest = std::min(lowest, far - rock_radius_m(v));
    });
    assert(points == 5 + 6 * 7 + 3 && lowest > 1.0);
    // Through the middle without a scratch; into a beam it stops.
    FlightState s = whole_home(40.0);
    const double turn = std::sqrt(0.5);
    s.attitude = {turn, 0.0, 0.0, -turn};   // nose along -y
    const auto centre = [&](double side) {for (std::size_t i = 0; i < 3; ++i) s.position_m[i] = f.base[i] + f.up[i] * dock_ring_up_m + f.side[i] * side + f.out[i] * 0.0;};
    centre(0.0); assert(dock_touch(s, dock_pieces).gap_m > 0.8 && dock_touch(s, 0).gap_m > 1e6);
    centre(dock_ring_m); s.velocity_mps = {f.side[0] * -1.0, f.side[1] * -1.0, f.side[2] * -1.0};
    assert(dock_touch(s, dock_pieces).gap_m < 0.0);
    dock_contact_v1(s, dock_pieces); assert(dock_touch(s, dock_pieces).gap_m >= 0.0);
    std::printf("SPACE_DOCK_UNIT_OK lowest beam %.1f m up, %.0f kg of iron\n", lowest, d.iron_used_kg());
}
