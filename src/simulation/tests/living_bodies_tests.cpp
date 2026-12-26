// Living World Mk II (docs/LIVING_WORLD_MK2.md): what the animals do about the rover, what is learned from it, and bodies in their likeness.
#undef NDEBUG
#include "everward/simulation/living_world.hpp"
#include <cassert>
#include <cstdio>
using namespace everward::simulation;

namespace {
constexpr double step = 1.0 / 60.0;
std::size_t first_of(int kind) { std::size_t n = 0; for (int k = 0; k < kind; ++k) n += static_cast<std::size_t>(world_kinds_v1[static_cast<std::size_t>(k)].many); return n; }
double at(double day, double hour = 0.5) { return (day + hour) * world_day_s; }
LivingWorld landed() { LivingWorld w; w.light_s = world_light_s; w.stage = "there"; w.crossings = 1; w.lander = "down"; w.paid_own_kg = world_lander_iron_kg; assert(world_valid(w)); return w; }
void knows(LivingWorld& w, std::size_t k) { w.notes[k] = {world_look_s, world_habit_s, world_cold_s, world_answer_s}; }
WorldEye watching() { WorldEye e; e.on_ground = e.watching = true; return e; }
void look_at(const LivingWorld& w, const WorldNow& n, WorldEye& eye, const Beast& b) {
    const double dx = b.x - w.rover.x, dz = b.z - w.rover.z, dy = b.y + 0.3 - world_eye_height(w, n);
    eye.yaw = std::atan2(-dz, dx); eye.tip = std::atan2(dy, std::hypot(dx, dz));
}
// For so long, always looking at that one.
void run(LivingWorld& w, WorldNow& n, WorldEye& eye, double& t, double seconds, int at_beast = -1) {
    for (int i = 0; i < static_cast<int>(seconds / step); ++i) { if (at_beast >= 0) look_at(w, n, eye, n.beasts[static_cast<std::size_t>(at_beast)]); living_world_step_v1(w, n, eye, false, t, step); t += step; }
}
bool stand_near(LivingWorld& w, double x, double z, double from, double to) {
    for (double r = from; r <= to; r += 0.5) for (int a = 0; a < 24; ++a) { const double px = x + r * std::cos(a * 0.262), pz = z + r * std::sin(a * 0.262); if (world_can_stand(px, pz) && std::hypot(px, pz) > 2.5) { w.rover = {px, pz, 0.0, 0.0, false}; return true; } }
    return false;
}
LivingWorld still(LivingWorld w) { w.rover.mps = 0.0; return w; }
}  // namespace

