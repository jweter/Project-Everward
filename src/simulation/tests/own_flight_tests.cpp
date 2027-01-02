// Own Flight Mk I (docs/SHIP_DESIGN_MK1.md).
#include "everward/simulation/own_flight.hpp"
#include <cstdio>
#include <cstdlib>
using namespace everward::simulation;
static int bad = 0;
#define CHECK(x) do {if (!(x)) {std::fprintf(stderr, "OWN_FLIGHT_FAIL line %d: %s\n", __LINE__, #x); ++bad;}} while (0)

static double solid(FlightState& at, const OwnShape& shape) {
    double hit = frame_contact_v1(at, [&](const FlightState& x) { return own_rock_touch(x, shape); });
    hit = std::max(hit, frame_contact_v1(at, [&](const FlightState& x) { return own_touch(x, shape, dock_beam_m, [](auto&& f) { dock_points(dock_pieces, f); }); }));
    return std::max(hit, frame_contact_v1(at, [&](const FlightState& x) { return own_touch(x, shape, yard_ball_m, [](auto&& f) { yard_points(f); }); }));
}
static double gap(const FlightState& at, const OwnShape& shape) {
    return std::min({own_rock_touch(at, shape).gap_m, own_touch(at, shape, dock_beam_m, [](auto&& f) { dock_points(dock_pieces, f); }).gap_m,
                     own_touch(at, shape, yard_ball_m, [](auto&& f) { yard_points(f); }).gap_m,
                     own_touch(at, shape, boom_ball_m, [](auto&& f) { boom_points(station_places_most, f); }).gap_m});
}
// A patient pilot with the player's own keys: nose to where the speed is missing, then the engine.
static FlightCommand pilot(const OwnShip& s, const OwnWheel& w, double mps) {
    const auto g = trial_gate_m(w.gate), way = trial_way(w.gate);
    Way to{}, miss{};
    double along = 0.0, off = own_apart_m(g, s.at.position_m);
    for (std::size_t i = 0; i < 3; ++i) along += way[i] * (s.at.position_m[i] - g[i]);
    off = std::sqrt(std::max(0.0, off * off - along * along));
    const double by = along > -2.0 && off > 0.95 * trial_gate_r_m(s) ? -14.0 : 4.0;      // beside the hoop: back before it first
    for (std::size_t i = 0; i < 3; ++i) to[i] = g[i] + way[i] * by - s.at.position_m[i];
    to = unit3(to);
    for (std::size_t i = 0; i < 3; ++i) miss[i] = to[i] * mps - s.at.velocity_mps[i];
    const double much = std::hypot(miss[0], miss[1], miss[2]);
    const auto b = flight_to_body(s.at.attitude, much > 0.4 ? unit3(miss) : to);
    FlightCommand c;
    const double yaw = std::atan2(b[1], b[0]), pitch = -std::atan2(b[2], std::hypot(b[0], b[1]));
    const double most = s.numbers.torque_nm / ((s.numbers.dry_kg + s.at.gas_kg) * s.numbers.gyration_m * s.numbers.gyration_m);
    const auto turn = [&](double off, double rate) { const double want = std::copysign(std::min(0.6, std::sqrt(1.2 * most * std::abs(off))), off); return std::clamp((want - rate) / (most * 0.15), -1.0, 1.0); };
    c.turn = {0.0, turn(pitch, s.at.rate_rps[1]), turn(yaw, s.at.rate_rps[2])};
    if (b[0] > 0.95 && much > 0.4) c.push[0] = std::min(1.0, much / 2.0);
    return c;
}

