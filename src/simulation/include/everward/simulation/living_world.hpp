#pragma once
// Living World Mk I (docs/LIVING_WORLD_MK1.md). Versioned gameplay balance (v1).
//
// A planet on a road of its own round the same sun, with air and life. The probe reads its light,
// crosses with the whole ship, sets a lander down by a bay, and learns what lives there by
// watching. The ship stays in a high, loose orbit; what stands on the ground never comes back up.
#include "everward/simulation/living_beasts.hpp"
#include <string>

namespace everward::simulation {
inline constexpr double world_light_s = 90.0;            // of steady looking, to read its light
inline constexpr double world_way_s = 3600.0;            // an eighth of its year
inline constexpr double world_burn_mps = 80.0;           // each way: the thick air does the stopping there, and the dock's own road here
inline constexpr double world_spare_kg = 15.0;
inline constexpr double world_lander_iron_kg = 180.0;    // the lander, its shell and the rover: made on the way
inline constexpr double world_fall_s = 78.0;             // from the edge of the air to the ground
inline constexpr double world_drive_mps = 3.4, world_creep_mps = 0.7, world_turn_rps = 0.9;
inline constexpr double world_wade_m = 0.35, world_steep = 0.62;
inline constexpr double world_eye_m = 1.35;
inline constexpr double world_look_s = 10.0, world_habit_s = 7.0, world_cold_s = 6.0, world_read_s = 4.0;
inline constexpr double world_balloon_m = 46.0;
inline constexpr std::array<const char*, 3> world_reading_ids{{"air", "water", "leaf"}};

struct WorldNote { double look_s{}, habit_s{}, cold_s{}; };   // watched calmly, ever
struct WorldRover { double x{0.0}, z{5.5}, yaw{-1.5707963267948966}, mps{}; bool lamp{}; };   // it rolls off toward the sea

struct LivingWorld {
    double light_s{};                    // of the light read
    std::string stage{"home"};           // home, out, there, back
    double left_s{};                     // of the way
    std::string lander{"none"};          // none, aboard, waiting (for morning), falling, down
    double fall_s{};                     // of the fall left
    double paid_own_kg{}, paid_dock_kg{};   // iron for the lander, from the ship and from the dock
    std::string name{};
    WorldRover rover{};
    std::array<WorldNote, world_kinds> notes{};
    std::array<double, 3> readings{};    // seconds of each
    std::array<bool, 4> seasons{};       // lived through on the ground
    int crossings{};                     // out and arrived
    [[nodiscard]] bool read() const { return light_s >= world_light_s; }
    [[nodiscard]] bool home() const { return stage == "home"; }
    [[nodiscard]] bool there() const { return stage == "there"; }
    [[nodiscard]] bool landed() const { return lander == "down"; }
    [[nodiscard]] bool any() const { return light_s > 0.0 || !home() || crossings > 0; }
    [[nodiscard]] bool looked(std::size_t k) const { return notes[k].look_s >= world_look_s; }
    [[nodiscard]] bool habit(std::size_t k) const { return notes[k].habit_s >= world_habit_s; }
    [[nodiscard]] bool cold(std::size_t k) const { return notes[k].cold_s >= world_cold_s; }
    // The rover grows a balloon of its own once it has seen how the drifters do it.
    [[nodiscard]] bool balloon() const { return looked(0) && habit(0); }
    [[nodiscard]] int known() const {
        int n = 0;
        for (std::size_t k = 0; k < world_kinds; ++k) n += int(looked(k)) + int(habit(k)) + int(cold(k));
        for (const double r : readings) n += int(r >= world_read_s);
        for (const bool s : seasons) n += int(s);
        return n;
    }
};
inline constexpr int world_known_most = 3 * static_cast<int>(world_kinds) + 3 + 4;

inline double world_burn_kg(double mps, double mass_kg, double exhaust_mps) { return mass_kg * (1.0 - std::exp(-mps / exhaust_mps)); }
inline double world_need_kg(double mass_kg, double exhaust_mps) { return world_burn_kg(2.0 * world_burn_mps, mass_kg, exhaust_mps) + world_spare_kg; }

inline bool world_name_ok(const std::string& s) {
    if (s.empty() || s.size() > 16 || s.front() == ' ' || s.back() == ' ') return false;
    for (const char c : s) if (!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == ' ' || c == '-')) return false;
    return true;
}
// Where the rover can be at all. It climbs nothing steep, but it does roll down it, and can stop there.
inline bool world_can_be(double x, double z) { return std::hypot(x, z) <= world_roam_m && world_height(x, z) > -world_wade_m; }
inline bool world_can_stand(double x, double z) { return std::hypot(x, z) <= world_roam_m && world_height(x, z) > -world_wade_m && world_slope(x, z) <= world_steep; }

