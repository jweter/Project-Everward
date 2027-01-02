// Seas Mk I (docs/SEAS_MK1.md): a dead sea comes to life in its order, a green shore keeps it fed,
// too much iron spoils it, the same start gives the same sea, and forged ones are refused.
#undef NDEBUG
#include "everward/simulation/new_worlds.hpp"
#include <cassert>
#include <cstdio>
using namespace everward::simulation;

int main() {
    const auto& p = new_place(4711, 1, 0); assert(sea_world(p, 0));
    assert(!sea_world(new_place(4711, 1, 1), 1));
    // At every shore of every world that could carry it, there is a sea to dive in and room for all of it.
    for (std::int64_t seed = 1; seed <= 12; ++seed) for (std::size_t w = 0; w < 3; ++w) if (new_world_facts(seed, w).kind == new_sleeper) for (std::size_t k = 0; k < new_site_count; ++k) {
        const auto& s = new_place(seed, w, k); if (!s.ground.sea) continue;
        const auto& q = sea_place(s, k); const auto d = sea_diver(s, k); int kelp = 0, reef = 0;
        for (std::size_t c = 0; c < static_cast<std::size_t>(grow_cells); ++c) { kelp += int(q.can[c] == 1 && q.deep[c] <= sea_kelp_m); reef += int(q.can[c] == 1 && q.deep[c] <= sea_reef_m); }
        assert(sea_world(s, k) && d.made && std::hypot(d.x, d.z) < 260.0 && kelp > 150 && reef > 100);
    }
    NewSea g; assert(sea_valid(p, 0, g));
    g.diver = sea_diver(p, 0); g.step = 100; assert(sea_valid(p, 0, g));
    // It swims, goes where it looks, and stops before the beach.
    // It swims where the eye looks, not where its nose points: to the left of it, and the nose stays as it was.
    { auto d = g.diver, e = d; e.yaw += 0.9; const double yaw = d.yaw; for (int i = 0; i < 40; ++i) { sea_dive_v1(p, d, 1.0, 0.0, 0.9, 0.0, 0.0, false, 0.05); sea_dive_v1(p, e, 1.0, 0.0, 0.0, 0.0, 0.0, false, 0.05); }
      assert(d.yaw == yaw && std::hypot(d.x - g.diver.x, d.z - g.diver.z) > 1.0 && std::hypot(d.x - e.x, d.z - e.z) < 1e-6); }
    { auto d = g.diver; const double y = d.y; for (int i = 0; i < 600; ++i) sea_dive_v1(p, d, 1.0, 0.0, 0.0, -0.5, 0.0, false, 0.05); assert(d.y < y - 3.0 && sea_can_be(p, d.x, d.z));
      const char* why = nullptr; d = g.diver; d.yaw = world_detail::pi / 2.0; for (int i = 0; i < 1200 && !why; ++i) why = sea_dive_v1(p, d, 1.0, 0.0, 0.0, 0.0, 0.0, false, 0.05); assert(why && sea_can_be(p, d.x, d.z)); }
    const double x0 = g.diver.x, z0 = g.diver.z; const auto& q = sea_place(p, 0);
    assert(sea_blocker(p, 0, g, 0, x0, z0, 0).find("lives") != std::string::npos);
    g.samples = {{x0, z0}, {x0 + 90.0, z0 + 40.0}, {x0 - 90.0, z0 + 40.0}}; g.packs = grow_packs_most; assert(sea_valid(p, 0, g));
    const auto why = [&](const NewSea& s, int seed, double x, double z) { return sea_blocker(p, 0, s, seed, x, z, s.step * grow_step_s); };
    assert(why(g, sea_iron, x0, z0 + 30).empty() && !why(g, sea_plankton, x0, z0 + 30).empty() && !why(g, sea_swimmers, x0, z0 + 30).empty() && !why(g, sea_iron, 0, 0).empty());
    // A keeper who puts every packet where it can go, and no iron where there is enough.
    const NewGrowth bare; const int ci = static_cast<int>(std::floor(x0 / 20.0 + 0.5)), cj = static_cast<int>(std::floor(z0 / 20.0 + 0.5)) + 2;
    const auto tend = [&](NewSea& s, const NewGrowth& land, int minutes) {
        for (int m = 0; m < minutes; ++m) {
            for (int k = sea_seeds - 1; k >= 0; --k) for (int r = 0; r <= 3; ++r) for (int j = -r; j <= r; ++j) for (int i = -r; i <= r; ++i) {
                const int a = grow_cell_of(grow_mid(ci + i), grow_mid(cj + j)); if (a < 0) continue;
                if (k == sea_iron && s.sown() && s.cells[static_cast<std::size_t>(a)].at(sea_iron) > 0.25) continue;
                sea_sow(p, 0, s, k, grow_mid(ci + i), grow_mid(cj + j), s.step * grow_step_s);
            }
            sea_minute_v1(p, 0, land, s);
        }
    };
    const auto say = [&](const char* what, const NewSea& s) { const auto n = sea_sum(s); std::printf("%s: %d fed, %d green, %d kelp, %d reef, %d swimmers, %d rotten, %d blooms\n", what, n.fed, n.green, n.kelp, n.reef, n.swimmers, n.rotten, s.blooms); return n; };
    auto same = g; tend(g, bare, 60); say("60 minutes", g); assert(sea_valid(p, 0, g));
    tend(g, bare, 120); say("180", g); tend(g, bare, 180); const auto a = say("360", g); tend(same, bare, 360);
    for (std::size_t c = 0; c < g.cells.size(); ++c) assert(g.cells[c].v == same.cells[c].v);
    assert(sea_valid(p, 0, g)); std::vector<GrowCell> back; assert(grow_from_text(grow_to_text(g.cells), back) && back.size() == g.cells.size());
    // With a green shore behind it, it goes on by itself. Without, it starves by and by.
    NewGrowth land; land.samples = {{0, 0}, {100, 0}, {0, -100}}; land.cells.assign(static_cast<std::size_t>(grow_cells), {});
    const auto& shore = grow_place(p, 0); for (std::size_t c = 0; c < land.cells.size(); ++c) if (shore.can[c] == 1) land.cells[c].v = {10000, 10000, 8000, 0, 0, 9000};
    auto fed = g, left = g;
    for (int m = 0; m < 3000; ++m) { sea_minute_v1(p, 0, land, fed); sea_minute_v1(p, 0, bare, left); }
    const auto b = say("3000 later, green shore", fed), c = say("3000 later, bare shore", left);
    // Iron and iron again into one square that is green already.
    auto much = same; int rotten = 0;
    for (int m = 0; m < 40; ++m) { much.packs = 12; sea_sow(p, 0, much, sea_iron, grow_mid(ci), grow_mid(cj), 0); sea_minute_v1(p, 0, bare, much); rotten = std::max(rotten, sea_sum(much).rotten); }
    say("too much", much);
    std::fflush(stdout);
    assert(a.green > 30 && a.kelp > 8 && a.reef > 2 && a.swimmers >= sea_alive);
    assert(b.swimmers > a.swimmers && b.green > a.green && c.green < b.green / 3 && rotten > 0 && much.blooms > 0 && g.blooms == 0);
    assert(sea_valid(p, 0, fed) && sea_valid(p, 0, left) && sea_valid(p, 0, much));
    std::vector<GrowTree> plants; for (int j = -grow_half; j <= grow_half; ++j) for (int i = -grow_half; i <= grow_half; ++i) sea_plants(p, g, i, j, plants);
    assert(plants.size() > 80); for (const auto& t : plants) assert(new_height(p.ground, t.x, t.z) <= -sea_shallow_m && t.size > 0.0 && t.size < 1.4);
    for (int k = 0; k < 8; ++k) {
        auto f = g;
        if (k == 0) f.samples.pop_back();
        if (k == 1) f.samples[1] = f.samples[0];
        if (k == 2) f.diver.made = false;
        if (k == 3) f.cells[static_cast<std::size_t>(grow_cells / 2)].v[0] = 100;      // on the land
        if (k == 4) f.packs = 99;
        if (k == 5) f.cells.pop_back();
        if (k == 6) f.diver.y = 3.0;
        if (k == 7) f.diver.z = 0.0;
        if (sea_valid(p, 0, f)) { std::fprintf(stderr, "forged sea %d was taken\n", k); return 1; }
    }
    (void)q; std::puts("NEW_SEA_PASS");
}
