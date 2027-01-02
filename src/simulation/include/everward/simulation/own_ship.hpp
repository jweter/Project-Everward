#pragma once
// Own Flight Mk I (docs/SHIP_DESIGN_MK1.md): what is kept of a ship the player drew, had built and
// took out of its berth, and what its drawing makes of it. How it is flown is in own_flight.hpp.
#include "everward/simulation/free_flight.hpp"
#include "everward/simulation/ship_drawing.hpp"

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

// Its place out there. What follows from the drawing is worked out once, and never saved.
struct OwnShip {
    ShipDrawing drawing;
    FlightState at;
    double tow_s{-1.0};                                // the tug has had it since; below zero while it has not
    double best_s{};                                   // round the hoops, 0 before the first time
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
inline bool own_ship_valid(const OwnShip& s) {
    if (!drawing_refused(s.drawing).empty() || !drawing_faults(s.drawing).empty()) return false;
    double n = 0.0;
    for (const double x : s.at.attitude) { if (!std::isfinite(x)) return false; n += x * x; }
    if (std::abs(n - 1.0) > 1e-6) return false;
    for (std::size_t i = 0; i < 3; ++i) if (!std::isfinite(s.at.position_m[i]) || std::abs(s.at.position_m[i]) > 1e5 || !std::isfinite(s.at.velocity_mps[i]) || std::abs(s.at.velocity_mps[i]) > 1e4 || !std::isfinite(s.at.rate_rps[i]) || std::abs(s.at.rate_rps[i]) > 100.0) return false;
    if (!std::isfinite(s.at.gas_kg) || s.at.gas_kg < 0.0 || s.at.gas_kg > s.numbers.gas_kg + 1e-9) return false;
    if (!std::isfinite(s.tow_s) || (s.tow_s < 0.0 && s.tow_s != -1.0)) return false;
    return std::isfinite(s.best_s) && (s.best_s == 0.0 || s.best_s >= trial_least_s);
}
}  // namespace everward::simulation
