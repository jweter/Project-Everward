#pragma once
// Lost Colonies Mk I (docs/LOST_COLONIES_MK1.md). Versioned gameplay balance (v1).
//
// Each of the two peoples once lived on a world that goes round our sun: the Veyrith on a rust
// world, the Aethren on one of ice. Where it stands follows from the seed of the worlds, out of the
// way of everything else on them. Three things run out from each house, and one of the three is
// still alive. It says a row of numbers with one left out, and whoever says that one wakes the house.
#include "everward/simulation/civilizations.hpp"
#include "everward/simulation/living_world.hpp"
#include "everward/simulation/new_ground.hpp"

namespace everward::simulation {
inline constexpr std::size_t colony_count = species_v1.size(), colony_ends = 3, colony_looks = 2, colony_row = 3;
inline constexpr double colony_look_s = 6.0, colony_hear_s = 3.0, colony_near_m = 5.0;
inline constexpr std::array<double, colony_looks> colony_see_m{{48.0, 15.0}};    // the house, and what of the others is in it
inline constexpr std::array<std::string_view, colony_looks> colony_look_ids{{"house", "guest"}};
inline constexpr double colony_beat_s = 0.42, colony_pause_s = 1.5, colony_gap_s = 3.4, colony_rest_s = 3.0;
inline constexpr double colony_told_s = 1.5;      // so long after the last knock the answer counts as said
inline constexpr int colony_most = 12;            // knocks in one answer

struct ColonyStem { double x{}, z{}, wide{}; };   // what a wheel cannot go through
struct ColonyPlace {
    int world{-1}, site{-1};
    double x{}, z{}, y{}, turn{};
    std::array<std::array<double, 2>, colony_ends> ends{};
    std::array<double, 2> guest{};
    int alive{};                                  // which of the ends
    std::array<int, colony_row> row{};            // what it says
    int gap{};                                    // which of them it leaves out
    std::vector<ColonyStem> stems{};
    [[nodiscard]] int answer() const { return row[static_cast<std::size_t>(gap)]; }
};
// From the middle of a house, along it and across it.
inline std::array<double, 2> colony_at(const ColonyPlace& c, double along, double across) {
    return {c.x + along * std::cos(c.turn) + across * std::sin(c.turn), c.z - along * std::sin(c.turn) + across * std::cos(c.turn)};
}
inline constexpr std::array<int, colony_count> colony_kinds{{new_rust, new_ice}};

// Looks for the ground a house can stand on, on world c.world: near the way and the distance asked
// for, flat, out of the way of what is there, and with its three ends in reach of a rover. Says how
// far from the wish it had to go; the smaller, the better. Below 130 the road to it is straight.
inline double colony_ground(std::int64_t seed, ColonyPlace& c, int from, double way, double want_r, double turn, double enough = 260.0, double stride = 5.0) {
    using namespace world_detail;
    // The flattest ground near where it should be. Of three places one always has enough of it.
    double least = 1e18;
    for (std::size_t n = 0; n < new_site_count; ++n) {
        const auto site = (static_cast<std::size_t>(from) + n) % new_site_count;
        const auto& p = new_place(seed, static_cast<std::size_t>(c.world), site);
        const auto reach = new_reach(p.ground);
        const auto can = [&](double x, double z) {
            const int i = static_cast<int>(std::lround(x / new_reach_cell_m)), j = static_cast<int>(std::lround(z / new_reach_cell_m));
            return std::abs(i) <= new_reach_half && std::abs(j) <= new_reach_half && reach.can[NewReach::at(i, j)] != 0;
        };
        for (const auto& [i, j] : reach.cells) {
            ColonyPlace t; t.x = i * new_reach_cell_m; t.z = j * new_reach_cell_m; t.turn = turn;
            const double r = std::hypot(t.x, t.z);
            const double astray = std::hypot(t.x - want_r * std::cos(way), t.z - want_r * std::sin(way));
            if (r < 150.0 || r > 400.0 || astray >= least) continue;
            bool good = true;
            for (const auto& q : p.sights) good = good && std::hypot(q.x - t.x, q.z - t.z) > 45.0;
            const double here = new_height(p.ground, t.x, t.z);
            double rough = 0.0;
            for (int a = 0; good && a < 8; ++a) for (const double far : {6.0, 12.0}) {
                const double x = t.x + far * std::cos(a * pi / 4.0), z = t.z + far * std::sin(a * pi / 4.0);
                good = good && can(x, z); rough = std::max(rough, std::abs(new_height(p.ground, x, z) - here) / far);
            }
            for (std::size_t e = 0; good && e < colony_ends; ++e) {
                const double a = turn + pi / 3.0 + 2.0 * pi * static_cast<double>(e) / 3.0, far = 21.0 + 3.0 * static_cast<double>(e);
                t.ends[e] = {t.x + far * std::cos(a), t.z - far * std::sin(a)};
                good = can(t.ends[e][0], t.ends[e][1]);
                for (const auto& q : p.sights) good = good && std::hypot(q.x - t.ends[e][0], q.z - t.ends[e][1]) > 16.0;
            }
            if (!good) continue;
            double off = astray + 2600.0 * std::max(0.0, rough - 0.05);
            if (off >= least) continue;
            // And a straight road to it from the lander, as good as there is one.
            for (double q = 14.0; off < least && q < r; q += stride) {
                const double x = t.x * q / r, z = t.z * q / r;
                if (new_slope(p.ground, x, z) > 0.8 * new_steep || !new_can_be(p.ground, x, z)) off += 130.0;
                for (const auto& s2 : p.sights) if (std::hypot(s2.x - x, s2.z - z) < 1.5 + new_sight_stem_m(s2)) off += 130.0;
            }
            if (off >= least) continue;
            least = off; c.x = t.x; c.z = t.z; c.ends = t.ends; c.site = static_cast<int>(site); c.y = here;
        }
        if (least < enough) break;
    }
    c.turn = turn;
    return least;
}

inline ColonyPlace colony_make(std::int64_t seed, std::size_t people) {
    using namespace world_detail;
    ColonyPlace c;
    for (std::size_t i = 0; i < new_world_count && c.world < 0; ++i) if (new_detail::kind_of(seed, i) == colony_kinds[people]) c.world = static_cast<int>(i);
    auto s = new_detail::key(seed, static_cast<std::uint64_t>(c.world), 40 + people);
    const int from = static_cast<int>(new_detail::draw(s, 0, new_site_count - 1));
    const double way = new_detail::between(s, 0.0, 2.0 * pi), want_r = new_detail::between(s, 210.0, 300.0), turn = new_detail::between(s, 0.0, 2.0 * pi);
    colony_ground(seed, c, from, way, want_r, turn);
    c.alive = static_cast<int>(new_detail::draw(s, 0, colony_ends - 1));
    const int step = species_v1[people].count_base, first = 1 + static_cast<int>(new_detail::draw(s, 0, 1));
    for (std::size_t k = 0; k < colony_row; ++k) c.row[k] = first + step * static_cast<int>(k);
    c.gap = people == 0 ? 1 + static_cast<int>(new_detail::draw(s, 0, 1)) : 1;
    if (people == 0) {           // five pairs of ribs; of the last pair only the stumps stand
        for (int i = 0; i < 5; ++i) for (const double side : {-1.0, 1.0}) { const auto q = colony_at(c, 4.0 * (i - 2), side * (5.4 - 0.25 * std::abs(i - 2))); c.stems.push_back({q[0], q[1], 0.7}); }
        c.guest = colony_at(c, 4.0, 0.0);
    } else {                     // four bows round a garden of small seats
        for (int i = 0; i < 4; ++i) { const double a = pi / 4.0 + i * pi / 2.0; const auto q = colony_at(c, 8.5 * std::cos(a), 8.5 * std::sin(a)); c.stems.push_back({q[0], q[1], 1.0}); }
        c.stems.push_back({c.x, c.z, 2.6});
        c.guest = colony_at(c, 5.2 * std::cos(pi / 4.0), 5.2 * std::sin(pi / 4.0));
    }
    c.stems.push_back({c.guest[0], c.guest[1], 0.9});
    for (const auto& e : c.ends) c.stems.push_back({e[0], e[1], 0.9});
    return c;
}
inline const ColonyPlace& colony_place(std::int64_t seed, std::size_t people) {
    static std::mutex lock; static std::map<std::pair<std::int64_t, std::size_t>, ColonyPlace> known;
    const std::lock_guard<std::mutex> held(lock);
    auto it = known.find({seed, people});
    if (it == known.end()) it = known.emplace(std::pair{seed, people}, colony_make(seed, people)).first;
    return it->second;
}
// Whose house stands at a landing place, or -1. The worlds are asked first: it costs nothing.
inline int colony_people(std::int64_t seed, int world, int site) {
    if (seed <= 0 || world < 0 || site < 0) return -1;
    for (std::size_t p = 0; p < colony_count; ++p) if (new_detail::kind_of(seed, static_cast<std::size_t>(world)) == colony_kinds[p])
        if (const auto& c = colony_place(seed, p); c.world == world && c.site == site) return static_cast<int>(p);
    return -1;
}

// ---- What was done there.
struct ColonyState {
    std::array<double, colony_looks> look_s{};
    std::array<double, colony_ends> hear_s{};
    bool answered{};
    [[nodiscard]] bool seen(std::size_t i) const { return look_s[i] >= colony_look_s; }
    [[nodiscard]] bool heard(std::size_t e) const { return hear_s[e] >= colony_hear_s; }
    [[nodiscard]] bool any() const { for (const double v : look_s) if (v > 0.0) return true; for (const double v : hear_s) if (v > 0.0) return true; return answered; }
    [[nodiscard]] bool all() const { return answered && seen(0) && seen(1); }
};
inline bool colony_valid(const ColonyState& s, const ColonyPlace& c) {
    for (const double v : s.look_s) if (!std::isfinite(v) || v < 0.0 || v > colony_look_s) return false;
    for (const double v : s.hear_s) if (!std::isfinite(v) || v < 0.0 || v > colony_hear_s) return false;
    return !s.answered || s.heard(static_cast<std::size_t>(c.alive));
}

// ---- What it says, and when. Nothing is said for the one that is left out.
struct ColonyBeat { int number{-1}, beat{}; bool on{}; };     // which of the row, how many of it so far, and whether it sounds now
template <class Row> double row_round_s(const Row& row, int gap) {
    double t = colony_rest_s;
    for (std::size_t k = 0; k < row.size(); ++k) t += static_cast<int>(k) == gap ? colony_gap_s : row[k] * colony_beat_s + colony_pause_s;
    return t;
}
template <class Row> ColonyBeat row_beat(const Row& row, int gap, double play_s) {
    double t = std::fmod(std::max(0.0, play_s), row_round_s(row, gap));
    for (std::size_t k = 0; k < row.size(); ++k) {
        const int n = static_cast<int>(k);
        if (n == gap) { if (t < colony_gap_s) return {n, 0, false}; t -= colony_gap_s; continue; }
        const double all = row[k] * colony_beat_s;
        if (t < all) { const int b = static_cast<int>(t / colony_beat_s); return {n, b + 1, t - b * colony_beat_s < 0.4 * colony_beat_s}; }
        if (t < all + colony_pause_s) return {n, row[k], false};
        t -= all + colony_pause_s;
    }
    return {};
}
inline double colony_round_s(const ColonyPlace& c) { return row_round_s(c.row, c.gap); }
inline ColonyBeat colony_beat(const ColonyPlace& c, double play_s) { return row_beat(c.row, c.gap, play_s); }

// What goes on this moment. Not saved.
struct ColonyNow { int look{-1}, end{-1}; double play_s{}, tap_s{}; int taps{}, tries{}, last{}; bool talking{}; };

inline int colony_end_near(const ColonyPlace& c, double x, double z) {
    for (std::size_t e = 0; e < colony_ends; ++e) if (std::hypot(c.ends[e][0] - x, c.ends[e][1] - z) < colony_near_m) return static_cast<int>(e);
    return -1;
}
// Is what stands there, so high and so wide, in the middle of the picture?
inline bool colony_in_eye(const NewGround& g, const WorldRover& r, const WorldEye& eye, double x, double z, double high, double wide, double far) {
    const double dx = x - r.x, dz = z - r.z, d = std::hypot(dx, dz);
    if (d > far * std::sqrt(eye.zoom)) return false;
    const double dy = new_height(g, x, z) + high - new_height(g, r.x, r.z) - world_eye_m, l = std::max(0.1, std::hypot(d, dy));
    const double off = std::acos(std::clamp((dx * std::cos(eye.tip) * std::cos(eye.yaw) + dy * std::sin(eye.tip) - dz * std::cos(eye.tip) * std::sin(eye.yaw)) / l, -1.0, 1.0));
    return off < std::atan2(wide, d) + 0.10 / eye.zoom;
}
inline void colony_step_v1(const ColonyPlace& c, ColonyState& s, ColonyNow& n, const NewGround& g, const WorldRover& r, double still_s, const WorldEye& eye, double dt) {
    n.look = n.end = -1;
    if (!eye.on_ground || !eye.watching) { n.talking = false; n.taps = 0; n.play_s = 0.0; return; }
    for (std::size_t i = colony_looks; i-- > 0 && n.look < 0;) {      // the small thing first: it stands in front of the large one
        const double tx = i ? c.guest[0] : c.x, tz = i ? c.guest[1] : c.z;
        if (colony_in_eye(g, r, eye, tx, tz, i ? 1.0 : 2.5, i ? 1.2 : 6.5, colony_see_m[i]) && !(i && s.seen(i) && !s.seen(0))) n.look = static_cast<int>(i);
    }
    if (n.look >= 0 && std::abs(r.mps) < 1.0) { auto& l = s.look_s[static_cast<std::size_t>(n.look)]; l = std::min(colony_look_s, l + dt); }
    n.end = colony_end_near(c, r.x, r.z);
    const bool quiet = n.end >= 0 && still_s >= 0.8;
    if (quiet) { auto& h = s.hear_s[static_cast<std::size_t>(n.end)]; h = std::min(colony_hear_s, h + dt); }
    const bool was = n.talking;
    n.talking = quiet && n.end == c.alive && s.heard(static_cast<std::size_t>(n.end));
    if (!n.talking) { n.taps = 0; n.play_s = 0.0; return; }
    if (!was) { n.tries = n.last = 0; }
    if (n.taps == 0) { n.play_s += dt; return; }
    n.tap_s += dt;
    if (n.tap_s < colony_told_s) return;
    n.last = n.taps; n.taps = 0; n.play_s = 0.0;
    if (n.last == c.answer()) s.answered = true; else ++n.tries;
}
// One knock, or one flash.
inline bool colony_tap(const ColonyState& s, ColonyNow& n) {
    if (!n.talking || s.answered || n.taps >= colony_most) return false;
    ++n.taps; n.tap_s = 0.0;
    return true;
}
}  // namespace everward::simulation
