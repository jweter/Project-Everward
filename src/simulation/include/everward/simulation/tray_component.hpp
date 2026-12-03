#pragma once
#include "everward/simulation/refinement_research.hpp"
#include <array>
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
inline double tray_deflection_mm(const std::string& source) {
    std::uint32_t h=2166136261u;
    for(unsigned char c:std::string("tray-v1:")+source) {h^=c; h*=16777619u;}
    return tray_proof_force_n/(20.0+h%81u);
}
inline double tray_length_mm(const std::string& source) {
    std::uint32_t h=2166136261u;
    for(unsigned char c:std::string("tray-v1:")+source) {h^=c; h*=16777619u;}
    return tray_nominal_length_mm+(static_cast<int>(h%31u)-15)/10.0;
}
inline bool tray_feed_eligible(const RefinementPlan& b) {
    return b.valid() && b.retained_kg()>=0.10 && b.retained_kg()<=0.5 && b.product_purity()>=0.90;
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
