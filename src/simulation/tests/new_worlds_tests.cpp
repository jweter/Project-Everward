// New Worlds Mk I (docs/NEW_WORLDS_MK1.md): the same seed gives the same worlds, every world makes
// sense, there is always a way to what can be found, and the search has one right answer.
#undef NDEBUG
#include "everward/simulation/new_worlds.hpp"
#include <cassert>
#include <cstdio>
#include <set>
using namespace everward::simulation;

int main() {
    // Pinned: a changed generator would move the ground under a saved rover.
    {
        const auto w = new_world_facts(4711, 1); const auto g = new_ground(w, 0);
        assert(w.address == "worlds:v1/seed:4711/home/world:1" && w.call == "Elvol" && w.kind == new_sleeper);
        assert(std::abs(w.air_bar - 1.390964) < 1e-5 && std::abs(w.mean_c - 18.670229) < 1e-5 && std::abs(new_height(g, 123.0, -45.0) - 5.098224) < 1e-5);
    }
    std::set<std::string> names; std::array<int, new_kind_count> kinds{};
    for (std::int64_t seed = 1; seed <= 400; ++seed) {
        bool mild = false;
        for (std::size_t i = new_world_count; i-- > 0;) {
            const auto w = new_world_facts(seed, i), again = new_world_facts(seed, i);
            assert(w.address == again.address && w.call == again.call && w.air_bar == again.air_bar && w.seed == again.seed && w.sites[2].seed == again.sites[2].seed);
            assert(world_name_ok(w.call)); names.insert(w.call); ++kinds[static_cast<std::size_t>(w.kind)];
            if (w.kind == new_sleeper) { assert(w.mean_c > 4.0 && w.mean_c < 24.0 && w.air_bar > 0.5 && w.air_bar < 9.0); mild = mild || i < 3; }
            if (w.kind == new_rust) assert(w.mean_c < -20.0 && w.air_bar < 0.2);
            if (w.kind == new_ice) assert(w.mean_c < -110.0 && !w.air() && w.parent > 0);
            if (w.kind == new_haze) assert(w.mean_c < -140.0 && w.parent > 0);
            if (w.kind == new_salt) assert(w.mean_c > 25.0 && w.mean_c < 140.0);
            if (w.kind == new_ember) assert(w.mean_c > 120.0);
            assert(w.gravity > 0.3 && w.gravity < 11.0);
            assert(new_burn_mps(w, false) <= 90.0 && new_way_s(w) <= 6000.0);
        }
        assert(mild);   // one that could be lived on is always among the first three
    }
    assert(names.size() > 1500); for (const int n : kinds) assert(n > 200);
    // The ground of a few of every kind.
    double worst = 0.0;
    for (std::int64_t seed = 1; seed <= 6; ++seed) for (std::size_t i = 0; i < new_world_count; ++i) for (std::size_t k = 0; k < new_site_count; ++k) {
        const auto& p = new_place(seed, i, k);
        assert(std::abs(new_height(p.ground, 3.0, 2.0) - p.ground.level) < 1.2);
        const auto stones = new_stones(p.ground, -40.0, -40.0, 40.0, 40.0), part = new_stones(p.ground, 0.0, 0.0, 40.0, 40.0);
        for (const auto& a : part) { bool same = false; for (const auto& b : stones) same = same || (a.x == b.x && a.z == b.z && a.size == b.size); assert(same); }
        for (std::size_t a = 0; a < new_sight_count; ++a) {
            const auto& s = p.sights[a];
            if (std::hypot(s.x, s.z) < 34.0 || !new_can_be(p.ground, s.x, s.z)) { std::fprintf(stderr, "sight %d of %s site %d at %.0f %.0f\n", int(a), p.facts.address.c_str(), int(k), s.x, s.z); std::abort(); }
            for (std::size_t b = 0; b < a; ++b) { assert(s.kind != p.sights[b].kind); assert(std::hypot(s.x - p.sights[b].x, s.z - p.sights[b].z) > 40.0); }
        }
        // The ground has no holes or walls out of nowhere near the lander.
        for (double x = -20.0; x < 20.0; x += 2.0) worst = std::max(worst, new_slope(p.ground, x, 0.0));
        for (double t = 0.0; t < 3.0 * p.facts.day_s; t += 97.0) { const auto s = new_sun(p.facts, k, t); assert(std::abs(s.east * s.east + s.up * s.up + s.north * s.north - 1.0) < 1e-9); const auto n = new_weather(p.facts, k, t); assert(std::isfinite(n.air_c) && n.cloud <= 1.0 && n.air_c > -273.0); }
        assert(new_light(p.facts, k, 500.0 + new_light_in_s(p.facts, k, 500.0) + world_fall_s));
    }
    std::printf("steepest beside a lander %.2f\n", worst); assert(worst < 1.2);
    // The search.
    for (std::int64_t seed = 1; seed < 60; ++seed) for (int n = 0; n < static_cast<int>(new_world_count); ++n) {
        const auto p = new_sky_plate(seed, n); int moved = 0;
        for (const auto& s : p.stars) { moved += int(s.what == 1); if (s.what != 1) assert(!new_sky_hit(p, s.x, s.y)); }
        assert(moved == 1 && new_sky_hit(p, p.to_x, p.to_y) && std::hypot(p.to_x - p.stars[0].x, p.to_y - p.stars[0].y) > 0.018);
    }
    // There, down, round and home.
    NewWorlds w; assert(new_worlds_valid(w) && !w.any()); NewNow n; WorldEye eye;
    w.seed = 77; w.found = 3; w.at = 1; w.stage = "out"; w.left_s = 30.0; w.aboard = 1; w.paid_own_kg = 180.0; assert(new_worlds_valid(w));
    double t = 1000.0; const auto run = [&](double s) { for (double q = 0.0; q < s; q += 1.0 / 30.0) { new_worlds_step_v1(w, n, eye, t, 1.0 / 30.0); t += 1.0 / 30.0; } };
    run(31.0); assert(w.there() && w.worlds[1].visits == 1 && new_worlds_valid(w));
    w.site = 0; w.aboard = 0; w.lander = "waiting"; assert(new_worlds_valid(w));
    while (w.lander == "waiting") run(5.0);
    run(world_fall_s + 1.0); assert(w.down() && new_worlds_valid(w));
    auto& s = w.worlds[1].sites[0]; eye.on_ground = eye.watching = true; run(12.0); assert(s.readings[0] == new_read_s && s.readings[1] == new_read_s && s.readings[2] == 0.0);
    // Driven straight at the nearest sight, turning aside where something stops it.
    const auto& p = new_place_of(w); const auto& goal = p.sights[0]; int turns = 0;
    for (int step = 0; step < 60000 && s.sights[0] < new_look_s; ++step) {
        const double want = std::atan2(-(goal.z - s.rover.z), goal.x - s.rover.x), off = std::remainder(want - s.rover.yaw, 6.283185307179586);
        eye.turn = std::clamp(2.0 * off, -1.0, 1.0); eye.forward = std::abs(off) < 0.5 && std::hypot(goal.x - s.rover.x, goal.z - s.rover.z) > 14.0 ? 1.0 : 0.0; eye.yaw = s.rover.yaw;
        if (!n.stopped.empty()) { eye.forward = -1.0; eye.turn = 1.0; for (int q = 0; q < 60; ++q) new_worlds_step_v1(w, n, eye, t, 1.0 / 30.0); eye.turn = 0.0; eye.forward = 1.0; for (int q = 0; q < 90; ++q) new_worlds_step_v1(w, n, eye, t, 1.0 / 30.0); ++turns; }
        new_worlds_step_v1(w, n, eye, t, 1.0 / 30.0); t += 1.0 / 30.0;
    }
    assert(s.sights[0] >= new_look_s && turns < 100); eye.forward = eye.turn = 0.0; run(8.0);
    assert(s.known() >= 3 && new_worlds_valid(w));
    // Forged.
    for (int k = 0; k < 9; ++k) {
        auto f = w;
        if (k == 0) f.paid_own_kg = 0.0;
        if (k == 1) f.seed = 0;
        if (k == 2) f.at = 5;
        if (k == 3) f.worlds[1].visits = 0;
        if (k == 4) f.worlds[2].sites[0].sights[1] = 3.0;
        if (k == 5) f.worlds[1].sites[0].rover.x = 900.0;
        if (k == 6) f.worlds[2].name = "Early";
        if (k == 7) f.aboard = 2;
        if (k == 8) f.left_s = 10.0;
        if (new_worlds_valid(f)) { std::fprintf(stderr, "forged %d was taken\n", k); std::abort(); }
    }
    std::puts("NEW_WORLDS_PASS");
}
