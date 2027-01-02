#pragma once
// New Worlds Mk I on a game whose main engine is mended (docs/NEW_WORLDS_MK1.md).
#include "voyage_check.hpp"

inline void check_new_worlds(const std::string& mended) {
    using namespace everward::binding; using namespace everward::simulation;
    const auto twice = [](const std::string& json) {SimCore again; assert(again.load_json(json)); assert(again.save_json() == json);};
    const auto run = [](SimCore& s, auto done, int most) {int n = 0; while (!done() && n < most) {assert(s.advance_ticks(20000000)); ++n;} assert(done());};
    assert(mended.find("new_worlds") == std::string::npos);
    SimCore s; assert(s.load_json(mended));
    assert(!s.mark_sky(0.5, 0.5) && !s.cross_to_new(0) && s.open_sky() && s.new_worlds().seed > 0);
    const auto seed = s.new_worlds().seed; assert(s.open_sky() && s.new_worlds().seed == seed); twice(s.save_json());
    for (int n = 0; n < 3; ++n) {
        const auto plate = new_sky_plate(seed, n);
        for (std::size_t k = 1; k < plate.stars.size(); ++k) assert(!s.mark_sky(plate.stars[k].x, plate.stars[k].y));
        assert(s.mark_sky(n % 2 ? plate.to_x : plate.stars[0].x, n % 2 ? plate.to_y : plate.stars[0].y) && s.new_worlds().found == n + 1);
    }
    s.keep_station(true); run(s, [&] {return s.new_blocker(1).empty();}, 9000); s.keep_station(false);
    const double tank = s.inventory_kg("propellant:gas"), iron = s.world_iron_kg();
    assert(s.cross_to_new(1) && !s.cross_to_new(1) && !s.cross_to_world() && s.ship_held() && !s.beside_rock() && !s.voyage_blocker(0).empty() && !s.hauler_blocker("rock").empty());
    assert(std::abs(s.world_iron_kg() - (iron - new_lander_iron_kg)) < 1e-6 && s.inventory_kg("propellant:gas") < tank - 20.0); twice(s.save_json());
    run(s, [&] {return s.new_worlds().there();}, 400);
    assert(s.name_new_world(1, "Second One") && !s.name_new_world(0, "Early") && !s.name_new_world(1, "a<b"));
    assert(s.go_to_new_site(0) && !s.go_to_new_site(1)); twice(s.save_json());
    assert(s.hold_new_lander() && s.new_worlds().aboard == 1 && s.go_to_new_site(0));
    run(s, [&] {return s.new_worlds().lander == "falling";}, 200); twice(s.save_json());
    run(s, [&] {return s.new_worlds().down();}, 20); twice(s.save_json());
    WorldEye eye; eye.on_ground = eye.watching = true; s.set_new_eye(eye); assert(s.advance_ticks(12000000));
    assert(s.new_worlds().known() == 2 && s.light_new_lamp(true));
    eye.forward = 1.0; s.set_new_eye(eye); assert(s.advance_ticks(3000000)); const std::string there = s.save_json(); twice(there);
    assert(s.cross_to_new(1)); run(s, [&] {return s.new_worlds().home();}, 400);
    assert(s.beside_rock() && s.new_worlds().landed() == 1 && s.new_worlds().aboard == 0 && s.new_worlds().known() == 2); twice(s.save_json());
    for (int k = 0; k < 5; ++k) {
        auto f = deserialize_save_game(there); auto& o = *f.probes[0].orbit;
        if (k == 0) o.worlds.paid_own_kg = o.worlds.paid_dock_kg = 0.0;
        if (k == 1) o.worlds.worlds[1].sites[0].rover.x = 5000.0;
        if (k == 2) o.hauler.ordered = true;
        if (k == 3) o.worlds.found = 0;
        if (k == 4) {o.worlds.worlds[1].sites[1].down = true; o.worlds.paid_dock_kg += new_lander_iron_kg * 400.0;}
        SimCore bad; if (bad.load_json(serialize_save_game(f))) {std::fprintf(stderr, "NEW WORLDS forged %d was accepted\n", k); std::abort();}
    }
    // Lost Colonies Mk I (docs/LOST_COLONIES_MK1.md): what was learned at a house is kept, and nothing nobody could have heard.
    for (std::size_t p = 0; p < colony_count; ++p) for (int k = 0; k < 5; ++k) {
        auto f = deserialize_save_game(there); auto& o = *f.probes[0].orbit;
        const auto& c = colony_place(seed, p); auto& w = o.worlds.worlds[static_cast<std::size_t>(c.world)]; auto& site = w.sites[static_cast<std::size_t>(c.site)]; auto& q = o.worlds.colonies[p];
        w.visits = std::max(w.visits, 1);
        if (k != 1 && !site.down) {site.down = true; o.worlds.paid_dock_kg += new_lander_iron_kg;}
        q.look_s[0] = 2.5; q.hear_s[static_cast<std::size_t>(c.alive)] = colony_hear_s; q.answered = true;
        if (k == 1 && site.down) continue;                                  // somebody was there after all
        if (k == 2) q.hear_s[static_cast<std::size_t>(c.alive)] = 1.0;       // answered what was never heard
        if (k == 3) q.look_s[1] = 99.0;
        auto json = serialize_save_game(f);
        if (k == 4) json.replace(json.find(species_v1[p].id, json.find("\"colonies\"")), species_v1[p].id.size(), "nobody");
        SimCore t; const bool in = t.load_json(json);
        if (in != (k == 0)) {std::fprintf(stderr, "LOST COLONIES people %d case %d: %s\n", static_cast<int>(p), k, in ? "accepted" : "refused"); std::abort();}
        if (k == 0) {twice(t.save_json()); assert(t.save_json().find("\"colonies\"") != std::string::npos && t.new_worlds().colonies[p].answered && !t.tap_at_colony());}
    }
    assert(there.find("\"colonies\"") == std::string::npos);
    // Other Peoples Mk I (docs/OTHER_PEOPLES_MK1.md): round our own sun there was no third people to greet.
    {auto f = deserialize_save_game(there); f.probes[0].orbit->worlds.kin.look_s[0] = 2.5; SimCore t; assert(!t.load_json(serialize_save_game(f)) && there.find("\"kin\": {") == std::string::npos);}
    std::puts("NEW_WORLDS_NATIVE_PASS");
}
