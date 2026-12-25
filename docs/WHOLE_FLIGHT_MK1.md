# Whole Flight Mk I and the first rock (design note)

Status: **built.** Not yet tried by a person or on a real graphics card.

With the break welded, both halves fly as one craft. A dark rock goes round the moon with the
probe, 850 m off. The hauler mines it: ice for gas, iron to build with. This is the first step of
"drone workers get materials until you can mine asteroids".

All numbers are a versioned gameplay balance proposal (v1).

## Player view

- After the weld the controls are the player's again, with the same keys as free flight. A mark
  shows the rock, and one line says what to do next to reach it.
- The whole probe is heavy: it gathers speed slowly and stops slowly.
- Beside the rock and nearly still, **H** sends the hauler. The computer holds the probe where it
  is, and **T** passes the time. Time-lapse stops after the first load, then after every fifth.
- The hauler goes on until **H** calls it home. The Workers screen can send it too.
- **L** switches between the probe's own eye and the stern's.

## Rules (`whole_flight.hpp`, `hauler.hpp`)

- The craft: 900 kg of stern on top of the wreck and its gas, 2600 N ahead, 1300 N back, 420 N to
  the sides, exhaust at 3000 m/s. The thrusters are the stern's; the main engine stays cold.
- One way to the rock costs about 21 to 25 kg of gas.
- The rock is about 66 by 42 by 34 m with craters. Its surface comes from one function that the
  flight, the picture and the hauler all use.
- The hauler works from 40 m or nearer. A trip is 90 s over, 60 kg dug at 0.4 kg/s, 90 s back.
  45% of a load is ice and becomes gas, 35% is iron, the rest is thrown away. Gas that no tank has
  room for is vented and counted.
- The rock never runs out: a load is less than a millionth of it.

## Saving

`orbit_v1` has gained an optional `ship`, and `hauler` an optional `rock_kg` and `vented_kg`. Older
saves load unchanged. A save is refused when the ship is inside the rock, when it carries more rock
than its trips could bring, or when its gas is more than the ice held.

## Tests

- `whole_flight_tests.cpp`, `hauler_tests.cpp`: the craft, the rock and the loads.
- `docking_native_smoke.cpp`: weld, flight, mining, saves half-way and forged saves.
- `test_whole_flight.gd`: flown and mined by the words on screen; the hauler stands on the ground.
- `test_guided_start.gd`: from the weld to the rock and on by the card's words alone.

## Known limits

- One rock. What the iron builds came with [Space Dock Mk I](SPACE_DOCK_MK1.md).
- The orbit is not simulated for the rock: it keeps its place beside the probe's road.
- The rock does not turn.
- Going back to the basin with B still loads the save from before the launch.
