#pragma once
// Flight Recovery Mk I, slice 1 (docs/FLIGHT_RECOVERY_MK1.md). Versioned
// gameplay balance proposal (v1). The crash-site body's surface gravity is a
// fixed native value the player measures with a timed drop; it does not yet
// act on the probe, which still rests on the bounded ground drive.
#include <cmath>
namespace everward::simulation {
inline constexpr double crash_site_gravity_mps2 = 0.12;
inline constexpr double drop_height_m = 0.30;            // fixture guide height
inline constexpr double drop_frame_s = 1.0 / 30.0;        // optical head frame interval
inline constexpr double drop_test_j = 5.0;
// Fall time the optical head records: true time rounded to whole frames.
inline double drop_measured_time_s() {
    const double t = std::sqrt(2.0 * drop_height_m / crash_site_gravity_mps2);
    return std::round(t / drop_frame_s) * drop_frame_s;
}
inline double drop_gravity_estimate_mps2() {
    const double t = drop_measured_time_s();
    return 2.0 * drop_height_m / (t * t);
}
// One-frame timing uncertainty, propagated: dg/g = 2 dt/t.
inline double drop_gravity_uncertainty_mps2() {
    return drop_gravity_estimate_mps2() * 2.0 * (0.5 * drop_frame_s) / drop_measured_time_s();
}
}  // namespace everward::simulation
