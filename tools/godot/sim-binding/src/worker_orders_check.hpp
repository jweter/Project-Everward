#pragma once
// Worker Orders Mk I, checked against the real simulation. Used by
// specimen_native_smoke.cpp, on saves where the workers exist and are parked.
#include "everward_sim_core.hpp"
#include <cstdio>
#include <cstdlib>
#include <string>

#define ORDERS_CHECK(what) do { if (!(what)) { std::fprintf(stderr, "WORKER_ORDERS line %d: %s\n", __LINE__, #what); std::abort(); } } while (0)

inline void check_miner_orders(const std::string& save, const std::string& id) {
    using everward::binding::SimCore;
    using namespace everward::simulation;
    constexpr std::int64_t second = SimulationClock::TicksPerSecond;
    // The probe's battery is topped up through the save, so each part tests only the worker.
    const auto load = [](SimCore& s, const std::string& json, double probe_j) {
        auto g = deserialize_save_game(json);
        g.probes[0].probe.stored_energy_j = probe_j;
        g.probes[0].probe.is_energy_depleted = false;
        ORDERS_CHECK(s.load_json(serialize_save_game(g)));
    };
    SimCore s;
    load(s, save, 90000.0);
    ORDERS_CHECK(s.bot_info(id).exists && s.set_bot_working(id, false) && s.bot_info(id).bot.state == "docked");
    const auto rock = s.bot_info(id).bot.outcrop_id;
    const auto stock = [&] { return s.bot_stock_kg(id); };
    const auto until = [&](auto done, int seconds) {
        for (int i = 0; i < seconds && !done(); ++i) {
            // Loading resets nothing the worker knows, so this is only a full battery.
            if (i % 600 == 599) load(s, s.save_json(), 90000.0);
            ORDERS_CHECK(s.advance_ticks(second));
        }
        if (!done() && seconds > 2000) std::fprintf(stderr, "%s, %s, stock %.2f kg, battery %.0f J, probe %.0f J: %s\n", id.c_str(), s.bot_info(id).bot.state.c_str(),
                                  s.bot_stock_kg(id), s.bot_info(id).bot.battery_j, s.stored_energy_j(), s.bot_info(id).bot.status.c_str());
        return done();
    };
    // Default orders are not written, so older saves and new ones stay the same.
    ORDERS_CHECK(s.save_json().find("\"orders\"") == std::string::npos);
    ORDERS_CHECK(!s.set_worker_orders("nobody", {}));
    ORDERS_CHECK(!s.set_worker_orders(id, {-1.0, false, worker_probe_reserve_min_j}));
    ORDERS_CHECK(s.worker_orders(id) == WorkerOrders{});

    // Keep a little more than there is: it fetches until that is met, then waits at its dock, still on duty.
    const double before = stock(), tray = s.bot_cargo_kg(s.bot_info(id).bot);
    const WorkerOrders keep{before + 1.5 * tray, false, worker_probe_reserve_min_j};
    ORDERS_CHECK(s.set_worker_orders(id, keep) && s.worker_orders(id) == keep);
    {
        const auto j = s.save_json(); SimCore again;
        ORDERS_CHECK(j.find("\"orders\"") != std::string::npos && again.load_json(j) && again.save_json() == j && again.worker_orders(id) == keep);
        auto forged = deserialize_save_game(j);
        for (auto& b : forged.probes[0].worker_bots) if (b.body_id == id) b.orders.keep_kg = -2.0;
        ORDERS_CHECK(!again.load_json(serialize_save_game(forged)));
    }
    ORDERS_CHECK(s.set_bot_working(id, true));
    ORDERS_CHECK(until([&] { return stock() >= keep.keep_kg - 1e-9 && s.bot_info(id).bot.state == "docked"; }, 9000));
    ORDERS_CHECK(s.bot_info(id).bot.working && stock() < keep.keep_kg + tray);
    const double held = stock();
    ORDERS_CHECK(!until([&] { return s.bot_info(id).bot.state != "docked"; }, 1200));
    ORDERS_CHECK(stock() == held && s.bot_info(id).bot.status.starts_with("Order met"));
    std::printf("ORDER_KEEP %s from %.2f to %.2f of %.2f kg: %s\n", rock.c_str(), before, held, keep.keep_kg, s.bot_info(id).bot.status.c_str());
    // Ask for more and it goes out again by itself.
    ORDERS_CHECK(s.set_worker_orders(id, {held + 1.5 * tray, true, worker_probe_reserve_min_j}));
    ORDERS_CHECK(until([&] { return s.bot_info(id).bot.state != "docked"; }, 3000));
    // This time it was told to stop for good.
    ORDERS_CHECK(until([&] { return !s.bot_info(id).bot.working && s.bot_info(id).bot.state == "docked"; }, 9000));
    ORDERS_CHECK(stock() >= held + 1.5 * tray - 1e-9 && s.bot_info(id).bot.status.starts_with("Order met"));
    // Nothing to do, so starting it is refused in words.
    ORDERS_CHECK(!s.set_bot_working(id, true) && s.bot_info(id).bot.status.starts_with("Order met"));

    // It leaves the probe the battery it was told to leave.
    ORDERS_CHECK(s.set_worker_orders(id, {0.0, false, 60000.0}));
    {
        auto g = deserialize_save_game(s.save_json());
        g.probes[0].probe.stored_energy_j = 59000.0;
        for (auto& b : g.probes[0].worker_bots) if (b.body_id == id) b.battery_j = 700.0;
        ORDERS_CHECK(s.load_json(serialize_save_game(g)));
        ORDERS_CHECK(s.allocate_power(0, 0) && s.set_bot_working(id, true) && s.advance_ticks(second));
        ORDERS_CHECK(s.bot_info(id).bot.battery_j == 700.0 && s.bot_info(id).bot.status == "Waiting: its orders leave the probe 60 kJ.");
        // The same battery is enough for a worker with the usual orders.
        ORDERS_CHECK(s.set_worker_orders(id, {}) && s.advance_ticks(10 * second));
        ORDERS_CHECK(s.bot_info(id).bot.battery_j > 700.0);
    }
    std::puts("WORKER_ORDERS_MINER_PASS");
}

