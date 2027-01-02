#pragma once
// Seas Mk I (docs/SEAS_MK1.md): bringing a dead sea to life. The same squares as on land, for those
// under water, stepped once a game minute whether or not anybody is there. Iron feeds plankton, kelp
// stands where light reaches the floor, reef grows slowly in warm shallows, and swimmers come last.
// A green shore feeds the water beside it. What is put into the water is the player's own; what
// happens then is these rules. The same save always grows the same way.
#include <algorithm>
#include <array>
#include <cmath>
#include <map>
#include <mutex>
#include <string>
#include <vector>
#include "everward/simulation/new_growth.hpp"
namespace everward::simulation {
enum SeaSeed { sea_iron, sea_plankton, sea_kelp, sea_reef, sea_swimmers, sea_seeds };   // the sixth number of a square is rot
inline constexpr std::array<const char*, sea_seeds> sea_seed_ids{{"iron", "plankton", "kelp", "reef", "swimmers"}};
inline constexpr double sea_shallow_m = 1.6, sea_kelp_m = 20.0, sea_reef_m = 14.0;       // water a diver needs; how deep the two reach
inline constexpr double sea_mps = 4.0, sea_creep_mps = 1.0, sea_turn_rps = 1.1;
inline constexpr int sea_alive = 12;                                                     // so many squares with swimmers are a living sea
inline constexpr std::array<double, sea_seeds> sea_c0{{-50.0, -1.0, 0.0, 6.0, 1.0}}, sea_c1{{-49.0, 8.0, 9.0, 14.0, 9.0}};

struct SeaDiver { bool in{}, made{}; double x{}, y{}, z{}, yaw{}, mps{}; };
struct NewSea {
    SeaDiver diver{};
    std::vector<std::array<double, 2>> samples{};
    int packs{};
    std::int64_t step{}, began{};
    std::vector<GrowCell> cells{};                  // iron, plankton, kelp, reef, swimmers, rot
    int blooms{};                                   // minutes in which some square rotted from too much at once
    [[nodiscard]] bool lifeless() const { return static_cast<int>(samples.size()) >= grow_samples; }
    [[nodiscard]] bool sown() const { return !cells.empty(); }
    [[nodiscard]] bool any() const { return diver.made; }
};
static_assert(grow_half == new_lake_half && grow_cell_m == new_lake_cell_m);
struct SeaPlace { std::array<float, grow_cells> deep{}; std::array<char, grow_cells> can{}; int squares{}; bool lake{}; };   // can: 0 no water, 1 yes, 2 too shallow
inline const SeaPlace& sea_place(const NewPlace& p, std::size_t site) {
    static std::mutex lock; static std::map<std::pair<std::string, std::size_t>, SeaPlace> known;
    const std::lock_guard<std::mutex> held(lock);
    const auto key = std::pair{p.facts.address + (p.ground.lake ? "/lake" : ""), site};
    if (const auto it = known.find(key); it != known.end()) return it->second;
    SeaPlace out; out.lake = p.ground.lake;
    if (p.ground.sea) for (int j = -grow_half; j <= grow_half; ++j) for (int i = -grow_half; i <= grow_half; ++i) {
        const double x = grow_mid(i), z = grow_mid(j), d = -new_height(p.ground, x, z); const auto at = grow_index(i, j);
        out.deep[at] = static_cast<float>(d);
        out.can[at] = std::hypot(x, z) > new_roam_m || d <= 0.0 ? 0 : d < sea_shallow_m ? 2 : 1;
        out.squares += int(out.can[at] == 1);
    }
    if (out.lake) {        // only the one the diver goes into, not the ponds round it
        std::vector<double> deep(static_cast<std::size_t>(grow_cells), -1.0);
        for (std::size_t c = 0; c < deep.size(); ++c) if (out.can[c] == 1) deep[c] = sea_shallow_m;
        const auto one = new_lake_largest(deep, sea_shallow_m); out.squares = 0;
        for (std::size_t c = 0; c < one.size(); ++c) { if (out.can[c] == 1 && !one[c]) out.can[c] = 0; out.squares += int(one[c]); }
    }
    return known.emplace(key, out).first->second;
}
inline bool sea_world(const NewPlace& p, std::size_t site) { return grow_world(p.facts) && p.ground.sea && sea_place(p, site).squares >= 40; }

// ---- The diver: it goes where its eye looks.
inline bool sea_can_be(const NewPlace& p, double x, double z) { return std::isfinite(x) && std::isfinite(z) && std::hypot(x, z) <= new_roam_m && new_height(p.ground, x, z) <= -sea_shallow_m; }
inline double sea_height(const NewPlace& p, double x, double y, double z) { return std::clamp(y, std::min(-0.7, new_height(p.ground, x, z) + 0.7), -0.7); }
// Into the water by the shortest way from the lander.
inline SeaDiver sea_diver(const NewPlace& p, std::size_t site) {
    SeaDiver d;
    if (p.ground.lake) {
        const auto& q = sea_place(p, site); double least = 1e18;
        for (int j = -grow_half; j <= grow_half; ++j) for (int i = -grow_half; i <= grow_half; ++i) {
            const double x = grow_mid(i), z = grow_mid(j), r = std::hypot(x, z);
            if (q.can[grow_index(i, j)] != 1 || q.deep[grow_index(i, j)] < 2.0F || r >= least || !sea_can_be(p, x, z)) continue;
            least = r; d.made = true; d.x = x; d.z = z; d.y = sea_height(p, x, -1.6, z); d.yaw = std::remainder(std::atan2(-z, x), 2.0 * world_detail::pi);
        }
        return d;
    }
    for (double r = 4.0; r < new_roam_m; r += 2.0) for (int i = 0; i < 48; ++i) {
        const double a = i * world_detail::pi / 24.0, x = r * std::cos(a), z = -r * std::sin(a);
        if (new_height(p.ground, x, z) <= -3.0 && sea_can_be(p, x, z)) { d.made = true; d.x = x; d.z = z; d.y = sea_height(p, x, -1.6, z); d.yaw = std::remainder(a, 2.0 * world_detail::pi); return d; }
    }
    return d;
}
inline const char* sea_dive_v1(const NewPlace& p, SeaDiver& d, double forward, double turn, double look, double tip, double rise, bool creep, double dt) {   // look: how far to the side of its nose the eye looks; it swims that way
    d.yaw = std::remainder(d.yaw + std::clamp(turn, -1.0, 1.0) * sea_turn_rps * dt * (creep ? 0.5 : 1.0), 2.0 * world_detail::pi);
    const double go = std::clamp(forward, -1.0, 1.0), want = go * (creep ? sea_creep_mps : go < 0.0 ? 0.5 * sea_mps : sea_mps);
    d.mps += std::clamp(want - d.mps, -3.0 * dt, 2.5 * dt);
    if (want == 0.0 && std::abs(d.mps) < 0.05) d.mps = 0.0;
    if (rise != 0.0) d.y = sea_height(p, d.x, d.y + std::clamp(rise, -1.0, 1.0) * (creep ? 0.5 : 1.8) * dt, d.z);
    if (d.mps == 0.0) return nullptr;
    tip = std::clamp(tip, -1.3, 1.3); const double way = d.yaw + look;
    const double flat = d.mps * std::cos(tip) * dt, up = d.mps * std::sin(tip) * dt;
    for (const double off : {0.0, 0.35, -0.35, 0.8, -0.8, 1.2, -1.2}) {
        const double x = d.x + flat * std::cos(off) * std::cos(way + off), z = d.z - flat * std::cos(off) * std::sin(way + off);
        if (!sea_can_be(p, x, z)) continue;
        d.x = x; d.z = z; d.y = sea_height(p, x, d.y + up, z);
        return nullptr;
    }
    d.mps = 0.0;
    return std::hypot(d.x, d.z) > new_roam_m - 3.0 ? "The ship can barely hear the diver out here." : "Too shallow here.";
}
inline bool sea_sample_due(const NewPlace& p, std::size_t site, const NewSea& s) {
    if (!sea_world(p, site) || s.lifeless()) return false;
    for (const auto& a : s.samples) if (std::hypot(a[0] - s.diver.x, a[1] - s.diver.z) < grow_apart_m) return false;
    return true;
}

// ---- What grows
// Rain carries down what a living shore lets go of: 0 to 1, by how green the land is that lies behind this water.
inline double sea_runoff(const NewGrowth& land, const SeaPlace& p, int i, int j) {
    if (!land.sown()) return 0.0;
    if (p.lake) {      // it has land on every side
        double most = 0.0;
        for (const auto& [a, b] : {std::pair{1, 0}, std::pair{-1, 0}, std::pair{0, 1}, std::pair{0, -1}}) for (int off = 1; off <= 7; ++off) {
            const int x = i + a * off, z = j + b * off;
            if (std::abs(x) > grow_half || std::abs(z) > grow_half) break;
            if (p.can[grow_index(x, z)] == 1) continue;
            double green = 0.0;
            for (int n = 0; n < 5; ++n) if (const int u = x + a * n, v = z + b * n; std::abs(u) <= grow_half && std::abs(v) <= grow_half) green += land.cells[grow_index(u, v)].cover() / 5.0;
            most = std::max(most, green * (1.0 - (off - 1) / 7.0));
            break;
        }
        return most;
    }
    for (int off = 1; off <= 7; ++off) {
        if (j - off < -grow_half) return 0.0;
        if (p.can[grow_index(i, j - off)] == 1) continue;
        double green = 0.0;
        for (int b = 0; b < 5; ++b) if (j - off - b >= -grow_half) green += land.cells[grow_index(i, j - off - b)].cover() / 5.0;
        return green * (1.0 - (off - 1) / 7.0);
    }
    return 0.0;
}
inline double sea_light(double deep) { return std::exp(-deep / 24.0); }
inline double sea_shelter(const std::vector<GrowCell>& cells, int i, int j) {
    double most = 0.0;
    for (int b = std::max(-grow_half, j - 1); b <= std::min(grow_half, j + 1); ++b) for (int a = std::max(-grow_half, i - 1); a <= std::min(grow_half, i + 1); ++a) { const auto& c = cells[grow_index(a, b)]; most = std::max({most, c.at(sea_kelp), c.at(sea_reef)}); }
    return most;
}
inline void sea_minute_v1(const NewPlace& place, std::size_t site, const NewGrowth& land, NewSea& g) {
    using namespace world_detail;
    const std::int64_t step = ++g.step;
    if (g.lifeless()) g.packs = std::min(grow_packs_most, g.packs + 1);
    if (!g.sown()) return;
    const auto& p = sea_place(place, site); const std::uint32_t seed = place.ground.seed;
    const double c = new_site_mean_c(place.facts, site, static_cast<double>(step) * grow_step_s);
    std::array<double, sea_seeds> warm{};
    for (std::size_t k = 0; k < warm.size(); ++k) warm[k] = smooth(sea_c0[k], sea_c1[k], c);
    const auto was = g.cells; bool rotten = false;
    for (int j = -grow_half; j <= grow_half; ++j) for (int i = -grow_half; i <= grow_half; ++i) {
        const auto at = grow_index(i, j);
        if (p.can[at] != 1) continue;
        const auto& o = was[at]; auto& n = g.cells[at];
        std::array<double, 6> mean{}, best{}; int m = 0;
        for (const auto& [a, b] : {std::pair{1, 0}, std::pair{-1, 0}, std::pair{0, 1}, std::pair{0, -1}}) {
            if (std::abs(i + a) > grow_half || std::abs(j + b) > grow_half || p.can[grow_index(i + a, j + b)] != 1) continue;
            const auto& q = was[grow_index(i + a, j + b)]; ++m;
            for (std::size_t k = 0; k < 6; ++k) { mean[k] += q.at(static_cast<int>(k)); best[k] = std::max(best[k], q.at(static_cast<int>(k))); }
        }
        for (std::size_t k = 0; k < 6; ++k) mean[k] = m ? mean[k] / m : o.at(static_cast<int>(k));
        const double feeds = sea_runoff(land, p, i, j);
        if (!o.any() && best[sea_iron] + best[sea_plankton] + best[sea_kelp] + best[sea_reef] + best[sea_swimmers] <= 0.0 && feeds <= 0.0) continue;
        const auto put = [&](int k, double v) { const double x = std::clamp(v, 0.0, 1.0) * grow_full; n.v[static_cast<std::size_t>(k)] = static_cast<std::uint16_t>(std::min<double>(grow_full, std::floor(x + 0.999999 * hash(static_cast<std::int64_t>(at) * 8 + k, step, seed + 195)))); };
        const double deep = p.deep[at], light = sea_light(deep), f = o.at(sea_iron), q = o.at(sea_plankton), k = o.at(sea_kelp), r = o.at(sea_reef), s = o.at(sea_swimmers), rot = o.at(5);
        // Too much at once: it blooms, dies, and what rots takes the air out of the water.
        const bool bloom = f > 0.80 && q > 0.55;
        rotten = rotten || bloom;
        put(5, rot + (bloom ? 0.05 : -0.008) + 0.03 * (mean[5] - rot));
        const double bad = smooth(0.25, 0.70, rot);
        put(sea_iron, f + 0.03 * (mean[sea_iron] - f) + 0.0060 * feeds * std::max(0.0, 1.0 - f / 0.7) - 0.0016 * q - 0.0003 * k + 0.0006 * s + 0.0002 * r - 0.010 * bad * f);
        const double cap = std::min(1.0, 2.2 * f);
        put(sea_plankton, q + 0.16 * warm[sea_plankton] * (0.4 + 0.6 * light) * q * (cap - q) + 0.06 * (mean[sea_plankton] - q) - 0.004 * s * q - 0.05 * bad * q);
        if (k > 0.0) put(sea_kelp, k + 0.0045 * warm[sea_kelp] * light * smooth(0.01, 0.12, f) * (1.0 - bad) - 0.01 * bad * k - (f < 0.01 ? 0.0008 : 0.0));
        else if (best[sea_kelp] > 0.5 && deep <= sea_kelp_m && f > 0.03 && hash(static_cast<std::int64_t>(at), step * 2, seed + 196) < 0.016 * warm[sea_kelp] * light) put(sea_kelp, 0.04);
        if (r > 0.0) put(sea_reef, r + 0.0038 * warm[sea_reef] * smooth(0.02, 0.20, q) * (1.0 - bad) - 0.008 * bad * r);
        else if (best[sea_reef] > 0.5 && deep <= sea_reef_m && q > 0.05 && hash(static_cast<std::int64_t>(at), step * 2 + 1, seed + 197) < 0.005 * warm[sea_reef]) put(sea_reef, 0.04);
        // As many as there is food for, and more where there is somewhere to hide.
        const double room = q < 0.06 ? 0.0 : std::min(1.0, 0.9 * q + 0.5 * sea_shelter(was, i, j)) * (1.0 - bad);
        if (s > 0.0) put(sea_swimmers, s + (room > s ? 0.016 * warm[sea_swimmers] : 0.012) * (room - s));
        else if (best[sea_swimmers] > 0.35 && room > 0.25 && hash(static_cast<std::int64_t>(at), step, seed + 198) < 0.03) put(sea_swimmers, 0.08);
    }
    if (rotten) g.blooms = std::min(1000000, g.blooms + 1);
}

// Why it would not take here. Empty: it would.
inline std::string sea_blocker(const NewPlace& place, std::size_t site, const NewSea& g, int seed, double x, double z, double t_s) {
    if (!sea_world(place, site)) return "There is no sea here that could live";
    if (!g.lifeless()) return "First make sure that nothing lives in the water";
    const int at = grow_cell_of(x, z);
    if (at < 0) return "Too far out";
    const auto& p = sea_place(place, site); const auto u = static_cast<std::size_t>(at);
    if (p.can[u] != 1) return p.can[u] == 2 ? "Too shallow, the waves would take it" : "Too far out";
    if (g.packs < 1) return "The diver has nothing left. It makes more, one a minute";
    const GrowCell none, &c = g.sown() ? g.cells[u] : none;
    if (seed == sea_iron) return c.at(sea_iron) >= 0.90 ? "There is far too much here already" : "";
    if (c.at(5) > 0.30) return "The water is rotten here. It needs time";
    if (c.at(seed) >= (seed == sea_plankton ? 0.20 : 0.02)) return "It lives here already";
    if (new_site_mean_c(place.facts, site, t_s) < sea_c0[static_cast<std::size_t>(seed)]) return "Too cold for it now. Wait for a warmer season";
    if (seed == sea_plankton && c.at(sea_iron) < 0.10) return "Plankton starves without iron";
    if (seed == sea_kelp) return p.deep[u] > sea_kelp_m ? "Too deep, no light reaches the floor" : c.at(sea_iron) < 0.03 ? "Kelp needs iron in the water too" : "";
    if (seed == sea_reef) return p.deep[u] > sea_reef_m ? "Too deep for a reef" : c.at(sea_plankton) < 0.10 ? "A reef eats plankton, and there is none" : "";
    if (seed == sea_swimmers) {
        if (c.at(sea_plankton) < 0.20) return "Swimmers need more plankton to eat";
        if (sea_shelter(g.sown() ? g.cells : std::vector<GrowCell>(static_cast<std::size_t>(grow_cells)), at % grow_wide - grow_half, at / grow_wide - grow_half) < 0.25) return "Swimmers need kelp or reef to hide in";
    }
    return {};
}
inline bool sea_sow(const NewPlace& place, std::size_t site, NewSea& g, int seed, double x, double z, double t_s) {
    if (seed < 0 || seed >= sea_seeds || !sea_blocker(place, site, g, seed, x, z, t_s).empty()) return false;
    if (!g.sown()) { g.cells.assign(static_cast<std::size_t>(grow_cells), {}); g.began = g.step; }
    const int at = grow_cell_of(x, z), i = at % grow_wide - grow_half, j = at / grow_wide - grow_half;
    const auto& p = sea_place(place, site);
    // What floats is carried into the squares round it at once.
    const int wide = seed == sea_iron || seed == sea_plankton ? 1 : 0;
    for (int b = std::max(-grow_half, j - wide); b <= std::min(grow_half, j + wide); ++b) for (int a = std::max(-grow_half, i - wide); a <= std::min(grow_half, i + wide); ++a) {
        if (p.can[grow_index(a, b)] != 1) continue;
        auto& v = g.cells[grow_index(a, b)].v[static_cast<std::size_t>(seed)];
        if (seed == sea_iron) v = static_cast<std::uint16_t>(std::min(grow_full, v + 3500));
        else v = std::max<std::uint16_t>(v, seed == sea_plankton ? 2000 : seed == sea_swimmers ? 2500 : 800);
    }
    --g.packs;
    return true;
}
struct SeaSum { int fed{}, green{}, kelp{}, reef{}, swimmers{}, rotten{}; };
inline SeaSum sea_sum(const NewSea& g) {
    SeaSum s;
    for (const auto& c : g.cells) { s.fed += int(c.at(sea_iron) >= 0.1); s.green += int(c.at(sea_plankton) >= 0.15); s.kelp += int(c.at(sea_kelp) >= 0.3); s.reef += int(c.at(sea_reef) >= 0.3); s.swimmers += int(c.at(sea_swimmers) >= 0.25); s.rotten += int(c.at(5) >= 0.3); }
    return s;
}
// Kelp and reef of a square, each where it always was: kind 0 or 1.
inline void sea_plants(const NewPlace& p, const NewSea& g, int i, int j, std::vector<GrowTree>& out) {
    using namespace world_detail;
    if (!g.sown() || std::abs(i) > grow_half || std::abs(j) > grow_half) return;
    const auto& c = g.cells[grow_index(i, j)];
    for (int kind = 0; kind < 2; ++kind) {
        const double v = c.at(kind ? sea_reef : sea_kelp);
        if (v <= 0.0) continue;
        const int most = kind ? 9 : 16, n = std::max(1, static_cast<int>(std::ceil(most * std::min(1.0, 0.25 + v))));
        for (int k = 0; k < n; ++k) {
            const std::int64_t id = static_cast<std::int64_t>(grow_index(i, j)) * 64 + kind * 32 + k; const auto s = p.ground.seed;
            const double x = grow_mid(i) + grow_cell_m * (hash(id, 1, s + 201) - 0.5), z = grow_mid(j) + grow_cell_m * (hash(id, 2, s + 201) - 0.5);
            if (new_height(p.ground, x, z) > -sea_shallow_m) continue;
            out.push_back({kind, x, z, (0.25 + 0.75 * v) * (0.6 + 0.7 * hash(id, 3, s + 201)), 2.0 * pi * hash(id, 4, s + 201)});
        }
    }
}
inline bool sea_valid(const NewPlace& p, std::size_t site, const NewSea& g) {
    const auto& d = g.diver;
    if (!d.made) return !d.in && g.samples.empty() && !g.sown() && g.packs == 0 && g.step == 0 && g.began == 0 && g.blooms == 0;
    if (!sea_world(p, site) || !sea_can_be(p, d.x, d.z) || !std::isfinite(d.y) || std::abs(d.y - sea_height(p, d.x, d.y, d.z)) > 1e-6 || !std::isfinite(d.yaw) || std::abs(d.yaw) > 7.0 || d.mps != 0.0) return false;
    if (static_cast<int>(g.samples.size()) > grow_samples || g.packs < 0 || g.packs > grow_packs_most || g.step < 0 || g.began < 0 || g.began > g.step || g.blooms < 0 || g.blooms > 1000000) return false;
    for (std::size_t a = 0; a < g.samples.size(); ++a) {
        if (!sea_can_be(p, g.samples[a][0], g.samples[a][1])) return false;
        for (std::size_t b = 0; b < a; ++b) if (std::hypot(g.samples[a][0] - g.samples[b][0], g.samples[a][1] - g.samples[b][1]) < grow_apart_m - 1e-6) return false;
    }
    if (!g.lifeless() && (g.packs != 0 || g.sown())) return false;
    if (!g.sown()) return g.began == 0;
    if (static_cast<int>(g.cells.size()) != grow_cells) return false;
    const auto& q = sea_place(p, site);
    for (std::size_t k = 0; k < g.cells.size(); ++k) {
        for (const auto v : g.cells[k].v) if (v > grow_full) return false;
        if (q.can[k] != 1 && g.cells[k].any()) return false;
        if ((g.cells[k].v[sea_kelp] && q.deep[k] > sea_kelp_m) || (g.cells[k].v[sea_reef] && q.deep[k] > sea_reef_m)) return false;
    }
    return true;
}
}  // namespace everward::simulation
