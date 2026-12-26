#pragma once
// Reaction Cell Mk I (docs/STRONG_PRESS_AND_REACTION_CELL_MK1.md). Versioned
// gameplay balance proposal (v1). A 1 g spot of an intact specimen is heated to
// 900 K twice: first in vacuum, then in 2 g of the probe's own rock gas (mostly
// steam). Weight lost in vacuum is physical: gas leaving the rock. Weight gained
// in the gas is chemical: oxygen taken up from it, with heat given off.
#include "everward/simulation/propellant_source.hpp"
#include <cstdint>
#include <string>
namespace everward::simulation {
inline constexpr double reaction_test_j = 900.0;      // 1 g through 600 K, twice, with losses
inline constexpr double reaction_gas_kg = 0.002;
inline constexpr double reaction_peak_k = 900.0;
inline constexpr double reaction_spot_mg = 1000.0;
inline constexpr double reaction_balance_mg = 1.0;    // smaller changes are not resolved
inline constexpr double reaction_heat_j_mg = 2.4;     // iron and steam to magnetite, per mg of oxygen
inline std::uint32_t reaction_hash_v1(const std::string& source_id) {
    std::uint32_t h = 2166136261u;
    for (unsigned char c : std::string("reaction-v1:") + material_source_key(source_id)) { h ^= c; h *= 16777619u; }
    return h;
}
struct ReactionReading { double loss_mg{}, gain_mg{}, heat_j{}, onset_k{}; };
// A conducting rock carries metal, which steam oxidizes. Most insulating rock is
// oxidized already; some still holds a little that can react.
inline ReactionReading reaction_reading_v1(const std::string& source_id, bool conducts) {
    const auto h = reaction_hash_v1(source_id);
    ReactionReading r;
    r.loss_mg = reaction_spot_mg * outgas_measured_fraction_v1(source_id);
    r.gain_mg = conducts ? 40.0 + static_cast<double>(h % 121u) : h % 5u < 3u ? 0.0 : 5.0 + static_cast<double>((h >> 8) % 26u);
    r.heat_j = r.gain_mg * reaction_heat_j_mg;
    r.onset_k = r.gain_mg > 0.0 ? 550.0 + static_cast<double>((h >> 16) % 251u) : 0.0;
    return r;
}
}  // namespace everward::simulation