// The tender's order is about gas: how much to have waiting in its jar.
inline void check_tender_orders(const std::string& save) {
    using everward::binding::SimCore;
    using namespace everward::simulation;
    SimCore s;
    ORDERS_CHECK(s.load_json(save) && s.tender());
    ORDERS_CHECK(!s.set_worker_orders(kFurnaceTenderId, {0.0, false, 40000.0}));   // it has its own panel
    const double before = s.tender_jar_kg();
    const WorkerOrders keep{before + 0.25, false, worker_probe_reserve_min_j};
    ORDERS_CHECK(s.set_worker_orders(kFurnaceTenderId, keep) && s.worker_orders(kFurnaceTenderId) == keep);
    {
        const auto j = s.save_json(); SimCore again;
        ORDERS_CHECK(again.load_json(j) && again.save_json() == j && again.worker_orders(kFurnaceTenderId) == keep);
    }
    if (!s.tender()->working) {
        const auto rocks = s.tender_rocks();
        ORDERS_CHECK(!rocks.empty() && s.send_tender(rocks[0]));
    }
    const auto run = [&](auto done, int steps) { for (int i = 0; i < steps && !done(); ++i) ORDERS_CHECK(s.advance_ticks(1000000)); return done(); };
    if (!run([&] { return s.tender()->status.starts_with("Order met"); }, 24 * 1200)) {
        std::fprintf(stderr, "tender: %s, jar %.2f of %.2f kg: %s\n", s.tender()->state.c_str(), s.tender_jar_kg(), keep.keep_kg, s.tender()->status.c_str()); std::abort();
    }
    // The hearth is empty and it stays home: nothing more is baked than was asked for.
    const std::size_t loads = s.furnace_loads().size();
    const double held = s.tender_jar_kg();
    ORDERS_CHECK(held >= keep.keep_kg - 1e-9 && !s.furnace_load() && s.tender()->state == "docked" && s.tender()->working);
    run([] { return false; }, 1200);
    ORDERS_CHECK(s.furnace_loads().size() == loads && s.tender_jar_kg() == held && s.tender()->state == "docked");
    std::printf("ORDER_JAR from %.2f to %.2f of %.2f kg: %s\n", before, held, keep.keep_kg, s.tender()->status.c_str());
    ORDERS_CHECK(s.set_worker_orders(kFurnaceTenderId, {held + 0.05, true, worker_probe_reserve_min_j}));
    ORDERS_CHECK(run([&] { return !s.tender()->working; }, 24 * 1200) && s.tender_jar_kg() >= held + 0.05 - 1e-9 && s.tender()->status.starts_with("Order met"));
    std::puts("WORKER_ORDERS_TENDER_PASS");
}

