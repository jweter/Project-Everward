#pragma once
// Native checks for the welded probe flying as one craft (docs/WHOLE_FLIGHT_MK1.md), run by
// docking_native_smoke.cpp on a game with the break just welded.
#include "everward_sim_core.hpp"
#undef NDEBUG
#include <cassert>
#include <cmath>
#include <cstdio>
#include <string>

inline std::string check_whole_flight(const std::string& welded) {
    using namespace everward::simulation;
    using everward::binding::SimCore;
    const auto twice = [](const std::string& j) {
        SimCore b;
        if (!b.load_json(j)) {
            try {(void)deserialize_save_game(j);} catch (const std::exception& e) {std::fprintf(stderr, "WHOLE save refused: %s\n", e.what());}
            std::abort();
        }
        assert(b.save_json() == j);
    };
    SimCore s; assert(s.load_json(welded) && s.welded());
    assert(s.advance_ticks(100000) && s.ship() && s.docked());
    const auto start = s.ship()->position_m;
    const double had = s.inventory_kg("propellant:gas");
    twice(s.save_json());
    // Turn toward the rock, burn, coast, stop beside it: only what the keys can ask for.
    const auto len = [](const std::array<double, 3>& v) {return std::hypot(v[0], v[1], v[2]);};
    double seconds = 0.0;
    bool saved = false;
    for (; seconds < 400.0 && !s.rock_found(); seconds += 0.1) {
        const auto f = *s.ship();
        std::array<double, 3> way{};
        for (std::size_t i = 0; i < 3; ++i) way[i] = rock_centre_m[i] - f.position_m[i];
        const double far = len(way);
        for (auto& x : way) x /= far;
        const auto seen = flight_to_body(f.attitude, way);
        double closing = 0.0; for (std::size_t i = 0; i < 3; ++i) closing += f.velocity_mps[i] * way[i];
        const double yaw = std::atan2(seen[1], seen[0]), pitch = std::atan2(seen[2], std::hypot(seen[0], seen[1]));
        FlightCommand c;
        c.turn[2] = std::clamp(3.0 * (yaw - 3.0 * f.rate_rps[2]), -1.0, 1.0);
        c.turn[1] = std::clamp(3.0 * (-pitch - 3.0 * f.rate_rps[1]), -1.0, 1.0);
        const double gap = rock_gap_m(f), most = std::clamp(0.06 * gap, 0.25, 12.0);
        if (std::abs(yaw) < 0.1 && std::abs(pitch) < 0.1 && closing < most) c.push[0] = 1.0;
        if (closing > 1.3 * most || gap < 12.0) c.brake = true;
        s.set_flight_command(c);
        assert(s.advance_ticks(100000));
        if (!saved && closing > 6.0) {saved = true; twice(s.save_json());}
    }
    if (!s.rock_found()) {std::fprintf(stderr, "WHOLE never got to the rock: gap %.1f after %.0f s, gas %.1f\n", rock_gap_m(*s.ship()), seconds, s.ship()->gas_kg); std::abort();}
    const double used = had - s.inventory_kg("propellant:gas");
    assert(saved && used > 5.0 && used < 24.0 && s.docked() && s.welded());
    assert(std::abs(s.ship()->gas_kg - s.inventory_kg("propellant:gas")) < 1e-9);
    s.set_flight_command({}); assert(s.advance_ticks(5000000));
    const auto there = s.save_json(); twice(there);
    {   // Flown at it on purpose, the hull stops at the ground.
        SimCore ram; assert(ram.load_json(there));
        double hit = 0.0;
        for (int i = 0; i < 300; ++i) {
            const auto f = *ram.ship(); FlightCommand c;
            const auto t = rock_touch(f); const auto in = flight_to_body(f.attitude, t.out);
            for (std::size_t k = 0; k < 3; ++k) c.push[k] = -in[k];
            ram.set_flight_command(c); assert(ram.advance_ticks(100000));
            hit = std::max(hit, ram.stern_bump_mps()); assert(rock_gap_m(*ram.ship()) > -1e-4);
        }
        assert(hit > 0.1);
    }
    // Mining the rock: gas and iron, trip after trip, the ship held still meanwhile.
    {
        SimCore m; assert(m.load_json(there) && m.hauler_blocker("rock").empty() && !m.send_hauler("gold", false));
        const double tank = m.inventory_kg("propellant:gas");
        assert(m.send_hauler("rock", true));
        FlightCommand c; c.push[0] = 1.0; m.set_flight_command(c);
        for (const char* state : {"down", "loading", "up"}) {
            int n = 0; while (m.hauler().state != state && n < 2000) {assert(m.advance_ticks(1000000)); ++n;}
            assert(m.hauler().state == state && m.ship_held()); twice(m.save_json());
        }
        assert(m.advance_ticks(1800000000));
        assert(m.hauler().trips > s.hauler().trips + 3 && m.iron_kg() > 80.0 && m.inventory_kg("propellant:gas") > tank + 60.0);
        assert(flight_still(*m.ship()) && std::hypot(m.ship()->position_m[0] - s.ship()->position_m[0], m.ship()->position_m[1] - s.ship()->position_m[1]) < 3.0);
        m.recall_hauler();
        int n = 0; while (m.hauler().ordered && n < 2000) {assert(m.advance_ticks(1000000)); ++n;}
        m.set_flight_command({});
        assert(!m.ship_held()); twice(m.save_json());
        std::printf("ROCK_NATIVE_PASS %lld trips, %.0f kg of iron, %.0f kg of gas\n", static_cast<long long>(m.hauler().trips), m.iron_kg(), m.inventory_kg("propellant:gas"));
        for (int k = 0; k < 2; ++k) {   // iron out of nothing, more gas gone than there was ice
            auto f = deserialize_save_game(m.save_json()); auto& o = *f.probes[0].orbit;
            if (k == 0) o.hauler.rock_kg *= 3.0;
            if (k == 1) o.hauler.vented_kg = o.hauler.rock_kg;
            SimCore bad; if (bad.load_json(serialize_save_game(f))) {std::fprintf(stderr, "ROCK forged %d was accepted\n", k); std::abort();}
        }
    }
    // The hauler goes from here too. The computer holds the ship level for it, whatever is held down.
    if (s.hauler_blocker("plates").empty()) {
        assert(s.send_hauler("plates", false));
        FlightCommand c; c.push[0] = 1.0; s.set_flight_command(c);
        int n = 0;
        while (s.hauler().state != "down" && n < 20000) {assert(s.advance_ticks(1000000)); ++n;}
        assert(s.hauler().state == "down" && whole_level(*s.ship()));
        twice(s.save_json());
    }
    // Forged: a ship nobody welded, one inside the rock, one that is not a number.
    for (int k = 0; k < 3; ++k) {
        auto f = deserialize_save_game(there); auto& o = *f.probes[0].orbit;
        if (k == 0) o.weld_s = 0.5 * weld_total_s;
        if (k == 1) o.ship->position_m = rock_centre_m;
        if (k == 2) o.ship->attitude = {2.0, 0.0, 0.0, 0.0};
        SimCore bad; if (bad.load_json(serialize_save_game(f))) {std::fprintf(stderr, "WHOLE forged %d was accepted\n", k); std::abort();}
    }
    double gone = 0.0; for (std::size_t i = 0; i < 3; ++i) gone += (s.ship()->position_m[i] - start[i]) * (s.ship()->position_m[i] - start[i]);
    std::printf("WHOLE_FLIGHT_NATIVE_PASS %.0f m in %.0f s for %.1f kg\n", std::sqrt(gone), seconds, used);
    return there;
}
