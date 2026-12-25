#include "everward/simulation/flyer.hpp"
#include <cstdio>
#undef NDEBUG
#include <cassert>
#include <limits>
using namespace everward::simulation;
int main() {
    constexpr double dt = 0.05;
    // Hovering costs what the weight and the exhaust speed say, no more.
    FlyerMotion m{{0, 0, 0}, {}, 1.0};
    for (int i = 0; i < 200; ++i) m = flyer_step(m, {}, -3.6, dt);
    assert(std::abs(m.at.z) < 1e-9 && std::abs(m.at.x) < 1e-9);
    const double hover = (1.0 - m.gas_kg) / 10.0, expect = (flyer_dry_kg + 1.0) * flyer_gravity / flyer_exhaust_mps;
    assert(std::abs(hover - expect) < 0.03 * expect);
    // Asked to go, it gathers speed, holds it, and stops again when let go.
    for (int i = 0; i < 400; ++i) m = flyer_step(m, {flyer_speed_mps, 0, 0}, -3.6, dt);
    assert(std::abs(m.v.x - flyer_speed_mps) < 1e-6 && m.at.x > 30.0);
    const double x = m.at.x;
    for (int i = 0; i < 400; ++i) m = flyer_step(m, {}, -3.6, dt);
    assert(std::abs(m.v.x) < 1e-9 && m.at.x - x < 6.0 && m.at.x > x);
    // Never quicker than its jets can push, however hard it is asked.
    const auto kick = flyer_step(m, {100, 0, 0}, -3.6, dt);
    assert(kick.v.x <= flyer_accel_mps2 * dt + 1e-12);
    // On the ground and not asked to rise it burns nothing. It cannot sink through.
    FlyerMotion down{{0, 0, -3.6}, {}, 0.5};
    for (int i = 0; i < 100; ++i) down = flyer_step(down, {0, 0, -1}, -3.6, dt);
    assert(down.at.z == -3.6 && down.gas_kg == 0.5 && down.v.z == 0.0);
    // Standing on its legs it does not slide.
    down = flyer_step(down, {3, 0, 0}, -3.6, dt);
    assert(down.at.x == 0.0 && down.gas_kg == 0.5);
    // Out of gas it falls, and lands: no push from nothing.
    FlyerMotion dry{{0, 0, 0}, {}, 0.0};
    for (int i = 0; i < 40; ++i) dry = flyer_step(dry, {0, 0, 1}, -3.6, dt);
    assert(std::abs(dry.v.z + flyer_gravity * 2.0) < 1e-9);
    for (int i = 0; i < 400; ++i) dry = flyer_step(dry, {0, 0, 1}, -3.6, dt);
    assert(dry.at.z == -3.6 && dry.gas_kg == 0.0);
    // The gas it says it needs to get home really does get it home, from anywhere, full or nearly empty.
    for (const Vector3d from : {Vector3d{0, 0, -3.6}, Vector3d{25, 60, 2}, Vector3d{-9, 5, 9}, Vector3d{1, 1, -3.5}, Vector3d{40, -8, 0}}) {
        const Vector3d pad{2, 3, -3.6};
        FlyerMotion h{from, {}, flyer_home_gas_kg(from, pad)};
        bool there = false;
        for (int i = 0; i < 6000 && !there; ++i) {
            h = flyer_step(h, flyer_way(h, pad, -3.6), -3.6, dt);
            there = flyer_landed(h, pad);
        }
        assert(there && h.gas_kg > 0.0);
        assert(h.gas_kg < 0.6 * flyer_home_gas_kg(from, pad));   // and it is not wildly timid
    }
    // It crosses high enough to clear the wreck and the dish.
    FlyerMotion c{{20, 40, -3.6}, {}, 1.0};
    const Vector3d pad{0, 0, -3.6};
    for (int i = 0; i < 6000 && !flyer_landed(c, pad); ++i) {
        c = flyer_step(c, flyer_way(c, pad, -3.6), -3.6, dt);
        const double from = std::hypot(c.at.x - 20, c.at.y - 40), to = std::hypot(c.at.x, c.at.y);
        if (from > 1.0 && to > 1.0) assert(c.at.z > flyer_cruise_z_m - 0.8);
    }
    // The search rows pass within sight of every spot it is meant to cover.
    const auto rows = flyer_search_rows();
    for (double sx = -14; sx <= 24; sx += 1) for (double sy = -6; sy <= 64; sy += 1) {
        double best = 1e9;
        for (std::size_t i = 1; i < rows.size(); ++i) {
            const double dx = rows[i].x - rows[i-1].x, dy = rows[i].y - rows[i-1].y, ll = dx*dx + dy*dy;
            const double u = std::clamp(((sx - rows[i-1].x)*dx + (sy - rows[i-1].y)*dy) / ll, 0.0, 1.0);
            best = std::min(best, std::hypot(sx - rows[i-1].x - u*dx, sy - rows[i-1].y - u*dy));
        }
        assert(best <= flyer_sight_m);
    }
    Flyer f; f.pad_m = pad;
    assert(flyer_valid(f));
    f.gas_kg = flyer_tank_kg + 0.1; assert(!flyer_valid(f));
    f.gas_kg = std::numeric_limits<double>::quiet_NaN(); assert(!flyer_valid(f));
    f.gas_kg = 0.5; f.state = "lost"; assert(!flyer_valid(f));
    f.state = "searching"; f.row = rows.size(); assert(!flyer_valid(f));
    f.row = 0; assert(flyer_valid(f));
    std::puts("FLYER_PASS");
}
