#pragma once
// Swarm Mk I (docs/SWARM_MK1.md). Versioned gameplay balance (v1).
//
// Very small craft of the player's own drawing. The ship carries them to another world and lets them
// go into one ring round it. The world turns under the ring, and each craft draws a strip of the map
// on every round. What they can do follows from the drawing: a larger eye sees a wider strip, more
// of them see more at once, tanks decide how steep a ring they reach, and a dish sees by radar.
#include "everward/simulation/new_ground.hpp"
#include "everward/simulation/ship_drawing.hpp"
#include <cstdint>

namespace everward::simulation {
inline constexpr double swarm_size_most = 0.3;             // of a drawing: larger ones are ships
inline constexpr double swarm_rack_kg = 150.0;             // what the rack under the ship holds, tanks full
inline constexpr int swarm_most = 24;
inline constexpr double swarm_ship_tilt_deg = 20.0;        // of the ship's own road round a world
inline constexpr double swarm_low_r = 1.12, swarm_high_r = 3.1;   // radii from the middle: their ring, and the ship
inline constexpr double swarm_drop_share = 0.04;           // of their speed down there: to go down, and again to come up
inline constexpr double swarm_up_s = 150.0;                // back to the ship
inline constexpr double swarm_node = 0.3;                  // where their ring crosses the middle, from the sun's side eastward
inline constexpr double swarm_look_s = 0.5;
inline constexpr double swarm_light = 0.05;                // the sun must stand so high for an eye
inline constexpr double swarm_site_deg = 10.0;             // round a landing place: so much of it has to be seen
inline constexpr double swarm_mapped = 0.6;                // from so much of the map on a world counts as charted
inline constexpr int chart_wide = 48, chart_high = 24, chart_cells = chart_wide * chart_high;
inline constexpr double swarm_deg = 3.14159265358979323846 / 180.0;

// The map the swarms have drawn of a world: one bit for each square of 7.5 degrees, south first, and west first.
struct SwarmChart {
    std::array<std::uint64_t, chart_cells / 64> bits{};
    [[nodiscard]] bool has(int c) const { return (bits[static_cast<std::size_t>(c / 64)] >> (c % 64)) & 1u; }
    void set(int c) { bits[static_cast<std::size_t>(c / 64)] |= std::uint64_t{1} << (c % 64); }
    [[nodiscard]] bool any() const { for (const auto b : bits) if (b) return true; return false; }
    [[nodiscard]] static double lat(int c) { return ((c / chart_wide + 0.5) / chart_high - 0.5) * 180.0 * swarm_deg; }
    [[nodiscard]] static double lon(int c) { return (c % chart_wide + 0.5) / chart_wide; }        // share of a turn
    // Of the ground, not of the squares: those at the ends are small.
    [[nodiscard]] double share() const {
        double seen = 0.0, all = 0.0;
        for (int c = 0; c < chart_cells; ++c) { const double k = std::cos(lat(c)); all += k; if (has(c)) seen += k; }
        return seen / all;
    }
};
inline double chart_apart(double lat_a, double lon_a, double lat_b, double lon_b) {   // radians; longitudes as shares of a turn
    return std::acos(std::clamp(std::sin(lat_a) * std::sin(lat_b) + std::cos(lat_a) * std::cos(lat_b) * std::cos(360.0 * swarm_deg * (lon_a - lon_b)), -1.0, 1.0));
}
inline double chart_site_share(const SwarmChart& m, const NewSiteFacts& p) {
    int seen = 0, all = 0;
    for (int c = 0; c < chart_cells; ++c) if (chart_apart(SwarmChart::lat(c), SwarmChart::lon(c), p.lat_deg * swarm_deg, p.lon) <= swarm_site_deg * swarm_deg) { ++all; seen += int(m.has(c)); }
    return all > 0 ? static_cast<double>(seen) / all : 0.0;
}
inline std::string chart_to_text(const SwarmChart& m) {
    std::string out; out.reserve(chart_cells / 4);
    for (const auto b : m.bits) for (int k = 0; k < 16; ++k) out += "0123456789abcdef"[(b >> (4 * k)) & 15u];
    return out;
}
inline bool chart_from_text(std::string_view t, SwarmChart& m) {
    if (t.size() != chart_cells / 4) return false;
    for (std::size_t i = 0; i < t.size(); ++i) {
        const auto v = std::string_view("0123456789abcdef").find(t[i]);
        if (v == std::string_view::npos) return false;
        m.bits[i / 16] |= static_cast<std::uint64_t>(v) << (4 * (i % 16));
    }
    return true;
}

struct Swarm {
    ShipDrawing drawing;
    int count{};
    double done_s{};                     // of the work on all of them
    double gas_kg{};                     // in each
    std::string stage{"dock"};           // dock, aboard, out, back
    double tilt_deg{}, age_s{}, left_s{};   // of the ring; since they were let go; until they are back
    DrawingNumbers each;                 // of one; follows from the drawing
    double iron_kg{}, heavy_kg{}, work_s{};   // of all of them
    [[nodiscard]] bool ready() const { return done_s >= work_s; }
    [[nodiscard]] double share() const { return ready() ? 1.0 : done_s / work_s; }
    [[nodiscard]] bool out() const { return stage == "out"; }
    [[nodiscard]] bool away() const { return stage == "out" || stage == "back"; }
    [[nodiscard]] bool radar() const { return std::any_of(drawing.outside.begin(), drawing.outside.end(), [](const auto& f) { return drawing_base(f.part) == "dish"; }); }
    [[nodiscard]] double eye_deg() const { return std::min(9.0, 30.0 * drawing.size); }        // half the strip it sees
    [[nodiscard]] double speed_mps() const { return drawing_exhaust_mps * std::log1p(gas_kg / each.dry_kg); }
};
inline int swarm_fits(const DrawingNumbers& n) { return n.dry_kg <= 0.0 ? 0 : std::min(swarm_most, static_cast<int>(swarm_rack_kg / (n.dry_kg + n.gas_kg))); }
// Why this drawing makes no swarm, "" when it does.
inline std::string swarm_refused(const ShipDrawing& d) {
    if (const auto r = drawing_refused(d); !r.empty()) return r;
    if (d.size > swarm_size_most + 1e-9) return "A swarm is made of craft no larger than size 0.3";
    if (const auto wrong = drawing_faults(d); !wrong.empty()) return wrong.front().words;
    return swarm_fits(drawing_numbers(d)) < 1 ? "One of these alone is too heavy for the rack" : std::string{};
}
inline Swarm swarm_for(const ShipDrawing& d, int count) {
    Swarm s; s.drawing = d; s.count = count; s.each = drawing_numbers(d);
    s.iron_kg = count * s.each.iron_kg; s.heavy_kg = count * s.each.heavy_kg; s.work_s = count * s.each.work_s;
    return s;
}

// ---- Round a world.
inline double swarm_low_mps(const NewWorldFacts& w) { return std::sqrt(w.gravity * w.radius_km * 1000.0 / swarm_low_r); }
inline double swarm_high_mps(const NewWorldFacts& w) { return std::sqrt(w.gravity * w.radius_km * 1000.0 / swarm_high_r); }
inline double swarm_round_s(const NewWorldFacts& w) { return 0.11803 * w.day_s; }          // never the same strips two days running
inline double swarm_keep_mps(const NewWorldFacts& w) { return swarm_drop_share * swarm_low_mps(w); }
// Leaning a ring over costs twice its speed times the sine of half the angle. High up the ship is slow, so it is cheap to do before they go down.
inline double swarm_drop_mps(const NewWorldFacts& w, double tilt_deg) { return swarm_drop_share * swarm_low_mps(w) + 2.0 * swarm_high_mps(w) * std::sin(0.5 * swarm_deg * std::abs(tilt_deg - swarm_ship_tilt_deg)); }
inline double swarm_lean_mps(const NewWorldFacts& w, double by_deg) { return 2.0 * swarm_low_mps(w) * std::sin(0.5 * swarm_deg * std::abs(by_deg)); }
// The steepest ring they reach from the ship and still come home from; below zero when they reach none.
inline double swarm_reach_deg(const Swarm& s, const NewWorldFacts& w) {
    const double spare = s.speed_mps() - swarm_keep_mps(w) - swarm_drop_mps(w, swarm_ship_tilt_deg);
    if (spare < 0.0) return -1.0;
    return std::min(90.0, swarm_ship_tilt_deg + 2.0 * std::asin(std::min(1.0, spare / (2.0 * swarm_high_mps(w)))) / swarm_deg);
}
inline void swarm_burn(Swarm& s, double mps) { s.gas_kg = std::max(0.0, (s.each.dry_kg + s.gas_kg) * std::exp(-mps / drawing_exhaust_mps) - s.each.dry_kg); }

struct SwarmSpot { double lat{}, east{}; };                // as seen from outside: east of the sun's side
inline SwarmSpot swarm_spot(const Swarm& s, const NewWorldFacts& w, int k, double age_s) {
    const double a = 360.0 * swarm_deg * (age_s / swarm_round_s(w) + static_cast<double>(k) / s.count), i = s.tilt_deg * swarm_deg;
    return {std::asin(std::clamp(std::sin(i) * std::sin(a), -1.0, 1.0)), swarm_node + std::atan2(std::cos(i) * std::sin(a), std::cos(a))};
}
inline double swarm_lon(const NewWorldFacts& w, double east, double t_s) { return world_detail::fract(east / (360.0 * swarm_deg) - t_s / w.day_s + 0.5); }
inline bool swarm_hazy(const NewWorldFacts& w) { return w.kind == new_haze || w.kind == new_salt; }
// Half the strip one of them sees where it is, in degrees; 0 when it sees nothing.
inline double swarm_sees_deg(const Swarm& s, const NewWorldFacts& w, const SwarmSpot& at, double t_s) {
    const double d = new_sun_lat(w, t_s), sun = std::sin(at.lat) * std::sin(d) + std::cos(at.lat) * std::cos(d) * std::cos(at.east);
    if (!swarm_hazy(w) && sun > swarm_light) return s.eye_deg();
    return s.radar() ? 0.7 * s.eye_deg() : 0.0;
}
inline bool chart_mark(SwarmChart& m, double lat, double lon, double half_deg) {
    bool fresh = false;
    const double r = half_deg * swarm_deg, tall = 180.0 / chart_high;
    const int low = std::max(0, static_cast<int>(std::floor(((lat / swarm_deg - half_deg) + 90.0) / tall))), high = std::min(chart_high - 1, static_cast<int>(std::floor(((lat / swarm_deg + half_deg) + 90.0) / tall)));
    for (int j = low; j <= high; ++j) for (int i = 0; i < chart_wide; ++i) {
        const int c = j * chart_wide + i;
        if (!m.has(c) && chart_apart(SwarmChart::lat(c), SwarmChart::lon(c), lat, lon) <= r) { m.set(c); fresh = true; }
    }
    return fresh;
}
// Returns true when the map has grown. t_s: the time at the beginning of the step.
inline bool swarm_step_v1(Swarm& s, const NewWorldFacts& w, SwarmChart& m, double t_s, double dt) {
    if (s.stage == "back") {
        s.left_s = std::max(0.0, s.left_s - dt);
        if (s.left_s <= 0.0) { s.stage = "aboard"; s.tilt_deg = s.age_s = 0.0; }
        return false;
    }
    if (!s.out()) return false;
    bool fresh = false;
    const double to = s.age_s + dt;
    for (double n = std::floor(s.age_s / swarm_look_s) + 1.0; n * swarm_look_s <= to; n += 1.0) for (int k = 0; k < s.count; ++k) {
        const double age = n * swarm_look_s, t = t_s + age - s.age_s;
        const auto at = swarm_spot(s, w, k, age);
        if (const double half = swarm_sees_deg(s, w, at, t); half > 0.0) fresh = chart_mark(m, at.lat, swarm_lon(w, at.east, t), half) || fresh;
    }
    s.age_s = to;
    return fresh;
}
inline bool swarm_valid(const Swarm& s) {
    if (!swarm_refused(s.drawing).empty() || s.drawing.name.empty() || s.count < 1 || s.count > swarm_fits(s.each)) return false;
    for (const double v : {s.done_s, s.gas_kg, s.tilt_deg, s.age_s, s.left_s}) if (!std::isfinite(v) || v < 0.0) return false;
    if (s.done_s > s.work_s || s.gas_kg > s.each.gas_kg + 1e-9 || s.tilt_deg > 90.0 || s.age_s > 1e12 || s.left_s > swarm_up_s) return false;
    if (!s.ready() && (s.stage != "dock" || s.gas_kg > 0.0)) return false;
    if (s.stage != "dock" && s.stage != "aboard" && !s.away()) return false;
    return s.out() ? s.left_s == 0.0 : s.stage == "back" ? s.left_s > 0.0 : s.tilt_deg == 0.0 && s.age_s == 0.0 && s.left_s == 0.0;
}
}  // namespace everward::simulation
