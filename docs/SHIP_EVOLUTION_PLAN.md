# Ship evolution plan

Status: **plan, nothing here is built yet** unless a line says so. Written 2026-12-26.

How the wreck the player wakes in becomes, one earned step at a time, a ship that can leave this
universe. It adds to the [evolution doctrine](GENERATION_ORIGIN_AND_EVOLUTION.md) and
[adjacent-generation evolution](ADJACENT_GENERATION_EVOLUTION.md) and replaces neither. The science,
its limits and the made-up laws are in [Technology dossiers](TECHNOLOGY_DOSSIERS.md).

## What the owner asked for (2026-12-26)

1. Branch out from the basic probe toward a fully thought-out interdimensional spaceship.
2. Every system on it is future technology that cannot be built today, resting on the best working
   theory of how and why it works.
3. Each new version of the self-probe ship has a version name.
4. Everything keeps being upgraded.

The rest of this document is a proposal for how to do that. The family names (Origin, Prime, Forge,
Horizon, Nexus, Transcendence) came from ChatGPT and are provisional.

5. An interdimensional ship reaches **new realities with their own rules, and light still wins at
   home**: no trip or message beats it (chosen on a card, 2026-12-26).

## Three rules that hold it together

1. **A new version must do something the last one could not.** A bigger number alone is a refit.
2. **Every system rests on a real principle or on a written law of the game.** Never on a word like
   "quantum" or "dimensional" by itself.
3. **No last version.** No list, screen or save field may hold a highest level. The player sees only
   what is within reach now, never the whole road.

## Names and numbers

| What | Example | Who sets it | Changes when |
|---|---|---|---|
| The probe's own name: who it is | Ada | its maker, when it is made (built today) | never |
| Version name: the design it was built to | Far Horizon | the player, or a suggestion the player accepts | a new design is laid down |
| Version number | 3.2 | the game | see below |
| Part designs | Main engine, design 4 | the game | that part is redesigned |
| Fix_It's version | 0.9 Fly | the game (built today) | Fix_It has earned a new skill |

- **The number is body.refit.** The body the player wakes in is 1.0. A new part made, tested and
  fitted makes it 1.1, then 1.2. A new design laid down takes the next whole number in the family,
  and no number is used twice.
- **Repairs do not count.** Mending a part back to what it was is not a new version.
- **Two probes can share a design.** Then they share its whole number and name, keep their own names,
  and count their own refits. The same version name with a different strength is refused.
- **Each design remembers the one it came from.** The history is a family tree, because the player
  can go back to an older design and branch from there.
- **The player's mind is not part of the version.** Moving between bodies (ADR-0017) changes neither
  body's version.
- **Older saves.** A design made before this has no name. It shows as "Version 2, unnamed" and can be named
  later. The game never makes up a name or a date it did not record.

### The history screen

From the wreck to now, one row for each version: name, number, what it could do that its parent could
not, the parts it was built with, and its picture. It shows only what was recorded. A row looks like this:

```text
FAR HORIZON        version 3.2      came from version 2, "Long Reach"
First that could   change its orbit all year on one tank
Engine             ion, design 1    41 km/s jet, 0.24 N
Eye                fine stage, three filters
Built at           the first dock, day 212
```

## Families are recognised, not picked

A family says what kind of machine this has become. The game gives it when the ship has shown it can
do the thing, and a ship can belong to more than one. It is not a level and not a menu. Families
nobody has reached are not shown.

| Family (provisional) | Earned by showing that it can | Today |
|---|---|---|
| Origin | wake | built: the opening |
| Prime | live from its own sun, rock and repairs, and fly | built: the whole ship in orbit |
| Forge | make machines without being told each step | partly built: dock, factory, laboratory, recycler |
| Horizon | leave the star and arrive at another, working alone for centuries | roadmap Phase 7 |
| Nexus | measure and shape spacetime on purpose | roadmap Phases 15 to 19 |
| Transcendence | cross to another universe and come back | roadmap Phase 19 onward |
| not named yet | whatever comes next | always open |

Forge does not have to come before Horizon. A science ship, a hauler and a warden are equally good
answers, and older designs stay useful.

