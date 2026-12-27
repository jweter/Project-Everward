# Hauler Mk I (design note)

Status: **built.** Not yet tried by a person or on a real graphics card.

The probe's two halves are latched together in orbit ([Whole Again](WHOLE_AGAIN_MK1.md)), and
everything the workers make is still down in the basin. The hauler is the first machine that
carries it up: a small lander that was stowed on the stern all along.

All numbers are a versioned gameplay balance proposal (v1).

## Player view

- Joined, the card says to **press H**. The hauler drops off the stern and burns away, and the
  stern's eye follows it. **T** passes the time until it is back.
- It cuts plates from every section that lies in the basin, also from the niobium and steel the sun furnace cannot melt. A game that melted nearly all it could still finds its plates.
- It brings 60 kg of the wreck's old hull. **G** then welds it over the break, strap by strap.
- Welded, the two halves are one hull and can no longer let go. H now fetches gas from the
  furnace's jar.
- The Workers screen has a card for it: plates or gas, keep going or one trip, call it off.

## Rules (`hauler.hpp`)

- 40 kg dry, 40 kg of gas in its own tank, 60 kg in the hold. It fills up from the probe and
  always leaves the probe 10 kg.
- It lands and leaves only as the basin passes below, once an orbit (about 93 minutes at this
  moon's size). The way down or up takes 20 minutes.
- Down costs about 13 kg of gas, up with a full hold about 21 kg. A trip for gas therefore needs
  at least 50 kg in the jar; with less it says so and stays.
- Plates come out of the same hull the scrap cutter uses, gas out of the same jar the tender
  fills. Neither is made twice.
- The weld takes 60 kg of plates, 100 W and five minutes.

## Saving

`orbit_v1` has gained an optional `hauler` and `weld_s`. Older orbit saves load unchanged. A save
is refused when its gas, jar or scrap does not add up with what the hauler carried.

## Tests

- `hauler_tests.cpp`: the burns, the timetable and what it refuses.
- `docking_native_smoke.cpp`: a whole trip for plates, the weld, gas, saves and forged saves.
- `test_hauler.gd`: the keys, the view, the words and the Workers card.
- `test_guided_start.gd`: to the finished weld by the card's words alone, once with a save while
  the hauler is down in the basin.

## Known limits

- Mining beside a rock came with [Whole Flight Mk I](WHOLE_FLIGHT_MK1.md).
- There is one hauler, it cannot be steered by hand, and its landing in the basin is not shown.
