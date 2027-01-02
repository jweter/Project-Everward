// Lost Colonies Mk I: where they stand, what they say, and who may have woken them.
#include "everward/simulation/new_worlds.hpp"
#include <cstdio>
#include <cstdlib>
using namespace everward::simulation;
static void check(bool ok, const char* what) { if (!ok) { std::printf("FAIL: %s\n", what); std::exit(1); } }

int main() {
    // Every seed has one of each, on ground a rover reaches, out of the way of what is there already.
    int sites[2][3]{}, alive[2][3]{}, hard[2]{};
    for (std::int64_t seed = 1; seed <= 60; ++seed) for (std::size_t p = 0; p < colony_count; ++p) {
        const auto& c = colony_place(seed, p);
        check(c.world >= 0 && c.world < 3 && c.site >= 0, "every seed has a colony among the first three worlds");
        const auto& land = new_place(seed, static_cast<std::size_t>(c.world), static_cast<std::size_t>(c.site));
        check(land.facts.kind == colony_kinds[p] && colony_people(seed, c.world, c.site) == static_cast<int>(p), "it stands on its own kind of world");
        const double r = std::hypot(c.x, c.z);
        check(r >= 150.0 && r <= 400.0, "not beside the lander, and not out of reach");
        for (const auto& q : land.sights) check(std::hypot(q.x - c.x, q.z - c.z) > 45.0, "clear of what nature put there");
        for (const auto& e : c.ends) check(new_can_be(land.ground, e[0], e[1]) && std::hypot(e[0] - c.x, e[1] - c.z) > 15.0, "each end can be driven to");
        check(c.row[1] - c.row[0] == species_v1[p].count_base && c.row[2] - c.row[1] == species_v1[p].count_base, "they count in steps of their own");
        check(c.gap > 0 && c.answer() <= colony_most, "the answer can be given");
        bool straight = true;
        for (double q = 14.0; q < r; q += 5.0) straight = straight && new_slope(land.ground, c.x * q / r, c.z * q / r) <= new_steep;
        hard[p] += !straight; ++sites[p][c.site]; ++alive[p][c.alive];
    }
    for (std::size_t p = 0; p < colony_count; ++p) for (int k = 0; k < 3; ++k) check(alive[p][k] > 5, "any end can be the living one");
    for (std::size_t p = 0; p < colony_count; ++p) { std::printf("people %d: places %d %d %d, %d without a straight road\n", int(p), sites[p][0], sites[p][1], sites[p][2], hard[p]); check(hard[p] <= 10, "nearly every one has a straight road from the lander"); }
    const auto again = colony_make(7, 0); const auto& once = colony_place(7, 0);
    check(again.x == once.x && again.z == once.z && again.site == once.site && again.row == once.row && again.alive == once.alive, "the same seed gives the same house");

    // One round of it: every knock can be counted, and the one left out is silence.
    for (std::size_t p = 0; p < colony_count; ++p) {
        const auto& c = colony_place(11, p);
        std::array<int, colony_row> heard{}; bool on = false;
        for (double t = 0.0; t < colony_round_s(c); t += 0.02) { const auto b = colony_beat(c, t); if (b.on && !on) ++heard[static_cast<std::size_t>(b.number)]; on = b.on; }
        for (std::size_t k = 0; k < colony_row; ++k) check(heard[k] == (static_cast<int>(k) == c.gap ? 0 : c.row[k]), "the row can be counted");
    }

    // A whole visit.
    NewWorlds w; w.seed = 11; w.found = 3;
    const auto& c = colony_place(w.seed, 0);
    w.stage = "there"; w.at = c.world; w.site = c.site; w.paid_own_kg = new_lander_iron_kg;
    auto& land = w.worlds[static_cast<std::size_t>(c.world)]; land.visits = 1;
    auto& s = land.sites[static_cast<std::size_t>(c.site)]; s.down = true;
    check(new_worlds_valid(w) && w.people() == 0, "the player is where a house stands");
    NewNow n; WorldEye eye; eye.on_ground = eye.watching = true;
    const auto run = [&](double t) { for (int i = 0; i < static_cast<int>(t / 0.05 + 0.5); ++i) new_worlds_step_v1(w, n, eye, 0.0, 0.05); };
    auto& h = w.colonies[0];
    const auto stand = [&](double x, double z, double tx, double tz) { s.rover = {}; s.rover.x = x; s.rover.z = z; s.rover.yaw = eye.yaw = std::atan2(-(tz - z), tx - x); };
    { const auto q = colony_at(c, -30.0, 0.0); stand(q[0], q[1], c.x, c.z); }
    run(3.0); check(n.colony.look == 0 && h.look_s[0] > 0.0 && !h.seen(0), "the house is in the picture");
    run(4.0); check(h.seen(0) && !h.seen(1), "and then it is in the notes");
    check(!colony_tap(h, n.colony), "from here nobody hears a knock");
    for (std::size_t e = 0; e < colony_ends; ++e) if (static_cast<int>(e) != c.alive) { stand(c.ends[e][0] + 2.0, c.ends[e][1], c.ends[e][0], c.ends[e][1]); run(6.0); check(h.heard(e) && !n.colony.talking, "two of the three are silent"); }
    const auto& e = c.ends[static_cast<std::size_t>(c.alive)];
    stand(e[0] + 2.0, e[1], e[0], e[1]); run(5.0); check(n.colony.talking, "the third one talks");
    const auto say = [&](int k) { for (int i = 0; i < k; ++i) { check(colony_tap(h, n.colony), "a knock is heard"); run(0.3); } run(2.0); };
    say(c.answer() + 1); check(!h.answered && n.colony.tries == 1 && n.colony.last == c.answer() + 1, "a wrong number is no answer, and it begins again");
    { auto forged = w; forged.colonies[0].answered = true; check(new_worlds_valid(forged), "the living end was heard"); forged.colonies[0].hear_s = {}; check(!new_worlds_valid(forged), "nobody answers what was never heard"); }
    say(c.answer()); check(h.answered && !colony_tap(h, n.colony), "the right one wakes the house");
    { const auto q = colony_at(c, -2.0, 0.0); stand(q[0], q[1], c.guest[0], c.guest[1]); }
    run(7.0); check(h.all() && new_worlds_valid(w), "and inside stands something of the others");
    { auto far = w; far.worlds[static_cast<std::size_t>(c.world)].sites[static_cast<std::size_t>(c.site)] = {}; far.site = -1; far.paid_own_kg = 0.0; check(!new_worlds_valid(far), "nobody knows a house without having landed there"); }

    // It can be driven into, and nobody drives through a wall of it.
    { const auto q = colony_at(c, -16.0, 0.0); stand(q[0], q[1], c.x, c.z); eye.forward = 1.0; run(20.0); eye.forward = 0.0; run(2.0);
      const double along = (s.rover.x - c.x) * std::cos(c.turn) - (s.rover.z - c.z) * std::sin(c.turn);
      check(along > -2.0 && along < 4.0, "the rover goes in, and stops before what stands there"); }
    std::puts("lost colonies: PASS");
}
