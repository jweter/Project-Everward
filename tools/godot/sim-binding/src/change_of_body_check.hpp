#pragma once
// Change of Body Mk I on a game whose main engine is mended (docs/CHANGE_OF_BODY_MK1.md).
#include "voyage_check.hpp"

inline std::string check_change_of_body(const std::string& mended, const char* better) {
    using namespace everward::binding; using namespace everward::simulation;
    const auto twice = [](const std::string& json) {SimCore again; assert(again.load_json(json)); assert(again.save_json() == json);};
    const auto run = [](SimCore& s, auto done, int most) {int n = 0; while (!done() && n < most) {assert(s.advance_ticks(20000000)); ++n;} assert(done());};
    SimCore s; assert(s.load_json(mended));
    s.keep_station(true);
    assert(!s.move_in() && !s.switch_body() && !s.order_legacy(true) && !s.legacy() && mended.find("\"legacy\"") == std::string::npos);
    assert(s.design_successor(better, "look", "Ada") && s.order_freight(0, 3));
    run(s, [&] {return s.works().child.whole();}, 12000);
    run(s, [&] {return s.body_blocker().empty();}, 4000);
    // Beside it, still, and with nothing under way.
    {SimCore far; assert(far.load_json(s.save_json())); far.keep_station(false); assert(far.send_hauler("rock", false)); assert(!far.body_blocker().empty() && !far.move_in());}
    const auto was = *s.ship(); const double dry = s.whole_dry_kg(), iron = s.iron_kg(), heavy = s.works().heavy_kg();
    const double all = s.ship()->gas_kg + s.dock().gas_kg;
    assert(s.move_in() && !s.move_in());
    assert(s.legacy() && s.legacy()->at.position_m == was.position_m && s.works().body.name == "Ada" && !s.works().child.begun());
    // Every kilogram is somewhere: 200 in the new tank, the rest in the old one and the dock.
    assert(std::abs(s.ship()->gas_kg + s.legacy()->gas_kg + s.dock().gas_kg - all) < 1e-6 && std::abs(s.ship()->gas_kg - successor_gas_kg) < 1e-9);
    assert(std::abs(s.iron_kg() - iron) < 1e-6 && std::abs(s.works().heavy_kg() - heavy) < 1e-6 && s.whole_dry_kg() < 0.5 * dry && s.beside_rock());
    const std::string moved = s.save_json(); twice(moved);
    // The old one does as it is told, and the dock feels it.
    assert(s.legacy()->digs);
    const auto dug = [&](bool digs) {
        SimCore c; assert(c.load_json(moved)); assert(c.order_legacy(digs));
        c.order_digging("iron"); assert(c.advance_ticks(600000000));
        return c.dock().iron_kg + c.dock().given_iron_kg;
    };
    assert(dug(true) > dug(false) + 0.1 * legacy_dig_kgps * 600.0);
    // The same way on in one step and in many.
    SimCore a, b; assert(a.load_json(moved) && b.load_json(moved));
    assert(a.advance_ticks(600000000)); for (int i = 0; i < 600; ++i) assert(b.advance_ticks(1000000));
    assert(a.save_json() == b.save_json());
    // Not out of the ring: the next one is to hang there.
    assert(!s.switch_blocker().empty() && !s.switch_body());
    // Out of the ring under its own power, and never through the old one.
    s.keep_station(false);
    const auto out = dock_frame().out;
    for (int i = 0; i < 60 * 30; ++i) {
        s.set_flight_command({{i < 90 ? 1.0 : 0.0, 0.0, 0.0}, {}, false}); assert(s.advance_ticks(16667));
        assert(legacy_touch(*s.ship(), s.legacy()->at).gap_m > -1e-3 && dock_touch(*s.ship(), dock_pieces + 1).gap_m > -1e-3);
    }
    double way = 0.0; for (std::size_t k = 0; k < 3; ++k) way += (s.ship()->position_m[k] - body_in_ring(0.0).position_m[k]) * out[k];
    assert(way > 12.0);
    twice(s.save_json());
    // Back into the old one, and into the new one again, as often as the player likes.
    s.set_flight_command({{}, {}, true}); s.keep_station(true); assert(s.advance_ticks(20000000));
    {
        SimCore c; assert(c.load_json(s.save_json()));
        const auto here = *c.ship(), there = c.legacy()->at; const double left = c.legacy()->gas_kg;
        assert(c.in_new_body() && c.switch_body() && !c.in_new_body());
        assert(c.ship()->position_m == there.position_m && c.legacy()->at.position_m == here.position_m);
        assert(std::abs(c.ship()->gas_kg - left) < 1e-9 && std::abs(c.legacy()->gas_kg - here.gas_kg) < 1e-9);
        assert(std::abs(c.whole_dry_kg() - dry) < 1e-6 && c.ship_tank_kg() == launch_tank_kg && c.rock_hold_kg() == hauler_hold_kg);
        const std::string back = c.save_json(); twice(back);
        {
            SimCore a, b; assert(a.load_json(back) && b.load_json(back));
            assert(a.advance_ticks(600000000)); for (int i = 0; i < 600; ++i) assert(b.advance_ticks(1000000));
            assert(a.save_json() == b.save_json());
        }
        // It flies as it always did, and the empty one keeps still and in the way.
        c.set_flight_command({{1.0, 0.0, 0.0}, {}, false}); assert(c.advance_ticks(1000000) && !flight_still(*c.ship()) && !c.switch_body());
        assert(c.legacy()->at.position_m == here.position_m);
        c.set_flight_command({{}, {}, true}); assert(c.advance_ticks(20000000));
        const double all_now = c.ship()->gas_kg + c.legacy()->gas_kg;
        assert(c.switch_body() && c.in_new_body() && std::abs(c.ship()->gas_kg + c.legacy()->gas_kg - all_now) < 1e-9);
        assert(c.ship()->position_m == here.position_m && c.whole_dry_kg() < 0.5 * dry); twice(c.save_json());
        // Not with the hauler away, and not on the road.
        assert(c.switch_body() && c.send_hauler("rock", false) && !c.switch_body());
        // Forged: more gas in the small tank than fits.
        auto f = deserialize_save_game(back); f.probes[0].orbit->legacy->gas_kg = successor_gas_kg + 5.0;
        SimCore bad; assert(!bad.load_json(serialize_save_game(f)));
    }
    // Its lander works the rock, a full hold at a time.
    s.set_flight_command({{}, {}, true}); s.keep_station(true); assert(s.advance_ticks(20000000));
    if (s.beside_ground()) {
        const double had = s.hauler().rock_kg; assert(s.send_hauler("rock", false));
        run(s, [&] {return !s.hauler().ordered && s.hauler().hold_kg <= 0.0;}, 2000);
        assert(std::abs(s.hauler().rock_kg - had - body_rock_hold_kg(better)) < 1e-6);
        twice(s.save_json());
    }
    // The tank is the new body's, and a second one can be built, for somebody else.
    run(s, [&] {return s.works().heavy_kg() >= 0.0;}, 1); assert(s.ship()->gas_kg <= successor_gas_kg + 1e-6);
    assert(s.design_successor("eye", "look", "Eve"));
    twice(s.save_json());
    // Forged.
    for (int k = 0; k < 7; ++k) {
        auto f = deserialize_save_game(moved); auto& o = *f.probes[0].orbit;
        if (k == 0) o.legacy.reset();
        if (k == 1) o.works.body = {};
        if (k == 2) o.legacy->gas_kg = 500.0;
        if (k == 3) o.legacy->gas_kg = 0.0, f.probes[0].probe.material_inventory_kg[std::string(propellant_lot)] = 390.0;
        if (k == 4) o.legacy->at = *o.ship;
        if (k == 5) o.legacy->at.position_m = rock_centre_m;
        if (k == 6) o.works.body.better = "wings";
        SimCore bad; if (bad.load_json(serialize_save_game(f))) {std::fprintf(stderr, "BODY forged %d was accepted\n", k); std::abort();}
    }
    std::printf("CHANGE_OF_BODY_NATIVE_PASS %s\n", better);
    return moved;
}
