#pragma once

// Deterministic, engine-independent coarse astronomical catalog (GAL/SCI).
// This is a new, explicitly versioned catalog namespace, NOT a replacement
// for generated_region.hpp's already-persisted local region algorithm or
// the offline Python prototype's independently pinned reference outputs.
// No coordinates here are flight/terrain coordinates. Do not expose hidden
// generated truth to Godot or mutate existing campaign saves through this API.
#include "everward/simulation/generated_region.hpp"

#include <algorithm>
#include <array>
#include <cstdint>
#include <optional>
#include <stdexcept>
#include <string>
#include <vector>

namespace everward::simulation::astronomy {

inline constexpr int catalog_version = 1;
inline constexpr unsigned max_systems_per_sector = 16;
inline constexpr unsigned max_planets_per_system = 10;

struct Coordinate {
    std::int64_t x{}, y{}, z{};
    bool operator==(const Coordinate&) const = default;
};

// The full path, rather than the compact mixing seed, is the identity.
struct Address {
    std::int64_t universe_seed{};
    int version{catalog_version};
    Coordinate galaxy{};
    bool operator==(const Address&) const = default;
};

struct SectorAddress {
    Address parent{};
    Coordinate cell{};
    bool operator==(const SectorAddress&) const = default;
};

struct SystemAddress {
    SectorAddress parent{};
    unsigned slot{};
    bool operator==(const SystemAddress&) const = default;
};

enum class Morphology { spiral, elliptical, irregular };
enum class SpectralClass { M, K, G, F, A, B, O };
enum class PlanetKind { rocky, icy, dwarf, ice_giant, gas_giant };

struct Galaxy {
    Address address{};
    std::string id;
    Morphology morphology{};
    unsigned radius_cells{}, half_height_cells{};
    unsigned characteristic_age_myr{}, metallicity_permille_solar{};
    bool operator==(const Galaxy&) const = default;
};

struct Sector {
    SectorAddress address{};
    std::string id;
    bool inside_galaxy{};
    unsigned system_count{}; // resolved catalog entries, not total stellar population
    bool operator==(const Sector&) const = default;
};

struct Star {
    std::string id;
    SpectralClass spectral_class{};
    unsigned mass_milli_solar{}, radius_milli_solar{}, temperature_k{};
    std::uint64_t luminosity_milli_solar{};
    bool operator==(const Star&) const = default;
};

struct BulkComposition {
    // Illustrative bulk class fractions, not deposit stocks or scan results.
    unsigned rock_metal_bp{}, water_bearing_bp{}, other_volatiles_bp{}, hydrogen_helium_bp{};
    [[nodiscard]] unsigned total_bp() const noexcept {
        return rock_metal_bp + water_bearing_bp + other_volatiles_bp + hydrogen_helium_bp;
    }
    bool operator==(const BulkComposition&) const = default;
};

struct Planet {
    std::string id;
    PlanetKind kind{};
    unsigned ordinal{}; // inner to outer, zero based
    std::uint64_t orbit_milli_au{};
    unsigned mass_milli_earth{}, radius_km{}, equilibrium_proxy_k{};
    BulkComposition composition{};
    bool operator==(const Planet&) const = default;
};

struct System {
    SystemAddress address{};
    std::string id;
    Star star{};
    std::vector<Planet> planets;
    bool operator==(const System&) const = default;
};

namespace catalog_detail {

inline void require_version(int version) {
    if (version != catalog_version) {
        throw std::invalid_argument("unsupported astronomical catalog version");
    }
}

[[nodiscard]] inline std::string coordinates(const Coordinate& c) {
    return std::to_string(c.x) + ":" + std::to_string(c.y) + ":" + std::to_string(c.z);
}

// Reuse the existing portable SplitMix64 primitive, with separate domain tags.
// For signed coordinates, conversion to uint64_t is specified modulo 2^64.
// Hash collisions can affect random draws, never the canonical address/ID.
inline void absorb(std::uint64_t& state, std::uint64_t word) noexcept {
    state ^= word;
    state = detail::splitmix64_next(state);
}
inline void absorb(std::uint64_t& state, const Coordinate& c) noexcept {
    absorb(state, static_cast<std::uint64_t>(c.x));
    absorb(state, static_cast<std::uint64_t>(c.y));
    absorb(state, static_cast<std::uint64_t>(c.z));
}

[[nodiscard]] inline std::uint64_t key(const Address& a, std::uint64_t domain) {
    require_version(a.version);
    auto state = static_cast<std::uint64_t>(a.universe_seed);
    absorb(state, 0x4556434154414C31ULL); // EVCATAL1, distinct from v1 local regions
    absorb(state, static_cast<std::uint64_t>(a.version));
    absorb(state, a.galaxy);
    absorb(state, domain);
    return state;
}
[[nodiscard]] inline std::uint64_t key(const SectorAddress& a, std::uint64_t domain) {
    auto state = key(a.parent, 0x534543544F520001ULL);
    absorb(state, a.cell);
    absorb(state, domain);
    return state;
}
[[nodiscard]] inline std::uint64_t key(const SystemAddress& a, std::uint64_t domain) {
    auto state = key(a.parent, 0x53595354454D0001ULL);
    absorb(state, a.slot);
    absorb(state, domain);
    return state;
}

// Every bound is a small compile-time-controlled positive interval. Use
// modulo sampling with fixed semantics, not implementation-defined RNGs.
[[nodiscard]] inline unsigned draw(std::uint64_t& stream, unsigned low, unsigned high) noexcept {
    return low + static_cast<unsigned>(detail::splitmix64_next(stream) % (std::uint64_t{high} - low + 1));
}

[[nodiscard]] inline std::uint64_t isqrt(std::uint64_t x) noexcept {
    // Binary restoring integer square root, independent of floating point.
    std::uint64_t root = 0, bit = std::uint64_t{1} << 62;
    while (bit > x) bit >>= 2;
    while (bit != 0) {
        if (x >= root + bit) {
            x -= root + bit;
            root = (root >> 1) + bit;
        } else {
            root >>= 1;
        }
        bit >>= 2;
    }
    return root;
}

[[nodiscard]] inline unsigned interpolate(unsigned low, unsigned high, unsigned permille) noexcept {
    return low + static_cast<unsigned>(std::uint64_t{high - low} * permille / 1000);
}

struct StarRange {
    SpectralClass type;
    unsigned weight, mass_low, mass_high, radius_low, radius_high, temp_low, temp_high;
};
// Coarse class envelopes informed by the existing offline reference. Correlate
// the mass/radius/temperature draw within each envelope and calculate a
// Stefan-Boltzmann luminosity proxy, rather than three unrelated random values.
inline constexpr std::array<StarRange, 7> star_ranges{{
    {SpectralClass::M, 7200, 80, 500, 110, 600, 2500, 3900},
    {SpectralClass::K, 1200, 600, 900, 650, 950, 3900, 5200},
    {SpectralClass::G, 750, 900, 1100, 900, 1150, 5200, 6000},
    {SpectralClass::F, 450, 1100, 1500, 1150, 1600, 6000, 7500},
    {SpectralClass::A, 250, 1500, 2400, 1400, 2500, 7500, 10000},
    {SpectralClass::B, 120, 2400, 16000, 2000, 7000, 10000, 30000},
    {SpectralClass::O, 30, 16000, 60000, 6000, 20000, 30000, 45000},
}};

[[nodiscard]] inline std::uint64_t luminosity(unsigned radius_milli, unsigned temperature_k) noexcept {
    // Valid for the bounded envelopes above (max radius 20000 millisol,
    // temperature 45000 K), fixed point; assumes a main-sequence-like proxy.
    const std::uint64_t t = std::uint64_t{temperature_k} * 1000 / 5772;
    const auto t2 = t * t / 1000;
    const auto t4 = t2 * t2 / 1000;
    return std::max<std::uint64_t>(1, std::uint64_t{radius_milli} * radius_milli * t4 / 1000000);
}

[[nodiscard]] inline Star star_for(const SystemAddress& address, const std::string& id) {
    auto stream = key(address, 0x535441520001ULL);
    auto pick = draw(stream, 0, 9999);
    for (const auto& range : star_ranges) {
        if (pick < range.weight) {
            const auto p = draw(stream, 0, 1000);
            const auto mass = interpolate(range.mass_low, range.mass_high, p);
            const auto radius = interpolate(range.radius_low, range.radius_high, p);
            const auto temperature = interpolate(range.temp_low, range.temp_high, p);
            return {id + "/star", range.type, mass, radius, temperature, luminosity(radius, temperature)};
        }
        pick -= range.weight;
    }
    throw std::logic_error("invalid star class weight table");
}

[[nodiscard]] inline unsigned equilibrium(std::uint64_t lum, std::uint64_t axis) noexcept {
    // No atmosphere/albedo/rotational climate is modeled by this proxy.
    // With v1 generated ranges, lum*1e9 and axis*1000 fit uint64_t.
    const auto fourth_root = isqrt(isqrt(lum * 1000000000ULL));
    const auto distance_root = std::max<std::uint64_t>(1, isqrt(axis * 1000));
    return static_cast<unsigned>(std::max<std::uint64_t>(3, 278 * fourth_root / distance_root));
}

[[nodiscard]] inline PlanetKind kind_for(unsigned temperature, unsigned roll) noexcept {
    if (temperature < 180) {
        if (roll < 30) return PlanetKind::icy;
        if (roll < 55) return PlanetKind::ice_giant;
        if (roll < 67) return PlanetKind::gas_giant;
        return roll < 86 ? PlanetKind::rocky : PlanetKind::dwarf;
    }
    if (roll < 18) return PlanetKind::dwarf;
    if (roll < 34) return PlanetKind::gas_giant;
    return PlanetKind::rocky;
}

struct PlanetRange { unsigned min_mass, max_mass, min_radius, max_radius; };
[[nodiscard]] inline PlanetRange range_for(PlanetKind kind) noexcept {
    switch (kind) {
        case PlanetKind::rocky: return {300, 8000, 4000, 11500};
        case PlanetKind::icy: return {200, 5000, 3000, 13000};
        case PlanetKind::dwarf: return {1, 100, 350, 2500};
        case PlanetKind::ice_giant: return {8000, 45000, 17000, 35000};
        case PlanetKind::gas_giant: return {30000, 420000, 35000, 90000};
    }
    return {1, 1, 1, 1};
}

[[nodiscard]] inline BulkComposition composition_for(PlanetKind kind, unsigned temperature, std::uint64_t& stream) noexcept {
    unsigned rock = 0, water = 0, volatiles = 0;
    switch (kind) {
        case PlanetKind::rocky:
        case PlanetKind::dwarf:
            water = temperature < 180 ? draw(stream, 0, 2200) : draw(stream, 0, 400);
            volatiles = draw(stream, 0, 700);
            rock = 10000 - water - volatiles;
            break;
        case PlanetKind::icy:
            water = draw(stream, 2400, 6500);
            volatiles = draw(stream, 0, 1200);
            rock = 10000 - water - volatiles;
            break;
        case PlanetKind::ice_giant:
            rock = draw(stream, 1000, 2500);
            water = draw(stream, 2500, 4200);
            volatiles = draw(stream, 800, 1500);
            break;
        case PlanetKind::gas_giant:
            rock = draw(stream, 100, 1300);
            water = draw(stream, 0, 500);
            volatiles = draw(stream, 0, 500);
            break;
    }
    return {rock, water, volatiles, 10000 - rock - water - volatiles};
}

} // namespace catalog_detail

[[nodiscard]] inline std::string galaxy_id(const Address& a) {
    catalog_detail::require_version(a.version);
    return "catalog:v" + std::to_string(a.version) + "/seed:" + std::to_string(a.universe_seed) +
        "/galaxy:" + catalog_detail::coordinates(a.galaxy);
}
[[nodiscard]] inline std::string sector_id(const SectorAddress& a) {
    return galaxy_id(a.parent) + "/sector:" + catalog_detail::coordinates(a.cell);
}
[[nodiscard]] inline std::string system_id(const SystemAddress& a) {
    return sector_id(a.parent) + "/system:" + std::to_string(a.slot);
}

[[nodiscard]] inline Galaxy generate_galaxy(const Address& address) {
    auto stream = catalog_detail::key(address, 0x47414C4158590001ULL);
    using catalog_detail::draw;
    const auto roll = draw(stream, 0, 99);
    const auto morphology = roll < 55 ? Morphology::spiral : roll < 85 ? Morphology::elliptical : Morphology::irregular;
    const auto radius = morphology == Morphology::irregular ? draw(stream, 12, 80) : draw(stream, 64, 512);
    const auto height = morphology == Morphology::spiral ? std::max(2u, radius / 12) :
        morphology == Morphology::elliptical ? std::max(2u, radius * 2 / 3) : std::max(2u, radius / 3);
    const auto age = morphology == Morphology::elliptical ? draw(stream, 6500, 12500) : draw(stream, 1500, 11500);
    return {address, galaxy_id(address), morphology, radius, height, age, draw(stream, 100, 2000)};
}

// A query materializes only this sector and its bounded resolved entry
// count. Catalog cells are logical indices, not an asserted physical scale.
[[nodiscard]] inline Sector generate_sector(const SectorAddress& address) {
    const auto galaxy = generate_galaxy(address.parent);
    const std::int64_t r = galaxy.radius_cells, h = galaxy.half_height_cells;
    const auto& c = address.cell;
    const auto id = sector_id(address);
    // Check signed range *before* squaring: INT64_MIN is handled safely.
    if (c.x < -r || c.x > r || c.y < -r || c.y > r || c.z < -h || c.z > h) {
        return {address, id, false, 0};
    }
    const auto rr = r*r, hh = h*h;
    const auto normalized = (c.x*c.x + c.y*c.y)*hh + c.z*c.z*rr;
    if (normalized > rr*hh) return {address, id, false, 0};
    auto stream = catalog_detail::key(address, 0x4F43435550414E31ULL);
    const auto capacity = 1u + static_cast<unsigned>((max_systems_per_sector - 1) * (rr*hh - normalized) / (rr*hh));
    // The center has a useful resolved target; other sectors can be empty.
    const bool center = c.x == 0 && c.y == 0 && c.z == 0;
    const auto count = catalog_detail::draw(stream, center ? 1u : 0u, capacity);
    return {address, id, true, count};
}

[[nodiscard]] inline std::optional<System> generate_system(const SystemAddress& address) {
    const auto sector = generate_sector(address.parent);
    if (address.slot >= sector.system_count) return std::nullopt;
    using namespace catalog_detail;
    const auto id = system_id(address);
    System system{address, id, star_for(address, id), {}};
    auto orbits = key(address, 0x4F52424954530001ULL);
    const auto count = draw(orbits, 0, max_planets_per_system);
    system.planets.reserve(count);
    // Stellar radius in milli-AU (rounded upward), with a conservative
    // minimum orbital separation. Actual dynamics/stability remain future work.
    const std::uint64_t stellar_milli_au = (std::uint64_t{system.star.radius_milli_solar} * 465 + 99999) / 100000;
    std::uint64_t axis = std::max<std::uint64_t>(120, 3 * stellar_milli_au) + draw(orbits, 0, 330);
    for (unsigned i = 0; i < count; ++i) {
        if (i != 0) axis += std::max<std::uint64_t>(120, axis / 3) + draw(orbits, 0, 300);
        // Independent domain per planet: composition/etc. never change orbits.
        auto body = key(address, 0x504C414E45540001ULL);
        absorb(body, i);
        const auto temp = equilibrium(system.star.luminosity_milli_solar, axis);
        const auto kind = kind_for(temp, draw(body, 0, 99));
        const auto range = range_for(kind);
        const auto p = draw(body, 0, 1000);
        system.planets.push_back({id + "/planet:" + std::to_string(i), kind, i, axis,
            interpolate(range.min_mass, range.max_mass, p), interpolate(range.min_radius, range.max_radius, p),
            temp, composition_for(kind, temp, body)});
    }
    return system;
}

} // namespace everward::simulation::astronomy
