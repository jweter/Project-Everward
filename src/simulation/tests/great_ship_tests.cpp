// Great Ships Mk I: forms, orders, building by light and by hands, what keeps a ship from setting out.
#undef NDEBUG
#include "everward/simulation/great_ship.hpp"
#include <cassert>
#include <cstdio>
using namespace everward::simulation;

static int steps(GreatYard& y, double share, int left) {
    int s = 0;
    while (static_cast<int>(y.ships.back().orders.size()) > left) { great_step_v1(y, share, 1.0); ++s; assert(great_valid(y) && s < 1000000); }
    return s;
}
int main() {
    // The twelve places lie evenly round the heart.
    for (int i = 0; i < great_sections; ++i) {
        const auto p = great_place(i); assert(std::abs(p[0] * p[0] + p[1] * p[1] + p[2] * p[2] - 2.0) < 1e-12);
        for (int j = 0; j < i; ++j) assert(great_place(j) != p);
    }
    GreatYard y; const double rich = 1e-9;
    assert(!heart_send(y, 0)); y.heart = true;
    assert(!heart_send(y, 3) && !great_ask(y, 0, 0) && heart_send(y, 0) && !y.heart && great_valid(y));
    assert(great_ask(y, 0, great_reactor) && !great_ask(y, 0, great_reactor) && great_ask(y, 0, great_engine) && !great_ask(y, 12, 0) && !great_ask(y, 0, 7));
    assert(great_planned(y.ships[0]).count(great_engine) == 1 && y.ships[0].done() == 0);
    great_step_v1(y, rich, heart_way_s - 1.0); assert(y.ships[0].work == 0.0);
    great_step_v1(y, rich, 1.0 + section_handling_s / 2); assert(std::abs(y.ships[0].work - 0.5) < 1e-9 && !great_drop(y, 0));
    assert(great_ask(y, 0, great_foundry));                       // still beams: the work stays
    assert(steps(y, rich, 0) == 1200 && y.ships[0].built[0] == great_foundry);
    assert(great_ask(y, 1, 4) && great_drop(y, 1) && great_ask(y, 0, 4) && great_ask(y, 0, great_foundry) && y.ships[0].orders.empty());
    // A foundry counts twice in the lattice, so the next goes quicker; with little light that helps nothing.
    assert(great_ask(y, 1, great_reactor) && steps(y, rich, 0) == 1600);
    assert(great_ask(y, 2, great_reactor)); const int dim = steps(y, 5e-14, 0); assert(dim > 4170 && dim < 4190);
    // One long step comes to the same as many short ones.
    GreatYard one = y, many = y; for (auto* g : {&one, &many}) for (int i = 3; i < 8; ++i) assert(great_ask(*g, i, i == 3 ? great_reactor : great_cooler));
    great_step_v1(one, rich, 7000.0); for (int i = 0; i < 7000; ++i) great_step_v1(many, rich, 1.0);
    assert(one.ships[0].done() == many.ships[0].done() && std::abs(one.ships[0].work - many.ships[0].work) < 1e-6);
    // Engines on one side turn it round; an opposite pair does not.
    y = many; steps(y, rich, 0); y.ships[0].built[7] = great_engine;
    for (int i = 8; i < 12; ++i) assert(great_ask(y, i, i == 8 ? great_engine : 4));
    steps(y, rich, 0);
    const auto has = [&](std::string_view f) { const auto all = great_faults(y.ships[0]); return std::find(all.begin(), all.end(), f) != all.end(); };
    assert(!has("open") && has("askew") && !great_set_out(y, "Atlas"));
    assert(great_ask(y, 11, great_engine) && great_ask(y, 7, 4)); steps(y, rich, 0); assert(great_faults(y.ships[0]).empty());
    assert(great_ask(y, 0, 4) && !great_set_out(y, "Atlas") && great_drop(y, 0) && !great_set_out(y, "") && great_set_out(y, "Atlas") && !great_ask(y, 0, 4));
    great_step_v1(y, rich, 4000.0); assert(y.ships[0].home() && great_valid(y));
    for (int j = 0; j < 3; ++j) assert(y.gain(j) <= y.gain_most());
    // One that is away with the player helps nobody at home, and only one with a hall they stood in can go.
    {   auto out = y; auto& big = out.ships[0]; out.away = 0; assert(!great_valid(out)); out.away = 1; assert(!great_valid(out)); out.away = -1;
        big.sailed = true; assert(!great_valid(out)); *std::find(big.built.begin(), big.built.end(), 4) = great_hangar;      // in the place of a garden
         big.visited = big.landed = true;
        out.away = 0; assert(great_valid(out));
        for (int j = 0; j < 3; ++j) assert(out.gain(j) == 0.0);
        GreatShip two, four; for (int i = 0; i < 4; ++i) { four.built[static_cast<std::size_t>(i)] = great_engine; if (i < 2) two.built[static_cast<std::size_t>(i)] = great_engine; }
        assert(great_slower(two) == 1.5 && great_slower(four) == 0.75); four.built.fill(great_engine); assert(great_slower(four) == 0.5); }
    // Every kind asked for everywhere: too little power, too much heat, no engine.
    GreatYard bad; bad.heart = true; assert(heart_send(bad, 2)); for (int i = 0; i < 12; ++i) assert(great_ask(bad, i, 6));
    steps(bad, rich, 0); assert(great_faults(bad.ships[0]).size() == 3 && bad.gain(0) == 12 * 2 * great_gain);
    // One of each form, and only one at a time.
    y.heart = true; assert(great_valid(y) && !heart_send(y, 0) && heart_send(y, 1)); y.heart = true; assert(!great_valid(y));
    assert(great_least_s(bad) < heart_way_s + 12 * section_handling_s);
    std::puts("GREAT_SHIP_PASS");
}
