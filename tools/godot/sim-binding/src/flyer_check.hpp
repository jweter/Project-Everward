#pragma once
// Native checks for the flyer (docs/FLYER_MK1.md), run by specimen_native_smoke.cpp on a save where
// the probe stands at its furnace with metal on board, stowable arms and gas in the tender's jar.
#include "everward_sim_core.hpp"
#undef NDEBUG
#include <cassert>
#include <cstdio>
#include <string>

inline void check_flyer(const std::string& at_furnace) {
    using namespace everward::simulation;
    everward::binding::SimCore s;
    assert(s.load_json(at_furnace));
    assert(!s.flyer() && s.flyer_search_blocker() == "Cast the flyer first" && !s.send_flyer() && !s.recall_flyer());
    assert(!s.take_wheel(kFlyerId, 0.0));
    // Cast it. The metal is spent, and the tank fills from the jar and nowhere else.
    const double metal = s.salvage().metal_kg(), jar = s.tender_jar_kg();
    assert(jar > flyer_tank_kg);
    const auto run = [&](double seconds) { for (double t = 0; t < seconds; t += 5) assert(s.advance_ticks(5000000)); };
    if (const auto why = s.cast_blocker(0, "flyer"); !why.empty()) { std::printf("FLYER cast: %s\n", why.c_str()); assert(false); }
    assert(s.start_cast(0, "flyer"));
    run(125);
    if (!s.flyer()) { std::printf("FLYER %s\n", s.last_outcrop_result().c_str()); assert(false); }
    assert(std::abs(metal - flyer_dry_kg - s.salvage().metal_kg()) < 1e-9);
    assert(!s.start_cast(0, "flyer"));
    const auto pad = s.flyer()->pad_m;
    const auto at = [&] { return *s.body_center(kFlyerId); };
    assert(worker_leg_m(at(), pad) < 1e-9);
    run(40);
    assert(std::abs(s.flyer()->gas_kg - flyer_tank_kg) < 1e-6 && s.flyer()->state == "parked");
    const std::string full = s.save_json();
    // The jar gave exactly what the tank took.
    { everward::binding::SimCore j; assert(j.load_json(full) && j.save_json() == full); }

    // By hand: up, out and round. Nothing asked, it hangs still and burns only what hovering takes.
    assert(s.take_wheel(kFlyerId, 0.0) && s.driven_worker());
    assert(s.steer_worker(0, 0, 1)); run(5);
    assert(at().z > pad.z + 5.0 && s.flyer_push_mps2() > 0.0);
    assert(s.steer_worker(0, 0, 0)); run(5);
    const auto still = at(); const double g0 = s.flyer()->gas_kg; run(5);
    assert(worker_leg_m(at(), still) < 1e-6 && std::abs(at().z - still.z) < 1e-6);
    const double hover = (g0 - s.flyer()->gas_kg) / 5.0;
    assert(hover > 0.0010 && hover < 0.0025);
    // Out over the rift, where no wheel can go.
    s.steer_worker(1, 0, 0);
    while (std::abs(std::remainder(s.driven_worker()->heading_deg - 90.0, 360.0)) > 5.0) { s.steer_worker(0, 1, 0); assert(s.advance_ticks(50000)); }
    s.steer_worker(1, 0, 0);
    double farthest = 0.0;
    std::string mid;
    for (int i = 0; i < 1500 && s.driven_worker(); ++i) {
        assert(s.advance_ticks(1000000));
        farthest = std::max(farthest, at().y);
        if (mid.empty() && at().y > 47.0) mid = s.save_json();
    }
    // It ran low, took itself off the player and came home with some left.
    std::printf("FLYER hover %.4f kg/s, farthest %.1f m, %s\n", hover, farthest, s.flyer()->status.c_str());
    assert(farthest > 55.0 && !s.driven_worker() && s.flyer()->state == "returning");
    assert(s.flyer()->status == "Just enough gas to get home: it is flying back.");
    double least = 9.0;
    for (int i = 0; i < 200 && s.flyer()->state != "parked"; ++i) { assert(s.advance_ticks(1000000)); least = std::min(least, s.flyer()->gas_kg); }
    assert(s.flyer()->state == "parked" && worker_leg_m(at(), pad) < 0.36 && least > 0.0);
    // A save made in mid-air holds a flyer on its way home, and it gets there.
    { everward::binding::SimCore j; assert(!mid.empty() && j.load_json(mid) && !j.driven_worker() && j.flyer()->state == "returning" && j.save_json() == mid);
      for (int i = 0; i < 200 && j.flyer()->state != "parked"; ++i) assert(j.advance_ticks(1000000));
      assert(j.flyer()->state == "parked"); }

    // By itself: it finds every crag, the two that are sunk in the sand among them, and says so.
    everward::binding::SimCore f;
    assert(f.load_json(full));
    const auto known = [&](const char* id) { return f.outcrop_info(id).exists; };
    assert(!known("crash-crag-z") && !known("crash-crag-x"));
    assert(f.send_flyer() && !f.send_flyer());
    for (int i = 0; i < 1500 && (f.flyer()->ordered || f.flyer()->state != "parked"); ++i) assert(f.advance_ticks(1000000));
    assert(!f.flyer()->ordered && f.flyer()->state == "parked");
    for (const char* id : {"crash-crag-f", "crash-crag-g", "crash-crag-h", "crash-crag-j", "crash-crag-k", "crash-crag-m", "crash-crag-p", "crash-crag-u", "crash-crag-z", "crash-crag-x"}) assert(known(id));
    assert(f.last_outcrop_result().find("Crag Z") != std::string::npos);
    { const auto j = f.save_json(); everward::binding::SimCore k; assert(k.load_json(j) && k.save_json() == j); }
    // Called home half way, it comes.
    everward::binding::SimCore c;
    assert(c.load_json(full) && c.send_flyer());
    for (int i = 0; i < 20; ++i) assert(c.advance_ticks(1000000));
    assert(c.flyer()->state == "searching" && c.recall_flyer() && c.flyer()->state == "returning" && !c.recall_flyer());
    for (int i = 0; i < 100; ++i) assert(c.advance_ticks(1000000));
    assert(c.flyer()->state == "parked");
    // Forged saves: gas from nowhere, a flyer nobody cast, one that hangs in the air parked.
    const auto forged = [&](const std::string& from, const std::string& to) {
        auto j = full; const auto i = j.find("\"flyer_v1\""), k = j.find(from, i);
        assert(i != std::string::npos && k != std::string::npos);
        everward::binding::SimCore n; return !n.load_json(j.replace(k, from.size(), to));
    };
    assert(forged("\"gas_kg\": ", "\"gas_kg\": 9") && forged("\"jar_drawn_kg\": ", "\"jar_drawn_kg\": 99999") && forged("\"parked\"", "\"lost\""));
    std::puts("FLYER_NATIVE_PASS");
}