int main() {
    std::setvbuf(stdout, nullptr, _IONBF, 0);
    // Drifters come to a lamp in the dark, and only if nothing moves.
    {
        auto w = landed(); WorldNow n; auto eye = watching(); double t = at(6.0, 0.93);
        const auto b = world_beast(3, t); assert(b.here && stand_near(w, b.x, b.z, 45.0, 90.0));
        run(w, n, eye, t, 20.0); assert(!n.beasts[3].answer && !w.answered(0));
        w.rover.lamp = true; double least = 1e9; int came = 0;
        for (int i = 0; i < 90 && !w.answered(0); ++i) { int near = 0; for (int k = 1; k < 9; ++k) if (std::hypot(n.beasts[static_cast<std::size_t>(k)].x - w.rover.x, n.beasts[static_cast<std::size_t>(k)].z - w.rover.z) < std::hypot(n.beasts[static_cast<std::size_t>(near)].x - w.rover.x, n.beasts[static_cast<std::size_t>(near)].z - w.rover.z)) near = k; run(w, n, eye, t, 1.0, near); }
        for (int k = 0; k < 9; ++k) { const auto& o = n.beasts[static_cast<std::size_t>(k)]; const double d = std::hypot(o.x - w.rover.x, o.z - w.rover.z); least = std::min(least, d); came += d < 20.0; }
        std::printf("drifters: nearest %.1f m, %d came\n", least, came);
        assert(w.answered(0) && came >= 2);
    }
    // A table stands up to what comes too near: it warns, and leaving in time costs nothing. Staying does.
    for (const bool stay : {false, true}) {
        auto w = landed(); WorldNow n; auto eye = watching(); double t = at(7.0, 0.5);
        const auto b = world_beast(first_of(1), t); assert(stand_near(w, b.x, b.z, 8.0, 9.5));
        run(w, n, eye, t, 1.2); assert(n.warned_by >= 9 && n.knocks == 0);
        const int who = n.warned_by; run(w, n, eye, t, 3.6, who); assert(n.beasts[static_cast<std::size_t>(who)].answer && w.notes[1].answer_s > 2.0 && n.moods[static_cast<std::size_t>(who)].fright == 0.0);
        if (!stay) { w.rover = {0.0, 20.0, 0.0, 0.0, false}; run(w, n, eye, t, 5.0); assert(n.knocks == 0 && w.wear == 0.0); continue; }
        run(w, n, eye, t, 4.0, who); assert(n.knocks == 1 && n.knock == std::string(world_kind_ids[1]) && w.wear > 0.25 && w.wear <= world_wear_kick);
        assert(world_valid(still(w)));
        // It mends itself, and never quite stops the rover.
        w.wear = 1.0; w.rover = {0.0, 5.5, -1.57, 0.0, false}; auto drive = eye; drive.forward = 1.0; run(w, n, drive, t, 3.0); assert(w.rover.mps > 1.0);
        w.rover = {0.0, 5.5, -1.57, 0.0, false}; run(w, n, eye, t, 50.0); assert(w.wear == 0.0);
    }
    // Ribbons give back as many flashes as they are shown.
    for (const int shown : {1, 2, 4}) {
        auto w = landed(); WorldNow n; auto eye = watching(); double t = at(6.0, 0.98);
        const auto b = world_beast(first_of(2) + 7, t); assert(stand_near(w, b.x, b.z, 12.0, 45.0));
        run(w, n, eye, t, 1.0);
        for (int i = 0; i < shown; ++i) { w.rover.lamp = true; run(w, n, eye, t, 0.3); w.rover.lamp = false; run(w, n, eye, t, 0.4); }
        run(w, n, eye, t, 1.4); assert((n.reply == shown) == (shown > 1));
        int lit = 0; bool on = false; for (int i = 0; i < 60; ++i) { run(w, n, eye, t, 0.1, static_cast<int>(first_of(2)) + 7); if (n.reply_s > 0.5 * world_reply_s(n.reply)) break; const bool now = n.beasts[first_of(2) + 7].glow > 0.9 && n.beasts[first_of(2) + 7].answer; lit += now && !on; on = now; }
        if (shown > 1) { std::printf("ribbons: shown %d, answered %d\n", shown, lit); assert(lit == shown); run(w, n, eye, t, 6.0, static_cast<int>(first_of(2)) + 7); assert(w.notes[2].answer_s > 2.5); }
    }
    // A plume under its lid opens for warmth.
    {
        auto w = landed(); WorldNow n; auto eye = watching(); double t = at(19.0, 0.5); const std::size_t i = first_of(3);
        const auto b = world_beast(i, t); assert(b.cold && stand_near(w, b.x, b.z, 1.6, 4.0));
        run(w, n, eye, t, 8.0, static_cast<int>(i)); assert(n.beasts[i].open < 0.2);
        eye.warm = true; run(w, n, eye, t, 12.0, static_cast<int>(i)); assert(n.beasts[i].open > 0.7 && w.answered(3));
        eye.warm = false; run(w, n, eye, t, 12.0); assert(n.beasts[i].open < 0.2);
    }
    // Crabs come to it too, from much farther than to the shine alone.
    {
        auto w = landed(); WorldNow n; auto eye = watching(); eye.warm = true; double t = at(7.0, 0.9);
        const auto b = world_beast(first_of(4), t); assert(stand_near(w, b.x, b.z, 30.0, 45.0));
        for (int i = 0; i < 120 && !w.answered(4); ++i) { std::size_t near = first_of(4); for (std::size_t k = near; k < first_of(5); ++k) if (std::hypot(n.beasts[k].x - w.rover.x, n.beasts[k].z - w.rover.z) < std::hypot(n.beasts[near].x - w.rover.x, n.beasts[near].z - w.rover.z)) near = k; run(w, n, eye, t, 1.0, static_cast<int>(near)); }
        assert(w.answered(4));
        // They sit in a ring round it, not under it, and make way when it leaves.
        run(w, n, eye, t, 60.0); int round = 0;
        for (std::size_t k = first_of(4); k < first_of(5); ++k) { const double d = std::hypot(n.beasts[k].x - w.rover.x, n.beasts[k].z - w.rover.z); assert(d > 0.95); round += d < 3.0; }
        assert(round >= 6);
        const double x = w.rover.x, z = w.rover.z; eye.forward = 1.0; eye.warm = false; run(w, n, eye, t, 5.0);
        std::printf("crabs: %d round it, then %.1f m driven, %s\n", round, std::hypot(w.rover.x - x, w.rover.z - z), n.stopped.c_str()); assert(std::hypot(w.rover.x - x, w.rover.z - z) > 3.0);
    }
    // A kite falls on what runs. If it stops, the kite pulls up.
    for (const bool stops : {true, false}) {
        auto w = landed(); WorldNow n; auto eye = watching(); eye.forward = 1.0; double t = at(7.0, 0.5); w.rover = {4.0, 3.0, 0.0, 0.0, false};
        for (int i = 0; i < 400 && n.stoop_s <= 0.0; ++i) { eye.turn = 0.8; run(w, n, eye, t, 0.1); }
        assert(n.hunter >= 0);
        const int who = static_cast<int>(first_of(5)) + n.hunter; if (stops) eye.forward = eye.turn = 0.0;
        double low = 1e9; for (int i = 0; i < 65; ++i) { run(w, n, eye, t, 0.1, who); const auto& b = n.beasts[static_cast<std::size_t>(who)]; low = std::min(low, std::hypot(b.x - w.rover.x, b.y - world_height(w.rover.x, w.rover.z), b.z - w.rover.z)); }
        std::printf("kite: %s, nearest %.1f m, wear %.2f, seen %.1f s\n", stops ? "stopped" : "ran on", low, w.wear, w.notes[5].answer_s);
        assert(low < 9.0 && (stops ? n.knocks == 0 && w.wear == 0.0 : n.knocks == 1 && w.wear > 0.1) && w.notes[5].answer_s > 2.0);
    }
    // The long one answers a low note, when it is there to hear it.
    {
        auto w = landed(); WorldNow n; auto eye = watching(); eye.hum = true; double t = 0.0; const std::size_t i = world_beast_count - 1;
        double x = 0.0, z = 0.0; for (double s = 20.0; s < 120.0; s += 1.0) if (world_can_stand(0.0, s)) { x = 0.0; z = s; }
        w.rover = {x, z, 0.0, 0.0, false}; run(w, n, eye, t, 5.0); assert(n.sing_s == 0.0);
        for (t = 0.0; t < world_year_s && !w.answered(6); t += 10.0) { const auto b = world_beast(i, t); if (b.here && std::hypot(b.x - x, b.z - z) < 330.0) run(w, n, eye, t, 12.0, static_cast<int>(i)); }
        assert(w.answered(6));
    }
    // What is learned: ideas come from knowing one well, and the lander makes them beside itself.
    {
        auto w = landed(); WorldNow n; auto eye = watching(); double t = at(7.0, 0.5);
        assert(!world_ask_v1(w, "legs") && !world_ask_v1(w, "nothing") && !world_ask_v1(w, "balloon")); for (std::size_t k = 0; k < world_kinds; ++k) knows(w, k);
        assert(world_ask_v1(w, "legs") && !world_ask_v1(w, "legs") && world_ask_v1(w, "long_voice") && world_ask_v1(w, "sail") && world_valid(w));
        w.rover = {0.0, 20.0, 0.0, 0.0, false}; run(w, n, eye, t, 40.0); assert(w.made_s[1] == 0.0);
        w.rover = {0.0, 5.5, -1.57, 0.0, false}; run(w, n, eye, t, 61.0); assert(w.made(1) && w.made(6) && !w.made(5) && w.roam_m() == world_far_roam_m && world_valid(w));
        eye.forward = 1.0; run(w, n, eye, t, 4.0); assert(w.rover.mps > 5.0);
        // The ship's own costs iron, once, from the dock first.
        assert(world_ship_ideas_v1(w, 10.0, 20.0, 1.0) == 0.0 && w.made_s[5] == 0.0);
        assert(world_ship_ideas_v1(w, 100.0, 25.0, 1.0) == 25.0 && w.idea_dock_kg == 25.0 && w.idea_own_kg == 15.0 && world_valid(still(w)));
        for (int i = 0; i < 40; ++i) assert(world_ship_ideas_v1(w, 0.0, 0.0, 1.0) == 0.0);
        assert(w.made(5) && w.burn_mps() == world_sail_mps && w.idea_kg() == world_idea_iron_kg);
    }
    // Bodies: every kind can be built, set down where its kind can live, driven without leaving that, accepted by calling back, and followed.
    for (std::size_t k = 0; k < world_kinds; ++k) {
        auto w = landed(); WorldNow n; auto eye = watching(); const int kind = static_cast<int>(k);
        double t = at(6.0, 0.5); if (k == 6) { for (t = 0.0; ; t += 10.0) { const auto b = world_beast(world_beast_count - 1, t); if (b.here && std::hypot(b.x, b.z) < 300.0) break; } }
        run(w, n, eye, t, 0.1);
        assert(!world_ask_body_v1(w, kind) && !world_be_v1(w, n, kind)); knows(w, k);
        assert(world_ask_body_v1(w, kind) && !world_ask_body_v1(w, kind) && !world_be_v1(w, n, kind)); run(w, n, eye, t, 31.0);
        assert(world_be_v1(w, n, kind) && w.in_body() && world_valid(w));
        const auto rover = w.rover; double far = 0.0; const auto from = w.body;
        for (int i = 0; i < 40; ++i) { eye.forward = 1.0; eye.turn = i % 10 < 3 ? 1.0 : 0.0; eye.rise = i % 20 < 10 ? 1.0 : -1.0; run(w, n, eye, t, 0.5); assert(w.in_body() && body_can_be(kind, w.body.x, w.body.y, w.body.z) && world_valid(w)); far = std::max(far, std::hypot(w.body.x - from.x, w.body.z - from.z)); }
        assert(far > 1.0 && w.rover.x == rover.x && w.rover.z == rover.z);
        // Stay among them and answer as often as they call.
        eye = watching(); w.kin[k] = 0.0; w.body.whole = 1.0; n.body = {}; double took = 0.0;
        for (; took < 400.0 && !w.one_of(k); took += step) {
            if (n.body.near >= 0) {
                const auto& o = n.beasts[static_cast<std::size_t>(n.body.near)]; const double turn = std::remainder(std::atan2(-(o.z - w.body.z), o.x - w.body.x) - w.body.yaw, 2.0 * 3.14159265358979);
                eye.turn = std::clamp(2.0 * turn, -1.0, 1.0); eye.forward = n.body.near_m > 0.5 * world_ways_v1[k].reach_m ? 0.7 : 0.0; eye.rise = std::clamp(0.4 * (o.y - w.body.y), -1.0, 1.0);
            }
            if (n.body.listening() && n.body.said < n.body.call && n.body.said_s > 0.5) assert(body_say_v1(w.body, n.body));
            living_world_step_v1(w, n, eye, false, t, step); t += step;
            assert(w.in_body());
        }
        std::printf("%s: %.0f m driven, one of them after %.0f s, %d right, %d wrong, %d challenged\n", world_kind_ids[k], far, took, n.body.right, n.body.wrong, n.body.challenged);
        assert(w.one_of(k) && n.body.wrong == 0 && world_valid(w));
        if (k != 3) { eye = watching(); if (world_ways_v1[k].move == BodyMove::glide) eye.turn = 0.5; run(w, n, eye, t, 12.0); int with = 0; for (std::size_t i = first_of(kind); i < first_of(kind) + static_cast<std::size_t>(world_kinds_v1[k].many); ++i) with += n.moods[i].follow > 0.9; std::printf("   %d with it\n", with); assert(with >= 1); }
        assert(world_be_v1(w, n, -1) && !w.in_body() && !world_be_v1(w, n, -1));
    }
    // A body that behaves badly is challenged, and lost in the end; the player is not, and the lander makes another.
    {
        auto w = landed(); WorldNow n; auto eye = watching(); double t = at(7.0, 0.5); knows(w, 1); w.notes[1].cold_s = 0.0; run(w, n, eye, t, 0.1);
        assert(world_ask_body_v1(w, 1)); run(w, n, eye, t, 31.0); assert(world_be_v1(w, n, 1));
        int i = 0; for (; i < 6000 && w.in_body(); ++i) { const auto& o = n.beasts[static_cast<std::size_t>(std::max(9, n.body.near))]; eye.turn = std::clamp(2.0 * std::remainder(std::atan2(-(o.z - w.body.z), o.x - w.body.x) - w.body.yaw, 6.2831853), -1.0, 1.0); eye.forward = 1.0; if (i % 3 == 0) body_say_v1(w.body, n.body); run(w, n, eye, t, 0.1); }
        std::printf("a rude table lasted %.0f s\n", i * 0.1);
        assert(!w.in_body() && n.body.lost == 1 && !w.body_made(1) && w.body_asked[1] && world_valid(still(w)));
        run(w, n, eye = watching(), t, 31.0); assert(w.body_made(1) && world_be_v1(w, n, 1));
    }
    // Those who took you for their own let the rover be.
    {
        auto w = landed(); WorldNow n; auto eye = watching(); double t = at(7.0, 0.5); knows(w, 1); w.body_asked[1] = true; w.kin[1] = 1.0; assert(world_valid(w));
        const auto b = world_beast(first_of(1), t); assert(stand_near(w, b.x, b.z, 6.0, 9.0)); run(w, n, eye, t, 20.0); assert(n.knocks == 0 && n.warned_by < 0);
    }
    // Forged.
    for (int k = 0; k < 12; ++k) {
        auto w = landed(); knows(w, 1); w.body_asked[1] = true; w.body_s[1] = world_body_make_s; w.body = {1, 10.0, world_height(10.0, 10.0), 10.0, 0.0, 0.0, 0.0, 1.0}; assert(world_valid(w));
        if (k == 0) w.body.kind = 2;
        if (k == 1) w.body.x = 1000.0;
        if (k == 2) w.body.whole = 0.0;
        if (k == 3) w.body_s[1] = 3.0;
        if (k == 4) w.kin[2] = 0.5;
        if (k == 5) w.notes[1].answer_s = 1.0;
        if (k == 6) w.wear = 1.5;
        if (k == 7) w.asked[2] = true;
        if (k == 8) w.made_s[1] = 1.0;
        if (k == 9) w.idea_own_kg = 40.0;
        if (k == 10) w.body.kind = 9;
        if (k == 11) w.kin[1] = std::nan("");
        assert(!world_valid(w));
    }
    // Wherever a body goes, a save made there can be loaded.
    for (int kind = 0; kind < static_cast<int>(world_kinds); ++kind) {
        auto w = landed(); for (std::size_t k = 0; k < world_kinds; ++k) { knows(w, k); w.body_asked[k] = true; w.body_s[k] = world_body_make_s; }
        std::array<Beast, world_beast_count> all{}; for (std::size_t i = 0; i < world_beast_count; ++i) all[i] = world_beast(i, kind == 6 ? 14.462 * world_day_s : at(7.0, 0.45));
        const auto from = body_start(kind, all); assert(from.kind == kind); int seen = 0;
        for (int k = 0; k < 12; ++k) {
            w.body = from; BodyNow n; BodyEye eye; eye.forward = 1.0;
            for (int i = 0; i < 1200; ++i) {
                eye.turn = std::sin(0.013 * i + 0.9 * k); eye.rise = std::sin(0.007 * i * (1 + k)); body_move_v1(w.body, n, eye, 0.1);
                auto kept = w; kept.body.mps = 0.0; if (!world_valid(kept)) { kept.body.mps = w.body.mps; assert(world_valid(kept)); }
                ++seen;
            }
        }
        assert(seen == 14400);
    }
    std::printf("LIVING_BODIES_PASS\n");
}
