#pragma once
// Worker Drive Mk I (docs/WORKER_ORDERS_MK1.md). Versioned gameplay balance (v1).
//
// While the player drives a worker by hand it drops crumbs. Let go and it
// follows them back to where the player took over, so it can never be lost
// behind a rock. The same crumbs become its route when the player shows it a
// rock to work. Positions are native metres; the height never changes.
#include "everward/simulation/types.hpp"
#include <algorithm>
#include <cmath>
#include <vector>

namespace everward::simulation {
inline constexpr double worker_drive_mps = 0.30;         // a person steering need not feel their way
inline constexpr double worker_drive_turn_dps = 70.0;
inline constexpr double worker_crumb_m = 0.40;
inline constexpr std::size_t worker_trail_max = 400;
using WorkerTrail = std::vector<Vector3d>;

inline double worker_leg_m(const Vector3d& a, const Vector3d& b) { return std::hypot(b.x - a.x, b.y - a.y); }
// From here back to the first crumb.
inline double worker_trail_m(const WorkerTrail& t, const Vector3d& at) {
    double m = t.empty() ? 0.0 : worker_leg_m(at, t.back());
    for (std::size_t i = 1; i < t.size(); ++i) m += worker_leg_m(t[i - 1], t[i]);
    return m;
}
// It has moved to `at`. Coming back near an older crumb takes up everything laid since.
inline void worker_trail_step(WorkerTrail& t, const Vector3d& at) {
    for (std::size_t i = 0; i + 1 < t.size(); ++i)
        if (worker_leg_m(t[i], at) < worker_crumb_m * 0.5) { t.resize(i + 1); return; }
    if (t.empty() || worker_leg_m(t.back(), at) >= worker_crumb_m - 1e-9) t.push_back(at);
}
// One step home. The last crumb is taken up when it is reached.
inline Vector3d worker_trail_back(WorkerTrail& t, const Vector3d& at, double step_m) {
    if (t.empty()) return at;
    const Vector3d to = t.back();
    const double l = worker_leg_m(at, to);
    if (l <= step_m) { t.pop_back(); return to; }
    return {at.x + (to.x - at.x) * step_m / l, at.y + (to.y - at.y) * step_m / l, at.z};
}
inline bool worker_trail_valid(const WorkerTrail& t, double z) {
    for (std::size_t i = 0; i < t.size(); ++i)
        if (!std::isfinite(t[i].x) || !std::isfinite(t[i].y) || t[i].z != z ||
            (i > 0 && worker_leg_m(t[i - 1], t[i]) > 3.0 * worker_crumb_m)) return false;
    return t.size() <= worker_trail_max;
}
// How far both lips of the rift wander from their straight lines.
inline double basin_rift_bend(double x) { return 0.8 * std::sin(0.23 * x) + 0.6 * std::sin(0.091 * x + 1.3); }
// Level floor a small machine can stand on: the arm's side of the rock spine, the
// basin beyond it, and round both ends of it. Matches crash_ground.gd and ground_level.
inline bool worker_floor(double x, double y) {
    if (x < -16.0 || x > 28.0 || y < -8.0 || y > 46.0 + basin_rift_bend(x)) return false;
    if (x > -12.7 && x < 14.3 && y > -0.75 && y < 6.4) return false;   // the spine and its talus
    return !(std::abs(x) < 5.2 && y > 0.0 && y < 11.2);                // the ramp
}
// Leaves out every corner a clear straight line can skip.
template <class Clear>
std::vector<Vector3d> worker_route_pull(const std::vector<Vector3d>& way, Clear clear) {
    if (way.size() < 3) return way;
    std::vector<Vector3d> out{way.front()};
    for (std::size_t at = 0; at + 1 < way.size();) {
        std::size_t next = at + 1;
        for (std::size_t j = way.size() - 1; j > at + 1; --j) if (clear(way[at], way[j])) { next = j; break; }
        out.push_back(way[next]);
        at = next;
    }
    return out;
}
}  // namespace everward::simulation