## Ship types are built, not earned (added 2027-01-01)

The owner passed on a second proposal from ChatGPT, and added two types of their own. The first
probe becomes the ancestor of many kinds of spacecraft, put together from separate parts. Names and
designs in it are preliminary.

This does not replace the table above, because it answers another question. The table says what the
ship **has become**, and the game recognises it. A type says what a ship **is built for**, and the
player decides it by choosing parts. A type never locks anything: what one learns, another can use.

Three names are in both lists and mean different things. Until the owner picks, this document writes
"type" for the second list.

| Name | As a family (above) | As a type |
|---|---|---|
| Prime | lives on its own and flies | the original 15.8 m probe, for everything |
| Forge | makes machines by itself | a ship that builds: fabrication bays, arms, worker drones |
| Horizon | reaches another star | a ship for the long way between stars |

| Type (provisional) | Built for | Today |
|---|---|---|
| Prime | everything, a little | the probe itself |
| Extractor | mining and salvage | first one in the yard ([Shipyard Mk I](SHIPYARD_MK1.md)); matching it to the heavy ship is the agent's reading |
| Forge | building and making | nothing yet; the builder bot is a first step |
| Explorer | finding and seeing far | nothing yet |
| Horizon | the way to other stars | nothing yet; the owner's long ship fits it, the agent's reading |
| Warden | places that break other ships | nothing yet |
| Relay, Laboratory, Nexus | messages; experiments; shaping spacetime | nothing yet |
| **Sentry, Sentinel** | carrying weapons (owner, 2027-01-01) | nothing yet |

**Sentry and Sentinel.** The owner wants armed versions in every generation: "people love having
weapons when they don't need them". So the weapons are worth having for their own sake, and the game
need not become a war to justify them. The earlier choice stands: creatures are a relationship, and
fighting comes later, against hostile machines or a rare hostile species. ChatGPT's suggestion for telling them apart,
**still open**: a Sentry guards home, patrols around a station or outpost and leads guard drones; a
Sentinel goes far, escorts fleets and watches over long distances by itself. A Warden then endures
what breaks other ships, and need not be armed. Things to do with weapons before there is an enemy:
break up a rock on its way to the dock, clear wreckage, shoot at targets.

Three more suggested types belong to the branch that grows life: Verdant (plants), Pelagic (oceans)
and Genesis (whole planets). They wait for the plan of that branch.

**A ship design tool (owner, 2027-01-01).** The owner asked for a tool inside the game to design
ships, so that players "can fly what they actually have made" and our designs "are just starting
points". The types above are then ready-made drawings to begin from, never the only ships there are.

- Pick parts and join them where they fit, and see the ship take shape.
- The numbers follow from the parts and are worked out by the simulation: mass, thrust, power, heat,
  storage. A ship that runs too hot or cannot lift its own mass says so on the drawing, before any
  metal is spent.
- Name it, keep the drawing as a blueprint, and let the builder bot build it in the yard.
- Then fly it, with exactly those numbers.

**A first list of parts.** The owner's concept pictures of January 1, 2027 (Sentry, Sentinel, Verdant,
Pelagic, Genesis; made with ChatGPT, preliminary, not in this repository) share most of their parts
and differ in the middle and in what hangs on it:

| Where | Parts |
|---|---|
| Nose | one round head with one large eye |
| Frame | ring frames with a lattice between them, short or long |
| Middle | growing tubes of glass, a water tank with a laboratory, a drone bay, cargo |
| Outside | dish, arms, solar panels flat or folded out, mounts for weapons, side thrusters for water |
| Below | nothing, or four legs to land on |
| Stern | one engine bell or two |

**Size is part of the design (owner, 2027-01-01):** from "very small probes to swarm a planet for
scanning and then return to the ship" up to "titan class ships literally the size of moons". Size is
not free, and physics says why. Make the same shape twice as long and it has four times the surface
and eight times the mass, so:

- a small craft turns and speeds up easily, and holds little gas and little battery;
- a large ship holds far more, turns slowly, and has less surface for each kilogram to give its heat
  away, so it needs radiators that stand out;
