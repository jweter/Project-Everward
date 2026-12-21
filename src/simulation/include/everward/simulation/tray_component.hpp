#pragma once
#include "everward/simulation/material_source.hpp"
#include "everward/simulation/refinement_research.hpp"
#include <array>
#include <cstdio>
#include <vector>
namespace everward::simulation {
// Versioned gameplay fixture, not a real material qualification standard.
inline constexpr double tray_capacity_kg = 0.5;
inline constexpr double tray_proof_force_n = 20.0;
inline constexpr double tray_max_deflection_mm = 0.75;
inline constexpr double tray_nominal_length_mm = 100.0;
inline constexpr double tray_tolerance_mm = 1.0;
inline constexpr double tray_work_power_w = 100.0;
inline constexpr std::array<double,4> tray_work_j{100,500,100,100};
inline constexpr std::array<const char*,4> tray_question{"qualify_tray","form_tray","inspect_tray","install_tray"};
inline constexpr std::array<const char*,4> tray_operation{"tray proof test","tray forming","tray dimensional QC","tray installation"};
inline std::string campaign_tray_lot(const std::string& lot) { return "campaign-tray:"+lot; }
inline bool tray_reserved(const std::string& lot) { return lot.starts_with("campaign-tray:"); }
inline double tray_deflection_mm(const std::string& source_id) {
    const std::string source=material_source_key(source_id);
    std::uint32_t h=2166136261u;
    for(unsigned char c:std::string("tray-v1:")+source) {h^=c; h*=16777619u;}
    return tray_proof_force_n/(20.0+h%81u);
}
inline double tray_length_mm(const std::string& source_id) {
    const std::string source=material_source_key(source_id);
    std::uint32_t h=2166136261u;
    for(unsigned char c:std::string("tray-v1:")+source) {h^=c; h*=16777619u;}
    return tray_nominal_length_mm+(static_cast<int>(h%31u)-15)/10.0;
}
// Shared, unchanged recipe limits. Keep the refusal and the execution gate in sync.
inline constexpr double component_min_feed_kg=0.10;
inline constexpr double component_max_feed_kg=0.50;
inline constexpr double component_min_purity=0.90;
inline bool tray_feed_eligible(const RefinementPlan& b) {
    return b.valid() && b.retained_kg()>=component_min_feed_kg &&
        b.retained_kg()<=component_max_feed_kg && b.product_purity()>=component_min_purity;
}
inline std::string component_feed_blocker(const RefinementPlan& b, double available_kg) {
    if (!b.valid()) return "Valid refinement receipt required.";
    if (tray_feed_eligible(b)) return {};
    char details[512];
    std::snprintf(details,sizeof(details),
        "Recipe needs %.3f-%.3f g refined feed and >=%.2f%% target fraction. "
        "Refinement yielded %.3f g (%.3f g currently in refined stock), %.2f%% target fraction.",
        1000*component_min_feed_kg,1000*component_max_feed_kg,100*component_min_purity,
        1000*b.retained_kg(),1000*available_kg,100*b.product_purity());
    std::string result=details;
    if (b.retained_kg()<component_min_feed_kg) {
        const double missing_g=1000*(component_min_feed_kg-b.retained_kg());
        std::snprintf(details,sizeof(details)," Shortfall: %.3f g%s.",missing_g,
            missing_g<0.0005?" (positive, below display precision)":"");
        result+=details;
    } else if (b.retained_kg()>component_max_feed_kg) {
        result+=" Feed exceeds fixture capacity.";
    }
    if (b.product_purity()<component_min_purity) result+=" Target fraction below requirement.";
    return result+" Select another eligible refined lot; this recipe cannot use raw mass or combine lots.";
}
struct TrayStage {
    std::int64_t start_tick{},end_tick{};
    double energy_j{},measurement{};
};
struct TrayJob {
    int stage{};
    std::int64_t start_tick{};
    double input_j{};
};
inline bool tray_proof_pass(const TrayStage& s) {return s.measurement<=tray_max_deflection_mm;}
inline bool tray_qc_pass(const TrayStage& s) {return std::abs(s.measurement-tray_nominal_length_mm)<=tray_tolerance_mm;}
} // namespace everward::simulation
