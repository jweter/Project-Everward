# Great Ships Mk I (design note)

Status: **built.** Not yet tried by a person or on a real graphics card.

Owner direction (January 1, 2027): ships up to "titan class ships literally the size of moons", and upgraded ships that "should look nothing like a simple probe". The [ship evolution plan](SHIP_EVOLUTION_PLAN.md) says that a titan cannot be one large part: it is a frame built section by section, by many builders. This is the first ship built that way. It is 1.2 km across, in the capital class of the [expanded design](BEYOND_PRIME_AND_ALIEN_CIVILIZATIONS.md), and far smaller than a titan. All numbers are a versioned gameplay balance proposal (v1).

## Player view

1. **Light first.** When the [star swarm](STAR_SWARM_MK1.md) catches as much as all people on Earth use, the star screen gets a button **Great ships**.
2. **A heart.** The dock makes only the heart, a mind and a reactor with arms: 1200 kg of iron (300 kg more for each later one), 72 kg of heavy metal, an hour of work.
3. **A form.** Lattice, rings or facets, drawn in light before the choice. In each, one kind of section counts twice.
4. **Twelve sections.** The heart goes to a stone near the sun. The player clicks a place and says what it is to be: foundry, reactor, coolers, engine, gardens, hangar or guard. The orders can all be given at once, even while the heart is on its way, and changed while time flies.
5. **It grows in sight.** Blocks of metal come over from the stone, small builders swarm round the place, and the hull appears slice by slice out of its drawing. Four steps are named: melting, bringing it over, joining, testing.
6. **It has to work.** Power used may not be more than power made, nor heat made more than heat shed. It needs two engines or more, set opposite each other, or it would turn round itself. The screen says what is missing in the drawing, before anything is built.
7. **A name, and home.** It sets out for the station, and then lies 3.2 km off the dock, at its real size. Its name stands beside it, and an arrow points to it until the player has seen it once. **See it from your dock** shows both in one picture.

One ship of each form can be built, one after the other.

**Flying there.** A ship of the player's own ([Ship Design](SHIP_DESIGN_MK1.md)) can fly out to a great ship that is home. Its name and distance are marked. From the lattice and the rings one can fly in between the beams, up to the heart. Before a hangar, G fills the tanks with the dock's gas, which the great ship passes on. A ship can be left there, and the tug fetches it.

**Into a hall.** Every hangar section has a hall right through it, 130 m long, 100 m wide and 60 m high, with a rim of light round both mouths. The nearest mouth is marked with its distance. Slow inside (1.5 m/s or less), **L** lets the arms of the hall take hold: they come up out of the floor, close on the ship, and the tanks fill. A push or a turn opens them again. L once more leaves the ship there, and it can be flown from there later.

## Travelling aboard

Once the arms of a hall have held one of your ships, the great ship can take you to the worlds you found round your own sun.

- The chart of worlds gets a button for it under each world: **Aboard**, with its name, the time, and what comes along.
- The probe rides in a hall, and so does every ship of yours that stands in one. A ship that floats close to the hull has to come in or go home first.
- It uses none of your gas. Its engines decide the time: with two it takes half as long again as the probe, with four a quarter less, and never less than half.
- There is a lander for the probe and one for each ship in the halls, as long as there is iron, and a place without a rover. Each costs 180 kg, as before.
- The player looks out from a mast on its hull, on the way and in orbit. Half the way it gains speed; then the whole ship turns round, and brakes.
- While it is away, its gardens, foundries and guards help nobody at home. That comes back with it.
- **Out of the halls.** From the window in orbit, E flies one of your ships out, or a click on it does. Hold its nose within 5° of a place on the world for 24 seconds, 12 with a dish, and you know what stands there and whether anything of yours would grow, before a lander goes down. The great ship must not stand in between, so fly round it. A swarm shows more: it also draws the map.
- Gas comes from the probe's own tank there. L in a hall brings you back to the window. Let go outside, or out of gas, or beyond 3000 m, and a tug of the great ship brings your ship into the hall it left. So it is never lost, and the great ship waits for it. A save in the middle of a flight does the same.
- It goes only to worlds of our own sun. Other suns need the [star sail](OTHER_STARS_MK1.md).

