// Swarm Mk I (docs/SWARM_MK1.md): what size, number, tanks and a dish make of a swarm; that the map
// follows from where they fly and from the light; that a long step gives the same as many short ones.
#undef NDEBUG
#include "everward/simulation/swarm.hpp"
#include <cassert>
#include <cstdio>
using namespace everward::simulation;

static Swarm made(const ShipDrawing& d, int count = 0) {
    auto s = swarm_for(d, count ? count : swarm_fits(drawing_numbers(d)));
    s.done_s = s.work_s; s.gas_kg = s.each.gas_kg; s.stage = "aboard";
    return s;
}
static SwarmChart flown(Swarm s, const NewWorldFacts& w, double tilt, double time_s, double dt) {
    SwarmChart m; s.stage = "out"; s.tilt_deg = tilt;
    for (double t = 0.0; t < time_s - 1e-9; t += dt) swarm_step_v1(s, w, m, 1000.0 + t, dt);
    return m;
}
int main() {
    ShipDrawing mite, scout, prime;
    for (const auto& d : drawing_starts()) { if (d.name == "Mite") mite = d; if (d.name == "Scout") scout = d; if (d.name == "Prime") prime = d; }
    assert(swarm_refused(mite).empty() && swarm_refused(scout).empty() && !swarm_refused(prime).empty());
    const auto small = made(mite), big = made(scout);
    std::printf("Mite %d x %.2f kg, %.2f m, %.0f m/s; Scout %d x %.1f kg, %.0f m/s\n", small.count, small.each.dry_kg + small.each.gas_kg, small.each.long_m, small.speed_mps(), big.count, big.each.dry_kg + big.each.gas_kg, big.speed_mps());
    assert(small.count == swarm_most && big.count >= 2 && big.count < 6 && swarm_valid(small) && swarm_valid(big));
    assert(big.eye_deg() > 2.0 * small.eye_deg() && small.speed_mps() > 1.2 * big.speed_mps());
    auto wrong = small; ++wrong.count; assert(!swarm_valid(wrong));
    wrong = small; wrong.gas_kg *= 1.01; assert(!swarm_valid(wrong));
    wrong = small; wrong.stage = "lost"; assert(!swarm_valid(wrong));
    wrong = small; wrong.done_s *= 0.5; assert(!swarm_valid(wrong));

    int worlds = 0, all_sites = 0, mapped = 0;
    for (std::int64_t seed = 1; seed <= 8; ++seed) for (std::size_t i = 0; i < 3; ++i) {
        const auto w = new_world_facts(seed, i); ++worlds;
        const double most = swarm_reach_deg(small, w), less = swarm_reach_deg(big, w);
        assert(most > swarm_ship_tilt_deg && most >= less);            // nobody flies there for nothing
        const auto m = flown(small, w, most, 1.5 * w.day_s, 2.0);
        const double share = m.share(); double sites = 0.0; for (const auto& p : w.sites) sites += chart_site_share(m, p) >= 1.0;
        std::printf("%-8s low %5.0f m/s  Mite to %4.1f deg, Scout to %4.1f  a day and a half: %3.0f%% of the map, %.0f places\n", new_kind_ids[static_cast<std::size_t>(w.kind)], swarm_low_mps(w), most, less, 100.0 * share, sites);
        if (swarm_hazy(w)) { assert(share == 0.0); continue; }         // an eye sees nothing through haze
        assert(sites >= 1.0);
        all_sites += int(sites == 3.0); mapped += int(share >= swarm_mapped);
    }
    std::printf("%d worlds: all three places on %d, charted %d\n", worlds, all_sites, mapped);
    const auto w = new_world_facts(4711, 1);
    // Nothing beyond the ring is seen, and a steeper ring sees more.
    const auto low = flown(small, w, 10.0, w.day_s, 2.0), high = flown(small, w, 60.0, w.day_s, 2.0);
    for (int c = 0; c < chart_cells; ++c) if (low.has(c)) assert(std::abs(SwarmChart::lat(c)) <= (10.0 + small.eye_deg() + 1e-6) * swarm_deg);
    assert(high.share() > 2.0 * low.share());
    // Half as many see less in the same time; the order of the steps makes no difference.
    auto few = small; few.count = 6; assert(flown(few, w, 60.0, 0.3 * w.day_s, 2.0).share() < flown(small, w, 60.0, 0.3 * w.day_s, 2.0).share());
    assert(flown(small, w, 45.0, 400.0, 0.05).bits == flown(small, w, 45.0, 400.0, 20.0).bits);
    // With a dish they see by night and through haze, a narrower strip.
    auto d = mite; for (auto& f : d.outside) if (f.part == "jets" && f.side == side_top) f.part = "dish";
    assert(swarm_refused(d).empty());
    const auto radar = made(d); assert(radar.radar() && !small.radar());
    for (std::int64_t seed = 1; seed <= 20; ++seed) for (std::size_t i = 0; i < 6; ++i) if (const auto h = new_world_facts(seed, i); swarm_hazy(h)) { assert(flown(radar, h, 45.0, h.day_s, 2.0).share() > 0.3); seed = 99; break; }
    // Leaning costs, and the map goes to text and back.
    auto s = small; const double before = s.speed_mps(); swarm_burn(s, 300.0); assert(std::abs(before - s.speed_mps() - 300.0) < 1e-6);
    SwarmChart back; assert(chart_from_text(chart_to_text(high), back) && back.bits == high.bits && !chart_from_text("12", back));
    std::puts("SWARM_PASS");
}
