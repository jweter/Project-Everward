#pragma once
// Other Stars Mk I (docs/OTHER_STARS_MK1.md). Versioned gameplay balance (v1).
//
// The player watches the light of a star for the small dip of a world that passes in front of it, lets
// the dock make a sail, and crosses on light alone, asleep for centuries. Light still wins: a sail makes
// about a hundredth of its speed. A mind may let its own clock run slowly, and its machines take their
// time from it, so what takes centuries out there is an hour or two here. What lives does not wait.
// Every star keeps its own NewWorlds. The one the ship is at is the one all other rules work on.
#include <optional>
#include "everward/simulation/new_stars.hpp"
#include "everward/simulation/new_worlds.hpp"
namespace everward::simulation {
inline constexpr int star_way_version = 1;
inline constexpr double star_reach_ly = 12.0;            // how far a sail is trusted
inline constexpr std::size_t star_choice = 14;           // the nearest ones on the map
inline constexpr int star_dips_most = 3;                 // worlds seen from afar; the others have to be looked for there
inline constexpr double sail_iron_kg = 900.0;
inline constexpr int sail_parts = 6;                     // petals, each a sixth of it
inline constexpr double sail_part_kg = sail_iron_kg / sail_parts;
inline constexpr double sail_light_share = 0.01;         // of the speed of light
inline constexpr double star_iron_kgps = 0.5, star_gas_s = 1200.0, star_iron_most_kg = 400.0;   // what a stone of ice and iron gives a ship that waits beside it
inline constexpr std::size_t stars_most = 256;           // visited or watched, in one save
inline double star_years(double ly, double share = sail_light_share) { return ly / share; }
inline double star_sleep_s(double ly, double share = sail_light_share) { return (3600.0 + 300.0 * ly) * std::sqrt(sail_light_share / share); }   // a faster way, a shorter sleep
// Star Beam Mk I (docs/STAR_BEAM_MK1.md): a lens at home pushes the sail out, and brakes it on its way back.
inline constexpr int star_choice_far = 4;
inline constexpr double beam_reach_ly = 3.0;             // farther for every ring of the lens
inline double beam_sail_share(int rings) { return sail_light_share * std::pow(2.0, std::clamp(rings, 0, 4)); }
inline double star_reach(int rings) { return star_reach_ly + beam_reach_ly * rings; }

// ---- Watching the light of a star: one long look, folded at the right length until the dips lie on each other.
struct StarDip { double times{}, from{}, depth{}, wide{}; };   // how often it passed in one look; wide: share of its year
inline StarDip star_dip(const NewStar& s, int i) {
    using namespace new_detail;
    auto k = static_cast<std::uint64_t>(s.seed); astronomy::catalog_detail::absorb(k, 0x444950ULL + static_cast<std::uint64_t>(i));
    // The next one is always fainter and goes round more slowly.
    const double times = i == 0 ? between(k, 23.0, 27.5) : i == 1 ? between(k, 16.0, 21.5) : between(k, 10.5, 14.5);
    return {times, part(k), (i == 0 ? 0.0100 : i == 1 ? 0.0078 : 0.0062) * between(k, 0.92, 1.1), 0.085};
}
inline constexpr double star_times_least = 8.0, star_times_most = 28.0, star_times_near = 0.08;
inline constexpr std::size_t star_light_points = 3600;
// What is left in the light when the first n worlds are taken out of it: around 1.
inline std::vector<double> star_light(const NewStar& s, int n) {
    using namespace new_detail;
    auto k = static_cast<std::uint64_t>(s.seed); astronomy::catalog_detail::absorb(k, 0x4C49474854ULL);
    const bool one = n < std::min(s.worlds, star_dips_most); const auto d = star_dip(s, n);
    std::vector<double> out(star_light_points);
    for (std::size_t i = 0; i < out.size(); ++i) {
        const double t = (static_cast<double>(i) + 0.5) / static_cast<double>(out.size());
        double v = 1.0 + 0.0048 * (part(k) + part(k) + part(k) + part(k) - 2.0);
        if (one) { const double f = world_detail::fract(t * d.times + d.from); const double a = std::abs(f - 0.5) / (0.5 * d.wide); if (a < 1.0) v -= d.depth * std::min(1.0, 3.0 * (1.0 - a)); }
        out[i] = v;
    }
    return out;
}
// How sharply it all lies on one place when folded so, for a dip that deep: 0 nothing, 1 as good as it gets.
inline double star_sharp(const std::vector<double>& light, double times, double depth) {
    constexpr std::size_t bins = 36; std::array<double, bins> sum{}; std::array<int, bins> many{};
    for (std::size_t i = 0; i < light.size(); ++i) {
        const auto b = std::min(bins - 1, static_cast<std::size_t>(world_detail::fract((static_cast<double>(i) + 0.5) / static_cast<double>(light.size()) * times) * bins));
        sum[b] += 1.0 - light[i]; ++many[b];
    }
    double best = 0.0;
    for (std::size_t b = 0; b < bins; ++b) { const std::size_t c = (b + 1) % bins; if (const int m = many[b] + many[c]; m > 0) best = std::max(best, (sum[b] + sum[c]) / m); }
    return std::clamp((best - 0.0012) / (0.85 * depth), 0.0, 1.0);
}
inline bool star_folds(const NewStar& s, int n, double times) { return n < std::min(s.worlds, star_dips_most) && std::isfinite(times) && std::abs(times - star_dip(s, n).times) < star_times_near; }

// Folded at twice its year the dip stands there twice, as sharp as before: an old trap, and worth a word.
inline bool star_folds_twice(const NewStar& s, int n, double times) { return star_folds(s, n, 2.0 * times) || star_folds(s, n, 3.0 * times); }

// ---- What was done.
struct StarPlace {                       // a star somebody watched or went to
    astronomy::Coordinate sector{}; unsigned slot{};
    int dips{};                          // worlds found in its light
    int visits{};
    std::string name{};
    NewWorlds worlds{};                  // as it was left
    double left_year{};                  // when that was
};
struct StarWay {
    std::vector<StarPlace> stars{};      // in the order they were first watched
    int sail{};                          // petals made
    double sail_own_kg{}, sail_dock_kg{};
    std::string stage{"still"};          // still, or asleep on the way
    int at{-1}, to{-1};                  // which of the stars; -1 is ours
    double left_s{};
    double years{};                      // gone by on the way, all of them
    double trip_ly{};
    double trip_share{};                 // of the speed of light: what the sail had when it left
    double stone_kg{};                   // iron that stones at other stars gave
    NewWorlds ours{};                    // the worlds of our own sun, while the ship is not there
    double ours_left_year{};
    [[nodiscard]] bool asleep() const { return stage == "asleep"; }
    [[nodiscard]] bool home() const { return at < 0 && !asleep(); }
    [[nodiscard]] bool sail_done() const { return sail >= sail_parts; }
    [[nodiscard]] bool any() const { return !stars.empty() || sail > 0; }
    [[nodiscard]] int been() const { int n = 0; for (const auto& s : stars) n += int(s.visits > 0); return n; }
    // What lies in places the ship is not at was paid for all the same.
    [[nodiscard]] double own_kg() const { double v = sail_own_kg - stone_kg + ours.paid_own_kg; for (const auto& s : stars) v += s.worlds.paid_own_kg; return v; }
    [[nodiscard]] double dock_kg() const { return sail_dock_kg + ours.paid_dock_kg; }
};
// All the stars of a game follow from what settled the worlds of its own sun.
inline std::int64_t star_universe(const StarWay& w, const NewWorlds& now) { return w.home() ? now.seed : w.ours.seed; }
inline std::optional<NewStar> star_of(std::int64_t universe, const astronomy::Coordinate& sector, unsigned slot) {
    for (auto& s : new_stars_in(universe, sector)) if (s.slot == slot) return std::move(s);
    return std::nullopt;
}
inline std::optional<NewStar> star_of(std::int64_t universe, const StarWay& w, int i) {
    if (i < 0 || i >= static_cast<int>(w.stars.size())) return std::nullopt;
    const auto& p = w.stars[static_cast<std::size_t>(i)];
    return star_of(universe, p.sector, p.slot);
}
inline std::array<double, 3> star_at(std::int64_t universe, const StarWay& w, int i) { const auto s = star_of(universe, w, i); return s ? std::array<double, 3>{s->x, s->y, s->z} : std::array<double, 3>{}; }
inline double star_gap_ly(std::int64_t universe, const StarWay& w, int a, int b) { const auto p = star_at(universe, w, a), q = star_at(universe, w, b); return std::hypot(p[0] - q[0], p[1] - q[1], p[2] - q[2]); }
inline int star_index(const StarWay& w, const astronomy::Coordinate& sector, unsigned slot) {
    for (std::size_t i = 0; i < w.stars.size(); ++i) if (w.stars[i].sector == sector && w.stars[i].slot == slot) return static_cast<int>(i);
    return -1;
}
// The stars to choose from here. One without worlds is shown too: nobody knows that yet.
inline std::vector<NewStar> star_choices(std::int64_t universe, const StarWay& w, int rings = 0) {
    const auto here = star_at(universe, w, w.at); std::vector<NewStar> out; std::array<int, 4> shells{};
    for (auto& s : new_stars_near(universe, here[0], here[1], here[2], star_reach(rings))) {
        if (w.at >= 0 && star_index(w, s.sector, s.slot) == w.at) continue;
        // The nearest as ever, and a few out of every shell that a ring of the lens opened.
        if (const auto d = std::hypot(s.x - here[0], s.y - here[1], s.z - here[2]); d > star_reach_ly) {
            const auto shell = std::min(shells.size() - 1, static_cast<std::size_t>((d - star_reach_ly) / beam_reach_ly));
            if (shells[shell]++ >= star_choice_far) continue;
        } else if (out.size() >= star_choice) continue;
        out.push_back(std::move(s));
    }
    return out;
}

// A world that is left alone for centuries grows all that time, as far as its clock reaches back.
inline void star_years_pass(NewWorlds& w, double years) {
    const auto minutes = static_cast<std::int64_t>(std::min(1500.0, 2.0 * std::max(0.0, years)));
    for (auto& x : w.worlds) if (x.warm.any()) x.warm.step -= std::min(minutes, x.warm.step - 1);
    for (auto& x : w.worlds) for (auto& s : x.sites) {
        std::int64_t back = minutes;
        if (s.grow.any()) back = std::min(back, s.grow.sown() ? s.grow.began : s.grow.step);
        if (s.sea.any()) back = std::min(back, s.sea.sown() ? s.sea.began : s.sea.step);
        if (s.grow.any()) { s.grow.step -= back; if (s.grow.sown()) s.grow.began -= back; s.grow.sick_step = std::max<std::int64_t>(0, s.grow.sick_step - back); }
        if (s.sea.any()) { s.sea.step -= back; if (s.sea.sown()) s.sea.began -= back; }
    }
}
inline void star_leave(StarWay& w, NewWorlds& now, int to, double ly, double share = sail_light_share) {
    (w.at < 0 ? w.ours : w.stars[static_cast<std::size_t>(w.at)].worlds) = std::move(now);
    (w.at < 0 ? w.ours_left_year : w.stars[static_cast<std::size_t>(w.at)].left_year) = w.years;
    now = {};
    w.stage = "asleep"; w.to = to; w.trip_ly = ly; w.trip_share = share; w.left_s = star_sleep_s(ly, share);
}
inline void star_way_step_v1(std::int64_t universe, StarWay& w, NewWorlds& now, double dt) {
    if (!w.asleep()) return;
    w.left_s = std::max(0.0, w.left_s - dt);
    if (w.left_s > 0.0) return;
    w.years += star_years(w.trip_ly, w.trip_share);
    w.at = w.to; w.to = -1; w.stage = "still"; w.trip_ly = w.trip_share = 0.0;
    if (w.at < 0) { now = std::move(w.ours); w.ours = {}; star_years_pass(now, w.years - w.ours_left_year); return; }
    auto& p = w.stars[static_cast<std::size_t>(w.at)];
    now = std::move(p.worlds); p.worlds = {};
    star_years_pass(now, w.years - p.left_year);
    if (p.visits++ == 0) { now = {}; if (const auto s = star_of(universe, w, w.at)) now.seed = s->seed; }
    now.found = std::max(now.found, p.dips);   // what was seen from afar is on the chart already
}

// Other Peoples Mk I: whoever answered is shown the way to a star nobody has watched yet, the nearest
// one with worlds. It is on the map then, with one world, as if it had been found in its light.
inline void kin_points(std::int64_t universe, StarWay& w, NewWorlds& now) {
    if (w.at < 0 || w.asleep() || !now.kin.answered || now.kin.star != -1 || w.stars.size() >= stars_most) return;
    int known = -1;      // where all near ones were watched already: the nearest the ship has not been to
    for (const auto& s : star_choices(universe, w)) if (s.worlds > 0) {
        const int i = star_index(w, s.sector, s.slot);
        if (i < 0) { w.stars.push_back({s.sector, s.slot, 1, 0, {}, {}, 0.0}); now.kin.star = static_cast<int>(w.stars.size()) - 1; return; }
        if (known < 0 && w.stars[static_cast<std::size_t>(i)].visits == 0 && w.stars[static_cast<std::size_t>(i)].dips > 0) known = i;
    }
    now.kin.star = known;
}
inline bool star_way_valid(const StarWay& w, const NewWorlds& now) {
    const auto universe = star_universe(w, now);
    if (w.any() && universe < 1) return false;
    const auto within = [](double v, double most) { return std::isfinite(v) && v >= 0.0 && v <= most; };
    const int many = static_cast<int>(w.stars.size());
    if (w.stars.size() > stars_most || w.sail < 0 || w.sail > sail_parts || (!w.asleep() && w.stage != "still")) return false;
    if (w.at < -1 || w.at >= many || w.to < -1 || w.to >= many || (w.asleep() ? w.to == w.at || !w.sail_done() : w.to != -1)) return false;
    if (!within(w.sail_own_kg, 1e6) || !within(w.sail_dock_kg, 1e6) || std::abs(w.sail_own_kg + w.sail_dock_kg - sail_part_kg * w.sail) > 1e-6) return false;
    if (!within(w.years, 1e9) || !within(w.stone_kg, 1e9) || !within(w.ours_left_year, w.years)) return false;
    if (w.asleep()) {
        const double ly = star_gap_ly(universe, w, w.at, w.to);
        if (std::abs(ly - w.trip_ly) > 1e-6 || !(w.left_s > 0.0) || now.any()) return false;
        if (!std::isfinite(w.trip_share) || w.trip_share < sail_light_share || w.trip_share >= 1.0 || !within(w.left_s, star_sleep_s(ly, w.trip_share))) return false;   // light still wins
    } else if (w.left_s != 0.0 || w.trip_ly != 0.0 || w.trip_share != 0.0) return false;
    if (w.at >= 0 && w.stars[static_cast<std::size_t>(w.at)].visits < 1) return false;
    // Ours is put away exactly while the ship is somewhere else, and nobody leaves without having looked for worlds here.
    if (w.home() ? w.ours.any() || !new_sun_of(now.seed).ours : !w.ours.any() || !new_sun_of(w.ours.seed).ours || !w.ours.home() || !new_worlds_valid(w.ours)) return false;
    bool been = false;
    for (int i = 0; i < many; ++i) {
        const auto& p = w.stars[static_cast<std::size_t>(i)];
        const auto s = star_of(universe, w, i);
        if (!s || star_index(w, p.sector, p.slot) != i || p.visits < 0 || p.visits > 100000 || p.dips < 0 || p.dips > std::min(s->worlds, star_dips_most) || p.dips + p.visits < 1) return false;
        if (!p.name.empty() && (p.visits < 1 || !world_name_ok(p.name))) return false;
        if (!within(p.left_year, w.years)) return false;
        been = been || p.visits > 0;
        const bool here = i == w.at && !w.asleep();
        const auto& its = here ? now : p.worlds;
        if (here && p.worlds.any()) return false;
        if (p.visits > 0 ? its.seed != s->seed || its.found < p.dips : its.any()) return false;
        if (!here && (!its.home() || !new_worlds_valid(its))) return false;
        if (its.paid_dock_kg != 0.0) return false;   // there is no dock out there
        if (const int k = its.kin.star; k != -1 && (k == i || k >= many || w.stars[static_cast<std::size_t>(k)].dips < 1)) return false;
    }
    return !been || (w.sail_done() && w.years > 0.0);
}
}  // namespace everward::simulation