// Worker Drive Mk I: the player at the wheel of a mining bot, shows it a rock nobody told it about.
inline void check_worker_drive(const std::string& save, const std::string& id, const std::string& rock) {
    using everward::binding::SimCore;
    using namespace everward::simulation;
    constexpr std::int64_t second = SimulationClock::TicksPerSecond;
    SimCore s;
    const auto refill = [&](double probe_j, double bot_j) {
        auto g = deserialize_save_game(s.save_json());
        g.probes[0].probe.stored_energy_j = probe_j; g.probes[0].probe.is_energy_depleted = false;
        for (auto& b : g.probes[0].worker_bots) if (b.body_id == id) b.battery_j = bot_j;
        ORDERS_CHECK(s.load_json(serialize_save_game(g)));
    };
    const auto bot = [&] { return s.bot_info(id); };
    // The player at the keys: turn until it points there, then drive.
    const auto drive_to = [&](double x, double y, double close, int seconds) {
        for (int i = 0; i < seconds * 10; ++i) {
            const auto p = bot().position;
            const double dx = x - p.x, dy = y - p.y;
            if (std::hypot(dx, dy) <= close) { s.steer_worker(0, 0); return true; }
            const double off = std::remainder(std::atan2(dy, dx) * 180.0 / 3.14159265358979 - s.driven_worker()->heading_deg, 360.0);
            s.steer_worker(std::abs(off) < 20.0 ? 1 : 0, off > 4.0 ? 1 : off < -4.0 ? -1 : 0);
            ORDERS_CHECK(s.advance_ticks(second / 10));
        }
        return false;
    };
    ORDERS_CHECK(s.load_json(save) && s.set_bot_working(id, false));
    refill(90000.0, 12000.0);
    const auto dock = bot().bot.dock_m;
    ORDERS_CHECK(!s.driven_worker() && !s.steer_worker(1, 0) && s.take_wheel_blocker("nobody") != "" && !s.take_wheel("nobody", 0.0));
    ORDERS_CHECK(s.take_wheel_blocker(id).empty() && s.take_wheel(id, 180.0) && s.driven_worker()->id == id);
    ORDERS_CHECK(s.take_wheel_blocker(id) == "You already have its controls");
    // Nothing happens until a key is held; it moves at the pace of someone who can see.
    ORDERS_CHECK(s.advance_ticks(second) && bot().position.x == dock.x);
    s.steer_worker(1, 0);
    ORDERS_CHECK(s.advance_ticks(2 * second) && std::abs(dock.x - bot().position.x - 2.0 * worker_drive_mps) < 0.02);
    ORDERS_CHECK(bot().bot.battery_j < 12000.0 - 60.0 && s.worker_way_home_m() > 0.5);
    // Half way through, saved and loaded, nobody is at the wheel and it finds its own way back.
    {
        const auto j = s.save_json(); SimCore again;
        ORDERS_CHECK(again.load_json(j) && again.save_json() == j && !again.driven_worker() && again.bot_info(id).bot.state == "retracing");
        ORDERS_CHECK(again.advance_ticks(20 * second));
        const auto p = again.bot_info(id).position;
        ORDERS_CHECK(again.bot_info(id).bot.state == "docked" && p.x == dock.x && p.y == dock.y);
    }
    // It will not drive through anything.
    ORDERS_CHECK(!drive_to(2.737, -2.095, 0.2, 20) && !s.worker_drive_note().empty());
    const auto body = [&](const std::string& what) { return *s.body_center(what); };
    const auto r = body(rock);
    ORDERS_CHECK(!s.work_here_blocker().empty() && !s.work_here());
    ORDERS_CHECK(drive_to(2.6, -3.0, 0.1, 60) && drive_to(r.x, r.y - 0.9, 0.1, 90));
    drive_to(r.x, r.y, 0.0, 6);
    if (const auto why = s.work_here_blocker(); !why.empty()) { std::fprintf(stderr, "WORK HERE %s\n", why.c_str()); std::abort(); }
    ORDERS_CHECK(s.work_here() && !s.driven_worker() && bot().bot.outcrop_id == rock && bot().bot.working);
    {
        const auto j = s.save_json(); SimCore again;
        ORDERS_CHECK(again.load_json(j) && again.save_json() == j);
    }
    // From now on it knows the way: it drills, brings the rock home and goes back for more.
    const double had = s.bot_stock_kg(id);
    int trips = 0; std::string was;
    for (int i = 0; i < 4000 && trips < 2; ++i) {
        if (i % 400 == 399) refill(90000.0, bot().bot.battery_j);
        ORDERS_CHECK(s.advance_ticks(second));
        if (was == "unloading" && bot().bot.state != "unloading") ++trips;
        was = bot().bot.state;
    }
    if (trips < 2) std::fprintf(stderr, "%s: %s\n", bot().bot.state.c_str(), bot().bot.status.c_str());
    ORDERS_CHECK(trips == 2 && s.bot_stock_kg(id) > had + 0.9);
    // Let go far from anything and it drives back the way it came.
    ORDERS_CHECK(s.set_bot_working(id, false));
    for (int i = 0; i < 400 && bot().bot.state != "docked"; ++i) ORDERS_CHECK(s.advance_ticks(second));
    refill(90000.0, 12000.0);
    ORDERS_CHECK(s.take_wheel(id, -90.0) && drive_to(1.0, -5.0, 0.1, 60) && drive_to(4.0, -6.0, 0.1, 60));
    ORDERS_CHECK(s.let_go_wheel() && !s.let_go_wheel());
    for (int i = 0; i < 120 && bot().bot.state != "docked"; ++i) ORDERS_CHECK(s.advance_ticks(second));
    ORDERS_CHECK(bot().bot.state == "docked" && bot().position.x == dock.x && bot().position.y == dock.y);
    // It keeps enough in its battery to get home, whatever the driver wants.
    refill(90000.0, 1000.0);
    ORDERS_CHECK(s.take_wheel(id, -90.0));
    drive_to(2.86, -7.9, 0.05, 60);
    ORDERS_CHECK(s.worker_drive_note().starts_with("Its battery is only enough to get home") && s.let_go_wheel());
    for (int i = 0; i < 120 && bot().bot.state != "docked"; ++i) ORDERS_CHECK(s.advance_ticks(second));
    ORDERS_CHECK(bot().bot.state == "docked" && bot().bot.battery_j >= 0.0);
    std::puts("WORKER_DRIVE_PASS");
}

