# Voyage Mk I (design note)

Status: **built.** Not yet tried by a person or on a real graphics card.

Until now only survey probes and freighters went to the four other bodies round this moon. With the
main engine mended (docs/FREIGHT_MK1.md) the whole probe can go itself, stand beside them and dig.
It is roadmap Phase 4 work: the player steers one machine by hand while the others keep to their orders.

## How it plays

1. After the first burn of the main engine, **J** opens *Where to*: every body a survey probe has
   seen, what it is made of, how long the way is, and what gas it takes there and back.
2. Picking one draws the road. The player turns the nose into three rings and holds **W** until the
   ship is fast enough. A ring fills as the speed builds.
3. The flight computer takes over. **T** lets the way pass. Time slows by itself when the place
   comes into view, and the ship brakes nose first (two doors turn the jet of the engine round).
4. The computer hands over a few hundred metres off. From there it is ordinary flight to real ground.
5. **H** sends the hauler to dig there. Ice becomes gas and iron goes to the bays, in that place's
   own shares. Heavy metal goes to the dock once the ship is home beside it.

Without enough gas to get home, the dock sends 100 kg after the ship. It takes as long as a survey
probe would, so nobody is ever stuck for good.

The NEXT card offers it after the first child has left. **J** works any time after the first burn.

## Numbers (v1)

| | |
|---|---|
| Speed to gain, and to lose again | 5 + 0.04 per degree round + 0.6 per km of height + orbital speed x sin(tilt/2) m/s |
| Snow heap, bare stone, great rock, iron splinter | about 9, 13, 26 and 41 m/s |
| Time | half of what a survey probe takes |
| Gas aboard before it leaves | both burns out, both burns home, and 25 kg to steer with |
| Drift allowed across the road | 30% of the speed along it |

The burns are gameplay balance in the shape of orbital mechanics: tilting an orbit is dear, going
farther round it is cheap. They are not a solved transfer.

## The ground

`voyage_ground.hpp` holds the shape of every place as one or two lumps of the first rock, stretched
and turned. The hull touches these, and the picture is built from the same lumps, so there is no
second description to drift apart. Wherever the ship is, that place's middle sits at `rock_centre_m`.

## Saves

`orbit_v1` gains an optional `voyage`, and `works` an optional `hauled_heavy_kg`. Both are written
only once the player has used them, so older games load and save as before. Loading refuses a place
nobody has seen, metal nobody dug, a ship inside the ground, and a hauler left behind on the way.

## Not built

- Choosing one's own road. The computer picks it, and only the burn is the player's.
- Landing. The hull floats beside the ground, and the hauler does the digging.
- A dock at any of the other places.

## Where it is drawn

A probe that waits days in orbit travels thousands of kilometres. The scene used to follow it, and
at that distance single precision moved the hull, the eye and the ground by up to half a metre
against each other: the picture shook, and the probe's own hull could stand in its view. Now the
ship is drawn where the engine stopped, and the ground below goes by instead (`run` in
`departure_view.gd`), once round the moon and over again.
