#include "everward/simulation/worker_team.hpp"
#include <cstdio>
#undef NDEBUG
#include <cassert>
#include <limits>
using namespace everward::simulation;
int main() {
    // want, in store, left in the rock, teammates on it
    using R = TeamRock;
    assert(team_next_rock({}).empty());
    assert(team_next_rock({R{"a", 0.0, 0.0, 9.0, 0}}).empty());                       // nobody asked for it
    assert(team_next_rock({R{"a", 5.0, 5.0, 9.0, 0}}).empty());                       // enough in store
    assert(team_next_rock({R{"a", 5.0, 1.0, 0.0, 0}}).empty());                       // the rock ran dry
    assert(team_next_rock({R{"a", 5.0, 4.0, 9.0, 0}, R{"b", 5.0, 1.0, 9.0, 0}}) == "b");   // furthest short, by share
    assert(team_next_rock({R{"a", 10.0, 5.0, 9.0, 0}, R{"b", 2.0, 0.5, 9.0, 0}}) == "b");
    assert(team_next_rock({R{"a", 5.0, 4.0, 9.0, 0}, R{"b", 5.0, 1.0, 9.0, 1}}) == "a");   // they spread out
    assert(team_next_rock({R{"b", 5.0, 1.0, 9.0, 1}}) == "b");                         // or share when it is all there is
    assert(team_next_rock({R{"b", 5.0, 0.0, 9.0, 0}, R{"a", 5.0, 0.0, 9.0, 0}}) == "a");   // a tie goes by name, whatever the order
    // Topping up waits until a whole load fits, so nobody drives for crumbs.
    assert(!team_wants(R{"a", 5.0, 4.6, 9.0, 0}, 1.0));
    assert(team_wants(R{"a", 5.0, 4.0, 9.0, 0}, 1.0));
    assert(team_wants(R{"a", 0.5, 0.0, 9.0, 0}, 1.0));   // a target under one load still gets its load
    assert(!team_wants(R{"a", 5.0, 0.0, 0.0, 0}, 1.0));

    // Until a rock has once been filled up, the last part load counts too.
    assert(team_wants(R{"a", 5.0, 4.6, 9.0, 0, true}, 1.0) && !team_wants(R{"a", 5.0, 5.0, 9.0, 0, true}, 1.0));

    WorkerTeam t;
    assert(worker_team_valid(t) && !t.working);
    t.want["crash-outcrop-a"] = 5.0; t.members.insert("crash-bot-01"); t.working = true;
    assert(worker_team_valid(t));
    auto bad = t; bad.want["x"] = -1.0; assert(!worker_team_valid(bad));
    bad = t; bad.want["x"] = std::numeric_limits<double>::quiet_NaN(); assert(!worker_team_valid(bad));
    bad = t; bad.routes["x"].push_back({std::vector<Vector3d>(team_route_points_max + 1)}); assert(!worker_team_valid(bad));
    bad = t; bad.routes["x"].push_back({}); assert(!worker_team_valid(bad));           // a route has at least its stop
    team_learn(t, "r", {{1, 1, 0}, {2, 2, 0}}); team_learn(t, "r", {{2.1, 2, 0}});     // the same stop, a straighter way
    assert(t.routes["r"].size() == 1 && t.routes["r"][0].way.size() == 1);
    team_learn(t, "r", {{3, 2, 0}}); assert(t.routes["r"].size() == 2 && worker_team_valid(t));
    std::puts("WORKER_TEAM_UNIT_OK");
}
