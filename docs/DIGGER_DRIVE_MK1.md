# Digger Drive Mk I (design note)

Status: **built.** Not yet tried by a person or on a real graphics card.

The player takes the wheel of a digger on the space rock and shows it where to dig. It carries the
owner's direction of Dec 24 ("we can switch control and set up the working instructions for each
drone") from the workers in the basin to the ones in orbit.

All numbers are a versioned gameplay balance proposal (v1).

## Player view

- **L** goes to the eye among the diggers. **F** takes the wheel of the digger in the picture. The
  Workers screen has a button for the same.
- **W S** drive, **A D** turn, **Q** takes the next digger. The picture is the digger's own eye.
- One line says where the nearest rich ground is: "Clean ice 8 m off, 46° to the left". What stops
  the digger is said too.
- **F** on the spot makes that its place. **E** lets go, and the digger crawls back to its old place.
- While the dock is short of material for a survey probe, the NEXT card mentions it.

## Rules (`digger_drive.hpp`)

- Four seams lie within reach, two of clean ice and two of bare iron. A digger on one brings up 0.4
  kg/s instead of 0.2, in the shares of the ice or the iron order, whatever the order for the rest is.
  On other ground nothing changes.
- 0.6 m/s over the ground. The cable reaches 22 m from the foot of the dock. Boulders, the dock and
  other diggers stop it. Twenty boulders have fixed places that the picture and the rules share.
- A digger that is driven, or is on its way, digs nothing. Driving needs the probe beside the dock and still.
- A digger nobody has moved behaves exactly as before.

## Saving

`works` in `orbit_v1` has gained an optional `spots`, written once a digger has been moved. Being at
the wheel is not saved: a loaded digger goes back to its place. A save is refused when a digger stands where it cannot,
or when more came up than could have.

## Tests

- `digger_drive_tests.cpp`: 24 ways out to the end of the cable and home again, seams, forged places.
- `docking_native_smoke.cpp`: by hand to a seam on a real game, with saves on the way and after.
- `test_digger_drive.gd`: the same by keys and the words on the screen; no unknown boulder in the way.

## Known limits

- Seams never run out.
- The survey probes and the freighters still cannot be steered.
