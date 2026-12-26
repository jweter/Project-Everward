#pragma once
// Recycler Mk I (docs/RECYCLER_MK1.md). Versioned gameplay balance (v1).
//
// A jaw crusher on the fabricator. It takes what the laboratory and the workshop
// leave behind, one lot at a time, and returns it to the cache as building rock.
// Mass is followed all the way: every lot taken stays on record with its weight,
// and what comes back never exceeds the share that is not lost as dust.
#include "everward/simulation/electrochemical_cell.hpp"
#include <algorithm>
#include <cstdint>
#include <string>
#include <string_view>
#include <vector>

namespace everward::simulation {
inline constexpr const char* recycler_upgrade = "recycler";
inline constexpr const char* reclaimed_rock_key = "bulk:reclaimed";
inline constexpr double recycler_power_w = 40.0;
inline constexpr double recycler_j_per_kg = 10000.0;
inline constexpr double recycler_min_j = 400.0;
inline constexpr double recycler_yield = 0.90;       // the rest is dust too fine to hold
inline constexpr double recycler_reserve = 0.30;     // share of the battery it leaves alone
inline constexpr double recycler_reach_m = 8.0;
inline constexpr double recycler_max_lot_kg = 1.0;

struct RecycledLot { std::string lot; double kg{}; std::int64_t tick{}; };
struct Recycler {
    bool automatic{false};              // takes waste by itself as it appears
    std::vector<std::string> queue{};   // lots the player chose, first in, first out
    std::string lot{};                  // the one in the jaws; still counted as stock until it is done
    double done_j{};
    std::vector<RecycledLot> taken{};
    [[nodiscard]] double taken_kg() const { double kg = 0.0; for (const auto& t : taken) kg += t.kg; return kg; }
    [[nodiscard]] bool empty() const { return !automatic && queue.empty() && lot.empty() && taken.empty(); }
};
inline double recycler_need_j(double kg) { return std::max(recycler_min_j, recycler_j_per_kg * kg); }

// The made lots it can take. "" for anything else; whole and part-used specimens are judged by their receipt.
inline std::string recycle_kind(std::string_view lot) {
    struct Kind { std::string_view prefix; const char* name; };
    constexpr Kind kinds[] = {
        {"campaign-residue:", "refining residue"}, {"campaign-lens-scrap:", "lens scrap"},
        {"campaign-thruster-scrap:", "thruster scrap"}, {"campaign-cell:", "test cell"},
        {"campaign-electrical:", "electrical part"}, {"campaign-cast:", "casting"},
        {"campaign-fragments:", "fragments"}, {"campaign-sieve-fine:", "fine grains"},
        {"campaign-sieve-coarse:", "coarse grains"}, {"campaign-coupon-fine:", "test coupon"},
        {"campaign-coupon-coarse:", "test coupon"}};
    for (const auto& k : kinds) if (lot.starts_with(k.prefix)) return k.name;
    return {};
}
// The specimen a made lot came from.
inline std::string recycle_root(const std::string& lot) {
    const auto at = recycle_kind(lot).empty() ? std::string::npos : lot.find(':');
    return at == std::string::npos ? lot : lot.substr(at + 1);
}
// Spent for good: tested to the end without qualifying, or measured outside the limits already.
inline bool cell_failed(const ExperimentalCell& c) {
    return !c.module_tick && ((c.thermal_tested && !cell_candidate_qualified_v1(c)) ||
        (c.measured_tick && (c.open_circuit_v < cell_min_ocv_v || c.internal_resistance_ohm > cell_max_resistance_ohm)));
}
}  // namespace everward::simulation
