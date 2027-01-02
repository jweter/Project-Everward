// Great Visit Mk I (docs/GREAT_SHIPS_MK1.md).
#include "everward/simulation/great_visit.hpp"
#include <cstdio>
using namespace everward::simulation;
static int bad = 0;
#define CHECK(x) do {if (!(x)) {std::fprintf(stderr, "GREAT_VISIT_FAIL line %d: %s\n", __LINE__, #x); ++bad;}} while (0)

static GreatYard yard(int form) {
    GreatYard y; GreatShip s(form); s.way_s = 0.0; s.name = "Atlas"; s.home_s = great_home_s;
    s.built = {3, 4, 1, 3, 2, 1, 2, 2, 5, 0, 4, 5}; y.ships.push_back(s);
    return y;
}
int main() {
    const Way rock = rock_centre_m;
    for (std::size_t i = 0; i < 3; ++i) {
        const auto g = great_berth(i);
        for (std::size_t a = 0; a < 3; ++a) for (std::size_t b = 0; b < 3; ++b) {
            double dot = 0.0; for (std::size_t k = 0; k < 3; ++k) dot += g.axes[a][k] * g.axes[b][k];
            CHECK(std::abs(dot - (a == b)) < 1e-9);
        }
        auto back = great_world(g, {1.0, 2.0, 3.0}); for (std::size_t k = 0; k < 3; ++k) back[k] += g.at[k];
        CHECK(own_apart_m(great_local(g, back), {1.0, 2.0, 3.0}) < 1e-9);
        CHECK(own_apart_m(g.at, rock) > own_lost_m && own_apart_m(g.at, rock) < own_signal_m + great_signal_m);   // the two signals meet
        for (std::size_t j = 0; j < i; ++j) CHECK(own_apart_m(g.at, great_berth(j).at) > 1700.0);                  // and the ships keep apart
    }
    for (int form = 0; form < 3; ++form) {
        // The way out is the way in which the gap grows, nearly everywhere: not where two parts are equally near.
        int ties = 0;
        for (int n = 0; n < 4000; ++n) {
            const auto r = [&](int k) { return std::fmod(std::abs(std::sin(n * 12.9898 + k * 78.233) * 43758.5453), 1.0) * 1800.0 - 900.0; };
            const Way p{r(1), r(2), r(3)}; const auto t = great_hull_gap(form, p);
            const Way q{p[0] + t.out[0] * 0.01, p[1] + t.out[1] * 0.01, p[2] + t.out[2] * 0.01};
            if (std::abs(great_hull_gap(form, q).gap_m - t.gap_m - 0.01) > 1e-6) ++ties;
        }
        CHECK(ties < 8);
        for (int k = 0; k < great_sections; ++k) CHECK(great_hull_gap(form, great_section_m(form, k)).gap_m < 0.0 || form == 2);
        CHECK(great_hull_gap(form, {0.0, 0.0, 0.0}).gap_m < 0.0 && great_hull_gap(form, {900.0, 900.0, 900.0}).gap_m > 300.0);
    }
    // One can fly in between the rings and the beams, and not into the facets.
    const Way inside{230.0, 230.0, 230.0};
    CHECK(great_hull_gap(0, inside).gap_m > 60.0 && great_hull_gap(1, inside).gap_m > 60.0 && great_hull_gap(2, inside).gap_m < 0.0);
    // The signal reaches all the way, and not past it. Without the great ship home it ends where it did.
    for (int form = 0; form < 3; ++form) {
        auto y = yard(form); const auto g = great_berth(0);
        for (int i = 0; i <= 100; ++i) { Way p{}; for (std::size_t k = 0; k < 3; ++k) p[k] = rock[k] + (g.at[k] - rock[k]) * i / 100.0; CHECK(!own_weak(y, p, rock) && !own_lost(y, p, rock)); }
        Way past{}; for (std::size_t k = 0; k < 3; ++k) past[k] = rock[k] + (g.at[k] - rock[k]) * 2.2;
        CHECK(own_weak(y, past, rock) && own_lost(y, past, rock));
        CHECK(great_signal(y, rock, rock) == -1 && great_signal(y, g.at, rock) == 0);
        y.ships[0].home_s = 10.0; CHECK(own_lost(y, g.at, rock) && great_signal(y, g.at, rock) == -1 && great_beside(y, g.at, false) == -1);
    }
    // Gas is to be had before a hangar, and not on the far side.
    for (int form = 0; form < 3; ++form) {
        const auto y = yard(form); const auto g = great_berth(0);
        const auto before = [&](int at, double off) { const auto m = great_section_m(form, at); const auto w = great_world(g, unit3(m)); auto p = great_world(g, m); for (std::size_t k = 0; k < 3; ++k) p[k] += g.at[k] + w[k] * off; return p; };
        CHECK(great_beside(y, before(8, 150.0), true) == 0 && great_beside(y, before(11, 150.0), true) == 0 && great_beside(y, before(1, 150.0), true) == -1 && great_beside(y, before(1, 150.0), false) == 0 && great_beside(y, before(8, 900.0), false) == -1);
    }
    // A ship thrown at it stays outside, and says how hard it was.
    for (int form = 0; form < 3; ++form) {
        const auto d = drawing_starts()[0]; const auto n = drawing_numbers(d); const auto g = great_berth(0);
        auto s = own_ship(d, own_in_berth(d, n, 100.0)); OwnWheel w;
        for (std::size_t k = 0; k < 3; ++k) { s.at.position_m[k] = g.at[k] - g.axes[0][k] * 860.0; s.at.velocity_mps[k] = g.axes[0][k] * 25.0; }
        double least = 1e9;
        for (int i = 0; i < 6000; ++i) {
            own_step_v1(s, &w, flight_schemes[0], [&](FlightState& at) { return frame_contact_v1(at, [&](const FlightState& x) { return great_touch(g, form, x, s.shape); }); });
            least = std::min(least, great_touch(g, form, s.at, s.shape).gap_m);
        }
        std::printf("form %d: knock %.1f m/s, nearest %.3f m\n", form, w.bump_mps, least);
        CHECK(w.bump_mps > 5.0 && least > -0.5);
    }
    if (!bad) std::puts("GREAT_VISIT_PASS");
    return bad ? 1 : 0;
}
