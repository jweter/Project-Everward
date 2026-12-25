# Salvage Mk I

What became of the sections you cut off (roadmap Phase 4: processing, fabrication). The flight core left 1000 kg of dead structure behind. It now lies on the basin floor, and it is the only refined metal in the basin.

## Player view

- Each section cut free slides down the talus and comes to rest on level floor clear of the ramp. The view marks it with the metal it still holds. Old saves get theirs when they load.
- Park beside one with the port arm's cutter fitted and press **F**: 3 kg of scrap per pass, 1200 J, 60 s. Plates disappear from it as they are taken.
- At the sun furnace **F** melts the scrap, 1 to 6 kg at a time, and takes out the metal. Six kilograms need about 6.4 MJ of sunlight, which is several light cycles. While there is metal in the hearth it cannot bake rock, and the tender waits.
- Three parts are cast there, once each:
  - **Road wheels**, 12 kg, 5000 J, 120 s. Top speed on level floor goes from 0.75 to 1.10 m/s.
  - **Gas bottle**, 6 kg, 3000 J, 90 s. It needs the furnace tender, and its jar then holds 10 kg instead of 4, so one visit can cover a return trip over the rift.
  - **Fan array**, 18 kg, 6000 J, 150 s. It adds up to 24 W ([Probe form Mk I](PROBE_FORM_MK1.md)).
- Once the ice seam is found, eight more parts for the launch: five rows of mirrors, a tender sled, a launch nozzle and a launch tank ([Departure Mk I](DEPARTURE_MK1.md)). Mirrors raise the largest charge from 6 to 54 kg, and the sled raises a cut from 3 to 12 kg.
- When collecting gas leaves the hearth empty and there is scrap on board, the scrap goes next. Recovery → Salvage has the same orders as buttons, Engineering lists the steps, and the NEXT card leads through them once the eye sees in full colour ([Guided start](GUIDED_START.md)).

## Model (`salvage.hpp`)

- The hearth can melt 105 kg of the engine, 264 kg of the debris shield and 225 kg of the tankage. The rest is not recoverable here.
- Melting takes 900 J/kg K over 750 K plus 397 kJ/kg, about 1.07 MJ/kg, from the same light as baking.
- Mass is followed all the way: scrap taken, scrap in the hearth, metal on board and metal in parts. Values are game balance.
- A resting place is one of eight fixed spots, the first that is clear of the probe, of other bodies and of the tender's road.

## Save

`salvage_v1` holds scrap taken per section, melts and cast parts. The sections are bodies `wreck-<section>`. Refused on load: a section that was never cut or lies elsewhere, more scrap than it held, a melt taken out early or overlapping a bake, metal or parts that do not add up, and the lots `scrap:` and `metal:` anywhere else. Older saves load unchanged.

## Tests

`specimen_native_smoke.cpp` (`SALVAGE_NATIVE_PASS`, `CAST_PARTS_NATIVE_PASS`, nine forged saves refused), `test_salvage.gd` and `engineering_plan_checks.gd`.
