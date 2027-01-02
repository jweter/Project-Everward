# The plan of January 1, 2027

**Status: a record of planning. Nothing on this page is built because it is written here.** The owner
asked for it to be recorded ("Record all of this. It's good planning."). It is the one place where
that day's ideas stand together, for people, Claude and ChatGPT alike. Each design document linked
below goes deeper and is the authority for its own part.

Three voices are kept apart, because they do not weigh the same:

1. **The owner's wishes** are direction.
2. **ChatGPT's proposals** were passed on by the owner. They are ideas to draw from; names and
   numbers in them are provisional, except where the table says the owner asked for it.
3. **Claude's answers** say how the wishes could be built. The owner read the answer on size,
   replied "Perfect" and asked to record everything. Details can still change.

The [Roadmap](../ROADMAP.md) keeps its phases and gates. The [lanes](README.md) keep their slices.

## 1. What the owner wants

| Wish | In the owner's words | Where it is worked out |
|---|---|---|
| Fun and steady progress instead of a two-hour race to orbit; goals take real time | "as long as the game play is fun and progressive"; "Slow things down a bit, we still want to feel like the game takes real time to achieve goals" | [Roadmap, Phase 3](../ROADMAP.md#orbital-operations-and-remote-exploration--owner-direction-2027-01-01) |
| Much more to build in space | "we want to build a lot more in space" | [OPS](REMOTE_OPERATIONS_CENTER.md), [STA](ORBITAL_STATION.md), [FLT](FLEET_AUTOMATION.md) |
| A control center after the crash site, which keeps growing | "a remote control center once I leave the original crash site that I can continue to develop" | [OPS](REMOTE_OPERATIONS_CENTER.md); `docs/CONTROL_CENTER_MK1.md` in PR [#810](https://github.com/jweter/Project-Everward/pull/810) |
| A space station as the new hub | "ship automations, gathering and building, searching for everything that exists, creating new technologies for improvement and development for every aspect" | [STA](ORBITAL_STATION.md), [RND](TECHNOLOGY_RESEARCH.md) |
| Armed probes, Sentry and Sentinel, in every generation | "people love having weapons when they don't need them" | [Ship evolution plan](../SHIP_EVOLUTION_PLAN.md), extended in PR [#812](https://github.com/jweter/Project-Everward/pull/812) |
| A ship design tool inside the game | "Then they can fly what they actually have made. Then our designs are just starting points" | the same |
| Size as part of the design | "titan class ships literally the size of moons or very small probes to swarm a planet for scanning and then return to the ship" | the same |
| Generated worlds and galaxies, with creatures and plants | "procedural generated worlds and galaxies to explore" | [GAL](GALACTIC_EXPANSION.md), [SCI](EXPLORATION_DISCOVERY.md); first slice in progress, its document will be `docs/NEW_WORLDS_MK1.md` |
| Growing life, not only mining | "we will learn to mine but also to grow. Plant forests and repopulate oceans if we can learn it" | LIF, section 4 below |

## 2. What ChatGPT proposed

**One ancestor, many kinds of ship.** The original probe (Prime, 15.8 m long, four arms, two radiator
arrays) becomes the ancestor of a family of spacecraft. "You are engineering the next version of
yourself."

| Type (provisional name) | Made for |
|---|---|
| Prime | general research, the original |
| Explorer | finding and seeing far |
| Extractor | mining and salvage |
| Forge | making and building, with worker drones |
| Warden | dangerous places: shielding and spare systems |
| Horizon | travel between stars |
| Relay | messages, networks, shared computing |
| Laboratory | experiments and samples |
| Nexus | experimental spacetime engineering |
| Sentry | guarding home, outposts and stations; the owner asked for this type, the role is ChatGPT's |
| Sentinel | escort and watch in deep space; the owner asked for this type, the role is ChatGPT's |
| Verdant, Pelagic, Genesis | plants; oceans; whole planets |

- Types are directions, never a class that locks the player in. What one learns, another can use.
- After Prime, ChatGPT would draw Extractor, Forge, Explorer and Horizon first.
- Generations run from the restored probe, through specialized and then self-running ships, to
  ships between the stars and beyond. The numbers are examples, not limits.
- **Ten systems, each with its own tree that never ends:** propulsion, reactor, computing, sensors,
  arms, structure, heat, manufacturing, communications, storage. Each technology has its science, the
  research it needs, how it is made, what it gains and what limits it. Invented physics keeps its own
  consistent rules and is never presented as known science.
- **Ships from modules.** Build the system that puts ships together instead of drawing each ship. The
  player designs, names, saves blueprints, makes copies and gives them to fleets.
- **Four branches of play:** exploration, industry, defense, life. Any mix is good, and nobody is
  forced to fight.
- **Life has stages:** find an organism; examine and classify it; learn what it needs; grow it in a
  controlled place; a population that lives on its own; forests, grasslands or water restored; working
  ecosystems; whole planets; and on from there.
- **Worlds remember and go on.** Life keeps changing while the player is away. An organism brought to
  the wrong world can harm it, so looking first matters. Workers can plant, tend, watch and protect.

## 3. How Claude answered

- **The design tool comes right after the first heavy ship**, which gives it its first parts. Pick
  and join parts, see the ship take shape, name it, save the blueprint, let the builder bot build it,
  fly it. Parts decide mass, thrust, power, heat and storage. The types above are starting drawings
  that can be changed or ignored.
- **Size changes how a ship plays.** Mass grows faster than surface. A titan turns slowly, struggles
  to shed its heat, and is really a flying city that fleets spend ages building. A swarm probe is
  cheap and quick and sees very little: release hundreds, watch the map fill in, call them home.
- **Swarms first, titans later**, built section by section like the station.
- **Weapons** are for hostile machines and the rare hostile species. Creatures stay a relationship,
  as the owner chose on December 26, 2026 (see [Living World Mk II](../LIVING_WORLD_MK2.md)).
- **Slower means more to do and to earn, not longer waiting.** This is Claude's reading of "slow
  things down a bit", and the owner has not confirmed it.

## 4. Order of work

| Part | Order | Lane | On January 1, 2027 |
|---|---|---|---|
| Control center, then station modules with jobs of their own | 1. the room on the dock and its programs; 2. modules; 3. an observatory that improves the sky search | OPS, STA | 1 is PR #810, open |
| Ships | 1. builder bot and heavy ship; 2. design tool; 3. swarms; 4. titans | SHP | 1 is PR #812, a draft |
| Worlds | 1. find, reach and drive on generated worlds; 2. growing, from soil to forest; 3. seas; 4. other stars, then other galaxies | SCI, LIF, GAL | 1 is being built |
| Other peoples | 1. two old wrecks; 2. to 7. in [CIVILIZATIONS.md](CIVILIZATIONS.md) | CIV | 1 is in review |

**LIF, growing life**, is a new lane. Its slices 2 and 3 in the table above follow these proposed rules:
seeds come from what the player has learned about living plants, not from taking them; a world is first
checked to be truly lifeless; a world with life of its own is not planted over; mixed forests survive
what kills a single kind; cold or thin worlds need warming before they can have seas.

**Who owns what, so that nothing is built twice:** the worlds work owns what there is to scan, what a
scan shows and how it is saved; the ship work owns the swarm craft and their flight; the observatory
opens the one sky search and keeps no second list of places.

## 5. Still open

- Two lists of names overlap: the ship *families* in the ship evolution plan (what a ship has become)
  and the *types* above (what it is built for). Prime, Forge and Horizon are in both and mean
  different things. The owner has not picked.
- The split between Sentry (home) and Sentinel (far away) is a suggestion.
- What weapons are good for before there is an enemy. Ideas: breaking up rocks, clearing wreckage,
  target practice.
- What an introduced organism that harms a world looks like in play, if living worlds are not planted
  over.
