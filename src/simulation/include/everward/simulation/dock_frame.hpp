#pragma once
// Space Dock Mk I (docs/SPACE_DOCK_MK1.md): where the dock stands on the rock, and what of it is solid.
#include "everward/simulation/voyage_ground.hpp"

namespace everward::simulation {
// Where it stands: on the shoulder of the rock, its ring upright, open towards where the probe comes from.
inline constexpr double dock_ring_up_m = 10.5, dock_ring_m = 6.5, dock_beam_m = 0.55;
struct DockFrame { std::array<double, 3> base, up, out, side; };
inline DockFrame dock_frame() {
    std::array<double, 3> up{0.10, 0.30, 0.95};
    const double n = std::hypot(up[0], up[1], up[2]);
    for (auto& x : up) x /= n;
    std::array<double, 3> out{-up[1] * up[0], 1.0 - up[1] * up[1], -up[1] * up[2]};
    const double m = std::hypot(out[0], out[1], out[2]);
    for (auto& x : out) x /= m;
    const std::array<double, 3> side{up[1] * out[2] - up[2] * out[1], up[2] * out[0] - up[0] * out[2], up[0] * out[1] - up[1] * out[0]};
    const double r = rock_radius_m(up);
    return {{rock_centre_m[0] + up[0] * r, rock_centre_m[1] + up[1] * r, rock_centre_m[2] + up[2] * r}, up, out, side};
}
// Arcs go up from the foot on both sides in turn, so that each stands on the one before.
inline constexpr std::array<double, 6> dock_arc_deg{-90.0, -30.0, -150.0, 30.0, 150.0, 90.0};   // of the middle, from the side axis
// What the hull can knock against: balls of dock_beam_m. Calls f(point) for each.
template <class F> inline void dock_points(int standing, F&& f) {
    if (standing <= 0) return;
    const auto o = dock_frame();
    const auto at = [&](double side, double up) {
        return std::array<double, 3>{o.base[0] + o.side[0] * side + o.up[0] * up, o.base[1] + o.side[1] * side + o.up[1] * up, o.base[2] + o.side[2] * side + o.up[2] * up};
    };
    for (int i = 0; i < 5; ++i) f(at(0.0, i * (dock_ring_up_m - dock_ring_m) / 4.0));
    for (int k = 1; k < std::min(standing, 7); ++k) for (int i = -3; i <= 3; ++i) {
        const double a = (dock_arc_deg[static_cast<std::size_t>(k - 1)] + i * 10.0) * std::numbers::pi / 180.0;
        f(at(dock_ring_m * std::cos(a), dock_ring_up_m + dock_ring_m * std::sin(a)));
    }
    if (standing >= dock_pieces) for (int i = 1; i <= 3; ++i) f(at(0.0, dock_ring_up_m + dock_ring_m + 0.8 * i));
}
inline RockTouch dock_touch(const FlightState& s, int standing) {
    RockTouch t;
    const auto a = whole_point_m(s, whole_pivot_m + 1.0), b = whole_point_m(s, whole_pivot_m - (dock_centres_m + stern_half_length_m - stern_radius_m));
    const std::array<double, 3> ab{b[0] - a[0], b[1] - a[1], b[2] - a[2]};
    const double long2 = ab[0] * ab[0] + ab[1] * ab[1] + ab[2] * ab[2];
    dock_points(standing, [&](const std::array<double, 3>& p) {
        const double u = std::clamp(((p[0] - a[0]) * ab[0] + (p[1] - a[1]) * ab[1] + (p[2] - a[2]) * ab[2]) / long2, 0.0, 1.0);
        const std::array<double, 3> v{a[0] + ab[0] * u - p[0], a[1] + ab[1] * u - p[1], a[2] + ab[2] * u - p[2]};
        const double far = std::hypot(v[0], v[1], v[2]), gap = far - flight_hull_radius_m - dock_beam_m;
        if (gap < t.gap_m) t = {gap, far > 1e-9 ? std::array<double, 3>{v[0] / far, v[1] / far, v[2] / far} : std::array<double, 3>{0.0, 1.0, 0.0}};
    });
    return t;
}
// Keeps the probe out of the beams. Returns how fast it struck, or 0.
inline double dock_contact_v1(FlightState& s, int standing) {
    double hardest = 0.0;
    for (int n = 0; n < 12; ++n) {
        const auto t = dock_touch(s, standing);
        if (t.gap_m >= 0.0) break;
        double into = 0.0;
        for (std::size_t i = 0; i < 3; ++i) { s.position_m[i] += t.out[i] * (1e-6 - t.gap_m); into -= s.velocity_mps[i] * t.out[i]; }
        if (into <= 0.0) continue;
        for (std::size_t i = 0; i < 3; ++i) s.velocity_mps[i] += t.out[i] * into * (1.0 + rock_bounce);
        hardest = std::max(hardest, into);
    }
    return hardest;
}
}  // namespace everward::simulation
