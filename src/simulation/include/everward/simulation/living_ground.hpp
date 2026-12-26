#pragma once
// The ground of the first living world (docs/LIVING_WORLD_MK1.md): its year, its weather, the land
// round the landing place and what grows there. Pure functions of place and time, so nothing here
// is saved and a long step sees the same world as many short ones. Balance v1.
//
// Metres. x is east, z is south, and the sea level is 0. The landing place is at the middle.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <numbers>
#include <vector>

namespace everward::simulation {
inline constexpr double world_day_s = 1200.0;            // the game's clock is quick everywhere: the moon's day is 600 s
inline constexpr double world_days = 24.0;               // in a year
inline constexpr double world_year_s = world_day_s * world_days;
inline constexpr double world_tilt_deg = 28.0;
inline constexpr double world_site_deg = 44.0;           // north
inline constexpr double world_radius_km = 3700.0;
inline constexpr double world_gravity = 4.6;             // m/s2
inline constexpr double world_air_bar = 2.6;
inline constexpr double world_roam_m = 460.0;            // the rover hears the ship this far from the lander

namespace world_detail {
inline constexpr double pi = std::numbers::pi;
inline double smooth(double a, double b, double x) { const double t = std::clamp((x - a) / (b - a), 0.0, 1.0); return t * t * (3.0 - 2.0 * t); }
inline double mix(double a, double b, double t) { return a + (b - a) * t; }
inline double fract(double x) { return x - std::floor(x); }
inline double hash(std::int64_t x, std::int64_t z, std::uint32_t seed) {
    auto h = static_cast<std::uint32_t>(x) * 374761393u + static_cast<std::uint32_t>(z) * 668265263u + seed * 2246822519u;
    h = (h ^ (h >> 13)) * 1274126177u; h ^= h >> 16; h *= 2654435769u; h ^= h >> 15;
    return static_cast<double>(h) / 4294967295.0;
}
// Smooth lumps between -1 and 1.
inline double noise(double x, double z, std::uint32_t seed) {
    const double fx = std::floor(x), fz = std::floor(z);
    const auto ix = static_cast<std::int64_t>(fx), iz = static_cast<std::int64_t>(fz);
    const double tx = x - fx, tz = z - fz;
    const auto slope = [&](std::int64_t i, std::int64_t j, double dx, double dz) { const double a = 2.0 * pi * hash(i, j, seed); return std::cos(a) * dx + std::sin(a) * dz; };
    const double u = tx * tx * tx * (tx * (tx * 6.0 - 15.0) + 10.0), v = tz * tz * tz * (tz * (tz * 6.0 - 15.0) + 10.0);
    return 1.5 * mix(mix(slope(ix, iz, tx, tz), slope(ix + 1, iz, tx - 1.0, tz), u), mix(slope(ix, iz + 1, tx, tz - 1.0), slope(ix + 1, iz + 1, tx - 1.0, tz - 1.0), u), v);
}
inline double lumps(double x, double z, int octaves, std::uint32_t seed) {
    double sum = 0.0, high = 1.0, all = 0.0;
    for (int i = 0; i < octaves; ++i) { sum += high * noise(x, z, seed + static_cast<std::uint32_t>(i)); all += high; high *= 0.5; const double nx = 1.6 * x + 1.2 * z; z = 1.6 * z - 1.2 * x; x = nx; }
    return sum / all;
}
inline double ridges(double x, double z, int octaves, std::uint32_t seed) {
    double sum = 0.0, high = 1.0, all = 0.0, last = 1.0;
    for (int i = 0; i < octaves; ++i) {
        const double n = std::pow(1.0 - std::min(1.0, std::abs(noise(x, z, seed + static_cast<std::uint32_t>(i)))), 2.0) * last;
        sum += high * n; all += high; last = std::clamp(n * 1.6, 0.0, 1.0); high *= 0.5;
        const double nx = 1.6 * x + 1.2 * z; z = 1.6 * z - 1.2 * x; x = nx;
    }
    return sum / all;
}
}  // namespace world_detail

// ---- The year. 0 is the day in spring when light and dark are as long as each other.
inline double world_year(double t_s) { return world_detail::fract(t_s / world_year_s); }
inline double world_sun_lat(double year) { return world_tilt_deg * world_detail::pi / 180.0 * std::sin(2.0 * world_detail::pi * year); }
// Seasons go by the warmth, and the warmth comes after the light. 0 spring, 1 summer, 2 autumn, 3 winter.
inline int world_season(double year) { return static_cast<int>(world_detail::fract(year + 0.03) * 4.0) & 3; }
// Sunlight on level ground through a day, as a share of straight sunlight all day long.
inline double world_day_light(double lat, double sun_lat) {
    const double x = std::clamp(-std::tan(lat) * std::tan(sun_lat), -1.0, 1.0), h = std::acos(x);
    return std::max(0.0, (h * std::sin(lat) * std::sin(sun_lat) + std::cos(lat) * std::cos(sun_lat) * std::sin(h)) / world_detail::pi);
}
// The mean of a day by the sea, in degrees C. Air and sea give back late what they took in.
inline double world_mean_c(double lat, double year) {
    double all = 0.0;
    for (int i = 0; i < 16; ++i) all += world_day_light(lat, world_sun_lat((i + 0.5) / 16.0)) / 16.0;
    return -36.0 - 16.0 * world_detail::smooth(0.95, 1.40, std::abs(lat)) + 208.0 * all + 88.0 * (world_day_light(lat, world_sun_lat(year - 0.085)) - all);
}
struct WorldSun { double east{}, up{}, north{}; };
inline WorldSun world_sun(double t_s, double lat_deg = world_site_deg) {
    const double lat = lat_deg * world_detail::pi / 180.0, d = world_sun_lat(world_year(t_s)), h = 2.0 * world_detail::pi * (world_detail::fract(t_s / world_day_s) - 0.5);
    return {-std::cos(d) * std::sin(h), std::sin(lat) * std::sin(d) + std::cos(lat) * std::cos(d) * std::cos(h), std::cos(lat) * std::sin(d) - std::sin(lat) * std::cos(d) * std::cos(h)};
}

// What the year has done to the landing place by now.
struct WorldYear { double mean_c{}, snow_m{}, ice{}, leaf{}, turn{}; };   // ice and leaf: 0 to 1. turn: how far the leaves have turned
inline const std::vector<WorldYear>& world_year_table() {
    static const std::vector<WorldYear> table = [] {
        constexpr int n = 480;
        std::vector<WorldYear> out(n);
        WorldYear w; double sea = 5.0; bool ripe = false;
        for (int i = 0; i < 3 * n; ++i) {
            const double year = static_cast<double>(i % n) / n, dt = 1.0 / n;
            const double c = world_mean_c(world_site_deg * world_detail::pi / 180.0, year);
            const bool falling = c < world_mean_c(world_site_deg * world_detail::pi / 180.0, year - 0.02);
            w.mean_c = c; sea += (c - sea) * 12.0 * dt;
            w.snow_m = std::clamp(w.snow_m + dt * (c < 0.5 ? 2.2 * std::min(1.0, 0.4 + (0.5 - c) / 6.0) : -3.0 * (c - 0.5)), 0.0, 0.7);
            w.ice = std::clamp(w.ice + dt * (sea < 0.5 ? 9.0 : -12.0), 0.0, 1.0);
            if (!falling && c > 6.0) { if (!ripe) w.turn = 0.0; w.leaf = std::min(1.0, w.leaf + 9.0 * dt); if (w.leaf >= 1.0) ripe = true; }
            if (falling && c < 11.0) { w.turn = std::min(1.0, w.turn + 11.0 * dt); if (w.turn > 0.75) w.leaf = std::max(0.0, w.leaf - 10.0 * dt); ripe = false; }
            out[static_cast<std::size_t>(i % n)] = w;
        }
        return out;
    }();
    return table;
}
inline WorldYear world_year_now(double t_s) {
    const auto& t = world_year_table();
    const double at = world_year(t_s) * static_cast<double>(t.size()), f = world_detail::fract(at);
    const auto &a = t[static_cast<std::size_t>(at) % t.size()], &b = t[(static_cast<std::size_t>(at) + 1) % t.size()];
    const auto m = [&](double x, double y) { return world_detail::mix(x, y, f); };
    return {m(a.mean_c, b.mean_c), m(a.snow_m, b.snow_m), m(a.ice, b.ice), m(a.leaf, b.leaf), b.turn < a.turn ? a.turn : m(a.turn, b.turn)};
}

struct WorldWeather { double cloud{}, wet{}, wind_mps{}, wind_to{}, air_c{}; bool snowing{}; };
inline WorldWeather world_weather(double t_s) {
    using namespace world_detail;
    WorldWeather w;
    const double front = 0.5 + 0.62 * noise(t_s / 700.0, 3.5, 71) + 0.18 * noise(t_s / 160.0, 9.5, 72);
    w.cloud = std::clamp(0.12 + 0.88 * front, 0.05, 1.0);
    w.wet = smooth(0.72, 0.95, front);
    w.wind_mps = std::max(0.6, 3.2 + 3.0 * noise(t_s / 420.0, 1.5, 73) + 3.5 * w.wet);
    w.wind_to = 0.7 + 0.8 * noise(t_s / 1500.0, 5.5, 74);
    const double h = 2.0 * pi * (fract(t_s / world_day_s) - 0.5);
    w.air_c = world_year_now(t_s).mean_c + 5.0 * (1.0 - 0.6 * w.cloud) * std::cos(h - 0.7) - 1.5 * w.wet;
    w.snowing = w.wet > 0.02 && w.air_c < 1.0;
    return w;
}

// ---- The land.
inline double world_coast_z(double x) {   // the sea begins south of this
    using namespace world_detail;
    const double cape = 175.0 * std::exp(-std::pow((x - 330.0) / 120.0, 2.0)) + 120.0 * std::exp(-std::pow((x + 420.0) / 150.0, 2.0));
    return 104.0 + 16.0 * std::sin(x / 83.0) + 9.0 * std::sin(x / 31.0 + 1.0) + cape + 90.0 * lumps(x / 900.0, 0.5, 3, 11);
}
inline double world_brook_x(double z) { return -78.0 + 26.0 * std::sin(z / 66.0) + 11.0 * std::sin(z / 27.0 + 2.0) + 60.0 * std::sin(z / 520.0); }
struct WorldStack { double x, z, wide, high; };
inline constexpr std::array<WorldStack, 6> world_stacks{{{128.0, 214.0, 17.0, 31.0}, {162.0, 246.0, 11.0, 19.0}, {92.0, 262.0, 8.0, 12.0}, {-190.0, 300.0, 21.0, 27.0}, {-150.0, 330.0, 9.0, 13.0}, {232.0, 398.0, 24.0, 44.0}}};
inline double world_height(double x, double z) {
    using namespace world_detail;
    const double in = world_coast_z(x) - z;                     // how far inland, about
    double h = 0.0;
    if (in < 0.0) h = std::max(-34.0, -0.055 * -in - 0.00012 * in * in) - 0.25 * smooth(0.0, 30.0, -in) + 0.8 * smooth(10.0, 90.0, -in) * lumps(x / 38.0, z / 38.0, 3, 21);
    else {
        h = 0.075 * std::min(in, 30.0) + 5.5 * smooth(25.0, 190.0, in) + 0.030 * std::max(0.0, in - 190.0);
        h += smooth(20.0, 120.0, in) * (1.5 * lumps(x / 60.0, z / 60.0, 3, 22) + 0.16 * lumps(x / 7.0, z / 7.0, 2, 23));
        if (in > 170.0) h += smooth(170.0, 700.0, in) * 34.0 * (0.35 + lumps(x / 330.0, z / 330.0, 4, 24));
        if (in > 650.0) h += smooth(650.0, 3200.0, in) * (260.0 + 1050.0 * std::pow(ridges(x / 1900.0, z / 1900.0, 6, 25), 1.5));
        // The capes break off as cliffs.
        const double cape = smooth(250.0, 330.0, x) * smooth(520.0, 420.0, x) + smooth(-330.0, -400.0, x) * smooth(-620.0, -480.0, x);
        if (cape > 0.0) h += cape * 24.0 * smooth(6.0, 34.0, in + 7.0 * lumps(x / 17.0, z / 17.0, 3, 26)) * smooth(520.0, 160.0, in);
        // Level where the lander comes down.
        h = mix(h, 5.6, 0.85 * smooth(26.0, 8.0, std::hypot(x, z)));
        // The brook, in a shallow valley of its own.
        const double side = x - world_brook_x(z), deep = smooth(0.0, 26.0, in);
        const double bed = std::max(0.02, 0.020 * in + 0.045 * std::max(0.0, in - 260.0)) - 0.55;
        const double cut = deep * std::exp(-std::pow(side / 15.0, 2.0)) * smooth(1500.0, 900.0, in);
        if (std::abs(side) < 60.0) h = mix(h, std::min(h, bed + 0.9 + 0.012 * side * side), cut);
        h = mix(h, std::min(h, bed), deep * smooth(7.0, 3.4, std::abs(side)) * smooth(1500.0, 900.0, in));
    }
    for (const auto& s : world_stacks) {
        if (std::abs(x - s.x) > 1.9 * s.wide || std::abs(z - s.z) > 1.9 * s.wide) continue;
        const double r = std::hypot(x - s.x, z - s.z) / s.wide;
        const double edge = r + 0.24 * lumps(x / 7.0, z / 7.0, 3, 27);
        h = std::max(h, mix(-9.0, s.high * (1.0 - 0.10 * r + 0.05 * noise(x / 3.0, z / 3.0, 28)), smooth(1.12, 0.62, edge)));
    }
    return h;
}
// Where the brook's water stands; below the ground where there is none.
inline double world_brook_y(double z) { const double in = world_coast_z(world_brook_x(z)) - z; return in < 0.0 ? -1.0 : std::max(0.02, 0.020 * in + 0.045 * std::max(0.0, in - 260.0)) - 0.24; }
inline double world_slope(double x, double z) { const double e = 0.6; return std::hypot(world_height(x + e, z) - world_height(x - e, z), world_height(x, z + e) - world_height(x, z - e)) / (2.0 * e); }

// ---- What stands on it. Kind 0 parasol tree, 1 bladder tree, 2 stone.
struct WorldTree { int kind{}; double x{}, z{}, size{}, turn{}; };
inline double world_wood(double x, double z) {   // how much forest there is
    using namespace world_detail;
    const double in = world_coast_z(x) - z;
    return smooth(120.0, 210.0, in + 60.0 * lumps(x / 90.0, z / 90.0, 3, 31)) * smooth(1700.0, 1100.0, in) * smooth(9.0, 26.0, std::abs(x - world_brook_x(z)));
}
inline constexpr double world_tree_cell_m = 9.0;
inline bool world_tree_at(std::int64_t i, std::int64_t j, WorldTree& out) {
    using namespace world_detail;
    const double x = (static_cast<double>(i) + 0.12 + 0.76 * hash(i, j, 41)) * world_tree_cell_m, z = (static_cast<double>(j) + 0.12 + 0.76 * hash(i, j, 42)) * world_tree_cell_m;
    if (std::hypot(x, z) < 24.0 || std::abs(x - world_brook_x(z)) < 8.0) return false;
    const double in = world_coast_z(x) - z, pick = hash(i, j, 43), wood = world_wood(x, z);
    if (in < 4.0) return false;
    if (pick < 0.62 * wood + 0.012 * smooth(30.0, 60.0, in)) out = {hash(i, j, 44) < 0.72 ? 0 : 1, x, z, 0.85 + 1.25 * std::pow(hash(i, j, 45), 1.6), 2.0 * pi * hash(i, j, 46)};
    else if (pick > 0.955) out = {2, x, z, 0.35 + 1.5 * std::pow(hash(i, j, 45), 3.0), 2.0 * pi * hash(i, j, 46)};
    else return false;
    return world_slope(x, z) < 0.75 && world_height(x, z) > 0.6;
}
inline std::vector<WorldTree> world_trees(double x0, double z0, double x1, double z1) {
    std::vector<WorldTree> out;
    const auto cell = [](double v) { return static_cast<std::int64_t>(std::floor(v / world_tree_cell_m)); };
    for (auto j = cell(z0); j <= cell(z1); ++j) for (auto i = cell(x0); i <= cell(x1); ++i) if (WorldTree t; world_tree_at(i, j, t)) out.push_back(t);
    return out;
}
inline double world_stem_m(const WorldTree& t) { return t.kind == 0 ? 0.42 * t.size : t.kind == 1 ? 0.55 * t.size : 0.85 * t.size; }
}  // namespace everward::simulation
