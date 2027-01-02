// Lakes Mk I (docs/LAKES_MK1.md): meltwater gathers in the low ground of a warmed world. Nothing that
// was there is drowned or cut off, older saves of warmed worlds go on, and then a sea can live in it.
#undef NDEBUG
#include "everward/simulation/new_worlds.hpp"
#include "everward/simulation/save_data.hpp"
#include <cassert>
#include <cstdio>
using namespace everward::simulation;

int main() {
    int places = 0, lakes = 0, houses = 0;
    for (std::int64_t seed = 1; seed <= 40; ++seed) for (std::size_t i = 0; i < 3; ++i) for (std::size_t k = 0; k < new_site_count; ++k) {
        const auto& p = new_place(seed, i, k); const auto plain = new_ground(p.facts, k);
        if (p.facts.kind != new_rust) { assert(p.ground.drop == 0.0); continue; }
        ++places;
        for (const auto& [x, z] : {std::pair{0.0, 0.0}, std::pair{210.0, -130.0}, std::pair{-2400.0, 900.0}}) assert(std::abs(new_height(p.ground, x, z) - new_height(plain, x, z) - p.ground.drop) < 1e-9);
        for (const auto& t : p.sights) assert(std::abs(t.y - new_height(p.ground, t.x, t.z)) < 1e-9);
        if (p.ground.drop == 0.0) continue;
        ++lakes; houses += int(new_house(seed, static_cast<int>(i), static_cast<int>(k)) != nullptr);
        const auto& wet = new_place_wet(seed, i, k); const auto reach = new_reach(wet.ground); const auto& sea = sea_place(wet, k);
        assert(new_height(wet.ground, 0, 0) >= 2.4 && sea.lake && sea.squares >= new_lake_least && sea.squares <= new_lake_most && sea_world(wet, k));
        for (const auto& t : wet.sights) assert(reach.can[NewReach::at(static_cast<int>(std::lround(t.x / new_reach_cell_m)), static_cast<int>(std::lround(t.z / new_reach_cell_m)))]);
        assert(sea_diver(wet, k).made);
        // A rover at the bottom comes up to where it can still reach all the rest; one on good ground stays.
        for (const auto& c : {std::pair{0, 6}, std::pair{-20, 4}, std::pair{11, -19}}) {
            WorldRover r; r.x = grow_mid(c.first); r.z = grow_mid(c.second);
            const auto was = r; const bool moved = new_rover_ashore(wet, r);
            assert(moved || (r.x == was.x && r.z == was.z)); assert(new_can_be(wet.ground, r.x, r.z) && !new_rover_ashore(wet, r));
        }
    }
    printf("  a lake fits at %d of %d places, %d of them with a house, which stay dry\n", lakes, places, houses); assert(lakes * 5 > places * 2);

    // One whole world.
    NewWorlds n; std::size_t i = 0, k = 0;
    for (n.seed = 4711;; ++n.seed) {
        bool found = false;
        for (i = 0; i < 3 && !found; ++i) for (k = 0; k < new_site_count && !found; ++k) found = new_place(n.seed, i, k).ground.drop != 0.0 && !new_house(n.seed, static_cast<int>(i), static_cast<int>(k));
        if (found) { --i; --k; break; }
    }
    n.found = 3; n.stage = "there"; n.at = static_cast<int>(i); n.site = static_cast<int>(k); n.paid_own_kg = new_lander_iron_kg;
    auto& w = n.worlds[i]; w.visits = 1; auto& s = w.sites[k]; s.down = true;
    for (auto& r : s.readings) r = new_read_s;
    const auto& p = new_place(n.seed, i, k);
    for (double r = 30.0; r < 440.0; r += 15.0) for (double a = 0.0; a < 6.28; a += 0.3) if (s.mills.at.size() < 6 && warm_ground_blocker(p, s.mills, w.mills(), r * std::cos(a), r * std::sin(a)).empty()) s.mills.at.push_back({r * std::cos(a), r * std::sin(a)});
    assert(w.mills() == 6); for (const auto& m : s.mills.at) assert(new_height(p.ground, m.x, m.z) >= 0.6);
    s.mills.from = 100; w.warm.step = 100;
    // The rover waits at the deepest place there is.
    double low = 0.0; const auto& bed = sea_place(new_place_wet(n.seed, i, k), k);
    for (int b = -grow_half; b <= grow_half; ++b) for (int a = -grow_half; a <= grow_half; ++a) if (bed.can[grow_index(a, b)] == 1 && bed.deep[grow_index(a, b)] > low) { low = bed.deep[grow_index(a, b)]; s.rover.x = grow_mid(a); s.rover.z = grow_mid(b); }
    assert(new_worlds_valid(n));
    int minute = 100; bool moved = false;
    while (!w.warm.open) { assert(!new_lake_here(n, i, k) && !moved); moved = new_worlds_grow_v1(n, ++minute * grow_step_s); }
    assert(moved && w.warm.risen == 1 && new_lake_here(n, i, k) && !new_lake_full(n, i) && new_worlds_valid(n) && new_height(new_place_of(n).ground, s.rover.x, s.rover.z) >= 0.5);
    { auto bad = n; bad.worlds[i].sites[k].sea.diver = sea_diver(new_place_of(n), k); assert(!new_worlds_valid(bad)); }   // nobody dives in a puddle
    auto early = n;
    assert(!new_worlds_grow_v1(n, (minute + 400) * grow_step_s)); minute += 400;
    assert(new_lake_full(n, i) && new_worlds_valid(n) && new_place_now(n).facts.sea_share > 0.05);
    { auto bad = n; bad.worlds[i].warm.risen = warm_rise_min + 1; assert(!new_worlds_valid(bad)); bad = n; bad.worlds[i].warm.open = false; bad.worlds[i].warm.thaw = 0.1; assert(!new_worlds_valid(bad)); }

    // The sea lives there by the same rules as any other.
    s.sea.diver = sea_diver(new_place_of(n), k); s.sea.step = minute;
    for (int b = -grow_half; b <= grow_half && !s.sea.lifeless(); ++b) for (int a = -grow_half; a <= grow_half && !s.sea.lifeless(); ++a) {
        NewSea at = s.sea; at.diver.x = grow_mid(a); at.diver.z = grow_mid(b);
        if (sea_place(new_place_of(n), k).can[grow_index(a, b)] == 1 && sea_sample_due(new_place_of(n), k, at)) s.sea.samples.push_back({at.diver.x, at.diver.z});
    }
    printf("  %d samples of the water, %d squares of it\n", static_cast<int>(s.sea.samples.size()), sea_place(new_place_of(n), k).squares);
    assert(s.sea.lifeless()); s.sea.packs = grow_packs_most;
    const auto now = new_place_now(n); const double t = minute * grow_step_s, x = s.sea.diver.x, z = s.sea.diver.z;
    assert(sea_sow(now, k, s.sea, sea_iron, x, z, t) && sea_sow(now, k, s.sea, sea_plankton, x, z, t));
    for (int b = -2; b <= 2; ++b) for (int a = -2; a <= 2; ++a) sea_sow(now, k, s.sea, sea_iron, x + a * grow_cell_m, z + b * grow_cell_m, t);
    assert(new_worlds_valid(n));
    new_worlds_grow_v1(n, (minute + 200) * grow_step_s); assert(new_worlds_valid(n));
    printf("  %d squares green after 200 minutes at %.1f C\n", sea_sum(s.sea).green, new_site_mean_c(now.facts, k, t)); fflush(stdout); assert(sea_sum(s.sea).green > 3);

    const auto back = detail::new_worlds_from_json(detail::new_worlds_to_json(n));
    assert(new_worlds_valid(back) && back.worlds[i].warm.risen == warm_rise_min && back.worlds[i].sites[k].sea.cells.size() == s.sea.cells.size());

    // A save from before there were lakes, with something growing in the low ground: that place stays dry.
    auto& old = early.worlds[i]; old.warm.risen = 0; auto& g = old.sites[k].grow; old.sites[k].rover = {};
    g.step = minute; g.packs = 3; g.samples = {{0, 30}, {0, -60}, {90, -30}}; g.cells.assign(static_cast<std::size_t>(grow_cells), {}); g.began = minute - 300;
    const auto& wet = grow_place(new_place_wet(n.seed, i, k), k); const auto& dry = grow_place(p, k); int planted = -1;
    for (int c = 0; c < grow_cells && planted < 0; ++c) if (wet.can[static_cast<std::size_t>(c)] == 3 && dry.can[static_cast<std::size_t>(c)] == 1) planted = c;
    assert(planted >= 0); g.cells[static_cast<std::size_t>(planted)].v[seed_crust] = 3000;
    early.worlds[i].warm.step = minute;
    assert(new_worlds_valid(early)); new_worlds_grow_v1(early, (minute + 300) * grow_step_s);
    assert(new_worlds_valid(early) && !new_lake_here(early, i, k) && early.worlds[i].sites[k].grow.cells[static_cast<std::size_t>(planted)].any());
    printf("lakes: all good\n");
}
