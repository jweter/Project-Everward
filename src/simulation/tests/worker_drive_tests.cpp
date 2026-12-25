// Worker Drive Mk I (docs/WORKER_ORDERS_MK1.md): the way a hand-driven worker remembers.
#include "everward/simulation/worker_drive.hpp"
#include <cassert>
#include <cmath>
#include <cstdio>
using namespace everward::simulation;
int main() {
    const double z = -3.65;
    // Crumbs fall every so often, and the way home is as long as the way out.
    WorkerTrail t{{0, 0, z}};
    for (int i = 1; i <= 100; ++i) worker_trail_step(t, {i * 0.05, 0, z});
    assert(std::abs(worker_trail_m(t, {5, 0, z}) - 5.0) < 1e-9 && t.size() < 16);
    // Driving back over its own tracks takes the crumbs up again.
    for (int i = 99; i >= 40; --i) worker_trail_step(t, {i * 0.05, 0, z});
    assert(std::abs(worker_trail_m(t, {2, 0, z}) - 2.0) < 0.05);
    // A loop is cut where it closes, so it never drives a circle on the way home.
    WorkerTrail loop{{0, 0, z}};
    for (int i = 1; i <= 40; ++i) worker_trail_step(loop, {i * 0.05, 0, z});
    for (int i = 1; i <= 126; ++i) worker_trail_step(loop, {2.0 + std::sin(i * 0.05), 1.0 - std::cos(i * 0.05), z});
    assert(worker_trail_m(loop, {2, 0, z}) < 2.5);
    // It is taken home crumb by crumb, and ends exactly where it started.
    Vector3d at{5, 1, z};
    WorkerTrail back{{0, 0, z}, {3, 0, z}};
    int steps = 0;
    while (!back.empty()) { at = worker_trail_back(back, at, 0.03); assert(++steps < 1000); }
    assert(at.x == 0.0 && at.y == 0.0 && std::abs(steps * 0.03 - (std::hypot(2.0, 1.0) + 3.0)) < 0.1);
    // The ground small machines can stand on: the floor on both sides, round both ends of the spine, never under it.
    assert(worker_floor(2.8, -2.5) && worker_floor(2.0, 18.0) && worker_floor(16.0, 2.0) && worker_floor(-14.0, 0.0));
    assert(!worker_floor(3.0, 0.0) && !worker_floor(0.0, 8.0) && !worker_floor(3.0, 4.0) && !worker_floor(5.0, 48.0) && !worker_floor(40.0, 10.0) && !worker_floor(0.0, -20.0));
    // Saved crumbs are checked.
    assert(worker_trail_valid({{0, 0, z}, {0.4, 0, z}}, z) && !worker_trail_valid({{0, 0, z}, {9, 0, z}}, z) && !worker_trail_valid({{0, 0, 1.0}}, z));
    // Corners a straight line can skip are pulled out; the ones that go round something stay.
    const auto clear = [](const Vector3d& a, const Vector3d& b) {   // a wall on x = 1 with its end at y = 1
        const bool crosses = (a.x - 1.0) * (b.x - 1.0) < 0.0;
        return !crosses || a.y + (b.y - a.y) * (1.0 - a.x) / (b.x - a.x) > 1.0;
    };
    const auto pulled = worker_route_pull({{0, 0, z}, {0.2, 0.5, z}, {0.5, 1.0, z}, {1.0, 1.4, z}, {1.5, 1.0, z}, {2, 0, z}}, clear);
    assert(pulled.size() >= 3 && pulled.size() <= 4 && pulled.front().x == 0 && pulled.back().x == 2);
    std::puts("WORKER_DRIVE_UNIT_OK");
}