- a titan cannot be one large part. It is a frame built section by section, by many builder bots, and
  mostly hollow. At the size of a moon its own gravity pulls on its frame.

Swarms come first and titans later. The first swarms exist: [Swarm Mk I](SWARM_MK1.md).
So does the first ship built section by section, 1.2 km across: [Great Ships Mk I](GREAT_SHIPS_MK1.md). In the save, size is an added number for a part or a blueprint,
and a save without one means the size of today. Drawing something the size of a moon needs care: far
from the middle of a scene, positions lose precision.

**The drawing board exists** since January 2, 2027: [ship design](SHIP_DESIGN_MK1.md). The builder
bot builds what it draws. It is flown round the rock from afar, and measured on a course of hoops.

**Later ships must not look like the probe (owner, 2027-01-01):** "the ships need upgrades, they
should look nothing like a simple probe." Today's parts make a line from nose to stern, which is the
probe's own form. That is the first form, not the only one. What has to follow:

- newer makes of a part, each with its own look and numbers, so that an upgrade can be seen
  (built: [Ship Makes Mk I](SHIP_MAKES_MK1.md));
- other forms than a line: rings, open lattices, spheres joined by spines, wedges, knots of tube
  (the shapes of the owner's "Titan Evolution" sheet, see
  [Beyond Prime](BEYOND_PRIME_AND_ALIEN_CIVILIZATIONS.md)), each with its own rules for where parts join
  (the first four are built: [Ship Forms Mk I](SHIP_FORMS_MK1.md));
- a history for every ship: which make of which part it carried, and when (built, with the makes).

In the save, form and make are added fields. A drawing without them is a line of first makes.

What exists: the [yard](SHIPYARD_MK1.md) builds a ship slot by slot, and saves a type, a name and for
each slot which design is in it. What is missing: more than one design for a slot; for each design its
mass, power and heat; where a part is joined to another, which today is fixed for each slot and is
only an added field in the save; and touching and docking for ships of another shape. Free flight already
takes mass, thrust and exhaust speed as numbers (`FlightCraft`), so it can fly what the tool makes.
Every part follows the rules for systems below.

**Generations** in the proposal (1, 2 to 3, 4 to 6, 7 to 10, 11 and up) are examples and not limits.
The game keeps `body.refit` for version numbers, and nothing has a last level.

## The systems

Each row moves on its own. "In the game" is what the code has now. The middle columns are real.
The last column is speculation or fiction and follows the laws in the dossiers.

| System | In the game now | Next within reach | Beyond today's engineering | Past known physics |
|---|---|---|---|---|
| **Propulsion** | gas jets at 660 m/s, reactor-heated 3000, mended main engine 4500, better child 6500 | ion engine, about 41 km/s but a push as light as five sheets of paper | fusion drive, about 98 km/s in current designs, about 10,000 km/s in the Daedalus study; laser-pushed sail | a held shell of curved space; a crossing |
| **Energy** | sun fans, battery, the stern's reactor | larger reactor, better cells | fusion plant; antimatter as a store, never a source | the pressure of empty space, only as a loan that is paid back |
| **Heat** | battery and power limits stand in for it | radiators that must be big enough for the engine | hot liquid-droplet radiators | none: waste heat always has to go somewhere |
| **Computing** | the wreck's computer; Fix_It 0.1 to 0.9 | more watched at once, longer forecasts | light-based processors; quantum processors for narrow jobs | none planned |
| **Sensing** | one eye, lens, scan mirror, fine stage, three filters, spectra, vibration | infrared, radio | gravity gradiometer that finds hollows; gravitational waves | feeling the mass of a neighbouring universe |
| **Hull** | plates welded from the basin's metal | alloys chosen by test | layers that sense and mend their own cracks | a skin that keeps this universe's rules inside |
| **Protection** | none needed yet | thicker plate, shadow shield, a storm cellar | magnetic shield against charged particles | holding a crossing's edge off the hull |
| **Making** | arm, furnace, fabricator, dock, factory | finer tolerances, parts made to a drawing | placing single atoms, slowly, where it matters | none planned |
| **Navigation** | rings, roads, the survey's chart | star fixes, pulsar timing, a better clock | atom-interferometer inertial navigation | a map of where the neighbour lies close |
| **Communication** | none yet (letters from the child are being built) | a dish, then a laser link | relay chains, a star's gravity as a lens | a message through a crossing, no faster than light at home |
| **Fix_It** | adviser on every repair and upgrade | compares two designs and says why | plans experiments, finds its own mistakes | proposes a law, and a test that could prove it wrong |

