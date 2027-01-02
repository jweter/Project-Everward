# Beyond Prime — ship lineages, living galaxies and alien civilizations

**Status:** Owner-directed future design, captured 2027-01-01. Concepts and names are proposals unless explicitly identified as owner decisions. No runtime feature is claimed shipped here. This extends [ship evolution](SHIP_EVOLUTION_PLAN.md), [vision](../VISION.md), [roadmap](../ROADMAP.md), [living worlds](LIVING_WORLD_MK2.md), [remote control](CONTROL_CENTER_MK1.md) and [generation origins](GENERATION_ORIGIN_AND_EVOLUTION.md).

## Owner decisions
- The scientific Explorer A design is the canonical Prime visual reference. The opening wreck is not visually or functionally pristine; earned recovery precedes redesign.
- Continue upgrading every system, swapping one module at a time or undertaking complete redesigns. Specialized and defensive ships are optional, not mandatory. No end to development, exploration or expansion.
- Procedurally generate worlds, galaxies, flora, fauna and ecosystems; discover, measure, mine, cultivate, reforest and restore oceans. A game about building and growing as well as gathering and fighting.
- Moon-sized Titan ships must look like genuinely different architectures, not enlarged starter probes. Beyond them, build infrastructure around stars to harvest energy and expand across galaxies.
- Alien visual and ecological contrast: a grown, dark biomechanical civilization and a luminous crystalline civilization with an ancient rivalry across space and time. Avoid reproducing existing fictional species or assets; all Everward concepts should be original.

## Prime architecture and evolution
Prime DSRP-01 reference: nominal assembled length 15.80 m, forward telescope/sensor boom, front instrument head, four articulated manipulators, computation core, reactor, two segmented folding radiator arrays, instrument payload, material storage, propulsion and primary engine/nozzle. The original reference drawing is not archived in this public folder. Geometry is indicative, not an engineering validation; nominal sizes may need reconciliation before modeling.

Fix_It discovers evidence-based repairs, replacements and evolution opportunities. Retain history and names for each generation, design variant and refit (e.g. Prime G01, Explorer G02-A, Extractor G03-B). A lineage is a family, not a linear tech tree. Use stable component IDs/revisions, attachment sockets, physically consistent mass and geometry, power/data/coolant/thermal/propellant interfaces, capability requirements, repairability, and visual states. Swapping a part changes the displayed model and actual capabilities; major hull redesigns may change topology and socket layouts. Recycle obsolete parts and recover resources. Technology requires research, manufacturing, materials, evidence and infrastructure. The system should permit procedural new variants without manually authoring every possible ship.

| Lineage | Role and visible design identity |
|---|---|
| Prime | Modular research workhorse; articulated arms and paired radiators |
| Explorer | Long-range sensors, endurance and navigation |
| Extractor | Mining arms, drills, separation, ore handling, cargo |
| Forge | Fabrication, recycling, construction modules and industrial trusses |
| Warden | Hardened hazard protection, recovery and escort |
| Horizon | Deep-range experimental propulsion, field research and long baseline instruments |
| Relay | Communications antenna arrays, remote command, navigation beacons |
| Laboratory | Sample isolation, experiment arrays, analytical instruments |
| Nexus | Distributed control, fleet coordination and network infrastructure |
| Sentry | Autonomous patrol, monitoring and localized defense; optional fictional weapon modules |
| Sentinel | Escort, fleet and installation protection; heavier defensive systems |
| Verdant | Seed vaults, nursery, soil restoration and forest planting |
| Pelagic | Ocean sampling, aquatic nurseries, water quality and repopulation |
| Genesis | Integrated habitat restoration, atmospheric/soil/water ecology and long-term monitoring |
| Archive | Optional knowledge preservation, sample banks, cultural records |

Sentry and Sentinel have configurable engagement policy, identification, safety interlocks, player control, power/heat/maintenance and peaceful scouting uses. No forced combat progression. All ships can evolve and cross-specialize; weapons remain fictional game abstractions.

