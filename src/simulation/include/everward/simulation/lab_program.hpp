#pragma once
// Laboratory Mk I: the sample changer (docs/LABORATORY_MK1.md). Versioned gameplay balance (v1).
//
// A carousel beside the test fixture. The player writes a program once: which tests, and
// which samples to leave alone. It then runs the same tests the player could run by hand,
// under the same conditions and at the same cost, and the reports are filed as always.
#include <algorithm>
#include <array>
#include <cstdint>
#include <string>
#include <vector>

namespace everward::simulation {
inline constexpr const char* sample_changer_upgrade = "sample-changer";
inline constexpr std::int64_t lab_change_ticks = 20'000'000;  // 20 s to put the next sample in
inline constexpr double lab_change_j = 40.0;
inline constexpr double lab_reserve = 0.30;                   // share of the battery it leaves alone
inline constexpr double lab_cut_min_kg = 0.10;               // one test portion
inline constexpr double lab_station_reach_m = 6.0;           // the probe stands at the station while a sample is cut
// In the order they are run: what leaves a sample whole comes first.
inline constexpr std::array<const char*, 7> lab_tests{"inspect", "electrical", "thermal", "bias_pulse", "tap_test", "burn", "crush"};
inline bool lab_test_known(const std::string& id) { return std::find(lab_tests.begin(), lab_tests.end(), id) != lab_tests.end(); }

// One test on one sample that the player's active project is waiting for.
struct LabJob {
    std::string lot, test;
    bool operator==(const LabJob&) const = default;
};

struct LabProgram {
    bool working{false};
    std::vector<std::string> tests{};   // in the order of lab_tests
    std::vector<std::string> kept{};    // lots it leaves alone
    std::int64_t last_tick{};           // when the last test ended
    std::int64_t reports{};             // how many it has filed
    bool cut{false};                    // cut a sample from the cache when a rock still has a ticked test to do
    bool fetch{false};                  // and send the mining team for such a rock when there is none in store
    bool project{false};                // the active project's jobs go before the list above
    std::vector<LabJob> jobs{};         // what that project still needs, in the order it needs it
    std::vector<std::string> spare{};   // lots it needs whole: they never go in the press
    [[nodiscard]] bool spares(const std::string& lot) const { return project && std::find(spare.begin(), spare.end(), lot) != spare.end(); }
    [[nodiscard]] bool wants(const std::string& id) const { return std::find(tests.begin(), tests.end(), id) != tests.end(); }
    [[nodiscard]] bool keeps(const std::string& lot) const { return std::find(kept.begin(), kept.end(), lot) != kept.end(); }
    [[nodiscard]] bool empty() const { return !working && tests.empty() && kept.empty() && reports == 0 && !cut && !fetch && !project; }
};

// What the reports so far say about one rock, and what the program still wants to know.
struct LabRock {
    int done{}, left{};             // ticked tests with and without a report on any sample of it
    bool needs_sample{false};       // a test is left and no sample on board can answer it
    bool hard{false}, broke{false}; // at 750 N
    double resistance_ohm{-1.0};    // not measured yet
};
}  // namespace everward::simulation
