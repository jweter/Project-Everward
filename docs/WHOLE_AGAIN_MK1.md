# Whole Again Mk I (design note)

Status: **built.** Not yet tried by a person or on a real graphics card.

The wreck is the front of the probe. [Free Flight](FREE_FLIGHT_MK1.md) ends beside the rest of it.
Here the two become one again, and the game can be saved in orbit. Every later step up there
(haulers, builders, docks) stands on both.

All numbers are a versioned gameplay balance proposal (v1).

## Player view

- Beside the break the picture and the NEXT card say: **press G**. The flight computer flies the
  last metres. Any flight key takes the controls back.
- The stern has an eye of its own. While the halves come together the picture is that one, so
  the player sees their own probe from outside for the first time, coming in backwards.
- Joined, a card says what this brings. **Q** changes between the two eyes.
  Nothing lets go again: a key that undoes the joint would undo progress ([No Lost Progress](NO_LOST_PROGRESS.md)).
- It can be flown by hand as well: tail first, on the line, slow. The latches do not care who flew.

## Rules (`docking.hpp`)

- The computer helps within 12 m of the break and under 1 m/s. It goes round the hull, lines up
  3.2 m in front of the break with the nose away from it, and backs in at 0.12 m/s at the end.
  It flies the same jets on the same gas: at most 35 s and about 7 kg from anywhere near.
- The latches catch with 12 cm or less between the hulls, 40 cm off the line, ten degrees and 0.4 m/s.
  They then draw the halves together, 4.70 m between the middles.
- Joined, the petals the stern still has give up to 160 W, and the 90 kg of gas left in its tanks
  comes over at 3 kg/s, as far as there is room. That happens once.
- Joined, the controls do nothing. The simulation can still let go (springs push the wreck off), but no key does.

## Saving in orbit (`orbit_v1`)

The launch that led there, the flight, the scheme, and what is left in the stern. The climb itself
still cannot be saved. A save is refused without the launch's cast parts, with more gas than was
ever made (less the launch, plus what the stern gave), before the launch was over, inside
the stern, or latched to nothing.

## Tests

- `docking_tests.cpp`: 170 starts round the break, five ways of facing each; hands-on limits; latches.
- `docking_native_smoke.cpp`, on the played `orbit_save.json`: taking the controls back, joining, power, gas, letting go, saves and forged saves.
- `test_docking.gd`: the keys, the view, the words and a save, from a game saved beside the stern (`orbit_save.json`).
- `test_guided_start.gd`: from a new game to the joined and welded probe, by the words alone.

## Known limits

- Joined by the latches alone it holds still. Welded, it flies: [Whole Flight Mk I](WHOLE_FLIGHT_MK1.md).
- The stern's instruments and engine do nothing yet.
- Welding the break, and bringing goods up from the basin, came with [Hauler Mk I](HAULER_MK1.md).
