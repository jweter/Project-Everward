#pragma once
// Furnace tender Mk I (docs/FURNACE_TENDER_MK1.md). Versioned gameplay balance (v1).
//
// A worker bot that lives under the sun furnace's dish. It drives to one crag,
// chisels rock off it, carries it home, tips out what has baked, keeps the gas
// in a jar beside the hearth and loads the next charge. It runs on its own
// small panel, so it never touches the probe's battery. The player chooses the
// crag, starts and stops it, and has to come back for the gas.
#include "everward/simulation/types.hpp"
#include "everward/simulation/sun_furnace.hpp"
#include "everward/simulation/worker_drive.hpp"
#include "everward/simulation/worker_orders.hpp"
#include <cmath>
#include <cstdint>
#include <string>

namespace everward::simulation {
inline constexpr const char* kFurnaceTenderId = "basin-tender";
inline constexpr double furnace_tender_radius_m = 0.12;
inline constexpr double furnace_tender_z_m = -3.63;        // its centre, standing on the basin floor
inline constexpr double furnace_tender_build_kg = 3.0;
inline constexpr double furnace_tender_cargo_kg = 3.0;
inline constexpr double furnace_tender_pass_kg = 0.5;
// Departure Mk I (docs/DEPARTURE_MK1.md): a sled with a wide blade behind the
// tender. It carries one full hearth, and each pass takes as much more.
inline constexpr double tender_sled_cargo_kg = sun_furnace_max_load_kg;
inline constexpr double tender_sled_pass_kg = 1.5;
inline constexpr double furnace_tender_pass_j = 900.0;
inline constexpr std::int64_t furnace_tender_pass_ticks = 30000000;
inline constexpr double furnace_tender_service_j = 100.0;
inline constexpr std::int64_t furnace_tender_service_ticks = 20000000;
inline constexpr double furnace_tender_stop_gap_m = 0.18; // the reach of its chisel
inline constexpr double furnace_tender_battery_j = 14000.0;
inline constexpr double furnace_tender_panel_w = 60.0;     // in full sun, while parked
inline constexpr double furnace_tender_drive_w = 8.0;
inline constexpr double furnace_tender_speed_mps = 0.10;
inline constexpr double furnace_tender_range_m = 45.0;     // of driving, one way: anywhere on the near floor
inline constexpr double furnace_tender_jar_kg = 4.0;       // about one crossing of the rift

struct FurnaceTender {
    std::int64_t built_tick{};
    std::string outcrop_id{};      // empty until the player has chosen a crag
    Vector3d dock_m{}, via_m{}, stop_m{};
    std::string state{"docked"};   // docked | to_rock | chiselling | to_dock | serving | retracing
    bool working{false};
    double battery_j{};
    double cargo_kg{};
    std::int64_t job_ticks_left{};
    std::string status{};
    WorkerOrders orders{};         // Worker Orders Mk I: gas to keep in the jar
    WorkerTrail trail{};           // Worker Drive Mk I: crumbs back to its route
};
inline double furnace_tender_leg_m(const Vector3d& a, const Vector3d& b) {
    return std::hypot(b.x - a.x, b.y - a.y);
}
// It parks between hearth and dish post, on the side the arm never works from.
inline Vector3d furnace_tender_dock(const Vector3d& hearth, const Vector3d& dish) {
    const double l = std::max(furnace_tender_leg_m(hearth, dish), 1e-9);
    return {hearth.x + 0.62 * (dish.x - hearth.x) / l, hearth.y + 0.62 * (dish.y - hearth.y) / l, furnace_tender_z_m};
}
inline double furnace_tender_route_m(const FurnaceTender& t) {
    return furnace_tender_leg_m(t.dock_m, t.via_m) + furnace_tender_leg_m(t.via_m, t.stop_m);
}
// Battery it must have to leave: a full tray, both ways, and a service at the end.
inline double furnace_tender_leave_j(const FurnaceTender& t, double cargo_max_kg, double pass_kg) {
    const double passes = std::ceil((cargo_max_kg - t.cargo_kg) / pass_kg - 1e-9);
    return passes * furnace_tender_pass_j + 2.0 * furnace_tender_route_m(t) / furnace_tender_speed_mps * furnace_tender_drive_w +
        furnace_tender_service_j + 300.0;
}
// It finds its way by eye, so it sets out in the first half of the day.
inline bool furnace_tender_morning(std::int64_t tick) {
    const double now = awakening_irradiance_w_m2(tick);
    return now >= 100.0 && awakening_irradiance_w_m2(tick + 10000000) > now;
}
// Gas the tender has taken out and nobody has collected yet.
template <class Loads>
double furnace_jar_kg(const Loads& loads) {
    double kg = 0.0;
    for (const auto& l : loads) if (l.by_tender && l.collected_tick < 0) kg += sun_furnace_gas_kg(l);
    return kg;
}
inline bool furnace_tender_valid(const FurnaceTender& t, double cargo_max_kg) {
    const auto on_floor = [](const Vector3d& p) {
        return std::isfinite(p.x) && std::isfinite(p.y) && p.z == furnace_tender_z_m;
    };
    const bool job = t.state == "chiselling" || t.state == "serving";
    return worker_orders_valid(t.orders) && t.orders.probe_reserve_j == worker_probe_reserve_min_j &&
        t.built_tick >= 0 && on_floor(t.dock_m) && on_floor(t.via_m) && on_floor(t.stop_m) &&
        (t.state == "docked" || t.state == "to_rock" || t.state == "to_dock" || t.state == "retracing" || job) && (t.state == "retracing") == !t.trail.empty() &&
        worker_trail_valid(t.trail, furnace_tender_z_m) && job == (t.job_ticks_left > 0) &&
        t.job_ticks_left <= furnace_tender_pass_ticks && (!t.outcrop_id.empty() || (!t.working && t.cargo_kg == 0.0 && t.state == "docked")) &&
        std::isfinite(t.battery_j) && t.battery_j >= 0.0 && t.battery_j <= furnace_tender_battery_j + 1e-9 &&
        std::isfinite(t.cargo_kg) && t.cargo_kg >= 0.0 && t.cargo_kg <= cargo_max_kg + 1e-9 &&
        furnace_tender_route_m(t) <= furnace_tender_range_m + 1e-9;
}
}  // namespace everward::simulation
