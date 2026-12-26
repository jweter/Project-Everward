#pragma once
// Living World Mk I (docs/LIVING_WORLD_MK1.md). Versioned gameplay balance (v1).
//
// A planet on a road of its own round the same sun, with air and life. The probe reads its light,
// crosses with the whole ship, sets a lander down by a bay, and learns what lives there by
// watching, and by letting them notice the rover (docs/LIVING_WORLD_MK2.md): what they do about it
// gives ideas for things to build. The ship stays in a high, loose orbit; what stands on the ground never comes back up.
#include "everward/simulation/living_beasts.hpp"
#include "everward/simulation/living_bodies.hpp"
#include <string>

namespace everward::simulation {
inline constexpr double world_light_s = 90.0;            // of steady looking, to read its light
inline constexpr double world_way_s = 3600.0;            // an eighth of its year
inline constexpr double world_burn_mps = 80.0;           // each way: the thick air does the stopping there, and the dock's own road here
inline constexpr double world_spare_kg = 15.0;
inline constexpr double world_lander_iron_kg = 180.0;    // the lander, its shell and the rover: made on the way
inline constexpr double world_fall_s = 78.0;             // from the edge of the air to the ground
inline constexpr double world_drive_mps = 3.4, world_creep_mps = 0.7, world_turn_rps = 0.9;
inline constexpr double world_leg_mps = 5.2, world_leg_steep = 0.85;   // on legs with springs in them
inline constexpr double world_wade_m = 0.35, world_steep = 0.62;
inline constexpr double world_eye_m = 1.35;
inline constexpr double world_look_s = 10.0, world_habit_s = 7.0, world_cold_s = 6.0, world_read_s = 4.0;
inline constexpr double world_balloon_m = 46.0;
inline constexpr std::array<const char*, 3> world_reading_ids{{"air", "water", "leaf"}};

inline constexpr double world_answer_s = 4.0;
inline constexpr double world_wear_kick = 0.30, world_wear_strike = 0.12, world_mend_s = 180.0, world_mend_home_s = 45.0;
inline constexpr double world_idea_s = 30.0, world_idea_iron_kg = 40.0, world_bench_m = 8.0;
inline constexpr double world_far_roam_m = 600.0, world_sail_mps = 56.0;
// What studying each of them gives the idea for. The lander makes what is for the rover, the ship what is for itself.
inline constexpr std::array<const char*, world_kinds> world_idea_ids{{"balloon", "legs", "night_eye", "soft_feet", "mirror_skin", "sail", "long_voice"}};
inline constexpr std::array<bool, world_kinds> world_idea_ship{{false, false, false, false, true, true, false}};
struct WorldNote { double look_s{}, habit_s{}, cold_s{}, answer_s{}; };   // watched calmly, ever; answer: what it does about the rover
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
    double wear{};                       // of the rover's wheels and legs: 0 sound, 1 as bad as it gets
    std::array<bool, world_kinds> asked{};     // ideas the player wants built
    std::array<double, world_kinds> made_s{};  // and the work done on each
    double idea_own_kg{}, idea_dock_kg{};      // iron for the ship's, from the ship and from the dock
    std::array<bool, world_kinds> body_asked{};   // bodies in the likeness of each
    std::array<double, world_kinds> body_s{};     // the work done on them
    std::array<double, world_kinds> kin{};        // how far each took the player for one of its own
    WorldBody body{};                    // the one the player is in now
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
    [[nodiscard]] bool answered(std::size_t k) const { return notes[k].answer_s >= world_answer_s; }
    // It takes knowing one well to learn something from it. The balloon came easily (Mk I).
    [[nodiscard]] bool idea(std::size_t k) const { return k == 0 ? balloon() : looked(k) && habit(k) && answered(k); }
    [[nodiscard]] bool made(std::size_t k) const { return k == 0 ? balloon() : k < world_kinds && made_s[k] >= world_idea_s; }
    // To be taken for one of them, one has to know how they live and what they do about others.
    [[nodiscard]] bool body_known(std::size_t k) const { return looked(k) && habit(k) && answered(k); }
    [[nodiscard]] bool body_made(std::size_t k) const { return body_s[k] >= world_body_make_s; }
    [[nodiscard]] double body_good(std::size_t k) const { return cold(k) ? 1.0 : 0.6; }
    [[nodiscard]] bool one_of(std::size_t k) const { return kin[k] >= 1.0; }
    [[nodiscard]] bool in_body() const { return body.kind >= 0; }
    [[nodiscard]] bool bodied() const { for (const bool b : body_asked) if (b) return true; return false; }
    [[nodiscard]] double roam_m() const { return made(6) ? world_far_roam_m : world_roam_m; }
    [[nodiscard]] double burn_mps() const { return made(5) ? world_sail_mps : world_burn_mps; }
    [[nodiscard]] double idea_kg() const { double kg = 0.0; for (std::size_t k = 0; k < world_kinds; ++k) if (world_idea_ship[k] && made_s[k] > 0.0) kg += world_idea_iron_kg; return kg; }
    // The second part of what is known: only written down in a save once there is any of it.
    [[nodiscard]] bool met() const { bool any = wear > 0.0; for (std::size_t k = 0; k < world_kinds; ++k) any = any || notes[k].answer_s > 0.0 || asked[k] || made_s[k] > 0.0; return any; }
    // The rover grows a balloon of its own once it has seen how the drifters do it.
    [[nodiscard]] bool balloon() const { return looked(0) && habit(0); }
    [[nodiscard]] int known() const {
        int n = 0;
        for (std::size_t k = 0; k < world_kinds; ++k) n += int(looked(k)) + int(habit(k)) + int(cold(k)) + int(answered(k)) + int(one_of(k));
        for (const double r : readings) n += int(r >= world_read_s);
        for (const bool s : seasons) n += int(s);
        return n;
    }
};
inline constexpr int world_known_most = 5 * static_cast<int>(world_kinds) + 3 + 4;

