// Flight Recovery Mk I slice 5B: guided hop profile (hop_flight.hpp).
#undef NDEBUG
#include "everward/simulation/cold_gas_thruster.hpp"
#include "everward/simulation/hop_flight.hpp"
#include <cassert>
#include <cmath>
#include <cstdio>

using namespace everward::simulation;

int main() {
    const double g=drop_gravity_estimate_mps2();
    // A thruster that cannot lift the wreck cannot hop.
    assert(!hop_profile_v1(1.0,280.0,0.4,2500.0,g).valid);
    assert(hop_guided_range_m_v1(10.0,280.0,0.4,2500.0,g)==0.0);
    // A mid-range thruster (450 N, 0.64 kg/s; n about 1.5).
    const auto p=hop_profile_v1(1.0,450.0,0.64,2500.0,g);
    assert(p.valid && p.distance_m==1.0 && p.peak_m>=hop_clearance_m-1e-12);
    assert(std::abs(p.gas_kg-2.0*p.mass_flow_kg_s*p.boost_s)<1e-12);
    assert(std::abs(p.total_s-(2.0*p.boost_s+p.coast_s))<1e-12);
    // Gravity losses: never cheaper than the ideal impulsive hop.
    assert(p.gas_kg>hop_propellant_kg_v1(1.0,2500.0,450.0/0.64,g));
    // The arc starts and ends on the floor at rest and is continuous.
    const auto a=hop_point_v1(p,0.0), b=hop_point_v1(p,p.total_s);
    assert(a.s==0.0 && a.z==0.0 && b.s==1.0 && b.z==0.0);
    double jump=0.0, top=0.0;
    for (int i=0;i<=20000;++i) {
        const double t=p.total_s*i/20000.0;
        const auto x=hop_point_v1(p,t), y=hop_point_v1(p,t+1e-6);
        jump=std::max(jump,std::abs(x.s-y.s)+std::abs(x.z-y.z));
        top=std::max(top,x.z);
        assert(x.z>=-1e-12 && x.s>=-1e-12 && x.s<=1.0+1e-12);
    }
    assert(jump<1e-5 && std::abs(top-p.peak_m)<1e-4);
    // Symmetric landing: the brake mirrors the boost.
    const auto m1=hop_point_v1(p,0.3), m2=hop_point_v1(p,p.total_s-0.3);
    assert(std::abs(m1.z-m2.z)<1e-12 && std::abs(m1.s-(1.0-m2.s))<1e-12);
    // Gas burns only while the thruster fires.
    assert(hop_gas_used_kg_v1(p,p.boost_s+0.5*p.coast_s)==p.mass_flow_kg_s*p.boost_s);
    assert(hop_gas_used_kg_v1(p,p.total_s)==p.gas_kg);
    // Range inverts the gas cost; longer hops cost more.
    assert(std::abs(hop_guided_range_m_v1(p.gas_kg,450.0,0.64,2500.0,g)-1.0)<1e-6);
    assert(hop_profile_v1(2.0,450.0,0.64,2500.0,g).gas_kg>p.gas_kg);
    // Readiness: Ready only once the shortest guided hop is affordable.
    const ThrustQualification strong{450,0.64,450/0.64,true};
    const double min_kg=hop_profile_v1(hop_min_m,450,0.64,2500,g).gas_kg;
    assert(flight_readiness_v1(true,min_kg*0.99,2500,true,strong,true).blocker==FlightBlocker::NotEnoughPropellant);
    const auto ok=flight_readiness_v1(true,min_kg,2500,true,strong,true);
    assert(ok.blocker==FlightBlocker::Ready && ok.min_hop_kg==min_kg && std::abs(ok.range_m-hop_min_m)<1e-6);
    // Outcrop A's whole 2.08 kg: how far each end of the thruster range can hop.
    const double weak_range=hop_guided_range_m_v1(2.08,0.40*600,0.40,2500,g);
    const double best_range=hop_guided_range_m_v1(2.08,0.65*760,0.65,2500,g);
    std::printf("HOP_FLIGHT_UNIT_OK gas_1m_450N=%.2f kg total_s=%.2f peak_m=%.3f all_A_range_m=%.2f..%.2f\n",
        p.gas_kg,p.total_s,p.peak_m,weak_range,best_range);
    return 0;
}
