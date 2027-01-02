#pragma once
// Growing Mk I (docs/GROWING_MK1.md). Versioned gameplay balance (v1).
//
// Life brought to a lifeless world. The ground round a landing place is a field of squares; each has
// a crust, moss, grass, soil and two kinds of wood. Each needs what the one before it made, so bare
// stone becomes a wood only in that order. All of it goes on by the clock, once a minute, whether
// anybody looks or not. The same start and the same time always give the same field.
#include "everward/simulation/new_ground.hpp"

namespace everward::simulation {
inline constexpr int grow_half = 23, grow_wide = 2 * grow_half + 1;       // squares to each side of the lander
inline constexpr double grow_cell_m = 20.0, grow_step_s = 60.0;
inline constexpr int grow_cells = grow_wide * grow_wide, grow_full = 10000;
inline constexpr int grow_packs_most = 12, grow_samples = 3;
inline constexpr double grow_sample_s = 5.0, grow_apart_m = 80.0;
inline constexpr std::int64_t grow_sick_steps = 120;                      // a sickness looks for a wood of one kind this often
enum GrowSeed { seed_crust, seed_moss, seed_grass, seed_parasol, seed_bladder, grow_seeds };
inline constexpr std::array<const char*, grow_seeds> grow_seed_ids{{"crust", "moss", "grass", "parasol", "bladder"}};
struct GrowNeeds { double wet, c0, c1, rate; };                           // damp at least, asleep below c0, at its best from c1, a minute
inline constexpr std::array<GrowNeeds, grow_seeds> grow_needs{{{0.10, -5.0, 6.0, 0.16}, {0.24, -1.0, 8.0, 0.09}, {0.28, 1.0, 10.0, 0.07}, {0.32, 2.0, 11.0, 0.0042}, {0.46, 2.0, 11.0, 0.0034}}};
inline constexpr double grow_moss_crust = 0.40, grow_grass_soil = 0.15, grow_wood_soil = 0.35;

struct GrowCell {
    std::array<std::uint16_t, 6> v{};                                     // crust, moss, grass, parasol, bladder, soil: in ten thousandths
    [[nodiscard]] double at(int k) const { return v[static_cast<std::size_t>(k)] / double(grow_full); }
    [[nodiscard]] double soil() const { return at(5); }
    [[nodiscard]] double wood() const { return at(seed_parasol) + at(seed_bladder); }
    [[nodiscard]] double cover() const { return std::max({0.6 * at(0), at(1), at(2), std::min(1.0, wood())}); }
    [[nodiscard]] bool any() const { for (const auto x : v) if (x) return true; return false; }
};
struct NewGrowth {
    std::vector<std::array<double, 2>> samples{};   // where the ground was asked whether anything lives in it
    int packs{};
    std::int64_t step{}, began{};                   // the last minute that was reckoned, and the one of the first seed
    std::vector<GrowCell> cells{};                  // empty until the first seed
    std::int64_t sick_step{}; int sick_kind{-1}, sick_lost{};
    [[nodiscard]] bool lifeless() const { return static_cast<int>(samples.size()) >= grow_samples; }
    [[nodiscard]] bool sown() const { return !cells.empty(); }
    [[nodiscard]] bool any() const { return !samples.empty(); }
};
// For a save: runs of bare squares as a count, every other one as six numbers.
inline std::string grow_to_text(const std::vector<GrowCell>& cells) {
    std::string out; int bare = 0;
    const auto skip = [&] { if (bare > 0) { out += std::to_string(bare) + ";"; bare = 0; } };
    for (const auto& c : cells) {
        if (!c.any()) { ++bare; continue; }
        skip();
        for (std::size_t k = 0; k < c.v.size(); ++k) out += (k ? "," : "") + (c.v[k] ? std::to_string(c.v[k]) : std::string{});
        out += ';';
    }
    skip();
    return out;
}
inline bool grow_from_text(const std::string& s, std::vector<GrowCell>& cells) {
    cells.clear();
    for (std::size_t from = 0; from < s.size();) {
        const auto to = s.find(';', from);
        if (to == std::string::npos) return false;
        std::array<int, 6> v{}; std::size_t k = 0; int digits = 0;
        for (std::size_t i = from; i < to; ++i) {
            if (s[i] == ',') { if (++k >= v.size()) return false; digits = 0; }
            else if (s[i] >= '0' && s[i] <= '9' && ++digits <= 5) v[k] = v[k] * 10 + (s[i] - '0');
            else return false;
        }
        if (k == 0) { if (v[0] < 1 || cells.size() + static_cast<std::size_t>(v[0]) > static_cast<std::size_t>(grow_cells)) return false; cells.resize(cells.size() + static_cast<std::size_t>(v[0])); }
        else if (k == v.size() - 1) { GrowCell c; for (std::size_t i = 0; i < v.size(); ++i) { if (v[i] > grow_full) return false; c.v[i] = static_cast<std::uint16_t>(v[i]); } if (!c.any()) return false; cells.push_back(c); }
        else return false;
        if (cells.size() > static_cast<std::size_t>(grow_cells)) return false;
        from = to + 1;
    }
    return static_cast<int>(cells.size()) == grow_cells;
}
inline std::int64_t grow_step_at(double t_s) { return static_cast<std::int64_t>(std::floor(t_s / grow_step_s)); }
inline std::size_t grow_index(int i, int j) { return static_cast<std::size_t>((j + grow_half) * grow_wide + i + grow_half); }
inline double grow_mid(int i) { return i * grow_cell_m; }
// The square something stands in; -1 when it is in none.
inline int grow_cell_of(double x, double z) {
    const int i = static_cast<int>(std::floor(x / grow_cell_m + 0.5)), j = static_cast<int>(std::floor(z / grow_cell_m + 0.5));
    return std::abs(i) > grow_half || std::abs(j) > grow_half ? -1 : static_cast<int>(grow_index(i, j));
}

// What each square is like before anything grows. Worked out once.
struct GrowPlace { std::array<float, grow_cells> wet{}; std::array<char, grow_cells> can{}; };   // can: 0 no, 1 yes, 2 too steep, 3 under water
inline bool grow_world(const NewWorldFacts& w) { return w.kind == new_sleeper || w.opened; }
inline const GrowPlace& grow_place(const NewPlace& p, std::size_t site) {
    using namespace world_detail;
    static std::mutex lock; static std::map<std::pair<std::string, std::size_t>, GrowPlace> known;
    const std::lock_guard<std::mutex> held(lock);
    const auto key = std::pair{p.facts.address + (p.ground.lake ? "/lake" : ""), site};
    if (const auto it = known.find(key); it != known.end()) return it->second;
    GrowPlace out; const auto& g = p.ground;
    for (int j = -grow_half; j <= grow_half; ++j) for (int i = -grow_half; i <= grow_half; ++i) {
        const double x = grow_mid(i), z = grow_mid(j), h = new_height(g, x, z); const auto at = grow_index(i, j);
        double round = 0.0; for (int a = 0; a < 8; ++a) round += new_height(g, x + 45.0 * std::cos(a * pi / 4.0), z + 45.0 * std::sin(a * pi / 4.0)) / 8.0;
        const double steep = std::hypot(new_height(g, x + 7.0, z) - new_height(g, x - 7.0, z), new_height(g, x, z + 7.0) - new_height(g, x, z - 7.0)) / 14.0;
        double wet = g.lake ? 0.42 + 0.34 * smooth(14.0, 1.0, h) : g.sea ? 0.30 + 0.62 * smooth(270.0, 20.0, new_coast_z(g, x) - z) : 0.42;   // water gathers low, and by the sea it always rains
        wet += 0.30 * std::clamp((round - h) / 5.0, -1.0, 1.0) + 0.10 * noise(x / 90.0, z / 90.0, g.seed + 91);
        for (const auto& t : p.sights) if (t.kind == sight_spring) wet += 0.40 * smooth(95.0, 25.0, std::hypot(t.x - x, t.z - z));
        out.wet[at] = static_cast<float>(std::clamp(wet, 0.02, 1.0));
        out.can[at] = std::hypot(x, z) > new_roam_m ? 0 : g.sea && h < 0.35 ? 3 : steep > 0.45 ? 2 : 1;
    }
    return known.emplace(key, out).first->second;
}
// Plants hold water where it falls, and a wood makes rain of its own.
inline double grow_wet(const GrowPlace& p, const NewGrowth& g, int i, int j) {
    const auto at = grow_index(i, j);
    double wet = p.wet[at];
    if (g.cells.empty()) return wet;
    double wood = 0.0; int n = 0;
    for (int b = std::max(-grow_half, j - 1); b <= std::min(grow_half, j + 1); ++b) for (int a = std::max(-grow_half, i - 1); a <= std::min(grow_half, i + 1); ++a) { wood += std::min(1.0, g.cells[grow_index(a, b)].wood()); ++n; }
    return std::min(1.0, wet + 0.10 * g.cells[at].at(seed_grass) + 0.35 * wood / n);
}

inline void grow_minute_v1(const NewPlace& place, std::size_t site, NewGrowth& g) {
    using namespace world_detail;
    const std::int64_t step = ++g.step;
    if (g.lifeless()) g.packs = std::min(grow_packs_most, g.packs + 1);
    if (!g.sown()) return;
    const auto& p = grow_place(place, site); const std::uint32_t seed = place.ground.seed;
    const double c = new_site_mean_c(place.facts, site, static_cast<double>(step) * grow_step_s);
    std::array<double, grow_seeds> warm{};
    for (std::size_t k = 0; k < warm.size(); ++k) warm[k] = smooth(grow_needs[k].c0, grow_needs[k].c1, c);
    const auto was = g.cells;
    for (int j = -grow_half; j <= grow_half; ++j) for (int i = -grow_half; i <= grow_half; ++i) {
        const auto at = grow_index(i, j);
        if (p.can[at] != 1) continue;
        const auto& o = was[at]; auto& n = g.cells[at];
        std::array<double, grow_seeds> beside{};
        for (const auto& [a, b] : {std::pair{1, 0}, std::pair{-1, 0}, std::pair{0, 1}, std::pair{0, -1}}) {
            if (std::abs(i + a) > grow_half || std::abs(j + b) > grow_half) continue;
            const auto& q = was[grow_index(i + a, j + b)];
            for (int k = 0; k < grow_seeds; ++k) beside[static_cast<std::size_t>(k)] = std::max(beside[static_cast<std::size_t>(k)], q.at(k));
        }
        if (!o.any() && beside[0] < 0.5) continue;
        // Less than a whole part is rounded by a throw that is always the same for this square and minute.
        const auto put = [&](int k, double v) { const double x = std::clamp(v, 0.0, 1.0) * grow_full; n.v[static_cast<std::size_t>(k)] = static_cast<std::uint16_t>(std::min<double>(grow_full, std::floor(x + 0.999999 * hash(static_cast<std::int64_t>(at) * 8 + k, step, seed + 95)))); };
        double wood = 0.0; int m = 0;
        for (int b = std::max(-grow_half, j - 1); b <= std::min(grow_half, j + 1); ++b) for (int a = std::max(-grow_half, i - 1); a <= std::min(grow_half, i + 1); ++a) { wood += std::min(1.0, was[grow_index(a, b)].wood()); ++m; }
        const double wet = std::min(1.0, p.wet[at] + 0.10 * o.at(seed_grass) + 0.35 * wood / m), soil = o.soil();
        for (int k = 0; k < grow_seeds; ++k) {
            const auto& need = grow_needs[static_cast<std::size_t>(k)]; const double v = o.at(k), near = beside[static_cast<std::size_t>(k)];
            const bool stands = k == seed_crust || (k == seed_moss ? o.at(seed_crust) >= grow_moss_crust : soil >= (k == seed_grass ? grow_grass_soil : grow_wood_soil));
            const double good = (wet >= need.wet ? 0.35 + 0.65 * smooth(need.wet, need.wet + 0.35, wet) : 0.0) * warm[static_cast<std::size_t>(k)];
            if (v <= 0.0 && (near <= 0.0 || !stands || good <= 0.0)) continue;
            if (k >= seed_parasol) {
                if (v <= 0.0) { if (near > 0.6 && hash(static_cast<std::int64_t>(at), step * 2 + k, seed + 96) < 0.012 * good) put(k, 0.03); continue; }
                put(k, v + need.rate * good * (0.5 + 0.5 * soil) * (1.0 - 0.5 * std::min(1.0, o.wood() - v)));
            } else if (stands && good > 0.0) put(k, v + need.rate * good * v * (1.0 - v) + (near > 0.5 ? 0.0012 * good * (1.0 - v) : 0.0));
            else if (wet < need.wet) put(k, v - 0.01 * v);
        }
        // What dies and crumbles becomes soil. Rain takes it from where nothing holds it.
        const double cover = o.cover();
        put(5, soil + (0.0030 * o.at(0) + 0.0042 * o.at(1) + 0.0045 * o.at(2) + 0.0040 * std::min(1.0, o.wood())) * warm[0] * (1.0 - soil) - 0.0015 * (1.0 - cover) * soil);
    }
    // A sickness lives on one kind, and travels from one to the next. Among others it does not get far.
    if (step % grow_sick_steps == 0) {
        const int kind = hash(step, 7, seed + 97) < 0.5 ? seed_parasol : seed_bladder, other = seed_parasol + seed_bladder - kind;
        const auto before = g.cells; int lost = 0;
        for (int j = -grow_half; j <= grow_half; ++j) for (int i = -grow_half; i <= grow_half; ++i) {
            auto& n = g.cells[grow_index(i, j)];
            if (n.at(kind) < 0.25) continue;
            double a = 0.0, b = 0.0;
            for (int q = std::max(-grow_half, j - 2); q <= std::min(grow_half, j + 2); ++q) for (int r = std::max(-grow_half, i - 2); r <= std::min(grow_half, i + 2); ++r) { a += before[grow_index(r, q)].at(kind); b += before[grow_index(r, q)].at(other); }
            if (a < 2.0 || b > 0.20 * (a + b)) continue;
            n.v[static_cast<std::size_t>(kind)] = static_cast<std::uint16_t>(n.v[static_cast<std::size_t>(kind)] * 2 / 5); ++lost;
        }
        if (lost > 0) { g.sick_step = step; g.sick_kind = kind; g.sick_lost = lost; }
    }
}

// Why a seed would not take in the square the rover stands in. Empty: it would.
inline std::string grow_blocker(const NewPlace& place, std::size_t site, const NewGrowth& g, int seed, double x, double z, double t_s) {
    if (!grow_world(place.facts)) return "Nothing you know could live here";
    if (!g.lifeless()) return "First make sure that nothing lives here already";
    const int at = grow_cell_of(x, z);
    if (at < 0) return "Too far out";
    const auto& p = grow_place(place, site); const auto u = static_cast<std::size_t>(at);
    if (p.can[u] == 3) return "This ground is under water";
    if (p.can[u] == 2) return "Too steep, the rain would take it";
    if (p.can[u] != 1) return "Too far out";
    if (g.packs < 1) return "The rover is out of seed. It makes more, one a minute";
    const GrowCell none, &c = g.sown() ? g.cells[u] : none;
    if (c.at(seed) >= (seed >= seed_parasol ? 0.02 : 0.20)) return "It grows here already";
    const int i = at % grow_wide - grow_half, j = at / grow_wide - grow_half;
    if (grow_wet(p, g, i, j) < grow_needs[static_cast<std::size_t>(seed)].wet) return "Too dry for it here";
    if (seed == seed_moss && c.at(seed_crust) < grow_moss_crust) return "Moss needs a crust to hold on to";
    if (seed == seed_grass && c.soil() < grow_grass_soil) return "Grass needs soil, and crust and moss make it";
    if (seed >= seed_parasol && c.soil() < grow_wood_soil) return "A tree needs deeper soil";
    if (new_site_mean_c(place.facts, site, t_s) < grow_needs[static_cast<std::size_t>(seed)].c0) return "Too cold for it now. Wait for a warmer season";
    return {};
}
inline bool grow_sow(const NewPlace& place, std::size_t site, NewGrowth& g, int seed, double x, double z, double t_s) {
    if (seed < 0 || seed >= grow_seeds || !grow_blocker(place, site, g, seed, x, z, t_s).empty()) return false;
    if (!g.sown()) { g.cells.assign(static_cast<std::size_t>(grow_cells), {}); g.began = g.step; }
    auto& v = g.cells[static_cast<std::size_t>(grow_cell_of(x, z))].v[static_cast<std::size_t>(seed)];
    v = std::max<std::uint16_t>(v, seed >= seed_parasol ? 500 : 2500);
    --g.packs;
    return true;
}

struct GrowSum { int green{}, grass{}, wood{}, mixed{}; };                 // squares
inline GrowSum grow_sum(const NewGrowth& g) {
    GrowSum s;
    for (const auto& c : g.cells) { s.green += int(c.cover() >= 0.3); s.grass += int(c.at(seed_grass) >= 0.4); s.wood += int(c.wood() >= 0.3); s.mixed += int(c.at(seed_parasol) >= 0.1 && c.at(seed_bladder) >= 0.1); }
    return s;
}
inline constexpr int grow_forest = 12;                                     // so many squares of wood are a forest

// The trees of a square: each where it always was, as large as its wood is old.
struct GrowTree { int kind{}; double x{}, z{}, size{}, turn{}; };
inline void grow_trees(const NewPlace& p, const NewGrowth& g, int i, int j, std::vector<GrowTree>& out) {
    using namespace world_detail;
    if (!g.sown() || std::abs(i) > grow_half || std::abs(j) > grow_half) return;
    const auto& c = g.cells[grow_index(i, j)];
    for (int kind = 0; kind < 2; ++kind) {
        const double v = c.at(seed_parasol + kind);
        if (v <= 0.0) continue;
        for (int n = 0; n < 3; ++n) {
            const std::int64_t a = (i + 64) * 8 + n * 2 + kind, b = j + 64;
            // Three rooms for each kind, which do not overlap.
            const double x = grow_mid(i) + grow_cell_m * (-0.5 + (n + 0.15 + 0.7 * hash(a, b, p.ground.seed + 101)) / 3.0), z = grow_mid(j) + grow_cell_m * (-0.5 + 0.5 * ((n + kind) % 2) + 0.06 + 0.38 * hash(a, b, p.ground.seed + 102));
            if (std::hypot(x, z) < 9.0 || new_slope(p.ground, x, z) > 0.6 || (p.ground.sea && new_height(p.ground, x, z) < 0.3)) continue;
            bool clear = true; for (const auto& t : p.sights) clear = clear && std::hypot(t.x - x, t.z - z) > 7.0;
            if (clear) out.push_back({kind, x, z, (0.05 + 0.95 * v) * (0.70 + 0.55 * hash(a, b, p.ground.seed + 103)), 2.0 * pi * hash(a, b, p.ground.seed + 104)});
        }
    }
}

inline bool growth_valid(const NewPlace& p, std::size_t site, const NewGrowth& g) {
    if (!g.any()) return g.packs == 0 && g.step == 0 && !g.sown();
    if (!grow_world(p.facts) || static_cast<int>(g.samples.size()) > grow_samples || g.packs < 0 || g.packs > grow_packs_most || g.step < 0 || g.began < 0 || g.began > g.step) return false;
    for (std::size_t a = 0; a < g.samples.size(); ++a) {
        const auto [x, z] = g.samples[a];
        if (!std::isfinite(x) || !std::isfinite(z) || !new_can_be(p.ground, x, z)) return false;
        for (std::size_t b = 0; b < a; ++b) if (std::hypot(x - g.samples[b][0], z - g.samples[b][1]) < grow_apart_m - 1e-6) return false;
    }
    if (!g.lifeless() && (g.sown() || g.packs > 0)) return false;
    if (g.sick_step < 0 || g.sick_step > g.step || g.sick_kind < -1 || g.sick_kind >= grow_seeds || g.sick_lost < 0 || g.sick_lost > grow_cells) return false;
    if (!g.sown()) return g.began == 0;
    if (static_cast<int>(g.cells.size()) != grow_cells) return false;
    const auto& q = grow_place(p, site); const double minutes = static_cast<double>(g.step - g.began);
    for (std::size_t k = 0; k < g.cells.size(); ++k) {
        const auto& c = g.cells[k];
        for (const auto v : c.v) if (v > grow_full) return false;
        if (c.any() && q.can[k] != 1) return false;
        // Nothing grows faster than it can.
        if (c.soil() > 0.0158 * minutes + 1e-4 * minutes || c.at(seed_parasol) > 0.05 + (grow_needs[seed_parasol].rate + 1e-4) * minutes || c.at(seed_bladder) > 0.05 + (grow_needs[seed_bladder].rate + 1e-4) * minutes) return false;
    }
    return true;
}
}  // namespace everward::simulation