"None planned" is on purpose. A gap is better than a magic word.

## How one step works

The loop the player already knows from the lens and the battery, unchanged at every scale:

1. **A limit shows itself in play.** "The iron splinter takes half the tank."
2. **Fix_It offers two or three different answers,** each with what it costs and what gets worse.
3. **Something has to be found out.** An experiment that can fail.
4. **It is made,** with material, energy, time and tools the player has.
5. **It is tested against one number** written down before the test.
6. **It is fitted, and something new is possible.** The version goes up and the history gains a row.
7. **The next limit shows itself.** Often in another system: a hotter engine needs more radiator.

Step 7 is what keeps it going for ever. Improving one system moves the problem to another, so the
game does not need an endless list of prizes.

**Rival designs, not one ladder.** Each system offers at least two answers that stay good at different
jobs. The engine is the clearest case: an engine cannot both push hard and use little gas from the
same power.

## Keeping it fun

- A real delay is passed with time-lapse, not waited through.
- One new idea at a time, met as a problem before it is explained.
- The short text says what it does. The dossier is there for whoever wants the physics.
- Later parts may be cheaper or simpler. Harder does not mean more clicking.
- Never a dead end: a failed test costs material and time, never the working part.

## Build order

Small pull requests, each playable. The first two leave the balance alone.

| Slice | What the player gets | Needs | Done when |
|---|---|---|---|
| **1. Named versions** (being built with the child probe's story, not in `main` yet) | Each new design gets a name and a whole number, and remembers its parent | that pull request, which owns `ship_designs.hpp` | a named design survives saving; older saves load and say "unnamed"; two probes can share a design |
| **2. Refits and the history screen** | The number after the dot, the family tree above from the wreck to now, and naming an unnamed design | slice 1 | every row can be traced to something in the save; nothing invented |
| **3. The ion engine** | The first real choice of engine: strong and thirsty, or weak and far-reaching | slice 1, a power plant that can feed it | the same trip flown with both engines differs in time and gas as the rocket equation says |
| **4. Dossiers in the game** | One page for each technology, in the [Codex](SCIENTIFIC_DISCOVERY_AND_CODEX.md) form, marked real, extrapolated or invented | slice 3 as first subject | the page's numbers are read from the simulation |
| **5. Open-ended parts** | Every system offers its next steps from what the ship has now | `evolution.hpp`, which is written and tested but not used by the game | two different ships are offered different steps; design 1,000 still works |
| **6. Heat** | A radiator that has to keep up with the engine | slice 3 | an engine is held back by its radiator, and the screen says so |
| **7. Leaving the star** | Horizon: fusion drive or sail, and centuries of flight | roadmap Phases 4 to 7 | roadmap Phase 7's gate: arriving feels enormous |
| **8. The first odd measurement** | Gravity that is very slightly wrong at tiny distances, and what the player makes of it | a finer laboratory | the player can state the finding and the test that could have disproved it |
| **9. A crossing** | Nexus, then Transcendence | slices 7 and 8 | the laws in the dossiers hold in every test |

Slices 1 to 6 fit the game as it stands. Slices 7 to 9 wait for their roadmap phases. This plan does
not move them forward, and fixes from the owner's play reports still come first.

## Beyond Prime visual lineages (2027-01-01)

The [expanded design](BEYOND_PRIME_AND_ALIEN_CIVILIZATIONS.md) adds Sentry, Sentinel, Verdant, Pelagic, Genesis, moon-scale Titan architectures and Solaris stellar infrastructure, alongside two original civilizations. [Concept references](concept_art/2027-01-01/README.md) preserve the design iteration history without making art production-ready or overriding the existing earned-evolution rules.

## Open

- **Family names.** Provisional until the owner picks.
- **What a refit is worth in the count** when many small parts change at once. Settle in slice 2.
