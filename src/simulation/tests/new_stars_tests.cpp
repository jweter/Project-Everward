#include <cassert>
#undef NDEBUG
#include <cassert>
#include <iostream>
#include <set>
#include "everward/simulation/new_stars.hpp"
using namespace everward::simulation;
int main() {
    int alone = 0, most = 0; double nearest_sum = 0.0; std::set<int> kinds;
    for (std::int64_t seed = 1; seed <= 60; ++seed) {
        const auto near = new_stars_near(seed * 7919, 0, 0, 0, 16.0);
        assert(near.size() >= 3);
        nearest_sum += near[0].ly; most = std::max(most, static_cast<int>(near.size()));
        std::set<std::int64_t> seeds; std::set<std::string> names;
        bool somewhere = false;
        for (std::size_t i = 0; i < near.size(); ++i) {
            const auto& s = near[i];
            assert(s.ly >= new_star_least_ly && s.ly <= 16.0 && (i == 0 || s.ly >= near[i - 1].ly));
            assert(s.seed > 0 && seeds.insert(s.seed).second && names.insert(s.address).second);
            assert(s.worlds >= 0 && s.worlds <= static_cast<int>(new_world_count) && s.light > 0.0 && s.mass > 0.0);
            kinds.insert(static_cast<int>(s.kind)); somewhere = somewhere || s.worlds > 0;
            const auto sun = new_sun_of(s.seed);
            assert(!sun.ours && sun.kind == static_cast<int>(s.kind) && sun.worlds == s.worlds && std::abs(sun.light / s.light - 1.0) < 0.02 && std::abs(sun.mass / s.mass - 1.0) < 0.03);
            // A red star is wide in the sky of its worlds and their years are short; a white one the other way round.
            if (s.kind == astronomy::SpectralClass::M) assert(new_star_wide(s) > 1.5 && new_sun_year(sun) < 1.0);
            if (s.kind == astronomy::SpectralClass::A) assert(new_star_wide(s) < 0.8 && new_sun_year(sun) > 1.0);
        }
        alone += !somewhere;
    }
    assert(alone == 0);
    // The same star, whoever asks and from wherever.
    const auto home = new_stars_near(4242, 0, 0, 0, 20.0);
    const auto& far = home.back();
    bool again = false;
    for (const auto& s : new_stars_near(4242, far.x, far.y, far.z, 1.0)) again = again || (s.address == far.address && s.seed == far.seed && s.x == far.x);
    assert(again);
    // No last one: there are always more, farther out, until the edge of the galaxy.
    assert(!new_stars_near(4242, 300.0, 0, 0, 25.0).empty() || astronomy::generate_galaxy({4242}).radius_cells < 90);
    assert(new_stars_in(4242, {new_star_reach + 1, 0, 0}).empty());
    assert(new_sun_of(4242).ours && new_sun_of(INT64_C(1) << 52).ours && new_sun_year(new_sun_of(4242)) == 1.0);
    // Its worlds are made by the same rules as ours and are its own.
    const auto& star = home[0];
    assert(new_world_facts(star.seed, 0).address != new_world_facts(4242, 0).address);
    // Pinned: if this changes, places that somebody has been to have moved. That needs a new version.
    std::cout << star.address << " " << star.call << " " << star.ly << " ly, seed " << star.seed << ", " << star.worlds << " worlds\n";
    std::cout << "NEW_STARS_PASS nearest on average " << nearest_sum / 60.0 << " ly, at most " << most << " within 16 ly, " << kinds.size() << " kinds\n";
}