int main() {
    const auto starts = drawing_starts();
    // Any ship fits in its berth and at its mooring, at every size, and lies there untouched.
    for (auto d : starts) for (const double size : {drawing_size_min, 1.0, drawing_size_max}) {
        d.size = size;
        const auto n = drawing_numbers(d);
        auto s = own_ship(d, own_in_berth(d, n, n.gas_kg));
        if (gap(s.at, s.shape) < 1.0) {std::fprintf(stderr, "%s at %.1f: %.2f m free in the berth\n", d.name.c_str(), size, gap(s.at, s.shape)); ++bad;}
        std::vector<OwnShip> all(3, s);
        for (std::size_t i = 0; i < all.size(); ++i) { all[i].at = own_mooring(all, i); CHECK(gap(all[i].at, s.shape) > 1.0); CHECK(own_ship_valid(all[i]) == drawing_faults(d).empty()); }
        CHECK(own_touch(all[1].at, s.shape, s.shape.balls[0].r, [&](auto&& f) { for (const auto& b : s.shape.balls) f(own_ball_m(all[0].at, b)); }).gap_m > 0.0);
        CHECK(std::abs(flight_to_world(s.at.attitude, {1, 0, 0})[0] - yard_frame().ahead[0]) < 1e-9 && std::abs(flight_to_world(s.at.attitude, {0, 0, 1})[2] - yard_frame().up[2]) < 1e-9);
    }
    {   // However long the row of moorings grows, the ship at its end can be filled there, and only there.
        ShipDrawing d; for (const auto& x : starts) if (x.name == "Prime") d = x;
        d.size = drawing_size_max;
        std::vector<OwnShip> all(own_ships_most, own_ship(d, own_in_berth(d, drawing_numbers(d), 0.0)));
        for (std::size_t i = 0; i < all.size(); ++i) all[i].at = own_mooring(all, i);
        const Way rock = {0.0, 0.0, 0.0};
        CHECK(own_apart_m(all.back().at.position_m, rock) > own_fill_m);
        for (std::size_t i = 0; i < all.size(); ++i) CHECK(own_at_hoses(all, i, rock));
        all.back().at.position_m[0] += 400.0; CHECK(!own_at_hoses(all, all.size() - 1, rock));
    }
    // Nothing stands in a hoop, not even for the widest ship.
    for (auto d : starts) { d.size = drawing_size_max; auto s = own_ship(d, {});
        for (int g = 0; g < trial_gates; ++g) { s.at.position_m = trial_gate_m(g); s.at.attitude = attitude_from(trial_way(g), yard_frame().side, cross3(trial_way(g), yard_frame().side)); if (gap(s.at, s.shape) < 1.0) {std::fprintf(stderr, "%s: hoop %d has %.1f m free\n", d.name.c_str(), g, gap(s.at, s.shape)); ++bad;} } }
    // Every ready-made ship gets round the hoops on its own gas, out of its berth, and stops again.
    for (const auto& d : starts) {
        if (d.size < 0.15) continue;                           // one of a swarm: its little gas does not last for a round
        const auto n = drawing_numbers(d);
        auto s = own_ship(d, own_in_berth(d, n, std::min(n.gas_kg, 1000.0)));
        OwnWheel w; w.gate = 0;
        const double gas = s.at.gas_kg; double t = 0.0, hit = 0.0;
        while (w.gate >= 0 && t < 1800.0) { w.command = pilot(s, w, 7.0); own_step_v1(s, &w, flight_schemes[1], [&](FlightState& at) { const double h = solid(at, s.shape); hit = std::max(hit, h); return h; }); t += flight_step_s; }
        std::printf("%-10s round in %6.1f s, %5.1f of %5.0f kg of gas, knock %.1f m/s\n", d.name.c_str(), s.best_s, gas - s.at.gas_kg, gas, hit);
        CHECK(w.gate < 0 && s.best_s > trial_least_s && s.best_s == w.last_s && hit < 4.0);   // a large ship may brush something: this pilot looks only at the hoop
        double rest = 0.0;
        while (!s.still() && !s.towed() && rest < 300.0) { own_step_v1(s, nullptr, flight_schemes[1], [&](FlightState& at) { return solid(at, s.shape); }); rest += flight_step_s; }
        CHECK(s.still() && !s.towed());
    }
    // Into the rock at speed: it stays outside, and says how hard it was.
    {
        const auto d = starts[0]; const auto n = drawing_numbers(d);
        auto s = own_ship(d, own_in_berth(d, n, 100.0)); OwnWheel w;
        for (std::size_t i = 0; i < 3; ++i) s.at.velocity_mps[i] = -6.0 * yard_frame().up[i];
        for (int i = 0; i < 1200; ++i) { own_step_v1(s, &w, flight_schemes[0], [&](FlightState& at) { return solid(at, s.shape); }); CHECK(gap(s.at, s.shape) > -0.01); }
        CHECK(w.bump_mps > 4.0);
    }
    // Without gas it cannot stop: the tug takes it.
    {
        const auto d = starts[0]; const auto n = drawing_numbers(d);
        std::vector<OwnShip> all{own_ship(d, own_in_berth(d, n, 0.0))}; auto& s = all[0];
        s.at.velocity_mps = {5.0, 0.0, 0.0};
        own_step_v1(s, nullptr, flight_schemes[1], [](FlightState&) { return 0.0; });
        CHECK(s.towed());
        const auto from = own_now(all, 0); CHECK(own_apart_m(from.position_m, s.at.position_m) < 1e-9);
        s.tow_s = own_tow_time_s(all, 0); CHECK(own_apart_m(own_now(all, 0).position_m, own_mooring(all, 0).position_m) < 1e-9);
    }
    // The probe knocks against a ship that lies there.
    {
        const auto d = starts[0]; const auto n = drawing_numbers(d);
        const auto s = own_ship(d, own_in_berth(d, n, 0.0));
        FlightState probe; probe.position_m = s.at.position_m; CHECK(probe_own_touch(probe, s.at, s.shape).gap_m < 0.0);
        probe.position_m[2] += 200.0; CHECK(probe_own_touch(probe, s.at, s.shape).gap_m > 1.0);
    }
    if (!bad) std::puts("OWN_FLIGHT_PASS");
    return bad ? 1 : 0;
}
