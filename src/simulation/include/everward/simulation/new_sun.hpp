#pragma once
// What kind of sun a seed belongs to (docs/OTHER_STARS_MK1.md). The seed of our own worlds is a plain
// number. That of another star carries the star in it: its colour, light, mass and how many worlds go
// round it, so that everything made from the seed knows its sun without asking anybody.
#include <algorithm>
#include <cmath>
#include <cstdint>
namespace everward::simulation {
struct NewSun {
    bool ours{true};
    int kind{2};                          // astronomy::SpectralClass: M K G F A B O
    double light{1.0}, mass{1.0};         // of our sun's
    int worlds{8};
};
namespace new_detail {
inline constexpr std::uint64_t sun_tag = 1ULL << 61U;
inline std::uint64_t sun_step(double v, double least, double most, std::uint64_t steps) {   // on a log scale
    return static_cast<std::uint64_t>(std::lround(std::clamp(std::log(std::max(v, 1e-12) / least) / std::log(most / least), 0.0, 1.0) * static_cast<double>(steps)));
}
inline double sun_value(std::uint64_t n, double least, double most, std::uint64_t steps) { return least * std::pow(most / least, static_cast<double>(n) / static_cast<double>(steps)); }
}  // namespace new_detail
inline std::int64_t new_sun_seed(const NewSun& s, std::uint64_t any) {
    using namespace new_detail;
    return static_cast<std::int64_t>(sun_tag | (static_cast<std::uint64_t>(s.kind & 7) << 58U) | (sun_step(s.light, 1e-5, 1e7, 1023) << 48U) |
        (sun_step(s.mass, 0.05, 200.0, 255) << 40U) | (static_cast<std::uint64_t>(s.worlds & 15) << 36U) | (any & 0xFFFFFFFFFULL));
}
inline NewSun new_sun_of(std::int64_t seed) {
    using namespace new_detail;
    const auto v = static_cast<std::uint64_t>(seed);
    if (seed <= 0 || !(v & sun_tag)) return {};
    return {false, static_cast<int>((v >> 58U) & 7U), sun_value((v >> 48U) & 1023U, 1e-5, 1e7, 1023), sun_value((v >> 40U) & 255U, 0.05, 200.0, 255), static_cast<int>((v >> 36U) & 15U)};
}
// How much longer a year is there on a world that is as warm as one at home: farther out round a bright
// sun, nearer to a faint one, and then Kepler's third law. Held within what somebody can live to see.
inline double new_sun_year(const NewSun& s) { return s.ours ? 1.0 : std::clamp(std::pow(s.light, 0.75) / std::sqrt(s.mass), 0.2, 4.0); }
}  // namespace everward::simulation
