#pragma once
// Own Flight Mk I (docs/SHIP_DESIGN_MK1.md): what is kept of a ship the player drew, had built and
// took out of its berth, and what its drawing makes of it. How it is flown is in own_flight.hpp.
#include "everward/simulation/free_flight.hpp"
#include "everward/simulation/ship_drawing.hpp"

#include <optional>

namespace everward::simulation {
using Way = std::array<double, 3>;
inline constexpr std::size_t own_ships_most = 6;
inline constexpr double trial_least_s = 10.0;          // nobody is faster: what a save is held to
inline FlightCraft own_craft(const DrawingNumbers& n) {
    return {{n.thrust_n, n.jets_n, n.jets_n}, n.jets_n, drawing_exhaust_mps, n.gyration_m, n.torque_nm, n.jet_arm_m};
}
// Balls along the body and at the ends of what hangs outside, in flight axes from the centre of mass.
struct OwnShape {
    struct Ball { Way at; double r; };
    std::vector<Ball> balls;
    double reach_m{};                                  // of the farthest ball
    double wide_m{};                                   // the same, across the ship
};
inline OwnShape own_shape(const ShipDrawing& d, const DrawingNumbers& n) {
    OwnShape s;
    const double r = drawing_radius_m * d.size;
    const auto add = [&](double x, double y, double z, double ball) {
        s.balls.push_back({{n.middle_m - x, y, z}, ball});
        s.reach_m = std::max(s.reach_m, std::hypot(n.middle_m - x, y, z) + ball);
        s.wide_m = std::max(s.wide_m, std::hypot(y, z) + ball);
    };
    if (d.form != "line") {
        const auto f = drawing_frame(d); const double k = d.size;
        const auto rod = [&](const DrawingWay& a, const DrawingWay& b, double ball) {
            const double l = std::hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]); const int bits = std::max(1, static_cast<int>(std::ceil(l / std::max(1.2 * ball, 0.9))));
            for (int i = 0; i <= bits; ++i) { const double u = static_cast<double>(i) / bits; add(k * (a[0] + (b[0] - a[0]) * u), k * (a[1] + (b[1] - a[1]) * u), k * (a[2] + (b[2] - a[2]) * u), k * ball); }
        };
        for (std::size_t i = 0; i < d.body.size(); ++i) { const double in = std::max(0.0, 0.5 * drawing_part(d.body[i])->long_m - drawing_radius_m); rod(drawing_along(f.seats[i].at, f.seats[i].back, -in), drawing_along(f.seats[i].at, f.seats[i].back, in), drawing_radius_m); }
        for (const auto& b : f.beams) rod(b.a, b.b, b.r);
        for (const auto& q : d.outside) { const auto p = drawing_hung(d, f, q, drawing_part(q.part)->long_m); add(k * p[0], k * p[1], k * p[2], 0.7 * k); }
        return s;
    }
    const double inner = std::max(0.0, n.long_m - 2.0 * r);
    const int most = std::max(1, static_cast<int>(std::ceil(inner / r)));
    for (int i = 0; i <= most; ++i) add(r + inner * i / most, 0.0, 0.0, r);
    for (const auto& f : d.outside) {
        const double out = (drawing_radius_m + drawing_part(f.part)->long_m) * d.size;
        add(drawing_row_m(d, f.on, f.row), f.side == side_port ? out : f.side == side_starboard ? -out : 0.0,
            f.side == side_top ? out : f.side == side_bottom ? -out : 0.0, 0.7 * d.size);
    }
    return s;
}

