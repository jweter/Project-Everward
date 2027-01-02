#pragma once
// Old Wrecks Mk I in a saved game (docs/OLD_WRECKS_MK1.md).
#include "voyage_check.hpp"
#include "everward/simulation/old_wrecks.hpp"

// there: a save beside some other place, with every place seen.
inline void check_old_wrecks(const std::string& there) {
    using namespace everward::binding; using namespace everward::simulation;
    const auto twice = [](const std::string& json) {SimCore again; assert(again.load_json(json)); assert(again.save_json() == json);};
    assert(there.find("\"wrecks\"") == std::string::npos);
    auto moved = deserialize_save_game(there);
    auto& o = *moved.probes[0].orbit;
    assert(o.works.seen[wreck_place] && !o.wrecks.any());
    o.voyage.at = wreck_place; o.voyage.been[wreck_place] = true; o.voyage.reached = true;
    // Before a trace, and still.
    const auto stand = [&](std::size_t i) {
        const auto& t = wreck_traces[i]; const auto at = wreck_to_flight_m(t.at_m);
        o.ship->attitude = facing({-t.out[0], -t.out[1], -t.out[2]}); o.ship->velocity_mps = {}; o.ship->rate_rps = {};
        for (std::size_t k = 0; k < 3; ++k) o.ship->position_m[k] = at[k] + t.out[k] * (30.0 + whole_pivot_m);
        return serialize_save_game(moved);
    };
    const auto flash = [](SimCore& s, int n) {for (int i = 0; i < n; ++i) {assert(s.flash_at_wreck()); assert(s.advance_ticks(500000));} assert(s.advance_ticks(2500000));};
    std::string last;
    for (std::size_t i = 0; i < wreck_trace_count; ++i) {
        SimCore s; const auto json = stand(i); assert(s.load_json(json));
        assert(s.at_wrecks() && s.wreck_in_view() == static_cast<int>(i) && !s.flash_at_wreck());
        // Half a look is kept, and the rest gives the same from the save.
        assert(s.advance_ticks(2000000)); const auto half = s.save_json(); twice(half);
        SimCore again; assert(again.load_json(half) && s.load_json(half));   // both from the save: what is left of a tick is not kept
        assert(s.advance_ticks(4000000)); for (int k = 0; k < 40; ++k) assert(again.advance_ticks(100000));
        assert(s.save_json() == again.save_json() && s.wrecks().seen(i));
        if (wreck_traces[i].record) {
            const int count = species_v1[static_cast<std::size_t>(wreck_traces[i].species)].count_base;
            flash(s, count + 1); assert(!s.wrecks().done(i) && s.wreck_lamp().wrong == 1);
            flash(s, count);
        }
        assert(s.wrecks().done(i) && s.wrecks().known() == static_cast<int>(i) + 1);
        last = s.save_json(); twice(last);
        o.wrecks = deserialize_save_game(last).probes[0].orbit->wrecks;
    }
    assert(o.wrecks.all());
    // Forged: known without having been there, answered where nobody asks, a trace nobody knows.
    for (int k = 0; k < 4; ++k) {
        auto f = deserialize_save_game(k == 0 ? there : last); auto& b = *f.probes[0].orbit;
        if (k == 0) b.wrecks.look_s[0] = 5.0;
        if (k == 1) b.wrecks.answered[0] = true;
        if (k == 2) b.wrecks.look_s[1] = 500.0;
        auto json = serialize_save_game(f);
        if (k == 3) {const auto at = json.find("\"ribs\""); assert(at != std::string::npos); json.replace(at, 6, "\"rubs\"");}
        SimCore bad; if (bad.load_json(json)) {std::fprintf(stderr, "OLD_WRECKS forged %d was accepted\n", k); std::abort();}
    }
    std::puts("OLD_WRECKS_NATIVE_PASS");
    // Floating Ring Mk I: asked for, paid, made, tried, kept.
    assert(last.find("\"ring\"") == std::string::npos);
    {SimCore s; assert(s.load_json(there) && !s.ask_ring());}
    SimCore s; assert(s.load_json(last));
    const double iron = s.iron_kg();
    assert(s.ask_ring() && !s.ask_ring()); twice(s.save_json());
    assert(s.advance_ticks(100000000));
    if (iron + 1e-9 < ring_iron_kg) {
        assert(!s.wrecks().ring.paid());
        auto f = deserialize_save_game(s.save_json()); auto& o2 = *f.probes[0].orbit;
        o2.wrecks.ring.dock_kg = ring_iron_kg; o2.wrecks.ring.made_s = ring_make_s;      // as if the dock had paid
        assert(s.load_json(serialize_save_game(f)));
    } else assert(std::abs(iron - ring_iron_kg - s.iron_kg()) < 1e-6);
    assert(s.wrecks().ring.made() && !s.ring_holds()); twice(s.save_json());
    const double way = s.way_exhaust_mps(), cross = s.crossing_exhaust_mps();
    FlightCommand ahead; ahead.push[0] = 1.0; s.set_flight_command(ahead); assert(s.advance_ticks(1000000) && s.ring_holds());
    assert(s.way_exhaust_mps() == way);                       // nobody counts on it before it has held
    assert(s.advance_ticks(3000000) && s.wrecks().ring.proven() && s.way_exhaust_mps() > 1.1 * way && std::abs(s.crossing_exhaust_mps() - ring_gain * cross) < 1e-6);
    const auto hot = s.save_json(); twice(hot);
    SimCore a, b; assert(a.load_json(hot) && b.load_json(hot));
    assert(a.advance_ticks(5000000)); for (int k = 0; k < 50; ++k) assert(b.advance_ticks(100000));
    assert(a.save_json() == b.save_json());
    auto f = deserialize_save_game(hot); f.probes[0].orbit->wrecks.answered[wreck_core] = false;
    SimCore bad; assert(!bad.load_json(serialize_save_game(f)));
    std::puts("FLOAT_RING_NATIVE_PASS");
}
