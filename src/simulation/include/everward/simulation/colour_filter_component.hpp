#pragma once
// Colour Filter Wheel Mk I (docs/COLOUR_FILTER_WHEEL_MK1.md). Versioned gameplay
// fixture and balance proposal, not a real optical standard. Filters are cut
// from a cast blank and mounted in front of the monochrome detector; one
// exposure per filter, so colour is only valid while the probe is stationary.
#include "everward/simulation/lens_component.hpp"
#include <array>
#include <string>
namespace everward::simulation {
inline constexpr double filter_feed_kg = 0.005;   // 5 g of blank -> one 5 g filter disc
inline constexpr double filter_min_selectivity = 0.25;
inline constexpr int filter_band_count = 3;       // red, green, blue; 3 = neutral (no band)
inline constexpr std::array<double,3> filter_work_j{40,300,100};
inline constexpr std::array<const char*,3> filter_question{"measure_filter","cut_filter","install_filter"};
inline constexpr std::array<const char*,3> filter_operation{
    "Measure the cast blank's colour transmission",
    "Cut and polish a colour filter disc",
    "Mount the filter in the optical head's wheel"};
inline constexpr std::array<const char*,4> filter_band_name{"red","green","blue","neutral"};
// Coated colour glass (docs/COATED_COLOUR_GLASS_MK1.md): three discs of clear glass, each
// with its own stack of thin films, laid down in the vacuum outside. The films pass one
// colour and mirror the others away by interference, so no coloured rock is needed.
inline constexpr const char* coat_question = "coat_filters";
inline constexpr const char* coat_operation = "Coat clear glass with thin films for red, green and blue";
inline constexpr int coat_job_stage = 40;
inline constexpr double coat_work_j = 900.0;        // three discs: cut, coat, fit
inline constexpr double coat_feed_kg = 3.0 * filter_feed_kg;
inline constexpr double coat_selectivity = 0.55;    // thin films split colours better than most tinted rock
inline std::string campaign_filter_lot(const std::string& lot) { return "campaign-filter:" + lot; }
inline bool filter_reserved(const std::string& lot) { return lot.starts_with("campaign-filter:"); }
// Preferred band of the source's glass (0 red, 1 green, 2 blue, 3 none).
inline int filter_band_v1(const std::string& source_id) {
    return static_cast<int>(lens_hash("filter-band-v1:" + material_source_key(source_id)) % 4u);
}
// Best-band transmission minus the mean of the other two bands, 0..0.60.
inline double filter_selectivity_v1(const std::string& source_id) {
    return static_cast<double>(lens_hash("filter-selectivity-v1:" + material_source_key(source_id)) % 61u) / 100.0;
}
inline bool filter_screen_pass(const std::string& source_id, const TrayStage& s) {
    return filter_band_v1(source_id) < filter_band_count && s.measurement >= filter_min_selectivity;
}
// Cast-blank mass expected in storage after the recorded lens and filter stages.
inline double optical_cast_remaining_kg(double collected_kg, std::size_t lens_stages, std::size_t filter_stages, bool coated = false) {
    return lens_cast_remaining_kg(collected_kg, lens_stages) - (filter_stages >= 2 ? filter_feed_kg : 0.0) - (coated ? coat_feed_kg : 0.0);
}
}  // namespace everward::simulation
