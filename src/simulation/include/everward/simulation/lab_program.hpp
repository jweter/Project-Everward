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
// In the order they are run: what leaves a sample whole comes first.
inline constexpr std::array<const char*, 7> lab_tests{"inspect", "electrical", "thermal", "bias_pulse", "tap_test", "burn", "crush"};
inline bool lab_test_known(const std::string& id) { return std::find(lab_tests.begin(), lab_tests.end(), id) != lab_tests.end(); }

struct LabProgram {
    bool working{false};
    std::vector<std::string> tests{};   // in the order of lab_tests
    std::vector<std::string> kept{};    // lots it leaves alone
    std::int64_t last_tick{};           // when the last test ended
    std::int64_t reports{};             // how many it has filed
    [[nodiscard]] bool wants(const std::string& id) const { return std::find(tests.begin(), tests.end(), id) != tests.end(); }
    [[nodiscard]] bool keeps(const std::string& lot) const { return std::find(kept.begin(), kept.end(), lot) != kept.end(); }
    [[nodiscard]] bool empty() const { return !working && tests.empty() && kept.empty() && reports == 0; }
};
}  // namespace everward::simulation