## What decides

| Section | Power | Heat | At home |
| --- | --- | --- | --- |
| Foundry (twice in the lattice) | -3 | +2 | building 3% faster. Hands on the next sections work 25% faster |
| Reactor | +6 | +3 | |
| Coolers | | -6 | |
| Engine | -2 | +2 | |
| Gardens (twice in the rings) | -1 | +1 | study 3% faster |
| Hangar | -1 | +1 | everything 1% faster |
| Guard (twice in the facets) | -2 | +2 | digging 3% faster |

The heart gives 4 of power and sheds 3 of heat. The order matters too: early foundries speed up all that follows. A section counts at home from the day it stands. A section can be built anew as something else, and the old one serves until the new one is ready, so nothing is ever lost.

## The science, and where it is bent

- A section has 4 million tons of metal, about half as dense as water over its volume. Melting and shaping it at 20 MJ/kg takes 8 × 10^16 J. With 19 TW caught that is 70 minutes; with a hundred times more light it is under one. Then the handling, 40 minutes, decides.
- So more mirrors help until hands are what is short, and then foundries do. The screen says which of the two it is.
- The engines have no bells. They are fields of tiles that throw charge and light, a guess at a far technology.
- Self-gravity is not a matter at this size. It becomes one at some hundred kilometers, and is left for the larger classes.
- Bent: power and heat are small whole numbers, not watts. The journeys take as long as a game can bear, not what the distance would take.

## Rules

- `great_ship.hpp` holds it all, inside `Station` as `great`. All three forms share the same twelve places: the middles of a cube's edges, which are also those of an octahedron and of the quarters of three crossed rings.
- `great_step_v1` carries work over from one section to the next within a step, so long and short steps agree.
- `sun` in a save gains `great` when a heart was made. Older saves load unchanged. A save is refused when a ship is under way with a fault, when two are built at once, when sections stand before the heart was there, when there is no light for it, when nobody paid for the heart, or when it all went faster than it can.

- `great_visit.hpp` holds the flying there. A great ship carries the signal 1900 m from its heart, and up to 3000 m before the tug takes over. Its place and turn are numbers there, and `free_flight.gd` has the same ones.
- Its hull is solid: the middle line of every section with one thickness, and for the facets the closed body. A hall is a floor, a roof and two walls that stand on it; `great_hull.gd` draws it from the same sizes. Fins, towers and terraces that stand out further can be flown through.
- `visited` is an added mark in the save for a great ship that one of the player's ships has been beside, and `landed` for one whose arms have held a ship. Which ships are in a hall follows from where they are, and is not saved. Nor is the hold of the arms on a ship that is being flown: in a loaded game it lies still there.
- `away` in the save says which great ship carries the player, and is there only on a voyage; `sailed` marks one that has arrived somewhere. A save is refused when it is away and the player at home or at another sun, when nobody set foot in it before, or when the way left is longer than its engines need. An older save on a voyage has neither, and means the probe.

## Pictures in the game

`great_hull.gd` makes the three forms out of slices, `great_view.gd` the place near the sun, `great_desk.gd` the screen. A section is made once and kept. `free_flight.gd` hangs the finished ships in the sky.

## Tests

`great_ship_tests.cpp` (rules), `check_great_ship` in `station_check.hpp`, part of the docking smoke test (orders, saving at every step, eleven forged saves) and `test_great_ship.gd`, which plays it through the screen's buttons from `star_save.json`. For the flying: `great_visit_tests.cpp` (signal, hull, gas, a knock, the halls) and `test_great_visit.gd` from `visit_save.json`, with the player's own keys. For the voyage: `test_great_voyage.gd`, out to a world with a ship in a hall, two landers, and home, with saves on the way; four more forged saves.

## Next slices (proposed)

1. Let the ships from its halls carry something down to the other world, and back up.
2. To other suns, pushed by light. Then the sail and the beams decide, not the engines.
3. The next classes, Leviathan to Titan. Each is a frame of its own whose sections are as large as this ship. New obstacles come with the size: self-gravity, heat that cannot get out, and a mind that is spread over light-seconds.
4. More forms from the "Titan Evolution" sheet: water spheres in a frame, arcs, and nested rings round a core.
