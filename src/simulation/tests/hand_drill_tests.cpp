// Hand on the drill Mk I (docs/HAND_ON_THE_DRILL_MK1.md): never worse than leaving it alone,
// better the better it is felt for, and a bind for whoever only leans.
#include "everward/simulation/hand_drill.hpp"
#undef NDEBUG
#include <cassert>
#include <cstdio>
#include <functional>
#include <vector>

using namespace everward::simulation;
namespace {
constexpr double dt = 0.016667, pass_s = 60.0;
struct Told { double seconds{}; HandDrill hand{}; };
// One pass of 60 s of creeping, cut by whoever decides from what the screen shows.
Told pass(const std::function<bool(const HandDrill&)>& press, const std::string& rock = "crash-crag-f", double tough = 600.0, double from_kg = 0.0) {
    Told out;
    double left = pass_s;
    while (left > 0.0 && out.seconds < 200.0) {
        out.hand.held = press(out.hand);
        const double done = 1.0 - left / pass_s;
        const double cut = std::min(left, dt * hand_drill_step(out.hand, hand_founder(rock, tough, from_kg + done * 0.5), dt));
        hand_drill_cut(out.hand, cut / pass_s);
        left -= cut;
        out.seconds += dt;
    }
    return out;
}
bool feel(const HandDrill& h) { return h.force < 0.90 * h.founder; }
}  // namespace

int main() {
    // Hands off is the old drill to the second, and brings up the old half kilogram.
    const auto alone = pass([](const auto&) { return false; });
    assert(std::abs(alone.seconds - pass_s) < 0.1 && alone.hand.yield() == 1.0 && !alone.hand.touched && !alone.hand.clean());
    // Feeling for the point is many times quicker and brings up nearly twice the rock.
    const auto felt = pass(feel);
    assert(felt.seconds < 9.0 && felt.hand.binds == 0 && felt.hand.clean() && felt.hand.yield() > 1.7 && felt.hand.yield() <= 2.0);
    // Leaning on it binds the bit: quicker than nothing, much worse than feeling, little extra rock.
    const auto leaned = pass([](const auto&) { return true; });
    assert(leaned.hand.binds > 0 && !leaned.hand.clean() && leaned.seconds < pass_s && leaned.seconds > 1.5 * felt.seconds && leaned.hand.yield() < felt.hand.yield() - 0.3);
    // A friend's puffs (docs/BETTER_TOGETHER_MK1.md) bring up more than one alone ever can, and no more than 2.5 times.
    const auto friends = pass([](const auto& h) { const_cast<HandDrill&>(h).puff(); return feel(h); });
    assert(friends.hand.yield() > felt.hand.yield() + 0.1 && friends.hand.yield() <= 2.5 && friends.hand.binds == 0 && friends.hand.puffs >= 2);
    HandDrill stuck; stuck.bound_s = 1.0; stuck.heat = 0.9;
    assert(stuck.puff() && !stuck.bound() && stuck.heat < 0.5 && !stuck.puff());
    // Being careful is fine too, and lies in between.
    const auto careful = pass([](const auto& h) { return h.force < 0.5 * h.founder; });
    assert(careful.seconds > felt.seconds && careful.seconds < pass_s && careful.hand.binds == 0 && careful.hand.yield() == 1.0);
    // A person sees the gauge a quarter of a second late and still beats the old drill, whose
    // unattended minute the game runs through in five seconds at twelve times normal speed.
    std::vector<HandDrill> seen;
    const auto person = pass([&](const HandDrill& h) {
        seen.push_back(h);
        const auto& late = seen[seen.size() > 15 ? seen.size() - 15 : 0];
        return late.force < 0.78 * late.founder;
    });
    assert(person.hand.binds == 0 && person.hand.yield() > 1.5 && person.hand.yield() / person.seconds > 1.2 / 5.0);
    // Every rock can be worked cleanly, at any depth, by the same feeling.
    for (const char* rock : {"crash-outcrop-a", "crash-outcrop-e", "crash-crag-g", "crash-crag-w"})
        for (double tough : {350.0, 700.0, 1000.0})
            for (double deep = 0.0; deep < 40.0; deep += 3.7) {
                const auto t = pass(feel, rock, tough, deep);
                assert(t.hand.clean() && t.seconds < 12.0);
            }
    // The point wanders, smoothly, stays in reach, and is the same when you come back.
    double lowest = 1.0, highest = 0.0, before = hand_founder("crash-crag-f", 600.0, 0.0);
    for (double kg = 0.0; kg < 40.0; kg += 0.005) {
        const double f = hand_founder("crash-crag-f", 600.0, kg);
        assert(f >= 0.35 - 1e-9 && f <= 0.90 + 1e-9 && std::abs(f - before) < 0.02 && f == hand_founder("crash-crag-f", 600.0, kg));
        lowest = std::min(lowest, f); highest = std::max(highest, f); before = f;
    }
    assert(highest - lowest > 0.15 && hand_founder("crash-crag-f", 1000.0, 5.0) > hand_founder("crash-crag-f", 350.0, 5.0));
    std::printf("HAND_DRILL_PASS alone=%.1f felt=%.1f leaned=%.1f careful=%.1f person=%.1f yield=%.2f/%.2f/%.2f\n", alone.seconds, felt.seconds, leaned.seconds, careful.seconds, person.seconds, felt.hand.yield(), leaned.hand.yield(), person.hand.yield());
}
