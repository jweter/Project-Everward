// Worker Orders Mk I (docs/WORKER_ORDERS_MK1.md): what a standing order means.
#include "everward/simulation/worker_orders.hpp"
#include <cassert>
#include <cmath>
#include <cstdio>
#include <limits>
using namespace everward::simulation;
int main() {
    // A worker nobody has given orders to does what it always did.
    const WorkerOrders none{};
    assert(worker_orders_default(none) && worker_orders_valid(none));
    assert(!worker_order_met(none, 1e6) && none.probe_reserve_j == worker_probe_reserve_min_j);
    // "Keep 6 kg": it fetches until there are 6, however close it starts.
    WorkerOrders keep{}; keep.keep_kg = 6.0;
    assert(!worker_orders_default(keep) && worker_orders_valid(keep));
    assert(!worker_order_met(keep, 5.99) && worker_order_met(keep, 6.0) && worker_order_met(keep, 7.0));
    assert(!worker_order_rest(keep, 5.5, 1.0) && worker_order_rest(keep, 6.0, 1.0) && keep.resting);
    // Then it rests until a whole load fits again, so one shaving taken from the pile does not send it out.
    assert(worker_orders_valid(keep) && worker_order_rest(keep, 5.5, 1.0) && !worker_order_rest(keep, 5.0, 1.0) && !keep.resting);
    assert(!worker_order_rest(keep, 5.5, 1.0));
    WorkerOrders any{}; assert(!worker_order_rest(any, 1e6, 1.0) && worker_orders_default(any));
    // A pile smaller than a load still gets filled again once it is gone.
    WorkerOrders small{}; small.keep_kg = 0.5;
    assert(!worker_order_rest(small, 0.0, 1.5) && worker_order_rest(small, 0.5, 1.5) && worker_order_rest(small, 0.1, 1.5) && !worker_order_rest(small, 0.0, 1.5));
    // Nonsense is refused.
    WorkerOrders bad{}; bad.keep_kg = -1.0; assert(!worker_orders_valid(bad));
    bad = {}; bad.keep_kg = std::numeric_limits<double>::quiet_NaN(); assert(!worker_orders_valid(bad));
    bad = {}; bad.keep_kg = worker_order_max_kg + 1.0; assert(!worker_orders_valid(bad));
    bad = {}; bad.probe_reserve_j = worker_probe_reserve_min_j - 1.0; assert(!worker_orders_valid(bad));
    bad = {}; bad.probe_reserve_j = worker_probe_reserve_max_j + 1.0; assert(!worker_orders_valid(bad));
    // "Then stop" needs an amount to stop at.
    bad = {}; bad.stop_when_met = true; assert(!worker_orders_valid(bad));
    keep.stop_when_met = true; assert(worker_orders_valid(keep));
    // Told to stop once it is met, it never rests: it is done or it goes on.
    assert(!worker_order_rest(keep, 5.99, 1.0) && worker_order_rest(keep, 6.0, 1.0) && !keep.resting);
    bad = {}; bad.resting = true; assert(!worker_orders_valid(bad));
    std::puts("WORKER_ORDERS_UNIT_OK");
}
