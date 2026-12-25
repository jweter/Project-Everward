#pragma once
// Worker Orders Mk I (docs/WORKER_ORDERS_MK1.md). Versioned gameplay balance (v1).
//
// Standing orders the player gives one worker: how much to keep in store,
// whether to stop for good once that is met, and how much of the probe's
// battery to leave alone. A worker with default orders behaves as it always did.
#include <cmath>

namespace everward::simulation {
inline constexpr double worker_order_max_kg = 100.0;
inline constexpr double worker_probe_reserve_min_j = 20000.0;   // no worker ever takes the probe below this
inline constexpr double worker_probe_reserve_max_j = 80000.0;

struct WorkerOrders {
    double keep_kg{0.0};             // stock to keep, 0 = as much as fits
    bool stop_when_met{false};       // stop for good, instead of topping up later
    double probe_reserve_j{worker_probe_reserve_min_j};
    bool resting{false};             // met once, and waiting until a whole load fits again
    friend bool operator==(const WorkerOrders&, const WorkerOrders&) = default;
};
inline bool worker_orders_default(const WorkerOrders& o) { return o == WorkerOrders{}; }
inline bool worker_orders_valid(const WorkerOrders& o) {
    return std::isfinite(o.keep_kg) && o.keep_kg >= 0.0 && o.keep_kg <= worker_order_max_kg &&
        (o.keep_kg > 0.0 || !o.stop_when_met) && (!o.resting || (o.keep_kg > 0.0 && !o.stop_when_met)) &&
        o.probe_reserve_j >= worker_probe_reserve_min_j && o.probe_reserve_j <= worker_probe_reserve_max_j;
}
// The store holds what was asked for.
inline bool worker_order_met(const WorkerOrders& o, double stock_kg) {
    return o.keep_kg > 0.0 && stock_kg >= o.keep_kg - 1e-9;
}
// The stock at which a resting worker goes out again.
inline double worker_order_again_kg(const WorkerOrders& o, double load_kg) { return std::fmax(0.0, o.keep_kg - load_kg); }
// Asked at the dock: should it stay there? It fetches until the order is met,
// then rests until a whole load fits under the line.
inline bool worker_order_rest(WorkerOrders& o, double stock_kg, double load_kg) {
    if (worker_order_met(o, stock_kg)) { o.resting = !o.stop_when_met; return true; }
    if (o.resting && stock_kg <= worker_order_again_kg(o, load_kg) + 1e-9) o.resting = false;
    return o.resting;
}
}  // namespace everward::simulation
