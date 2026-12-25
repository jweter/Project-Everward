#pragma once
// Flyer Mk I (docs/FLYER_MK1.md). Versioned gameplay balance (v1).
//
// A small worker that stands on gas jets, cast from the wreck's metal. It flies
// from a pad beside the sun furnace and burns the gas baked there. It searches
// the basin by itself, or the player takes its controls. Its steering keeps it
// level and stops it when nobody asks for anything; every push costs gas by
// thrust over exhaust speed, hovering included. Positions are native metres.
#include "everward/simulation/types.hpp"
#include "everward/simulation/worker_drive.hpp"
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <string>
#include <vector>

namespace everward::simulation {
inline constexpr const char* kFlyerId = "basin-flyer";
inline constexpr double flyer_dry_kg = 8.0;            // the metal it is cast from
inline constexpr double flyer_tank_kg = 1.5;
inline constexpr double flyer_radius_m = 0.28;
inline constexpr double flyer_rest_m = 0.28;           // its middle over the ground, on its legs
inline constexpr double flyer_gravity = 0.12;          // this moon's, in m/s2
inline constexpr double flyer_exhaust_mps = 660.0;     // as every other jet of this gas
inline constexpr double flyer_accel_mps2 = 1.2;
inline constexpr double flyer_speed_mps = 3.0;
inline constexpr double flyer_climb_mps = 1.6;
inline constexpr double flyer_cruise_z_m = 4.5;        // over the wreck, the dish and every rock
inline constexpr double flyer_ceiling_z_m = 14.0;
inline constexpr double flyer_sight_m = 9.0;           // how far to the side it can tell a rock from the ground
inline constexpr double flyer_fill_kg_per_s = 0.05;
inline constexpr double flyer_turn_dps = 80.0;

struct FlyerMotion { Vector3d at{}, v{}; double gas_kg{}; };
// One step towards the velocity asked for. ground_z is where its middle rests at this spot.
inline FlyerMotion flyer_step(const FlyerMotion& m, const Vector3d& want, double ground_z, double dt) {
    const bool standing = m.at.z <= ground_z + 1e-9;
    if (standing && (want.z <= 0.0 || m.gas_kg <= 0.0)) return {{m.at.x, m.at.y, ground_z}, {}, m.gas_kg};
    Vector3d a{(want.x - m.v.x) / dt, (want.y - m.v.y) / dt, (want.z - m.v.z) / dt};
    const double most = std::sqrt(a.x * a.x + a.y * a.y + a.z * a.z);
    if (most > flyer_accel_mps2) { const double k = flyer_accel_mps2 / most; a = {a.x * k, a.y * k, a.z * k}; }
    const double push = std::sqrt(a.x * a.x + a.y * a.y + (a.z + flyer_gravity) * (a.z + flyer_gravity));
    double gas = m.gas_kg - (flyer_dry_kg + m.gas_kg) * push / flyer_exhaust_mps * dt;
    if (m.gas_kg <= 0.0) { a = {0.0, 0.0, -flyer_gravity}; gas = 0.0; }
    FlyerMotion n{m.at, {m.v.x + a.x * dt, m.v.y + a.y * dt, m.v.z + a.z * dt}, std::max(gas, 0.0)};
    n.at = {m.at.x + 0.5 * (m.v.x + n.v.x) * dt, m.at.y + 0.5 * (m.v.y + n.v.y) * dt, m.at.z + 0.5 * (m.v.z + n.v.z) * dt};
    if (n.at.z <= ground_z) { n.at.z = ground_z; n.v = {}; }
    return n;
}
// The fastest it may close a distance and still stop in it.
inline double flyer_closing(double left_m, double most_mps) {
    return std::min(most_mps, std::sqrt(flyer_accel_mps2 * std::max(left_m, 0.0)));
}
// What to ask for at cruising height to come over a spot.
inline Vector3d flyer_over(const FlyerMotion& m, const Vector3d& to) {
    const double dx = to.x - m.at.x, dy = to.y - m.at.y, l = std::hypot(dx, dy);
    const double up = flyer_cruise_z_m - m.at.z, v = up > 0.5 || l < 1e-6 ? 0.0 : flyer_closing(l, flyer_speed_mps) / l;
    return {dx * v, dy * v, std::copysign(flyer_closing(std::abs(up), flyer_climb_mps), up)};
}
// Up, over, and down onto its pad.
inline Vector3d flyer_way(const FlyerMotion& m, const Vector3d& pad, double) {
    const double dx = pad.x - m.at.x, dy = pad.y - m.at.y;
    if (std::hypot(dx, dy) > 0.25) return flyer_over(m, pad);
    return {dx, dy, -(0.2 + flyer_closing(0.5 * (m.at.z - pad.z), flyer_climb_mps - 0.2))};
}
inline bool flyer_landed(const FlyerMotion& m, const Vector3d& pad) {
    return m.at.z <= pad.z + 1e-9 && std::hypot(m.at.x - pad.x, m.at.y - pad.y) < 0.35;
}
// What it keeps back so that it always reaches its pad: the pushes and the time in the air, and a third more.
inline double flyer_home_gas_kg(const Vector3d& at, const Vector3d& pad) {
    const double over = std::hypot(at.x - pad.x, at.y - pad.y);
    const double up = std::abs(flyer_cruise_z_m - at.z), down = flyer_cruise_z_m - pad.z;
    const double pushes = 2.0 * flyer_climb_mps * (up > 0.5 ? 2.0 : 1.0) + 2.0 * std::min(flyer_speed_mps, std::sqrt(flyer_accel_mps2 * over)) + flyer_speed_mps;
    const double seconds = up / flyer_climb_mps + over / flyer_speed_mps + 2.0 * down / flyer_climb_mps + 12.0;
    return 1.33 * (flyer_dry_kg + 0.5) * (pushes + flyer_gravity * seconds) / flyer_exhaust_mps;
}
// The search: rows up and down the near floor, then the floor beyond the rift.
inline const std::vector<Vector3d>& flyer_search_rows() {
    static const std::vector<Vector3d> rows{
        {-8, -1, flyer_cruise_z_m}, {-8, 58, flyer_cruise_z_m}, {5, 58, flyer_cruise_z_m},
        {5, -1, flyer_cruise_z_m}, {18, -1, flyer_cruise_z_m}, {18, 58, flyer_cruise_z_m}};
    return rows;
}
struct Flyer {
    std::int64_t built_tick{};
    Vector3d pad_m{}, velocity_mps{};
    double gas_kg{};
    double jar_drawn_kg{};         // gas it took from the furnace jar since that was last emptied
    std::string state{"parked"};   // parked | searching | returning
    std::size_t row{};             // the next corner of its search
    bool ordered{false};           // it searches as soon as its tank is full
    std::string status{};
};
inline bool flyer_valid(const Flyer& f) {
    const auto fine = [](const Vector3d& p) { return std::isfinite(p.x) && std::isfinite(p.y) && std::isfinite(p.z); };
    return f.built_tick >= 0 && fine(f.pad_m) && fine(f.velocity_mps) &&
        std::hypot(f.velocity_mps.x, f.velocity_mps.y, f.velocity_mps.z) < 8.0 &&
        std::isfinite(f.gas_kg) && f.gas_kg >= 0.0 && f.gas_kg <= flyer_tank_kg + 1e-9 &&
        std::isfinite(f.jar_drawn_kg) && f.jar_drawn_kg >= 0.0 && f.row < flyer_search_rows().size() &&
        (f.state == "parked" || f.state == "searching" || f.state == "returning") && f.status.size() <= 500;
}
}  // namespace everward::simulation
