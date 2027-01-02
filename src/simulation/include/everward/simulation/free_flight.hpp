#pragma once
// Free flight Mk I (docs/FREE_FLIGHT_MK1.md). Versioned gameplay balance (v1).
//
// A mass with jets in free fall: thrust changes its speed, torque its spin, and
// both stay until something changes them again. The player states an intent and the
// flight computer turns it into thrust the jets can give. A scheme only says how
// much the computer helps; every scheme flies the same physics on the same gas.
//
// Body axes: x forward, y left, z up. Attitude is a unit quaternion (w, x, y, z)
// from body to world. Turns are about those axes: roll, pitch, yaw.
#include <algorithm>
#include <array>
#include <cmath>
#include <string_view>

namespace everward::simulation {
inline constexpr double flight_step_s = 1.0 / 60.0;
inline constexpr double flight_reserve_kg = 40.0;   // gas a launch takes along to steer with
inline constexpr std::array<double, 3> flight_thrust_n{600.0, 240.0, 240.0};   // the main nozzles, then the small jets
inline constexpr double flight_exhaust_mps = 660.0;
inline constexpr double flight_gyration_m = 1.0;      // spin inertia is mass times this squared
inline constexpr double flight_torque_nm = 320.0;
inline constexpr double flight_jet_arm_m = 1.2;

struct FlightScheme {
    std::string_view id, name;
    double rate_max_rps{};
    double spin_hold_s{};    // how fast the computer stops a spin nobody asks for; 0 leaves it
    double drift_hold_s{};   // the same for drift across the way it faces; speed ahead always stays
};
inline constexpr std::array<FlightScheme, 2> flight_schemes{{
    {"six-degrees", "Six Degrees", 0.70, 0.0, 0.0},
    {"flight-assist", "Flight Assist", 0.70, 0.6, 2.5},
}};
inline constexpr double flight_brake_spin_s = 0.5, flight_brake_drift_s = 1.0;

// What is being flown: how hard its engines push, what a kilogram of gas gives, how it turns.
struct FlightCraft {
    std::array<double, 3> thrust_n{};
    double back_n{};                 // backwards, the main engine is weaker or silent
    double exhaust_mps{};
    double gyration_m{}, torque_nm{}, jet_arm_m{};
    double ahead_gain{1.0};          // how much more speed the main engine alone gets from its gas
};
inline constexpr FlightCraft flight_wreck{flight_thrust_n, flight_thrust_n[0], flight_exhaust_mps, flight_gyration_m, flight_torque_nm, flight_jet_arm_m};

struct FlightCommand {
    std::array<double, 3> push{}, turn{};   // -1 to 1 along and about each body axis
    bool brake{};
};
struct FlightState {
    std::array<double, 3> position_m{}, velocity_mps{};   // world
    std::array<double, 4> attitude{1.0, 0.0, 0.0, 0.0};
    std::array<double, 3> rate_rps{};                      // body
    double gas_kg{};
};

inline std::array<double, 3> flight_to_world(const std::array<double, 4>& q, const std::array<double, 3>& v) {
    const auto& [w, x, y, z] = q;
    const std::array<double, 3> t{2.0 * (y * v[2] - z * v[1]), 2.0 * (z * v[0] - x * v[2]), 2.0 * (x * v[1] - y * v[0])};
    return {v[0] + w * t[0] + y * t[2] - z * t[1], v[1] + w * t[1] + z * t[0] - x * t[2], v[2] + w * t[2] + x * t[1] - y * t[0]};
}
inline std::array<double, 3> flight_to_body(const std::array<double, 4>& q, const std::array<double, 3>& v) {
    return flight_to_world({q[0], -q[1], -q[2], -q[3]}, v);
}

// What the flight computer makes for when it does the flying: a speed in the world and a spin.
struct FlightAim { std::array<double, 3> velocity_mps{}, rate_rps{}; };

inline FlightState flight_step_v1(FlightState s, const FlightCommand& c, const FlightScheme& k, double dry_kg, const FlightAim* aim = nullptr,
                                  const FlightCraft& craft = flight_wreck) {
    if (!std::isfinite(dry_kg) || dry_kg <= 0.0) return s;
    const double dt = flight_step_s;
    const double mass = dry_kg + s.gas_kg, inertia = mass * craft.gyration_m * craft.gyration_m;
    const auto want = [](double x) { return std::isfinite(x) ? std::clamp(x, -1.0, 1.0) : 0.0; };
    // What it takes to hold a value at nothing, no harder than the jets can and never past it.
    const auto settle = [dt](double value, double hold_s, double low, double high) { return std::clamp(-value / std::max(hold_s, dt), low, high); };

    auto drift = flight_to_body(s.attitude, s.velocity_mps);
    auto rate = s.rate_rps;
    if (aim) {
        const auto go = flight_to_body(s.attitude, aim->velocity_mps);
        for (std::size_t i = 0; i < 3; ++i) {drift[i] -= go[i]; rate[i] -= aim->rate_rps[i];}
    }
    std::array<double, 3> push{}, spin{};
    double gas = 0.0;
    for (std::size_t i = 0; i < 3; ++i) {
        const double most = craft.thrust_n[i] / mass, least = -(i == 0 ? craft.back_n : craft.thrust_n[i]) / mass, ask = c.brake ? 0.0 : want(c.push[i]);
        const double hold = c.brake ? flight_brake_drift_s : i == 0 ? 0.0 : k.drift_hold_s;
        if (aim) push[i] = settle(drift[i], flight_brake_drift_s, least, most);
        else if (ask != 0.0) push[i] = ask > 0.0 ? ask * most : -ask * least;
        else if (hold > 0.0) push[i] = settle(drift[i], hold, least, most);

        const double twist = craft.torque_nm / inertia, turn = c.brake ? 0.0 : want(c.turn[i]);
        const double still = c.brake ? flight_brake_spin_s : k.spin_hold_s;
        if (aim) spin[i] = settle(rate[i], flight_brake_spin_s, -twist, twist);
        else if (turn != 0.0) {
            const double to = std::copysign(k.rate_max_rps, turn);
            const double room = (to - s.rate_rps[i]) / dt;
            spin[i] = turn > 0.0 ? std::clamp(room, 0.0, turn * twist) : std::clamp(room, turn * twist, 0.0);
        } else if (still > 0.0) spin[i] = settle(s.rate_rps[i], still, -twist, twist);
        gas += std::abs(push[i]) * mass / (i == 0 && push[i] > 0.0 ? craft.ahead_gain : 1.0) + std::abs(spin[i]) * inertia / craft.jet_arm_m;
    }
    gas *= dt / craft.exhaust_mps;
    // The last of the gas gives the last of the push.
    const double share = gas > s.gas_kg ? s.gas_kg / gas : 1.0;
    s.gas_kg = share < 1.0 ? 0.0 : s.gas_kg - gas;
    for (auto& x : push) x *= share;

    const auto world = flight_to_world(s.attitude, push);
    for (std::size_t i = 0; i < 3; ++i) {
        s.velocity_mps[i] += world[i] * dt;
        s.position_m[i] += s.velocity_mps[i] * dt;
        s.rate_rps[i] += spin[i] * share * dt;
    }
    const double whirl = std::sqrt(s.rate_rps[0] * s.rate_rps[0] + s.rate_rps[1] * s.rate_rps[1] + s.rate_rps[2] * s.rate_rps[2]);
    if (whirl > 0.0) {
        const double half = 0.5 * whirl * dt, f = std::sin(half) / whirl;
        const std::array<double, 4> q = s.attitude, r{std::cos(half), s.rate_rps[0] * f, s.rate_rps[1] * f, s.rate_rps[2] * f};
        s.attitude = {q[0] * r[0] - q[1] * r[1] - q[2] * r[2] - q[3] * r[3], q[0] * r[1] + q[1] * r[0] + q[2] * r[3] - q[3] * r[2],
                      q[0] * r[2] - q[1] * r[3] + q[2] * r[0] + q[3] * r[1], q[0] * r[3] + q[1] * r[2] - q[2] * r[1] + q[3] * r[0]};
        double n = 0.0;
        for (const double x : s.attitude) n += x * x;
        for (auto& x : s.attitude) x /= std::sqrt(n);
    }
    return s;
}

// The aft half of the probe, which broke away before the crash and stayed up. A capsule along
// its length, at rest in the frame the flight is measured in; the torn end looks back.
inline constexpr std::array<double, 3> stern_centre_m{236.0, -30.0, 22.0};
inline constexpr std::array<double, 3> stern_axis{0.6, 0.8, 0.0};   // from the torn end to the engine
inline constexpr double stern_half_length_m = 3.8, stern_radius_m = 0.95, flight_hull_radius_m = 1.4;
inline constexpr double stern_bounce = 0.25;
inline constexpr double stern_reach_m = 5.0, stern_reach_mps = 0.4;

inline std::array<double, 3> stern_nearest_m(const std::array<double, 3>& at) {
    double t = 0.0;
    for (std::size_t i = 0; i < 3; ++i) t += (at[i] - stern_centre_m[i]) * stern_axis[i];
    const double core = stern_half_length_m - stern_radius_m;
    t = std::clamp(t, -core, core);
    return {stern_centre_m[0] + stern_axis[0] * t, stern_centre_m[1] + stern_axis[1] * t, stern_centre_m[2] + stern_axis[2] * t};
}
// Clear space between the two hulls.
inline double stern_gap_m(const FlightState& s) {
    const auto n = stern_nearest_m(s.position_m);
    return std::hypot(s.position_m[0] - n[0], s.position_m[1] - n[1], s.position_m[2] - n[2]) - stern_radius_m - flight_hull_radius_m;
}
// Keeps the probe outside the stern. Returns how fast it struck, or 0.
inline double stern_contact_v1(FlightState& s) {
    const double gap = stern_gap_m(s);
    if (gap >= 0.0) return 0.0;
    const auto n = stern_nearest_m(s.position_m);
    std::array<double, 3> out{s.position_m[0] - n[0], s.position_m[1] - n[1], s.position_m[2] - n[2]};
    const double far = std::hypot(out[0], out[1], out[2]);
    if (far > 1e-9) for (auto& x : out) x /= far; else out = {0.0, 0.0, 1.0};
    double into = 0.0;
    for (std::size_t i = 0; i < 3; ++i) {s.position_m[i] -= out[i] * gap; into -= s.velocity_mps[i] * out[i];}
    if (into <= 0.0) return 0.0;
    for (std::size_t i = 0; i < 3; ++i) s.velocity_mps[i] += out[i] * into * (1.0 + stern_bounce);
    return into;
}
// Alongside the torn end and all but still.
inline bool stern_reached(const FlightState& s) {
    std::array<double, 3> d{};
    for (std::size_t i = 0; i < 3; ++i) d[i] = s.position_m[i] - (stern_centre_m[i] - stern_axis[i] * stern_half_length_m);
    return std::hypot(d[0], d[1], d[2]) <= stern_reach_m && std::hypot(s.velocity_mps[0], s.velocity_mps[1], s.velocity_mps[2]) <= stern_reach_mps;
}
}  // namespace everward::simulation
