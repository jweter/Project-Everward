#pragma once
// Teach and Send Mk I (docs/TEACH_AND_SEND_MK1.md). Two players, two games, a probe
// each. This is what one game remembers of the other: what it was taught, what it
// was given, and what it sent that has not been taken in yet.
//
// A lesson is knowledge, not a part: it says which rock is hard, insulating or
// clear, so the pupil may build without repeating the tests. Both games hold the
// same world, so a lesson that is not true of it is refused, over the wire and in
// a save. Mass is followed too: what arrives is written down, and every mass check
// of a save counts it beside what the pupil's own outcrops gave up.
#include <algorithm>
#include <array>
#include <map>
#include <set>
#include <string>
#include <vector>

namespace everward::simulation {
inline constexpr double parcel_min_kg = 0.1;
inline constexpr double parcel_max_kg = 200.0;
inline constexpr std::size_t parcel_most_waiting = 16;
inline constexpr std::size_t parcel_ids_kept = 512;
inline constexpr std::size_t neighbour_most_rocks = 64;
// Better Together Mk I (docs/BETTER_TOGETHER_MK1.md). Beside each other, and studying together.
inline constexpr char parcel_charge[] = "charge";          // battery charge; its "kilograms" are kilojoules
inline constexpr char parcel_dock_iron[] = "dock:iron";    // out of the dock's stores, into the other's
inline constexpr char parcel_dock_gas[] = "dock:gas";
inline constexpr double charge_keep_kj = 5.0;              // what the giver always keeps
inline constexpr double together_study_pace = 1.5;         // two control centers on the same questions
inline constexpr double taught_study_pace = 4.0;           // the other one has already worked this step out
inline bool parcel_dock(const std::string& key) { return key == parcel_dock_iron || key == parcel_dock_gas; }

// Everything the fabricator makes that one player can teach another.
inline constexpr std::array<const char*, 12> lesson_recipes{
    "hard-faced-bit", "cache-wall", "insulated-lead", "wide-tray", "track-rollers", "scan-mirror",
    "fine-scan", "strong-press", "reaction-cell", "recycler", "sample-changer", "starboard-arm"};
inline bool lesson_known(const std::string& recipe) {
    return std::any_of(lesson_recipes.begin(), lesson_recipes.end(), [&](const char* id) { return recipe == id; });
}

using RockProofs = std::map<std::string, std::set<std::string>>;  // outcrop -> "hard", "insulator", "clear"

// Letters, digits and dashes, so that an id from the other computer is safe to keep and to show.
inline bool parcel_name_valid(const std::string& id) {
    return id.size() >= 8 && id.size() <= 64 && std::all_of(id.begin(), id.end(), [](char c) {
        return (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '-'; });
}

struct Parcel {
    std::string id{};
    std::string to{};       // the player it is meant for
    std::string key{};      // "bulk:<outcrop>" or the hull metal
    double kg{};
    bool refused{false};    // on its way back, waiting for room
    bool told{false};       // the other game may have heard of it, so only its answer settles it
    bool operator==(const Parcel&) const = default;
};
struct Neighbour {
    std::set<std::string> taught{};
    RockProofs proofs{};
    std::map<std::string, double> received_kg{};
    std::vector<std::string> taken{};   // parcels already unpacked, oldest first
    std::vector<Parcel> outbox{};
    double lent_s{};                    // study time that the other player saved this one
    [[nodiscard]] bool empty() const {
        return taught.empty() && proofs.empty() && received_kg.empty() && taken.empty() && outbox.empty() && lent_s <= 0.0;
    }
    [[nodiscard]] bool knows(const std::string& rock, const std::string& proof) const {
        const auto it = proofs.find(rock);
        return it != proofs.end() && it->second.contains(proof);
    }
    [[nodiscard]] double given_kg(const std::string& key) const {
        const auto it = received_kg.find(key);
        return it == received_kg.end() ? 0.0 : it->second;
    }
    // Sent, and not yet taken in: it is in neither cache, but still this game's.
    [[nodiscard]] double away_kg(const std::string& key) const {
        double kg = 0.0;
        for (const auto& p : outbox) if (p.key == key) kg += p.kg;
        return kg;
    }
    bool operator==(const Neighbour&) const = default;
};
}  // namespace everward::simulation
