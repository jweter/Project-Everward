// Free flight Mk I (free_flight.hpp): the player steers a mass with jets, in orbit.
#undef NDEBUG
#include "everward/simulation/free_flight.hpp"
#include <cassert>
#include <cmath>
#include <cstdio>
#include <limits>
using namespace everward::simulation;

namespace {
constexpr double deg = 3.14159265358979323846 / 180.0;
FlightState fly(FlightState s, const FlightCommand& c, const FlightScheme& k, double seconds, double dry = 1500.0) {
    for (int i = 0, n = static_cast<int>(std::lround(seconds / flight_step_s)); i < n; ++i) s = flight_step_v1(s, c, k, dry);
    return s;
}
double len(const std::array<double, 3>& v) { return std::sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2]); }
}  // namespace

int main() {
    const auto& six = flight_schemes[0]; const auto& assist = flight_schemes[1];
    FlightState rest; rest.gas_kg = 40.0;

    // Nothing pressed, nothing happens, and no gas goes.
    auto s = fly(rest, {}, assist, 60.0);
    assert(len(s.position_m) == 0.0 && len(s.rate_rps) == 0.0 && s.gas_kg == 40.0);

    // Drift: let go of the thrust and the probe keeps its speed, whichever way it faces.
    FlightCommand forward; forward.push[0] = 1.0;
    const auto pushed = fly(rest, forward, six, 5.0);
    assert(pushed.velocity_mps[0] > 1.0 && std::abs(pushed.velocity_mps[1]) < 1e-9 && pushed.gas_kg < 40.0);
    auto drift = fly(pushed, {}, six, 30.0);
    assert(drift.velocity_mps == pushed.velocity_mps && drift.gas_kg == pushed.gas_kg);
    assert(std::abs(drift.position_m[0] - pushed.position_m[0] - 30.0 * pushed.velocity_mps[0]) < 1e-6);

    // Mass counts: a loaded probe answers the same thrust more slowly.
    assert(fly(rest, forward, six, 5.0, 3000.0).velocity_mps[0] < 0.6 * pushed.velocity_mps[0]);

    // Spin builds up, carries on, and is capped.
    FlightCommand yaw; yaw.turn[2] = 1.0;
    const auto spun = fly(rest, yaw, six, 1.0);
    assert(spun.rate_rps[2] > 5.0 * deg && len(fly(spun, {}, six, 20.0).rate_rps) == len(spun.rate_rps));
    assert(fly(rest, yaw, six, 60.0).rate_rps[2] <= six.rate_max_rps + 1e-9);

    // Six degrees: turn to face left, push, and it goes left.
    auto left = rest;
    left.attitude = {std::cos(45.0 * deg), 0.0, 0.0, std::sin(45.0 * deg)};
    left = fly(left, forward, six, 2.0);
    assert(left.velocity_mps[1] > 0.4 && std::abs(left.velocity_mps[0]) < 1e-9);
    for (int axis = 0; axis < 3; ++axis) for (const double sign : {-1.0, 1.0}) {
        FlightCommand c; c.push[axis] = sign;
        assert(sign * fly(rest, c, six, 1.0).velocity_mps[axis] > 0.05);
        FlightCommand t; t.turn[axis] = sign;
        assert(sign * fly(rest, t, six, 1.0).rate_rps[axis] > 1.0 * deg);
    }

    // Flight assist: let go and the spin and the sideways drift stop, at a price in gas. Speed
    // the way it faces stays, so coasting is free.
    const auto coast = fly(fly(rest, forward, assist, 4.0), {}, assist, 60.0);
    const auto unassisted = fly(fly(rest, forward, six, 4.0), {}, six, 60.0);
    assert(coast.velocity_mps[0] == unassisted.velocity_mps[0] && coast.gas_kg == unassisted.gas_kg);
    FlightCommand sideways; sideways.push = {0.0, 1.0, -1.0};
    const auto calm = fly(fly(rest, sideways, assist, 4.0), {}, assist, 60.0);
    assert(len(calm.velocity_mps) < 0.01 && calm.gas_kg < fly(fly(rest, sideways, six, 4.0), {}, six, 60.0).gas_kg);
    // Turned away, what was speed ahead is drift, and goes.
    auto turned = coast; turned.attitude = {std::cos(45.0 * deg), 0.0, 0.0, std::sin(45.0 * deg)};
    assert(len(fly(turned, {}, assist, 60.0).velocity_mps) < 0.01);
    assert(len(fly(spun, {}, assist, 20.0).rate_rps) < 0.05 * deg);

    // The brake stops everything in every scheme, without overshooting.
    FlightCommand brake; brake.brake = true;
    for (const auto& k : flight_schemes) {
        FlightCommand mess; mess.push = {1.0, -1.0, 1.0}; mess.turn = {1.0, 1.0, -1.0};
        const auto stopped = fly(fly(rest, mess, k, 4.0), brake, k, 60.0);
        assert(len(stopped.velocity_mps) < 0.01 && len(stopped.rate_rps) < 0.05 * deg);
        const auto gas = stopped.gas_kg;
        assert(gas - fly(stopped, brake, k, 60.0).gas_kg < 0.05);
    }

    // No gas, no push. The last of it never goes below nothing.
    auto dry = rest; dry.gas_kg = 0.5;
    dry = fly(dry, forward, six, 60.0);
    assert(dry.gas_kg == 0.0 && dry.velocity_mps[0] > 0.0);
    assert(fly(dry, forward, six, 5.0).velocity_mps == dry.velocity_mps);

    // A long tumble keeps a proper attitude, and the same keys give the same flight.
    FlightCommand tumble; tumble.turn = {1.0, 0.7, -0.4}; tumble.push = {0.3, 0.0, 0.2};
    const auto a = fly(rest, tumble, six, 300.0), b = fly(rest, tumble, six, 300.0);
    double q = 0.0; for (const double x : a.attitude) q += x * x;
    assert(std::abs(q - 1.0) < 1e-9 && a.position_m == b.position_m && a.attitude == b.attitude);

    // Nonsense in, nothing out.
    FlightCommand bad; bad.push[0] = std::numeric_limits<double>::quiet_NaN(); bad.turn[1] = 1e9;
    const auto after = fly(rest, bad, six, 1.0);
    assert(std::isfinite(after.position_m[0]) && after.velocity_mps[0] == 0.0 && after.rate_rps[1] <= six.rate_max_rps + 1e-9);

    // The other half of the probe floats ahead: solid, and slow enough hands can come alongside.
    {
        const auto gap0 = stern_gap_m(rest);
        assert(gap0 > 150.0 && gap0 < 400.0 && !stern_reached(rest));
        // Straight at its middle, far too fast: it bounces off and never gets inside.
        auto ram = rest;
        double far = 0.0; for (int i = 0; i < 3; ++i) far += stern_centre_m[i] * stern_centre_m[i];
        far = std::sqrt(far);
        for (int i = 0; i < 3; ++i) ram.velocity_mps[i] = stern_centre_m[i] / far * 6.0;
        double nearest = 1e9, hit = 0.0;
        for (int i = 0; i < 60 * 90; ++i) {
            ram = flight_step_v1(ram, {}, six, 1500.0);
            hit = std::max(hit, stern_contact_v1(ram));
            nearest = std::min(nearest, stern_gap_m(ram));
        }
        assert(hit > 2.0 && nearest > -1e-9 && len(ram.velocity_mps) < 6.0);
        // At rest beside the torn end is arriving; racing past it is not.
        auto beside = rest;
        for (int i = 0; i < 3; ++i) beside.position_m[i] = stern_centre_m[i] - stern_axis[i] * (stern_half_length_m + 4.0);
        assert(stern_reached(beside));
        beside.velocity_mps = {1.5, 0.0, 0.0};
        assert(!stern_reached(beside));
        // A gentle touch leaves no speed into the hull, and standing clear costs nothing.
        auto clear = rest; assert(stern_contact_v1(clear) == 0.0 && clear.position_m == rest.position_m);
    }

    std::printf("FREE_FLIGHT_UNIT_OK 5 s forward: %.2f m/s for %.2f kg\n", pushed.velocity_mps[0], 40.0 - pushed.gas_kg);
}
