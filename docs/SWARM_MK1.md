# Swarm Mk I

Very small craft of the player's own drawing, many at once. The ship carries them to a new world, lets them go into a ring round it, and they draw the map. Asked for by the owner on January 1, 2027: "very small probes to swarm a planet for scanning and then return to the ship".

## What the player does
- On the drawing board a ship can now be as small as size 0.1. Up to size 0.3 a second button stands beside "Have it built": "A swarm of 24". "Mite" is a ready-made drawing to begin from.
- The builder bot makes them one after another, before the ship in the berth. They hang in a rack beside the yard (X looks at them), and the dock fills their tanks. One swarm at a time. "Melt it down" on the yard desk gives the iron back, as much as the stores can hold.
- A swarm that is ready goes along to a new world by itself.
- In orbit: A and D lean the ring, F lets them go, T lets time pass, F leans a ring they already fly, R calls them back. The ship does not fly home without them.
- The map fills on the globe. Time that was let go stops when a landing place is wholly seen, when 60% of the map is there, or when a whole day brought nothing new.
- A place that was wholly seen tells what stands out there and how much of the ground grass could hold on to, before anybody lands.

## What the drawing decides
| In the drawing | What it does out there |
| --- | --- |
| Size | The eye: half the strip it sees is 30 degrees times the size, 9 at most. Smaller ones are lighter, so more of them fit: the rack holds 150 kg and at most 24. |
| Tanks | How steep a ring they can reach and still come back. |
| A dish | Radar: it sees by night and through haze, a strip 0.7 times as wide. |

An eye needs sun on the ground and clear air. Haze worlds and salt worlds hide their ground from it.

## The physics, and where it is made simple
- The speed of a round ring follows from the world's gravity and radius. Leaning a ring costs twice the speed times the sine of half the angle. The ship is high up and slow, so leaning before they go down is cheap; leaning down there is dear.
- The world turns under the ring, so every round draws new strips. A round takes 0.118 of the world's day, which is shorter or longer than gravity alone would give it. This is the one number that is bent for play.
- Going down and coming up cost 4% of the speed in the ring each, as if the thin top of the air, or a long patient spiral, did the rest.
- The ring does not drift, and the craft do not fail.

## Code
- `swarm.hpp`: the map (48 by 24 squares, one bit each), the craft, the ring, what they see. `swarm_step_v1` looks every 0.5 s of its own age, so one long step gives the same as many short ones.
- `shipyard.hpp`, `dock_works.hpp`: metal, work and gas. Gas that the ship gave on the way is counted in `lent_kg`.
- `NewWorldState::chart` holds the map. A place's `scanned` share (docs/GROWING_MK1.md) rises with the squares within 10 degrees of it.
- Saves: an optional `swarm` and `lent_kg` in the yard, an optional `chart` in a world. Older saves load unchanged.
- `swarm_ring.gd` (ring, lights and trails), `swarm_rack.gd` (the rack), the map in the globe's shader in `new_world_shaders.gd`, the panel in `new_world_over.gd`.

## Checked
- `swarm_tests.cpp`: 24 worlds, reach, light, haze, radar, one step against many, the map as text.
- `yard_check.hpp`: made, filled, saved, forged saves refused, melted down.
- `test_swarm.gd`: from the drawing board to the map and home, with saves at six points.
- Not checked: nobody has played it. The frame rate on a real graphics card was not measured.

## Next
- Swarms round worlds already known, and jobs other than looking: carrying seed, finding ore.
- Craft that wear out or are lost, with the yard making up the number.