// What a ship was before it was rebuilt (docs/SHIP_MAKES_MK1.md): which parts it had, since when, and how fast it was round the hoops.
struct ShipChapter {
    ShipDrawing drawing;
    int major{1}, minor{};
    double since_s{-1.0};                              // in orbit; below zero when nobody wrote it down
    double best_s{};
};
inline constexpr std::size_t ship_chapters_most = 7;
// Its place out there. What follows from the drawing is worked out once, and never saved.
struct OwnShip {
    ShipDrawing drawing;
    FlightState at;
    double tow_s{-1.0};                                // the tug has had it since; below zero while it has not
    double best_s{};                                   // round the hoops, 0 before the first time
    int major{1}, minor{};                             // its version, and since when
    double since_s{-1.0};
    std::vector<ShipChapter> past;                     // the first it was comes first
    std::optional<FlightState> from;                   // out at another world: its place in the hall it left (docs/GREAT_SHIPS_MK1.md)
    DrawingNumbers numbers;
    OwnShape shape;
    [[nodiscard]] bool towed() const { return tow_s >= 0.0; }
    [[nodiscard]] bool still() const {
        for (std::size_t i = 0; i < 3; ++i) if (at.velocity_mps[i] != 0.0 || at.rate_rps[i] != 0.0) return false;
        return true;
    }
};
inline OwnShip own_ship(const ShipDrawing& d, const FlightState& at) {
    OwnShip s; s.drawing = d; s.at = at; s.numbers = drawing_numbers(d); s.shape = own_shape(d, s.numbers);
    return s;
}
inline bool ship_version_ok(int major, int minor, double since_s) { return major >= 1 && major < 10000 && minor >= 0 && minor < 10000 && std::isfinite(since_s) && (since_s >= 0.0 || since_s == -1.0); }
inline bool own_ship_valid(const OwnShip& s) {
    if (!ship_version_ok(s.major, s.minor, s.since_s) || s.past.size() > ship_chapters_most) return false;
    for (std::size_t i = 0; i < s.past.size(); ++i) {
        const auto& c = s.past[i]; const auto& next_major = i + 1 < s.past.size() ? s.past[i + 1].major : s.major; const auto& next_minor = i + 1 < s.past.size() ? s.past[i + 1].minor : s.minor;
        if (!ship_version_ok(c.major, c.minor, c.since_s) || !drawing_refused(c.drawing).empty() || !std::isfinite(c.best_s) || (c.best_s != 0.0 && c.best_s < trial_least_s)) return false;
        if (next_major < c.major || (next_major == c.major && next_minor <= c.minor)) return false;      // later versions come later
    }
    if (!drawing_refused(s.drawing).empty() || !drawing_faults(s.drawing).empty()) return false;
    for (const FlightState* at : {&s.at, s.from ? &*s.from : &s.at}) {
        double n = 0.0;
        for (const double x : at->attitude) { if (!std::isfinite(x)) return false; n += x * x; }
        if (std::abs(n - 1.0) > 1e-6) return false;
    }
    for (std::size_t i = 0; i < 3; ++i) if (!std::isfinite(s.at.position_m[i]) || std::abs(s.at.position_m[i]) > 1e5 || !std::isfinite(s.at.velocity_mps[i]) || std::abs(s.at.velocity_mps[i]) > 1e4 || !std::isfinite(s.at.rate_rps[i]) || std::abs(s.at.rate_rps[i]) > 100.0) return false;
    if (!std::isfinite(s.at.gas_kg) || s.at.gas_kg < 0.0 || s.at.gas_kg > s.numbers.gas_kg + 1e-9) return false;
    if (!std::isfinite(s.tow_s) || (s.tow_s < 0.0 && s.tow_s != -1.0)) return false;
    return std::isfinite(s.best_s) && (s.best_s == 0.0 || s.best_s >= trial_least_s);
}
// Another form or size makes it a new design, and that takes the next whole number. New parts make it a little newer.
inline std::array<int, 2> ship_next_version(const OwnShip& s, const ShipDrawing& d) {
    return d.form != s.drawing.form || d.size != s.drawing.size ? std::array<int, 2>{s.major + 1, 0} : std::array<int, 2>{s.major, s.minor + 1};
}
inline std::vector<ShipChapter> ship_history_after(const OwnShip& s) {
    auto past = s.past; past.push_back({s.drawing, s.major, s.minor, s.since_s, s.best_s});
    if (past.size() > ship_chapters_most) past.erase(past.begin() + 1);      // never the first
    return past;
}
}  // namespace everward::simulation
