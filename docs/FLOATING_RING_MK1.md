# Floating Ring Mk I

The first thing the player builds from what another people knew. The Aethren ship among the
[old wrecks](OLD_WRECKS_MK1.md) held its bows with a field and never touched them. Eight blocks of
crystal now hold the jet of the player's own main engine the same way. It is step 2 of
[the plan for other peoples](expansion/CIVILIZATIONS.md).

Status: checked by native tests, an automatic playthrough and software-rendered pictures. Nobody has
played it by hand, and frame rate on a real graphics card is unmeasured.

## What the player does

1. Both finds are needed: the parts that never touched, and the answered record that still shines.
   Then the notes (**O**) have something to build, and the NEXT card says so.
2. It takes 60 kg of iron, from the ship and, beside it, from the dock. It is made in a minute while
   the player flies on.
3. The first burns try it. Once it has held for three seconds in all, the computer counts on it when
   it plans a way. Beside the dock, the dock's eye watches the first one.
4. From then on the line under the picture says how hot the ring is. After about eleven seconds
   without a rest it lets go and drops onto its seats, and the engine burns as it did before. It rises
   again by itself after nearly a minute.

It costs nothing to leave it alone, and it can never leave the ship without an engine.

## The science

Magnetic nozzles are real: a field guides hot charged gas, so the hottest part never meets a wall.
What the blocks are and how they float is fiction. Their heat is not. They take a share of the jet's
power and, in empty space, can lose it only by glowing.

| | v1 |
|---|---|
| Push, and speed of the exhaust | 1.3 times each, so gas is used at the same rate |
| Field | 400 W while it holds; gives up below 2 kJ in the battery |
| Heat taken | 5 MW, about an eighth of the jet |
| Stored | 60 kg at 800 J/kg K |
| Lost | by glowing from 6 m², emissivity 0.9, temperature to the fourth power |
| Lets go, and rises again | 1400 K, and 900 K |

The brake doors and the small jets gain nothing, and use as much gas as before, also while the ring holds. A voyage therefore counts one burn with the ring and
one without, about 13% more from the gas. To another world the computer turns the ship round, burns in
short pulses with pauses to cool, and has the full 30% both times.

## How it is built

- `float_ring.hpp` has every rule. `old_wrecks_log.hpp` holds the ring beside what is known of the
  wrecks, and checks that it was earned.
- `float_ring.gd` draws it in the axes of the stern, next to `main_engine.gd`, and goes along when the
  player moves into another body.

## Saves

`wrecks` gains an optional `ring`: iron paid, time made, temperature, whether it lies down, and the
proof. It is written only once the ring is ordered, so older games load and save as before. Loading
refuses a ring nobody could know about, one not paid for, and impossible heat.

## Checks

- `everward_float_ring_tests`: paying, making, heat, letting go, rising, power, pulses, forged saves.
- `docking_native_smoke` (`FLOAT_RING_NATIVE_PASS`): ordering, burning, and saving half-way.
- `test_old_wrecks.gd`: from the last find through the notes and the way home to the first burn.

## Not built

- What the Veyrith knew: a skin that heals. It waits until damage in space means something.
- The ring as a part in the [ship design tool](SHIP_DESIGN_MK1.md).
