#pragma once
// Peoples of the universe (docs/expansion/CIVILIZATIONS.md). One plain record for each, so that
// what one built, how it counts and how it moves all follow from the same few facts. A later
// generator fills the same record from a seed. Names are working names until the owner keeps them.
//
// What nobody has decided stays empty here, and the game must not fill it in: how the Veyrith
// have children, and why the two went to war.
#include <array>
#include <cstddef>
#include <set>
#include <string_view>

namespace everward::simulation {
struct Species {
    std::string_view id;              // stable: saves and seeds may hold it
    std::string_view name, world;     // working names, of the people and where they come from
    int arms, legs;                   // legs 0: they float, and hold on with their arms
    int count_base;                   // they count by what they have
    std::string_view hull;            // "grown" or "set": one body that heals, or parts that never touch
    std::string_view signal;          // how they speak: "knock" through the body, "light"
    std::string_view children;        // how there come to be more of them; empty while nobody has decided
    std::string_view ship;            // the first line of ships the player meets
};
inline constexpr std::array<Species, 2> species_v1{{
    {"veyrith", "Veyrith", "Veyra", 3, 3, 3, "grown", "knock", "", "Chimera"},
    {"aethren", "Aethren", "Aetheris", 4, 0, 4, "set", "light", "resonant-genesis", "Lumen Ark"}}};

// A record a civilization can be built on: known words, and a way to count and to speak that fits the body.
inline bool species_sound(const Species& s) {
    const bool named = !s.id.empty() && !s.name.empty() && !s.world.empty() && !s.ship.empty();
    return named && s.arms >= 0 && s.legs >= 0 && s.arms + s.legs > 0 && s.count_base >= 2
        && (s.count_base == s.arms || s.count_base == s.legs) && (s.hull == "grown" || s.hull == "set") && (s.signal == "knock" || s.signal == "light");
}
template <class List> bool species_list_sound(const List& list) {
    std::set<std::string_view> ids;
    for (const auto& s : list) if (!species_sound(s) || !ids.insert(s.id).second) return false;
    return true;
}
}  // namespace everward::simulation
