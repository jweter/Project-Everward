#pragma once
// Flight Recovery Mk I slice 5B (docs/FLIGHT_RECOVERY_MK1.md). Versioned
// gameplay balance proposal (v1).
//
// A guided hop on the drive axis for a low thrust-to-weight cold-gas
// thruster. The thruster cannot lift the wreck at a steep angle and also push
// it sideways hard, so the guidance holds one tilt for the whole boost:
//
//   boost  : thrust F tilted alpha from vertical, for t_b seconds
//   coast  : ballistic under the measured gravity until back at boost height
//   brake  : the spatial mirror of the boost (horizontal thrust reversed)
//
// The probe arrives on the floor with zero velocity. The tilt maximises the
// distance per kilogram of gas. Mass is held constant (the gas is a fraction
// of a percent of the wreck), which slightly overstates the gas needed.
// Distance d = a_x t_b^2 (1 + 2 a_z / g); gas = 2 mdot t_b.
#include "everward/simulation/last_answers.hpp"
#include <cmath>
#include <numbers>
#include <cstdint>
#include <string>

namespace everward::simulation {
inline constexpr double hop_min_m = 0.10;
inline constexpr double hop_max_m = 4.9;           // far enough to cross the basin rift
inline constexpr double hop_guidance_j = 300.0;   // valve actuation and guidance, prepaid
inline constexpr int hop_tilt_steps = 4096;

struct HopProfile {
    bool valid{};
    double distance_m{}, thrust_n{}, mass_flow_kg_s{}, mass_kg{}, gravity_mps2{};
    double tilt_rad{}, ax{}, az{};
    double boost_s{}, coast_s{}, total_s{};
    double gas_kg{}, peak_m{};
};

// Every hop must climb at least this high so the wreck clears floor rubble.
inline constexpr double hop_clearance_m = 0.10;

// Boost profile for one tilt (radians from vertical); invalid if the tilted
// thrust cannot lift the wreck.
inline HopProfile hop_profile_at_tilt_v1(double distance_m, double tilt, double thrust_n, double mass_flow_kg_s, double mass_kg, double g) {
    HopProfile p;
    if (!(distance_m>0) || !std::isfinite(distance_m) || !(thrust_n>0) || !(mass_flow_kg_s>0) || !(mass_kg>0) || !(g>0)) return p;
    p.thrust_n=thrust_n; p.mass_flow_kg_s=mass_flow_kg_s; p.mass_kg=mass_kg; p.gravity_mps2=g; p.tilt_rad=tilt;
    p.ax=thrust_n*std::sin(tilt)/mass_kg;
    p.az=thrust_n*std::cos(tilt)/mass_kg-g;
    if (!(p.ax>0) || !(p.az>0)) return p;
    p.distance_m=distance_m;
    p.boost_s=std::sqrt(distance_m/(p.ax*(1.0+2.0*p.az/g)));
    p.coast_s=2.0*p.az*p.boost_s/g;
    p.total_s=2.0*p.boost_s+p.coast_s;
    p.gas_kg=2.0*mass_flow_kg_s*p.boost_s;
    const double zb=0.5*p.az*p.boost_s*p.boost_s, vz=p.az*p.boost_s;
    p.peak_m=zb+vz*vz/(2.0*g);
    p.valid=std::isfinite(p.total_s) && p.total_s>0;
    return p;
}
// The cheapest fixed tilt that still climbs hop_clearance_m. Invalid when the
// thruster cannot lift the wreck or cannot clear the rubble on this distance.
inline HopProfile hop_profile_v1(double distance_m, double thrust_n, double mass_flow_kg_s, double mass_kg, double g) {
    HopProfile best;
    if (!(thrust_n>0) || !(mass_kg>0) || !(g>0)) return best;
    const double n=thrust_n/(mass_kg*g);
    if (!(n>1.0)) return best;
    const double limit=std::acos(1.0/n);
    for (int i=1; i<hop_tilt_steps; ++i) {
        const auto p=hop_profile_at_tilt_v1(distance_m,limit*double(i)/hop_tilt_steps,thrust_n,mass_flow_kg_s,mass_kg,g);
        if (p.valid && p.peak_m>=hop_clearance_m && (!best.valid || p.gas_kg<best.gas_kg)) best=p;
    }
    return best;
}
// How far a guided hop goes on this much gas (0 if none is possible).
inline double hop_guided_range_search_v1(double propellant_kg, double thrust_n, double mass_flow_kg_s, double mass_kg, double g) {
    const auto fits=[&](double d){const auto p=hop_profile_v1(d,thrust_n,mass_flow_kg_s,mass_kg,g); return p.valid && p.gas_kg<=propellant_kg;};
    if (!(propellant_kg>0) || !fits(1e-3)) return 0.0;
    double lo=1e-3, hi=1e-3;
    while (fits(hi) && hi<1e4) {lo=hi; hi*=2;}
    for (int i=0; i<40; ++i) {const double mid=0.5*(lo+hi); (fits(mid)?lo:hi)=mid;}
    return lo;
}
// The same answer, looked up when it was only just worked out.
inline double hop_guided_range_m_v1(double propellant_kg, double thrust_n, double mass_flow_kg_s, double mass_kg, double g) {
    thread_local LastAnswers<double, 5> kept;
    return kept({propellant_kg,thrust_n,mass_flow_kg_s,mass_kg,g},[&]{return hop_guided_range_search_v1(propellant_kg,thrust_n,mass_flow_kg_s,mass_kg,g);});
}
// Position along the hop at time t: forward s (m) and height z (m) above the start.
struct HopPoint { double s{}, z{}; };
inline HopPoint hop_point_v1(const HopProfile& p, double t) {
    if (!p.valid) return {};
    if (t<=0) return {};
    if (t>=p.total_s) return {p.distance_m,0.0};
    const double tb=p.boost_s;
    if (t<tb) return {0.5*p.ax*t*t,0.5*p.az*t*t};
    const double sb=0.5*p.ax*tb*tb, zb=0.5*p.az*tb*tb, vx=p.ax*tb, vz=p.az*tb;
    if (t<tb+p.coast_s) {
        const double u=t-tb;
        return {sb+vx*u,zb+vz*u-0.5*p.gravity_mps2*u*u};
    }
    const double r=p.total_s-t;
    return {p.distance_m-0.5*p.ax*r*r,0.5*p.az*r*r};
}
// Gas burned by time t (boost and brake at full valve, none while coasting).
inline double hop_gas_used_kg_v1(const HopProfile& p, double t) {
    if (!p.valid || t<=0) return 0.0;
    const double tb=p.boost_s;
    if (t<=tb) return p.mass_flow_kg_s*t;
    if (t<=tb+p.coast_s) return p.mass_flow_kg_s*tb;
    if (t>=p.total_s) return p.gas_kg;
    return p.mass_flow_kg_s*(tb+(t-tb-p.coast_s));
}

// One flown hop, kept in the save so its gas is accounted for.
struct HopFlight {
    std::int64_t start_tick{}, end_tick{};
    int direction{};               // +1 or -1 along the drive axis
    double from_x{};
    double distance_m{};           // planned distance
    double gas_kg{};               // prepaid for the whole hop; never refunded
    bool aborted{};                // cut short by contact; fell straight down
    double landing_speed_mps{};    // vertical speed at touchdown (0 for a guided landing)
    // Hops out on the basin floor go wherever the hull points. Both stay 0 on the drive line.
    double from_y{};
    double heading_deg{};
    [[nodiscard]] double land_x() const { return from_x + direction*distance_m*std::cos(heading_deg*std::numbers::pi/180.0); }
    [[nodiscard]] double land_y() const { return from_y + direction*distance_m*std::sin(heading_deg*std::numbers::pi/180.0); }
};
}  // namespace everward::simulation