inline bool world_valid(const LivingWorld& w) {
    const auto within = [](double v, double most) { return std::isfinite(v) && v >= 0.0 && v <= most; };
    if (!within(w.light_s, world_light_s) || !within(w.left_s, world_way_s) || !within(w.fall_s, world_fall_s) || w.crossings < 0 || w.crossings > 100000) return false;
    const bool away = w.stage == "out" || w.stage == "back";
    if (!away && w.stage != "home" && w.stage != "there") return false;
    if (away != (w.left_s > 0.0) || ((!w.home() || w.crossings > 0) && !w.read())) return false;
    if ((w.stage == "there" || w.stage == "back") && w.crossings < 1) return false;
    if (w.lander != "none" && w.lander != "aboard" && w.lander != "waiting" && w.lander != "falling" && w.lander != "down") return false;
    if ((w.lander == "waiting" || w.lander == "falling") && !w.there()) return false;
    if ((w.lander == "falling") != (w.fall_s > 0.0) || (w.lander == "down" && w.crossings < 1)) return false;
    // It was made on the first way out, once, and paid for.
    const bool made = !w.home() || w.crossings > 0;
    if (made == (w.lander == "none") || !within(w.paid_own_kg, world_lander_iron_kg) || !within(w.paid_dock_kg, world_lander_iron_kg)) return false;
    if (std::abs(w.paid_own_kg + w.paid_dock_kg - (made ? world_lander_iron_kg : 0.0)) > 1e-6) return false;
    if (!w.name.empty() && (!world_name_ok(w.name) || w.crossings < 1)) return false;
    bool learned = false;
    for (const auto& n : w.notes) { if (!within(n.look_s, world_look_s) || !within(n.habit_s, world_habit_s) || !within(n.cold_s, world_cold_s)) return false; learned = learned || n.look_s + n.habit_s + n.cold_s > 0.0; }
    for (const double r : w.readings) { if (!within(r, world_read_s)) return false; learned = learned || r > 0.0; }
    for (const bool s : w.seasons) learned = learned || s;
    if (learned && !w.landed()) return false;
    if (!std::isfinite(w.rover.x) || !std::isfinite(w.rover.z) || !std::isfinite(w.rover.yaw) || std::abs(w.rover.yaw) > 7.0 || !std::isfinite(w.rover.mps) || w.rover.mps != 0.0) return false;
    if (w.landed()) return world_can_be(w.rover.x, w.rover.z);
    const WorldRover fresh; return w.rover.x == fresh.x && w.rover.z == fresh.z && w.rover.yaw == fresh.yaw && !w.rover.lamp;
}

// The lander goes in the morning, so that the first look round is by daylight.
inline bool world_morning(double t_s) { const auto now = world_sun(t_s); return now.east > 0.0 && now.up > 0.10 && now.up < 0.26; }
inline double world_morning_in_s(double t_s) { for (double s = 0.0; s <= 2.0 * world_day_s; s += 2.0) if (world_morning(t_s + s + world_fall_s)) return s; return 0.0; }
// How high over the ground the lander is with so much of the fall left.
inline double world_fall_m(double left_s) {
    if (left_s <= 6.0) return 0.6 * left_s * left_s;                          // the last metres, on its own jets
    if (left_s <= 40.0) return 21.6 + 7.2 * (left_s - 6.0) + 0.5 * (left_s - 6.0) * (left_s - 6.0);   // under the chute
    return 844.4 + 41.2 * (left_s - 40.0) + 18.0 * std::pow(left_s - 40.0, 2.0);   // in the shell
}

// Where the player looks from and to. Not part of a save.
struct WorldEye { bool on_ground{}, watching{}, creep{}, balloon{}; double forward{}, turn{}, yaw{}, tip{}, zoom{1.0}; };
struct WorldNow {   // what is going on this moment; all of it follows from the rest
    std::array<Beast, world_beast_count> beasts{};
    std::array<BeastMood, world_beast_count> moods{};
    int target{-1}, reading{-1};
    double still_s{}, up_m{}, wait_s{};
    std::string stopped{};
};

