#pragma once
// Worlds nobody has made by hand (docs/NEW_WORLDS_MK1.md): what each of them is, its year and its
// weather, its ground, and what there is to find on it. All of it follows from one seed and an
// address, in any order and on any machine, so a save keeps only the seed and what was done there.
// Metres. x is east, z is south. Where there is a sea its level is 0. The lander stands in the middle.
// Once a player has seen these worlds the numbers here are fixed: a change needs a new new_worlds_version.
#include "everward/simulation/astronomical_catalog.hpp"
#include "everward/simulation/living_ground.hpp"
#include "everward/simulation/new_sun.hpp"
#include <map>
#include <mutex>
#include <string>
#include <tuple>

namespace everward::simulation {
inline constexpr int new_worlds_version = 1;
inline constexpr std::size_t new_world_count = 8;        // that go round our own sun
inline constexpr std::size_t new_site_count = 3;         // places to land on each of them
inline constexpr std::size_t new_sight_count = 5;        // things to find round each of those
inline constexpr double new_year_s = 28800.0;            // at the distance of 1: as on the living world
enum NewKind { new_ember, new_salt, new_sleeper, new_rust, new_ice, new_haze, new_kind_count };
inline constexpr std::array<const char*, new_kind_count> new_kind_ids{{"ember", "salt", "sleeper", "rust", "ice", "haze"}};
enum NewForm { new_plain, new_shore, new_heights, new_canyon, new_craters, new_dunes, new_cracks, new_form_count };
inline constexpr std::array<const char*, new_form_count> new_form_ids{{"plain", "shore", "heights", "canyon", "craters", "dunes", "cracks"}};
enum NewSightKind { sight_iron, sight_crystals, sight_pillars, sight_arch, sight_spring, sight_layers, sight_vent, sight_glass, new_sight_kinds };
inline constexpr std::array<const char*, new_sight_kinds> new_sight_ids{{"iron", "crystals", "pillars", "arch", "spring", "layers", "vent", "glass"}};

struct NewSiteFacts { int form{}; double lat_deg{}, lon{}; std::uint32_t seed{}; };   // lon: share of a turn
struct NewWorldFacts {
    std::string address{}, call{};       // the whole path is who it is; call is what the chart suggests
    int kind{}, moons{}, parent{};       // parent: 0 none, 1 a great planet in its sky, 2 one with rings
    double orbit_au{}, light{}, year_s{}, day_s{}, year_from{}, tilt_deg{}, radius_km{}, gravity{};
    double air_bar{}, carbon_bar{}, mean_c{}, swing_c{}, sea_share{}, wind_mps{}, parent_deg{}, parent_up{}, parent_way{};
    double thaw{}; bool opened{};        // only of a world that was warmed (docs/WARMING_MK1.md)
    double hue{}, tone{};                // 0 to 1, for the picture: which way its stone and its air lean
    std::uint32_t seed{};
    std::array<NewSiteFacts, new_site_count> sites{};
    [[nodiscard]] bool air() const { return air_bar > 0.001; }
    [[nodiscard]] bool sea() const { return sea_share > 0.0; }
};

namespace new_detail {
using astronomy::catalog_detail::draw;
inline double part(std::uint64_t& s) { return draw(s, 0, 1000) / 1000.0; }
inline double between(std::uint64_t& s, double a, double b) { return a + (b - a) * part(s); }
inline std::uint64_t key(std::int64_t seed, std::uint64_t world, std::uint64_t domain) {
    auto s = static_cast<std::uint64_t>(seed);
    astronomy::catalog_detail::absorb(s, 0x45564E5744303031ULL);   // EVNWD001
    astronomy::catalog_detail::absorb(s, static_cast<std::uint64_t>(new_worlds_version));
    astronomy::catalog_detail::absorb(s, world);
    astronomy::catalog_detail::absorb(s, domain);
    return s;
}
// The order they are found in, nearest to the eye first. One that could be lived on, one cold and
// dry and one of ice come among the first three; the last two can be anything.
inline int kind_of(std::int64_t seed, std::size_t i) {
    auto s = key(seed, 99, 1);
    std::array<int, 6> order{{new_rust, new_sleeper, new_ice, new_salt, new_ember, new_haze}};
    for (const std::size_t from : {0u, 3u}) for (std::size_t k = 2; k > 0; --k) std::swap(order[from + k], order[from + draw(s, 0, static_cast<unsigned>(k))]);
    if (i < 6) return order[i];
    int last = 0;
    for (std::size_t k = 6; k <= i; ++k) last = static_cast<int>(draw(s, 0, new_kind_count - 1));
    return last;
}
inline std::string call_of(std::uint64_t s) {
    static constexpr std::array<const char*, 20> first{{"Ta", "Ve", "Or", "Mi", "Ka", "Su", "El", "Bro", "Ny", "Ha", "Is", "Du", "Ceri", "Ja", "Lu", "Os", "Pe", "Ru", "An", "Ymi"}};
    static constexpr std::array<const char*, 16> middle{{"vo", "ra", "li", "no", "ste", "da", "ri", "ma", "lo", "ke", "du", "ve", "sa", "the", "mo", "ne"}};
    static constexpr std::array<const char*, 12> last{{"ra", "n", "s", "lle", "ris", "th", "m", "ka", "nde", "x", "ro", "l"}};
    std::string out = first[draw(s, 0, 19)];
    out += middle[draw(s, 0, 15)];
    if (draw(s, 0, 2) == 0) out += middle[draw(s, 0, 15)];
    return out + last[draw(s, 0, 11)];
}
}  // namespace new_detail

// How much warmer carbon dioxide and plain air keep the ground. A fit, good for this game's range only.
inline double new_blanket_c(double carbon_bar, double air_bar) { return 34.0 * std::log1p(3.0 * carbon_bar) + 6.0 * std::log1p(air_bar); }
inline double new_bare_c(double light, double albedo) { return 278.5 * std::pow(light * (1.0 - albedo), 0.25) - 273.15; }

inline NewWorldFacts new_world_facts(std::int64_t seed, std::size_t i) {
    using namespace new_detail;
    NewWorldFacts w;
    auto s = key(seed, i, 2);
    w.kind = kind_of(seed, i);
    w.address = "worlds:v" + std::to_string(new_worlds_version) + "/seed:" + std::to_string(seed) + (new_sun_of(seed).ours ? "/home/world:" : "/star/world:") + std::to_string(i);
    w.call = call_of(key(seed, i, 3));
    w.seed = static_cast<std::uint32_t>(key(seed, i, 4));
    w.hue = part(s); w.tone = part(s);
    double albedo = 0.3, dense = 5000.0;
    const auto set = [&](double near, double far, double small, double large, double d0, double d1, double a0, double a1) {
        w.orbit_au = between(s, near, far); w.radius_km = between(s, small, large); dense = between(s, d0, d1); albedo = between(s, a0, a1);
    };
    switch (w.kind) {
        case new_ember: set(0.24, 0.42, 1500, 3200, 5000, 6400, 0.06, 0.14); break;
        case new_salt: set(0.60, 0.80, 2800, 5200, 4600, 5600, 0.22, 0.36); break;
        case new_sleeper: set(0.90, 1.16, 3600, 6400, 4700, 5600, 0.26, 0.34); break;
        case new_rust: set(1.35, 1.95, 2200, 3900, 3600, 4400, 0.18, 0.28); break;
        case new_ice: set(3.2, 6.0, 800, 2300, 1700, 2900, 0.45, 0.70); break;
        default: set(7.0, 10.5, 1900, 2900, 1800, 2200, 0.20, 0.30); break;
    }
    w.light = 1.0 / (w.orbit_au * w.orbit_au);
    w.gravity = 9.81 * dense / 5514.0 * w.radius_km / 6371.0;
    switch (w.kind) {
        case new_salt: w.carbon_bar = between(s, 0.3, 0.9); w.air_bar = w.carbon_bar + between(s, 0.3, 1.4); break;
        case new_sleeper: {
            // Its air is what keeps its water from freezing; how much of it there is follows from that.
            const double want = between(s, 7.0, 19.0), rest = between(s, 0.5, 1.6);
            w.carbon_bar = std::max(0.02, std::expm1((want - new_bare_c(w.light, albedo) - 6.0 * std::log1p(rest + 0.6)) / 34.0) / 3.0);
            w.air_bar = w.carbon_bar + rest; w.sea_share = between(s, 0.35, 0.72); break;
        }
        case new_rust: w.air_bar = between(s, 0.008, 0.16); w.carbon_bar = 0.95 * w.air_bar; break;
        case new_haze: w.air_bar = between(s, 1.1, 2.4); w.sea_share = between(s, 0.05, 0.22); break;
        default: break;
    }
    w.mean_c = new_bare_c(w.light, albedo) + new_blanket_c(w.carbon_bar, w.air_bar);
    w.swing_c = (w.kind == new_ember ? 260.0 : w.kind == new_ice ? 24.0 : w.kind == new_haze ? 1.5 : 46.0 / (1.0 + 7.0 * w.air_bar));
    w.year_s = new_year_s * std::pow(w.orbit_au, 1.5) * new_sun_year(new_sun_of(seed)); w.year_from = part(s);
    w.day_s = between(s, 780.0, 2100.0);
    w.tilt_deg = between(s, 2.0, 28.0);
    w.wind_mps = w.air() ? between(s, 2.0, 5.5) + (w.kind == new_rust ? 4.0 : 0.0) : 0.0;
    const bool circles = w.kind == new_ice || w.kind == new_haze || draw(s, 0, 5) == 0;
    w.parent = circles ? (draw(s, 0, 9) < 6 ? 2 : 1) : 0;
    w.moons = circles ? static_cast<int>(draw(s, 0, 2)) : static_cast<int>(draw(s, 0, 3));
    w.parent_deg = between(s, 9.0, 22.0); w.parent_up = between(s, 16.0, 40.0); w.parent_way = between(s, -50.0, 50.0);   // always the same side to it, so it stands still
    // Three places that are not alike.
    static constexpr std::array<std::array<int, 3>, new_kind_count> forms{{
        {{new_plain, new_craters, new_heights}}, {{new_plain, new_canyon, new_dunes}}, {{new_shore, new_heights, new_shore}},
        {{new_dunes, new_canyon, new_craters}}, {{new_cracks, new_craters, new_heights}}, {{new_shore, new_dunes, new_heights}}}};
    for (std::size_t k = 0; k < new_site_count; ++k) {
        auto& p = w.sites[k];
        p.form = forms[static_cast<std::size_t>(w.kind)][k];
        p.lat_deg = k == 0 ? between(s, 4.0, 24.0) : k == 1 ? between(s, -42.0, -14.0) : between(s, 34.0, 50.0);
        p.lon = (static_cast<double>(k) + 0.7 * part(s)) / 3.0;
        p.seed = static_cast<std::uint32_t>(key(seed, i, 10 + k));
    }
    return w;
}

// ---- Its time.
inline double new_year(const NewWorldFacts& w, double t_s) { return world_detail::fract(t_s / w.year_s + w.year_from); }
inline double new_sun_lat(const NewWorldFacts& w, double t_s) { return w.tilt_deg * world_detail::pi / 180.0 * std::sin(2.0 * world_detail::pi * new_year(w, t_s)); }
inline double new_hour(const NewWorldFacts& w, std::size_t site, double t_s) { return world_detail::fract(t_s / w.day_s + w.sites[site].lon); }   // 0.5 is noon
inline WorldSun new_sun(const NewWorldFacts& w, std::size_t site, double t_s) {
    const double lat = w.sites[site].lat_deg * world_detail::pi / 180.0, d = new_sun_lat(w, t_s), h = 2.0 * world_detail::pi * (new_hour(w, site, t_s) - 0.5);
    return {-std::cos(d) * std::sin(h), std::sin(lat) * std::sin(d) + std::cos(lat) * std::cos(d) * std::cos(h), std::cos(lat) * std::sin(d) - std::sin(lat) * std::cos(d) * std::cos(h)};
}
// The mean of a day there, by how far it lies from the middle and by the time of the year.
inline double new_site_mean_c(const NewWorldFacts& w, std::size_t site, double t_s) {
    const double lat = w.sites[site].lat_deg * world_detail::pi / 180.0, k = 1.0 / (1.0 + 0.8 * w.air_bar);   // thick air evens it out
    return w.mean_c + 42.0 * k * (0.30 - std::sin(lat) * std::sin(lat)) + 60.0 * k * std::sin(lat) * std::sin(new_sun_lat(w, t_s - 0.085 * w.year_s));
}
struct NewWeather { double cloud{}, wet{}, dust{}, wind_mps{}, wind_to{}, air_c{}; };
inline NewWeather new_weather(const NewWorldFacts& w, std::size_t site, double t_s) {
    using namespace world_detail;
    NewWeather n;
    const std::uint32_t seed = w.sites[site].seed;
    const double h = 2.0 * pi * (new_hour(w, site, t_s) - 0.5);
    n.air_c = new_site_mean_c(w, site, t_s) + w.swing_c * (w.air() ? std::cos(h - 0.6) : std::max(-0.55, std::cos(h)));
    if (!w.air()) return n;
    const double front = 0.5 + 0.62 * noise(t_s / 800.0, 3.5, seed + 1) + 0.16 * noise(t_s / 170.0, 9.5, seed + 2);
    n.wind_to = 2.0 * pi * hash(1, 2, seed) + 0.7 * noise(t_s / 1700.0, 5.5, seed + 3);
    if (w.kind == new_sleeper) { n.cloud = std::clamp(0.10 + 0.85 * front, 0.05, 1.0); n.wet = smooth(0.74, 0.96, front); }
    else if (w.kind == new_haze) { n.cloud = 0.55 + 0.3 * front; n.wet = 0.7 * smooth(0.80, 1.0, front); }
    else { n.cloud = (w.kind == new_salt ? 0.34 : 0.14 + 0.60 * w.thaw) * front; n.dust = smooth(0.76, 1.0, front) * (w.kind == new_rust ? 1.0 - w.thaw : 0.6); n.wet = 0.8 * w.thaw * smooth(0.80, 0.98, front); }
    n.wind_mps = std::max(0.3, w.wind_mps * (0.8 + 0.9 * noise(t_s / 420.0, 1.5, seed + 4)) + 7.0 * std::max(n.dust, 0.4 * n.wet));
    return n;
}

// ---- Its ground.
struct NewGround {
    int kind{}, form{}; std::uint32_t seed{}; bool sea{}, lake{};      // lake: its sea is meltwater in the low ground
    double drop{};                       // how far above the 0 of its own ground it is measured, so that a lake's level is 0 too. 0: no low ground to hold one
    double roll{}, high{}, crater{}, dune{}, dune_m{}, dune_c{1.0}, dune_s{}, mesa{}, canyon{}, crack{}, level{};
};
namespace new_detail {
inline double crater_profile(double r) {   // r in radii: bowl, rim, and what was thrown out
    if (r >= 2.3) return 0.0;
    const double bowl = r < 1.0 ? -1.0 + 1.25 * r * r : 0.25 * std::pow(std::max(0.0, (2.3 - r) / 1.3), 3.0);
    return bowl;
}
inline double craters(const NewGround& g, double x, double z) {
    using namespace world_detail;
    double h = 0.0;
    for (const auto& [cell, share, n] : {std::tuple{46.0, 0.30, 51u}, std::tuple{170.0, 0.42, 52u}, std::tuple{640.0, 0.50, 53u}}) {
        const auto ci = static_cast<std::int64_t>(std::floor(x / cell)), cj = static_cast<std::int64_t>(std::floor(z / cell));
        for (auto j = cj - 1; j <= cj + 1; ++j) for (auto i = ci - 1; i <= ci + 1; ++i) {
            if (hash(i, j, g.seed + n) > share * g.crater) continue;
            const double size = cell * (0.10 + 0.32 * std::pow(hash(i, j, g.seed + n + 10), 2.0));
            const double cx = (static_cast<double>(i) + 0.5 + 0.5 * (hash(i, j, g.seed + n + 20) - 0.5)) * cell, cz = (static_cast<double>(j) + 0.5 + 0.5 * (hash(i, j, g.seed + n + 30) - 0.5)) * cell;
            const double r = std::hypot(x - cx, z - cz) / size;
            if (r < 2.3) h += 0.26 * size * (cell > 600.0 ? 0.55 : 1.0) * crater_profile(r);
        }
    }
    return h;
}
inline double stair(double v, double steps, double sharp) { const double k = std::floor(v * steps), f = v * steps - k; return (k + world_detail::smooth(0.5 - sharp, 0.5 + sharp, f)) / steps; }
}  // namespace new_detail
inline double new_coast_z(const NewGround& g, double x) {
    using namespace world_detail;
    return 92.0 + 15.0 * std::sin(x / 79.0 + 6.0 * hash(5, 1, g.seed)) + 8.0 * std::sin(x / 29.0) + 120.0 * lumps(x / 620.0, 0.5, 3, g.seed + 11);
}
// 0 to 1: the floor of a crack, where something else shows through.
inline double new_crack(const NewGround& g, double x, double z) {
    using namespace world_detail;
    if (g.crack <= 0.0) return 0.0;
    const double a = std::abs(noise(x / 130.0 + 0.25 * noise(x / 31.0, z / 31.0, g.seed + 61), z / 130.0, g.seed + 62)), b = std::abs(noise(x / 47.0, z / 47.0, g.seed + 63));
    return g.crack * std::max(smooth(0.040, 0.010, a), 0.55 * smooth(0.030, 0.008, b));
}
inline double new_height_raw(const NewGround& g, double x, double z) {
    using namespace world_detail;
    const double r = std::hypot(x, z);
    double h = g.roll * (4.5 * lumps(x / 170.0, z / 170.0, 3, g.seed + 21) + 1.1 * lumps(x / 37.0, z / 37.0, 2, g.seed + 22)) + 0.10 * g.roll * lumps(x / 6.0, z / 6.0, 2, g.seed + 23);
    if (g.high > 0.0 && r > 260.0) h += smooth(260.0, 3600.0, r) * g.high * std::pow(ridges(x / 1700.0, z / 1700.0, 6, g.seed + 24), 1.5);
    if (g.crater > 0.0) h += new_detail::craters(g, x, z);
    if (g.mesa > 0.0) {
        const double v = 0.5 + 0.75 * lumps(x / 330.0, z / 330.0, 4, g.seed + 25);
        h += g.mesa * smooth(70.0, 190.0, r) * new_detail::stair(std::clamp(v - 0.45, 0.0, 1.0) * 1.6, 4.0, 0.30);
    }
    if (g.canyon > 0.0) {
        const double c = std::abs(lumps(x / 520.0 + 0.21, z / 520.0, 4, g.seed + 26) - 0.16), wall = std::clamp((c - 0.02) / 0.15, 0.0, 1.0);
        h -= g.canyon * smooth(50.0, 130.0, r) * (1.0 - (0.35 * wall + 0.65 * new_detail::stair(wall, 5.0, 0.36)));
    }
    if (g.dune > 0.0) {
        const double along = x * g.dune_c + z * g.dune_s, across = -x * g.dune_s + z * g.dune_c;
        const double f = fract((along + 26.0 * lumps(across / 150.0, along / 300.0, 2, g.seed + 27)) / g.dune_m);
        const double up = f < 0.74 ? smooth(0.0, 0.74, f) : 1.0 - smooth(0.74, 1.0, f);
        h += g.dune * up * (0.45 + 0.55 * smooth(-0.35, 0.35, lumps(x / 210.0, z / 210.0, 2, g.seed + 28)));
    }
    if (g.crack > 0.0) {
        const double a = std::abs(noise(x / 130.0 + 0.25 * noise(x / 31.0, z / 31.0, g.seed + 61), z / 130.0, g.seed + 62));
        // Ice is squeezed up on both sides of a crack; on the ember the lava only sinks away.
        if (g.kind == new_ice) h += g.crack * (2.6 * std::exp(-std::pow((a - 0.065) / 0.030, 2.0)) - 1.3 * std::exp(-std::pow(a / 0.022, 2.0)));
        else h -= 0.5 * g.crack * smooth(0.045, 0.008, a);
    }
    if (g.sea && !g.lake) {
        const double in = new_coast_z(g, x) - z;
        if (in < 0.0) h = std::max(-40.0, -0.060 * -in - 0.00013 * in * in) - 0.2 * smooth(0.0, 30.0, -in) + 0.8 * smooth(10.0, 90.0, -in) * lumps(x / 41.0, z / 41.0, 3, g.seed + 29);
        else h = 0.070 * std::min(in, 34.0) + 4.5 * smooth(24.0, 200.0, in) + 0.022 * std::max(0.0, in - 190.0) + smooth(18.0, 150.0, in) * std::max(h, 0.18 * h);
    }
    return h + g.drop;
}
inline double new_height(const NewGround& g, double x, double z) {
    const double level = world_detail::smooth(26.0, 9.0, std::hypot(x, z));
    return level > 0.0 ? world_detail::mix(new_height_raw(g, x, z), g.level, 0.94 * level) : new_height_raw(g, x, z);
}
inline double new_slope(const NewGround& g, double x, double z) { const double e = 0.6; return std::hypot(new_height(g, x + e, z) - new_height(g, x - e, z), new_height(g, x, z + e) - new_height(g, x, z - e)) / (2.0 * e); }
inline NewGround new_ground(const NewWorldFacts& w, std::size_t site) {
    const auto& p = w.sites[site];
    NewGround g; g.kind = w.kind; g.form = p.form; g.seed = p.seed;
    auto s = static_cast<std::uint64_t>(p.seed);
    using new_detail::between;
    const double light = std::clamp(5.0 / w.gravity, 0.7, 1.8);   // little weight lets things stand higher
    g.roll = between(s, 0.7, 1.3); g.high = light * between(s, 260.0, 620.0);
    if (w.kind == new_ember) { g.crater = 0.35; g.crack = 1.0; }
    if (w.kind == new_ice) { g.crater = 0.18; g.crack = 1.0; }
    if (w.kind == new_rust) g.crater = 0.25;
    const double to = between(s, 0.0, 6.283); g.dune_c = std::cos(to); g.dune_s = std::sin(to); g.dune_m = between(s, 58.0, 96.0);
    switch (p.form) {
        case new_plain: g.roll *= w.kind == new_salt ? 0.10 : 0.55; if (w.kind == new_salt) g.mesa = 26.0 * light; break;
        case new_shore: g.sea = true; g.high *= 1.3; break;
        case new_heights: g.high *= 2.2; g.roll *= 1.9; break;
        case new_canyon: g.canyon = light * between(s, 24.0, 40.0); g.roll *= 0.6; break;
        case new_craters: g.crater = 1.0; g.roll *= 0.7; break;
        case new_dunes: g.dune = between(s, 4.5, 8.0); g.roll *= 0.6; break;
        default: g.roll *= 0.6; break;
    }
    g.level = std::max(new_height_raw(g, 0.0, 0.0), g.sea ? 2.5 : -1e9);
    return g;
}
// Stones, each where it always was.
inline constexpr double new_stone_cell_m = 7.0;
struct NewStone { double x{}, z{}, size{}, turn{}; };
inline bool new_stone_at(const NewGround& g, std::int64_t i, std::int64_t j, NewStone& out) {
    using namespace world_detail;
    static constexpr std::array<double, new_kind_count> share{{0.20, 0.05, 0.15, 0.22, 0.13, 0.17}};
    if (hash(i, j, g.seed + 71) > share[static_cast<std::size_t>(g.kind)] * (g.form == new_dunes ? 0.3 : 1.0)) return false;
    const double x = (static_cast<double>(i) + 0.1 + 0.8 * hash(i, j, g.seed + 72)) * new_stone_cell_m, z = (static_cast<double>(j) + 0.1 + 0.8 * hash(i, j, g.seed + 73)) * new_stone_cell_m;
    if (std::hypot(x, z) < 12.0) return false;
    out = {x, z, 0.16 + 1.9 * std::pow(hash(i, j, g.seed + 74), 4.0), 2.0 * pi * hash(i, j, g.seed + 75)};
    return new_slope(g, x, z) < 0.55 && (!g.sea || new_height(g, x, z) > -0.3);   // off a wall it has long rolled down
}
inline std::vector<NewStone> new_stones(const NewGround& g, double x0, double z0, double x1, double z1) {
    std::vector<NewStone> out;
    const auto cell = [](double v) { return static_cast<std::int64_t>(std::floor(v / new_stone_cell_m)); };
    for (auto j = cell(z0); j <= cell(z1); ++j) for (auto i = cell(x0); i <= cell(x1); ++i) if (NewStone t; new_stone_at(g, i, j, t)) out.push_back(t);
    return out;
}

// ---- What there is to find. Only where wheels can get to from the lander.
inline constexpr double new_roam_m = 460.0, new_steep = 0.62, new_wade_m = 0.35;
inline bool new_can_be(const NewGround& g, double x, double z) { return std::hypot(x, z) <= new_roam_m && (!g.sea || new_height(g, x, z) > -new_wade_m); }
// From the lander outward over ground a wheel can take, in squares, the nearest first.
inline constexpr int new_reach_half = 54; inline constexpr double new_reach_cell_m = 8.0;
struct NewReach {
    std::vector<double> high; std::vector<char> can; std::vector<std::pair<int, int>> cells;
    static std::size_t at(int i, int j) { return static_cast<std::size_t>((j + new_reach_half) * (2 * new_reach_half + 1) + i + new_reach_half); }
};
// The same over heights that are known already; nothing lower than `least` can be driven on.
inline void new_reach_from(NewReach& r, double least) {
    constexpr int half = new_reach_half; constexpr double cell = new_reach_cell_m;
    auto& high = r.high; auto& can = r.can; auto& next = r.cells; const auto at = NewReach::at;
    can.assign(high.size(), 0); next.clear();
    next.push_back({0, 0}); can[at(0, 0)] = 1;
    for (std::size_t n = 0; n < next.size(); ++n) {
        const auto [i, j] = next[n];
        for (const auto& [a, b] : {std::pair{1, 0}, std::pair{-1, 0}, std::pair{0, 1}, std::pair{0, -1}}) {
            const int p = i + a, q = j + b;
            if (std::abs(p) > half || std::abs(q) > half || can[at(p, q)] || std::hypot(p * cell, q * cell) > new_roam_m - 20.0) continue;
            if (std::abs(high[at(p, q)] - high[at(i, j)]) > 0.36 * cell || high[at(p, q)] < least) continue;
            can[at(p, q)] = 1; next.push_back({p, q});
        }
    }
}
inline NewReach new_reach(const NewGround& g) {
    constexpr int half = new_reach_half, wide = 2 * half + 1; constexpr double cell = new_reach_cell_m;
    NewReach r; r.high.resize(static_cast<std::size_t>(wide * wide));
    for (int j = -half; j <= half; ++j) for (int i = -half; i <= half; ++i) r.high[NewReach::at(i, j)] = new_height(g, i * cell, j * cell);
    new_reach_from(r, g.sea ? 0.5 : -1e18);
    return r;
}
struct NewSight { int kind{}; double x{}, z{}, y{}, turn{}, size{}; };
inline std::array<NewSight, new_sight_count> new_sights_make(const NewWorldFacts& w, std::size_t site) {
    using namespace world_detail;
    const auto g = new_ground(w, site);
    static constexpr std::array<std::array<int, 6>, new_kind_count> pools{{
        {{sight_vent, sight_glass, sight_pillars, sight_iron, sight_arch, sight_crystals}}, {{sight_crystals, sight_spring, sight_layers, sight_arch, sight_iron, sight_vent}},
        {{sight_layers, sight_spring, sight_pillars, sight_arch, sight_iron, sight_vent}}, {{sight_layers, sight_iron, sight_crystals, sight_arch, sight_pillars, sight_glass}},
        {{sight_vent, sight_crystals, sight_iron, sight_layers, sight_glass, sight_arch}}, {{sight_spring, sight_arch, sight_crystals, sight_layers, sight_vent, sight_iron}}}};
    auto pool = pools[static_cast<std::size_t>(w.kind)];
    std::uint64_t s = static_cast<std::uint64_t>(g.seed) ^ 0x5347u;
    for (std::size_t k = pool.size() - 1; k > 1; --k) std::swap(pool[k], pool[1 + new_detail::draw(s, 0, static_cast<unsigned>(k - 1))]);   // the first is the one this kind of world is for
    const auto reach = new_reach(g); const auto& high = reach.high; const auto& next = reach.cells;
    constexpr int half = new_reach_half; constexpr double cell = new_reach_cell_m; const auto at = NewReach::at;
    std::array<NewSight, new_sight_count> out;
    const double first = new_detail::part(s);
    for (std::size_t k = 0; k < out.size(); ++k) {
        // The nearest is in sight of the lander, the others farther and farther round it.
        const double want_a = 2.0 * pi * (first + 0.382 * static_cast<double>(k)), want_r = 62.0 + 76.0 * static_cast<double>(k);
        double least = 1e18; int bi = 0, bj = 0;
        for (const auto& [i, j] : next) {
            const double x = i * cell, z = j * cell, r = std::hypot(x, z);
            if (r < 34.0) continue;
            bool clear = true; for (std::size_t q = 0; q < k; ++q) clear = clear && std::hypot(out[q].x - x, out[q].z - z) > 45.0;
            if (!clear) continue;
            const double steep = std::max(std::abs(high[at(std::min(i + 1, half), j)] - high[at(std::max(i - 1, -half), j)]), std::abs(high[at(i, std::min(j + 1, half))] - high[at(i, std::max(j - 1, -half))])) / (2.0 * cell);
            const double off = std::hypot(x - want_r * std::cos(want_a), z - want_r * std::sin(want_a)) + 260.0 * steep;
            if (off < least) { least = off; bi = i; bj = j; }
        }
        out[k] = {pool[k], bi * cell, bj * cell, 0.0, 2.0 * pi * new_detail::part(s), new_detail::between(s, 0.85, 1.25)};
        out[k].y = new_height(g, out[k].x, out[k].z);
    }
    return out;
}
// What of a sight stands in the way of a wheel.
inline double new_sight_stem_m(const NewSight& t) {
    static constexpr std::array<double, new_sight_kinds> wide{{1.9, 2.3, 4.2, 0.0, 3.4, 3.6, 1.1, 1.8}};
    return wide[static_cast<std::size_t>(t.kind)] * t.size;
}
// Worked out once for each place: it takes a moment.
struct NewPlace { NewWorldFacts facts; NewGround ground; std::array<NewSight, new_sight_count> sights; };
// How high meltwater stands in the low ground of a cold, dry world, if it ever melts (docs/LAKES_MK1.md): as high
// as it can while the lander and all there is to find stay dry and can still be driven to. The place is then
// measured from there. Nothing of its shape changes, and where the low ground is too small nothing at all does.
inline constexpr int new_lake_least = 40, new_lake_most = 620;            // squares of 20 m
inline constexpr double new_lake_deep_m = 38.0;
inline constexpr int new_lake_half = 23, new_lake_wide = 2 * new_lake_half + 1; inline constexpr double new_lake_cell_m = 20.0;
// The largest of the waters, by squares deep enough for a diver. The others are ponds, and nothing is asked of them.
inline std::vector<char> new_lake_largest(const std::vector<double>& deep, double least) {
    std::vector<int> of(deep.size(), 0); std::vector<std::size_t> next; int ponds = 0, best = 0; std::size_t most = 0;
    for (std::size_t from = 0; from < deep.size(); ++from) {
        if (deep[from] < least || of[from]) continue;
        next.assign(1, from); of[from] = ++ponds;
        for (std::size_t n = 0; n < next.size(); ++n) {
            const auto c = next[n]; const int i = static_cast<int>(c) % new_lake_wide, j = static_cast<int>(c) / new_lake_wide;
            for (const auto& [a, b] : {std::pair{1, 0}, std::pair{-1, 0}, std::pair{0, 1}, std::pair{0, -1}}) {
                if (i + a < 0 || i + a >= new_lake_wide || j + b < 0 || j + b >= new_lake_wide) continue;
                const auto q = static_cast<std::size_t>((j + b) * new_lake_wide + i + a);
                if (deep[q] >= least && !of[q]) { of[q] = ponds; next.push_back(q); }
            }
        }
        if (next.size() > most) { most = next.size(); best = ponds; }
    }
    std::vector<char> out(deep.size(), 0);
    for (std::size_t c = 0; c < out.size(); ++c) out[c] = static_cast<char>(best > 0 && of[c] == best);
    return out;
}
inline void new_lake_fit(NewPlace& p) {
    if (p.facts.kind != new_rust) return;
    auto& g = p.ground; auto reach = new_reach(g); const auto dry = reach.cells.size();
    std::vector<double> squares;
    for (int j = -new_lake_half; j <= new_lake_half; ++j) for (int i = -new_lake_half; i <= new_lake_half; ++i) squares.push_back(std::hypot(i, j) * new_lake_cell_m <= new_roam_m ? new_height(g, i * new_lake_cell_m, j * new_lake_cell_m) : 1e9);
    double top = g.level - 2.5; for (const auto& t : p.sights) top = std::min(top, t.y - 0.8);
    for (int n = 0; n < 40; ++n, top -= 1.0) {
        int wet = 0; double deep = 0.0; std::vector<double> under;
        for (const double h : squares) { under.push_back(top - h); if (top - h >= 1.6) { ++wet; deep = std::max(deep, top - h); } }
        if (wet < new_lake_least) return;
        if (wet > new_lake_most || deep > new_lake_deep_m) continue;
        const auto one = new_lake_largest(under, 1.6); int lake = 0, a0 = new_lake_wide, a1 = 0, b0 = new_lake_wide, b1 = 0;
        for (int c = 0; c < static_cast<int>(one.size()); ++c) if (one[static_cast<std::size_t>(c)]) { ++lake; a0 = std::min(a0, c % new_lake_wide); a1 = std::max(a1, c % new_lake_wide); b0 = std::min(b0, c / new_lake_wide); b1 = std::max(b1, c / new_lake_wide); }
        if (lake < new_lake_least || std::max(a1 - a0, b1 - b0) < 10) continue;      // room for three samples far apart
        new_reach_from(reach, top + 0.5);
        bool all = reach.cells.size() * 5 > dry * 2;
        for (const auto& t : p.sights) all = all && reach.can[NewReach::at(static_cast<int>(std::lround(t.x / new_reach_cell_m)), static_cast<int>(std::lround(t.z / new_reach_cell_m)))];
        if (!all) continue;
        g.drop = -top; g.level += g.drop; for (auto& t : p.sights) t.y += g.drop;
        return;
    }
}
inline const NewPlace& new_place(std::int64_t seed, std::size_t world, std::size_t site) {
    static std::mutex lock; static std::map<std::tuple<std::int64_t, std::size_t, std::size_t>, NewPlace> known;
    const std::lock_guard<std::mutex> held(lock);
    auto it = known.find({seed, world, site});
    if (it == known.end()) {
        const auto facts = new_world_facts(seed, world);
        it = known.emplace(std::tuple{seed, world, site}, NewPlace{facts, new_ground(facts, site), new_sights_make(facts, site)}).first;
        new_lake_fit(it->second);
    }
    return it->second;
}
// The same place with water in its low ground.
inline const NewPlace& new_place_wet(std::int64_t seed, std::size_t world, std::size_t site) {
    const auto& dry = new_place(seed, world, site);
    static std::mutex lock; static std::map<std::tuple<std::int64_t, std::size_t, std::size_t>, NewPlace> known;
    const std::lock_guard<std::mutex> held(lock);
    auto it = known.find({seed, world, site});
    if (it == known.end()) { it = known.emplace(std::tuple{seed, world, site}, dry).first; it->second.ground.sea = it->second.ground.lake = true; it->second.facts.opened = true; }
    return it->second;
}
}  // namespace everward::simulation
