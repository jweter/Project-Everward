// Far Family Mk I (far_family.hpp): what the children do after they have left, and how it is heard.
#undef NDEBUG
#include "everward/simulation/far_family_save.hpp"
#include "everward/simulation/first_successor.hpp"
#include <cassert>
#include <cstdio>
#include <functional>
using namespace everward::simulation;

static int count(const FarFamily& f, FarNews k, int who = -1) {
    return static_cast<int>(std::count_if(f.letters.begin(), f.letters.end(), [&](const auto& l) { return l.kind == k && (who < 0 || l.who == who); }));
}
static FarFamily leave(const char* better, const char* task) {FarFamily f; far_leave(f, better, task, "Ada", -1, -1); assert(far_valid(f)); return f;}
// Hours until it is so. -1: never in thirty days. Every state on the way can be saved and read back.
static double until(FarFamily& f, const std::function<bool()>& done, double most_h = 720.0) {
    const double from = f.clock_s;
    for (int i = 0; !done(); ++i) {
        if (f.clock_s - from > most_h * 3600.0) return -1.0;
        far_step_v1(f, "", 10.0);
        if (i % 50 == 0) {
            if (!far_valid(f)) {std::fprintf(stderr, "invalid at %.0f s\n", f.clock_s); std::abort();}
            const auto text = far_family_to_json(f);
            assert(far_family_to_json(far_family_from_json(text)).dump() == text.dump());
        }
    }
    return (f.clock_s - from) / 3600.0;
}

