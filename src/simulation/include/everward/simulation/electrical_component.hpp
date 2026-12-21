#pragma once
#include "everward/simulation/material_source.hpp"
#include "everward/simulation/tray_component.hpp"
namespace everward::simulation {
// Fictional contact-test geometry at 1 V, not a bulk resistivity or HV rating.
inline constexpr std::array<double,3> link_work_j{100,400,100};
inline constexpr std::array<const char*,3> link_question{"qualify_electrical","form_electrical","inspect_electrical"};
inline constexpr std::array<const char*,3> link_operation{"electrical qualification","electrical forming","electrical QC"};
inline std::uint32_t link_hash(const std::string& s) {
    std::uint32_t h=2166136261u;
    for(unsigned char c:s) {h^=c;h*=16777619u;}
    return h;
}
inline double refined_contact_ohm(const std::string& source_id) {
    const std::string source=material_source_key(source_id);
    const auto h=link_hash("refined-electrical-v1:"+source);
    switch(h%3u) {
        case 2:return 0.1+0.01*(h%51u);
        case 1:return 2e6+10000.0*(h%501u);
        default:return 100.0+h%901u;
    }
}
inline int link_kind(double resistance) {
    return resistance<=1.0?1:resistance>=1e6?2:0;
}
inline double link_qc_ohm(const std::string& source_id) {
    const std::string source=material_source_key(source_id);
    const auto r=refined_contact_ohm(source);
    const bool defect=link_hash("link-qc-v1:"+source)%5u==0;
    return link_kind(r)==1?(defect?5.0:r*1.1):(defect?10000.0:r*0.9);
}
inline bool link_qc_pass(double feed,double output) {
    return link_kind(feed)!=0 && link_kind(feed)==link_kind(output);
}
inline bool link_feed_eligible(const RefinementPlan& b) {
    return tray_feed_eligible(b);
}
inline std::string campaign_link_lot(const std::string& lot) {return "campaign-electrical:"+lot;}
inline bool link_reserved(const std::string& lot) {return lot.starts_with("campaign-electrical:");}
} // namespace everward::simulation
