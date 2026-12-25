# Flyer Mk I (design note)

Status: **built.** Not yet tried by a person or on a real graphics card.

The first worker that flies. The owner asked for drone workers with their own tasks, surveying
ones among them, whose controls you can take (Dec 24). It belongs to roadmap Phase 10's line of
specialised machines. It is also the first flight the player steers without leaving the basin.

All numbers are a versioned gameplay balance proposal (v1).

## Player view

- With the fan array cast, Recovery's Salvage list offers a flyer for 8 kg of metal. It needs the
  furnace tender, because it burns the gas from the tender's jar. F never spends metal on it.
- It stands on a pad near the furnace and fills up by itself.
- The Workers screen has its card: **Search the basin** and **Take its controls**.
- At its controls **Space** and **C** go up and down, **W/S** push and **A/D** turn. Let go and it hangs still.
  Arrow keys work too: left and right turn, up and down change height.
- The line in the middle says how high and how far it is, and for how long the gas lasts.
- Low on gas, it takes itself home. **E** sends it home at any time.

## Rules (`flyer.hpp`)

- Eight kilograms dry, 1.5 kg of gas, exhaust at 660 m/s as in every jet of this gas. Each step costs
  mass x push / exhaust speed, and just hanging there takes a push equal to the moon's gravity:
  about 1.7 g/s, or a quarter of an hour on a full tank.
- At most 1.2 m/s2, 3 m/s along and 1.6 m/s up or down. Standing on its legs it burns nothing.
- It always keeps the gas for the way back: the pushes and the time in the air, and a third more.
- Home is up to 8 m over the floor, across, and down. It needs no path round anything.
- It tells a rock from the ground within 9 m to either side. A search flies rows over both sides
  of the rift, and goes home for gas in between if it has to.
- Two crags are sunk in the sand up to their tops, Z on the near floor and X beyond the rift. The probe's survey, looking along
  the ground, misses them. The ice seam still needs three filters.
- From the air every crag is drawn, named or not. The probe's own eye shows only what was found.
- What it takes from the jar is recorded, and a save where it burned more than the jar held is refused.
- Saved while the player flies it, it is on its way home when the save is loaded.

## Tests

- `flyer_tests.cpp`: the cost of hovering, stopping, falling without gas, reaching home from anywhere, and rows that miss nothing.
- `flyer_check.hpp` in the native smoke: casting, filling, flight by hand over the rift, the way home, a whole search, saves and forged saves.
- `test_flyer.gd`: the card, the keys, the picture and what it finds, from a saved game (`flyer_save.json`).

## Known limits

- One flyer. It carries nothing yet.
- The NEXT card does not lead to it: it is an extra, not a step towards the launch.
- It cannot land and wait anywhere but on its pad: set down by hand it stays until you let go.