inline double world_burn_kg(double mps, double mass_kg, double exhaust_mps) { return mass_kg * (1.0 - std::exp(-mps / exhaust_mps)); }
inline double world_need_kg(double mass_kg, double exhaust_mps, double mps = world_burn_mps) { return world_burn_kg(2.0 * mps, mass_kg, exhaust_mps) + world_spare_kg; }

inline bool world_name_ok(const std::string& s) {
    if (s.empty() || s.size() > 16 || s.front() == ' ' || s.back() == ' ') return false;
    for (const char c : s) if (!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == ' ' || c == '-')) return false;
    return true;
}
// Where the rover can be at all. It climbs nothing steep, but it does roll down it, and can stop there.
inline bool world_can_be(double x, double z, double roam_m = world_roam_m) { return std::hypot(x, z) <= roam_m && world_height(x, z) > -world_wade_m; }
inline bool world_can_stand(double x, double z, double roam_m = world_roam_m, double steep = world_steep) { return std::hypot(x, z) <= roam_m && world_height(x, z) > -world_wade_m && world_slope(x, z) <= steep; }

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
    for (const auto& n : w.notes) { if (!within(n.look_s, world_look_s) || !within(n.habit_s, world_habit_s) || !within(n.cold_s, world_cold_s) || !within(n.answer_s, world_answer_s)) return false; learned = learned || n.look_s + n.habit_s + n.cold_s + n.answer_s > 0.0; }
    for (const double r : w.readings) { if (!within(r, world_read_s)) return false; learned = learned || r > 0.0; }
    for (const bool s : w.seasons) learned = learned || s;
    if (!within(w.wear, 1.0) || (w.wear > 0.0 && !w.landed())) return false;
    for (std::size_t k = 0; k < world_kinds; ++k) if (!within(w.made_s[k], world_idea_s) || (w.asked[k] && (k == 0 || !w.idea(k))) || (w.made_s[k] > 0.0 && !w.asked[k])) return false;
    if (!within(w.idea_own_kg, 1000.0) || !within(w.idea_dock_kg, 1000.0) || std::abs(w.idea_own_kg + w.idea_dock_kg - w.idea_kg()) > 1e-6) return false;
    for (std::size_t k = 0; k < world_kinds; ++k) if (!within(w.body_s[k], world_body_make_s) || !within(w.kin[k], 1.0) || (w.body_asked[k] && !w.body_known(k)) || ((w.body_s[k] > 0.0 || w.kin[k] > 0.0) && !w.body_asked[k])) return false;
    if (w.body.kind < -1 || w.body.kind >= static_cast<int>(world_kinds)) return false;
    if (w.in_body() && (!w.there() || !w.landed() || !w.body_made(static_cast<std::size_t>(w.body.kind)) || !body_can_be(w.body.kind, w.body.x, w.body.y, w.body.z) || !std::isfinite(w.body.yaw) || std::abs(w.body.yaw) > 7.0 || !std::isfinite(w.body.whole) || w.body.whole <= 0.0 || w.body.whole > 1.0)) return false;
    if (learned && !w.landed()) return false;
    if (!std::isfinite(w.rover.x) || !std::isfinite(w.rover.z) || !std::isfinite(w.rover.yaw) || std::abs(w.rover.yaw) > 7.0 || !std::isfinite(w.rover.mps) || w.rover.mps != 0.0) return false;
    if (w.landed()) return world_can_be(w.rover.x, w.rover.z, w.roam_m());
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
struct WorldEye { bool on_ground{}, watching{}, creep{}, balloon{}, warm{}, hum{}; double forward{}, turn{}, yaw{}, tip{}, zoom{1.0}, rise{}; };
struct WorldNow {   // what is going on this moment; all of it follows from the rest
    std::array<Beast, world_beast_count> beasts{};
    std::array<BeastMood, world_beast_count> moods{};
    int target{-1}, reading{-1};
    double still_s{}, up_m{}, wait_s{};
    std::string stopped{};
    bool lamp{};                         // as it was a step ago
    int flashes{}, reply{};              // of the lamp, just now; and what the ribbons say back
    double flash_s{1e9}, reply_s{1e9};   // since the last of them, and since the answer began
    double hum_s{}, sing_s{};            // of the low note, and of the long one's answer left
    double run_s{}, stoop_s{}, rest_s{}; // how long it has run like prey; left of a kite's fall; until the next
    int hunter{-1}, warned_by{-1};
    BodyNow body{};
    int knocks{}; std::string knock{};   // how often it was hit, and by what last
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
    const double full = (w.made(1) ? world_leg_mps : world_drive_mps) * (1.0 - 0.6 * w.wear);
    const double want = go * (eye.creep ? world_creep_mps : go < 0.0 ? 0.5 * full : full);
    r.mps += std::clamp(want - r.mps, -4.0 * dt, 2.2 * dt);
    if (std::abs(want) < 1e-9 && std::abs(r.mps) < 0.03) r.mps = 0.0;
    if (go != 0.0) n.stopped.clear();
    if (r.mps == 0.0) return;
    // Where a bank or the water ends the way, the wheels find along it, if it is not straight across.
    const auto ground = [&](double px, double pz) -> const char* {
        if (world_height(px, pz) <= -world_wade_m) return "Too deep for the wheels.";
        if (world_slope(px, pz) > (w.made(1) ? world_leg_steep : world_steep) && world_height(px, pz) > world_height(r.x, r.z)) return "Too steep.";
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
    if (std::hypot(x, z) > w.roam_m()) why = "The ship can barely hear the rover out here.";
    else if (const char* const still = ground(x, z)) why = still;
    else if (std::hypot(x, z) < 2.3 && std::hypot(x, z) < std::hypot(r.x, r.z)) why = "The lander is in the way.";
    else if (met) why = met;
    if (why.empty()) { r.x = x; r.z = z; }
    else { r.mps = 0.0; n.stopped = why; }
}

// The rover is hit: some of its play goes, never all of it, and it is pushed out of the way.
inline void world_knock_v1(LivingWorld& w, WorldNow& n, const Beast& by, double wear, double push_m) {
    w.wear = std::min(1.0, w.wear + wear * (w.made(1) ? 0.5 : 1.0));
    ++n.knocks; n.knock = world_kind_ids[static_cast<std::size_t>(by.kind)];
    const double dx = w.rover.x - by.x, dz = w.rover.z - by.z, d = std::max(0.1, std::hypot(dx, dz));
    for (double p = push_m; p > 0.2; p -= 0.4) { const double x = w.rover.x + p * dx / d, z = w.rover.z + p * dz / d; if (world_can_stand(x, z, w.roam_m())) { w.rover.x = x; w.rover.z = z; break; } }
    w.rover.mps = 0.0;
}
// What the rover shows of itself, and who takes notice.
inline void world_signals_v1(LivingWorld& w, WorldNow& n, const WorldEye& eye, double t_s, double dt) {
    using namespace world_detail;
    const auto& r = w.rover;
    const auto sun = world_sun(t_s);
    n.flash_s += dt; n.reply_s += dt;
    if (r.lamp != n.lamp) { if (r.lamp) n.flashes = n.flash_s < 1.6 ? n.flashes + 1 : 1; n.flash_s = 0.0; n.lamp = r.lamp; }
    if (n.flash_s > 1.6) {   // done: they answer what they saw
        if (n.flashes >= 2 && sun.up < -0.02 && std::hypot(r.x - n.beasts[9 + 7].x, r.z - n.beasts[9 + 7].z) < 70.0) { n.reply = std::min(n.flashes, 6); n.reply_s = 0.0; }
        n.flashes = 0;
    }
    n.sing_s = std::max(0.0, n.sing_s - dt);
    n.hum_s = eye.hum && r.mps == 0.0 ? n.hum_s + dt : 0.0;
    const auto& whale = n.beasts[world_beast_count - 1];
    if (n.hum_s > 1.5 && n.sing_s <= 0.0 && whale.here && world_height(r.x, r.z) < 1.3 && std::hypot(whale.x - r.x, whale.z - r.z) < 380.0) n.sing_s = 14.0;
    // The table nearest to the rover is the one that minds. What has kept still for a while they are used to, and walk round.
    const bool minded = n.warned_by >= 0; n.warned_by = -1; double least = world_warn_m;
    if (!w.one_of(1) && !w.in_body() && (minded || n.still_s < 12.0)) for (std::size_t i = 9; i < 16; ++i) { const double d = std::hypot(n.beasts[i].x - r.x, n.beasts[i].z - r.z); if (!n.beasts[i].cold && d < least && n.up_m <= 0.0) { least = d; n.warned_by = static_cast<int>(i); } }
    if (n.warned_by >= 0) {
        auto& m = n.moods[static_cast<std::size_t>(n.warned_by)];
        if (m.warn > world_warn_s || (m.warn > 1.8 && least < world_kick_m)) { world_knock_v1(w, n, n.beasts[static_cast<std::size_t>(n.warned_by)], world_wear_kick, 3.0); m.warn = 0.0; m.spent = 25.0; }
    }
    // What runs across open ground in daylight looks like something to eat.
    n.rest_s = std::max(0.0, n.rest_s - dt);
    // A crab does too, however little it runs, and so does a body made like one.
    const bool small = w.body.kind == 4, runs = !w.one_of(5) && (small ? std::abs(w.body.mps) > 0.9 : !w.in_body() && r.mps > 2.0 && !eye.creep);
    const double px = small ? w.body.x : r.x, pz = small ? w.body.z : r.z;
    n.run_s = runs ? n.run_s + dt : std::max(0.0, n.run_s - 2.0 * dt);
    if (n.stoop_s > 0.0) {
        const double was = n.stoop_s; n.stoop_s = std::max(0.0, n.stoop_s - dt);
        if (was > 3.3 && n.stoop_s <= 3.3 && runs) {
            if (small) { w.body.whole = std::max(0.0, w.body.whole - 0.55); ++n.knocks; n.knock = world_kind_ids[5]; }
            else world_knock_v1(w, n, n.beasts[world_beast_count - 6 + static_cast<std::size_t>(n.hunter)], world_wear_strike, 0.0);
        }
        if (n.stoop_s <= 0.0) n.hunter = -1;
    } else if (n.run_s > 14.0 && n.rest_s <= 0.0) {
        double near = 130.0;
        for (std::size_t i = 0; i < 5; ++i) { const auto& b = n.beasts[world_beast_count - 6 + i]; const double d = std::hypot(b.x - px, b.z - pz); if (b.open > 0.95 && d < near) { near = d; n.hunter = static_cast<int>(i); } }
        if (n.hunter >= 0) { n.stoop_s = world_stoop_s; n.rest_s = 150.0; n.run_s = 0.0; }
    }
    // It mends itself where it stands, and faster beside the lander.
    const double home = std::hypot(r.x, r.z);
    if (r.mps == 0.0 && n.warned_by < 0) w.wear = std::max(0.0, w.wear - dt / (home < world_bench_m ? world_mend_home_s : world_mend_s));
    if (r.mps == 0.0 && home < world_bench_m) for (std::size_t k = 1; k < world_kinds; ++k) if (w.asked[k] && !world_idea_ship[k] && w.made_s[k] < world_idea_s) { w.made_s[k] = std::min(world_idea_s, w.made_s[k] + dt); break; }
}
inline bool world_ask_v1(LivingWorld& w, std::string_view id) {
    for (std::size_t k = 1; k < world_kinds; ++k) if (id == world_idea_ids[k]) { if (!w.idea(k) || w.asked[k]) return false; w.asked[k] = true; return true; }
    return false;
}
// The ship makes its own as soon as there is iron: its own, and the dock's when it lies beside it. Gives what the dock pays.
inline double world_ship_ideas_v1(LivingWorld& w, double own_kg, double dock_kg, double dt) {
    for (std::size_t k = 1; k < world_kinds; ++k) {
        if (!w.asked[k] || !world_idea_ship[k] || w.made(k)) continue;
        double from_dock = 0.0;
        if (w.made_s[k] <= 0.0) {
            if (own_kg + dock_kg < world_idea_iron_kg) return 0.0;
            from_dock = std::min(world_idea_iron_kg, dock_kg); w.idea_dock_kg += from_dock; w.idea_own_kg += world_idea_iron_kg - from_dock;
        }
        w.made_s[k] = std::min(world_idea_s, w.made_s[k] + dt);
        return from_dock;
    }
    return 0.0;
}

// Into a body, or back to the rover. Where it was left it is lost to view; the lander's balloon brings it out anew.
inline bool world_be_v1(LivingWorld& w, WorldNow& n, int kind) {
    if (!w.there() || !w.landed() || kind < -1 || kind >= static_cast<int>(world_kinds)) return false;
    if (kind < 0) { if (!w.in_body()) return false; w.body = {}; n.body = {}; n.run_s = 0.0; return true; }
    if (!w.body_made(static_cast<std::size_t>(kind)) || w.body.kind == kind) return false;
    const auto at = body_start(kind, n.beasts);
    if (at.kind < 0) return false;
    w.body = at; n.body = {}; n.run_s = 0.0; w.rover.mps = 0.0;
    return true;
}
inline bool world_ask_body_v1(LivingWorld& w, int kind) {
    if (kind < 0 || kind >= static_cast<int>(world_kinds) || !w.landed()) return false;
    const auto k = static_cast<std::size_t>(kind);
    if (!w.body_known(k) || w.body_asked[k]) return false;
    w.body_asked[k] = true; return true;
}
// The player in one of them.
inline void world_body_step_v1(LivingWorld& w, WorldNow& n, const WorldEye& eye, double t_s, double dt) {
    if (!w.in_body()) return;
    const auto k = static_cast<std::size_t>(w.body.kind);
    body_move_v1(w.body, n.body, {eye.forward, eye.turn, eye.rise}, dt);
    body_manners_v1(w.body, n.body, w.kin[k], w.body_good(k), n.beasts, t_s, dt);
    if (w.body.whole > 0.0) return;
    // Lost: the picture goes, the player is where they always were, and the lander starts on another.
    const int lost = n.body.lost + 1; n.knock = world_kind_ids[k];
    w.body = {}; w.body_s[k] = 0.0; n.body = {}; n.body.lost = lost; n.run_s = 0.0; n.stoop_s = 0.0; n.hunter = -1;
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
    if (ground && !w.in_body()) world_drive_v1(w, n, eye, dt); else w.rover.mps = 0.0;
    for (std::size_t k = 0; k < world_kinds; ++k) if (w.body_asked[k] && w.body_s[k] < world_body_make_s) { w.body_s[k] = std::min(world_body_make_s, w.body_s[k] + dt); break; }
    n.still_s = w.rover.mps == 0.0 ? n.still_s + dt : 0.0;
    n.up_m = std::clamp(n.up_m + dt * (eye.balloon && w.balloon() ? 9.0 : -12.0), 0.0, world_balloon_m);
    // Nobody looking, nothing to work out: they pick up their ways when somebody is back.
    n.target = -1; n.reading = -1;
    if (!ground) return;
    if (eye.watching) { world_signals_v1(w, n, eye, t_s, dt); world_body_step_v1(w, n, eye, t_s, dt); }
    RoverSeen seen{w.rover.x, w.rover.z, std::abs(w.rover.mps), n.still_s, w.rover.lamp, true};
    seen.warm = eye.warm; seen.hum = n.hum_s > 0.0; seen.soft = w.made(3); seen.flashes = n.reply; seen.reply_s = n.reply_s;
    seen.warned_by = n.warned_by; seen.sing_s = n.sing_s; seen.hunter = n.hunter; seen.stoop_s = n.stoop_s;
    const bool small = w.body.kind == 4;
    seen.prey_x = small ? w.body.x : w.rover.x; seen.prey_z = small ? w.body.z : w.rover.z; seen.prey_y = std::max(0.0, world_height(seen.prey_x, seen.prey_z)) + (small ? 0.2 : 1.7);
    seen.prey_mps = (small ? std::abs(w.body.mps) > 0.9 : std::abs(w.rover.mps) > 2.0) ? 1.0 : 0.0;
    for (std::size_t k = 0; k < world_kinds; ++k) seen.kin[k] = w.one_of(k);
    // While time runs quickly they are worked out twice a second, which is still often for it.
    n.wait_s += dt;
    if (eye.watching || n.wait_s >= 0.5) {
        const WorldMoment now(t_s);
        for (std::size_t i = 0; i < world_beast_count; ++i) {
            auto& b = n.beasts[i]; b = beast_step_v1(i, now, seen, n.moods[i], n.wait_s);
            const auto k = static_cast<std::size_t>(b.kind);
            body_follow_v1(b, n.moods[i].follow, w.body, w.one_of(k), t_s, n.wait_s);
            // They call with what they have: light, or their petals.
            if (w.body.kind == b.kind && n.body.call > 0 && !n.body.listening() && std::hypot(b.x - w.body.x, b.z - w.body.z) < 1.6 * world_ways_v1[k].reach_m) {
                b.glow = n.body.pulse(); if (b.kind == 1 || b.kind == 3) b.open = 0.35 + 0.65 * n.body.pulse();
            }
        }
        n.wait_s = 0.0;
    }
    w.seasons[static_cast<std::size_t>(world_season(world_year(t_s)))] = true;
    if (!eye.watching || w.in_body()) return;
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
    if (b.answer) note.answer_s = std::min(world_answer_s, note.answer_s + dt);
    if (b.cold) note.cold_s = std::min(world_cold_s, note.cold_s + dt);
}
}  // namespace everward::simulation
