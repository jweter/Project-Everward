// Living World Mk I (living_ground.hpp, living_beasts.hpp, living_world.hpp).
#undef NDEBUG
#include "everward/simulation/living_world.hpp"
#include <cassert>
#include <cstdio>
#include <set>
using namespace everward::simulation;

namespace {
constexpr double step = 1.0 / 60.0;
std::size_t first_of(int kind) { std::size_t n = 0; for (int k = 0; k < kind; ++k) n += static_cast<std::size_t>(world_kinds_v1[static_cast<std::size_t>(k)].many); return n; }
double at(double day, double hour = 0.5) { return (day + hour) * world_day_s; }
LivingWorld landed() {
    LivingWorld w; w.light_s = world_light_s; w.stage = "there"; w.crossings = 1; w.lander = "down"; w.paid_own_kg = world_lander_iron_kg;
    assert(world_valid(w)); return w;
}
void run(LivingWorld& w, WorldNow& n, const WorldEye& eye, double& t, double seconds) { for (int i = 0; i < static_cast<int>(seconds / step); ++i) { living_world_step_v1(w, n, eye, false, t, step); t += step; } }
void look_at(const LivingWorld& w, const WorldNow& n, WorldEye& eye, const Beast& b) {
    const double dx = b.x - w.rover.x, dz = b.z - w.rover.z, dy = b.y + 0.3 - world_eye_height(w, n);
    eye.yaw = std::atan2(-dz, dx); eye.tip = std::atan2(dy, std::hypot(dx, dz));
}
}  // namespace

