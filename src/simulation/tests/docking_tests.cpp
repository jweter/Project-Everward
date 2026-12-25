// Docking Mk I (docking.hpp): the wreck backs onto the half it was torn from.
#undef NDEBUG
#include "everward/simulation/docking.hpp"
#include <cassert>
#include <cstdio>
using namespace everward::simulation;

namespace {
constexpr double dry = 1500.0;
double len(const std::array<double, 3>& v) { return std::sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2]); }
FlightState beside(double along, double left, double up) {
    FlightState s; s.gas_kg = 40.0;
    const std::array<double, 3> side{-stern_axis[1], stern_axis[0], 0.0};
    for (int i = 0; i < 3; ++i) s.position_m[i] = stern_break_m(i) + stern_axis[i] * along + side[i] * left + (i == 2 ? up : 0.0);
    return s;
}
// Seconds until the latches take hold, or -1.
double dock(FlightState& s, double most_s, double& hardest) {
    for (int i = 0; i < static_cast<int>(most_s / flight_step_s); ++i) {
        if (dock_ready(s)) return i * flight_step_s;
        s = dock_step_v1(s, dry);
        hardest = std::max(hardest, stern_contact_v1(s));
    }
    return -1.0;
}
}  // namespace

int main() {
    // The computer flies the last metres from anywhere near the break, whichever way the
    // probe faces, without knocking on the hull, in a time one can watch and for little gas.
    double longest = 0.0, dearest = 0.0;
    int flown = 0;
    for (const double along : {-4.5, -2.0, 0.0, 3.0})
        for (const double left : {-3.5, 0.0, 3.5})
            for (const double up : {-3.0, 0.0, 3.0})
                for (int face = 0; face < 5; ++face) {
                    auto s = beside(along, left, up);
                    if (stern_gap_m(s) < 0.2) continue;
                    const double half = face * 0.7;
                    s.attitude = {std::cos(half), 0.0, face == 4 ? std::sin(half) : 0.0, face == 4 ? 0.0 : std::sin(half)};
                    s.rate_rps = {0.05, -0.08, 0.10};
                    double hardest = 0.0;
                    const double took = dock(s, 240.0, hardest);
                    if (took < 0.0) {
                        std::fprintf(stderr, "never docked from %.1f %.1f %.1f face %d gap %.3f\n", along, left, up, face, stern_gap_m(s));
                        return 1;
                    }
                    assert(hardest < 0.10);
                    longest = std::max(longest, took); dearest = std::max(dearest, 40.0 - s.gas_kg);
                    ++flown;
                }
    assert(flown > 100 && longest < 120.0 && dearest < 8.0);

    // By hand it takes the same: tail first, on the line, slow.
    auto good = docked_state(20.0);
    for (int i = 0; i < 3; ++i) good.position_m[i] -= stern_axis[i] * (stern_half_length_m + flight_hull_radius_m + 0.05 - dock_centres_m);
    assert(dock_ready(good));
    auto bad = good; bad.attitude = {1.0, 0.0, 0.0, 0.0}; assert(!dock_ready(bad));   // nose first
    bad = good; bad.position_m[2] += 0.8; assert(!dock_ready(bad));                   // off the line
    bad = good; bad.velocity_mps = {0.6, 0.8, 0.0}; assert(!dock_ready(bad));         // too fast
    bad = good; for (int i = 0; i < 3; ++i) bad.position_m[i] -= stern_axis[i]; assert(!dock_ready(bad));   // too far

    // The latches draw the halves together and hold them.
    auto s = good;
    for (int i = 0; i < 60 * 6; ++i) s = latch_step_v1(s);
    const auto home = docked_state(20.0);
    for (int i = 0; i < 3; ++i) assert(std::abs(s.position_m[i] - home.position_m[i]) < 1e-6);
    assert(len(s.velocity_mps) == 0.0 && len(s.rate_rps) == 0.0 && dock_closed(s) && !dock_closed(good));
    double q = 0.0; for (int i = 0; i < 4; ++i) q += s.attitude[i] * home.attitude[i];
    assert(std::abs(std::abs(q) - 1.0) < 1e-9);

    // Without gas the computer cannot fly it.
    auto empty = beside(-4.0, 2.0, 0.0); empty.gas_kg = 0.0;
    double none = 0.0;
    assert(dock(empty, 60.0, none) < 0.0);

    // Let go: a push away from the stern, clear of it in the end.
    auto off = undock_state(docked_state(20.0));
    assert(!dock_ready(off) && !dock_closed(off));
    for (int i = 0; i < 60 * 30; ++i) {off = flight_step_v1(off, {}, flight_schemes[1], dry); assert(stern_contact_v1(off) == 0.0);}
    assert(stern_gap_m(off) > 1.0);

    std::printf("DOCKING_UNIT_OK flown=%d longest=%.0f s dearest=%.2f kg\n", flown, longest, dearest);
}
