// Departure Mk I slice 1: gas and time for a launch to orbit (ascent.hpp).
#undef NDEBUG
#include "everward/simulation/ascent.hpp"
#include "everward/simulation/hop_flight.hpp"
#include "everward/simulation/local_gravity.hpp"
#include <cassert>
#include <cmath>
#include <cstdio>
#include <limits>
using namespace everward::simulation;

int main() {
    const double g = crash_site_gravity_mps2;
    assert(std::abs(orbital_speed_mps(g) - 103.92) < 0.01);

    // A mid-range thruster on the stripped wreck.
    const auto mid = ascent_plan_v1(1500.0, 373.0, 0.56, g);
    assert(mid.valid && mid.gas_kg > 270.0 && mid.gas_kg < 320.0);
    // Never cheaper than the ideal rocket, which has no weight to carry.
    const double ideal = 1500.0 * (std::exp(orbital_speed_mps(g) / (373.0 / 0.56)) - 1.0);
    assert(mid.gas_kg > ideal);
    // Gas is what the valve passes over the burn.
    assert(std::abs(mid.gas_kg - 0.56 * mid.burn_s) < 1e-6);
    // The plan flies: that much gas reaches orbital speed, a little less does not.
    assert(ascent_burn_kg_v1(1500.0 + mid.gas_kg, 373.0, 0.56, g) <= mid.gas_kg + 1e-3);
    assert(ascent_burn_kg_v1(1500.0 + mid.gas_kg - 5.0, 373.0, 0.56, g) > mid.gas_kg - 5.0);

    // Lighter wreck, stronger thruster: less gas.
    assert(ascent_plan_v1(1200.0, 373.0, 0.56, g).gas_kg < mid.gas_kg);
    assert(ascent_plan_v1(1500.0, 494.0, 0.65, g).gas_kg < mid.gas_kg);
    // The weakest thruster lifts the wreck but not the wreck and its gas; two of them do.
    assert(!ascent_plan_v1(1500.0, 240.0, 0.40, g).valid);
    assert(ascent_plan_v1(1500.0, 480.0, 0.80, g).valid);
    // A launch is another order of size than the longest hop.
    assert(mid.gas_kg > 50.0 * hop_profile_v1(4.9, 373.0, 0.56, 1500.0, g).gas_kg);

    const double nan = std::numeric_limits<double>::quiet_NaN();
    assert(!ascent_plan_v1(0.0, 373.0, 0.56, g).valid && !ascent_plan_v1(1500.0, nan, 0.56, g).valid);
    assert(!ascent_plan_v1(1500.0, 373.0, 0.0, g).valid && !ascent_plan_v1(1500.0, 373.0, 0.56, 0.0).valid);
    // Where the wreck is during the burn: up over the rim, then along, ending at orbital speed.
    {
        const auto plan = departure_plan_v1(1500.0, 300.0, 0.5, 0.12);
        const auto at0 = departure_state_v1(plan, 0.0), mid = departure_state_v1(plan, plan.burn_s / 2.0), end = departure_state_v1(plan, plan.burn_s);
        assert(at0.height_m == 0.0 && at0.speed_mps == 0.0 && !at0.in_orbit);
        assert(mid.speed_mps > 0.0 && mid.speed_mps < plan.orbit_mps && !mid.in_orbit);
        assert(std::abs(end.speed_mps - plan.orbit_mps) < 1e-9 && end.in_orbit && end.height_m >= ascent_rim_m);
        double height = -1.0, speed = -1.0, along = -1.0;
        for (int i = 0; i <= 200; ++i) {   // never sinks, never slows, never jumps
            const auto s = departure_state_v1(plan, plan.burn_s * i / 200.0);
            assert(s.height_m >= height && s.speed_mps >= speed && s.along_m >= along);
            if (i) assert(s.height_m - height < plan.orbit_mps * plan.burn_s / 200.0 + 1.0);
            height = s.height_m; speed = s.speed_mps; along = s.along_m;
        }
        assert(departure_state_v1(plan, plan.burn_s * 9.0).height_m == end.height_m);
    }
    std::printf("ASCENT_UNIT_OK orbit_mps=%.1f gas_kg=%.1f burn_s=%.0f\n", orbital_speed_mps(g), mid.gas_kg, mid.burn_s);
}