## Scale and architectural transformation
Illustrative size bands, not unlock thresholds: probe 5–30 m; corvette 30–150 m; frigate 150–500 m; capital 0.5–5 km; leviathan 5–100 km; colossus 100–500 km; Titan 500–3,500 km. Boundaries are conceptual and may overlap. The owner rejected early probe-like Titan silhouettes; retain them as superseded history, not production direction.

Distinct Titan architectures:
- Forge: cubical or branching factory lattice, vast construction bays and foundries.
- Genesis: multiple habitat rings, biosphere chambers and seed archives.
- Sentinel: faceted fortress world, distributed defensive systems and hangars.
- Pelagic: spherical ocean habitats and habitat clusters.
- Horizon: broad triangular/arc field geometry, deep space observatory.
- Nexus: concentric field and communications rings around independent hubs.
- Verdant and Archive: ecological garden worlds and protected knowledge vaults.
Sentry fleets may protect Titans and stations. Large ships are mobile infrastructure, with logistics, habitats, repair access, resource budgets, and modular districts. Distance and camera level of detail must scale; simulate individual modules locally and aggregate distant operations. Do not instantiate entire moons as playable high-resolution scenes.

### Solaris stellar infrastructure
Proposed Solaris architecture: distributed orbiting collectors, transmission and storage, maintenance drones, refinery and construction stations, phased Dyson-like swarm, not a rigid solid shell. Establish one star system at a time, then replicate self-sustaining infrastructure across galaxies. Local power, heat rejection, transmission losses, orbital dynamics, shading and ecosystem impacts constrain construction. Ordinary interstellar signals respect light-speed limits in the home universe; speculative alternate universes may have different rules only under existing cosmology governance. No infinite energy, instantaneous network or galaxy-sized rigid ship assumptions.

## Living procedural galaxies
Generate stable identities from hierarchical universe/galaxy/system/body/region seeds and a versioned generator; regenerate untouched regions on demand, persist discoveries, ecological interventions and construction as deltas, never overwrite player history. Native deterministic simulation is authoritative; Godot presents the result. Use streaming, bounded jobs, LOD and distant aggregate ecology. Material discoveries remain named consistently after categorization. Mine resources, recycle and replenish where physically/ecologically appropriate, but also seed and grow forests, restore soil, cultivate biomes, rehabilitate oceans and reintroduce compatible organisms. Scientific measurements unlock understanding and interventions; invasive species, failed restoration, adaptation and succession are meaningful outcomes. Preserve native biodiversity and local carrying capacity. Provide player-readable progress, experiments, uncertainty, automated remote probes, miners, ecology drones and relay networks. Existing Living World and Control Center milestones are foundations, not proof of full galaxy simulation.

## Two original civilizations (working names)

Order of building and open questions: [Other peoples](expansion/CIVILIZATIONS.md). The first piece is [Old Wrecks Mk I](OLD_WRECKS_MK1.md).
Neither species is uniformly hostile or morally perfect. Factions, civilians, explorers, diplomats and defenders have distinct motivations. An ancient conflict spans generations, galaxies, ruins, migrations and time-separated encounters; its origins are undiscovered. Keep historical evidence and faction reputation separate from player assumptions. Contact, research, cooperation, peaceful resolution and defensive gameplay remain available.

### Veyrith — adaptive biomechanical civilization
A dark grown architecture: ribbed regenerative organic-metal composite shells, fluidic transport, living control networks, modular organs, mineralized armor and dense three-lobed ship forms. Envoys have three load-bearing legs, multiple manipulators and a wedge-shaped sensor crown. Electromagnetic and harmonic signals enable communication. Ravagers are a combat-adapted caste/variant, not the definition of the entire species. Movement may use tripod gait, climbing, anchoring and gripping tools; actual gait and morphology require rigging tests. Grown hulls rely on nutrients, minerals, energy, waste management and repair; no magical immunity. Reproduction and developmental sequence remain open research and design; do not invent fixed canon or reduce them to an invading parasite.
- **Chimera** is the ancestral grown-ship design direction; the dark Veyrith warship concept is its evolved branch. Provisional ship families: Reaper (combat), Symbiosis (habitat), Eclipse (deep survey), Eon (long endurance). Leviathan is also a size band, so avoid ambiguous naming.
- **Veyra** (proposed homeworld): ancient rocky world, basalt seas and mineral-rich dark oceans, volcanic and geothermal vents, obsidian ridges, subterranean ecosystems, grown cities and ribbed transport networks. Ecological variation includes cold refuges, microbial nurseries and sheltered biomes, not universal wasteland. Surface geology, atmospheric chemistry, biosphere and star class are parameters requiring simulation review. Discover original and diaspora settlements independently.

