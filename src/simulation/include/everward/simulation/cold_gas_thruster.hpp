#pragma once
// Flight Recovery Mk I slice 4C (docs/FLIGHT_RECOVERY_MK1.md). Versioned
// gameplay balance proposal (v1), not a real pressure-vessel design.
//
// A QC-passed electrical part is machined into a cold-gas nozzle and valve
// (slice 4B recipe), fired once on the fixture with a short pulse of captured
// propellant (slice 4 qualification) and installed on the wreck. Thrust and
// exhaust speed are measured from that pulse, never assumed by the caller.
// Slice 5B flies the hop (hop_flight.hpp); flight_readiness_v1 states exactly
// what still blocks one.
#include "everward/simulation/electrical_component.hpp"
#include "everward/simulation/hop_flight.hpp"
#include "everward/simulation/local_gravity.hpp"
#include "everward/simulation/material_source.hpp"
#include "everward/simulation/thrust_qualification.hpp"
#include "everward/simulation/thruster_fabrication.hpp"
#include <array>
#include <cmath>
#include <string>

namespace everward::simulation {
inline constexpr double thruster_form_j = 5000.0;      // matches plan_thruster_fabrication_v1
inline constexpr double thrust_test_j = 100.0;         // valve actuation and load-cell logging
inline constexpr double thruster_install_j = 400.0;
inline constexpr double thrust_test_gas_kg = 0.005;    // one short pulse on the fixture
inline constexpr double hop_reference_m = 1.0;         // the shortest useful hop the plan quotes

inline constexpr std::array<const char*,3> thruster_question{"form_thruster","test_thruster","install_thruster"};
inline constexpr std::array<const char*,3> thruster_operation{"Machine a cold-gas nozzle and valve","Fire-test the thruster on the fixture","Install the thruster"};
inline std::string campaign_thruster_lot(const std::string& lot) {return "campaign-thruster:"+lot;}
inline std::string campaign_thruster_scrap_lot(const std::string& lot) {return "campaign-thruster-scrap:"+lot;}
inline bool thruster_reserved(const std::string& lot) {return lot.starts_with("campaign-thruster");}
// Nozzle plus valve; everything else from the committed part is scrap.
inline double thruster_part_kg() {
    const auto r=*plan_thruster_fabrication_v1(ThrusterFeedEvidence::QcPassedPart,1.0,thruster_form_j);
    return r.nozzle_kg+r.valve_kg;
}
inline double thruster_input_kg() {
    return plan_thruster_fabrication_v1(ThrusterFeedEvidence::QcPassedPart,1.0,thruster_form_j)->input_kg;
}
// Fixed per source: how well the machined throat expands gas, and how much
// the valve passes. Some parts cannot lift the wreck; that is a real result.
inline double thruster_exhaust_speed_v1(const std::string& source_id) {
    return 600.0+double(link_hash("thruster-ve-v1:"+material_source_key(source_id))%161u);
}
inline double thruster_mass_flow_v1(const std::string& source_id) {
    return 0.40+double(link_hash("thruster-flow-v1:"+material_source_key(source_id))%26u)/100.0;
}
// What the fixture records for the test pulse: impulse (N s) and pulse length (s).
inline double thrust_test_impulse_ns_v1(const std::string& source_id) {
    return thrust_test_gas_kg*thruster_exhaust_speed_v1(source_id);
}
inline double thrust_test_duration_s_v1(const std::string& source_id) {
    return thrust_test_gas_kg/thruster_mass_flow_v1(source_id);
}
inline std::optional<ThrustQualification> thrust_test_result_v1(
    const std::string& source_id, double probe_mass_kg, double measured_gravity_mps2) {
    return qualify_thrust_v1(thrust_test_impulse_ns_v1(source_id),thrust_test_gas_kg,
        thrust_test_duration_s_v1(source_id),probe_mass_kg,measured_gravity_mps2);
}

// Rocket equation, ballistic 45 degree hop on a small airless body: launch at
// v = sqrt(g d) and brake the same amount on landing, so delta-v = 2 sqrt(g d).
inline double hop_propellant_kg_v1(double distance_m, double mass_kg, double ve, double g) {
    if (!(distance_m>0) || !(mass_kg>0) || !(ve>0) || !(g>0)) return 0.0;
    return mass_kg*(1.0-std::exp(-2.0*std::sqrt(g*distance_m)/ve));
}
inline double hop_range_m_v1(double propellant_kg, double mass_kg, double ve, double g) {
    if (!(propellant_kg>0) || !(mass_kg>propellant_kg) || !(ve>0) || !(g>0)) return 0.0;
    const double half=0.5*ve*std::log(mass_kg/(mass_kg-propellant_kg));
    return half*half/g;
}

enum class FlightBlocker {
    MeasureGravity, CapturePropellant, BuildThruster, TestThruster,
    ThrustBelowWeight, InstallThruster, NotEnoughPropellant, Ready
};
struct FlightReadiness {
    bool gravity_measured{};
    double gravity_mps2{};
    bool thruster_built{}, thruster_tested{}, thruster_installed{};
    double thrust_n{}, exhaust_speed_mps{}, mass_flow_kg_s{};
    double mass_kg{}, weight_n{};
    double propellant_kg{};
    double hover_s{};                  // propellant / mass flow at full valve
    double range_m{};                  // guided hop range the tank supports (slice 5B)
    double reference_hop_kg{};         // guided-hop propellant for hop_reference_m (0: cannot hop)
    double min_hop_kg{};               // guided-hop propellant for hop_min_m (0: cannot hop)
    FlightBlocker blocker{FlightBlocker::MeasureGravity};
};
// Pure function of authoritative state; the caller passes receipts it holds.
// Ready means the shortest guided hop is affordable; the core still checks
// the path, power and active work before take-off.
inline FlightReadiness flight_readiness_v1(bool gravity_measured, double propellant_kg, double mass_kg,
    bool built, const std::optional<ThrustQualification>& tested, bool installed) {
    FlightReadiness r;
    r.gravity_measured=gravity_measured;
    r.gravity_mps2=gravity_measured?drop_gravity_estimate_mps2():0.0;
    r.thruster_built=built;
    r.thruster_tested=tested.has_value();
    r.thruster_installed=installed;
    r.mass_kg=mass_kg;
    r.propellant_kg=std::isfinite(propellant_kg)&&propellant_kg>0?propellant_kg:0.0;
    if (gravity_measured) r.weight_n=mass_kg*r.gravity_mps2;
    if (tested) {
        r.thrust_n=tested->thrust_n;
        r.exhaust_speed_mps=tested->exhaust_speed_m_s;
        r.mass_flow_kg_s=tested->mass_flow_kg_s;
        r.hover_s=r.propellant_kg/tested->mass_flow_kg_s;
        if (gravity_measured) {
            const double t=tested->thrust_n, flow=tested->mass_flow_kg_s, g=r.gravity_mps2;
            r.range_m=std::min(hop_max_m,hop_guided_range_m_v1(r.propellant_kg,t,flow,mass_kg,g));
            r.reference_hop_kg=hop_profile_v1(hop_reference_m,t,flow,mass_kg,g).gas_kg;
            r.min_hop_kg=hop_profile_v1(hop_min_m,t,flow,mass_kg,g).gas_kg;
        }
    }
    if (!gravity_measured) r.blocker=FlightBlocker::MeasureGravity;
    else if (!built && !installed) r.blocker=FlightBlocker::BuildThruster;
    else if (!tested) r.blocker=r.propellant_kg<thrust_test_gas_kg?FlightBlocker::CapturePropellant:FlightBlocker::TestThruster;
    else if (!tested->exceeds_hover) r.blocker=FlightBlocker::ThrustBelowWeight;
    else if (!installed) r.blocker=FlightBlocker::InstallThruster;
    else if (!(r.min_hop_kg>0) || r.propellant_kg+1e-12<r.min_hop_kg) r.blocker=FlightBlocker::NotEnoughPropellant;
    else r.blocker=FlightBlocker::Ready;
    return r;
}
inline const char* flight_blocker_id(FlightBlocker b) {
    switch (b) {
        case FlightBlocker::MeasureGravity: return "measure_gravity";
        case FlightBlocker::CapturePropellant: return "capture_propellant";
        case FlightBlocker::BuildThruster: return "build_thruster";
        case FlightBlocker::TestThruster: return "test_thruster";
        case FlightBlocker::ThrustBelowWeight: return "thrust_below_weight";
        case FlightBlocker::InstallThruster: return "install_thruster";
        case FlightBlocker::NotEnoughPropellant: return "not_enough_propellant";
        case FlightBlocker::Ready: return "ready";
    }
    return "unknown";
}
}  // namespace everward::simulation
