// Warming Mk I (docs/WARMING_MK1.md): too few mills change little, enough of them tip a cold world
// over, its ice melts and then a seed takes; left without mills it cools again, and forged ones are refused.
#undef NDEBUG
#include "everward/simulation/new_worlds.hpp"
#include "everward/simulation/save_data.hpp"
#include <cassert>
#include <cstdio>
using namespace everward::simulation;

namespace {
std::size_t cold_of(std::int64_t seed) { for (std::size_t i = 0; i < 3; ++i) if (warm_world(new_world_facts(seed, i))) return i; assert(false); return 0; }
NewWarmth after(const NewWorldFacts& w, int mills, int minutes, NewWarmth h = {}) { if (!h.any()) h.step = 1; for (int t = 0; t < minutes; ++t) warm_minute_v1(w, mills, h); return h; }
}  // namespace

int main() {
    int houses = 0, places = 0, ahead = 0, built = 0;
    for (std::int64_t seed = 1; seed <= 40; ++seed) {
        const auto i = cold_of(seed); const auto w = new_world_facts(seed, i);
        const auto few = after(w, 3, 3000), many = after(w, warm_mills_full, 420);
        assert(!few.open && warm_facts(w, few).mean_c < -20.0 && few.freed < 0.2);
        const auto now = warm_facts(w, many);
        assert(many.open && many.freed > 0.9 && now.mean_c > 8.0 && now.mean_c < 18.0 && now.air_bar > w.air_bar + 0.2 && now.air_bar < 4.0);
        assert(now.address == w.address && now.seed == w.seed && now.day_s == w.day_s && now.year_s == w.year_s);
        assert(!grow_world(w) && grow_world(now));
        const auto left = after(w, 0, 1200, many); assert(left.open && left.thaw < 0.5 && warm_facts(w, left).mean_c < -10.0);
        // Six mills find room at every place, and with the rules for them.
        for (std::size_t k = 0; k < new_site_count; ++k) {
            const auto& p = new_place(seed, i, k); WarmMills m; const auto* const house = new_house(seed, static_cast<int>(i), static_cast<int>(k));
            if (house) { ++houses; assert(!warm_blocker(p, m, 0, house->x, house->z, house).empty()); }
            for (double r = 30.0; r < 330.0; r += 15.0) for (double a = 0.0; a < 6.28; a += 0.3) if (static_cast<int>(m.at.size()) < warm_mills_full && warm_blocker(p, m, static_cast<int>(m.at.size()), r * std::cos(a), r * std::sin(a), house).empty()) m.at.push_back({r * std::cos(a), r * std::sin(a)});
            // And as the game does it: from wherever the rover stands, the next goes up ahead of it, never on top of it.
            WarmMills n; for (double r = 30.0; r < 330.0; r += 20.0) for (double t = 0.0; t < 6.28; t += 0.5) if (static_cast<int>(n.at.size()) < warm_mills_full) {
                const double x = r * std::cos(t), z = r * std::sin(t); const auto at = warm_mill_spot(p, n, static_cast<int>(n.at.size()), x, z, 5.0 * t, house);
                if (!warm_blocker(p, n, static_cast<int>(n.at.size()), at[0], at[1], house).empty()) continue;
                ahead += int(std::abs(std::hypot(at[0] - x, at[1] - z) - 9.0) < 1e-6); ++built; n.at.push_back({at[0], at[1]});
            }
            places += int(static_cast<int>(m.at.size()) == warm_mills_full);
        }
    }
    printf("  a house stands at %d of the places\n", houses); assert(houses > 0);
    printf("  six mills within 330 m of the lander at %d of 120 places\n", places); assert(places >= 110);
    printf("  %d of %d went up ahead of the rover\n", ahead, built); assert(built >= 660 && ahead * 50 >= built * 49);
    { WarmMills m; assert(m.sets(1000) == warm_sets_most); m.take(1000); assert(m.sets(1000) == warm_sets_most - 1); m.take(1000); assert(m.sets(1000) == 0 && m.sets(1000 + warm_set_min) == 1); }

    // One whole world: mills, warmth, a seed, and everything of it kept.
    NewWorlds n; n.seed = 4711; n.found = 3; n.stage = "there"; n.at = static_cast<int>(cold_of(n.seed)); n.site = 0; n.paid_own_kg = new_lander_iron_kg;
    auto& w = n.worlds[static_cast<std::size_t>(n.at)]; w.visits = 1; auto& s = w.sites[0]; s.down = true;
    for (auto& r : s.readings) r = new_read_s;
    const auto& p = new_place(n.seed, static_cast<std::size_t>(n.at), 0);
    for (double r = 30.0; r < 330.0; r += 15.0) for (double a = 0.0; a < 6.28; a += 0.3) if (s.mills.at.size() < 6 && warm_blocker(p, s.mills, w.mills(), r * std::cos(a), r * std::sin(a)).empty()) s.mills.at.push_back({r * std::cos(a), r * std::sin(a)});
    assert(w.mills() == 6); s.mills.from = 100; w.warm.step = 100; assert(new_worlds_valid(n));
    auto twin = n;
    new_worlds_grow_v1(n, 500 * grow_step_s);
    for (int m = 101; m <= 500; ++m) new_worlds_grow_v1(twin, m * grow_step_s);
    assert(w.warm.open && n.thawed() == 1 && twin.worlds[static_cast<std::size_t>(n.at)].warm.rods == w.warm.rods && twin.worlds[static_cast<std::size_t>(n.at)].warm.thaw == w.warm.thaw);
    s.grow.samples = {{0, 30}, {0, -60}, {90, -30}}; s.grow.step = 500; s.grow.packs = grow_packs_most;
    bool took = false; const auto now = new_place_now(n);
    for (int j = -8; j <= 8 && !took; ++j) for (int i = -8; i <= 8 && !took; ++i) took = grow_sow(now, 0, s.grow, seed_crust, grow_mid(i), grow_mid(j), 500 * grow_step_s);
    assert(took && new_worlds_valid(n));
    new_worlds_grow_v1(n, 800 * grow_step_s);
    assert(grow_sum(s.grow).green > 0 && new_worlds_valid(n));
    const auto text = detail::new_worlds_to_json(n); auto back = detail::new_worlds_from_json(text);
    const auto& b = back.worlds[static_cast<std::size_t>(n.at)];
    assert(new_worlds_valid(back) && b.warm.rods == w.warm.rods && b.warm.step == w.warm.step && b.warm.open && b.mills() == 6 && b.sites[0].mills.from == 100 && b.sites[0].grow.cells.size() == s.grow.cells.size());

    // Forged ones.
    const auto at = static_cast<std::size_t>(n.at);
    { auto x = n; x.worlds[at].sites[0].mills.at.clear(); x.worlds[at].sites[0].mills.from = 0; assert(!new_worlds_valid(x)); }
    { auto x = n; x.worlds[at].warm.rods = 2.0; assert(!new_worlds_valid(x)); }
    { auto x = n; x.worlds[at].warm.open = false; assert(!new_worlds_valid(x)); }
    { auto x = n; x.worlds[at].warm = {}; assert(!new_worlds_valid(x)); }
    { auto x = n; x.worlds[at].sites[0].mills.at[1] = x.worlds[at].sites[0].mills.at[0]; assert(!new_worlds_valid(x)); }
    { auto x = n; x.worlds[at].sites[0].mills.at[1].x = std::nan(""); assert(!new_worlds_valid(x)); }
    { auto x = n; x.at = -1; x.stage = "home"; x.site = -1; for (std::size_t i = 0; i < 3; ++i) if (i != at) { x.worlds[i].visits = 1; x.worlds[i].warm = w.warm; break; } assert(!new_worlds_valid(x)); }
    puts("NEW_WARMTH_PASS");
}
