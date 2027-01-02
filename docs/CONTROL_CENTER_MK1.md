# Control Center Mk I (design note)

Status: **built.** Not yet tried by a person or on a real graphics card.

On January 1, 2027 the owner asked for a remote control center, once the player has left the crash
site, that can go on being developed, and for a station in orbit that becomes the new hub. This is
the first slice. The center sits on top of the space dock, so the dock starts to grow into that
station, and it is the one building in the game with no last level.

All numbers are a versioned gameplay balance proposal (v1).

## Player view

- Once the dock stands, **K** opens the control center's panel. Its first level takes 160 kg of iron
  and half an hour.
- The center is a room with windows, over the dock and the moon. In the middle stands the moon made
  of light, with everything that goes round it. **L** goes through the eyes, and this room is one.
- Every level can be seen from outside: a crown of aerials (2), a lit deck (3), two side rooms (4)
  and a mast with a scanner (5). Later levels have no new part yet.
- Five programs make one side of the work better for good:

| Program | Every step |
| --- | --- |
| Digging | the dock's arm and its diggers bring up 15% more |
| Building | the dock makes machines 25% faster |
| Flying | freighters and survey probes travel 20% faster |
| Stores | room for 300 kg more iron and 200 kg more gas |
| Study | programs are worked out 25% faster |

- A button opens the Fleet page (docs/expansion/OPS_02_COMMAND_IMPLEMENTATION.md), which lists everything
  in orbit and takes its orders. The center adds no second list.
- From level 2 the center can take up the next program by itself. It uses the iron of a probe beside
  the dock too, but leaves what the next level takes.
- The workers left at the crash site are listed there. "Take its controls" shows the basin from that
  worker's mast and lets the player drive it. Letting go comes back to orbit.
- A button that cannot be used says why beside it. Where only time is missing, "Wait for it" passes it.

## Rules (`control_center.hpp`)

- Level L takes 160·L² kg of iron and 30·L minutes, and from level 3 also 36·(L − 2) kg of heavy metal:
  one more full freighter load every level.
- Step n of a program takes 60·n kg of iron, 20·n kg of gas and 15·n minutes, before the gain of Study.
- The pace is meant: the owner wants goals in orbit to take real time. We read that as more to earn,
  not longer waits (not confirmed yet), so the metal is the goal and the clock stays shorter than
  earning it. More diggers, driving one to richer ground and sending freighters all bring it sooner.
- Each level allows two more steps of every program. One program is worked out at a time.
- Costs are paid when the work starts. While the probe lies beside the dock it pays what the stores
  cannot.

## Saving

`works` in `orbit_v1` gains an optional `center`. Older saves load unchanged. A save is refused when
its levels and programs took more iron, heavy metal or time than there has been, or go further than
the level allows.

## Tests

`control_center_tests.cpp` (rules), `control_center_check.hpp` in the docking smoke test (orders,
saving, forged saves) and `test_control_center.gd` (the room, its panel, driving a crash-site worker).

## Next slices (proposed)

1. An observatory on the station, to search the sky for new places and worlds. The seeded catalog in
   `astronomical_catalog.hpp` is the likely source of what it finds.
2. Standing orders for the whole fleet. Station modules with their own jobs are built:
   docs/STATION_MODULES_MK1.md.
3. Rock lifted from the crash site for programs of its own, and improvements to the ship itself.