### Aethren — crystalline field-supported civilization
A contrasting opalescent crystalline body, gold luminous pathways, translucent blue/white mineral-like plates, separated segments held in a coordinated field and four fine manipulating limbs. Locomotion: calm hovering glide and tilt, articulated gestures, oscillatory swimming, propulsion in space and grounded locking/climbing in strong gravity or field failure. The field is speculative game technology; it uses energy, rejects heat, has operational limits and a conventional support/fallback mode. Convey personality without humanoid gait; build separate locomotion, turning, manipulation, landing, impaired and recovery animation states.

**Resonant Genesis** (proposed reproductive cycle): two or more consenting adult parents synchronize hereditary information, combine it into a distinct crystalline seed and place it in a mineral/energy nursery. Seed formation, incubation, awakening into independent consciousness, growth and maturation precede optional ascension into advanced body configurations. New individuals are not clones or disposable units; variation and culture matter. Roles may include Architects, Guardians, Scholars, Chronologists, Genesis Keepers and Ascendants; roles are not necessarily genetic castes. The nursery has finite inputs and safe environmental conditions. No real-world biological mechanism is asserted.
- **Lumen Ark / Prism Ark** (proposed): a radically non-probe ship, open symmetrical interlocking arcs and nested pearl-white/gold crystalline rings, central luminous core, suspended shards/sensors and distributed habitat nodes. Functions include research, travel, diplomacy, ecology, defense, field support and nursery chambers. Multiple ring sections provide redundancy, independent conventional support and thermal rejection, not a perpetual motion machine. Additional fleet branches can derive from the same architectural grammar without copying the first ship.
- **Aetheris** (proposed homeworld): luminous mineral landscapes, transparent crystalline peaks, blue reflective oceans, terraces, open arc cities and high-altitude nursery habitats. Minerals and light support the civilization but local ecosystems need not all be crystalline. Establish distinct weather cycles, geothermal regions, protected refuges and diverse native organisms. No scientifically unsupported assumption that all life requires identical conditions.

The two homeworlds are rare discoverable narrative anchors with stable IDs within a generated universe. Names and exact positions are provisional; a seeded placement rule should keep them findable without hard-coding every surrounding planet. Include procedural regional variants, colonies and historical versions where cosmology permits. Temporal travel must not invalidate save identity or the established rules of the home universe.

## Development sequence and acceptance
1. Document asset provenance and concepts; approve visual grammar and naming. Keep art references docs-only, not production-ready 3D assets.
2. Incremental module/lineage data, compatibility, and visible attachment changes; validate repair/replacement/recycling and persistence across save/load.
3. Role-specific automation, orbital control, mining and ecological restoration (starting from existing milestones). Validate visible prerequisites, resource accounting, and user feedback.
4. Hierarchical galaxy discovery, deterministic seeding, generated ecosystems and stable persistent interactions; bounded performance tests and ecological regressions.
5. Size-class topology and megastructure scaffolds: LOD, thermal/resource accounting, remotely aggregated simulation, station/Titan assembly.
6. Species/faction catalog, homeworld placement, research and diplomacy; rig concept prototypes and nursery/ecology mechanics; verify no homeworld collisions, deterministic discovery and nonmandatory combat.
7. Stellar construction and later cosmology/temporal systems after theory, safety, performance and owner review gates. Existing roadmap priorities remain authoritative; do not bypass prerequisites.

Visual archive: [concept art index](concept_art/2027-01-01/README.md). Reference illustrations are original generated concept studies, not approved production models, exact engineering drawings, or fixed canon. Early Titan work is explicitly superseded. The private owner reference and third-party inspiration images are excluded from publication.
