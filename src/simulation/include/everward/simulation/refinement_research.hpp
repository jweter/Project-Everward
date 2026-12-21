#pragma once
#include "everward/simulation/material_source.hpp"
#include "everward/simulation/phase_research.hpp"
namespace everward::simulation {
// Versioned fictional binary separation fixture. Constituents A and B are
// anonymous; no chemistry or real-world separation selectivity is implied.
inline constexpr double separation_work_j_kg = 20000.0;
struct RefinementPlan {
    double feed_kg{}, feed_target_kg{}, retained_target_kg{}, retained_impurity_kg{};
    double retained_kg() const { return retained_target_kg + retained_impurity_kg; }
    double reject_kg() const { return feed_kg-retained_kg(); }
    double separation_j() const { return feed_kg*separation_work_j_kg; }
    double feed_purity() const { return feed_target_kg/feed_kg; }
    double product_purity() const { return retained_target_kg/retained_kg(); }
    double recovery() const { return retained_target_kg/feed_target_kg; }
    bool valid() const {
        return std::isfinite(feed_kg) && feed_kg > 0 && feed_target_kg > 0 &&
            retained_target_kg > 0 && retained_impurity_kg > 0 &&
            reject_kg() > 0 && retained_kg() > 0 && separation_j() > 0 &&
            product_purity() > feed_purity();
    }
};
inline RefinementPlan campaign_refinement_plan(const std::string& source_id,double mass) {
    const std::string source=material_source_key(source_id);
    std::uint32_t h = 2166136261u;
    for (unsigned char c : std::string("refinement-v1:")+source) { h ^= c; h *= 16777619u; }
    const double a = mass*(0.60+static_cast<double>(h%26u)/100.0);
    return {mass,a,a*0.95,(mass-a)*0.15};
}
struct RefinementEvidence {
    PhaseEvidence cycle;
    double separation_input_j{};
    RefinementPlan balance;
};
inline std::string campaign_refined_lot(const std::string& lot) { return "campaign-refined:"+lot; }
inline std::string campaign_residue_lot(const std::string& lot) { return "campaign-residue:"+lot; }
inline bool refinement_reserved(const std::string& lot) {
    return lot.starts_with("campaign-refined:") || lot.starts_with("campaign-residue:");
}
} // namespace everward::simulation
