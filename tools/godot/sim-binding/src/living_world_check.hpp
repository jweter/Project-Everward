#pragma once
// Living World Mk I on a game whose main engine is mended (docs/LIVING_WORLD_MK1.md).
#include "voyage_check.hpp"

// gone: a game whose first child has just left. Gives it back once somebody has written about the blue light.
inline std::string told_of_light(const std::string& gone) {
    using namespace everward::binding;
    SimCore s; assert(s.load_json(gone)); s.keep_station(true);
    bool ear = false, asked = false, away = false;
    for (int n = 0; n < 12000 && !s.works().family.light_told(); ++n) {
        // The first cannot get there: a stronger one goes after it.
        if (!ear) ear = s.make_at_dock("ear");
        else if (!asked) asked = s.design_successor("engine", "look", "Eve", "Far Horizon");
        else if (!away) away = s.wake_successor() && s.release_successor();
        assert(s.advance_ticks(20000000));
    }
    assert(s.works().family.light_told());
    for (int i = 0; i < static_cast<int>(s.works().family.letters.size()); ++i) s.read_letter(i);
    s.keep_station(false);
    return s.save_json();
}

inline void check_living_world(const std::string& gone) {
    using namespace everward::binding; using namespace everward::simulation;
    const auto twice = [](const std::string& json) {SimCore again; assert(again.load_json(json)); assert(again.save_json() == json);};
    const auto run = [](SimCore& s, auto done, int most) {int n = 0; while (!done() && n < most) {assert(s.advance_ticks(20000000)); ++n;} assert(done());};
    // Nobody knows of it before one of the family has written.
    {
        SimCore before; assert(before.load_json(gone) && gone.find("\"world\"") == std::string::npos);
        assert(!before.world_in_sight() && !before.read_world_light(true) && !before.cross_to_world());
    }
    const std::string told = told_of_light(gone); twice(told);
    SimCore s; assert(s.load_json(told));
    assert(s.world_in_sight() && !s.living_world().any() && !s.cross_to_world());
    s.keep_station(true);
    assert(s.read_world_light(true)); assert(s.advance_ticks(30000000)); twice(s.save_json());
    run(s, [&] {return s.living_world().read();}, 20);
    assert(!s.reading_world_light() && !s.read_world_light(true));
    run(s, [&] {return s.world_blocker().empty();}, 6000);
    s.keep_station(false);
    const double tank = s.inventory_kg("propellant:gas"), iron = s.world_iron_kg(), need = s.world_gas_kg();
    const auto lay = s.ship()->position_m;
    assert(need < successor_gas_kg && s.cross_to_world() && !s.cross_to_world());
    assert(s.ship_held() && !s.beside_rock() && !s.hauler_blocker("rock").empty() && !s.hauler_blocker("plates").empty() && !s.voyage_blocker(0).empty() && !s.plot_voyage(0, {0.0, 0.0, 1.0}));
    assert(std::abs(s.world_iron_kg() - (iron - world_lander_iron_kg)) < 1e-6 && s.inventory_kg("propellant:gas") < tank - 40.0);
    const std::string on_way = s.save_json(); twice(on_way);
    SimCore a, b; assert(a.load_json(on_way) && b.load_json(on_way));
    assert(a.advance_ticks(300000000)); for (int i = 0; i < 300; ++i) assert(b.advance_ticks(1000000));
    assert(a.save_json() == b.save_json());
    run(s, [&] {return s.living_world().there();}, 400);
    assert(!s.name_world("a<b") && s.name_world("Blue One"));
    assert(s.drop_world_lander(true) && !s.drop_world_lander(true)); twice(s.save_json());
    run(s, [&] {return s.living_world().lander == "falling";}, 200); twice(s.save_json());
    run(s, [&] {return s.living_world().landed();}, 200);
    WorldEye eye; eye.on_ground = eye.watching = true; eye.forward = 1.0;
    s.set_world_eye(eye); for (int i = 0; i < 600; ++i) assert(s.advance_ticks(16667));
    assert(s.living_world().rover.z > 20.0 && s.living_world().known() >= 1 && s.light_world_lamp(true));
    twice(s.save_json());   // in the middle of a drive
    eye.forward = 0.0; s.set_world_eye(eye); assert(s.advance_ticks(8000000)); assert(s.living_world().known() >= 2);
    const std::string there = s.save_json(); twice(there);
    // Home again, with what it learned, to where it lay.
    assert(s.world_blocker().empty() && s.cross_to_world());
    run(s, [&] {return s.living_world().home();}, 400);
    assert(s.beside_rock() && s.living_world().known() >= 2 && s.living_world().landed() && s.inventory_kg("propellant:gas") >= world_spare_kg - 1.0);
    for (std::size_t k = 0; k < 3; ++k) assert(std::abs(s.ship()->position_m[k] - lay[k]) < 5.0);
    assert(s.advance_ticks(1000000)); twice(s.save_json());
    // What is learned there is built: by the lander for the rover, by the ship for itself; and a body, saved while the player is in it.
    {
        auto f = deserialize_save_game(there); auto& w = f.probes[0].orbit->world;
        for (auto& note : w.notes) note = {world_look_s, world_habit_s, world_cold_s, world_answer_s};
        w.rover = {0.0, 5.5, -1.57, 0.0, false};
        SimCore m; assert(m.load_json(serialize_save_game(f)));
        const double gas = m.world_gas_kg(), had = m.world_iron_kg();
        assert(m.build_world_idea("legs") && m.build_world_idea("sail") && m.build_world_idea("mirror_skin") && !m.build_world_idea("wings") && m.build_world_body(4) && !m.be_world_body(4));
        WorldEye still; still.on_ground = still.watching = true; m.set_world_eye(still);
        for (int i = 0; i < 2400; ++i) assert(m.advance_ticks(16667));
        twice(m.save_json());
        assert(m.living_world().made(1) && m.be_world_body(4) && m.living_world().in_body());
        still.forward = 1.0; still.turn = 0.3; m.set_world_eye(still); for (int i = 0; i < 200; ++i) assert(m.advance_ticks(16667));
        assert(m.living_world().body.mps > 1.0); twice(m.save_json());
        assert(m.world_blocker().empty() && m.cross_to_world() && !m.living_world().in_body());
        m.keep_station(true); run(m, [&] {return m.living_world().made(5) && m.living_world().made(4) && m.living_world().home();}, 6000);
        assert(m.world_gas_kg() < 0.85 * gas && m.living_world().idea_kg() == 2.0 * world_idea_iron_kg && had > 0.0);
        twice(m.save_json());
        auto g = deserialize_save_game(m.save_json()); g.probes[0].orbit->world.idea_own_kg = g.probes[0].orbit->world.idea_dock_kg = 0.0;
        SimCore bad; assert(!bad.load_json(serialize_save_game(g)));
    }
    // Forged: iron from nowhere, a rover in the sea, away with a road plotted, known without having been.
    for (int k = 0; k < 5; ++k) {
        auto f = deserialize_save_game(there); auto& o = *f.probes[0].orbit;
        if (k == 0) o.world.paid_own_kg = o.world.paid_dock_kg = 0.0;
        if (k == 1) o.world.rover.z = 300.0;
        if (k == 2) o.hauler.ordered = true;
        if (k == 3) o.world.lander = "aboard";
        if (k == 4) o.world.crossings = 0;
        SimCore bad; if (bad.load_json(serialize_save_game(f))) {std::fprintf(stderr, "LIVING WORLD forged %d was accepted\n", k); std::abort();}
    }
    std::printf("LIVING_WORLD_NATIVE_PASS there and back takes %.0f kg of gas\n", need);
}
