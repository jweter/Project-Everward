# Sun furnace Mk I

The first piece of industry the player places for themselves (roadmap Phase 4: power production, refining, construction). It bakes gas out of rock with sunlight, so filling the tank for flight no longer depends on a 45 W array.

## Player view

- On the basin floor, with 8 kg of any drilled rock on board, press **F** or use Recovery → Sun furnace. The port arm builds a stone hearth under 4 m² of the wreck's own foil: 4000 J, 120 s.
- Hearth and tender are built from known-dry rock first, then unmeasured rock, and gas-bearing rock last. The storage cache hands over its richest measured rock first.
- The player picks the spot. There is foil for one, so it belongs near rock with gas in it. It is refused on the spine, on the ramp, near the ramp's foot, on uneven ground and against rock.
- **F** beside it does whatever is due: loads up to 9 kg, or collects the gas and reloads. Each visit costs 300 J and 20 s.
- It bakes by itself in daylight while the wreck drives, surveys or sleeps. Its mark in the feed shows how far it is.
- The first load of an unmeasured rock measures its gas. Rock known to be dry is refused.

## Model (`sun_furnace.hpp`)

- Heat = 4 m² x 60% x the light curve: 2400 W at noon, nothing at night, 360 kJ per 600 s cycle.
- Heat needed and gas gained use the same formulas as the sealed fixture (`bulk_degassing.hpp`). Three kilograms of outcrop E take about 26 minutes with nights and give 318 g.
- Rows of cast mirrors add up to 96 m² to the dish ([Departure Mk I](DEPARTURE_MK1.md)).
- For scale: the fixture bakes 0.125 kg of the same rock per batch from the battery.
- Limits: only daylight counts, one load at a time, and somebody has to come back for it. [Furnace tender Mk I](FURNACE_TENDER_MK1.md) does the reloading, but not the collecting. [Salvage Mk I](SALVAGE_MK1.md) melts metal in it.
- Values are game balance. Mirror losses, re-radiation and the cold trap are folded into the 60%.

## Save

`furnace_v1` lists each load: rock, mass, when it went in and when it came out. Progress is never stored; it is the exact integral of the light between two times. A `furnace` entry in `opening_structures` and two static bodies place it. Refused on load: a load taken before the light could have baked it, rock its outcrop never gave up, a load without a furnace, two loads at once, or one from the future. Older saves load unchanged.

## Tests

`specimen_native_smoke.cpp` (`SUN_FURNACE_NATIVE_PASS`), `test_sun_furnace.gd` (`SUN_FURNACE_GODOT`) and `engineering_plan_checks.gd`.
