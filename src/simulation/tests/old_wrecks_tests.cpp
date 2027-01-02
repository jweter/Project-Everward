// Old Wrecks Mk I (old_wrecks.hpp) and the record of each people (civilizations.hpp).
#undef NDEBUG
#include "everward/simulation/old_wrecks.hpp"
#include <cassert>
#include <cstdio>
#include <limits>
using namespace everward::simulation;

namespace {
// The ship so far in front of a trace, looking at it, still.
FlightState before(std::size_t i, double far) {
    const auto& t = wreck_traces[i];
    FlightState s;
    s.attitude = facing({-t.out[0], -t.out[1], -t.out[2]});
    const auto at = wreck_to_flight_m(t.at_m);
    for (std::size_t k = 0; k < 3; ++k) s.position_m[k] = at[k] + t.out[k] * (far + whole_pivot_m);
    return s;
}
}  // namespace

int main() {
    // Two peoples, each a sound record, and what nobody decided is not decided here.
    assert(species_list_sound(species_v1) && species_v1[0].children.empty() && species_v1[0].count_base == 3 && species_v1[1].count_base == 4);
    {auto two = species_v1; two[1].id = two[0].id; assert(!species_list_sound(two));}
    {auto odd = species_v1[1]; odd.count_base = 7; assert(!species_sound(odd));}

    // Clear of the rock below, and every trace is on something solid, to be seen from open space.
    for (const auto& l : wreck_limbs()) for (std::size_t i = 0; i < l.count; ++i)
        assert(ground_touch(wreck_place, {l.at[i].x + wreck_middle_m[0], l.at[i].y + wreck_middle_m[1], l.at[i].z + wreck_middle_m[2]}).gap_m > 150.0);
    for (std::size_t i = 0; i < wreck_trace_count; ++i) {
        const auto& t = wreck_traces[i];
        assert(std::abs(std::hypot(t.out[0], t.out[1], t.out[2]) - 1.0) < 1e-3);
        const double gap = wreck_point_touch(t.at_m).gap_m;
        if (std::abs(gap) > 2.0) { std::fprintf(stderr, "%s lies %.2f m off\n", t.id.data(), gap); assert(false); }
        for (double far = 4.0; far < 60.0; far += 1.0) {
            const double clear = wreck_point_touch({t.at_m[0] + t.out[0] * far, t.at_m[1] + t.out[1] * far, t.at_m[2] + t.out[2] * far}).gap_m;
            if (clear < 0.3) { std::fprintf(stderr, "%s is hidden at %.0f m: %.2f\n", t.id.data(), far, clear); assert(false); }
        }
        // It is read from there, and only so: near, still, facing it, from its own side.
        const auto good = before(i, 30.0);
        assert(wreck_looked_at(good) == static_cast<int>(i) && wreck_touch(good).gap_m > 5.0);
        auto bad = before(i, wreck_reach_m + 1.0); assert(!wreck_view(bad, i).good());
        bad = good; bad.velocity_mps = {0.0, 0.5, 0.0}; assert(wreck_looked_at(bad) == -1);
        bad = good; bad.attitude = facing(t.out); assert(wreck_looked_at(bad) == -1);
    }

    // Looking takes time, in one step as in many, and each is kept.
    OldWrecks w; WreckLamp lamp; Voyage v; v.been[2] = true;
    assert(!w.any() && wrecks_valid(w, Voyage{}));
    const auto run = [&](const FlightState& s, double t) { for (int i = 0; i < static_cast<int>(t * 60.0 + 0.5); ++i) wrecks_step_v1(w, lamp, s, 1.0 / 60.0); };
    run(before(0, 30.0), 3.0); assert(w.any() && !w.seen(0) && !wrecks_valid(w, Voyage{}) && wrecks_valid(w, v));
    run(before(0, 30.0), 3.0); assert(w.done(0) && w.known() == 1);

    // A record wants its own number back, and a wrong one costs nothing but the try.
    const auto heart = before(2, 30.0), core = before(5, 30.0);
    assert(!wreck_flash(lamp, w, 2) && !wreck_flash(lamp, w, 0) && !wreck_flash(lamp, w, -1));
    run(heart, 6.0); assert(w.seen(2) && !w.done(2));
    const auto flash = [&](const FlightState& s, int n) { for (int i = 0; i < n; ++i) { assert(wreck_flash(lamp, w, wreck_looked_at(s))); run(s, 0.6); } run(s, 2.1); };
    flash(heart, 4); assert(!w.done(2) && lamp.wrong == 1 && lamp.flashes == 0);
    flash(heart, 3); assert(w.done(2) && lamp.at == -1 && !wreck_flash(lamp, w, 2));
    run(core, 6.0); flash(core, 3); assert(!w.done(5)); flash(core, 4); assert(w.done(5));
    // Looking away in the middle starts the count again.
    w.answered[5] = false; assert(wreck_flash(lamp, w, 5)); run(before(0, 30.0), 0.1); assert(lamp.at == -1); w.answered[5] = true;
    for (std::size_t i = 0; i < wreck_trace_count; ++i) run(before(i, 25.0), 6.0);
    assert(w.all() && wrecks_valid(w, v));

    // Solid: flown at from every side, the hull never ends up inside, and bounces.
    for (int i = 0; i < 300; ++i) {
        const double z = 1.0 - 2.0 * (i + 0.5) / 300.0, a = i * 2.399963, r = std::sqrt(1.0 - z * z);
        FlightState s; const std::array<double, 3> way{r * std::cos(a), r * std::sin(a), z};
        s.attitude = facing({-way[0], -way[1], -way[2]});
        const auto m = wreck_to_flight_m({i % 2 ? -44.0 : 44.0, 1.0, i % 2 ? 0.0 : 8.0});
        for (std::size_t k = 0; k < 3; ++k) { s.position_m[k] = m[k] + way[k] * 80.0; s.velocity_mps[k] = -way[k] * 6.0; }
        double hit = 0.0;
        for (int n = 0; n < 60 * 14; ++n) { for (std::size_t k = 0; k < 3; ++k) s.position_m[k] += s.velocity_mps[k] / 60.0; hit = std::max(hit, wreck_contact_v1(s)); assert(wreck_touch(s).gap_m > -0.05); }
        assert(hit > 0.5 && hit <= 6.5);
    }

    // Forged.
    for (int k = 0; k < 5; ++k) {
        OldWrecks b = w;
        if (k == 0) b.look_s[1] = 99.0;
        if (k == 1) b.look_s[1] = std::numeric_limits<double>::quiet_NaN();
        if (k == 2) b.answered[0] = true;             // nothing there to answer
        if (k == 3) b.look_s[2] = 1.0;                // answered before it was seen
        if (k == 4) b.look_s[3] = -1.0;
        assert(!wrecks_valid(b, v));
    }
    std::puts("old wrecks PASS");
    return 0;
}
