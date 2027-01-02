#pragma once
// Other Stars Mk I (docs/OTHER_STARS_MK1.md): which suns lie round ours, and what belongs to each.
// Stars come from the astronomical catalog, sector by sector, so there is no last one and nothing is
// made before somebody asks. Ours lies at the origin. The worlds of a star are those of new_ground.hpp
// under a seed of the star's own, so a place there keeps its identity as one at home does.
#include <algorithm>
#include <array>
#include <cmath>
#include <string>
#include <vector>
#include "everward/simulation/astronomical_catalog.hpp"
#include "everward/simulation/new_ground.hpp"
namespace everward::simulation {
inline constexpr int new_stars_version = 1;
inline constexpr double new_sector_ly = 9.0;             // the edge of one sector of the catalog
inline constexpr double new_star_least_ly = 3.2;         // ours has no neighbour nearer than this
inline constexpr int new_star_reach = 1000;              // sectors out from ours in which positions stay exact enough

struct NewStar {
    std::string address{}, call{};
    astronomy::Coordinate sector{};                      // counted from ours
    unsigned slot{};
    double x{}, y{}, z{}, ly{};                          // from our sun, light years
    astronomy::SpectralClass kind{};
    double mass{}, radius{}, light{}, temperature_k{};   // of our sun's; kelvin
    int worlds{};                                        // how many go round it that could be landed on
    std::int64_t seed{};                                 // for new_world_facts and all that follows from it
};

namespace new_detail {
inline std::uint64_t star_key(const astronomy::SystemAddress& a, std::uint64_t domain) {
    auto s = astronomy::catalog_detail::key(a, 0x4556535441523031ULL);   // EVSTAR01
    astronomy::catalog_detail::absorb(s, static_cast<std::uint64_t>(new_stars_version));
    astronomy::catalog_detail::absorb(s, domain);
    return s;
}
// Ours lies half way out in the plane of its galaxy.
inline astronomy::SectorAddress star_sector(std::int64_t seed, const astronomy::Coordinate& from_ours) {
    const astronomy::Address galaxy{seed, astronomy::catalog_version, {}};
    const auto out = static_cast<std::int64_t>(astronomy::generate_galaxy(galaxy).radius_cells / 2);
    return {galaxy, {out + from_ours.x, from_ours.y, from_ours.z}};
}
}  // namespace new_detail

// Colour letter, and a number nobody else within a few hundred light years is likely to have.
inline constexpr std::array<char, 7> new_star_letters{{'M', 'K', 'G', 'F', 'A', 'B', 'O'}};

inline std::vector<NewStar> new_stars_in(std::int64_t seed, const astronomy::Coordinate& sector) {
    using namespace new_detail;
    std::vector<NewStar> out;
    for (const auto c : {sector.x, sector.y, sector.z}) if (c < -new_star_reach || c > new_star_reach) return out;
    const auto cell = star_sector(seed, sector);
    const auto many = astronomy::generate_sector(cell).system_count;
    for (unsigned slot = 0; slot < many; ++slot) {
        const auto system = astronomy::generate_system({cell, slot});
        if (!system) continue;
        auto s = star_key(system->address, 1);
        NewStar n;
        n.sector = sector; n.slot = slot; n.address = system->id;
        n.x = (static_cast<double>(sector.x) + part(s) - 0.5) * new_sector_ly;
        n.y = (static_cast<double>(sector.y) + part(s) - 0.5) * new_sector_ly;
        n.z = (static_cast<double>(sector.z) + part(s) - 0.5) * new_sector_ly;
        n.ly = std::sqrt(n.x * n.x + n.y * n.y + n.z * n.z);
        if (n.ly < new_star_least_ly) continue;
        const auto& star = system->star;
        n.kind = star.spectral_class; n.mass = star.mass_milli_solar / 1000.0; n.radius = star.radius_milli_solar / 1000.0;
        n.light = static_cast<double>(star.luminosity_milli_solar) / 1000.0; n.temperature_k = star.temperature_k;
        n.worlds = static_cast<int>(std::min<std::size_t>(system->planets.size(), new_world_count));
        n.call = std::string(1, new_star_letters[static_cast<std::size_t>(n.kind)]) + " " + std::to_string(draw(s, 100, 9999));
        n.seed = new_sun_seed({false, static_cast<int>(n.kind), n.light, n.mass, n.worlds}, star_key(system->address, 2));
        out.push_back(std::move(n));
    }
    return out;
}

// All within some light years of a point, nearest first. Equal ones go by their address.
inline std::vector<NewStar> new_stars_near(std::int64_t seed, double x, double y, double z, double within_ly) {
    std::vector<NewStar> out;
    within_ly = std::clamp(within_ly, 0.0, 60.0);
    const auto from = [&](double v) { return static_cast<std::int64_t>(std::floor((v - within_ly) / new_sector_ly + 0.5)); };
    const auto to = [&](double v) { return static_cast<std::int64_t>(std::floor((v + within_ly) / new_sector_ly + 0.5)); };
    const auto away = [&](const NewStar& n) { return std::hypot(n.x - x, n.y - y, n.z - z); };
    for (auto c = from(z); c <= to(z); ++c) for (auto b = from(y); b <= to(y); ++b) for (auto a = from(x); a <= to(x); ++a)
        for (auto& n : new_stars_in(seed, {a, b, c})) if (away(n) <= within_ly) out.push_back(std::move(n));
    std::sort(out.begin(), out.end(), [&](const NewStar& a, const NewStar& b) { const double p = away(a), q = away(b); return p != q ? p < q : a.address < b.address; });
    return out;
}

// A world as warm as one at this distance from our sun goes round so far from that one.
inline double new_star_orbit_au(const NewStar& s, double home_au) { return home_au * std::sqrt(s.light); }
// How wide the star stands in the sky there, against our sun seen from a world as warm.
inline double new_star_wide(const NewStar& s) { return s.radius / std::sqrt(s.light); }
}  // namespace everward::simulation
