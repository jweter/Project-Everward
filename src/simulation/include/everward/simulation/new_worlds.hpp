#pragma once
// New Worlds Mk I (docs/NEW_WORLDS_MK1.md). Versioned gameplay balance (v1).
//
// The player finds a dot that moved between two pictures of the same stars, goes there with the
// whole ship, chooses one of three places to land on it, and drives round to see what is there.
// What the worlds are is in new_ground.hpp and follows from one seed. Kept is only what was done.
// As on the living world, what stands on the ground stays there, and the ship's road home is paid
// for before it leaves.
#include "everward/simulation/living_world.hpp"
#include "everward/simulation/lost_colonies.hpp"
#include "everward/simulation/new_ground.hpp"
#include "everward/simulation/new_growth.hpp"
#include "everward/simulation/new_sea.hpp"
#include "everward/simulation/new_warmth.hpp"
#include "everward/simulation/other_peoples.hpp"
#include "everward/simulation/swarm.hpp"

namespace everward::simulation {
inline constexpr double new_lander_iron_kg = 180.0;
inline constexpr double new_read_s = 4.0, new_look_s = 6.0;
inline constexpr double new_deep_m = 60.0;               // so far from the lander its own hum no longer spoils the sounding
inline constexpr double new_see_m = 30.0;
inline constexpr int new_readings = 3;                   // air, ground, and what lies under it
inline constexpr std::array<const char*, new_readings> new_reading_ids{{"air", "ground", "deep"}};
inline constexpr int new_notes_most = new_readings + static_cast<int>(new_sight_count);

// The burns and the way grow with how far off its road is from ours. Gameplay balance, no solved transfer.
inline double new_burn_mps(const NewWorldFacts& w, bool sail) { return std::min(90.0, 50.0 + 18.0 * std::abs(std::log(w.orbit_au))) * (sail && w.air_bar > 0.05 ? 0.7 : 1.0); }
inline double new_way_s(const NewWorldFacts& w) { return std::min(6000.0, 1800.0 + 1700.0 * std::abs(std::log(w.orbit_au))); }

// ---- The search: two pictures of one piece of the sky.
struct SkyStar { double x{}, y{}, bright{}, hue{}; int what{}; };   // x, y: 0 to 1. what: 0 the same in both, 1 moved, 2 only brighter in one, 3 only in the first, 4 only in the second
struct SkyPlate { std::vector<SkyStar> stars; double to_x{}, to_y{}; };   // where the one that moved is in the second picture
inline constexpr double sky_hit = 0.022;
inline SkyPlate new_sky_plate(std::int64_t seed, int n) {
    using namespace new_detail;
    auto s = key(seed, static_cast<std::uint64_t>(n), 5);
    SkyPlate p;
    // Each is a little fainter than the one before, among more stars, and moves less.
    const double faint = std::min(1.0, n / 7.0);
    const double x = between(s, 0.12, 0.88), y = between(s, 0.14, 0.86), to = between(s, 0.0, 6.283), far = between(s, 0.055, 0.075) * (1.0 - 0.45 * faint);
    p.stars.push_back({x, y, 0.85 - 0.45 * faint, part(s), 1});
    p.to_x = std::clamp(x + far * std::cos(to), 0.04, 0.96); p.to_y = std::clamp(y + far * std::sin(to), 0.05, 0.95);
    const auto clear = [&](double a, double b, double r) { return std::hypot(a - p.stars[0].x, b - p.stars[0].y) > r && std::hypot(a - p.to_x, b - p.to_y) > r; };
    const int many = 110 + 22 * n, false_ones = n == 0 ? 0 : std::min(5, 1 + n / 2);
    while (static_cast<int>(p.stars.size()) < many) {
        const double a = part(s), b = part(s), v = part(s), c = part(s);
        if (clear(a, b, 0.03)) p.stars.push_back({a, b, 0.10 + 0.9 * v * v * v, c, 0});
    }
    for (int k = 0; k < false_ones;) {
        const double a = between(s, 0.08, 0.92), b = between(s, 0.08, 0.92);
        if (!clear(a, b, 0.08)) continue;
        p.stars.push_back({a, b, between(s, 0.4, 0.8), part(s), 2 + k % 3}); ++k;
    }
    return p;
}
inline bool new_sky_hit(const SkyPlate& p, double x, double y) { return std::hypot(x - p.stars[0].x, y - p.stars[0].y) < sky_hit || std::hypot(x - p.to_x, y - p.to_y) < sky_hit; }

// ---- What was done.
struct NewSiteState {
    bool down{};
    WorldRover rover{};
    std::array<double, new_readings> readings{};
    std::array<double, new_sight_count> sights{};
    double scanned{};                    // 0 to 1, by small craft from above
    NewGrowth grow{};                    // docs/GROWING_MK1.md
    NewSea sea{};                        // docs/SEAS_MK1.md
    WarmMills mills{};                   // docs/WARMING_MK1.md
    [[nodiscard]] int known() const { int n = 0; for (const double r : readings) n += int(r >= new_read_s); for (const double s : sights) n += int(s >= new_look_s); return n; }
};
// How many go round the sun that a seed belongs to.
inline int new_worlds_most(std::int64_t seed) { return std::min(static_cast<int>(new_world_count), new_sun_of(seed).worlds); }
struct NewWorldState { std::string name{}; int visits{}; std::array<NewSiteState, new_site_count> sites{}; SwarmChart chart{}; NewWarmth warm{};   // chart: drawn by swarms
    [[nodiscard]] int mills() const { int n = 0; for (const auto& s : sites) n += static_cast<int>(s.mills.at.size()); return n; }
};
// The house that stands at a place, if any: round our own sun only.
inline const ColonyPlace* new_house(std::int64_t seed, int world, int site) {
    if (!new_sun_of(seed).ours) { const auto& k = kin_at(seed).at; return k.world == world && k.site == site ? &k : nullptr; }      // and round another sun those of its own people
    const int who = colony_people(seed, world, site);
    return who < 0 ? nullptr : &colony_place(seed, static_cast<std::size_t>(who));
}
struct NewWorlds {
    std::int64_t seed{};                 // 0: nobody has looked yet
    int found{};                         // in their order
    std::string stage{"home"};           // home, out, there, back
    int at{-1};                          // which, while away
    double left_s{};
    int aboard{};                        // landers: one, or one for each place in the halls of a great ship
    int site{-1};                        // the one the player is at, or the lander goes to
    std::string lander{"none"};          // none, waiting (for the light), falling
    double fall_s{};
    double paid_own_kg{}, paid_dock_kg{};
    std::array<NewWorldState, new_world_count> worlds{};
    std::array<ColonyState, colony_count> colonies{};     // docs/LOST_COLONIES_MK1.md
    KinState kin{};                                       // docs/OTHER_PEOPLES_MK1.md
    [[nodiscard]] bool home() const { return stage == "home"; }
    [[nodiscard]] bool there() const { return stage == "there"; }
    [[nodiscard]] bool any() const { return seed != 0; }
    [[nodiscard]] bool down() const { return there() && site >= 0 && worlds[static_cast<std::size_t>(at)].sites[static_cast<std::size_t>(site)].down; }
    [[nodiscard]] int landed() const { int n = 0; for (const auto& w : worlds) for (const auto& s : w.sites) n += int(s.down); return n; }
    [[nodiscard]] int known() const { int n = 0; for (const auto& w : worlds) for (const auto& s : w.sites) n += s.known(); return n; }
    [[nodiscard]] int green() const { int n = 0; for (const auto& w : worlds) for (const auto& s : w.sites) n += int(grow_sum(s.grow).green >= 9); return n; }
    [[nodiscard]] int forests() const { int n = 0; for (const auto& w : worlds) for (const auto& s : w.sites) n += int(grow_sum(s.grow).wood >= grow_forest); return n; }
    [[nodiscard]] int green_seas() const { int n = 0; for (const auto& w : worlds) for (const auto& s : w.sites) n += int(sea_sum(s.sea).green >= 9); return n; }
    [[nodiscard]] int living_seas() const { int n = 0; for (const auto& w : worlds) for (const auto& s : w.sites) n += int(sea_sum(s.sea).swimmers >= sea_alive); return n; }
    [[nodiscard]] int people() const { return new_sun_of(seed).ours && there() && site >= 0 ? colony_people(seed, at, site) : -1; }      // whose house stands where the player is
    [[nodiscard]] bool at_kin() const { if (!there() || site < 0 || new_sun_of(seed).ours) return false; const auto& k = kin_at(seed); return k.at.world == at && k.at.site == site; }      // are they somebody's own ruins that stand here?
    [[nodiscard]] int mills() const { int n = 0; for (const auto& w : worlds) n += w.mills(); return n; }
    [[nodiscard]] int thawed() const { int n = 0; for (const auto& w : worlds) n += int(w.warm.open); return n; }
    [[nodiscard]] int charted() const { int n = 0; for (const auto& w : worlds) n += int(w.chart.share() >= swarm_mapped); return n; }
    [[nodiscard]] int landers() const { return landed() + aboard + int(lander != "none"); }
};
// Has meltwater gathered in the low ground of a place (docs/LAKES_MK1.md)? Never where somebody's house
// stands, nor where something was brought to life down there before the water came: nothing is drowned.
inline bool new_lake_here(const NewWorlds& n, std::size_t i, std::size_t k) {
    const auto& w = n.worlds[i];
    if (w.warm.risen < 1 || new_place(n.seed, i, k).ground.drop == 0.0 || new_house(n.seed, static_cast<int>(i), static_cast<int>(k))) return false;
    const auto& g = w.sites[k].grow;
    if (!g.any()) return true;
    const auto& wet = new_place_wet(n.seed, i, k);
    for (const auto& a : g.samples) if (!new_can_be(wet.ground, a[0], a[1])) return false;
    if (g.sown()) { const auto& q = grow_place(wet, k); for (std::size_t c = 0; c < g.cells.size() && c < q.can.size(); ++c) if (q.can[c] == 3 && g.cells[c].any()) return false; }
    return true;
}
// A diver waits until it has stopped rising. Where there always was a sea there is nothing to wait for.
inline bool new_lake_full(const NewWorlds& n, std::size_t i) { return !n.worlds[i].warm.any() || n.worlds[i].warm.risen >= warm_rise_min; }
// Worlds with a lake on them that has stopped rising.
inline int new_lakes(const NewWorlds& n) {
    int all = 0;
    for (std::size_t i = 0; i < n.worlds.size(); ++i) if (n.worlds[i].warm.risen >= warm_rise_min) { bool any = false; for (std::size_t k = 0; k < new_site_count; ++k) any = any || (n.worlds[i].sites[k].down && new_lake_here(n, i, k)); all += int(any); }
    return all;
}
inline const NewPlace& new_place_at(const NewWorlds& n, std::size_t i, std::size_t k) { return new_lake_here(n, i, k) ? new_place_wet(n.seed, i, k) : new_place(n.seed, i, k); }
inline const NewPlace& new_place_of(const NewWorlds& n) { return new_place_at(n, static_cast<std::size_t>(n.at), static_cast<std::size_t>(std::max(0, n.site))); }

// A place as it is now: on a world that was warmed its air, its warmth and its water are others than they were.
inline NewPlace new_place_now(const NewWorlds& n, std::size_t i, std::size_t k) {
    NewPlace p = new_place_at(n, i, k);
    p.facts = warm_facts(std::move(p.facts), n.worlds[i].warm);
    return p;
}
inline NewPlace new_place_now(const NewWorlds& n) { return new_place_now(n, static_cast<std::size_t>(n.at), static_cast<std::size_t>(std::max(0, n.site))); }

// slower: how much longer than the probe the ship takes that carries the player.
inline bool new_worlds_valid(const NewWorlds& n, double slower = 1.0) {
    const auto within = [](double v, double most) { return std::isfinite(v) && v >= 0.0 && v <= most; };
    if (n.seed < 0 || n.found < 0 || n.found > new_worlds_most(n.seed) || (n.seed == 0 && (n.found > 0 || !n.home()))) return false;
    const bool away = n.stage == "out" || n.stage == "back";
    if (!away && !n.home() && !n.there()) return false;
    if (n.home() != (n.at == -1) || n.at < -1 || n.at >= n.found) return false;
    if (away != (n.left_s > 0.0) || !std::isfinite(n.left_s)) return false;
    if (away && n.left_s > slower * new_way_s(new_world_facts(n.seed, static_cast<std::size_t>(n.at))) + 1e-9) return false;
    if (n.site < -1 || n.site >= static_cast<int>(new_site_count) || (!n.there() && n.site != -1)) return false;
    if (n.lander != "none" && n.lander != "waiting" && n.lander != "falling") return false;
    if (n.lander != "none" && (!n.there() || n.site < 0 || n.down())) return false;
    if (n.lander == "none" && n.site >= 0 && !n.down()) return false;
    if ((n.lander == "falling") != (n.fall_s > 0.0) || !within(n.fall_s, world_fall_s) || n.aboard < 0 || n.aboard > static_cast<int>(new_site_count)) return false;
    if (!within(n.paid_own_kg, 1e6) || !within(n.paid_dock_kg, 1e6) || std::abs(n.paid_own_kg + n.paid_dock_kg - new_lander_iron_kg * n.landers()) > 1e-6) return false;
    for (std::size_t i = 0; i < n.worlds.size(); ++i) {
        const auto& w = n.worlds[i];
        if (w.visits < 0 || w.visits > 100000 || (w.visits > 0 && static_cast<int>(i) >= n.found) || (!w.name.empty() && (!world_name_ok(w.name) || w.visits < 1))) return false;
        if (static_cast<int>(i) == n.at && (n.there() || n.stage == "back") && w.visits < 1) return false;
        if (w.chart.any() && w.visits < 1) return false;
        if ((w.warm.any() || w.mills() > 0) && (w.visits < 1 || !warm_valid(new_place(n.seed, i, 0).facts, w.mills(), w.warm))) return false;
        for (std::size_t k = 0; k < w.sites.size(); ++k) {
            const auto& s = w.sites[k]; const auto& r = s.rover;
            for (const double v : s.readings) if (!within(v, new_read_s) || (v > 0.0 && !s.down)) return false;
            for (const double v : s.sights) if (!within(v, new_look_s) || (v > 0.0 && !s.down)) return false;
            if (s.down && w.visits < 1) return false;
            if (!within(s.scanned, 1.0) || (s.scanned > 0.0 && w.visits < 1) || (s.grow.any() && !s.down)) return false;
            if (!s.mills.at.empty() && !s.down) return false;
            if (s.mills.from < 0 || (s.mills.at.empty() && s.mills.from != 0)) return false;
            for (std::size_t a = 0; a < s.mills.at.size(); ++a) {
                WarmMills before; before.at.assign(s.mills.at.begin(), s.mills.at.begin() + static_cast<std::ptrdiff_t>(a));
                if (!std::isfinite(s.mills.at[a].x) || !std::isfinite(s.mills.at[a].z) || !warm_blocker(new_place(n.seed, i, k), before, static_cast<int>(a), s.mills.at[a].x, s.mills.at[a].z, new_house(n.seed, static_cast<int>(i), static_cast<int>(k))).empty()) return false;
            }
            if (s.grow.any() ? !growth_valid(new_place_now(n, i, k), k, s.grow) : s.grow.sown() || s.grow.packs != 0 || s.grow.step != 0) return false;
            if (s.sea.any() ? !s.down || !sea_valid(new_place_at(n, i, k), k, s.sea) || !new_lake_full(n, i) : s.sea.diver.in || s.sea.sown() || !s.sea.samples.empty() || s.sea.packs != 0 || s.sea.step != 0) return false;
            if (!std::isfinite(r.x) || !std::isfinite(r.z) || !std::isfinite(r.yaw) || std::abs(r.yaw) > 7.0 || r.mps != 0.0) return false;
            if (s.down) { if (!new_can_be(new_place_at(n, i, k).ground, r.x, r.z)) return false; }
            else { const WorldRover fresh; if (r.x != fresh.x || r.z != fresh.z || r.yaw != fresh.yaw || r.lamp) return false; }
        }
    }
    for (std::size_t p = 0; p < colony_count; ++p) if (n.colonies[p].any()) {
        if (!new_sun_of(n.seed).ours) return false;      // those houses stand round our own sun
        if (n.seed == 0) return false;
        const auto& c = colony_place(n.seed, p);
        if (!n.worlds[static_cast<std::size_t>(c.world)].sites[static_cast<std::size_t>(c.site)].down || !colony_valid(n.colonies[p], c)) return false;
    }
    if (n.kin.any()) {
        if (new_sun_of(n.seed).ours || !kin_valid(n.kin)) return false;
        const auto& k = kin_at(n.seed);
        if (!k.any() || !n.worlds[static_cast<std::size_t>(k.at.world)].sites[static_cast<std::size_t>(k.at.site)].down) return false;
    }
    return true;
}

// Where the player looks, as WorldEye has it. Not saved.
struct NewNow { int reading{-1}, target{-1}; double still_s{}; std::string stopped{}; double sample_s{}; ColonyNow colony{}; KinNow kin{}; };

inline bool new_light(const NewWorldFacts& w, std::size_t site, double t_s) { const double up = new_sun(w, site, t_s).up; return up > 0.12 && up < 0.75; }
inline double new_light_in_s(const NewWorldFacts& w, std::size_t site, double t_s) { for (double s = 0.0; s <= 1.2 * w.day_s; s += 4.0) if (new_light(w, site, t_s + s + world_fall_s)) return s; return 0.0; }

inline int new_target(const NewPlace& p, const NewSiteState& s, const WorldEye& eye) {
    int best = -1; double least = 1e9;
    const double ey = new_height(p.ground, s.rover.x, s.rover.z) + world_eye_m;
    const double cx = std::cos(eye.tip) * std::cos(eye.yaw), cy = std::sin(eye.tip), cz = -std::cos(eye.tip) * std::sin(eye.yaw);
    for (std::size_t i = 0; i < p.sights.size(); ++i) {
        const auto& t = p.sights[i];
        const double dx = t.x - s.rover.x, dy = t.y + 1.0 - ey, dz = t.z - s.rover.z, d = std::sqrt(dx * dx + dy * dy + dz * dz);
        if (d > new_see_m * std::sqrt(eye.zoom) || d < 0.5) continue;
        const double off = std::acos(std::clamp((dx * cx + dy * cy + dz * cz) / d, -1.0, 1.0));
        if (off < std::atan2(3.5, d) + 0.12 / eye.zoom && off < least) { least = off; best = static_cast<int>(i); }
    }
    return best;
}

inline void new_drive_v1(const NewPlace& p, NewSiteState& s, NewNow& n, const WorldEye& eye, double dt, const std::vector<ColonyStem>* built = nullptr) {
    auto& r = s.rover; const auto& g = p.ground;
    const double turn = std::clamp(eye.turn, -1.0, 1.0), go = std::clamp(eye.forward, -1.0, 1.0);
    r.yaw = std::remainder(r.yaw + turn * world_turn_rps * dt * (eye.creep ? 0.5 : 1.0), 2.0 * world_detail::pi);
    const double want = go * (eye.creep ? world_creep_mps : go < 0.0 ? 0.5 * world_drive_mps : world_drive_mps);
    r.mps += std::clamp(want - r.mps, -4.0 * dt, 2.2 * dt);
    if (std::abs(want) < 1e-9 && std::abs(r.mps) < 0.03) r.mps = 0.0;
    if (go != 0.0) n.stopped.clear();
    if (r.mps == 0.0) return;
    const double was = new_height(g, r.x, r.z);
    const auto ground = [&](double x, double z) -> const char* {
        const double h = new_height(g, x, z);
        if (g.sea && h <= -new_wade_m) return "Too deep for the wheels.";
        if (h > was && new_slope(g, x, z) > new_steep) return "Too steep.";
        return nullptr;
    };
    double x = r.x + r.mps * dt * std::cos(r.yaw), z = r.z - r.mps * dt * std::sin(r.yaw);
    if (ground(x, z)) for (const double off : {0.35, -0.35, 0.7, -0.7, 1.05, -1.05}) {
        const double step = r.mps * dt * std::cos(off), px = r.x + step * std::cos(r.yaw + off), pz = r.z - step * std::sin(r.yaw + off);
        if (!ground(px, pz)) { x = px; z = pz; break; }
    }
    // What stands in the way, and only what one comes nearer to, so that the way out is always free.
    double ox = 0.0, oz = 0.0;
    const auto nearer = [&](double ax, double az, double wide) { const double d = std::hypot(ax - x, az - z); if (d >= wide || d >= std::hypot(ax - r.x, az - r.z) - 1e-9) return false; ox = ax; oz = az; return true; };
    const auto meets = [&]() -> const char* {
        for (const auto& t : new_stones(g, x - 3.0, z - 3.0, x + 3.0, z + 3.0)) if (t.size > 0.45 && nearer(t.x, t.z, 0.8 * t.size + 0.7)) return "A stone is in the way.";
        if (s.grow.sown()) {
            std::vector<GrowTree> trees; const int i = static_cast<int>(std::floor(x / grow_cell_m + 0.5)), j = static_cast<int>(std::floor(z / grow_cell_m + 0.5));
            for (int b = j - 1; b <= j + 1; ++b) for (int a = i - 1; a <= i + 1; ++a) grow_trees(p, s.grow, a, b, trees);
            for (const auto& t : trees) if (t.size > 0.30 && nearer(t.x, t.z, 0.5 * t.size + 0.6)) return "A tree of yours is in the way.";
        }
        for (const auto& t : s.mills.at) if (nearer(t.x, t.z, warm_mill_wide_m + 0.7)) return "A mill of yours is in the way.";
        for (const auto& t : p.sights) if (const double wide = new_sight_stem_m(t); wide > 0.0 && nearer(t.x, t.z, wide + 0.6)) return "Close enough. Look at it from here.";
        if (built) for (const auto& t : *built) if (nearer(t.x, t.z, t.wide + 0.5)) return "Close enough. Look at it from here.";
        return nearer(0.0, 0.0, 2.3) ? "The lander is in the way." : nullptr;
    };
    const double step = std::abs(r.mps) * dt;
    const char* met = meets();
    for (int again = 0; met && again < 3; ++again) {
        const double ux = r.x - ox, uz = r.z - oz, u = std::max(0.01, std::hypot(ux, uz)), in = std::min(0.0, ((x - r.x) * ux + (z - r.z) * uz) / u);
        x -= in * ux / u; z -= in * uz / u;
        if (std::hypot(x - r.x, z - r.z) < 0.3 * step) break;
        met = meets();
    }
    const char* const why = std::hypot(x, z) > new_roam_m ? "The ship can barely hear the rover out here." : ground(x, z) ? ground(x, z) : met;
    if (!why) { r.x = x; r.z = z; }
    else { r.mps = 0.0; n.stopped = why; }
}

inline bool new_sample_due(const NewPlace& p, const NewSiteState& s) {
    if (!grow_world(p.facts) || s.grow.lifeless()) return false;
    for (const auto& a : s.grow.samples) if (std::hypot(a[0] - s.rover.x, a[1] - s.rover.z) < grow_apart_m) return false;
    return true;
}
inline void new_worlds_step_v1(NewWorlds& w, NewNow& n, const WorldEye& eye, double t_s, double dt) {
    if (w.stage == "out" || w.stage == "back") {
        w.left_s = std::max(0.0, w.left_s - dt);
        if (w.left_s <= 0.0) { if (w.stage == "out") { w.stage = "there"; ++w.worlds[static_cast<std::size_t>(w.at)].visits; } else { w.stage = "home"; w.at = -1; } }
        return;
    }
    if (!w.there() || w.site < 0) return;
    const auto& p = new_place_of(w);
    auto& s = w.worlds[static_cast<std::size_t>(w.at)].sites[static_cast<std::size_t>(w.site)];
    if (w.lander == "waiting") { if (new_light(p.facts, static_cast<std::size_t>(w.site), t_s + world_fall_s)) { w.lander = "falling"; w.fall_s = world_fall_s; } return; }
    if (w.lander == "falling") { w.fall_s = std::max(0.0, w.fall_s - dt); if (w.fall_s <= 0.0) { w.lander = "none"; s.down = true; } return; }
    n.reading = n.target = -1;
    if (!eye.on_ground) { n.colony = {}; n.kin = {}; s.rover.mps = 0.0; n.still_s = 0.0; return; }
    if (auto& d = s.sea.diver; d.in) {   // in the water the eye and the keys are the diver's, and the rover waits
        n.colony = {}; n.kin = {}; s.rover.mps = 0.0;
        if (eye.forward != 0.0) n.stopped.clear();
        if (const char* why = sea_dive_v1(p, d, eye.forward, eye.turn, std::remainder(eye.yaw - d.yaw, 2.0 * world_detail::pi), eye.tip, eye.rise, eye.creep, dt)) n.stopped = why;
        n.still_s = d.mps == 0.0 && eye.rise == 0.0 ? n.still_s + dt : 0.0;
        if (!eye.watching || n.still_s < 0.8 || !sea_sample_due(p, static_cast<std::size_t>(w.site), s.sea)) { n.sample_s = 0.0; return; }
        if ((n.sample_s += dt) < grow_sample_s) return;
        n.sample_s = 0.0; s.sea.samples.push_back({d.x, d.z});
        if (s.sea.lifeless()) s.sea.packs = grow_packs_most;
        return;
    }
    const int who = w.people();
    const ColonyPlace* const house = who < 0 ? nullptr : &colony_place(w.seed, static_cast<std::size_t>(who));
    const Kin* const kin = w.at_kin() ? &kin_at(w.seed) : nullptr;
    new_drive_v1(p, s, n, eye, dt, house ? &house->stems : kin ? &kin->at.stems : nullptr);
    n.still_s = s.rover.mps == 0.0 ? n.still_s + dt : 0.0;
    if (house) colony_step_v1(*house, w.colonies[static_cast<std::size_t>(who)], n.colony, p.ground, s.rover, n.still_s, eye, dt);
    if (kin) kin_step_v1(*kin, w.kin, n.kin, p.ground, s.rover, n.still_s, eye, dt);
    if (!eye.watching) return;
    n.target = new_target(p, s, eye);
    if (n.target >= 0) {
        auto& seen = s.sights[static_cast<std::size_t>(n.target)];
        if (std::abs(s.rover.mps) < 1.0) seen = std::min(new_look_s, seen + dt);
        if (seen < new_look_s) return;
    }
    if (n.still_s < 0.8) { n.sample_s = 0.0; return; }
    const int next = s.readings[0] < new_read_s ? 0 : s.readings[1] < new_read_s ? 1 : s.readings[2] < new_read_s && std::hypot(s.rover.x, s.rover.z) > new_deep_m ? 2 : -1;
    if (next >= 0) { n.reading = next; s.readings[static_cast<std::size_t>(next)] = std::min(new_read_s, s.readings[static_cast<std::size_t>(next)] + dt); return; }
    // Before anything is brought here: does something live in this ground already?
    if (!new_sample_due(new_place_now(w), s)) { n.sample_s = 0.0; return; }
    n.sample_s += dt;
    if (n.sample_s < grow_sample_s) return;
    n.sample_s = 0.0;
    if (!s.grow.any()) s.grow.step = grow_step_at(t_s);
    s.grow.samples.push_back({s.rover.x, s.rover.z});
    if (s.grow.lifeless()) s.grow.packs = grow_packs_most;
}
// The water comes slowly, and a rover that stands in low ground drives up to the shore by itself. True when it did.
inline bool new_rover_ashore(const NewPlace& p, WorldRover& r) {
    const auto reach = new_reach(p.ground); const auto cell = [](double v) { return static_cast<int>(std::lround(v / new_reach_cell_m)); };
    const int i = cell(r.x), j = cell(r.z);
    if (std::abs(i) <= new_reach_half && std::abs(j) <= new_reach_half && reach.can[NewReach::at(i, j)]) return false;
    double least = 1e18; const double x = r.x, z = r.z;
    for (const auto& [a, b] : reach.cells) if (const double u = a * new_reach_cell_m, v = b * new_reach_cell_m, d = std::hypot(u - x, v - z); d < least && std::hypot(u, v) > 8.0) {
        bool clear = true; for (const auto& t : p.sights) clear = clear && std::hypot(t.x - u, t.z - v) > new_sight_stem_m(t) + 1.5;
        for (const auto& t : new_stones(p.ground, u - 3.0, v - 3.0, u + 3.0, v + 3.0)) clear = clear && (t.size < 0.45 || std::hypot(t.x - u, t.z - v) > 0.8 * t.size + 0.9);
        if (clear) { least = d; r.x = u; r.z = v; }
    }
    r.mps = 0.0;
    return least < 1e18;
}
// What grows goes on growing wherever the player is, and mills go on milling. True when the rover the player is with had to leave low ground.
inline bool new_worlds_grow_v1(NewWorlds& w, double t_s) {
    if (!w.any()) return false;
    bool moved = false;
    const auto now = grow_step_at(t_s);
    for (std::size_t i = 0; i < w.worlds.size(); ++i) {
        auto& x = w.worlds[i];
        // All of one place up to a minute. Minute by minute together, because the land feeds the sea.
        const auto places = [&](std::int64_t to) {
            for (std::size_t k = 0; k < new_site_count; ++k) {
                auto& s = x.sites[k];
                if (!(s.grow.any() && s.grow.step < to) && !(s.sea.any() && s.sea.step < to)) continue;
                const auto p = new_place_now(w, i, k);
                while ((s.grow.any() && s.grow.step < to) || (s.sea.any() && s.sea.step < to)) {
                    if (s.grow.any() && s.grow.step < to && (!s.sea.any() || s.grow.step <= s.sea.step)) grow_minute_v1(p, k, s.grow);
                    else if (s.sea.any() && s.sea.step < to) sea_minute_v1(p, k, s.grow, s.sea);
                    else grow_minute_v1(p, k, s.grow);
                }
            }
        };
        if (x.warm.any()) for (const auto& facts = new_place(w.seed, i, 0).facts; x.warm.step < now;) { const int was = x.warm.risen; warm_minute_v1(facts, x.mills(), x.warm);
            if (was == 0 && x.warm.risen == 1) for (std::size_t k = 0; k < new_site_count; ++k)
                if (x.sites[k].down && new_lake_here(w, i, k) && new_rover_ashore(new_place_wet(w.seed, i, k), x.sites[k].rover)) moved = moved || (w.there() && w.at == static_cast<int>(i) && w.site == static_cast<int>(k));
            places(x.warm.step);
        }
        places(now);
    }
    return moved;
}
}  // namespace everward::simulation