// The tender at the player's hands: driven to a rock it can work, it is told so by one key.
inline void check_tender_drive(const std::string& save, bool midway = false) {
    using everward::binding::SimCore;
    using namespace everward::simulation;
    constexpr std::int64_t second = SimulationClock::TicksPerSecond;
    SimCore s;
    ORDERS_CHECK(s.load_json(save) && s.tender() && s.tender()->state == "docked");
    if (s.tender()->working) s.recall_tender();
    const auto rocks = s.tender_rocks();
    ORDERS_CHECK(!rocks.empty());
    const auto route = s.tender_route(rocks[0]);
    const auto at = [&] { return *s.body_center(kFurnaceTenderId); };
    const auto dock = at();
    if (midway) {   // taken over on its way to another rock
        ORDERS_CHECK(rocks.size() > 1 && s.send_tender(rocks[1]));
        for (int i = 0; i < 90000 && std::hypot(at().x - dock.x, at().y - dock.y) < 3.0; ++i) ORDERS_CHECK(s.advance_ticks(second));
        ORDERS_CHECK(s.tender()->state == "to_rock");
        ORDERS_CHECK(s.take_wheel(kFurnaceTenderId, 0.0) && s.let_go_wheel());
    }
    ORDERS_CHECK(s.take_wheel(kFurnaceTenderId, 0.0) && !s.work_here_blocker().empty());
    const auto rock = *s.body_center(rocks[0]);
    int i = 0;
    bool past = false;
    for (; i < 20000 && s.worker_rock_here() != rocks[0]; ++i) {
        past = past || std::hypot(route.via.x - at().x, route.via.y - at().y) < 0.08;
        const auto to = past ? rock : route.via;
        const double off = std::remainder(std::atan2(to.y - at().y, to.x - at().x) * 180.0 / 3.14159265358979 - s.driven_worker()->heading_deg, 360.0);
        s.steer_worker(std::abs(off) < 20.0 ? 1 : 0, off > 3.0 ? 1 : off < -3.0 ? -1 : 0);
        ORDERS_CHECK(s.advance_ticks(second / 20));
    }
    if (const auto why = s.work_here_blocker(); !why.empty()) { std::fprintf(stderr, "TENDER HERE %s; %s\n", why.c_str(), s.worker_drive_note().c_str()); std::abort(); }
    ORDERS_CHECK(s.work_here() && !s.driven_worker() && s.tender()->working && s.tender()->outcrop_id == rocks[0] && s.tender()->state == "retracing");
    const auto j = s.save_json(); SimCore again;
    ORDERS_CHECK(again.load_json(j) && again.save_json() == j);
    for (i = 0; i < 2000 && s.tender()->state != "docked"; ++i) ORDERS_CHECK(s.advance_ticks(second));
    ORDERS_CHECK(s.tender()->state == "docked" && at().x == dock.x && at().y == dock.y);
    std::printf("TENDER_DRIVE_PASS %s\n", rocks[0].c_str());
}
