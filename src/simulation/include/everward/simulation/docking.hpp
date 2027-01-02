#pragma once
// Docking Mk I (docs/WHOLE_AGAIN_MK1.md). Versioned gameplay balance (v1).
//
// The wreck is the front of the probe and the stern is the rest of it. They join as they
// broke: the wreck turns its back to the torn end and comes in tail first, slowly. By hand
// or by the flight computer it is the same flight on the same gas. Then latches draw the
// halves together and hold them.
#include "everward/simulation/old_wrecks_log.hpp"
#include "everward/simulation/free_flight.hpp"
#include "everward/simulation/living_world.hpp"
#include "everward/simulation/new_worlds.hpp"
#include "everward/simulation/star_way.hpp"
#include "everward/simulation/voyage.hpp"
#include "everward/simulation/salvage.hpp"
#include <cstdint>
#include <optional>

namespace everward::simulation {
inline constexpr double dock_centres_m = 4.70;       // between the middles of the two halves, once joined
inline constexpr double dock_gap_m = 0.12, dock_off_line_m = 0.40, dock_speed_mps = 0.40, dock_rate_rps = 0.25;
inline constexpr double dock_facing_cos = 0.985;     // about ten degrees
inline constexpr double dock_help_m = 12.0;          // from here on the computer can fly it
inline constexpr double dock_wait_m = 3.2;           // where it lines up, from the break
inline constexpr double dock_pull_s = 0.8;           // how fast the latches close
inline constexpr double undock_mps = 0.25;

// What the stern brings: the fan petals it still has, and the gas left in its tanks.
inline constexpr double stern_fan_peak_w = 160.0;
inline constexpr double stern_gas_full_kg = 90.0, stern_gas_kgps = 3.0;

// The weld: hull plates laid over the break as straps, run on by current from the bus.
inline constexpr double weld_plate_kg = 60.0, weld_total_s = 300.0, weld_w = 100.0;

inline double stern_break_m(std::size_t i) { return stern_centre_m[i] - stern_axis[i] * stern_half_length_m; }

// Joined: the nose points away from the stern, level with it. (Yaw only: the stern lies flat.)
inline std::array<double, 4> dock_attitude() {
    const double yaw = std::atan2(-stern_axis[1], -stern_axis[0]);
    return {std::cos(0.5 * yaw), 0.0, 0.0, std::sin(0.5 * yaw)};
}
inline FlightState docked_state(double gas_kg) {
    FlightState s;
    for (std::size_t i = 0; i < 3; ++i) s.position_m[i] = stern_centre_m[i] - stern_axis[i] * dock_centres_m;
    s.attitude = dock_attitude();
    s.gas_kg = gas_kg;
    return s;
}
// Where the probe is from the break: along the stern's line (negative in front of it), and off that line.
struct DockOffset { double along_m{}; std::array<double, 3> off_m{}; double off_line_m{}; };
inline DockOffset dock_offset(const FlightState& s) {
    DockOffset d;
    for (std::size_t i = 0; i < 3; ++i) d.along_m += (s.position_m[i] - stern_break_m(i)) * stern_axis[i];
    for (std::size_t i = 0; i < 3; ++i) d.off_m[i] = s.position_m[i] - stern_break_m(i) - stern_axis[i] * d.along_m;
    d.off_line_m = std::hypot(d.off_m[0], d.off_m[1], d.off_m[2]);
    return d;
}
// 1 with its back square to the break, -1 nose first.
inline double dock_facing(const FlightState& s) {
    const auto nose = flight_to_world(s.attitude, {1.0, 0.0, 0.0});
    return -(nose[0] * stern_axis[0] + nose[1] * stern_axis[1] + nose[2] * stern_axis[2]);
}
inline bool dock_ready(const FlightState& s) {
    const auto d = dock_offset(s);
    return d.along_m < 0.0 && stern_gap_m(s) <= dock_gap_m && d.off_line_m <= dock_off_line_m && dock_facing(s) >= dock_facing_cos &&
        std::hypot(s.velocity_mps[0], s.velocity_mps[1], s.velocity_mps[2]) <= dock_speed_mps &&
        std::hypot(s.rate_rps[0], s.rate_rps[1], s.rate_rps[2]) <= dock_rate_rps;
}
// The short way round to the joined attitude, as a turn about the body axes.
inline std::array<double, 3> turn_home_rps(const FlightState& s, double most) {
    const auto w = dock_attitude(); const auto& q = s.attitude;
    const std::array<double, 4> e{q[0] * w[0] + q[1] * w[1] + q[2] * w[2] + q[3] * w[3], q[0] * w[1] - q[1] * w[0] - q[2] * w[3] + q[3] * w[2],
                                  q[0] * w[2] + q[1] * w[3] - q[2] * w[0] - q[3] * w[1], q[0] * w[3] - q[1] * w[2] + q[2] * w[1] - q[3] * w[0]};
    const double sign = e[0] < 0.0 ? -1.0 : 1.0, part = std::hypot(e[1], e[2], e[3]);
    const double angle = 2.0 * std::atan2(part, std::abs(e[0]));
    std::array<double, 3> rate{};
    if (part > 1e-9) for (std::size_t i = 0; i < 3; ++i) rate[i] = sign * e[i + 1] / part * std::min(most, 0.35 * angle);
    return rate;
}
// One step of the flight computer bringing it in.
inline FlightState dock_step_v1(const FlightState& s, double dry_kg) {
    const auto d = dock_offset(s);
    const double square = dock_facing(s);
    // Round the outside first, then onto the line in front of the break, then straight back.
    double ahead = -dock_wait_m, wide = 0.0, most = 0.40;
    if (d.along_m > -2.0 && d.off_line_m > 0.6) wide = 3.4;
    else if (d.off_line_m < 0.15 && square > 0.998) {ahead = 0.0; most = std::clamp(0.12 + 0.12 * stern_gap_m(s), 0.12, 0.35);}
    FlightAim aim;
    std::array<double, 3> way{};
    for (std::size_t i = 0; i < 3; ++i) {
        const double keep = wide > 0.0 ? d.off_m[i] * (wide / d.off_line_m - 1.0) : -d.off_m[i];
        way[i] = stern_axis[i] * (ahead - d.along_m) + keep;
    }
    const double far = std::hypot(way[0], way[1], way[2]);
    // Beside the hull it goes outward before it goes round.
    if (wide > 0.0 && d.off_line_m < wide - 0.6) for (std::size_t i = 0; i < 3; ++i) way[i] = d.off_m[i] / d.off_line_m * far;
    if (far > 1e-9) for (std::size_t i = 0; i < 3; ++i) aim.velocity_mps[i] = way[i] / far * std::min(most, 0.25 * far);
    aim.rate_rps = turn_home_rps(s, 0.16);
    return flight_step_v1(s, {}, flight_schemes[1], dry_kg, &aim);
}
// The latches: no gas, no way back until they are let go.
inline FlightState latch_step_v1(FlightState s) {
    const auto home = docked_state(s.gas_kg);
    const double k = 1.0 - std::exp(-flight_step_s / dock_pull_s);
    double left = 0.0, dot = 0.0;
    for (std::size_t i = 0; i < 3; ++i) left = std::max(left, std::abs(home.position_m[i] - s.position_m[i]));
    for (std::size_t i = 0; i < 4; ++i) dot += home.attitude[i] * s.attitude[i];
    if (left < 1e-3 && std::abs(dot) > 1.0 - 1e-6) return home;
    double n = 0.0;
    for (std::size_t i = 0; i < 3; ++i) {s.position_m[i] += (home.position_m[i] - s.position_m[i]) * k; s.velocity_mps[i] = s.rate_rps[i] = 0.0;}
    for (std::size_t i = 0; i < 4; ++i) {s.attitude[i] += ((dot < 0.0 ? -1.0 : 1.0) * home.attitude[i] - s.attitude[i]) * k; n += s.attitude[i] * s.attitude[i];}
    for (auto& x : s.attitude) x /= std::sqrt(n);
    return s;
}
inline bool dock_closed(const FlightState& s) { return s.position_m == docked_state(0.0).position_m; }
// Springs push it off, tail clear of the break.
inline FlightState undock_state(FlightState s) {
    const double out = stern_half_length_m + flight_hull_radius_m + dock_gap_m + 0.05;
    for (std::size_t i = 0; i < 3; ++i) {s.position_m[i] = stern_centre_m[i] - stern_axis[i] * out; s.velocity_mps[i] = -stern_axis[i] * undock_mps;}
    return s;
}

// The old body, once the player moved out of it (change_of_body.hpp). It floats where the player left it, and its lander works the rock for the dock.
inline constexpr double legacy_dig_kgps = 0.2;
struct LegacyBody {
    FlightState at{};
    double gas_kg{};                  // what was in its tank, and still is
    bool digs{true};                  // its instructions: dig for the dock, or rest
    bool first{false};                // the player is back in the first body, and this is the new one
    [[nodiscard]] double dig_kgps() const { return digs ? legacy_dig_kgps : 0.0; }
};

// Life in orbit, as a save keeps it: the launch that led there and the flight since.
struct OrbitStay {
    std::int64_t launch_tick{};
    double burn_gas_kg{}, burn_s{}, orbit_mps{};
    FlightState flight{};
    std::size_t scheme{1};
    bool stern_found{}, latched{};
    double stern_gas_kg{stern_gas_full_kg};
    Hauler hauler{};
    double weld_s{};              // seconds of welding done; 0 before it began
    std::optional<FlightState> ship{};   // welded, the whole probe flies (whole_flight.hpp)
    bool rock_found{};
    SpaceDock dock{};
    DockWorks works{};            // what the finished dock makes (dock_works.hpp)
    Voyage voyage{};              // where the whole probe is, and where it is bound (voyage.hpp)
    LivingWorld world{};          // the planet with life, and what is known of it (living_world.hpp)
    std::optional<LegacyBody> legacy{};   // there once the player has moved: the one of the two nobody is in
    NewWorlds worlds{};           // the worlds found in the sky, and what was done on them (new_worlds.hpp)
    [[nodiscard]] double iron_kg() const { return rock_iron_share * hauler.rock_kg + voyage_got(voyage).iron + dock.given_iron_kg - dock.iron_used_kg() - works.paid_iron_kg - world.paid_own_kg - world.idea_own_kg - worlds.paid_own_kg - wrecks.ring.own_kg - stars.own_kg(); }
    OldWrecks wrecks{};           // what is known of the two above the great rock (old_wrecks_log.hpp)
    StarWay stars{};              // other stars, and the way there (star_way.hpp). worlds is always where the ship is
};
// Hull plates that left the basin: in the hauler, in the bay, or welded on.
inline double orbit_plate_kg(const OrbitStay& o) {
    return (o.hauler.cargo == "plates" ? o.hauler.hold_kg : 0.0) + o.hauler.bay_plate_kg + (o.weld_s > 0.0 ? weld_plate_kg : 0.0);
}
inline bool orbit_valid(const OrbitStay& o) {
    double q = 0.0;
    for (const auto& v : {o.flight.position_m, o.flight.velocity_mps, o.flight.rate_rps}) for (const double x : v) if (!std::isfinite(x) || std::abs(x) > 1e7) return false;
    for (const double x : o.flight.attitude) {if (!std::isfinite(x)) return false; q += x * x;}
    for (const double x : {o.burn_gas_kg, o.burn_s, o.orbit_mps}) if (!std::isfinite(x) || x <= 0.0 || x > 5000.0) return false;
    if (!std::isfinite(o.flight.gas_kg) || o.flight.gas_kg < 0.0 || !std::isfinite(o.stern_gas_kg) || o.stern_gas_kg < 0.0 || o.stern_gas_kg > stern_gas_full_kg) return false;
    if (std::abs(q - 1.0) > 1e-6 || o.launch_tick < 0 || o.scheme >= flight_schemes.size()) return false;
    if (o.latched) {   // on the way in, or home
        const auto d = dock_offset(o.flight);
        if (!o.stern_found || d.off_line_m > dock_off_line_m + 1e-6 || d.along_m > -(dock_centres_m - stern_half_length_m) + 1e-6 || d.along_m < -2.0 || dock_facing(o.flight) < 0.95) return false;
    } else if (stern_gap_m(o.flight) < -1e-6 || o.flight.gas_kg < 0.0) return false;
    const double hold = hauler_hold_kg * (o.works.body.better == "hold" ? 2.0 : 1.0);
    if (!hauler_valid(o.hauler, hold) || !std::isfinite(o.weld_s) || o.weld_s < 0.0 || o.weld_s > weld_total_s) return false;
    // Only the joined probe sends the hauler off or welds. Welded, it stays joined.
    if (o.weld_s > 0.0 && !o.latched) return false;
    if (o.rock_found && !o.ship) return false;
    // Rock comes only from the rock, a hold at a time, and its ice gives so much gas.
    const auto& h = o.hauler;
    if ((h.cargo == "rock" || h.rock_kg > 0.0 || h.vented_kg > 0.0) && !o.rock_found) return false;
    if (h.rock_kg + voyage_got(o.voyage).kg > hold * static_cast<double>(h.trips) + 1e-6 || h.vented_kg > rock_ice_share * h.rock_kg + voyage_got(o.voyage).ice + 1e-6) return false;
    if (!dock_valid(o.dock) || ((o.dock.print_s > 0.0 || o.dock.working) && !o.rock_found) || o.iron_kg() < -1e-6) return false;
    if (o.dock.silos != o.works.silos || o.dock.stores != o.works.center.stores() || o.dock.holds != o.works.yard.holds() || !works_valid(o.works) || (!o.dock.done() && (o.works.cost_iron_kg() > 0.0 || o.works.order > 0))) return false;
    // The ship lies beside its rock for as long as it is at the other world, and nothing of it is out.
    if (!world_valid(o.world) || (o.world.any() && (!o.ship || !o.works.engine || !o.dock.done()))) return false;
    if (!o.world.home() && (!o.voyage.home() || o.voyage.plotted() || h.ordered || h.state != "docked" || h.hold_kg > 0.0)) return false;
    // A swarm is where its ship is.
    if (const auto& s = o.works.yard.swarm; s && (s->stage != "dock" ? o.worlds.home() : false)) return false;
    if (const auto& s = o.works.yard.swarm; s && s->away() && !o.worlds.there()) return false;
    if (!star_way_valid(o.stars, o.worlds) || (!o.stars.home() && (!o.ship || !o.world.home() || !o.voyage.home()))) return false;
    // A great ship takes the player to the worlds of our own sun, and nowhere while they are at home.
    const auto& great = o.works.station.great;
    if (great.away >= 0 && (o.worlds.home() || !o.stars.home())) return false;
    if (o.worlds.aboard > 1 && std::none_of(great.ships.begin(), great.ships.end(), [](const auto& s) { return s.landed; })) return false;
    if (!new_worlds_valid(o.worlds, great.away < 0 ? 1.0 : great_slower(great.ships[static_cast<std::size_t>(great.away)])) || (o.worlds.any() && (!o.ship || !o.works.engine || !o.dock.done()))) return false;
    if (!o.worlds.home() && (!o.world.home() || !o.voyage.home() || o.voyage.plotted() || h.ordered || h.state != "docked" || h.hold_kg > 0.0)) return false;
    if (!voyage_valid(o.voyage, o.works) || (o.voyage.any() && !o.ship) || o.works.hauled_heavy_kg > voyage_got(o.voyage).heavy + 1e-6) return false;
    // It leaves only with the hauler home and empty, and the builder has nothing to do by then.
    if ((o.voyage.plotted() || o.voyage.at != -1) && !o.dock.done()) return false;
    if (o.voyage.under_way() && (h.ordered || h.state != "docked" || h.hold_kg > 0.0)) return false;
    if (o.ship) {
        double n = 0.0;
        for (const auto& v : {o.ship->position_m, o.ship->velocity_mps, o.ship->rate_rps}) for (const double x : v) if (!std::isfinite(x) || std::abs(x) > 1e7) return false;
        for (const double x : o.ship->attitude) {if (!std::isfinite(x)) return false; n += x * x;}
        if (o.weld_s < weld_total_s || std::abs(n - 1.0) > 1e-6) return false;
    }
    if (!wrecks_valid(o.wrecks, o.voyage)) return false;
    if (o.legacy.has_value() != o.works.body.begun() || (o.legacy && !o.ship)) return false;
    if (o.legacy) {
        const auto& l = *o.legacy; double n = 0.0;
        for (const double x : l.at.position_m) if (!std::isfinite(x) || std::abs(x) > 1e5) return false;
        for (const double x : l.at.attitude) {if (!std::isfinite(x)) return false; n += x * x;}
        if (std::abs(n - 1.0) > 1e-6 || !std::isfinite(l.gas_kg) || l.gas_kg < 0.0 || l.gas_kg > (l.first ? successor_gas_kg : launch_tank_kg) + 1e-6 || o.ship->gas_kg > (l.first ? launch_tank_kg : successor_gas_kg) + 1e-6) return false;
    }
    return o.latched || o.stern_found || o.stern_gas_kg == stern_gas_full_kg;
}
}  // namespace everward::simulation