int main() {
    // Every design gets somewhere of its own accord, and never stops the story: all nine.
    for (const char* better : {"engine", "eye", "hold"}) for (const char* task : {"look", "dock", "spread"}) {
        auto f = leave(better, task); f.ear = true;
        const double first = until(f, [&] {return !f.letters.empty() && f.letters[0].heard();});
        const double last = until(f, [&] {return f.light_told();}, 400.0);
        std::printf("%s/%s: first letter %.1f h, the last place %.1f h, %d in the family, %d letters, %d parcels\n", better, task, first, last, (int)f.children.size(), (int)f.letters.size(), (int)f.parcels);
        assert(first > 0.0 && first < 4.0 && f.letters[0].kind == FarNews::arrived && f.letters[0].place == 0);
        const bool alone = std::string_view(better) == "engine" && std::string_view(task) == "look";
        assert(alone ? last > 0.0 : true);
        // Told to look, it looks at all it can reach, and then says that it can go no farther.
        if (std::string_view(task) == "look") assert(f.children.size() == 1 && f.children[0].at == (alone ? 4 : 3) && (alone || count(f, FarNews::rests) == 1));
        // Told to build, it stays where there is iron, and sends home what it digs.
        if (std::string_view(task) == "dock") assert(f.children[0].dock && f.children[0].at == 1 && f.parcels > 10 && f.got_iron_kg > 0.0 && f.children.size() == 1);
        // Told to make others, it does, and one of them is what it is not.
        if (std::string_view(task) == "spread") {
            assert(f.children.size() > 2 && f.children.size() <= family_own_making && f.children[1].parent == 0 && f.children[1].better != better);
            assert(f.children[1].name != f.children[2].name);
        }
    }

    // What it does better shows in where it gets to, how soon, and in what it finds.
    auto fast = leave("engine", "look"), sharp = leave("eye", "look"), wide = leave("hold", "dock"), slow = leave("eye", "dock");
    const auto at = [](FarFamily& f, int p) {return until(f, [&f, p] {return f.children[0].at == p;});};
    assert(at(fast, 0) < at(sharp, 0));
    until(fast, [&] {return fast.children[0].at == 1;}); until(sharp, [&] {return sharp.children[0].at == 1;});
    assert(!fast.deep[0] && sharp.deep[0] && count(sharp, FarNews::closer) == 1);
    until(wide, [&] {return wide.children[0].dock;}); until(slow, [&] {return slow.children[0].dock;});
    assert(wide.clock_s < slow.clock_s - 3600.0);
    until(wide, [&] {return wide.parcels == 1;}); until(slow, [&] {return slow.parcels == 1;});
    assert(wide.got_gas_kg == 2.0 * slow.got_gas_kg && slow.deep[1] && slow.got_iron_kg > 0.7 * wide.got_iron_kg);

    // The question at the jets: it does as it is told, and by its nature if nobody answers.
    for (const char* say : {"through", "around", ""}) for (const char* better : {"engine", "hold", "eye"}) {
        auto f = leave(better, "look");
        const bool asks = until(f, [&] {return f.children[0].leg == FarLeg::ask;}, 60.0) >= 0.0;
        assert(asks == (std::string_view(better) != "eye"));      // that one has seen it from afar
        if (!asks) continue;
        if (*say) assert(far_tell(f, 0, "closer") == "asking" && far_tell(f, 0, say) == say && far_tell(f, 0, say) == "decided");
        else assert(until(f, [&] {return f.children[0].leg != FarLeg::ask;}, 5.0) > 3.9);
        const bool went = std::string_view(say) == "through" || (!*say && std::string_view(better) == "engine");
        assert(f.children[0].scar == went && f.deep[far_plume] == went && count(f, went ? FarNews::through : FarNews::around) == 1 && far_valid(f));
    }

    // It can be asked to look closer, or to stay, and says so when it will not.
    {
        auto f = leave("hold", "look");
        assert(far_tell(f, 0, "closer") == "under_way" && far_tell(f, 7, "closer").empty() && far_tell(f, 0, "dance").empty());
        at(f, 0); assert(far_tell(f, 0, "settle") == "no_ground" && far_tell(f, 0, "closer") == "closer" && far_tell(f, 0, "closer") == "at_it");
        until(f, [&] {return f.deep[0];}); assert(far_tell(f, 0, "closer") == "under_way" || far_tell(f, 0, "closer") == "known");
        at(f, 1); assert(far_tell(f, 0, "settle") == "later");    // it was told to look, and has not seen it all
        until(f, [&] {return f.children[0].leg == FarLeg::rest;});
        assert(f.children[0].at == 3 && far_tell(f, 0, "settle") == "settle" && f.children[0].leg == FarLeg::build && far_tell(f, 0, "closer") == "busy");
        until(f, [&] {return f.got_heavy_kg > 0.0;}); assert(far_tell(f, 0, "settle") == "settled");
        // A dock there gives a second tank to whoever comes after, so that anybody can go on from it.
        far_leave(f, "eye", "look", "Eve", -1, -1);
        assert(until(f, [&] {return f.seen_by[far_last] == 1;}) > 0.0 && far_valid(f));
    }

    // Without the dish words take hours from far out; with it, minutes. No picture before the words.
    {
        auto deaf = leave("engine", "look"), ear = deaf; ear.ear = true;
        until(deaf, [&] {return count(deaf, FarNews::arrived) == 1;}); until(ear, [&] {return count(ear, FarNews::arrived) == 1;});
        const double slow_h = until(deaf, [&] {return deaf.letters[0].heard();});
        assert(slow_h > 0.05 && slow_h < 0.2 && deaf.letters[0].shown() < 0.01 && !far_read(deaf, 5));
        until(ear, [&] {return ear.letters[0].shown() >= 1.0;}, 0.1); assert(ear.letters[0].shown() == 1.0 && deaf.letters[0].shown() < 1.0);
        assert(far_read(deaf, 0) && deaf.letters[0].read);
        assert(far_rate_bps(deaf, 2) < 0.1 * far_rate_bps(deaf, 0) && std::abs(far_rate_bps(ear, 2) / far_rate_bps(deaf, 2) - ear_gain) < 1e-6);
    }
    // The size of the step does not change the story.
    {
        auto a = leave("eye", "spread"), b = a; a.ear = b.ear = true;
        for (int i = 0; i < 400000; ++i) far_step_v1(a, "", 1.0);
        for (int i = 0; i < 80000; ++i) far_step_v1(b, "", 5.0);
        assert(a.letters.size() == b.letters.size() && a.children.size() == b.children.size() && a.parcels == b.parcels);
        for (std::size_t i = 0; i < a.letters.size(); ++i) assert(a.letters[i].kind == b.letters[i].kind && a.letters[i].who == b.letters[i].who);
    }

    // At the dock: the ring is free again, the next one is paid for, and parcels go into the stores.
    {
        DockWorks w; SpaceDock d; d.print_s = builder_print_s; d.pieces = dock_pieces;
        w.probes = {{3, -1, 0.0}}; w.seen = {true, true, true, true}; w.freighters = {{}}; w.trips = {0, 0, 0, 5}; w.engine = true;
        assert(!works_blocker(w, "ear", 1e3, 0.0).empty());       // nobody is out there
        const auto raise = [&](const char* better, const char* task, const char* name) {
            if (!successor_begin(w, better, task, name)) return false;
            while (!w.child.whole()) {d.iron_kg = 600.0; successor_step_v1(w, d, 0.0, 10.0);}
            d.gas_kg = 200.0; assert(successor_wake(w, d, 0.0).ok && !successor_begin(w, "eye", "look", "Zed") && successor_release(w));
            return true;
        };
        assert(raise("hold", "dock", "Ada") && w.family.children.size() == 1 && works_valid(w) && w.gone_before() == 0);
        const double iron = w.cost_iron_kg(), heavy = w.heavy_kg();
        assert(!successor_blocker(w).empty());                    // still in sight of the dock
        for (int i = 0; i < 30; ++i) successor_step_v1(w, d, 0.0, 10.0);
        assert(!successor_begin(w, "eye", "look", "Ada") && w.cost_iron_kg() == iron);
        assert(raise("eye", "look", "Eve") && w.gone_before() == 1 && works_valid(w));
        assert(std::abs(w.cost_iron_kg() - iron - 900.0) < 1e-9 && std::abs(heavy - w.heavy_kg() - 72.0) < 1e-9);
        d.iron_kg = 200.0; assert(works_blocker(w, "ear", d.iron_kg, 0.0).empty()); works_begin(w, d, "ear");
        assert(std::abs(d.iron_kg - 40.0) < 1e-9 && works_valid(w)); works_step_v1(w, ear_make_s); assert(w.family.ear && works_valid(w) && !works_blocker(w, "ear", 1e3, 0.0).empty());
        d.gas_kg = d.iron_kg = 0.0;
        while (w.family.parcels == 0) family_step_v1(w, d, 10.0);
        assert(d.iron_kg > 100.0 && d.gas_kg > 100.0 && works_valid(w) && std::abs(d.iron_kg - w.family.got_iron_kg) < 1e-9);
        d.iron_kg = 500.0;                                        // more than there is room for is not taken away
        while (w.family.parcels < 3) family_step_v1(w, d, 10.0);
        assert(d.iron_kg == 500.0 || d.iron_kg <= d.iron_room_kg());
    }

    // Version names: a tree of designs, each number once.
    {
        DockWorks w; SpaceDock d; d.print_s = builder_print_s; d.pieces = dock_pieces;
        w.probes = {{3, -1, 0.0}}; w.seen = {true, true, true, true}; w.freighters = {{}}; w.trips = {0, 0, 0, 9}; w.engine = true;
        const auto raise = [&](const char* better, const char* task, const char* name, const char* design, int maker) {
            if (!successor_begin(w, better, task, name, design, maker)) return false;
            while (!w.child.whole()) {d.iron_kg = 600.0; successor_step_v1(w, d, 0.0, 10.0);}
            d.gas_kg = 200.0; assert(successor_wake(w, d, 0.0).ok && successor_release(w));
            for (int i = 0; i < 30; ++i) successor_step_v1(w, d, 0.0, 10.0);
            return works_valid(w);
        };
        assert(design_suggestion(w.designs, "engine") == "Far Horizon");
        assert(raise("engine", "spread", "Ada", "Far Horizon", 1) && w.child.version == 2 && design_suggestion(w.designs, "engine") == "Long Stride");
        assert(!successor_begin(w, "eye", "look", "Eve", "Far Horizon") && !successor_begin(w, "eye", "look", "Eve", "no/name") && w.designs.size() == 1);
        assert(raise("eye", "look", "Eve", "Lantern", 2) && w.child.version == 3 && w.designs[1].from == 2);
        assert(raise("engine", "look", "Bea", "Far Horizon", 1) && w.child.version == 2 && w.designs.size() == 2);   // built again
        w.family.ear = true;
        while (w.family.children.size() < 6) family_step_v1(w, d, 10.0);
        assert(works_valid(w));
        for (const auto& c : w.family.children) if (c.parent >= 0) {
            const auto* own = design_of(w.designs, c.version); assert(own && !own->name.empty());
            assert(c.version == w.family.children[static_cast<std::size_t>(c.parent)].version || own->from == w.family.children[static_cast<std::size_t>(c.parent)].version);
        }
        for (int k = 0; k < 5; ++k) {
            auto b = w;
            if (k == 0) b.designs[0].from = 2;
            if (k == 1) b.designs[1].name = "Far Horizon";
            if (k == 2) b.family.children[0].version = 99;
            if (k == 3) b.designs.pop_back();
            if (k == 4) b.child.version = 3;
            assert(!works_valid(b));
        }
    }

    // However fast the player lets them go while others are being made far away, the family stays within its size.
    for (const char* task : {"look", "spread"}) {
        DockWorks w; SpaceDock d; d.print_s = builder_print_s; d.pieces = dock_pieces;
        w.probes = {{3, -1, 0.0}}; w.seen = {true, true, true, true}; w.freighters = {{}}; w.trips = {0, 0, 0, 40}; w.engine = true;
        int n = 0;
        for (double t = 0.0; t < 400000.0; t += 10.0) {
            if (successor_blocker(w).empty()) {
                const std::string name = "N" + std::to_string(n);
                assert(successor_begin(w, "engine", n == 0 ? "spread" : task, name, "Far Horizon")); ++n;
            }
            d.iron_kg = 600.0; successor_step_v1(w, d, 0.0, 10.0);
            if (w.child.whole() && !w.child.awake) {d.gas_kg = 200.0; assert(successor_wake(w, d, 0.0).ok && successor_release(w));}
            family_step_v1(w, d, 10.0);
            assert(w.family.children.size() <= family_most);
        }
        assert(w.family.children.size() == family_most && works_valid(w) && !successor_blocker(w).empty());
    }

    // Forged.
    auto good = leave("hold", "dock"); until(good, [&] {return good.parcels == 2;}); assert(far_valid(good));
    for (int k = 0; k < 14; ++k) {
        auto b = good; auto& c = b.children[0];
        if (k == 0) c.at = 9;
        if (k == 1) c.parent = 0;
        if (k == 2) b.parcels = 500;
        if (k == 3) b.got_iron_kg = 9000.0;
        if (k == 4) b.letters[0].bits = 1e9;
        if (k == 5) b.letters[0].who = 3;
        if (k == 6) c.gas_kg = 900.0;
        if (k == 7) b.seen_by[4] = 0;             // nobody was at the one before it
        if (k == 8) c.at = 2;                     // a dock on ice alone
        if (k == 9) b.letters[0].sent_s = b.clock_s + 5.0;
        if (k == 10) c.dock = false;
        if (k == 11) b.children.clear();
        if (k == 12) c.left_s = std::nan("");
        if (k == 13) b.seen_by[1] = -1;
        if (far_valid(b)) {std::fprintf(stderr, "forged %d was accepted\n", k); return 1;}
    }
    std::puts("FAR_FAMILY_UNIT_OK");
}
