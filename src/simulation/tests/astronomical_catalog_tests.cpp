#include "everward/simulation/astronomical_catalog.hpp"

#include <algorithm>
#include <array>
#include <chrono>
#undef NDEBUG
#include <cassert>
#include <cstdio>
#include <limits>
#include <set>
#include <stdexcept>
#include <string>
#include <string_view>

namespace astro = everward::simulation::astronomy;

namespace {

// A test-only canonical fingerprint; full paths (not hashes) are the runtime
// identity. Include every record field in an explicitly versioned order.
// Fixed ASCII separators plus decimal integer serialization are portable.
struct Fingerprint {
    std::uint64_t value{14695981039346656037ULL};
    void field(std::string_view s) {
        for (auto c : s) { value ^= static_cast<unsigned char>(c); value *= 1099511628211ULL; }
        value ^= 0; value *= 1099511628211ULL;
    }
    template<class T> void number(T n) { field(std::to_string(n)); }
};
void fingerprint(Fingerprint& f, const astro::Galaxy& g) {
    f.field(g.id); f.number(static_cast<int>(g.morphology)); f.number(g.radius_cells);
    f.number(g.half_height_cells); f.number(g.characteristic_age_myr); f.number(g.metallicity_permille_solar);
}
void fingerprint(Fingerprint& f, const astro::Sector& s) {
    f.field(s.id); f.number(s.inside_galaxy); f.number(s.system_count);
}
void fingerprint(Fingerprint& f, const astro::System& s) {
    f.field(s.id); f.field(s.star.id); f.number(static_cast<int>(s.star.spectral_class));
    f.number(s.star.mass_milli_solar); f.number(s.star.radius_milli_solar);
    f.number(s.star.temperature_k); f.number(s.star.luminosity_milli_solar);
    f.number(s.planets.size());
    for (const auto& p : s.planets) {
        f.field(p.id); f.number(static_cast<int>(p.kind)); f.number(p.ordinal);
        f.number(p.orbit_milli_au); f.number(p.mass_milli_earth); f.number(p.radius_km);
        f.number(p.equilibrium_proxy_k); f.number(p.composition.rock_metal_bp);
        f.number(p.composition.water_bearing_bp); f.number(p.composition.other_volatiles_bp);
        f.number(p.composition.hydrogen_helium_bp);
    }
}
std::uint64_t golden(const astro::Address& a) {
    Fingerprint f;
    const auto galaxy = astro::generate_galaxy(a);
    fingerprint(f, galaxy);
    const std::array<astro::Coordinate, 4> cells{{
        {0,0,0}, {2,-3,1}, {static_cast<std::int64_t>(galaxy.radius_cells),0,0},
        {static_cast<std::int64_t>(galaxy.radius_cells)+1,0,0}
    }};
    for (const auto& c : cells) {
        const astro::SectorAddress sa{a,c};
        const auto sector = astro::generate_sector(sa);
        fingerprint(f, sector);
        for (unsigned i=0; i<sector.system_count; ++i)
            fingerprint(f, astro::generate_system({sa,i}).value());
    }
    return f.value;
}

void test_query_order_and_identity() {
    const astro::Address a{847291, 1, {18,-4,71}};
    const astro::Address other_galaxy{a.universe_seed,1,{18,-4,72}};
    const astro::Address other_seed{847292,1,a.galaxy};
    const astro::SectorAddress sa{a,{0,0,0}};
    const auto before_galaxy = astro::generate_galaxy(a);
    const auto before_sector = astro::generate_sector(sa);
    const auto before_system = astro::generate_system({sa,0});
    assert(before_system);
    const auto other = astro::generate_system({{other_galaxy,{0,0,0}},0});
    assert(other && other->id != before_system->id);
    assert(astro::generate_galaxy(other_seed).id != before_galaxy.id);
    // Query other addresses, reverse slot order, and return. No generator object,
    // persistent cache, global RNG or prior query state is required.
    for (int i = 40; i >= -40; --i) {
        const astro::Address far{-7,1,{i, -i, 5}};
        const auto g = astro::generate_galaxy(far);
        const auto center = astro::generate_sector({far,{0,0,0}});
        assert(g.address == far);
        for (unsigned j = center.system_count; j > 0; --j)
            assert(astro::generate_system({center.address,j-1}));
    }
    assert(before_galaxy == astro::generate_galaxy(a));
    assert(before_sector == astro::generate_sector(sa));
    assert(before_system == astro::generate_system({sa,0}));
    assert(astro::galaxy_id(a) == "catalog:v1/seed:847291/galaxy:18:-4:71");
    assert(before_system->id == "catalog:v1/seed:847291/galaxy:18:-4:71/sector:0:0:0/system:0");
    assert(astro::sector_id(sa) != astro::sector_id({a,{0,0,1}}));
    if (before_system->planets.size() > 1)
        assert(before_system->planets[0].id != before_system->planets[1].id);

    // Full signed addresses remain distinct without overflow, narrowing,
    // absolute-value overflow, or a hard-coded last galaxy.
    const auto lo = std::numeric_limits<std::int64_t>::min();
    const auto hi = std::numeric_limits<std::int64_t>::max();
    const astro::Address extreme_a{lo,1,{lo,hi,0}}, extreme_b{lo,1,{hi,lo,0}};
    assert(astro::galaxy_id(extreme_a) != astro::galaxy_id(extreme_b));
    assert(astro::generate_system({{extreme_a,{0,0,0}},0}));
    assert(astro::generate_system({{extreme_b,{0,0,0}},0}));
    const auto invalid = astro::generate_sector({a,{lo,hi,0}});
    assert(!invalid.inside_galaxy && invalid.system_count == 0);
    assert(!astro::generate_system({invalid.address,0}));
    assert(!astro::generate_system({sa,before_sector.system_count}));
    assert(!astro::generate_system({sa,std::numeric_limits<unsigned>::max()}));

    for (int version : {-1,0,2,99}) {
        bool refused = false;
        try { (void)astro::generate_system({{{0,version,{0,0,0}},{0,0,0}},0}); }
        catch (const std::invalid_argument&) { refused = true; }
        assert(refused);
    }
}

void test_catalog_invariants() {
    std::set<astro::Morphology> morphologies;
    std::set<astro::SpectralClass> spectral_classes;
    std::set<astro::PlanetKind> planet_kinds;
    std::set<std::string> ids;
    unsigned long systems = 0, planets = 0, empty_systems = 0, empty_sectors = 0;
    const auto start = std::chrono::steady_clock::now();
    for (int i = 0; i < 1800; ++i) {
        const astro::Address address{42,1,{i, i/7, -i}};
        const auto galaxy = astro::generate_galaxy(address);
        morphologies.insert(galaxy.morphology);
        assert(ids.insert(galaxy.id).second);
        assert(galaxy.radius_cells >= 12 && galaxy.radius_cells <= 512);
        assert(galaxy.half_height_cells > 0 && galaxy.half_height_cells <= galaxy.radius_cells);
        assert(galaxy.characteristic_age_myr >= 1500 && galaxy.characteristic_age_myr <= 12500);
        assert(galaxy.metallicity_permille_solar >= 100 && galaxy.metallicity_permille_solar <= 2000);
        const auto r = static_cast<std::int64_t>(galaxy.radius_cells);
        const auto h = static_cast<std::int64_t>(galaxy.half_height_cells);
        const auto edge = astro::generate_sector({address,{r,0,0}});
        const auto outside = astro::generate_sector({address,{r+1,0,0}});
        const auto diagonal = astro::generate_sector({address,{r,r,h}});
        assert(edge.inside_galaxy && edge.system_count <= 1);
        assert(!outside.inside_galaxy && outside.system_count == 0);
        assert(!diagonal.inside_galaxy && diagonal.system_count == 0);
        if (edge.system_count == 0) ++empty_sectors;
        const auto center = astro::generate_sector({address,{0,0,0}});
        assert(center.inside_galaxy && center.system_count >= 1);
        assert(center.system_count <= astro::max_systems_per_sector);
        assert(ids.insert(center.id).second);
        for (unsigned slot=0; slot<center.system_count; ++slot) {
            const auto system = astro::generate_system({center.address,slot});
            assert(system);
            assert(system->address.parent == center.address && system->address.slot == slot);
            assert(ids.insert(system->id).second && ids.insert(system->star.id).second);
            ++systems;
            spectral_classes.insert(system->star.spectral_class);
            const auto& star = system->star;
            const auto range = astro::catalog_detail::star_ranges.at(static_cast<unsigned>(star.spectral_class));
            assert(star.mass_milli_solar >= range.mass_low && star.mass_milli_solar <= range.mass_high);
            assert(star.radius_milli_solar >= range.radius_low && star.radius_milli_solar <= range.radius_high);
            assert(star.temperature_k >= range.temp_low && star.temperature_k <= range.temp_high);
            assert(star.luminosity_milli_solar >= 1 && star.luminosity_milli_solar <= 2000000000ULL);
            assert(system->planets.size() <= astro::max_planets_per_system);
            if (system->planets.empty()) ++empty_systems;
            std::uint64_t previous_axis = (std::uint64_t{star.radius_milli_solar}*465 + 99999)/100000;
            unsigned previous_temperature = std::numeric_limits<unsigned>::max();
            for (unsigned p=0; p<system->planets.size(); ++p) {
                const auto& planet = system->planets[p];
                ++planets; planet_kinds.insert(planet.kind);
                assert(planet.ordinal == p && planet.orbit_milli_au > previous_axis);
                assert(planet.equilibrium_proxy_k >= 3 && planet.equilibrium_proxy_k <= previous_temperature);
                previous_axis = planet.orbit_milli_au; previous_temperature = planet.equilibrium_proxy_k;
                const auto bounds = astro::catalog_detail::range_for(planet.kind);
                assert(planet.mass_milli_earth >= bounds.min_mass && planet.mass_milli_earth <= bounds.max_mass);
                assert(planet.radius_km >= bounds.min_radius && planet.radius_km <= bounds.max_radius);
                assert(planet.composition.total_bp() == 10000);
                assert(planet.composition.rock_metal_bp <= 10000 && planet.composition.water_bearing_bp <= 10000);
                assert(planet.composition.other_volatiles_bp <= 10000 && planet.composition.hydrogen_helium_bp <= 10000);
                if (planet.kind == astro::PlanetKind::icy || planet.kind == astro::PlanetKind::ice_giant)
                    assert(planet.equilibrium_proxy_k < 180);
                if (planet.kind == astro::PlanetKind::gas_giant)
                    assert(planet.composition.hydrogen_helium_bp >= 7700);
                assert(ids.insert(planet.id).second);
            }
        }
    }
    assert(morphologies.size() == 3 && spectral_classes.size() == 7 && planet_kinds.size() == 5);
    assert(empty_systems > 0 && empty_sectors > 0);
    const auto elapsed = std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now()-start).count();
    std::printf("ASTRO_CATALOG_SWEEP galaxies=1800 systems=%lu planets=%lu distinct_ids=%zu empty_systems=%lu empty_edge_sectors=%lu elapsed_ms=%lld\n",
        systems, planets, ids.size(), empty_systems, empty_sectors, static_cast<long long>(elapsed));
}

} // namespace

int main() {
    test_query_order_and_identity();
    test_catalog_invariants();
    const std::array<astro::Address, 3> vectors{{
        {847291,1,{18,-4,71}}, {-1,1,{-50,400,-900}},
        {std::numeric_limits<std::int64_t>::min(),1,{std::numeric_limits<std::int64_t>::max(),-22,0}}
    }};
    // Pinned v1 outputs. Any change to their generation requires a new
    // catalog version and compatibility plan, not silently updating the bank.
    static constexpr std::array<std::uint64_t, 3> expected{{
        1263094066471023889ULL, 3429162608328401404ULL, 6537803041231455546ULL
    }};
    for (std::size_t i=0; i<vectors.size(); ++i) {
        const auto actual = golden(vectors[i]);
        assert(actual == expected[i]);
        std::printf("ASTRO_CATALOG_GOLDEN %llu\n", static_cast<unsigned long long>(actual));
    }
    std::puts("ASTRO_CATALOG_PASS");
}
