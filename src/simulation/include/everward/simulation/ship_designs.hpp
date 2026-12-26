#pragma once
// Version names (docs/FAR_FAMILY_MK1.md). A probe has a name of its own, and it is built to a
// design, which has another. The wreck the player woke in is version 1 and is not in the list;
// the first design is version 2, and no number is used twice. Every design remembers the version
// it came from, so together they are a family tree. Several probes may share one.
#include <algorithm>
#include <array>
#include <cstddef>
#include <string>
#include <string_view>
#include <vector>

namespace everward::simulation {
struct ShipDesign {
    std::string name;                // may be empty: a game from before designs had names
    std::string better;              // what it does better than the wreck did
    int from{1};                     // the version its maker was
};
inline constexpr std::size_t designs_most = 64;
inline constexpr int first_design = 2;
inline int design_number(std::size_t index) { return static_cast<int>(index) + first_design; }
inline const ShipDesign* design_of(const std::vector<ShipDesign>& all, int version) {
    return version >= first_design && version < design_number(all.size()) ? &all[static_cast<std::size_t>(version - first_design)] : nullptr;
}
// The version with that name, or 0.
inline int design_named(const std::vector<ShipDesign>& all, std::string_view name) {
    for (std::size_t i = 0; i < all.size(); ++i) if (!name.empty() && all[i].name == name) return design_number(i);
    return 0;
}
// A name for the next design that fits what it does better. Never one that is taken.
inline std::string design_suggestion(const std::vector<ShipDesign>& all, std::string_view better) {
    using Names = std::array<std::string_view, 5>;
    static constexpr Names far{{"Far Horizon", "Long Stride", "Swift", "Open Road", "Outbound"}}, keen{{"Clear Sight", "Night Eye", "Lantern", "Watcher", "Ember Glass"}},
        broad{{"Broad Back", "Granary", "Mason", "Deep Hold", "Carrier"}};
    const auto& names = better == "engine" ? far : better == "eye" ? keen : broad;
    for (const auto n : names) if (design_named(all, n) == 0) return std::string(n);
    for (int k = 2;; ++k) {
        const std::string n = std::string(names[0]) + " " + std::to_string(k);
        if (design_named(all, n) == 0) return n;
    }
}
// Lays a new design down, or finds the one that is built again. 0: that name is another design's.
inline int design_for(std::vector<ShipDesign>& all, std::string_view name, std::string_view better, int from) {
    if (const int had = design_named(all, name)) return design_of(all, had)->better == better ? had : 0;
    if (all.size() >= designs_most) return 0;
    all.push_back({std::string(name), std::string(better), from});
    return design_number(all.size() - 1);
}
}  // namespace everward::simulation
