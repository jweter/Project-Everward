#pragma once
// Flight Recovery Mk I slice 5A (docs/FLIGHT_RECOVERY_MK1.md). Versioned
// gameplay balance proposal (v1).
//
// A cold-gas hop needs kilograms of gas, but one specimen yields grams. The
// sealed fixture therefore also bakes drilled outcrop rock (bulk:<outcrop>)
// from probe storage, one 0.25 kg batch at a time (half that for very gas-rich rock), at the same 373 K and
// with the same energy model as specimen capture (propellant_source.hpp).
// Only an outcrop whose own sample was outgas-tested as gas-rich qualifies:
// the yield is the measured fraction, never an assumed one. Mass is
// conserved: rock in = gas to propellant:gas + degassed:<outcrop> rock.
#include "everward/simulation/propellant_source.hpp"
#include <cstdint>
#include <string>

namespace everward::simulation {
// Half a drill pass: about 45 kJ of heat plus ~34 kJ of CPU and sensor load
// over the bake, so one batch fits a full 120 kJ opening battery in darkness.
inline constexpr double bulk_degas_batch_kg = 0.25;
// Very gas-rich rock (outcrop E) takes so much heat that a full batch could
// never fit the opening battery, so it is baked half a batch at a time.
inline constexpr double bulk_degas_full_batch_max_j = 65000.0;
inline double bulk_degas_batch_kg_v1(const std::string& outcrop) {
    return capture_energy_j_v1(outcrop, bulk_degas_batch_kg) > bulk_degas_full_batch_max_j ? bulk_degas_batch_kg / 2
                                                                                           : bulk_degas_batch_kg;
}
inline constexpr double bulk_degas_power_w = 100.0; // slow bake of loose rock
inline std::string degassed_rock_lot(const std::string& outcrop) { return "degassed:" + outcrop; }
inline bool degassed_reserved(const std::string& lot) { return lot.starts_with("degassed:"); }

struct BulkDegasBatch {
    std::string outcrop_id;
    double rock_kg{};
    double gas_kg{};
    double energy_j{};
    std::int64_t start_tick{};
    std::int64_t end_tick{};
};
inline double bulk_degas_gas_kg_v1(const std::string& outcrop, double rock_kg) {
    return capture_gas_kg_v1(outcrop, rock_kg);
}
inline double bulk_degas_energy_j_v1(const std::string& outcrop, double rock_kg) {
    return capture_energy_j_v1(outcrop, rock_kg);
}
// Shortest possible batch at the fixture's heater power, in seconds.
inline double bulk_degas_seconds_v1(const std::string& outcrop, double rock_kg) {
    return bulk_degas_energy_j_v1(outcrop, rock_kg) / bulk_degas_power_w;
}
// Measured fraction worth baking: the specimen capture threshold.
inline bool bulk_degas_worthwhile_v1(const std::string& outcrop) {
    return outgas_measured_fraction_v1(outcrop) >= propellant_min_fraction;
}
}  // namespace everward::simulation