inline double world_eye_height(const LivingWorld& w, const WorldNow& n) { return std::max(0.0, world_height(w.rover.x, w.rover.z)) + world_eye_m + n.up_m; }
// The beast the eye is on: near the middle of the picture, near enough to make out, and no hill between.
inline int world_target(const LivingWorld& w, const WorldNow& n, const WorldEye& eye) {
    int best = -1; double least = 1e9;
    const double ey = world_eye_height(w, n), cx = std::cos(eye.tip) * std::cos(eye.yaw), cy = std::sin(eye.tip), cz = -std::cos(eye.tip) * std::sin(eye.yaw);
    for (std::size_t i = 0; i < world_beast_count; ++i) {
        const auto& b = n.beasts[i]; const auto& k = world_kinds_v1[static_cast<std::size_t>(b.kind)];
        if (!b.here) continue;
        const double top = b.kind == 1 ? 2.4 : b.kind == 6 ? 2.0 : b.kind == 0 ? 0.0 : 0.25;
        const double dx = b.x - w.rover.x, dy = b.y + top - ey, dz = b.z - w.rover.z, d = std::sqrt(dx * dx + dy * dy + dz * dz);
        if (d < 0.3 || d > k.seen_m * std::sqrt(eye.zoom)) continue;
        const double off = std::acos(std::clamp((dx * cx + dy * cy + dz * cz) / d, -1.0, 1.0)), wide = std::atan2(0.5 * k.wide_m, d), most = wide + 0.10 / eye.zoom;
        if (off > most) continue;
        bool hid = false;
        for (int s = 1; s < 8 && !hid; ++s) { const double f = s / 8.0, y = ey + dy * f; hid = world_height(w.rover.x + dx * f, w.rover.z + dz * f) > std::max(y, b.y) + 0.3 && y > -0.1; }
        if (hid) continue;
        const double score = off / most + d / k.seen_m * 0.3;
        if (score < least) { least = score; best = static_cast<int>(i); }
    }
    return best;
}
// What the rover can measure where it stands.
inline int world_reading_here(const LivingWorld& w) {
    if (w.readings[0] < world_read_s) return 0;
    const double x = w.rover.x, z = w.rover.z;
    if (w.readings[1] < world_read_s && world_height(x, z) < 0.45) return 1;
    if (w.readings[2] < world_read_s) for (const auto& t : world_trees(x - 14.0, z - 14.0, x + 14.0, z + 14.0)) if (t.kind != 2 && std::hypot(t.x - x, t.z - z) < 6.0) return 2;
    return -1;
}

struct WorldOut { double burn_mps{}; };   // the engine's part of it, for the ship to pay
inline void world_drive_v1(LivingWorld& w, WorldNow& n, const WorldEye& eye, double dt) {
    using namespace world_detail;
    auto& r = w.rover;
    const double turn = std::clamp(eye.turn, -1.0, 1.0), go = std::clamp(eye.forward, -1.0, 1.0);
    r.yaw = std::remainder(r.yaw + turn * world_turn_rps * dt * (eye.creep ? 0.5 : 1.0), 2.0 * pi);
    const double want = go * (eye.creep ? world_creep_mps : go < 0.0 ? 0.5 * world_drive_mps : world_drive_mps);
    r.mps += std::clamp(want - r.mps, -4.0 * dt, 2.2 * dt);
    if (std::abs(want) < 1e-9 && std::abs(r.mps) < 0.03) r.mps = 0.0;
    if (go != 0.0) n.stopped.clear();
    if (r.mps == 0.0) return;
    // Where a bank or the water ends the way, the wheels find along it, if it is not straight across.
    const auto ground = [&](double px, double pz) -> const char* {
        if (world_height(px, pz) <= -world_wade_m) return "Too deep for the wheels.";
        if (world_slope(px, pz) > world_steep && world_height(px, pz) > world_height(r.x, r.z)) return "Too steep.";
        return nullptr;
    };
    double x = r.x + r.mps * dt * std::cos(r.yaw), z = r.z - r.mps * dt * std::sin(r.yaw);
    const char* const bank = ground(x, z);
    if (bank) for (const double off : {0.35, -0.35, 0.7, -0.7, 1.05, -1.05}) {
        const double part = r.mps * dt * std::cos(off), px = r.x + part * std::cos(r.yaw + off), pz = r.z - part * std::sin(r.yaw + off);
        if (!ground(px, pz)) { x = px; z = pz; break; }
    }
    // What stands in the way: only what one comes nearer to, so that the way out is always free.
    double ox = 0.0, oz = 0.0;
    const auto meets = [&]() -> const char* {
        for (const auto& t : world_trees(x - 3.0, z - 3.0, x + 3.0, z + 3.0)) {
            const double d = std::hypot(t.x - x, t.z - z);
            if (d < world_stem_m(t) + 0.75 && d < std::hypot(t.x - r.x, t.z - r.z) - 1e-9) { ox = t.x; oz = t.z; return t.kind == 2 ? "A stone is in the way." : "A tree is in the way."; }
        }
        for (std::size_t i = 0; i < world_beast_count; ++i) {
            const auto& b = n.beasts[i];
            const double d = std::hypot(b.x - x, b.z - z);
            if (b.here && (b.kind == 1 || b.kind == 3) && d < (b.kind == 1 ? 2.6 : 0.9) && d < std::hypot(b.x - r.x, b.z - r.z) - 1e-9) { ox = b.x; oz = b.z; return "Something alive is in the way."; }
        }
        return nullptr;
    };
    // What is met at the side is slid past. Straight on, it stops the rover.
    const double step = std::abs(r.mps) * dt;
    const char* met = meets();
    for (int again = 0; met && again < 3; ++again) {
        const double ux = r.x - ox, uz = r.z - oz, u = std::max(0.01, std::hypot(ux, uz)), in = std::min(0.0, ((x - r.x) * ux + (z - r.z) * uz) / u);
        x -= in * ux / u; z -= in * uz / u;
        if (std::hypot(x - r.x, z - r.z) < 0.3 * step) break;
        met = meets();
    }
    std::string why;
    if (std::hypot(x, z) > world_roam_m) why = "The ship can barely hear the rover out here.";
    else if (const char* const still = ground(x, z)) why = still;
    else if (std::hypot(x, z) < 2.3 && std::hypot(x, z) < std::hypot(r.x, r.z)) why = "The lander is in the way.";
    else if (met) why = met;
    if (why.empty()) { r.x = x; r.z = z; }
    else { r.mps = 0.0; n.stopped = why; }
}

