#pragma once

#include "everward/simulation/compound_contact.hpp"
#include "everward/simulation/types.hpp"

#include <algorithm>
#include <cmath>

namespace everward::simulation {

// Solar generation for a surface-bound or coasting probe (#378, owner direction 2026-11-28: "Big solar panels to
// catch the energy to live").
//
// The probe's energy balance already exists: integrate_energy_balance() applies energy_generation_w against the
// allocated draw every fixed step, and a depleted reserve locks the probe out. What did not exist was any reason
// for that generation figure to change. The comment on energy_generation_w says as much -- it models a constant
// RTG supply because "solar generation would need the star-distance/irradiance model that does not exist yet".
//
// A probe standing on a surface needs far less than an orbital model to make the panels matter: an irradiance
// figure for the body and a direction to the star. That is enough for orientation, damage, shadow and panel area
// to each change the number, which is what turns power into the clock the opening runs on.
//
// This header is deliberately pure: it reads inputs and returns watts. It never moves the probe, never writes
// state, and has no opinion about what spends the energy.

// Defaults are INERT on purpose: no panels, no star. energy_generation_w defaults to 0.0 for exactly this reason
// -- a bare, engine-neutral core has to keep an exact generation-free energy baseline, and every existing timing
// test depends on it. Fitting a probe with panels is something a scenario does deliberately, with the Mark 1
// figures below, not something that happens because a struct was default-constructed.
struct SolarArray {
    double area_m2{0.0};        // total illuminated area with the panels deployed
    double efficiency{0.0};     // 0..1 fraction of incident power converted
    double integrity{1.0};      // 0..1 damage state, repaired like any other component
    Vector3d local_normal{0.0, 0.0, 1.0};   // the face the panels present at gimbal zero, in the probe's frame
    bool deployed{false};       // stowed panels catch nothing

