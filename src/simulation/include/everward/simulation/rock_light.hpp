#pragma once
// Reading a rock's light (docs/ROCK_LIGHT_MK1.md). Versioned gameplay model, not
// a calibrated instrument. Each mounted colour filter gives one exposure; the
// ratio between bands shows frost (blue-bright) and how far light travels inside
// the rock (glassy or not). Light says nothing about strength or conduction.
// Real limits kept: fewer pixels on the rock or fewer bands mean a wider error,
// and the true value always lies inside the error that is reported.
#include "everward/simulation/lens_component.hpp"
#include "everward/simulation/propellant_source.hpp"
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <string>
namespace everward::simulation {
inline constexpr double rock_light_field_rad = 1.43;    // the eye's field across, 82 degrees
inline constexpr double rock_light_min_px = 3.0;        // below this a rock is a smudge
inline constexpr double rock_light_setup_j = 200.0;
inline constexpr double rock_light_band_j = 150.0;      // per mounted filter
inline constexpr double rock_light_band_seconds = 6.0;
struct RockLightReading {
    std::string rock{};
    std::int64_t tick{0};
    int bands{0};
    int pixels{0};              // whole pixels across the rock
    double gas{0}, gas_error{0};        // mass fraction
    double clear{0}, clear_error{0};    // transmission, 0..1
    bool operator==(const RockLightReading&) const = default;
};
inline double rock_light_pixels(double feed_px, double radius_m, double distance_m) {
    return feed_px * 2.0 * std::atan(radius_m / std::max(distance_m, radius_m)) / rock_light_field_rad;
}
// 1 at the smallest readable image, falling to 0.12 once 50 pixels lie across the rock.
inline double rock_light_spread_v1(int bands, int pixels) {
    return std::clamp(6.0 / pixels, 0.12, 1.0) / std::sqrt(static_cast<double>(bands));
}
inline double rock_light_offset_v1(const std::string& what, const std::string& rock, int bands, int pixels) {
    const auto h = lens_hash("rock-light-v1:" + what + ":" + rock + ":" + std::to_string(bands) + ":" + std::to_string(pixels));
    return (static_cast<double>(h % 161u) - 80.0) / 100.0;  // -0.8..0.8 of the error
}
inline RockLightReading rock_light_reading_v1(const std::string& rock, std::int64_t tick, int bands, int pixels) {
    RockLightReading r{rock, tick, bands, pixels};
    const double spread = rock_light_spread_v1(bands, pixels);
    r.gas_error = std::ceil(0.05 * spread * 1000.0) / 1000.0;
    r.clear_error = std::ceil(0.30 * spread * 100.0) / 100.0;
    const auto shown = [&](double truth, double error, const char* what, double step) {
        const double v = std::round((truth + 0.9 * error * rock_light_offset_v1(what, rock, bands, pixels)) / step) * step;
        return std::clamp(v, 0.0, 1.0);
    };
    r.gas = shown(volatile_fraction_v1(rock), r.gas_error, "gas", 0.001);
    r.clear = shown(lens_transmission_v1(rock), r.clear_error, "clear", 0.01);
    return r;
}
// -1 no, 0 cannot tell yet, 1 yes: whether the whole error band clears a threshold.
inline int rock_light_verdict(double value, double error, double threshold) {
    return value - error >= threshold ? 1 : value + error < threshold ? -1 : 0;
}
inline std::string rock_light_words(const RockLightReading& r) {
    const int gas = rock_light_verdict(r.gas, r.gas_error, propellant_min_fraction);
    const int clear = rock_light_verdict(r.clear, r.clear_error, scan_crystal_min_transmission);
    std::string s = gas > 0 ? "frozen gas worth baking" : gas < 0 ? "too dry to bake" : "gas not settled";
    s += clear > 0 ? ", clear enough for the fine stage" : clear < 0 ? ", too cloudy for the fine stage" : ", clarity not settled";
    return s;
}
}  // namespace everward::simulation
