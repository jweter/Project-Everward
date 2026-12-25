// Voyage Mk I (voyage.hpp, voyage_ground.hpp): the probe goes to what its survey probes found.
#undef NDEBUG
#include "everward/simulation/voyage_ground.hpp"
#include <cassert>
#include <cstdio>
using namespace everward::simulation;

namespace {
constexpr double orbit = 103.0, dry = 3600.0;
double len(const std::array<double, 3>& v) { return std::hypot(v[0], v[1], v[2]); }
}  // namespace

int main() {
    DockWorks w;
    w.probes = {{0, -1, 0.0}}; w.seen = {true, false, true, true}; w.engine = true; w.freighters = {{}}; w.trips = {0, 0, 0, 1};
    Voyage v;
    assert(voyage_valid(v, w) && v.home() && !v.any());

    // What it costs: tilting the road is dear, going round it is cheap, and a way costs the same both ways.
    for (int i = 0; i < 4; ++i) for (int j = -1; j < 4; ++j) assert(std::abs(voyage_burn_mps(i, j, orbit) - voyage_burn_mps(j, i, orbit)) < 1e-12);
    assert(voyage_burn_mps(-1, 0, orbit) < 10.0 && voyage_burn_mps(-1, 3, orbit) > 35.0 && voyage_burn_mps(-1, 3, orbit) < 45.0);
    assert(voyage_need_kg(-1, 3, orbit, dry + 300.0) < 200.0 && voyage_need_kg(-1, 0, orbit, dry + 300.0) > voyage_spare_kg);

    // Only with the engine, to a place somebody saw, with gas for there and back.
    {DockWorks weak = w; weak.engine = false; assert(!voyage_blocker(v, weak, 0, 300.0, dry, orbit, true).empty());}
    assert(voyage_blocker(v, w, 0, 300.0, dry, orbit, true).empty() && !voyage_blocker(v, w, 1, 300.0, dry, orbit, true).empty());
    assert(!voyage_blocker(v, w, -1, 300.0, dry, orbit, true).empty() && !voyage_blocker(v, w, 0, 300.0, dry, orbit, false).empty());
    assert(!voyage_blocker(v, w, 3, 100.0, dry, orbit, true).empty());

    // The road leaves the ground it starts from, whichever side the ship lies on.
    for (int to = 0; to < 4; ++to) for (int i = 0; i < 200; ++i) {
        const double z = 1.0 - 2.0 * (i + 0.5) / 200.0, a = i * 2.399963, r = std::sqrt(1.0 - z * z);
        const std::array<double, 3> away{40.0 * r * std::cos(a), 40.0 * r * std::sin(a), 40.0 * z};
        const auto road = voyage_road(-1, to, away);
        assert(std::abs(len(road) - 1.0) < 1e-9 && (road[0] * away[0] + road[1] * away[1] + road[2] * away[2]) / 40.0 > 0.45);
    }

    // The ground: a place is solid, the size it was said to be, and the picture's radius is what the hull meets.
    for (int place = -1; place < 4; ++place) {
        double least = 1e9, most = 0.0;
        for (int i = 0; i < 500; ++i) {
            const double z = 1.0 - 2.0 * (i + 0.5) / 500.0, a = i * 2.399963, r = std::sqrt(1.0 - z * z);
            const std::array<double, 3> way{r * std::cos(a), r * std::sin(a), z};
            const double here = ground_radius_m(place, way);
            least = std::min(least, here); most = std::max(most, here);
            assert(std::abs(ground_touch(place, {way[0] * here, way[1] * here, way[2] * here}).gap_m) < 0.01);
            assert(ground_touch(place, {way[0] * (here + 5.0), way[1] * (here + 5.0), way[2] * (here + 5.0)}).gap_m > 0.0);
        }
        const double across = voyage_place(place).across_m;
        std::printf("place %d: %.1f to %.1f m, said %.0f across\n", place, least, most, across);
        assert(least > 0.1 * across && 2.0 * most > 0.8 * across && 2.0 * most < 1.35 * across && voyage_stand_m(place) > most + 60.0);
    }
    // Flown into it, the hull stops at the ground.
    for (int place = 0; place < 4; ++place) {
        FlightState s; s.attitude = facing({0.0, 1.0, 0.0}); s.gas_kg = 50.0;
        s.position_m = {rock_centre_m[0] + 3.0, rock_centre_m[1] - 400.0, rock_centre_m[2] + 2.0}; s.velocity_mps = {0.0, 8.0, 0.0};
        double hit = 0.0;
        for (int i = 0; i < 60 * 120 && hit == 0.0; ++i) { for (std::size_t k = 0; k < 3; ++k) s.position_m[k] += s.velocity_mps[k] / 60.0; hit = place_contact_v1(s, place); assert(place_gap_m(s, place) > -1e-3); }
        assert(hit > 0.5);
    }

    // Facing turns the nose where it is told.
    for (const auto& way : {std::array<double, 3>{0.6, -0.48, 0.64}, {-1.0, 0.0, 0.0}, {0.0, 0.6, -0.8}}) {
        const auto nose = flight_to_world(facing(way), {1.0, 0.0, 0.0});
        for (std::size_t i = 0; i < 3; ++i) assert(std::abs(nose[i] - way[i]) < 1e-9);
    }

    // A burn along the road counts; a wild one does not.
    v.to = 0; v.road = {1.0, 0.0, 0.0}; v.side = {0.0, -0.6, 0.8}; v.reached = true;
    assert(voyage_valid(v, w));
    const double need = voyage_burn_mps(-1, 0, orbit);
    assert(!voyage_fast(v, {need - 0.5, 0.0, 0.0}, orbit) && voyage_fast(v, {need + 0.1, 1.0, 0.0}, orbit) && !voyage_fast(v, {need + 0.1, 5.0, 0.0}, orbit) && !voyage_fast(v, {-need, 0.0, 0.0}, orbit));

    // The way: it closes steadily, brakes, and stands where it was to stand, facing the place.
    v.left_s = voyage_way_s(-1, 0); v.reached = false;
    FlightState s; s.gas_kg = 120.0; s.attitude = facing(v.road);
    const double before = s.gas_kg, dt = 1.0 / 60.0;
    const auto side = v.side;
    double last = 1e18, t = 0.0; bool there = false;
    while (!there) {
        there = voyage_step_v1(v, s, orbit, dry, dt).there; t += dt;
        const double off = std::hypot(s.position_m[0] - rock_centre_m[0], s.position_m[1] - rock_centre_m[1], s.position_m[2] - rock_centre_m[2]);
        assert(off <= last + 0.02 && voyage_valid(v, w)); last = off;
    }
    assert(std::abs(t - voyage_way_s(-1, 0)) < 0.1 && std::abs(last - voyage_stand_m(0)) < 1e-6 && len(s.velocity_mps) == 0.0);
    assert(v.at == 0 && v.been[0] && !v.plotted() && !v.home() && v.any() && !v.reached);
    const double used = before - s.gas_kg, told = voyage_burn_kg(need, dry + before);
    assert(std::abs(used - told) < 0.1 * told);
    const auto nose = flight_to_world(s.attitude, {1.0, 0.0, 0.0});
    for (std::size_t i = 0; i < 3; ++i) assert(std::abs(nose[i] + side[i]) < 1e-6);

    // What was dug there keeps that place's shares.
    v.dug_kg[0] = 100.0;
    assert(std::abs(voyage_got(v).ice - 62.0) < 1e-9 && std::abs(voyage_got(v).iron - 8.0) < 1e-9 && voyage_got(v).heavy == 0.0 && voyage_valid(v, w));

    // Forged.
    for (int k = 0; k < 8; ++k) {
        Voyage b = v;
        if (k == 0) b.at = 1;                       // nobody saw it
        if (k == 1) b.been[0] = false;
        if (k == 2) b.to = 0;
        if (k == 3) b.left_s = 5.0;                 // on the way to nowhere
        if (k == 4) b.dug_kg[3] = 10.0;             // from where it never was
        if (k == 5) b.dug_kg[0] = -1.0;
        if (k == 6) {b.to = 3; b.road = {2.0, 0.0, 0.0}; b.side = {1.0, 0.0, 0.0};}
        if (k == 7) b.relief_s = 1e9;
        assert(!voyage_valid(b, w));
    }
    std::puts("voyage PASS");
    return 0;
}