    // The arrays turn about the probe's LONG axis to follow the star, so the panels can be aimed without
    // turning the hull (owner direction 2026-11-29: "the solar fans should rotate around the probe to
    // catch the solar power. But not affect the propulsion, that's what all of the thrusters do").
    //
    // That last clause is a deliberate design decision, not an oversight. A real gimbal spinning this much
    // mass would put a reaction torque into the hull; here it does not, and nothing in this header returns
    // a force or a torque to anyone. Attitude belongs to the thrusters alone, so aiming the panels can
    // never become a way to steer -- and the player can never lose attitude by chasing the sun.
    double gimbal_rad{0.0};     // rotation about +x, the long axis; 0 presents local_normal unchanged
    // ... and TILT fore and aft, so the panels can face a star ahead of or behind the probe rather than
    // only around it (owner direction 2026-11-29: "panels that rotate around the probe but also tilt
    // forward and backward to catch the most energy"). Rotation about the array's own lateral axis,
    // applied BEFORE the gimbal. Together the two axes reach anywhere on the sphere.
    double tilt_rad{0.0};
    bool gimbal_tracking{false};   // true when the drive is holding the array at its best angle
};

struct SolarEnvironment {
    double irradiance_w_per_m2{0.0};        // no star in reach until a scenario places one
    Vector3d sun_direction{0.0, 0.0, 1.0};  // unit vector FROM the probe TOWARD the star
    double occlusion{0.0};                  // 0 clear .. 1 fully shadowed (night, terrain shadow, dust)
};

// The Generation-1 probe as drawn on the canon sheets: two large rigid panels. These are the figures a scenario
// fits to the probe, and the ones an upgrade raises. Area has no ceiling; efficiency approaches one and stops,
// which is why more power means bigger panels rather than better ones.
inline constexpr double kMark1SolarAreaM2 = 6.0;
inline constexpr double kMark1SolarEfficiency = 0.22;
inline constexpr double kSolarConstantWPerM2 = 1361.0;   // at 1 AU
// Opening-only authored effective incident-light curve, not an orbital ephemeris.
// Start at peak light; sunset at 150 s, sunrise at 450 s, repeat at 600 s.
inline constexpr double kAwakeningBatteryCapacityJ=120000.0;
// Opening solar array: up to three earned collectors, each rated at most 8 W.
inline constexpr int kAwakeningCollectorMounts=3;
inline constexpr double kAwakeningCollectorMaxPeakW=8.0;
// The dorsal fan, refolded on ribs cast from the wreck: what is left of its cells, rewired.
inline constexpr double kAwakeningFanPeakW=24.0;
inline constexpr double kAwakeningInitialChargeJ=24000.0;
inline constexpr double kAwakeningFragmentAreaM2=0.5;
inline constexpr double kAwakeningFragmentEfficiency=0.20;
inline constexpr double kAwakeningFragmentIntegrity=0.50;
inline constexpr std::int64_t kAwakeningLightPeriodTicks=600000000;
inline double awakening_irradiance_w_m2(std::int64_t tick, bool above_night = false) noexcept {
    if (above_night) return 1000.0;
    const double phase=static_cast<double>(tick%kAwakeningLightPeriodTicks)/1000000.0;
    return 1000.0*std::max(0.0,1.0-std::min(phase,600.0-phase)/150.0);
}
inline double awakening_fragment_w(std::int64_t tick, bool above_night = false) noexcept {
    return awakening_irradiance_w_m2(tick, above_night)*kAwakeningFragmentAreaM2*kAwakeningFragmentEfficiency*kAwakeningFragmentIntegrity;
}

[[nodiscard]] inline SolarArray mark1_solar_array() noexcept {
    SolarArray array{};
    array.area_m2 = kMark1SolarAreaM2;
    array.efficiency = kMark1SolarEfficiency;
    array.deployed = true;
    return array;
}

// The panel face after the gimbal has turned it, still in the probe's own frame. Rotation is about +x,
// the probe's long axis, which is the axis the arrays ring in the reference sheets.
[[nodiscard]] inline Vector3d tilted_local_normal(const SolarArray& array) noexcept {
    const Vector3d n = array.local_normal;
    if (!std::isfinite(array.tilt_rad)) {
        return n;
    }
    // About the array's lateral axis (+y): the panel face pitches fore and aft.
    const double c = std::cos(array.tilt_rad);
    const double s = std::sin(array.tilt_rad);
    return Vector3d{n.x * c + n.z * s, n.y, -n.x * s + n.z * c};
}


[[nodiscard]] inline Vector3d gimballed_local_normal(const SolarArray& array) noexcept {
    const Vector3d n = tilted_local_normal(array);
    if (!std::isfinite(array.gimbal_rad)) {
        return n;
    }
    const double c = std::cos(array.gimbal_rad);
    const double s = std::sin(array.gimbal_rad);
    return Vector3d{n.x, n.y * c - n.z * s, n.y * s + n.z * c};
}


// The star's direction expressed in the probe's own frame.
//
// Only a local-to-world rotation helper exists, so the inverse is taken a component at a time: the world
// images of the local basis vectors, each dotted with the sun, give that local component. Exact, and it
// avoids a second rotation helper that could drift out of agreement with the first.
[[nodiscard]] inline Vector3d sun_in_probe_frame(
    const SolarEnvironment& environment,
    EulerAttitudeDegrees attitude) noexcept {
    const Vector3d s = environment.sun_direction;
    const double length = std::sqrt(contact_dot(s, s));
    if (length <= 1e-12) {
        return Vector3d{0.0, 0.0, 0.0};
    }
    const Vector3d unit = contact_scale(s, 1.0 / length);
    return Vector3d{
        contact_dot(rotate_local_contact_offset(Vector3d{1.0, 0.0, 0.0}, attitude), unit),
        contact_dot(rotate_local_contact_offset(Vector3d{0.0, 1.0, 0.0}, attitude), unit),
        contact_dot(rotate_local_contact_offset(Vector3d{0.0, 0.0, 1.0}, attitude), unit)};
}


// Where the drive should put the array to face the star squarely.
struct SolarAim {
    double gimbal_rad{0.0};
    double tilt_rad{0.0};
};


// The pair of angles that point the panel face straight at the star.
//
// With both axes the face reaches anywhere on the sphere, so the best aim is not a compromise between
// them -- it is simply "normal = sun", solved rather than searched. Writing the rest normal as
// (sin f0, 0, cos f0) and u = f0 + tilt, the gimballed normal is (sin u, -cos u sin a, cos u cos a), so
// matching it to the star in the probe's frame gives u = asin(sun.x) and a = atan2(-sun.y, sun.z).
//
// Two cases hold the current angles rather than seeking, because in both every angle is equally good and
// a drive chasing a "best" one would hunt back and forth forever: a star straight down the gimbal axis,
// and a mount whose rest normal has a lateral component, which these two axes cannot fully aim.
[[nodiscard]] inline SolarAim best_solar_aim(
    const SolarArray& array,
    const SolarEnvironment& environment,
    EulerAttitudeDegrees attitude) noexcept {
    const SolarAim held{array.gimbal_rad, array.tilt_rad};
    const Vector3d n = array.local_normal;
    if (!std::isfinite(n.x) || !std::isfinite(n.y) || !std::isfinite(n.z) ||
        !std::isfinite(attitude.yaw) || !std::isfinite(attitude.pitch) || !std::isfinite(attitude.roll) ||
        !std::isfinite(array.gimbal_rad) || !std::isfinite(array.tilt_rad)) {
        return held;
    }
    const double n_length = std::sqrt(contact_dot(n, n));
    if (n_length <= 1e-12 || std::fabs(n.y) > 1e-9) {
        return held;
    }
    const Vector3d sun = sun_in_probe_frame(environment, attitude);
    if (std::sqrt(contact_dot(sun, sun)) <= 1e-12) {
        return held;
    }
    const double f0 = std::atan2(n.x / n_length, n.z / n_length);
    const double u = std::asin(std::clamp(sun.x, -1.0, 1.0));
    SolarAim aim{};
    aim.tilt_rad = u - f0;
    if (std::sqrt(sun.y * sun.y + sun.z * sun.z) <= 1e-12) {
        aim.gimbal_rad = array.gimbal_rad;   // star down the gimbal axis: the tilt alone squares it
    } else {
        aim.gimbal_rad = std::atan2(-sun.y, sun.z);
    }
    if (!std::isfinite(aim.gimbal_rad) || !std::isfinite(aim.tilt_rad)) {
        return held;
    }
    return aim;
}


// Advance an angle toward a target by at most `limit`, the short way round.
[[nodiscard]] inline double slew_toward(double current, double target, double limit) noexcept {
    if (!std::isfinite(current) || !std::isfinite(target) || !std::isfinite(limit) || limit <= 0.0) {
        return current;
    }
    constexpr double tau = 6.28318530717958647692;
    double delta = std::fmod(target - current, tau);
    if (delta > tau * 0.5) {
        delta -= tau;
    } else if (delta < -tau * 0.5) {
        delta += tau;
    }
    return current + std::clamp(delta, -limit, limit);
}


// How fast the drive turns the arrays: slow enough to read as a mechanism rather than a teleport, fast
// enough that a manoeuvre does not leave the probe in the dark for long.
inline constexpr double kSolarSlewRadPerS = 0.35;


// The tracking drive, one step.
//
// The player never aims the panels (owner direction 2026-11-29: "That's automatically facing, the player
// doesn't need to control that"), so this runs itself and returns the array as it now stands.
//
// Rate limited on purpose: the arrays MOVE to a new aim rather than snapping to it, so a manoeuvre costs
// a moment of reduced power and the mechanism is something you can watch. It still returns no force, no
// torque and no attitude, so tracking the star can never fly the probe.
[[nodiscard]] inline SolarArray track_sun(
    SolarArray array,
    const SolarEnvironment& environment,
    EulerAttitudeDegrees attitude,
    double dt_s,
    double slew_rad_per_s = kSolarSlewRadPerS) noexcept {
    if (!array.deployed || !std::isfinite(dt_s) || dt_s <= 0.0) {
        array.gimbal_tracking = false;
        return array;
    }
    const SolarAim aim = best_solar_aim(array, environment, attitude);
    const double limit = std::max(0.0, slew_rad_per_s) * dt_s;
    array.gimbal_rad = slew_toward(array.gimbal_rad, aim.gimbal_rad, limit);
    array.tilt_rad = slew_toward(array.tilt_rad, aim.tilt_rad, limit);
    array.gimbal_tracking = true;
    return array;
}


// The gimbal angle that presents the most panel to the star right now, for a tracking drive to seek.
//
// Analytic rather than swept. Writing n(a) = P + cos(a) Q + sin(a) S, where P is the component on the
// rotation axis and Q, S span the circle the normal travels, the world-space incidence is
// (RP.s) + cos(a)(RQ.s) + sin(a)(RS.s) -- so the maximum is at atan2(RS.s, RQ.s) and no search is needed.
// Returns the array's current angle when the star is exactly on the rotation axis, where every angle is
// equally good and seeking a "best" one would make the arrays hunt back and forth for nothing.
[[nodiscard]] inline double best_gimbal_rad(
    const SolarArray& array,
    const SolarEnvironment& environment,
    EulerAttitudeDegrees attitude) noexcept {
    const Vector3d n = array.local_normal;
    const Vector3d s = environment.sun_direction;
    if (!std::isfinite(n.x) || !std::isfinite(n.y) || !std::isfinite(n.z) ||
        !std::isfinite(s.x) || !std::isfinite(s.y) || !std::isfinite(s.z) ||
        !std::isfinite(attitude.yaw) || !std::isfinite(attitude.pitch) || !std::isfinite(attitude.roll)) {
        return array.gimbal_rad;
    }
    const double sun_length = std::sqrt(contact_dot(s, s));
    if (sun_length <= 1e-12) {
        return array.gimbal_rad;
    }
    const Vector3d sun = contact_scale(s, 1.0 / sun_length);
    const Vector3d q = rotate_local_contact_offset(Vector3d{0.0, n.y, n.z}, attitude);
    const Vector3d r = rotate_local_contact_offset(Vector3d{0.0, -n.z, n.y}, attitude);
    const double a = contact_dot(q, sun);
    const double b = contact_dot(r, sun);
    if (std::sqrt(a * a + b * b) <= 1e-12) {
        return array.gimbal_rad;
    }
    const double best = std::atan2(b, a);
    return std::isfinite(best) ? best : array.gimbal_rad;
}


// Cosine of the angle between the panel face and the star, in world space; 0 when the panels face away.
// Returns 0 rather than a negative number: a panel presented edge-on or backwards generates nothing, it does not
// consume. Non-finite inputs also give 0, because inventing power from bad data is the one unsafe failure here.
[[nodiscard]] inline double solar_incidence_cosine(
    const SolarArray& array,
    const SolarEnvironment& environment,
    EulerAttitudeDegrees attitude) noexcept {
    const Vector3d n = gimballed_local_normal(array);
    const Vector3d s = environment.sun_direction;
    if (!std::isfinite(n.x) || !std::isfinite(n.y) || !std::isfinite(n.z) ||
        !std::isfinite(s.x) || !std::isfinite(s.y) || !std::isfinite(s.z) ||
        !std::isfinite(attitude.yaw) || !std::isfinite(attitude.pitch) || !std::isfinite(attitude.roll)) {
        return 0.0;
    }
    const double normal_length = std::sqrt(contact_dot(n, n));
    const double sun_length = std::sqrt(contact_dot(s, s));
    if (normal_length <= 1e-12 || sun_length <= 1e-12) {
        return 0.0;
    }
    // The panel face turns with the probe, using the same roll(X)/pitch(Y)/yaw(Z) convention as the hull samples,
    // so a probe lying on its back in shadow is not quietly treated as facing the star.
    const Vector3d world_normal = rotate_local_contact_offset(
        contact_scale(n, 1.0 / normal_length), attitude);
    const double cosine = contact_dot(world_normal, contact_scale(s, 1.0 / sun_length));
    if (!std::isfinite(cosine)) {
        return 0.0;
    }
    return std::max(0.0, std::min(1.0, cosine));
}

// Watts the array delivers right now. Every factor can independently take it to zero, which is the point: a
// stowed, destroyed, shadowed, edge-on or starless array is worth nothing, and the player can tell which.
[[nodiscard]] inline double solar_generation_w(
    const SolarArray& array,
    const SolarEnvironment& environment,
    EulerAttitudeDegrees attitude) noexcept {
    if (!array.deployed) {
        return 0.0;
    }
    if (!std::isfinite(array.area_m2) || !std::isfinite(array.efficiency) || !std::isfinite(array.integrity) ||
        !std::isfinite(environment.irradiance_w_per_m2) || !std::isfinite(environment.occlusion)) {
        return 0.0;
    }
    const double area = std::max(0.0, array.area_m2);
    // Efficiency is the one trait with a real ceiling; area, capacity and count are the ones that scale without
    // limit, which is exactly why "bigger panels" is the answer to needing more power.
    const double efficiency = std::clamp(array.efficiency, 0.0, 1.0);
    const double integrity = std::clamp(array.integrity, 0.0, 1.0);
    const double irradiance = std::max(0.0, environment.irradiance_w_per_m2);
    const double clear = 1.0 - std::clamp(environment.occlusion, 0.0, 1.0);
    const double cosine = solar_incidence_cosine(array, environment, attitude);
    const double watts = irradiance * area * efficiency * integrity * cosine * clear;
    return std::isfinite(watts) ? std::max(0.0, watts) : 0.0;
}

// The array's best possible output as it currently stands: undamaged, square to the star, nothing in the way.
// This is what the interface compares the live figure against, so a player can see the difference between a panel
// that is broken and one that is merely pointed the wrong way.
[[nodiscard]] inline double solar_capacity_w(
    const SolarArray& array,
    const SolarEnvironment& environment) noexcept {
    if (!std::isfinite(array.area_m2) || !std::isfinite(array.efficiency) ||
        !std::isfinite(environment.irradiance_w_per_m2)) {
        return 0.0;
    }
    const double watts = std::max(0.0, environment.irradiance_w_per_m2) * std::max(0.0, array.area_m2)
        * std::clamp(array.efficiency, 0.0, 1.0);
    return std::isfinite(watts) ? std::max(0.0, watts) : 0.0;
}

}  // namespace everward::simulation
