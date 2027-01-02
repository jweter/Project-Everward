# Ship design Mk I (design note)

The ship design tool the owner asked for on January 1, 2027: players "can fly what they actually have made", and our designs "are just starting points". Here are the drawing board, the building and the flying. What comes after is in the [ship evolution plan](SHIP_EVOLUTION_PLAN.md).

Not yet tried by a person. All numbers are a versioned gameplay balance proposal (v1).

## Player view
- Once the yard has its builder bot, "Design a ship" in the shipyard [Y] opens the drawing board.
- Parts are on the left. A body part goes into the line behind the picked one. A small part goes on the picked small collar, or on the first free one: on one, on both sides, or all the way round.
- The ship is in the middle. Drag to turn it, scroll to come closer, click a part or a ring to pick it. The squares below it show its size. The cross is its centre of mass.
- On the right is what it would be able to do, and in words what is wrong with it.
- Begin from one of nine ready-made drawings, or from your own. Change the size, give it a name, keep it. Undo goes back sixty steps.
- "Have it built" lays a kept drawing without faults down in a berth beside the [yard](SHIPYARD_MK1.md). It stands there as a drawing in light and becomes real from the nose aft. X in the yard looks at it, T passes the time, and the upgrade screen shows it when it is whole.
- A whole ship leaves its berth with F in the yard, or "Fly it" on the desk. The probe has to hold still beside the dock: the player flies the ship from afar, and sees it from behind. The keys are those of free flight.
- T lights a course of eight hoops round the rock. The clock starts at the first hoop and stops when the ship comes through it again. Each ship keeps its best time, so two designs can be measured against each other.
- G fills the tanks near the dock, or at the ship's own mooring, with what the dock can spare. L lets go: the ship comes to rest by itself and stays there. H sends the tug, which brings it to its mooring beside the yard.

## Rules (`ship_drawing.hpp`)
- A drawing is a name, a size, up to 16 body parts from nose to stern, and parts on small collars. There are 21 kinds of parts.
- All numbers follow from parts, places and size: length, mass, centre of mass, speed it can gain, push, time to turn round, power, heat, stores, and the metal and work it would take.
- Size goes from 0.1 to 3. Up to 0.3 a drawing can be made as a [swarm](SWARM_MK1.md). What fills a volume (metal, gas, stores, reactor) grows with its cube. What works through a surface (nozzles, panels, radiators) grows with its square. So a large ship needs more radiators and turns slowly.
- A drawing with faults can still be kept: no computer, no engine, no gas, too little power, too much heat, and the like. It is a drawing, and the board says what it lacks. What is no drawing at all is refused: an unknown part, two parts on one collar, a part where it does not fit.
- The ready-made ones have working names: Prime (15.8 m, like the probe), Extractor, Sentry, Sentinel, Verdant, Pelagic, Genesis, Horizon, the four of the [other forms](SHIP_FORMS_MK1.md), and a small Scout.
- The launcher can be drawn and weighs what it weighs. It does nothing yet.

## Building (`shipyard.hpp`, `dock_works.hpp`)
- One ship at a time. It takes its iron and heavy metal little by little as it grows, so no ship is too large for the dock's stores, and it stands still while there is none.
- Parts of the heavy ship go first, and so does the next probe in the ring. It goes before the factory's list, because the player ordered it. The control center leaves it 100 kg of iron.
- It can be called off until the first metal is in it. The berth keeps its own copy of the drawing.

## Flying (`own_ship.hpp`, `own_flight.hpp`)
- Nothing about flying is set by hand. Mass, engine, small jets, centre of mass and spin come from the drawing, and go into the same flight rules as the probe's. Backwards and sideways only the small jets push.
- At most six ships are out of the berth. The berth is free again when a ship has left it.
- It leaves with at least 5% of its tanks. The gas is the dock's own. The freighters' share stays in the dock.
- A ship knocks against the rock, the dock, the station's boom, the yard, the probe and other ships, by balls along its body and at the ends of what hangs outside. The probe knocks against a ship that lies there. Nothing is damaged.
- The signal grows weak at 1,500 m from the rock. At 3,000 m the tug takes over, and so it does when a ship without gas cannot stop. The tug is at least a minute on its way.

## Saving
The yard in `orbit_v1` has gained an optional list `drawings`, at most twelve. It has also gained an optional `berth`: the drawing and the seconds of work done. It has an optional list `ships` too (drawing, place, speed, attitude, spin, gas, tug, best time), with the gas that all of them were ever given. Who is at the controls is not saved: in a loaded game a moving ship comes to rest. Older saves load unchanged. A save with a drawing that the rules refuse is refused, and so is a ship with more metal or work in it than there was.

## Tests
- `ship_drawing_tests.cpp`: the numbers, the growth with size, faults, refusals, and that every ready-made drawing would fly.
- `yard_check.hpp`, in `docking_native_smoke.cpp`: keeping, changing and dropping drawings, and building one, in a real game and its save, in one step and in many.
- `test_design.gd`: the board, and a small ship built from it.
- `own_flight_tests.cpp`: room in the berth and at the moorings at every size, a simple pilot that takes every ready-made ship round the hoops with the player's own keys, knocks, the tug.
- `test_own_flight.gd`: out of the berth, the keys, the pointer, the hoops, letting go, the desk, the tug, a save.

## Known limits
- A ship flies only round the home rock, and it has no work to do yet. It cannot be taken apart. The ship in the berth can still be flown through.
- Ships can have [other forms than a line](SHIP_FORMS_MK1.md).
- No controller support. Look and speed were checked with software rendering only, never on a real graphics card.