inline void living_world_step_v1(LivingWorld& w, WorldNow& n, const WorldEye& eye, bool looking, double t_s, double dt) {
    if (looking && w.home() && !w.read()) w.light_s = std::min(world_light_s, w.light_s + dt);
    if (w.stage == "out" || w.stage == "back") {
        w.left_s = std::max(0.0, w.left_s - dt);
        if (w.left_s <= 0.0) { if (w.stage == "out") { w.stage = "there"; ++w.crossings; } else w.stage = "home"; }
        return;
    }
    if (!w.there()) return;
    if (w.lander == "waiting" && world_morning(t_s + world_fall_s)) { w.lander = "falling"; w.fall_s = world_fall_s; }
    else if (w.lander == "falling") {
        w.fall_s = std::max(0.0, w.fall_s - dt);
        if (w.fall_s <= 0.0) w.lander = "down";
    }
    if (!w.landed()) return;
    const bool ground = eye.on_ground;
    if (ground) world_drive_v1(w, n, eye, dt); else w.rover.mps = 0.0;
    n.still_s = w.rover.mps == 0.0 ? n.still_s + dt : 0.0;
    n.up_m = std::clamp(n.up_m + dt * (eye.balloon && w.balloon() ? 9.0 : -12.0), 0.0, world_balloon_m);
    // Nobody looking, nothing to work out: they pick up their ways when somebody is back.
    n.target = -1; n.reading = -1;
    if (!ground) return;
    const RoverSeen seen{w.rover.x, w.rover.z, std::abs(w.rover.mps), n.still_s, w.rover.lamp, true};
    // While time runs quickly they are worked out twice a second, which is still often for it.
    n.wait_s += dt;
    if (eye.watching || n.wait_s >= 0.5) {
        const WorldMoment now(t_s);
        for (std::size_t i = 0; i < world_beast_count; ++i) n.beasts[i] = beast_step_v1(i, now, seen, n.moods[i], n.wait_s);
        n.wait_s = 0.0;
    }
    w.seasons[static_cast<std::size_t>(world_season(world_year(t_s)))] = true;
    if (!eye.watching) return;
    if (n.still_s > 0.3 && n.up_m <= 0.0) {
        n.reading = world_reading_here(w);
        if (n.reading >= 0) { auto& r = w.readings[static_cast<std::size_t>(n.reading)]; r = std::min(world_read_s, r + dt); }
    }
    n.target = world_target(w, n, eye);
    if (n.target < 0) return;
    const auto& b = n.beasts[static_cast<std::size_t>(n.target)];
    auto& note = w.notes[static_cast<std::size_t>(b.kind)];
    // One that is afraid shows only that it is afraid.
    if (n.moods[static_cast<std::size_t>(n.target)].fright > 0.3) return;
    note.look_s = std::min(world_look_s, note.look_s + dt);
    if (b.habit) note.habit_s = std::min(world_habit_s, note.habit_s + dt);
    if (b.cold) note.cold_s = std::min(world_cold_s, note.cold_s + dt);
}
}  // namespace everward::simulation
