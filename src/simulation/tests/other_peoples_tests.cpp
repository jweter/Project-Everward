// Other Peoples Mk I: who lived where, what follows from what, and how they are greeted.
#include "everward/simulation/star_way.hpp"
#include <cstdio>
#include <cstdlib>
#include <set>
using namespace everward::simulation;
static void check(bool ok, const char* what) { if (!ok) { std::printf("FAIL: %s\n", what); std::exit(1); } }

int main() {
    check(!kin_at(7).any() && !kin_at(0).any(), "round our own sun live the two peoples everybody knows, and no third");
    int body[kin_body_count]{}, way[kin_way_count]{}, build[kin_build_count]{}, tale[kin_tale_count]{}, row[kin_row_count]{}, hard = 0, all = 0, none = 0;
    std::set<std::string> kinds;
    std::int64_t one = 0;
    for (std::int64_t sky = 1; sky <= 9; ++sky) { int n = 0; for (const auto& s : new_stars_near(sky, 0, 0, 0, star_reach_ly)) {
        if (++n > 12) break;
        const auto& k = kin_at(s.seed);
        if (s.worlds < 1) { check(!k.any(), "where no world is, nobody lived"); ++none; continue; }
        if (!k.any()) { ++none; continue; }
        ++all; if (!one) one = s.seed;
        const auto& land = new_place(s.seed, static_cast<std::size_t>(k.at.world), static_cast<std::size_t>(k.at.site));
        const auto& f = land.facts;
        check(k.at.world < std::min(6, s.worlds), "one of the first six worlds had a people");
        ++body[k.body]; ++way[k.way]; ++build[k.build]; ++tale[k.tale]; ++row[k.row_kind];
        kinds.insert(std::to_string(k.body) + std::to_string(k.legs) + std::to_string(k.arms) + std::to_string(k.way) + std::to_string(k.build));
        // One thing follows from another.
        check(k.way != kin_hum || f.air_bar >= kin_hum_bar, "nobody spoke where no air carries a voice");
        check(k.way != kin_light || f.kind != new_haze, "nobody flashed a light into thick haze");
        check(k.body != kin_hung || (f.air_bar > 1.0 && k.gravity_g < 0.25), "what hangs under a bag needs thick air and little weight");
        check(k.body != kin_tall || k.gravity_g < 0.36, "nobody stood tall where everything is heavy");
        check(k.body != kin_coiled || f.sea(), "shells come from the sea");
        check(k.tale != kin_tale_water || f.sea(), "no water rose where there is none");
        check((k.legs == 0) == (k.body == kin_coiled || k.body == kin_hung) && k.arms >= 2 && k.arms <= 6, "a body with arms");
        // The number that is missing can be known, and given.
        check(k.gap > 0 && k.answer() <= colony_most, "the answer can be given");
        for (std::size_t i = 1; i < kin_numbers; ++i) check(k.row[i] > k.row[i - 1], "the numbers grow");
        const double r = std::hypot(k.at.x, k.at.z);
        check(r >= 150.0 && r <= 400.0, "not beside the lander, and not out of reach");
        for (const auto& e : k.at.ends) check(new_can_be(land.ground, e[0], e[1]) && std::hypot(e[0] - k.at.x, e[1] - k.at.z) > 15.0, "each of the three things can be driven to");
        check(k.caller != k.likeness && k.likeness != k.marks && k.marks != k.caller, "three things in three places");
        for (std::size_t a = 0; a < k.at.stems.size(); ++a) for (const auto& e : k.at.ends) { const auto& q = k.at.stems[a]; const double d = std::hypot(q.x - e[0], q.z - e[1]); check(d < 0.01 || d > q.wide + 2.5, "no wall stands in front of them"); }
        bool straight = true;
        for (double q = 14.0; q < r; q += 1.0) straight = straight && new_slope(land.ground, k.at.x * q / r, k.at.z * q / r) <= new_steep;
        hard += !straight;
    } }
    std::printf("%d peoples, %d of them unlike all others, %d stars without, %d without a straight road\n", all, int(kinds.size()), none, hard);
    std::printf("bodies %d %d %d %d, ways %d %d %d, buildings %d %d %d %d, tales %d %d %d %d %d, rows %d %d %d\n", body[0], body[1], body[2], body[3], way[0], way[1], way[2], build[0], build[1], build[2], build[3], tale[0], tale[1], tale[2], tale[3], tale[4], row[0], row[1], row[2]);
    for (const int n : body) check(n > 0, "every kind of body is somewhere near");
    for (const int n : way) check(n > all / 10, "no way of speaking is rare");
    for (const int n : build) check(n > 0, "every way of building is somewhere near");
    check(hard * 20 <= all, "nearly every one has a straight road");
    { const auto again = kin_make(one); const auto& once = kin_at(one); check(again.at.x == once.at.x && again.way == once.way && again.row == once.row && again.caller == once.caller, "the same star gives the same people"); }

    // A whole visit.
    const auto& k = kin_at(one);
    const auto world = static_cast<std::size_t>(k.at.world), site = static_cast<std::size_t>(k.at.site);
    NewWorlds w; w.seed = one; w.found = k.at.world + 1; w.stage = "there"; w.at = k.at.world; w.site = k.at.site; w.paid_own_kg = new_lander_iron_kg; w.worlds[world].visits = 1;
    auto& s = w.worlds[world].sites[site]; s.down = true;
    check(new_worlds_valid(w) && w.at_kin() && w.people() == -1, "the player is where they lived");
    NewNow n; WorldEye eye; eye.on_ground = eye.watching = true;
    const auto run = [&](double t) { for (int i = 0; i < static_cast<int>(t / 0.05 + 0.5); ++i) new_worlds_step_v1(w, n, eye, 0.0, 0.05); };
    const auto stand = [&](const std::array<double, 2>& at, double back) { const double a = std::atan2(at[1] - k.at.z, at[0] - k.at.x); s.rover = {}; s.rover.x = at[0] + back * std::cos(a); s.rover.z = at[1] + back * std::sin(a); s.rover.yaw = eye.yaw = std::atan2(-(at[1] - s.rover.z), at[0] - s.rover.x); };
    check(kin_call(k, w.kin, n.kin, k.way) == kin_nothing, "nobody hears a call from far off");
    for (const std::size_t i : {1u, 2u}) { stand(kin_spot(k, i), 3.5); run(8.0); check(w.kin.seen(i), "their likeness and their marks can be looked at"); }
    stand(k.at.ends[static_cast<std::size_t>(k.caller)], 2.5); run(3.0);
    check(n.kin.near && w.kin.greeted == 0, "it sleeps until somebody greets it");
    const int wrong = k.way == kin_knock ? kin_light : kin_knock;
    { auto sure = w.kin; auto now = n.kin; check(kin_call(k, sure, now, k.way) == kin_yes && sure.read_right(), "whoever read them right is heard at once"); }
    check(kin_call(k, w.kin, n.kin, wrong) == kin_not_so && kin_call(k, w.kin, n.kin, k.way) == kin_quiet, "a wrong greeting, and it keeps still for a while");
    { auto thin = k; thin.air_bar = 0.0; check(kin_call(thin, w.kin, n.kin, kin_hum) == kin_no_air && w.kin.wrong == 1, "without air there is no voice, and that is no wrong greeting"); }
    run(kin_quiet_s + 0.2);
    check(kin_call(k, w.kin, n.kin, k.way) == kin_yes && w.kin.greeted == 2 && !w.kin.read_right(), "then the right one wakes it");
    check(new_worlds_valid(w), "and that can be saved");
    const auto say = [&](int many) { for (int i = 0; i < many; ++i) { check(kin_call(k, w.kin, n.kin, k.way) == kin_yes, "each call counts"); run(0.3); } run(2.0); };
    say(k.answer() - 1); check(!w.kin.answered && n.kin.tries == 1 && n.kin.last == k.answer() - 1, "a wrong number is no answer");
    say(k.answer()); check(w.kin.answered && kin_call(k, w.kin, n.kin, k.way) == kin_nothing, "the right one opens what they left");
    for (int bad = 0; bad < 6; ++bad) {
        auto f = w;
        if (bad == 0) f.kin.greeted = 0;
        if (bad == 1) f.kin.greeted = 1;
        if (bad == 2) f.kin.look_s[2] = 99.0;
        if (bad == 3) { f.kin.answered = false; f.kin.star = 0; }
        if (bad == 4) { f.worlds[world].sites[site] = {}; f.site = -1; f.paid_own_kg = 0.0; }
        if (bad == 5) f.seed = 7;
        check(!new_worlds_valid(f), "nobody knows what nobody could have learned");
    }

    // They point to a star nobody has watched.
    { const auto stars = new_stars_near(3, 0, 0, 0, star_reach_ly); StarWay way_; NewWorlds now; way_.ours.seed = 3;
      for (const auto& q : stars) if (kin_at(q.seed).any()) { way_.stars.push_back({q.sector, q.slot, 1, 1, {}, {}, 0.0}); now.seed = q.seed; break; }
      way_.at = 0; kin_points(3, way_, now); check(way_.stars.size() == 1, "nobody points anywhere unasked");
      now.kin.greeted = 1; now.kin.answered = true; kin_points(3, way_, now);
      check(way_.stars.size() == 2 && now.kin.star == 1 && way_.stars[1].dips == 1 && star_of(3, way_, 1)->worlds > 0, "it is a star with a world, and on the map now");
      kin_points(3, way_, now); check(way_.stars.size() == 2, "and only one"); 
      // Where every near star was watched already, it is one of those the ship has not been to, and nothing is added.
      for (const auto& q : star_choices(3, way_)) if (q.worlds > 0 && star_index(way_, q.sector, q.slot) < 0) way_.stars.push_back({q.sector, q.slot, 1, 0, {}, {}, 0.0});
      way_.stars[1].visits = 1; now.kin.star = -1; const auto many = way_.stars.size(); kin_points(3, way_, now);
      check(way_.stars.size() == many && now.kin.star > 1 && way_.stars[static_cast<std::size_t>(now.kin.star)].visits == 0, "a star that is known can be pointed to as well"); }
    std::puts("other peoples: PASS");
}
