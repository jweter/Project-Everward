// Whole Flight Mk I (whole_flight.hpp): both halves fly as one craft, out to a rock.
#undef NDEBUG
#include "everward/simulation/whole_flight.hpp"
#include <cassert>
#include <cmath>
#include <cstdio>
using namespace everward::simulation;

namespace {
double len(const std::array<double, 3>& v) { return std::hypot(v[0], v[1], v[2]); }
double apart(const std::array<double, 3>& a, const std::array<double, 3>& b) { return std::hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]); }
FlightState fly(FlightState s, const FlightCommand& c, double seconds, const FlightCraft& craft = whole_craft) {
    for (int i = 0, n = static_cast<int>(std::lround(seconds / flight_step_s)); i < n; ++i) s = flight_step_v1(s, c, flight_schemes[1], 1500.0, nullptr, craft);
    return s;
}
}  // namespace

int main() {
    // Welded where it was joined, neither half has moved.
    const auto home = whole_home(46.0);
    assert(apart(whole_front_m(home), docked_state(0.0).position_m) < 1e-9);
    assert(apart(whole_stern_m(home), stern_centre_m) < 1e-9);

    // The stern's engine is far stronger than the wreck's jets, and thriftier.
    FlightCommand ahead; ahead.push[0] = 1.0;
    const auto fast = fly(home, ahead, 5.0), slow = fly(home, ahead, 5.0, flight_wreck);
    assert(len(fast.velocity_mps) > 3.0 * len(slow.velocity_mps));
    assert((home.gas_kg - fast.gas_kg) / len(fast.velocity_mps) < 0.5 * (home.gas_kg - slow.gas_kg) / len(slow.velocity_mps));
    // Backwards it is weaker.
    FlightCommand back; back.push[0] = -1.0;
    assert(len(fly(home, back, 5.0).velocity_mps) < 0.6 * len(fast.velocity_mps));
    // Long and heavy, it turns more slowly.
    FlightCommand yaw; yaw.turn[2] = 1.0;
    assert(fly(home, yaw, 1.0).rate_rps[2] < 0.6 * fly(home, yaw, 1.0, flight_wreck).rate_rps[2] && fly(home, yaw, 1.0).rate_rps[2] > 0.03);

    // The rock: lumpy, but one piece, everywhere between its smallest and largest radius.
    double least = 1e9, most = 0.0;
    for (int i = 0; i < 400; ++i) {
        const double z = 1.0 - 2.0 * (i + 0.5) / 400.0, a = i * 2.399963, r = std::sqrt(1.0 - z * z);
        const double here = rock_radius_m({r * std::cos(a), r * std::sin(a), z});
        const double next = rock_radius_m({r * std::cos(a + 0.01), r * std::sin(a + 0.01), z});
        least = std::min(least, here); most = std::max(most, here);
        assert(std::abs(next - here) < 1.2);
    }
    assert(least > 11.0 && most < 42.0 && most > 1.5 * least);
    // It is out of reach at first, and the probe does not start inside it.
    assert(rock_gap_m(home) > 500.0 && !rock_reached(home));

    // Flown into it from any side, the probe stops at the ground and is thrown back gently.
    for (int i = 0; i < 60; ++i) {
        const double z = 1.0 - 2.0 * (i + 0.5) / 60.0, a = i * 2.399963, r = std::sqrt(1.0 - z * z);
        const std::array<double, 3> way{r * std::cos(a), r * std::sin(a), z};
        auto s = home;
        for (std::size_t k = 0; k < 3; ++k) {s.position_m[k] = rock_centre_m[k] + way[k] * 70.0; s.velocity_mps[k] = -2.0 * way[k];}
        s.attitude = {std::cos(0.3 * i), 0.0, std::sin(0.3 * i) * 0.6, std::sin(0.3 * i) * 0.8};
        double hit = 0.0;
        for (int n = 0; n < 60 * 60; ++n) {s = flight_step_v1(s, {}, flight_schemes[0], 1500.0, nullptr, whole_craft); hit = std::max(hit, rock_contact_v1(s)); assert(rock_gap_m(s) > -1e-6);}
        assert(hit > 0.3 && hit <= 2.0 + 1e-9);
    }
    // Beside it and all but still counts as being there.
    auto there = home;
    const std::array<double, 3> up{0.0, 0.0, 1.0};
    for (std::size_t k = 0; k < 3; ++k) there.position_m[k] = rock_centre_m[k] + up[k] * (rock_radius_m(up) + 14.0);
    assert(rock_reached(there));
    there.velocity_mps[1] = 1.0; assert(!rock_reached(there));

    // Holding level: from any attitude and drift the computer brings it round and still, for the hauler.
    for (int i = 0; i < 40; ++i) {
        auto s = home;
        s.attitude = {std::cos(0.7 * i), std::sin(0.7 * i) * 0.48, std::sin(0.7 * i) * 0.6, std::sin(0.7 * i) * 0.64};
        s.velocity_mps = {0.4, -0.3, 0.2}; s.rate_rps = {0.05, -0.04, 0.03};
        int n = 0;
        while (!whole_level(s) && n < 60 * 120) {s = whole_level_step_v1(s, 1500.0); ++n;}
        assert(whole_level(s) && s.gas_kg > home.gas_kg - 6.0);
    }
    std::printf("WHOLE_FLIGHT_UNIT_OK rock %.0f m off, %.0f to %.0f m thick\n", rock_gap_m(home), 2.0 * least, 2.0 * most);
}
