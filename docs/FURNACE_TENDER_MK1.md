# Furnace tender Mk I

A worker bot for the basin floor (roadmap Phase 4: worker bots, task control). A round trip over the rift burns about eight full furnace loads of gas. The tender does that fetching while the player explores.

## Player view

- With the furnace baking and 3 kg of drilled rock on board, press **F** beside it or use Recovery → Sun furnace: 3000 J, 90 s.
- It starts on the crag whose rock is in the hearth. Recovery sends it to another surveyed crag, or calls it home.
- It drives out, chisels up to 3 kg, comes back, takes out what has baked, loads the hearth and parks. When the next load is ready early it waits.
- Gas goes into a jar beside the hearth, 4 kg at most. The furnace's mark in the feed says how much is ready, and **F** brings it on board. The jar never fills the tank by itself: somebody has to come back. [Salvage Mk I](SALVAGE_MK1.md) casts a 10 kg bottle for it.
- It stops when the jar is full, when its crag is worked out, or when the first load shows that the rock is dry. Time-lapse keeps running while it works and stops when it does.

## Model (`furnace_tender.hpp`)

- Battery 14 kJ, charged only by its own panel (60 W in full sun) while parked. It never draws on the probe. A flat battery on the road charges where it stands, so it is late rather than lost.
- Driving: 0.10 m/s at 8 W. Chiselling: 0.5 kg per 30 s for 900 J. A visit to the hearth: 20 s, 100 J. It leaves only with enough for a full tray and the way home, and only in the morning, because it finds its way by eye.
- Range is 45 m of driving, which covers the whole floor on this side of the rift. The route is straight, or goes 1.1 m to one side of the furnace first when the hearth is in the way. It must be level, clear of rock and on the furnace's side of the rift.
- It waits for the wreck, for the arm at the hearth, and for anything standing in its way.
- The furnace stays the bottleneck. Three kilograms of outcrop E take two to three light cycles to bake, so the jar gains roughly 0.3 kg in that time.
- It carries a chisel of hull steel, so it does not use up a hard drill bit. Values are game balance.
- Loose stones on its road are nosed aside, and its belts print the dust. Both are drawn only. While it is out on a round the view marks it as TENDER and says what it is doing.

## Save

`furnace_tender_v1` holds its route, task, battery and cargo, and `basin-tender` is its body. Loads it took out carry `by_tender`, and `collected_tick` once the probe has the gas. Refused on load: a tender off its route or without its body, furnace or rock; rock the crag never gave up; gas in the tank that is still in the jar; an overfull jar or battery. Older saves load unchanged.

## Tests

`specimen_native_smoke.cpp` (`TENDER_NATIVE_PASS`: 24 light cycles alone, saved and reloaded in every state, seven forged saves refused), `test_furnace_tender.gd` (`FURNACE_TENDER_GODOT`) and `engineering_plan_checks.gd`.
