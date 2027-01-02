# Ship design Mk I (design note)

The ship design tool the owner asked for on January 1, 2027: players "can fly what they actually have made", and our designs "are just starting points". Here are the drawing board and the building. Flying the ship comes next ([ship evolution plan](SHIP_EVOLUTION_PLAN.md)).

Not yet tried by a person. All numbers are a versioned gameplay balance proposal (v1).

## Player view
- Once the yard has its builder bot, "Design a ship" in the shipyard [Y] opens the drawing board.
- Parts are on the left. A body part goes into the line behind the picked one. A small part goes on the picked small collar, or on the first free one: on one, on both sides, or all the way round.
- The ship is in the middle. Drag to turn it, scroll to come closer, click a part or a ring to pick it. The squares below it show its size. The cross is its centre of mass.
- On the right is what it would be able to do, and in words what is wrong with it.
- Begin from one of nine ready-made drawings, or from your own. Change the size, give it a name, keep it. Undo goes back sixty steps.
- "Have it built" lays a kept drawing without faults down in a berth beside the [yard](SHIPYARD_MK1.md). It stands there as a drawing in light and becomes real from the nose aft. X in the yard looks at it, T passes the time, and the upgrade screen shows it when it is whole.

## Rules (`ship_drawing.hpp`)
- A drawing is a name, a size, up to 16 body parts from nose to stern, and parts on small collars. There are 21 kinds of parts.
- All numbers follow from parts, places and size: length, mass, centre of mass, speed it can gain, push, time to turn round, power, heat, stores, and the metal and work it would take.
- Size goes from 0.2 to 3. What fills a volume (metal, gas, stores, reactor) grows with its cube. What works through a surface (nozzles, panels, radiators) grows with its square. So a large ship needs more radiators and turns slowly.
- A drawing with faults can still be kept: no computer, no engine, no gas, too little power, too much heat, and the like. It is a drawing, and the board says what it lacks. What is no drawing at all is refused: an unknown part, two parts on one collar, a part where it does not fit.
- The ready-made ones have working names: Prime (15.8 m, like the probe), Extractor, Sentry, Sentinel, Verdant, Pelagic, Genesis, Horizon, and a small Scout.
- The launcher can be drawn and weighs what it weighs. It does nothing yet.

## Building (`shipyard.hpp`, `dock_works.hpp`)
- One ship at a time. It takes its iron and heavy metal little by little as it grows, so no ship is too large for the dock's stores, and it stands still while there is none.
- Parts of the heavy ship go first, and so does the next probe in the ring. It goes before the factory's list, because the player ordered it. The control center leaves it 100 kg of iron.
- It can be called off until the first metal is in it. The berth keeps its own copy of the drawing.

## Saving
The yard in `orbit_v1` has gained an optional list `drawings`, at most twelve. It has also gained an optional `berth`: the drawing and the seconds of work done. Older saves load unchanged. A save with a drawing that the rules refuse is refused, and so is a ship with more metal or work in it than there was.

## Tests
- `ship_drawing_tests.cpp`: the numbers, the growth with size, faults, refusals, and that every ready-made drawing would fly.
- `yard_check.hpp`, in `docking_native_smoke.cpp`: keeping, changing and dropping drawings, and building one, in a real game and its save, in one step and in many.
- `test_design.gd`: the board, and a small ship built from it.

## Known limits
- A finished ship stays in its berth. It cannot be flown, taken apart or touched yet: other craft pass through it.
- Every ship is a line, and every part has one make. The owner wants later ships to look nothing like the probe: the plan says how that gets room.
- No controller support. Look and speed were checked with software rendering only, never on a real graphics card.
