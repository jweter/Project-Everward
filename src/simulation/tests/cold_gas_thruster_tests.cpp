#undef NDEBUG
#include "everward/simulation/cold_gas_thruster.hpp"
#include <cassert>
#include <cmath>
#include <limits>
#include <set>
#include <string>
using namespace everward::simulation;
int main() {
    // Recipe: 100 g in, 90 g nozzle+valve out; mass conserved.
    assert(std::abs(thruster_input_kg()-0.10)<1e-12);
    assert(std::abs(thruster_part_kg()-0.09)<1e-12);
    // Per-source parts are deterministic, bounded, and some cannot lift 2500 kg at 0.12 m/s2.
    int lift=0,fail=0;
    for (int i=0;i<200;++i) {
        const std::string src="crash-site:specimen-"+std::to_string(i);
        const double ve=thruster_exhaust_speed_v1(src),flow=thruster_mass_flow_v1(src);
        assert(ve>=600 && ve<=760 && flow>=0.40 && flow<=0.65);
        assert(ve==thruster_exhaust_speed_v1(src));
        const auto q=thrust_test_result_v1(src,2500.0,drop_gravity_estimate_mps2());
        assert(q && std::abs(q->thrust_n-ve*flow)<1e-6 && std::abs(q->exhaust_speed_m_s-ve)<1e-9);
        (q->exceeds_hover?lift:fail)++;
    }
    assert(lift>0 && fail>0 && lift>fail);
    // Rocket equation: a 1 m hop of 2500 kg at 700 m/s, g=0.12 needs about 2.47 kg.
    const double need=hop_propellant_kg_v1(1.0,2500.0,700.0,0.12);
    assert(need>2.4 && need<2.55);
    assert(std::abs(hop_range_m_v1(need,2500.0,700.0,0.12)-1.0)<1e-6);
    assert(hop_range_m_v1(0.0,2500.0,700.0,0.12)==0.0);
    assert(hop_range_m_v1(std::numeric_limits<double>::quiet_NaN(),2500.0,700.0,0.12)==0.0);
    // Readiness walks the real chain; Ready only once the shortest guided hop is affordable.
    const ThrustQualification strong{450,0.64,700,true},weak{280,0.4,700,false};
    assert(flight_readiness_v1(false,1.0,2500,true,strong,true).blocker==FlightBlocker::MeasureGravity);
    assert(flight_readiness_v1(true,0.0,2500,false,std::nullopt,false).blocker==FlightBlocker::BuildThruster);
    assert(flight_readiness_v1(true,0.001,2500,true,std::nullopt,false).blocker==FlightBlocker::CapturePropellant);
    assert(flight_readiness_v1(true,0.02,2500,true,std::nullopt,false).blocker==FlightBlocker::TestThruster);
    assert(flight_readiness_v1(true,0.02,2500,true,weak,false).blocker==FlightBlocker::ThrustBelowWeight);
    assert(flight_readiness_v1(true,0.02,2500,true,strong,false).blocker==FlightBlocker::InstallThruster);
    const auto low=flight_readiness_v1(true,0.02,2500,true,strong,true);
    assert(low.blocker==FlightBlocker::NotEnoughPropellant && low.range_m==0.0 && low.reference_hop_kg>2.4 && low.min_hop_kg>low.propellant_kg);
    assert(std::abs(low.hover_s-0.02/0.64)<1e-12);
    assert(flight_readiness_v1(true,3.0,2500,true,strong,true).blocker==FlightBlocker::Ready);
    std::set<std::string> ids;
    for (auto b:{FlightBlocker::MeasureGravity,FlightBlocker::CapturePropellant,FlightBlocker::BuildThruster,FlightBlocker::TestThruster,
                 FlightBlocker::ThrustBelowWeight,FlightBlocker::InstallThruster,FlightBlocker::NotEnoughPropellant,FlightBlocker::Ready})
        ids.insert(flight_blocker_id(b));
    assert(ids.size()==8 && !ids.contains("unknown"));
    assert(thruster_reserved(campaign_thruster_lot("lot-1")) && thruster_reserved(campaign_thruster_scrap_lot("lot-1")) && !thruster_reserved("campaign-electrical:lot-1"));
    return 0;
}
