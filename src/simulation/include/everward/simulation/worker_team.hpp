#pragma once
// Worker Teams Mk I (docs/WORKER_TEAMS_MK1.md). Versioned gameplay balance (v1).
//
// A mining team shares one project: how much of each rock to hold in store. Each
// member with nothing to do takes the rock that is furthest short, away from its
// teammates when there is another, and moves on when a rock runs dry. A rock one of
// them has been to is known to them all.
#include "everward/simulation/types.hpp"
#include <cmath>
#include <map>
#include <set>
#include <string>
#include <vector>

namespace everward::simulation {
inline constexpr double team_want_max_kg = 100.0;
inline constexpr std::size_t team_route_points_max = 64;
inline constexpr std::size_t team_ways_max = 4;
inline constexpr double team_stop_apart_m = 0.20;   // nearer than this and it is the same stop

// The way from the cache to a rock: corners, and last the stop beside it.
struct TeamRoute { std::vector<Vector3d> way{}; };

struct WorkerTeam {
    bool working{false};
    std::set<std::string> members{};
    std::map<std::string, double> want{};       // rock -> kg to hold in the cache
    std::set<std::string> full{};               // rocks that were filled up and wait for a whole load to be missing
    std::map<std::string, std::vector<TeamRoute>> routes{};  // rock -> the ways to it, each to a stop of its own
};

struct TeamRock {
    std::string id;
    double want_kg{}, stock_kg{}, left_kg{};
    int mates{};         // teammates already on it
    bool filling{};      // it has not been full since it last ran a load short
};

// Worth a trip: it is being filled, or a whole load is missing, or the target is less than one load and none is there.
inline bool team_wants(const TeamRock& r, double load_kg) {
    if (r.want_kg <= 1e-9 || r.left_kg <= 1e-9) return false;
    const double missing = r.want_kg - r.stock_kg;
    return (r.filling && missing > 1e-6) || missing >= load_kg - 1e-9 || (r.want_kg < load_kg && r.stock_kg <= 1e-9);
}

inline std::string team_next_rock(const std::vector<TeamRock>& rocks) {
    const TeamRock* best = nullptr;
    const auto share = [](const TeamRock& r) { return r.stock_kg / r.want_kg; };
    for (const auto& r : rocks) {
        if (r.want_kg <= 1e-9 || r.left_kg <= 1e-9 || r.stock_kg >= r.want_kg - 1e-9) continue;
        if (!best) { best = &r; continue; }
        if (r.mates != best->mates) { if (r.mates < best->mates) best = &r; continue; }
        if (std::abs(share(r) - share(*best)) > 1e-9) { if (share(r) < share(*best)) best = &r; continue; }
        if (r.id < best->id) best = &r;
    }
    return best ? best->id : std::string{};
}

// A way that ends at a stop already known replaces it when it is shorter in corners.
inline void team_learn(WorkerTeam& t, const std::string& rock, const std::vector<Vector3d>& way) {
    if (way.empty() || way.size() > team_route_points_max) return;
    auto& ways = t.routes[rock];
    for (auto& r : ways) {
        if (std::hypot(r.way.back().x - way.back().x, r.way.back().y - way.back().y) >= team_stop_apart_m) continue;
        if (way.size() < r.way.size()) r.way = way;
        return;
    }
    if (ways.size() < team_ways_max) ways.push_back({way});
}

inline bool worker_team_empty(const WorkerTeam& t) { return !t.working && t.members.empty() && t.want.empty() && t.routes.empty(); }

inline bool worker_team_valid(const WorkerTeam& t) {
    for (const auto& id : t.members) if (id.empty()) return false;
    for (const auto& [id, kg] : t.want)
        if (id.empty() || !std::isfinite(kg) || kg < 0.0 || kg > team_want_max_kg) return false;
    for (const auto& id : t.full) if (!t.want.contains(id)) return false;
    for (const auto& [id, ways] : t.routes) {
        if (id.empty() || ways.empty() || ways.size() > team_ways_max) return false;
        for (const auto& r : ways) {
            if (r.way.empty() || r.way.size() > team_route_points_max) return false;
            for (const auto& p : r.way) if (!std::isfinite(p.x) || !std::isfinite(p.y) || !std::isfinite(p.z)) return false;
        }
    }
    return true;
}
}  // namespace everward::simulation
