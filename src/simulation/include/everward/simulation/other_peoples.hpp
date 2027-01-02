#pragma once
// Other Peoples Mk I (docs/OTHER_PEOPLES_MK1.md). Versioned gameplay balance (v1).
//
// Round every other star one world once had a people of its own. Nobody made them by hand: first
// comes the world, then a body that can live there, then how that body speaks and counts, then how
// it builds. All of it follows from the seed of the star, and a save keeps only what the player did.
//
// What they left sleeps, and wakes for whoever greets it in their own way. Nothing says which way
// that is. It can be read from their likeness, and from what the air of their world can carry.
#include "everward/simulation/lost_colonies.hpp"

namespace everward::simulation {
inline constexpr int kin_version = 1;
enum KinBody { kin_low, kin_tall, kin_coiled, kin_hung, kin_body_count };     // many legs; few long ones; none, in a shell; none, under a bag of light gas
enum KinWay { kin_knock, kin_light, kin_hum, kin_way_count };
enum KinBuild { kin_laid, kin_spun, kin_cast, kin_shell, kin_build_count };   // stone on stone; masts and threads; poured glass; chamber after chamber
enum KinTale { kin_tale_sky, kin_tale_few, kin_tale_water, kin_tale_cold, kin_tale_deep, kin_tale_count };   // what their pictures show last
enum KinRow { kin_row_steps, kin_row_double, kin_row_more, kin_row_count };   // always as much more; twice as many; one more each time
inline constexpr std::array<const char*, kin_body_count> kin_body_ids{{"low", "tall", "coiled", "hung"}};
inline constexpr std::array<const char*, kin_way_count> kin_way_ids{{"knock", "light", "hum"}};
inline constexpr std::array<const char*, kin_build_count> kin_build_ids{{"laid", "spun", "cast", "shell"}};
inline constexpr std::array<const char*, kin_tale_count> kin_tale_ids{{"sky", "few", "water", "cold", "deep"}};
inline constexpr std::array<const char*, kin_row_count> kin_row_ids{{"steps", "double", "more"}};
inline constexpr double kin_hum_bar = 0.3;        // thinner air does not carry a voice
inline constexpr double kin_quiet_s = 6.0;        // so long it stays still after the wrong greeting
inline constexpr std::size_t kin_numbers = 4, kin_looks = 3;
inline constexpr std::array<const char*, kin_looks> kin_look_ids{{"house", "likeness", "marks"}};
inline constexpr std::array<double, kin_looks> kin_see_m{{52.0, 16.0, 14.0}};

struct Kin {
    int body{}, arms{}, legs{}, way{}, build{}, tale{}, row_kind{};
    double tall_m{}, gravity_g{}, air_bar{}, light{};    // of one of them, and what made them so
    std::array<int, kin_numbers> row{}; int gap{};
    int likeness{}, marks{}, caller{};                   // which of the three ends is which
    ColonyPlace at{};
    [[nodiscard]] int answer() const { return row[static_cast<std::size_t>(gap)]; }
    [[nodiscard]] bool any() const { return at.world >= 0; }
};

// World, body, voice, building: each from the one before.
inline Kin kin_of(const NewWorldFacts& w, std::uint64_t s) {
    using namespace new_detail;
    Kin k; k.gravity_g = w.gravity / 9.81; k.air_bar = w.air_bar; k.light = w.light;
    const double g = k.gravity_g;
    k.body = w.air_bar > 1.0 && g < 0.25 ? kin_hung : w.sea() && draw(s, 0, 2) > 0 ? kin_coiled : g >= 0.36 ? kin_low : kin_tall;
    // Where things are heavy, a body lies low on many legs. Where they are light, a few long ones will do.
    switch (k.body) {
        case kin_low: k.legs = g > 0.6 ? 8 : draw(s, 0, 1) ? 6 : 5; k.arms = 2 + static_cast<int>(draw(s, 0, 1)); k.tall_m = std::clamp(0.62 / std::sqrt(g), 0.5, 1.2); break;
        case kin_tall: k.legs = 3 + static_cast<int>(draw(s, 0, 1)); k.arms = 2 + static_cast<int>(draw(s, 0, 2)); k.tall_m = std::clamp(1.05 / std::sqrt(g), 1.8, 4.2); break;
        case kin_coiled: k.arms = 4 + static_cast<int>(draw(s, 0, 2)); k.tall_m = between(s, 1.1, 1.7); break;
        default: k.arms = 3 + static_cast<int>(draw(s, 0, 2)); k.tall_m = between(s, 2.6, 3.4); break;
    }
    // A voice needs air and a flash needs clear air. A knock always gets through the ground.
    std::array<int, kin_way_count> ways{}; unsigned n = 0;
    if (k.body != kin_hung) ways[n++] = kin_knock;
    if (w.kind != new_haze) ways[n++] = kin_light;
    if (w.air_bar >= kin_hum_bar) { if (w.air_bar >= 1.0) n = k.body == kin_hung ? 0 : 1; ways[n++] = kin_hum; }
    k.way = ways[draw(s, 0, n - 1)];
    k.build = k.body == kin_coiled ? kin_shell : w.mean_c > 45.0 ? kin_cast : k.body == kin_low ? kin_laid : kin_spun;
    std::array<int, kin_tale_count> tales{{kin_tale_sky, kin_tale_few}}; n = 2;
    if (w.sea()) tales[n++] = kin_tale_water;
    if (w.mean_c < 0.0) tales[n++] = kin_tale_cold;
    if (!w.sea()) tales[n++] = kin_tale_deep;
    k.tale = tales[draw(s, 0, n - 1)];
    // They count by their arms. With two or three that makes steps; with more, the numbers would be too large to knock.
    k.row_kind = k.arms <= 3 && draw(s, 0, 1) ? kin_row_steps : draw(s, 0, 1) ? kin_row_double : kin_row_more;
    const int first = k.row_kind == kin_row_steps ? 1 + static_cast<int>(draw(s, 0, 1)) : 1;
    for (int i = 0, v = first; i < static_cast<int>(kin_numbers); ++i) { k.row[static_cast<std::size_t>(i)] = v; v += k.row_kind == kin_row_steps ? k.arms : k.row_kind == kin_row_double ? v : i + 1; }
    // Left out is one that the others give away. After 1 and 2 nobody can know if 3 or 4 comes.
    k.gap = k.row_kind == kin_row_more ? 2 : 1 + static_cast<int>(draw(s, 0, 1));
    const auto turn = static_cast<int>(draw(s, 0, 2)), swap = static_cast<int>(draw(s, 0, 1));
    k.caller = turn; k.likeness = (turn + 1 + swap) % 3; k.marks = (turn + 2 - swap) % 3;
    return k;
}
inline Kin kin_make(std::int64_t seed) {
    using namespace new_detail;
    Kin best;
    const auto sun = new_sun_of(seed);
    if (seed <= 0 || sun.ours || sun.worlds < 1) return best;
    auto s = key(seed, 98, 60);
    const int many = std::min(6, std::min(static_cast<int>(new_world_count), sun.worlds)), from = static_cast<int>(draw(s, 0, static_cast<unsigned>(many - 1)));
    double least = 1e18;
    for (int n = 0; n < many && least >= 130.0; ++n) {       // one of the first six, and the next only where there is no good ground
        const int world = (from + n) % many;
        auto q = key(seed, static_cast<std::uint64_t>(world), 61);
        ColonyPlace c; c.world = world;
        const int site = static_cast<int>(draw(q, 0, new_site_count - 1));
        const double way = between(q, 0.0, 2.0 * world_detail::pi), far = between(q, 200.0, 290.0), turn = between(q, 0.0, 2.0 * world_detail::pi);
        const double off = colony_ground(seed, c, site, way, far, turn, 130.0, 1.5);
        if (c.site < 0 || off >= least) continue;
        least = off; best = kin_of(new_place(seed, static_cast<std::size_t>(world), static_cast<std::size_t>(c.site)).facts, key(seed, static_cast<std::uint64_t>(world), 62)); best.at = std::move(c);
    }
    if (!best.any()) return best;
    auto& c = best.at;
    const int parts = best.arms;                             // as many round the middle as they have arms
    const auto stem = [&](double r, double a, double wide) { const auto q = colony_at(c, r * std::cos(a), r * std::sin(a)); c.stems.push_back({q[0], q[1], wide}); };
    c.stems.push_back({c.x, c.z, best.build == kin_spun ? 1.2 : best.build == kin_cast ? 2.4 : 4.3});
    for (int i = 0; i < parts; ++i) {
        const double a = 2.0 * world_detail::pi * i / parts;
        if (best.build == kin_shell) stem(5.6 + 0.35 * i, a, 2.0 + 0.18 * i); else stem(best.build == kin_spun ? 8.5 : 7.6, a, best.build == kin_laid ? 2.3 : best.build == kin_cast ? 1.7 : 0.7);
    }
    for (const auto& e : c.ends) c.stems.push_back({e[0], e[1], 1.1});
    return best;
}
inline const Kin& kin_at(std::int64_t seed) {
    static std::mutex lock; static std::map<std::int64_t, Kin> known;
    const std::lock_guard<std::mutex> held(lock);
    auto it = known.find(seed);
    if (it == known.end()) it = known.emplace(seed, kin_make(seed)).first;
    return it->second;
}

// ---- What was done there.
struct KinState {
    std::array<double, kin_looks> look_s{};
    int greeted{};                       // greetings it took; 0 while it sleeps
    int wrong{};                         // greetings that were not theirs, so far
    bool answered{};
    int star{-1};                        // the star they point to, as the map of stars counts them
    [[nodiscard]] bool seen(std::size_t i) const { return look_s[i] >= colony_look_s; }
    [[nodiscard]] bool any() const { for (const double v : look_s) if (v > 0.0) return true; return greeted != 0 || wrong != 0 || answered || star != -1; }
    [[nodiscard]] bool read_right() const { return greeted == 1; }        // known from what they left, and not found by trying
};
inline bool kin_valid(const KinState& s) {
    for (const double v : s.look_s) if (!std::isfinite(v) || v < 0.0 || v > colony_look_s) return false;
    if (s.wrong < 0 || s.wrong > 1000 || s.greeted < 0 || (s.greeted > 0 && s.greeted != s.wrong + 1)) return false;
    return (!s.answered || s.greeted > 0) && s.star >= -1 && (s.star == -1 || s.answered);
}

// What goes on this moment. Not saved.
struct KinNow { int look{-1}; bool near{}; double play_s{}, tap_s{}, quiet_s{}; int taps{}, tries{}, last{}; };
enum KinHeard { kin_nothing, kin_yes, kin_not_so, kin_no_air, kin_quiet };
inline std::array<double, 2> kin_spot(const Kin& k, std::size_t look) {
    if (look == 0) return {k.at.x, k.at.z};
    return k.at.ends[static_cast<std::size_t>(look == 1 ? k.likeness : k.marks)];
}
inline void kin_step_v1(const Kin& k, KinState& s, KinNow& n, const NewGround& g, const WorldRover& r, double still_s, const WorldEye& eye, double dt) {
    n.look = -1; n.quiet_s = std::max(0.0, n.quiet_s - dt);
    if (!eye.on_ground || !eye.watching) { n.near = false; n.taps = 0; n.play_s = 0.0; return; }
    for (std::size_t i = kin_looks; i-- > 0 && n.look < 0;) {
        const auto q = kin_spot(k, i);
        if (colony_in_eye(g, r, eye, q[0], q[1], i ? 1.1 : 2.5, i ? 1.3 : 7.0, kin_see_m[i])) n.look = static_cast<int>(i);
    }
    if (n.look >= 0 && std::abs(r.mps) < 1.0) { auto& l = s.look_s[static_cast<std::size_t>(n.look)]; l = std::min(colony_look_s, l + dt); }
    const auto& e = k.at.ends[static_cast<std::size_t>(k.caller)];
    const bool was = n.near;
    n.near = std::hypot(e[0] - r.x, e[1] - r.z) < colony_near_m && still_s >= 0.8;
    if (!n.near) { n.taps = 0; n.play_s = 0.0; return; }
    if (!was) n.tries = n.last = 0;
    if (s.greeted == 0 || s.answered) { n.play_s = 0.0; return; }
    if (n.taps == 0) { n.play_s += dt; return; }
    n.tap_s += dt;
    if (n.tap_s < colony_told_s) return;
    n.last = n.taps; n.taps = 0; n.play_s = 0.0;
    if (n.last == k.answer()) s.answered = true; else ++n.tries;
}
// One knock, one flash or one low note: a greeting while it sleeps, and a number once it is awake.
inline KinHeard kin_call(const Kin& k, KinState& s, KinNow& n, int way) {
    if (!n.near || s.answered || way < 0 || way >= kin_way_count) return kin_nothing;
    if (way == kin_hum && k.air_bar < kin_hum_bar) return kin_no_air;
    if (n.quiet_s > 0.0) return kin_quiet;
    if (way != k.way) { if (s.greeted == 0) { s.wrong = std::min(999, s.wrong + 1); n.quiet_s = kin_quiet_s; } return kin_not_so; }
    if (s.greeted == 0) { s.greeted = s.wrong + 1; n.play_s = 0.0; n.taps = 0; return kin_yes; }
    if (n.taps >= colony_most) return kin_nothing;
    ++n.taps; n.tap_s = 0.0;
    return kin_yes;
}
}  // namespace everward::simulation
