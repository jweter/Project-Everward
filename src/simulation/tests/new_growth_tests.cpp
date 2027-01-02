// Growing Mk I (docs/GROWING_MK1.md): nothing grows without what it needs, all of it becomes a forest
// in its order, the same start gives the same field, and a wood of one kind falls sick.
#undef NDEBUG
#include "everward/simulation/new_worlds.hpp"
#include <cassert>
#include <cstdio>
using namespace everward::simulation;

int main() {
    const auto& p = new_place(4711, 1, 0); assert(grow_world(p.facts));
    // There is enough ground for it at every place of every world that could carry it.
    for (std::int64_t seed = 1; seed <= 12; ++seed) for (std::size_t w = 0; w < 3; ++w) if (new_world_facts(seed, w).kind == new_sleeper) for (std::size_t k = 0; k < new_site_count; ++k) {
        const auto& q = grow_place(new_place(seed, w, k), k); int near = 0, trees = 0;
        for (int j = -7; j <= 7; ++j) for (int i = -7; i <= 7; ++i) near += int(q.can[grow_index(i, j)] == 1 && q.wet[grow_index(i, j)] >= grow_needs[seed_moss].wet);
        for (int c = 0; c < grow_cells; ++c) trees += int(q.can[static_cast<std::size_t>(c)] == 1 && q.wet[static_cast<std::size_t>(c)] >= grow_needs[seed_bladder].wet);
        assert(near > 80 && trees > 150);
    }
    NewGrowth g; const auto at = [&](double x, double z) { return grow_cell_of(x, z); };
    assert(at(0, 0) == grow_cells / 2 && at(9.9, 0) == at(0, 0) && at(10.1, 0) == at(0, 0) + 1 && at(0, 2000) == -1);
    const auto why = [&](int seed, double x, double z) { return grow_blocker(p, 0, g, seed, x, z, g.step * grow_step_s); };
    assert(why(0, 20, 0).find("lives here") != std::string::npos && !grow_sow(p, 0, g, 0, 20, 0, 0.0));
    g.samples = {{0.0, 0.0}, {100.0, 0.0}, {0.0, -100.0}}; g.packs = grow_packs_most; g.step = 100;
    assert(growth_valid(p, 0, g) && why(0, 20, 0).empty() && !why(1, 20, 0).empty() && !why(2, 20, 0).empty() && !why(3, 20, 0).empty());
    assert(why(0, 0, 400).find("water") != std::string::npos);
    for (int i = -1; i <= 1; ++i) for (int j = -1; j <= 1; ++j) assert(grow_sow(p, 0, g, 0, grow_mid(i), grow_mid(j), 6000.0));
    assert(g.packs == 3 && !grow_sow(p, 0, g, 0, 0, 0, 6000.0) && growth_valid(p, 0, g));
    // A gardener who puts every pack where it can go. one: only ever one kind of tree.
    const auto tend = [&](NewGrowth& f, int minutes, bool one) {
        for (int m = 0; m < minutes; ++m) {
            for (int s = grow_seeds - 1; s >= 0; --s) for (int r = 0; r <= 4; ++r) for (int j = -r; j <= r; ++j) for (int i = -r; i <= r; ++i) if (s < seed_parasol || (one ? s == seed_parasol : (i + j + 64) % 2 == s - seed_parasol)) grow_sow(p, 0, f, s, grow_mid(i), grow_mid(j), f.step * grow_step_s);
            grow_minute_v1(p, 0, f);
        }
    };
    tend(g, 60, false); { const auto s = grow_sum(g); assert(s.green > 20 && s.wood == 0 && growth_valid(p, 0, g)); }
    std::vector<GrowCell> back; assert(grow_from_text(grow_to_text(g.cells), back) && back.size() == g.cells.size());
    for (std::size_t c = 0; c < back.size(); ++c) assert(back[c].v == g.cells[c].v);
    for (const char* bad : {"", "5;", "2210;", "0;", "1,2;", "1,2,3,4,5,99999;2208;", "x;", "2209"}) assert(!grow_from_text(bad, back));
    auto one = g, same = g;
    tend(g, 400, false); tend(same, 400, false); tend(one, 400, true);
    for (std::size_t c = 0; c < g.cells.size(); ++c) assert(g.cells[c].v == same.cells[c].v);
    const auto s = grow_sum(g); std::printf("after 460 minutes: %d green, %d grass, %d wood, %d mixed\n", s.green, s.grass, s.wood, s.mixed);
    assert(s.wood >= grow_forest && s.mixed > 10 && growth_valid(p, 0, g));
    // Left alone it spreads, and a wood of one kind falls sick where a mixed one stands.
    for (int m = 0; m < 1500; ++m) { grow_minute_v1(p, 0, g); grow_minute_v1(p, 0, one); }
    std::printf("left alone: %d green, lost to sickness: mixed %d, one kind %d\n", grow_sum(g).green, g.sick_lost, one.sick_lost);
    assert(grow_sum(g).green > s.green + 100 && one.sick_lost > 2 * g.sick_lost && one.sick_lost >= 20 && growth_valid(p, 0, g) && growth_valid(p, 0, one));
    std::vector<GrowTree> trees; for (int j = -4; j <= 4; ++j) for (int i = -4; i <= 4; ++i) grow_trees(p, g, i, j, trees);
    assert(trees.size() > 150); for (const auto& t : trees) assert(t.size > 0.0 && t.size < 1.3 && std::hypot(t.x, t.z) >= 9.0);
    for (int k = 0; k < 6; ++k) {
        auto f = g;
        if (k == 0) f.samples.pop_back();
        if (k == 1) f.samples[1] = f.samples[0];
        if (k == 2) f.began = f.step - 5;
        if (k == 3) f.cells[grow_index(0, 20)].v[0] = 100;       // in the sea
        if (k == 4) f.packs = 99;
        if (k == 5) f.cells.pop_back();
        if (growth_valid(p, 0, f)) { std::fprintf(stderr, "forged growth %d was taken\n", k); return 1; }
    }
    assert(!growth_valid(new_place(4711, 0, 0), 0, g) || grow_world(new_place(4711, 0, 0).facts));
    std::puts("NEW_GROWTH_PASS");
}
