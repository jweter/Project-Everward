# Dock Works Mk I (design note)

Status: **built.** Not yet tried by a person or on a real graphics card.

The finished dock makes workers of its own: diggers that live on the rock, and survey probes that
go and look at what else goes round the moon. It follows the owner's direction of Dec 24: drones
for specific tasks, survey probes that map, and orders for each of them.

All numbers are a versioned gameplay balance proposal (v1).

## Player view

- The NEXT card leads: a digger, a survey probe, then **G** sends the probe out. **T** passes the
  time and stops when something is made, when there is enough to make it, and at every arrival.
- When a survey probe arrives, the picture is its own eye. **L** goes round all eyes: your own, the
  stern's, the one on the rock, one low among the diggers, and each survey probe's.
- The Workers screen has a card for the dock: make workers, choose what to dig for, start or stop
  the survey, and a chart. A place nobody has visited is only a light with a height and an angle.

## Rules (`dock_works.hpp`)

- One thing is made at a time. A digger: 50 kg of iron, 5 minutes, at most three. Each digs as much
  as the dock's own arm, 0.2 kg/s. A survey probe: 45 kg of iron, 30 kg of gas, 7 minutes, at most two.
- The dock's stores pay first, then the probe if it is beside the rock. The probe keeps 20 kg of gas.
- Digging orders: ice and iron alike (45% gas, 35% iron), ice first (75%, 5%) or iron first (10%, 60%).
- The survey is one order for all probes. Each goes to what is nearest to it and nobody else is bound
  for, stays 15 minutes, and goes on. A way takes 30 minutes and more for angle, tilt and height. One
  probe needs about 7 hours for all four, two need under 4.
- While time passes, the computer keeps the probe where it is.

## What goes round the moon

Four bodies besides the first rock: a loose heap of dirty ice (140 m), a bare stone (45 m), the
largest (310 m), and a splinter of metal (70 m) with a trace of heavy metal. What they are and where
they came from is left open. Canon for the moon itself is untouched.

## Saving

`orbit_v1` has gained an optional `works`. Older saves load unchanged. A save is refused when the
dock and its workers used more than could have been dug, when two probes are bound for one place, or
when a place was seen that no probe can have reached.

## Tests

- `dock_works_tests.cpp`: costs, one at a time, sharing the survey, calling it off, forged states.
- `docking_native_smoke.cpp`: the same on a real game, with saves under way and forged saves.
- `test_dock_works.gd`: by the card's words to a full chart, the eyes, the Workers screen, a save.
- `test_guided_start.gd`: the same at the end of the whole game.

## Known limits

- The four bodies can be looked at, and freighters mine them ([Freight Mk I](FREIGHT_MK1.md)), but
  the probe cannot fly to them yet. They are drawn when an eye is
  there, not from the dock.
- Survey probes cannot be steered by hand. Diggers can ([Digger Drive Mk I](DIGGER_DRIVE_MK1.md)).
- All bodies are shaped from the same ground function, stretched and dressed differently.
