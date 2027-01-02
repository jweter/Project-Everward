#undef NDEBUG
#include <cassert>
#include <iostream>
#include "everward/simulation/star_way.hpp"
using namespace everward::simulation;
int main() {
    const std::int64_t universe = 1234;
    StarWay w; NewWorlds now; now.seed = 1234; now.found = 2;
    assert(star_way_valid(w, now));
    const auto near = star_choices(universe, w);
    assert(near.size() >= 3 && near.size() <= star_choice);
    // The right fold is the sharpest one, and it stands out from every wrong one.
    int dips = 0; double least = 1.0;
    for (std::int64_t u = 1; u < 4; ++u) for (const auto& s : star_choices(u, w)) for (int n = 0; n < std::min(s.worlds, star_dips_most); ++n) {
        const auto light = star_light(s, n); const auto d = star_dip(s, n); const double right = star_sharp(light, d.times, d.depth); double wrong = 0.0; ++dips;
        assert(star_folds(s, n, d.times) && !star_folds(s, n, d.times + 0.2) && star_folds_twice(s, n, d.times / 2.0));
        for (double t = star_times_least; t <= star_times_most; t += 0.05) if (std::abs(t - d.times) > 0.4 && std::abs(t - d.times / 2.0) > 0.3) wrong = std::max(wrong, star_sharp(light, t, d.depth));
        least = std::min(least, right - wrong);
    }
    std::cout << dips << " dips, the right fold is sharper by at least " << least << std::endl;
    assert(least > 0.12);
    assert(beam_sail_share(0) == sail_light_share && std::abs(beam_sail_share(4) - 0.16) < 1e-12 && star_choices(universe, w, 4).size() == near.size() + 16 && star_choices(universe, w, 4).back().ly > 21.0 && std::abs(star_sleep_s(4.0, 0.04) - 0.5 * star_sleep_s(4.0)) < 1e-9);
    const auto& s = *std::find_if(near.begin(), near.end(), [](const auto& q) { return q.worlds > 1; });
    w.stars.push_back({s.sector, s.slot, 1, 0, {}, {}, 0.0});
    w.sail = sail_parts; w.sail_own_kg = 500.0; w.sail_dock_kg = sail_iron_kg - 500.0;
    assert(star_way_valid(w, now));
    const double ly = star_gap_ly(universe, w, -1, 0);
    assert(std::abs(ly - s.ly) < 1e-9);
    // There, and the chart knows what its light told.
    star_leave(w, now, 0, ly);
    { auto q = w; q.trip_share = 1.0; assert(!star_way_valid(q, now)); q.trip_share = 0.04; assert(!star_way_valid(q, now)); q.left_s = star_sleep_s(ly, 0.04); assert(star_way_valid(q, now)); auto n = now; star_way_step_v1(universe, q, n, 1e6); assert(std::abs(q.years - ly / 0.04) < 1e-6 && q.trip_share == 0.0); }
    assert(w.asleep() && !now.any() && w.ours.seed == 1234 && star_way_valid(w, now));
    double t = 0.0; while (w.asleep()) { star_way_step_v1(universe, w, now, 10.0); t += 10.0; }
    assert(std::abs(t - star_sleep_s(ly)) <= 10.0 && w.at == 0 && now.seed == s.seed && now.found == 1 && w.years > 300.0 && star_way_valid(w, now));
    assert(!new_sun_of(now.seed).ours && new_worlds_most(now.seed) == s.worlds);
    // The lost houses stand round our own sun only.
    { auto q = now; q.stage = "there"; for (q.at = 0; q.at < 8; ++q.at) for (q.site = 0; q.site < 3; ++q.site) assert(q.people() == -1);
      q = now; assert(new_worlds_valid(q)); q.colonies[0].answered = true; assert(!new_worlds_valid(q)); }
    // From there others are near, and ours is not forgotten.
    const auto next = star_choices(universe, w); assert(next.size() >= 2);
    now.found = 2;
    star_leave(w, now, -1, star_gap_ly(universe, w, 0, -1));
    assert(star_way_valid(w, now));
    while (w.asleep()) star_way_step_v1(universe, w, now, 50.0);
    assert(w.home() && now.seed == 1234 && now.found == 2 && w.stars[0].worlds.found == 2 && !w.ours.any() && star_way_valid(w, now));
    // Nobody can claim a star that is not there, or a way that was not paid for.
    auto bad = w; bad.stars[0].slot = 999; assert(!star_way_valid(bad, now));
    bad = w; bad.sail = 5; assert(!star_way_valid(bad, now));
    bad = w; bad.sail_own_kg += 1.0; assert(!star_way_valid(bad, now));
    bad = w; bad.stars[0].worlds.seed = 9; assert(!star_way_valid(bad, now));
    bad = w; bad.stars.push_back(w.stars[0]); assert(!star_way_valid(bad, now));
    std::cout << "STAR_WAY_PASS " << ly << " ly in " << star_years(ly) << " years\n";
}
