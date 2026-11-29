#include "everward/simulation/solar_power.hpp"

#undef NDEBUG
#include <cassert>
#include <cmath>
#include <iostream>
#include <limits>

using everward::simulation::EulerAttitudeDegrees;
using everward::simulation::SolarArray;
using everward::simulation::Vector3d;
using everward::simulation::SolarEnvironment;
using everward::simulation::mark1_solar_array;
using everward::simulation::solar_capacity_w;
using everward::simulation::solar_generation_w;
using everward::simulation::solar_incidence_cosine;
using everward::simulation::best_gimbal_rad;
using everward::simulation::gimballed_local_normal;
using everward::simulation::best_solar_aim;
using everward::simulation::sun_in_probe_frame;
using everward::simulation::slew_toward;
using everward::simulation::track_sun;

// A fitted probe under a star: what a scenario configures, never a default.
static SolarEnvironment lit() {
    SolarEnvironment env{};
    env.irradiance_w_per_m2 = everward::simulation::kSolarConstantWPerM2;
    return env;
}

static bool nearly(double a, double b, double eps = 1e-9) {
    return std::fabs(a - b) <= eps;
}

int main() {
    const EulerAttitudeDegrees level{0.0, 0.0, 0.0};

    // Square to the star, undamaged, nothing in the way: the full product of the factors and nothing else.
    {
        SolarArray array = mark1_solar_array();          // 6 m^2 at 22%
        SolarEnvironment env = lit();      // 1361 W/m^2, sun straight up (+z), clear
        const double expected = 1361.0 * 6.0 * 0.22;
        assert(nearly(solar_generation_w(array, env, level), expected, 1e-6));
        assert(nearly(solar_capacity_w(array, env), expected, 1e-6));
        assert(nearly(solar_incidence_cosine(array, env, level), 1.0));
    }

    // Damage scales generation and nothing else. This is the rule the rest of the probe follows -- thrust by
    // propulsion, scan time by sensors -- so a half-wrecked array is worth half the watts.
    {
        SolarArray array = mark1_solar_array();
        SolarEnvironment env = lit();
        const double full = solar_generation_w(array, env, level);
        array.integrity = 0.5;
        assert(nearly(solar_generation_w(array, env, level), full * 0.5, 1e-6));
        array.integrity = 0.0;
        assert(nearly(solar_generation_w(array, env, level), 0.0));
        // The array's best possible output does not fall just because it is damaged: that is what tells a player
        // the difference between a broken panel and a badly aimed one.
        assert(solar_capacity_w(array, env) > 0.0);
    }

    // Area is the trait with no ceiling, and it scales linearly: doubling the panels doubles the power. This is
    // the owner's "always increasable" requirement expressed as arithmetic, so no upgrade can hit a wall here.
    {
        SolarEnvironment env = lit();
        SolarArray small = mark1_solar_array();
        SolarArray large = mark1_solar_array();
        large.area_m2 = small.area_m2 * 2.0;
        assert(nearly(solar_generation_w(large, env, level), solar_generation_w(small, env, level) * 2.0, 1e-6));
        SolarArray huge = mark1_solar_array();
        huge.area_m2 = 1.0e6;
        assert(solar_generation_w(huge, env, level) > solar_generation_w(large, env, level));
        assert(std::isfinite(solar_generation_w(huge, env, level)));
    }

    // Orientation matters: edge-on and facing away both generate nothing, and never a negative figure. A panel
    // turned away from the star must not quietly drain the reserve.
    {
        SolarArray array = mark1_solar_array();
        SolarEnvironment env = lit();
        const EulerAttitudeDegrees edge_on{0.0, 90.0, 0.0};   // pitch the +z face to the horizon
        assert(nearly(solar_generation_w(array, env, edge_on), 0.0, 1e-9));
        const EulerAttitudeDegrees upside_down{0.0, 180.0, 0.0};
        assert(nearly(solar_generation_w(array, env, upside_down), 0.0));
        assert(solar_generation_w(array, env, upside_down) >= 0.0);
        // Half-turned is the cosine, not a cliff.
        const EulerAttitudeDegrees tilted{0.0, 60.0, 0.0};
        const double cosine = solar_incidence_cosine(array, env, tilted);
        assert(cosine > 0.49 && cosine < 0.51);
    }

    // Stowed panels catch nothing however perfect the conditions, and shadow scales smoothly to nothing. Raising
    // occlusion is how night will arrive, so it has to be a factor rather than a special case.
    {
        SolarArray array = mark1_solar_array();
        SolarEnvironment env = lit();
        array.deployed = false;
        assert(nearly(solar_generation_w(array, env, level), 0.0));
        array.deployed = true;
        const double full = solar_generation_w(array, env, level);
        env.occlusion = 0.5;
        assert(nearly(solar_generation_w(array, env, level), full * 0.5, 1e-6));
        env.occlusion = 1.0;
        assert(nearly(solar_generation_w(array, env, level), 0.0));
        env.occlusion = 0.0;
        env.irradiance_w_per_m2 = 0.0;   // no star in reach
        assert(nearly(solar_generation_w(array, env, level), 0.0));
    }

    // Nonsense inputs produce no power rather than impossible power. Inventing energy from bad data is the one
    // failure here that would matter, because the energy balance is what keeps the probe alive.
    {
        SolarEnvironment env = lit();
        SolarArray bad = mark1_solar_array();
        bad.area_m2 = std::nan("");
        assert(nearly(solar_generation_w(bad, env, level), 0.0));
        bad = mark1_solar_array();
        bad.efficiency = std::numeric_limits<double>::infinity();
        assert(nearly(solar_generation_w(bad, env, level), 0.0));   // rejected, not clamped into free power
        bad = mark1_solar_array();
        bad.area_m2 = -5.0;
        assert(nearly(solar_generation_w(bad, env, level), 0.0));
        bad = mark1_solar_array();
        bad.integrity = 2.0;   // clamped, never a bonus
        SolarArray healthy = mark1_solar_array();
        assert(nearly(solar_generation_w(bad, env, level), solar_generation_w(healthy, env, level), 1e-6));
        SolarEnvironment bad_env = lit();
        bad_env.sun_direction = {0.0, 0.0, 0.0};
        assert(nearly(solar_generation_w(healthy, bad_env, level), 0.0));
        bad_env = lit();
        bad_env.occlusion = -3.0;   // clamped, never a bonus
        assert(nearly(solar_generation_w(healthy, bad_env, level), solar_generation_w(healthy, env, level), 1e-6));
        bad_env = lit();
        bad_env.irradiance_w_per_m2 = std::nan("");
        assert(nearly(solar_generation_w(healthy, bad_env, level), 0.0));
    }

    // The arrays turn about the probe's long axis to follow the star without the hull moving (owner
    // direction 2026-11-29). Everything below is about that gimbal.
    {
        const EulerAttitudeDegrees level{};
        const double pi = 3.14159265358979323846;
        SolarEnvironment env = lit();

        // A star off the beam, with panels presenting +z at rest: edge-on, so nothing.
        env.sun_direction = {0.0, 1.0, 0.0};
        SolarArray array = mark1_solar_array();
        array.local_normal = {0.0, 0.0, 1.0};
        assert(nearly(solar_generation_w(array, env, level), 0.0));

        // Turn the array a quarter turn and the same probe, in the same attitude, is at full output.
        // That is the whole point of the gimbal: power without manoeuvring.
        array.gimbal_rad = -pi / 2.0;
        const double turned = solar_generation_w(array, env, level);
        assert(turned > 0.0);
        assert(nearly(turned, solar_capacity_w(array, env), 1e-6));

        // best_gimbal_rad finds that angle, so a tracking drive does not have to guess it.
        SolarArray seeking = mark1_solar_array();
        seeking.local_normal = {0.0, 0.0, 1.0};
        seeking.gimbal_rad = best_gimbal_rad(seeking, env, level);
        const double best = solar_generation_w(seeking, env, level);
        assert(nearly(best, solar_capacity_w(seeking, env), 1e-6));

        // ... and it is a true maximum, not merely an improvement: no other angle beats it.
        for (int i = 0; i < 360; ++i) {
            SolarArray swept = seeking;
            swept.gimbal_rad = static_cast<double>(i) * pi / 180.0;
            assert(solar_generation_w(swept, env, level) <= best + 1e-9);
        }

        // Turning the array is not a way to steer. The gimbal changes watts and nothing else -- no force,
        // torque or attitude appears anywhere in this header's outputs -- so chasing the sun can never
        // gain or lose the probe its attitude. That belongs to the thrusters alone.
        SolarArray spun = seeking;
        spun.gimbal_rad += 2.0;
        assert(solar_generation_w(spun, env, level) <= best + 1e-9);
        assert(nearly(solar_capacity_w(spun, env), solar_capacity_w(seeking, env), 1e-9));

        // With the star straight down the rotation axis, every angle is equally poor. A tracking drive
        // must hold still there rather than hunt back and forth forever.
        SolarEnvironment axial = lit();
        axial.sun_direction = {1.0, 0.0, 0.0};
        SolarArray held = mark1_solar_array();
        held.local_normal = {0.0, 0.0, 1.0};
        held.gimbal_rad = 0.77;
        assert(nearly(best_gimbal_rad(held, axial, level), 0.77, 1e-12));

        // A non-finite angle presents the unrotated face rather than poisoning the normal with NaN.
        SolarArray broken = mark1_solar_array();
        broken.local_normal = {0.0, 0.0, 1.0};
        broken.gimbal_rad = std::nan("");
        const auto n = gimballed_local_normal(broken);
        assert(nearly(n.z, 1.0) && nearly(n.y, 0.0));
    }

    // Two axes, aimed automatically. The arrays turn about the long axis AND tilt fore and aft, and the
    // drive does it without the player (owner direction 2026-11-29).
    {
        const EulerAttitudeDegrees level{};
        const double pi = 3.14159265358979323846;

        // A star dead ahead, straight down the probe's +x axis. The gimbal alone can never reach it --
        // rotating about x cannot move a face toward x -- so this is exactly the case tilt exists for.
        SolarEnvironment ahead = lit();
        ahead.sun_direction = {1.0, 0.0, 0.0};
        SolarArray array = mark1_solar_array();
        array.local_normal = {0.0, 0.0, 1.0};
        assert(nearly(solar_generation_w(array, ahead, level), 0.0));

        const auto aim = best_solar_aim(array, ahead, level);
        SolarArray aimed = array;
        aimed.gimbal_rad = aim.gimbal_rad;
        aimed.tilt_rad = aim.tilt_rad;
        assert(nearly(solar_generation_w(aimed, ahead, level), solar_capacity_w(aimed, ahead), 1e-6));
        assert(nearly(std::fabs(aim.tilt_rad), pi / 2.0, 1e-9));   // a quarter turn of tilt, as expected

        // The aim is a true maximum over BOTH axes, not just better than where it started.
        const double best = solar_generation_w(aimed, ahead, level);
        for (int i = 0; i < 72; ++i) {
            for (int j = 0; j < 72; ++j) {
                SolarArray swept = array;
                swept.gimbal_rad = static_cast<double>(i) * 5.0 * pi / 180.0;
                swept.tilt_rad = static_cast<double>(j) * 5.0 * pi / 180.0;
                assert(solar_generation_w(swept, ahead, level) <= best + 1e-9);
            }
        }

        // Stars from several directions: the drive squares up to every one of them.
        const Vector3d directions[] = {
            {1.0, 0.0, 0.0}, {-1.0, 0.0, 0.0}, {0.0, 1.0, 0.0},
            {0.0, -1.0, 0.0}, {0.0, 0.0, 1.0}, {0.6, -0.5, 0.62},
        };
        for (const auto& dir : directions) {
            SolarEnvironment env = lit();
            env.sun_direction = dir;
            SolarArray a = mark1_solar_array();
            a.local_normal = {0.0, 0.0, 1.0};
            const auto best_aim = best_solar_aim(a, env, level);
            a.gimbal_rad = best_aim.gimbal_rad;
            a.tilt_rad = best_aim.tilt_rad;
            assert(nearly(solar_generation_w(a, env, level), solar_capacity_w(a, env), 1e-6));
        }

        // It works from a tilted hull too, which is the point of solving in the probe's own frame.
        {
            const EulerAttitudeDegrees tipped{40.0, -25.0, 15.0};
            SolarEnvironment env = lit();
            env.sun_direction = {0.3, 0.8, -0.52};
            SolarArray a = mark1_solar_array();
            a.local_normal = {0.0, 0.0, 1.0};
            const auto best_aim = best_solar_aim(a, env, tipped);
            a.gimbal_rad = best_aim.gimbal_rad;
            a.tilt_rad = best_aim.tilt_rad;
            assert(nearly(solar_generation_w(a, env, tipped), solar_capacity_w(a, env), 1e-6));
        }

        // The drive is rate limited: one short step moves toward the aim without reaching it.
        SolarArray tracking = mark1_solar_array();
        tracking.local_normal = {0.0, 0.0, 1.0};
        const SolarArray one_step = track_sun(tracking, ahead, level, 0.1);
        assert(one_step.gimbal_tracking);
        assert(std::fabs(one_step.tilt_rad) > 0.0);
        assert(std::fabs(one_step.tilt_rad) < pi / 2.0);
        assert(nearly(std::fabs(one_step.tilt_rad), 0.035, 1e-9));   // 0.35 rad/s for 0.1 s

        // Run it and it arrives, then holds: tracking converges rather than oscillating.
        SolarArray running = tracking;
        for (int i = 0; i < 400; ++i) {
            running = track_sun(running, ahead, level, 1.0 / 60.0);
        }
        assert(nearly(solar_generation_w(running, ahead, level), solar_capacity_w(running, ahead), 1e-6));
        const SolarArray settled = track_sun(running, ahead, level, 1.0 / 60.0);
        assert(nearly(settled.tilt_rad, running.tilt_rad, 1e-9));
        assert(nearly(settled.gimbal_rad, running.gimbal_rad, 1e-9));

        // Stowed arrays do not track, and a zero or negative step changes nothing.
        SolarArray stowed = mark1_solar_array();
        stowed.deployed = false;
        const SolarArray not_tracking = track_sun(stowed, ahead, level, 1.0);
        assert(!not_tracking.gimbal_tracking);
        assert(nearly(not_tracking.tilt_rad, 0.0));
        const SolarArray no_time = track_sun(tracking, ahead, level, 0.0);
        assert(nearly(no_time.tilt_rad, tracking.tilt_rad));

        // Slewing takes the short way round rather than the long way about.
        assert(nearly(slew_toward(3.0, -3.0, 1.0), 3.28318530717958647692, 1e-9));
        assert(nearly(slew_toward(0.0, 0.1, 1.0), 0.1, 1e-12));

        // The sun lands in the probe frame unchanged when the hull is level.
        SolarEnvironment side = lit();
        side.sun_direction = {0.0, 1.0, 0.0};
        const auto local = sun_in_probe_frame(side, level);
        assert(nearly(local.y, 1.0, 1e-9) && nearly(local.x, 0.0, 1e-9));

        // Tracking still returns no force, torque or attitude: aiming the panels cannot fly the probe.
        assert(nearly(solar_capacity_w(running, ahead), solar_capacity_w(tracking, ahead), 1e-9));
    }

    std::cout << "Solar power tests passed\n";
    return 0;
}
