#pragma once
// Native checks for the hauler and the weld (docs/HAULER_MK1.md), run by docking_native_smoke.cpp
// on a game with both halves of the probe joined.
#include "everward_sim_core.hpp"
#undef NDEBUG
#include <cassert>
#include <cmath>
#include <cstdio>
#include <string>

inline std::string check_hauler(const std::string& whole) {
    using namespace everward::simulation;
    using everward::binding::SimCore;
    const auto twice = [](const std::string& j) {
        SimCore b;
        if (!b.load_json(j)) {
            try {(void)deserialize_save_game(j);} catch (const std::exception& e) {std::fprintf(stderr, "HAULER save refused: %s\n", e.what());}
            std::abort();
        }
        assert(b.save_json() == j);
    };
    const auto until = [](SimCore& s, const char* state) {
        int n = 0;
        while (s.hauler().state != state && n < 20000) {assert(s.advance_ticks(1000000)); ++n;}
        assert(s.hauler().state == state);
        return n;
    };
    {   // The stern's gas counts while it is still coming over.
        auto f = deserialize_save_game(whole); auto& o = *f.probes[0].orbit;
        o.stern_gas_kg = 45.0; o.flight.gas_kg -= 45.0; f.probes[0].probe.material_inventory_kg["propellant:gas"] -= 45.0; f.probes[0].probe.storage_used_kg -= 45.0;
        const auto j = serialize_save_game(f); twice(j);
        SimCore early; assert(early.load_json(j) && early.hauler_blocker("plates").empty());
    }
    SimCore s; assert(s.load_json(whole) && s.docked());
    const double scrap = s.salvage().scrap_kg(), had = s.inventory_kg("propellant:gas");
    assert(s.hauler().state == "docked" && s.hauler_blocker("plates").empty() && !s.weld_blocker().empty() && !s.start_weld());
    // Fetching plates: fill, down, cut, wait, up. A save at every stage goes on the same way.
    assert(!s.send_hauler("gold", false) && s.send_hauler("plates", false) && !s.send_hauler("gas", false));
    until(s, "down"); twice(s.save_json());
    until(s, "loading"); assert(s.advance_ticks(200000000)); twice(s.save_json());
    if (std::abs(s.salvage().scrap_kg() - scrap - s.hauler().hold_kg) > 1e-6 || s.hauler().hold_kg < 5.0) {
        std::fprintf(stderr, "HAULER cut %.3f for a hold of %.3f\n", s.salvage().scrap_kg() - scrap, s.hauler().hold_kg); std::abort();
    }
    until(s, "below"); const auto below = s.save_json(); twice(below);
    until(s, "up"); twice(s.save_json());
    until(s, "docked"); assert(s.advance_ticks(5000000) && !s.hauler().ordered);
    assert(std::abs(s.hauler().bay_plate_kg - hauler_hold_kg) < 1e-6 && s.inventory_kg("propellant:gas") < had);
    twice(s.save_json());
    {   // The same from the save below.
        SimCore again; assert(again.load_json(below));
        until(again, "docked"); assert(again.advance_ticks(5000000) && std::abs(again.hauler().bay_plate_kg - hauler_hold_kg) < 1e-6);
    }
    // The weld: straps over the break, by current. Then nothing lets go any more.
    assert(s.weld_blocker().empty() && s.start_weld() && !s.undock());
    assert(s.advance_ticks(60000000)); twice(s.save_json());
    assert(s.hauler().bay_plate_kg < 1e-6 && !s.welded() && s.weld_share() > 0.1 && s.weld_share() < 1.0);
    for (int i = 0; i < 4000 && !s.welded(); ++i) assert(s.advance_ticks(1000000));
    assert(s.welded() && s.docked() && !s.undock() && !s.start_weld());
    const auto one = s.save_json(); twice(one);
    // Gas: what the tender baked below comes up. With too little there, the trip would only cost.
    SimCore t; assert(t.load_json(one));
    if (t.tender_jar_kg() < hauler_jar_worth_kg) assert(!t.hauler_blocker("gas").empty() && !t.send_hauler("gas", false));
    for (int i = 0; i < 100000 && t.tender_jar_kg() < 90.0; ++i) assert(t.advance_ticks(1000000));
    const double jar = t.tender_jar_kg(), tank = t.inventory_kg("propellant:gas");
    assert(jar >= 90.0 && t.send_hauler("gas", false));
    until(t, "down"); until(t, "docked"); assert(t.advance_ticks(40000000));
    assert(t.inventory_kg("propellant:gas") > tank + 10.0 && t.hauler().jar_drawn_kg > s.hauler().jar_drawn_kg + 60.0 && !t.hauler().ordered);
    assert(std::abs(t.free_flight()->gas_kg - t.inventory_kg("propellant:gas")) < 1e-9);

    // Forged: plates nobody cut, gas nobody baked, a weld without plates, a hauler nobody found.
    for (int k = 0; k < 5; ++k) {
        auto f = deserialize_save_game(k == 4 ? whole : one); auto& o = *f.probes[0].orbit;
        if (k == 0) o.hauler.bay_plate_kg += 400.0;
        if (k == 1) o.hauler.burned_kg = -50.0;
        if (k == 2) o.hauler.jar_drawn_kg += 500.0;
        if (k == 3) o.hauler.state = "elsewhere";
        if (k == 4) o.latched = false, o.weld_s = weld_total_s;
        SimCore bad; if (bad.load_json(serialize_save_game(f))) {std::fprintf(stderr, "HAULER forged %d was accepted\n", k); std::abort();}
    }
    std::printf("HAULER_NATIVE_PASS %.0f kg of plates for %.1f kg of gas\n", hauler_hold_kg, had - s.inventory_kg("propellant:gas"));
    return one;
}
