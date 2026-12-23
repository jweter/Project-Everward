#pragma once
#include <cmath>
#include <optional>
#include <initializer_list>

namespace everward::simulation {
// Fixture observations in SI units. No inventory mutation or flight unlock here.
struct ThrustQualification {
    double thrust_n;
    double mass_flow_kg_s;
    double exhaust_speed_m_s;
    bool exceeds_hover;
};

inline std::optional<ThrustQualification> qualify_thrust_v1(
    double impulse_ns, double consumed_kg, double duration_s,
    double probe_mass_kg, double measured_gravity_m_s2) {
    for (double value : {impulse_ns, consumed_kg, duration_s,
                         probe_mass_kg, measured_gravity_m_s2}) {
        if (!std::isfinite(value) || value <= 0.0) return std::nullopt;
    }
    const double thrust = impulse_ns / duration_s;
    const double flow = consumed_kg / duration_s;
    const double speed = impulse_ns / consumed_kg;
    const double weight = probe_mass_kg * measured_gravity_m_s2;
    if (!std::isfinite(thrust) || !std::isfinite(flow) ||
        !std::isfinite(speed) || !std::isfinite(weight) ||
        thrust <= 0.0 || flow <= 0.0 || speed <= 0.0 || weight <= 0.0)
        return std::nullopt;
    return ThrustQualification{thrust, flow, speed, thrust > weight};
}
}  // namespace everward::simulation
