# Freight Mk I (design note)

Status: **built.** Not yet tried by a person or on a real graphics card.

The survey gets a purpose. Freighters bring metal home from the places the probes found, and the
heavy metal in one of them mends the main engine, which has been cold since before the player woke.

All numbers are a versioned gameplay balance proposal (v1).

## Player view

- When the chart is full, the NEXT card leads: **G** makes a freighter, **G** sends it, **T** passes
  the time until its load is home, **G** mends the engine. Then the card says how to turn along the
  rock, and to hold **W**.
- The first burn is seen from the rock, whose eye closes in on it. After that the choice of eye is
  the player's again.
- The Workers screen makes freighters and gives each one its own destination, or rest. The chart
  shows where they are. A survey probe beside the same body sees the freighter at work.

## Rules (`dock_works.hpp`)

- At most two freighters. One takes 80 kg of iron, 40 kg of gas and 8 minutes.
- An order holds until it is changed. A freighter told to rest finishes the trip it is on.
- Each trip takes 20 kg of gas from the dock's stores and brings 400 kg. The dock holds that gas
  back while a freighter waits for it. Loading takes 500 s, the way as long as a survey probe's.
- A load is what the body is made of. From the iron splinter that is 36 kg of heavy metal, exactly
  enough for the engine, and the trip takes 4.1 hours, about a minute and a half at 150x.
- The new throat takes 36 kg of heavy metal, 150 kg of iron and 15 minutes, with the probe beside
  the rock.
- A mended engine pushes about four times as hard forward, and gets about half as much again out of
  each kilogram of gas. The other jets stay as they were.

## Saving

`works` in `orbit_v1` has gained optional `freighters`, `trips` and `engine`. Older saves load
unchanged. A save is refused when more trips were made than there was time for, when an engine was
mended with metal nobody fetched, or when a freighter is bound for a place nobody has seen.

## Tests

- `dock_works_tests.cpp`: costs, legs, the dock's reserve, orders, forged states.
- `freight_check.hpp`, in `docking_native_smoke.cpp`: the same on a real game, saved under way, with
  the same end in one step and in many, and the engine's push and use of gas measured.
- `test_freight.gd`: by the card's words from a full chart to the first burn.
- `test_guided_start.gd`: the same at the end of the whole game.

## Known limits

- A trip cannot be watched from start to end: a freighter is seen leaving, at work and coming home.
- Freighters cannot be steered by hand, and bodies do not run out.
- The probe itself still has nowhere farther to go. Somebody else does: docs/FIRST_SUCCESSOR_MK1.md.
