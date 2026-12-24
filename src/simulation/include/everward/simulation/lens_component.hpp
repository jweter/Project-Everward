#pragma once
#include "everward/simulation/material_source.hpp"
// Optical Lens Mk I (docs/OPTICAL_LENS_MK1.md). Versioned gameplay fixture and
// balance proposal, not a real optical manufacturing or qualification standard.
#include "everward/simulation/tray_component.hpp"
#include <array>
#include <cstdint>
#include <string>
namespace everward::simulation {
// One single-element lens from a cast blank: 20 g of blank in, 12 g lens and
// 8 g recoverable grinding scrap out (mass conserved). Reuses the detector/mount.
inline constexpr double lens_feed_kg = 0.020;
inline constexpr double lens_part_kg = 0.012;
inline constexpr double lens_scrap_kg = 0.008;
// Transmission through a 10 mm path of the blank, measured against the open
// beam with the powered optical head; fraction 0..1.
inline constexpr double lens_min_transmission = 0.50;
// Resolvable detail across the field at the reference target, expressed as an
// effective horizontal pixel count of the existing 160-pixel detector feed.
inline constexpr int lens_baseline_px = 160;
inline constexpr int lens_min_px = 240;
// Scan mirror (docs/SCAN_MIRROR_MK1.md): shifts the image by fractions of a
// detector pixel between exposures and stitches them, as real imagers do.
inline constexpr int scan_mirror_steps = 3;
inline constexpr int scan_fine_steps = 7;
inline constexpr double scan_max_px = 1920.0;
inline constexpr double scan_crystal_min_transmission = 0.75;
inline constexpr std::array<double,4> lens_work_j{50,600,100,100};
inline constexpr std::array<const char*,4> lens_question{"qualify_lens","form_lens","inspect_lens","install_lens"};
inline constexpr std::array<const char*,4> lens_operation{
    "Measure light transmission through the cast blank",
    "Grind and polish a lens from the cast blank",
    "Lens resolution QC at the reference target",
    "Install and calibrate the lens on the optical head"};
inline std::string campaign_lens_lot(const std::string& lot) { return "campaign-lens:" + lot; }
inline std::string campaign_lens_scrap_lot(const std::string& lot) { return "campaign-lens-scrap:" + lot; }
inline bool lens_reserved(const std::string& lot) {
    return lot.starts_with("campaign-lens:") || lot.starts_with("campaign-lens-scrap:");
}
inline std::uint32_t lens_hash(const std::string& s) {
    std::uint32_t h = 2166136261u;
    for (unsigned char c : s) { h ^= c; h *= 16777619u; }
    return h;
}
inline double lens_transmission_v1(const std::string& source_id) {
    const std::string source=material_source_key(source_id);
    return static_cast<double>(lens_hash("lens-transmission-v1:" + source) % 93u) / 100.0;
}
inline double lens_resolution_px_v1(const std::string& source_id) {
    const std::string source=material_source_key(source_id);
    return 200.0 + static_cast<double>(lens_hash("lens-resolution-v1:" + source) % 281u);
}
inline bool lens_transmission_pass(const TrayStage& s) { return s.measurement >= lens_min_transmission; }
inline bool lens_qc_pass(const TrayStage& s) { return s.measurement >= lens_min_px; }
// Cast-blank mass expected in storage after the recorded lens stages.
inline double lens_cast_remaining_kg(double collected_kg, std::size_t stages) {
    return stages >= 2 ? collected_kg - lens_feed_kg : collected_kg;
}
}  // namespace everward::simulation
