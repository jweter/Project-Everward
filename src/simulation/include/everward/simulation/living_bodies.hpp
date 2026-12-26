#pragma once
// Remote bodies (docs/LIVING_WORLD_MK2.md): once the player knows an animal well, the lander builds a
// machine in its likeness. The player stays in the ship and drives it by radio, so losing one costs a
// machine and never the player. One way of moving for each: walking, swimming, hovering, gliding. One
// way of being accepted for all: they call, so many times, and you call back as often.
// A new species needs a line in world_ways_v1 and nothing else here.
#include <algorithm>
#include <array>
#include <cmath>
#include <string>
#include "everward/simulation/living_beasts.hpp"
namespace everward::simulation {
enum class BodyMove { walk, swim, hover, glide };
struct BodyWay {
    BodyMove move;
    double mps, turn_rps;                // at its best
    double eye_m;                        // over its feet or its middle
    double low_m, high_m;                // walking: the lowest ground it goes on; swimming: water it needs, highest it comes; in the air: over the ground
    double reach_m;                      // so near they take it for one of their own
    double manner_mps;                   // faster than this among them is bad manners
    double hurt;                         // what a challenge does to it
};
inline constexpr std::array<BodyWay, world_kinds> world_ways_v1{{
    {BodyMove::hover, 2.4, 0.55, 0.0, 1.6, 70.0, 45.0, 1.8, 0.20},     // drifter
    {BodyMove::walk, 1.6, 0.60, 2.1, -0.30, 0.0, 24.0, 1.2, 0.45},     // walking table
    {BodyMove::swim, 3.2, 1.40, 0.0, 0.45, -0.25, 18.0, 2.7, 0.20},    // ribbon
    {BodyMove::walk, 0.30, 0.90, 0.34, 0.20, 0.0, 6.0, 0.4, 0.10},     // plume
    {BodyMove::walk, 1.7, 2.20, 0.13, -2.20, 0.0, 11.0, 1.1, 0.30},    // mirror crab
    {BodyMove::glide, 12.0, 0.80, 0.0, 2.0, 95.0, 70.0, 99.0, 0.35},   // knife kite
    {BodyMove::swim, 5.0, 0.35, 0.0, 5.0, -0.70, 90.0, 3.6, 0.40},     // longback
}};
inline constexpr double world_body_make_s = 30.0, world_pulse_s = 0.8, world_answer_wait_s = 5.0, world_say_gap_s = 1.4;
inline constexpr double world_kin_step = 0.25, world_body_far_m = 440.0;
struct WorldBody { int kind{-1}; double x{}, y{}, z{}, yaw{}, tip{}, mps{}, whole{1.0}; };   // the one the player is in; -1: none
struct BodyEye { double forward{}, turn{}, rise{}; };
struct BodyNow {   // what passes between them. Not part of a save.
    int call{}, said{};                  // how often they called, and how often the player has since
    double call_s{}, said_s{1e9}, quiet_s{3.0}, doubt{};
    int near{-1}, right{}, wrong{}, challenged{}, lost{}, calls{}; double near_m{1e9};
    std::string stopped{};
    [[nodiscard]] bool listening() const { return call > 0 && call_s >= call * world_pulse_s; }   // it is the player's turn
    [[nodiscard]] double pulse() const { return call > 0 && call_s < call * world_pulse_s && world_detail::fract(call_s / world_pulse_s) < 0.6 ? 1.0 : 0.0; }
    [[nodiscard]] double own_pulse() const { return said_s < 0.45 ? 1.0 : 0.0; }
};
inline bool body_can_be(int kind, double x, double y, double z) {
    const auto& w = world_ways_v1[static_cast<std::size_t>(kind)];
    if (!std::isfinite(x) || !std::isfinite(y) || !std::isfinite(z) || std::hypot(x, z) > world_body_far_m + 20.0) return false;
    const double ground = world_height(x, z);
    switch (w.move) {
    case BodyMove::walk: return ground >= w.low_m && world_slope(x, z) <= 0.95;
    case BodyMove::swim: return ground <= -w.low_m && y <= w.high_m + 1e-6 && y >= ground - 1e-6;
    default: return y >= std::max(0.0, ground) + 0.5 * w.low_m && y <= std::max(0.0, ground) + w.high_m + 60.0;
    }
}
// A height that suits it there.
inline double body_height(int kind, double x, double y, double z) {
    const auto& w = world_ways_v1[static_cast<std::size_t>(kind)];
    const double ground = world_height(x, z), top = std::max(0.0, ground);
    if (w.move == BodyMove::walk) return ground;
    if (w.move == BodyMove::swim) return std::clamp(y, std::min(w.high_m, ground + 0.4 * w.low_m), w.high_m);
    return std::clamp(y, top + w.low_m, top + w.high_m);
}
// The lander's balloon sets it down near its kind, but not among them. Where there is none now, where they pass.
inline WorldBody body_start(int kind, const std::array<Beast, world_beast_count>& beasts) {
    const auto& w = world_ways_v1[static_cast<std::size_t>(kind)];
    double cx = kind == 6 ? 0.0 : 10.0, cy = w.move == BodyMove::swim ? -2.0 : 14.0, cz = kind == 6 ? 215.0 : 10.0, least = 1e9;
    for (const auto& b : beasts) { const double d = std::hypot(b.x, b.z); if (b.kind == kind && b.here && d < least && d < world_body_far_m - 20.0) { least = d; cx = b.x; cy = b.y; cz = b.z; } }
    for (double r = 0.8 * w.reach_m; r < 400.0; r += std::max(1.0, 0.15 * w.reach_m)) for (int i = 0; i < 16; ++i) {
        const double a = 2.4 * i, x = cx + r * std::cos(a), z = cz + r * std::sin(a), y = body_height(kind, x, cy, z);
        if (std::hypot(x, z) > 3.0 && std::hypot(x, z) < world_body_far_m && body_can_be(kind, x, y, z)) return {kind, x, y, z, std::atan2(z - cz, cx - x), 0.0, 0.0, 1.0};
    }
    return {};
}
inline void body_move_v1(WorldBody& b, BodyNow& n, const BodyEye& eye, double dt) {
    using namespace world_detail;
    const auto& w = world_ways_v1[static_cast<std::size_t>(b.kind)];
    const double go = std::clamp(eye.forward, -1.0, 1.0), turn = std::clamp(eye.turn, -1.0, 1.0), rise = std::clamp(eye.rise, -1.0, 1.0);
    const double play = 0.5 + 0.5 * b.whole;             // a damaged one is slower, never stuck
    b.yaw = std::remainder(b.yaw + turn * w.turn_rps * dt, 2.0 * pi);
    double up = 0.0;
    if (w.move == BodyMove::glide) {                     // height is speed kept for later: down makes it faster, up makes it slower
        if (b.mps < 1.0) b.mps = w.mps;
        b.tip += std::clamp(0.55 * rise - b.tip, -0.9 * dt, 0.9 * dt);
        b.mps += dt * (-9.81 * 0.6 * std::sin(b.tip) + 0.22 * (w.mps * play - b.mps) + (go > 0.0 ? 2.2 * go : 1.5 * go));
        if (b.mps < 7.0) b.tip = std::min(b.tip, -0.15);  // too slow to hold itself up: the nose drops
        b.mps = std::clamp(b.mps, 6.0, 24.0);
        up = b.mps * std::sin(b.tip) - (go > 0.0 ? 0.0 : 0.35);
    } else {
        const double want = go * w.mps * play * (go < 0.0 ? 0.5 : 1.0), pull = w.mps * (w.move == BodyMove::hover ? 0.5 : w.reach_m > 60.0 ? 0.5 : 2.0);
        b.mps += std::clamp(want - b.mps, -pull * dt, pull * dt);
        if (want == 0.0 && std::abs(b.mps) < 0.02) b.mps = 0.0;
        if (w.move != BodyMove::walk) { up = rise * 0.6 * w.mps * play; b.tip += std::clamp(0.4 * rise - b.tip, -0.8 * dt, 0.8 * dt); }
    }
    if (go != 0.0) n.stopped.clear();
    const double flat = b.mps * (w.move == BodyMove::glide ? std::cos(b.tip) : 1.0);
    double x = b.x + flat * dt * std::cos(b.yaw), z = b.z - flat * dt * std::sin(b.yaw);
    // Round a stem, not through it.
    if (w.move == BodyMove::walk) for (const auto& t : world_trees(x - 4.0, z - 4.0, x + 4.0, z + 4.0)) {
        const double d = std::max(0.01, std::hypot(x - t.x, z - t.z)), room = world_stem_m(t) + 0.4 * world_kinds_v1[static_cast<std::size_t>(b.kind)].wide_m;
        if (d < room) { x = t.x + room * (x - t.x) / d; z = t.z + room * (z - t.z) / d; }
    }
    const double y = body_height(b.kind, x, b.y + up * dt, z);
    const bool far = std::hypot(x, z) > world_body_far_m && std::hypot(x, z) > std::hypot(b.x, b.z);
    if (!far && body_can_be(b.kind, x, y, z)) { b.x = x; b.y = y; b.z = z; return; }
    n.stopped = far ? "Farther out the ship loses the signal." : w.move == BodyMove::swim ? "Too shallow here." : world_height(x, z) < w.low_m ? "Too deep here." : "Too steep here.";
    if (w.move == BodyMove::glide) { b.yaw = std::remainder(b.yaw + 1.6 * dt, 2.0 * pi); b.y = body_height(b.kind, b.x, b.y, b.z); } else b.mps = 0.0;
}
// How well it is taken. good: 0 to 1, how much is known of the animal it copies; a poor copy is doubted sooner.
inline void body_manners_v1(WorldBody& b, BodyNow& n, double& kin, double good, const std::array<Beast, world_beast_count>& beasts, double t_s, double dt) {
    using namespace world_detail;
    const auto& w = world_ways_v1[static_cast<std::size_t>(b.kind)];
    n.near = -1; n.near_m = 1e9;
    for (std::size_t i = 0; i < world_beast_count; ++i) {
        const auto& o = beasts[i]; if (o.kind != b.kind || !o.here) continue;
        const double d = std::sqrt((o.x - b.x) * (o.x - b.x) + (o.y - b.y) * (o.y - b.y) + (o.z - b.z) * (o.z - b.z));
        if (d < n.near_m) { n.near_m = d; n.near = static_cast<int>(i); }
    }
    n.said_s += dt;
    if (kin >= 1.0) { n.call = 0; n.doubt = 0.0; return; }
    const bool among = n.near_m < w.reach_m;
    const double strict = 2.0 - std::clamp(good, 0.0, 1.0);
    n.quiet_s = std::max(0.0, n.quiet_s - dt);
    n.doubt = std::max(0.0, n.doubt + dt * (among && std::abs(b.mps) > w.manner_mps ? 0.16 * strict : -0.03));
    if (n.call > 0) {
        n.call_s += dt;
        const bool done = n.said > 0 && n.said_s > world_say_gap_s, late = n.said == 0 && n.call_s > n.call * world_pulse_s + world_answer_wait_s;
        if (n.call_s > n.call * world_pulse_s && (done || late || n.said > n.call)) {
            if (n.said == n.call) { ++n.right; kin = std::min(1.0, kin + world_kin_step); n.doubt = std::max(0.0, n.doubt - 0.3); n.quiet_s = 4.0; }
            else { if (!late) ++n.wrong; n.doubt += (late ? 0.10 : 0.34) * strict; n.quiet_s = 5.0; }
            n.call = n.said = 0;
        }
        if (n.near_m > 1.5 * w.reach_m) n.call = n.said = 0;
    } else if (among && n.quiet_s <= 0.0) { n.call = 1 + static_cast<int>(hash(b.kind, ++n.calls, static_cast<std::uint32_t>(t_s)) * 3.999); n.call_s = 0.0; n.said = 0; }
    if (n.doubt < 1.0) return;
    ++n.challenged; n.doubt = 0.2; n.quiet_s = 14.0; n.call = n.said = 0; kin = std::max(0.0, kin - world_kin_step);
    b.whole = std::max(0.0, b.whole - w.hurt * strict);
}
inline bool body_say_v1(const WorldBody& b, BodyNow& n) {
    if (b.kind < 0 || n.said_s < 0.12) return false;
    n.said_s = 0.0;
    if (n.call > 0 && n.call_s >= (n.call - 0.5) * world_pulse_s) ++n.said;   // whoever talks before they have finished is not heard
    return true;
}
// Accepted, they come along: each to a place of its own beside the body.
inline void body_follow_v1(Beast& b, double& follow, const WorldBody& body, bool kin, double t_s, double dt) {
    using namespace world_detail;
    const auto& w = world_ways_v1[static_cast<std::size_t>(b.kind)];
    const bool with = kin && body.kind == b.kind && b.here && !b.cold && b.kind != 3 && std::hypot(b.x - body.x, b.z - body.z) < 2.5 * w.reach_m;
    follow = std::clamp(follow + dt * (with ? 0.10 : -0.10), 0.0, 1.0);
    if (follow <= 0.0 || body.kind != b.kind) return;
    const double f = smooth(0.0, 1.0, follow), wide = world_kinds_v1[static_cast<std::size_t>(b.kind)].wide_m;
    const double a = 2.4 * b.which + 0.15 * std::sin(t_s * 0.3 + b.which), r = wide * (1.5 + 0.9 * std::sqrt(static_cast<double>(b.which)));
    const double x = mix(b.x, body.x + r * std::cos(a), f), z = mix(b.z, body.z + r * std::sin(a), f);
    const double y = body_height(b.kind, x, mix(b.y, body.y + 0.25 * wide * std::sin(1.7 * b.which + 0.5 * t_s), f), z);
    if (!body_can_be(b.kind, x, y, z)) return;
    b.x = x; b.y = y; b.z = z; b.yaw += f * std::remainder(body.yaw - b.yaw, 2.0 * pi); b.mps = mix(b.mps, std::abs(body.mps), f);
}
}  // namespace everward::simulation
