#undef NDEBUG
// Flight Recovery Mk I slice 5C: stripping the wreck to a flight core (flight_core.hpp).
#include "everward/simulation/cold_gas_thruster.hpp"
#include "everward/simulation/flight_core.hpp"
#include "everward/simulation/hop_flight.hpp"
#include "everward/simulation/types.hpp"
#include <algorithm>
#include <cassert>
#include <cmath>
#include <cstdio>
#include <set>
#include <string>

using namespace everward::simulation;

int main() {
    std::set<std::string> ids;
    double cut=0.0;
    for (const auto& s : strip_sections) {
        ids.insert(s.id);
        cut+=s.mass_kg;
        assert(s.mass_kg>0 && s.energy_j>0 && strip_seconds_v1(s)==s.energy_j/strip_power_w);
        assert(strip_section_v1(s.id)->mass_kg==s.mass_kg);
    }
    assert(ids.size()==strip_sections.size() && !strip_section_v1("hull") && !strip_section_v1(""));
    assert(cut==1000.0 && flight_core_mass_kg()==1500.0 && opening_wreck_mass_kg==ProbeStateSnapshot{}.mass_kg);
    // Owner decision 2026-12-23. With all of outcrop A (2.08 kg) every thruster the
    // opening's outcrops yield can hop once the wreck is a flight core; none can at 2.5 t.
    const double g=drop_gravity_estimate_mps2();
    double worst=1e9, best=0.0;
    for (const char* rock : {"crash-outcrop-a","crash-outcrop-b","crash-outcrop-c"}) {
        const double mdot=thruster_mass_flow_v1(rock), f=mdot*thruster_exhaust_speed_v1(rock);
        const double r=hop_guided_range_m_v1(2.08,f,mdot,flight_core_mass_kg(),g);
        assert(r>=0.9 && hop_guided_range_m_v1(2.08,f,mdot,opening_wreck_mass_kg,g)==0.0);
        worst=std::min(worst,r); best=std::max(best,r);
    }
    // Across the whole v1 spread (0.40-0.65 kg/s, 600-760 m/s) the shortest hop is affordable.
    for (int f=0; f<=25; ++f) for (int v=0; v<=160; v+=8) {
        const double mdot=0.40+f/100.0, ve=600.0+v;
        assert(hop_guided_range_m_v1(2.08,mdot*ve,mdot,flight_core_mass_kg(),g)>hop_min_m);
    }
    // Even the weakest thruster (0.40 kg/s at 600 m/s = 240 N) lifts the flight core.
    assert(0.40*600.0>flight_core_mass_kg()*g && 0.40*600.0<opening_wreck_mass_kg*g);
    // Each cut alone already helps; the full core is cheapest.
    const double full=hop_profile_v1(1.0,373.0,0.56,opening_wreck_mass_kg,g).gas_kg;
    const double core=hop_profile_v1(1.0,373.0,0.56,flight_core_mass_kg(),g).gas_kg;
    assert(core<full && hop_profile_v1(1.0,373.0,0.56,opening_wreck_mass_kg-420.0,g).gas_kg<full);
    std::printf("FLIGHT_CORE_UNIT_OK core_kg=%.0f outcrop_thruster_range_m=%.2f..%.2f hop_1m_373N=%.2f->%.2f kg\n",
        flight_core_mass_kg(),worst,best,full,core);
    return 0;
}