int main() {
    std::size_t all = 0; for (const auto& k : world_kinds_v1) all += static_cast<std::size_t>(k.many);
    assert(all == world_beast_count);

    // The year follows from the tilt: long light in summer, the warmest days after the longest, the other way round in the south.
    const double lat = world_site_deg * std::numbers::pi / 180.0;
    assert(world_day_light(lat, world_sun_lat(0.25)) > 2.5 * world_day_light(lat, world_sun_lat(0.75)));
    assert(world_mean_c(lat, 0.30) > world_mean_c(lat, 0.20) && world_mean_c(-lat, 0.80) > world_mean_c(-lat, 0.30) + 15.0);
    assert(std::abs(world_mean_c(0.0, 0.25) - world_mean_c(0.0, 0.0)) < 6.0 && world_mean_c(0.0, 0.0) > 20.0);
    {
        std::set<int> seasons; double most = -99.0, least = 99.0; bool snow = false, ice = false, bare = false, full = false, red = false;
        for (double d = 0.0; d < world_days; d += 0.1) {
            const auto y = world_year_now(at(d, 0.0));
            seasons.insert(world_season(world_year(at(d, 0.0)))); most = std::max(most, y.mean_c); least = std::min(least, y.mean_c);
            snow = snow || y.snow_m > 0.2; ice = ice || y.ice > 0.95; bare = bare || y.leaf < 0.01; full = full || y.leaf > 0.99; red = red || (y.turn > 0.7 && y.leaf > 0.8);
            const auto s = world_sun(at(d, 0.0)); assert(std::abs(s.east * s.east + s.up * s.up + s.north * s.north - 1.0) < 1e-9);
            if (world_season(world_year(at(d, 0.0))) == 1) assert(y.snow_m == 0.0 && y.ice == 0.0 && y.leaf > 0.99);
        }
        assert(seasons.size() == 4 && snow && ice && bare && full && red && most > 20.0 && most < 32.0 && least < -1.0 && least > -15.0);
        assert(world_sun(at(0.0, 0.5)).up > 0.6 && world_sun(at(0.0, 0.0)).up < -0.6 && world_sun(at(3.0, 0.25)).east > 0.9);
        int wet = 0, dry = 0; for (double t = 0.0; t < 3 * world_year_s; t += 97.0) { const auto w = world_weather(t); (w.wet > 0.05 ? wet : dry)++; assert(w.cloud >= 0.0 && w.cloud <= 1.0 && w.wind_mps > 0.0); if (w.snowing) assert(world_year_now(t).mean_c < 8.0); }
        assert(wet > dry / 30 && wet < dry / 3);
    }

    // The land: level where the lander stands, sea to the south, hills to the north, and a way for the rover to all of it.
    assert(world_slope(0.0, 0.0) < 0.08 && world_height(0.0, 0.0) > 3.0 && world_height(0.0, 200.0) < -4.0 && world_height(0.0, -2600.0) > 300.0);
    for (double d = 0.0; d < 120.0; d += 1.0) { const double z = 5.5 + d; if (world_height(0.0, z) < -world_wade_m) break; assert(world_can_stand(0.0, z)); }
    {
        const auto a = world_trees(-300.0, -300.0, 300.0, 300.0), b = world_trees(-300.0, -300.0, 0.0, 300.0);
        int kinds[3]{}; for (const auto& t : a) { ++kinds[t.kind]; assert(world_height(t.x, t.z) > 0.0 && std::hypot(t.x, t.z) >= 24.0); }
        assert(kinds[0] > 200 && kinds[1] > 60 && kinds[2] > 40 && b.size() < a.size());
    }

    // The animals keep to where they live, move no faster than they can, and nobody walks into the sea.
    for (std::size_t i = 0; i < world_beast_count; ++i) for (double t = 0.0; t < world_year_s; t += 41.0) {
        const auto a = world_beast(i, t), b = world_beast(i, t + step);
        for (const double v : {a.x, a.y, a.z, a.yaw, a.mps, a.open, a.glow}) assert(std::isfinite(v));
        assert(a.open >= 0.0 && a.open <= 1.0 && a.glow >= 0.0 && a.glow <= 1.0);
        const auto& k = world_kinds_v1[static_cast<std::size_t>(a.kind)];
        if (k.land) assert(a.y > 0.4);
        if (a.kind == 2) assert(a.y < -0.2 && a.y > world_height(a.x, a.z));
        if (a.here && b.here && !(a.kind == 0 && a.cold)) assert(std::hypot(b.x - a.x, b.y - a.y, b.z - a.z) < 20.0 * step);
    }
    // Who stays the winter, and who does not.
    assert(!world_beast(first_of(0), at(20.0)).here && world_beast(first_of(0), at(7.0)).here && world_beast(first_of(0), at(16.2)).cold);
    assert(world_beast(first_of(1), at(20.0)).cold && world_beast(first_of(1), at(20.0)).mps == 0.0 && world_beast(first_of(1), at(7.0)).open > 0.5 && world_beast(first_of(1), at(7.0, 0.0)).habit);
    assert(world_beast(first_of(4), at(20.0)).cold && std::hypot(world_beast(first_of(4), at(20.0)).x, world_beast(first_of(4), at(20.0)).z) < 4.0);
    {int days = 0; for (int d = 0; d < 24; ++d) for (double h = 0.0; h < 1.0; h += 0.01) if (world_beast(first_of(6), at(d, h)).habit) { ++days; break; } assert(days >= 5 && days <= 9);}

    // The way there: its light first, then across, and down in the morning.
    {
        LivingWorld w; WorldNow n; WorldEye eye; double t = at(3.0, 0.9);
        assert(world_valid(w) && !w.any());
        for (int i = 0; i < 60 * 89; ++i) living_world_step_v1(w, n, eye, true, t, step);
        assert(!w.read() && w.any() && world_valid(w)); for (int i = 0; i < 120; ++i) living_world_step_v1(w, n, eye, true, t, step); assert(w.read());
        w.stage = "out"; w.left_s = world_way_s; w.lander = "aboard"; w.paid_dock_kg = 100.0; w.paid_own_kg = 80.0; assert(world_valid(w));
        run(w, n, eye, t, world_way_s + 1.0); assert(w.there() && w.crossings == 1 && world_valid(w));
        w.lander = "waiting"; run(w, n, eye, t, 2.0 * world_day_s); assert(w.landed() && world_valid(w));
        assert(world_need_kg(3900.0, 4500.0) > 120.0 && world_need_kg(3900.0, 4500.0) < 190.0);
        for (double left = 0.0; left < world_fall_s; left += 0.5) assert(world_fall_m(left + 0.5) > world_fall_m(left));
        for (int d = 0; d < 24; ++d) { const double s = world_morning_in_s(at(d, 0.4)); assert(s <= world_day_s + 60.0 && world_sun(at(d, 0.4) + s + world_fall_s).up > 0.08); }
    }
    // The rover: to the water and no further, round nothing that stands in its way, and never out of earshot.
    {
        auto w = landed(); WorldNow n; WorldEye eye; eye.on_ground = eye.watching = true; eye.yaw = w.rover.yaw; double t = at(6.0, 0.4);
        run(w, n, eye, t, 5.0); assert(w.readings[0] >= world_read_s && w.seasons[0] + w.seasons[1] == 1);
        eye.forward = 1.0; run(w, n, eye, t, 60.0);
        assert(n.stopped == "Too deep for the wheels." && w.rover.z > 90.0 && w.rover.mps == 0.0 && world_can_stand(w.rover.x, w.rover.z));
        eye.forward = 0.0; run(w, n, eye, t, 6.0); assert(w.readings[1] >= world_read_s && world_valid(w));
        w.rover = {0.0, 30.0, std::numbers::pi / 2.0, 0.0, false}; eye.forward = 1.0; run(w, n, eye, t, 20.0); assert(n.stopped == "The lander is in the way." && std::hypot(w.rover.x, w.rover.z) > 2.2);
        for (int way = 0; way < 12; ++way) {
            w.rover = {0.0, way < 6 ? 8.0 : -8.0, way * 0.52, 0.0, false}; eye.forward = 1.0; run(w, n, eye, t, 70.0);
            assert(world_can_stand(w.rover.x, w.rover.z));
            for (const auto& tree : world_trees(w.rover.x - 4.0, w.rover.z - 4.0, w.rover.x + 4.0, w.rover.z + 4.0)) assert(std::hypot(tree.x - w.rover.x, tree.z - w.rover.z) > world_stem_m(tree) + 0.6);
        }
    }
    // Watching: slowly and from far enough they go on with their lives. Quickly, and a plume is gone; held still, it comes out again.
    {
        auto w = landed(); WorldNow n; WorldEye eye; eye.on_ground = eye.watching = true; double t = at(7.0, 0.45);
        const auto bed = world_beast(first_of(3), t);
        w.rover.x = bed.x; w.rover.z = bed.z - 12.0; run(w, n, eye, t, 0.1);
        look_at(w, n, eye, bed); run(w, n, eye, t, 11.0);
        assert(n.target >= 0 && n.beasts[static_cast<std::size_t>(n.target)].kind == 3 && w.looked(3) && !w.habit(3));
        w.rover.yaw = -std::numbers::pi / 2.0; eye.forward = 1.0; run(w, n, eye, t, 3.0); eye.forward = 0.0;
        assert(n.beasts[first_of(3)].open < 0.1);
        for (int i = 0; i < 70; ++i) { look_at(w, n, eye, bed); run(w, n, eye, t, 0.5); }
        assert(w.habit(3) && n.beasts[first_of(3)].open > 0.6 && !w.cold(3));
        // A crab comes to whoever keeps still.
        t = at(7.0, 0.95); n = {}; const auto crab = world_beast(first_of(4), t);
        w.rover = {crab.x + 14.0, crab.z, 0.0, 0.0, true}; run(w, n, eye, t, 40.0);
        double near = 99.0; int close = 0; for (std::size_t i = first_of(4); i < first_of(5); ++i) { const double d = std::hypot(n.beasts[i].x - w.rover.x, n.beasts[i].z - w.rover.z); near = std::min(near, d); close += d < 6.0; }
        std::printf("crabs: nearest %.1f m, %d close\n", near, close); assert(near < 2.5 && close >= 3);
        // A table that is run at goes away and folds.
        t = at(7.0, 0.5); n = {}; const auto table = world_beast(first_of(1), t);
        w.rover = {table.x - 24.0, table.z, 0.0, 0.0, false}; eye.forward = 1.0; run(w, n, eye, t, 5.0);
        assert(n.beasts[first_of(1)].open < 0.2 && n.moods[first_of(1)].aside_x > 1.0);
        const auto before = w.notes[1].look_s; look_at(w, n, eye, n.beasts[first_of(1)]); eye.forward = 0.0; run(w, n, eye, t, 1.0); assert(w.notes[1].look_s == before);
        assert(world_valid([&] { auto s = w; s.rover.mps = 0.0; return s; }()));
    }
    // Every note can be had: each animal's habit, and what the cold months make of it, is there to be seen from somewhere a rover can stand.
    for (std::size_t k = 0; k < world_kinds; ++k) for (int what = 0; what < 3; ++what) {
        auto w = landed(); bool got = false;
        for (double t0 = 0.0; t0 < world_year_s && !got; t0 += 20.0) {
            for (std::size_t i = first_of(static_cast<int>(k)); i < world_beast_count && !got; ++i) {
                auto b = world_beast(i, t0); if (b.kind != static_cast<int>(k)) break;
                if (!b.here || (what == 1 && !b.habit && k != 3 && k != 4) || (what == 2 && !b.cold)) continue;
                double x = 0.0, z = 0.0; const double d = std::hypot(b.x, b.z), keep = std::max(6.0, 0.45 * world_kinds_v1[k].seen_m);
                bool stand = false; for (int a = 0; a < 16 && !stand; ++a) for (double r = keep; r > 2.5 && !stand; r *= 0.7) { x = b.x + r * std::cos(a * 0.39); z = b.z + r * std::sin(a * 0.39); stand = world_can_stand(x, z) && std::hypot(x, z) > 2.5; }
                (void)d; if (!stand) continue;
                WorldNow n; WorldEye eye; eye.on_ground = eye.watching = true; w.rover = {x, z, 0.0, 0.0, false}; double t = t0;
                if (what == 1 && k == 3) for (auto& m : n.moods) m.shut = 1.0;
                for (int s = 0; s < 45 && !got; ++s) { run(w, n, eye, t, 0.4); look_at(w, n, eye, n.beasts[i]); got = what == 0 ? w.looked(k) : what == 1 ? w.habit(k) : w.cold(k); }
                break;
            }
            if (what == 0) t0 += 180.0;
        }
        if (!got) std::fprintf(stderr, "nobody can learn %d of %s\n", what, world_kind_ids[k]);
        assert(got);
    }
    // The balloon is the drifters' gift.
    {
        auto w = landed(); WorldNow n; WorldEye eye; eye.on_ground = eye.balloon = true; double t = at(7.0);
        run(w, n, eye, t, 3.0); assert(n.up_m == 0.0); w.notes[0].look_s = world_look_s; w.notes[0].habit_s = world_habit_s;
        run(w, n, eye, t, 8.0); assert(n.up_m == world_balloon_m); eye.balloon = false; run(w, n, eye, t, 8.0); assert(n.up_m == 0.0);
    }
    // Wherever it drives, a save made there can be loaded: down steep ground and at the edge of the water too.
    int steep = 0;
    for (int k = 0; k < 240; ++k) {
        const double a = 2.4 * k, r = 10.0 + 1.7 * k, x = r * std::cos(a), z = r * std::sin(a);
        if (!world_can_stand(x, z)) continue;
        auto w = landed(); WorldNow n; WorldEye eye; eye.on_ground = true; eye.forward = 1.0; w.rover = {x, z, 1.1 * k, 0.0, false};
        for (int i = 0; i < 600; ++i) {
            eye.turn = 0.4 * std::sin(0.02 * i + k); world_drive_v1(w, n, eye, 0.05);
            auto kept = w; kept.rover.mps = 0.0; assert(world_valid(kept));
            steep += world_slope(w.rover.x, w.rover.z) > world_steep;
        }
    }
    std::printf("steep ground: %d of the steps\n", steep); assert(steep > 20);
    // Forged.
    for (int k = 0; k < 12; ++k) {
        auto w = landed();
        if (k == 0) w.paid_own_kg = 0.0;
        if (k == 1) w.crossings = 0;
        if (k == 2) w.light_s = 3.0;
        if (k == 3) w.lander = "aboard", w.seasons[0] = true;
        if (k == 4) w.rover.z = 300.0;
        if (k == 5) w.left_s = 10.0;
        if (k == 6) w.name = "<b>";
        if (k == 7) w.notes[2].look_s = 11.0;
        if (k == 8) w.stage = "gone";
        if (k == 9) w.fall_s = 4.0;
        if (k == 10) w.stage = "out", w.left_s = world_way_s + 1.0;
        if (k == 11) w.rover.yaw = std::nan("");
        assert(!world_valid(w));
    }
    std::printf("LIVING_WORLD_PASS\n");
}
