#pragma once
// The animals round the landing place (docs/LIVING_WORLD_MK1.md). Where each would be if nobody
// came is a pure function of time. What the rover does to it (fright, curiosity, a few steps
// aside) is kept while the game runs and is no part of a save: loaded, they have calmed down.
#include "everward/simulation/living_ground.hpp"

namespace everward::simulation {
inline constexpr std::size_t world_kinds = 7;
inline constexpr std::array<const char*, world_kinds> world_kind_ids{{"drifter", "table", "ribbon", "plume", "crab", "kite", "longback"}};
struct WorldKind { int many; double wide_m, seen_m, shy_m, near_m; bool land; };
// How many, how big, from how far the eye makes them out, how near a quick rover may come, how near a slow one.
inline constexpr std::array<WorldKind, world_kinds> world_kinds_v1{{
    {9, 5.0, 170.0, 22.0, 6.0, false}, {7, 5.5, 130.0, 30.0, 9.0, true}, {14, 2.4, 75.0, 14.0, 4.0, false}, {42, 0.8, 24.0, 15.0, 2.2, true},
    {12, 0.7, 34.0, 11.0, 0.8, true}, {5, 6.5, 260.0, 0.0, 0.0, false}, {1, 38.0, 420.0, 0.0, 0.0, false}}};
inline constexpr std::size_t world_beast_count = 90;
inline constexpr double world_lie_down_c = 3.0;          // below this the tables stop walking

struct Beast {
    int kind{}, which{};
    bool here{};                         // not all of them stay the year
    double x{}, y{}, z{}, yaw{};         // yaw: 0 looks east, a quarter turn looks north
    double mps{};                        // for its gait
    double open{};                       // 0 shut, 1 wide open: bell, back, fan, shell or wing
    double glow{};
    bool answer{};                       // it has noticed the rover and does something about it
    bool habit{}, cold{};                // doing now what is worth seeing: its habit, and what the season makes of it
};
// What the rover did to it. near: a drifter come down to its lamp. thaw: a plume in its warmth. warn: seconds a table has stood up to it.
struct BeastMood { double fright{}, aside_x{}, aside_z{}, shut{}, near{}, thaw{}, warn{}, spent{}, follow{}; };
// What they can see, hear and feel of the rover.
struct RoverSeen {
    double x{}, z{}, mps{}, still_s{}; bool lamp{}, there{};
    bool warm{};                         // the shutters of its heat source are open
    bool hum{};                          // it runs its motors standing: a low note
    bool soft{};                         // on feet that make no noise
    int flashes{}; double reply_s{1e9};  // its lamp went on so many times, and the ribbons began to answer so long ago
    int warned_by{-1};                   // the table nearest to it, which is the one that stands up to it
    double sing_s{};                     // seconds of its answer the long one has left
    int hunter{-1}; double stoop_s{};    // the kite that took it for prey, and how far into its fall it is
    double prey_x{}, prey_y{}, prey_z{}, prey_mps{};   // what that kite is after: the rover, or a body the player is in
    std::array<bool, world_kinds> kin{}; // these took the player for one of their own, and know the rover belongs to them
};
inline constexpr double world_warn_m = 10.5, world_kick_m = 5.0, world_warn_s = 6.0, world_stoop_s = 7.0, world_flash_s = 0.7;
inline double world_reply_s(int flashes) { return 2.0 * (flashes * world_flash_s + 1.4); }   // it says it twice

namespace world_detail {
struct Walk { double x, z, yaw, mps; };
// From one spot to the next, then a rest there, each leg `every` seconds.
inline Walk walk(double t, double every, double reach, std::uint32_t seed, double go = 0.62) {
    const double leg = std::floor(t / every), f = t / every - leg;
    const auto k = static_cast<std::int64_t>(leg);
    const auto at = [&](std::int64_t i, std::uint32_t s) { return reach * (2.0 * hash(i, 7, seed + s) - 1.0); };
    const double ax = at(k, 0), az = at(k, 1), bx = at(k + 1, 0), bz = at(k + 1, 1), cx = at(k + 2, 0), cz = at(k + 2, 1);
    const double m = smooth(0.0, go, f), u = std::clamp(f / go, 0.0, 1.0);
    const double y0 = std::atan2(-(bz - az), bx - ax), y1 = std::atan2(-(cz - bz), cx - bx);
    return {mix(ax, bx, m), mix(az, bz, m), y0 + smooth(0.75, 1.0, f) * std::remainder(y1 - y0, 2.0 * pi), std::hypot(bx - ax, bz - az) * 6.0 * u * (1.0 - u) / (go * every)};
}
}  // namespace world_detail

// Which passes the long one makes along the bay: north in spring, south in autumn, once a day.
inline double longback_way(double t_s) {   // 0 to 1 along the bay; below 0 when it is not there
    const double year = world_year(t_s), day = world_detail::fract(t_s / world_day_s);
    const bool spring = year > 0.03 && year < 0.17, autumn = year > 0.56 && year < 0.71;
    return (spring || autumn) && day > 0.27 && day < 0.62 ? (day - 0.27) / 0.35 : -1.0;
}

// The year, the weather and the sun are the same for all of them at one moment.
struct WorldMoment {
    double t_s; WorldYear year; WorldWeather weather; WorldSun sun;
    explicit WorldMoment(double t) : t_s(t), year(world_year_now(t)), weather(world_weather(t)), sun(world_sun(t)) {}
};
// Beast number i as it would be without a visitor.
inline Beast world_beast(std::size_t i, const WorldMoment& now) {
    using namespace world_detail;
    const double t_s = now.t_s; const auto& year = now.year; const auto& weather = now.weather; const auto& sun = now.sun;
    Beast b; std::size_t n = i;
    for (std::size_t k = 0; k < world_kinds; ++k) { if (n < static_cast<std::size_t>(world_kinds_v1[k].many)) { b.kind = static_cast<int>(k); break; } n -= static_cast<std::size_t>(world_kinds_v1[k].many); }
    b.which = static_cast<int>(n);
    const double day = fract(t_s / world_day_s), light = smooth(-0.06, 0.12, sun.up), night = 1.0 - smooth(-0.12, 0.02, sun.up);
    const double own = hash(b.which, b.kind, 51), more = hash(b.which, b.kind, 52);
    const auto seed = static_cast<std::uint32_t>(100 + 20 * b.kind);
    switch (b.kind) {
    case 0: {   // drifters: up with the warmth of the day, down to the water to drink at dusk
        const bool leaving = year.turn > 0.25;
        b.here = leaving ? year.leaf > 0.25 && year.turn > 0.0 : year.leaf > 0.12;
        const auto w = walk(t_s + 90.0 * own, 260.0, 70.0, seed + static_cast<std::uint32_t>(b.which) * 3u, 0.95);
        const double row = -56.0 + 14.0 * b.which, drink = smooth(0.70, 0.75, day) * smooth(0.90, 0.85, day) * (leaving ? 0.0 : 1.0);
        const double sea_x = -30.0 + row * 0.9 + 0.12 * w.x, sea_z = world_coast_z(sea_x) + 16.0 + 14.0 * own;
        b.x = mix(20.0 + w.x + 0.4 * row, sea_x, drink); b.z = mix(20.0 + w.z, sea_z, drink);
        const double ground = std::max(0.0, world_height(b.x, b.z));
        const double high = mix(9.0, 15.0 + 26.0 * more, light) + 3.0 * std::sin(t_s / 17.0 + 6.0 * own);
        b.y = mix(ground + high, 3.4 + 0.25 * std::sin(t_s / 3.0 + own * 6.0), drink);
        if (leaving) {   // the ones that go south, high and in a line
            const double go = fract(t_s / 400.0 + 0.045 * b.which);
            b.x = 60.0 - 14.0 * b.which + 260.0 * (go - 0.5); b.z = -260.0 + 900.0 * go; b.y = 40.0 + 26.0 * go + 4.0 * own; b.yaw = -1.3; b.cold = true;
        } else b.yaw = w.yaw;
        b.mps = 0.8; b.open = 0.5 + 0.5 * std::sin(t_s * 0.9 + own * 6.3); b.glow = 0.12 + 0.88 * night; b.habit = drink > 0.9;
        break;
    }
    case 1: {   // tables: graze light with their backs, and stand together at night
        b.here = true;
        const auto herd = walk(t_s, 600.0, 46.0, seed); const auto w = walk(t_s + 60.0 * own, 74.0, 13.0, seed + 10u + static_cast<std::uint32_t>(b.which) * 3u, 0.55);
        const double asleep = smooth(world_lie_down_c + 1.5, world_lie_down_c - 1.5, year.mean_c), ring = std::max(asleep, 1.0 - smooth(-0.05, 0.10, sun.up));
        const double a = 2.0 * pi * b.which / 7.0, hx = mix(herd.x, 0.0, asleep), hz = mix(herd.z, 0.0, asleep);
        b.x = 52.0 + hx + mix(w.x, 6.2 * std::cos(a), ring); b.z = -72.0 + hz + mix(w.z, 6.2 * std::sin(a), ring);
        b.mps = (w.mps + 0.4 * herd.mps) * (1.0 - ring);
        b.yaw = w.yaw + ring * std::remainder(std::atan2(std::sin(a), -std::cos(a)) - w.yaw, 2.0 * pi);
        b.open = light * (1.0 - asleep) * (1.0 - 0.45 * weather.wet); b.glow = 0.0;
        b.habit = asleep < 0.1 && ring > 0.9; b.cold = asleep > 0.9;
        break;
    }
    case 2: {   // ribbons: a school along the shore, over the sand by day and brighter than the water at night
        b.here = true;
        const auto w = walk(t_s, 95.0, 1.0, seed, 0.9);
        const double lag = 0.9 * b.which, along = 46.0 * walk(t_s - lag, 95.0, 1.0, seed, 0.9).x;
        b.x = -8.0 + along + 3.0 * std::sin(t_s * 0.31 + 5.0 * own); b.z = world_coast_z(b.x) + 15.0 + 5.0 * more + 3.5 * std::sin(t_s * 0.21 + 9.0 * own + b.x / 14.0);
        const double floor = world_height(b.x, b.z);
        b.y = std::min(-0.32 - 0.25 * year.ice, std::max(floor + 0.25, -0.5 - 0.5 * more + 0.15 * std::sin(t_s * 0.5 + own * 7.0)));
        const double next = 46.0 * walk(t_s - lag + 0.5, 95.0, 1.0, seed, 0.9).x;
        b.yaw = next >= along ? 0.2 * std::sin(t_s * 0.4 + own * 6.0) : pi + 0.2 * std::sin(t_s * 0.4 + own * 6.0); b.mps = 0.6 + 46.0 * w.mps;
        b.open = 1.0; b.glow = night * (0.55 + 0.45 * std::sin(t_s * 1.6 - 0.8 * b.which)); b.habit = night > 0.9 && year.ice < 0.4; b.cold = year.ice > 0.8;
        break;
    }
    case 3: {   // plumes: beds of fans in the damp ground above the beach
        b.here = true;
        const int bed = b.which % 3; const double a = 2.4 * b.which, r = 0.75 * std::sqrt(static_cast<double>(b.which / 3) + 0.6) * (0.85 + 0.3 * own);
        const double cx = bed == 0 ? 18.0 : bed == 1 ? -34.0 : 47.0;
        b.x = cx + r * std::cos(a); b.z = world_coast_z(cx) - 17.0 - 3.0 * bed + r * std::sin(a); b.yaw = a;
        const double asleep = smooth(5.0, 2.0, year.mean_c);
        b.open = (1.0 - asleep) * (0.86 + 0.14 * std::sin(t_s * 0.7 + 6.0 * own)); b.glow = 0.0; b.cold = asleep > 0.9;
        break;
    }
    case 4: {   // mirror crabs: under the trees by day, about at dusk and in the night; in the cold they find what is warm
        b.here = true;
        const double cold = smooth(3.0, 0.5, year.mean_c), about = std::max(0.35, 1.0 - 0.6 * light);
        const auto w = walk(t_s + 40.0 * own, 38.0, 9.0 + 9.0 * about, seed + static_cast<std::uint32_t>(b.which) * 3u, 0.35);
        const double a = 2.0 * pi * (b.which + 0.3 * own) / 12.0, r = 2.9 + 0.5 * more;
        b.x = mix(-22.0 + 9.0 * std::cos(a) + w.x, r * std::cos(a), cold); b.z = mix(34.0 + 9.0 * std::sin(a) + w.z, r * std::sin(a), cold);
        b.mps = w.mps * (1.0 - cold); b.yaw = w.yaw + cold * std::remainder(std::atan2(std::sin(a), -std::cos(a)) - w.yaw, 2.0 * pi);
        b.open = 1.0 - cold; b.cold = cold > 0.9;
        break;
    }
    case 5: {   // knife kites: round the rising air over the hill by day, and down on something small
        b.here = true;
        const double fly = smooth(0.03, 0.16, sun.up) * (1.0 - 0.8 * weather.wet), turn = t_s / (15.0 + 5.0 * own) + 2.0 * pi * own, r = 42.0 + 26.0 * more;
        const double dive_at = fract(t_s / 130.0 + 0.2 * b.which), dive = fly > 0.95 ? smooth(0.0, 0.055, dive_at) * smooth(0.16, 0.08, dive_at) : 0.0;
        const auto& s = world_stacks[0];
        const double pa = 1.3 * b.which, px = s.x + 6.0 * std::cos(pa), pz = s.z + 6.0 * std::sin(pa);
        const double fx = -6.0 + r * std::cos(turn), fz = -8.0 + r * std::sin(turn);
        b.x = mix(px, mix(fx, -14.0 + 0.5 * fx, dive), fly); b.z = mix(pz, mix(fz, 20.0 + 0.4 * fz, dive), fly);
        const double ground = std::max(0.0, world_height(b.x, b.z));
        b.y = mix(world_height(px, pz) + 0.4, ground + mix(34.0 + 22.0 * own + 5.0 * std::sin(t_s / 23.0 + own * 9.0), 3.2, dive), fly);
        b.yaw = std::atan2(-std::cos(turn), -std::sin(turn)); b.mps = 12.0 * fly; b.open = fly; b.habit = dive > 0.05; b.cold = year.snow_m > 0.04;
        break;
    }
    default: {   // the long one: past the bay on its way, twice a year
        const double way = longback_way(t_s), up = way < 0.0 ? 0.0 : std::pow(std::max(0.0, std::sin(2.0 * pi * (t_s / 64.0))), 0.6);
        const bool autumn = world_year(t_s) > 0.5;
        b.here = way >= 0.0;
        const double s = autumn ? 1.0 - way : way;
        b.x = 300.0 - 620.0 * s; b.z = 330.0 - 75.0 * std::sin(pi * s); b.y = -7.5 + 6.6 * up;
        b.yaw = (autumn ? 0.0 : pi) + 0.25 * std::cos(pi * s); b.mps = 620.0 / (0.35 * world_day_s); b.open = up; b.glow = 0.0;
        b.habit = b.here && up > 0.4; b.cold = autumn && up > 0.4;
        break;
    }
    }
    if (world_kinds_v1[static_cast<std::size_t>(b.kind)].land) b.y = world_height(b.x, b.z);
    return b;
}

inline Beast world_beast(std::size_t i, double t_s) { return world_beast(i, WorldMoment(t_s)); }

// A visitor changes what they do. Gives the beast as it is now.
inline Beast beast_step_v1(std::size_t i, const WorldMoment& now, const RoverSeen& rover, BeastMood& m, double dt) {
    using namespace world_detail;
    Beast b = world_beast(i, now);
    const auto& kind = world_kinds_v1[static_cast<std::size_t>(b.kind)];
    const bool asleep = b.cold && (b.kind == 1 || b.kind == 3 || b.kind == 4);
    if (rover.there && b.here && !asleep && kind.shy_m > 0.0) {
        const double dx = b.x + m.aside_x - rover.x, dz = b.z + m.aside_z - rover.z, d = std::max(0.2, std::hypot(dx, dz));
        const double quick = smooth(0.9, 2.4, rover.mps), shy = kind.shy_m * (rover.soft ? 0.45 : 1.0);
        double scare = std::max(quick * smooth(shy, 0.6 * shy, d), rover.mps > 0.05 ? smooth(kind.near_m, 0.6 * kind.near_m, d) : 0.0);
        if (rover.hum && b.kind != 2) scare = std::max(scare, 0.8 * smooth(20.0, 8.0, d));
        // A table that is close does not run. It stands up to what comes, one of them for the whole herd.
        if (b.kind == 1 && d < world_warn_m + 2.0) scare = 0.0;
        if (rover.kin[static_cast<std::size_t>(b.kind)]) scare = 0.0;
        m.spent = std::max(0.0, m.spent - dt);
        m.warn = b.kind == 1 && rover.warned_by == static_cast<int>(i) && d < world_warn_m && m.spent <= 0.0 ? m.warn + dt : std::max(0.0, m.warn - 0.8 * dt);
        const bool dark = now.sun.up < 0.02, warmed = rover.warm && rover.still_s > 2.0 && (dark || now.year.mean_c < 6.0);
        const bool lured = b.kind == 0 && !b.cold && dark && rover.lamp && rover.still_s > 2.0 && d < 150.0 && m.fright < 0.3;
        const bool drawn = b.kind == 4 && ((rover.still_s > 3.0 && d < 36.0) || (warmed && d < 60.0));
        if (b.kind == 0) m.near = std::clamp(m.near + dt * (lured && d < 30.0 ? 0.22 : -0.10), 0.0, 1.0);
        m.fright = std::clamp(m.fright + dt * (scare > 0.05 ? 1.6 * scare : -0.07), 0.0, 1.0);
        if (b.kind != 3 && b.kind != 5) {
            double vx = 0.0, vz = 0.0;
            if (m.warn > 0.0) {}   // it stands
            else if (m.fright > 0.3) { const double run = (b.kind == 4 ? 2.6 : b.kind == 1 ? 1.5 : 1.8) * m.fright; vx = run * dx / d; vz = run * dz / d; }
            // A crab comes to look at a thing that shines and keeps still.
            else if (lured) { const double gap = d - (4.5 + 1.3 * b.which), come = std::clamp(gap, -1.0, 2.4); vx = -come * dx / d; vz = -come * dz / d; }
            else if (drawn) {   // each has its own place in the ring round the rover
                const double a = 2.0 * pi * (b.which + 0.4 * hash(b.which, 2, 53)) / 12.0, r = warmed ? 1.3 + 0.07 * b.which : 1.5 + 0.11 * b.which, tx = (d < 6.0 ? r * std::cos(a) : 0.0) - dx, tz = (d < 6.0 ? r * std::sin(a) : 0.0) - dz;
                const double gap = std::max(0.01, std::hypot(tx, tz)), come = std::min(0.8 + 0.3 * hash(b.which, 1, 53), 2.0 * gap); vx = come * tx / gap; vz = come * tz / gap;
            }
            else if (!drawn) { const double back = std::hypot(m.aside_x, m.aside_z); if (back > 0.05) { const double home = std::min(b.kind == 0 ? 1.4 : 0.45, back); vx = -home * m.aside_x / back; vz = -home * m.aside_z / back; } }
            if (((drawn || lured) && m.fright <= 0.3) || m.warn > 0.0) {   // it no longer follows its own way, only yours
                const Beast then = world_beast(i, now.t_s - dt); vx -= (b.x - then.x) / dt; vz -= (b.z - then.z) / dt;
            }
            // Nobody waits to be run over, and nobody is: a crab is out of the way before the wheel is there.
            if (b.kind == 4 && d < 1.0) { vx += 5.0 * dx / d; vz += 5.0 * dz / d; }
            const double far = b.kind == 0 ? 170.0 : b.kind == 4 ? 65.0 : 40.0;
            m.aside_x = std::clamp(m.aside_x + vx * dt, -far, far); m.aside_z = std::clamp(m.aside_z + vz * dt, -far, far);
            const double go = std::hypot(vx, vz);
            if (go > 0.15 && b.kind != 0) { b.mps = go; b.yaw = std::atan2(-vz, vx); }
            if (b.kind == 4 && m.fright < 0.3 && rover.still_s > 3.0 && d < 5.0) { b.habit = true; b.answer = warmed; b.yaw = std::atan2(dz, -dx); }
            if (b.kind == 0) b.answer = m.near > 0.6;
            if (m.warn > 0.0) { b.yaw = std::atan2(dz, -dx); b.mps = 0.0; b.open = 1.0; b.answer = m.warn > 0.5; }
        }
    } else m.fright = std::max(0.0, m.fright - 0.07 * dt);
    // A lid opens for warmth, whatever the month.
    const double gap = std::hypot(b.x - rover.x, b.z - rover.z);
    m.thaw = b.kind == 3 && asleep ? std::clamp(m.thaw + dt * (rover.there && rover.warm && rover.still_s > 1.0 && gap < 4.5 ? 0.20 : -0.10), 0.0, 1.0) : 0.0;
    m.shut = std::clamp(m.shut + dt * (m.fright > 0.25 ? 5.0 : -0.09), 0.0, 1.0);
    b.x += m.aside_x; b.z += m.aside_z;
    if (kind.land) {
        const double floor = world_height(b.x, b.z);
        if (floor < 0.3) { m.aside_x *= 0.98; m.aside_z *= 0.98; }
        b.y = std::max(0.0, floor);
    } else if (b.kind == 0) {
        const double low = std::max(0.0, world_height(b.x, b.z)) + 5.2 + 0.4 * b.which + 0.3 * std::sin(now.t_s * 0.6 + b.which);
        b.y = mix(b.y, low, smooth(0.0, 1.0, m.near)) + 7.0 * m.fright; b.glow = std::max(b.glow, m.near);
    }
    if (b.kind == 1 || b.kind == 3) { if (b.kind == 3 && m.shut > 0.03 && m.shut < 0.97 && m.fright <= 0.25 && !asleep) b.habit = true; b.open *= 1.0 - m.shut; }
    if (b.kind == 3 && m.thaw > 0.0) { b.open = std::max(b.open, 0.9 * smooth(0.2, 1.0, m.thaw)); b.answer = m.thaw > 0.6; }
    if (b.kind == 2) b.glow = std::max(b.glow, (1.0 - smooth(-0.12, 0.02, now.sun.up)) * m.fright);
    if (!rover.there || !b.here) return b;
    if (b.kind == 2 && rover.reply_s < world_reply_s(rover.flashes) && b.glow > 0.0) {   // as many flashes as it was shown, all of them at once
        const double said = std::fmod(rover.reply_s, 0.5 * world_reply_s(rover.flashes)) / world_flash_s;
        b.glow = said < rover.flashes && fract(said) < 0.55 ? 1.0 : 0.03; b.answer = true;
    }
    if (b.kind == 5 && rover.hunter == b.which && rover.stoop_s > 0.0) {   // down on the thing that runs, and up again if it stops
        const double s = world_stoop_s - rover.stoop_s, down = smooth(0.0, 3.4, s) * smooth(world_stoop_s, 4.2, s);
        const double ground = rover.prey_y + (rover.prey_mps > 0.0 ? 0.4 : 4.0);
        const double ax = b.x, az = b.z;
        b.x = mix(b.x, rover.prey_x, down); b.z = mix(b.z, rover.prey_z, down); b.y = mix(b.y, ground, down);
        if (s < 4.0) b.yaw = std::atan2(-(rover.prey_z - az), rover.prey_x - ax);
        b.answer = s > 0.4; b.habit = true;
    }
    if (b.kind == 6 && rover.sing_s > 0.0) { b.y = std::max(b.y, mix(b.y, -0.7, smooth(0.0, 2.0, rover.sing_s))); b.open = 1.0; b.glow = 0.55 + 0.45 * std::sin(now.t_s * 1.3); b.answer = true; }
    return b;
}
}  // namespace everward::simulation
