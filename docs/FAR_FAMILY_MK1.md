# Far Family Mk I (design note)

Status: **built.** Not yet tried by a person or on a real graphics card.

The first child used to leave and never be heard of again. Now it goes from place to place, writes
home, asks a question, and may make others. What its maker chose for it decides what it finds, what
it can do and how it writes. Every design has a version name and a number.

All numbers are a versioned gameplay balance proposal (v1).

## Player view

- About an hour and a half after the first child has left, the NEXT card says that it has written.
  **I** opens the letters: who they are, what they wrote, and the pictures they send.
- A letter is heard with a bare wire at first, and a picture takes hours to come in, line by line.
  The dock can make a dish (**G**, 160 kg of iron), which hears a thousand times as much.
- Whoever is first at a place names it. One child stops in front of the jets of a white moon and
  asks whether to fly through them. If it hears nothing, it decides for itself.
- A child can be asked to look closer, or to stay and build a dock. It answers. It is not steered.
- When nobody who left can reach the farthest place, the card says why, and the next one can be
  designed. The story goes on until somebody has told about the last place and the light beyond it.

## What the choices do (`far_family.hpp`)

| Better at | Effect |
| --- | --- |
| How far it goes | 1.3 times as fast everywhere, and the only one that reaches the last place on one tank |
| What it sees | Looks closer everywhere without being asked, and finds what is hidden |
| What it carries | Builds in half the time, and its parcels are twice as large |

| Told to | Effect |
| --- | --- |
| Look | Goes on as far as its tank allows, and reports |
| Build a dock | Stays at the first place with ice and iron. The dock sends parcels, and gives anybody who passes a second tank |
| Make others | Stays there too, and makes two more. Each is good at what its maker is not |

A closer look changes the place for everybody: a short cut through a ring, caves with iron walls, a
vein of heavy metal. Parcels go into the stores of the home dock; what has no room there is lost.
Five places, 6,000 to 190,000 km away. The family has at most twelve members.

## The science

- Ways are paid for with the rocket equation: gas, dry mass and the speed of the jet decide who can
  get where. A tank is filled from ice where there is ice.
- The rate of the link falls with the square of the distance: 4 bits a second at 6,000 km with a
  bare wire. Light takes 0.02 to 0.63 seconds; it is the narrow link that makes news slow.
- The places follow moons that are known to exist: one that keeps a ring in order, one so light
  that it must be hollow in part, one with jets of ice and a salt sea, one kept molten by tides.
- The moon the player woke on and its planet stay unnamed, as before.

## Version names (`ship_designs.hpp`)

- A probe has its own name, and the design it is built to has another. The wreck the player woke in
  is version 1. The first design is version 2, and no number is used twice.
- The game offers a version name that fits what the design does better. The player can write another.
- The same version name with the same strength builds that design again. With another strength it is
  refused.
- Every design remembers the version it came from, so the history is a family tree. A child that
  makes one unlike itself starts a new design, names it, and says so in its letter.
- Not built yet: a number for refits, renaming, and a screen for the whole history.

## Saving

`works` in `orbit_v1` has gained an optional `family` and `designs`, and `successor` and `body` an
optional `version`. Older saves load. A child that had already left sets out when the game is
loaded. Probes from before get a number each and stand as "Version 2, unnamed".

A save is refused when a child is where its tank could not take it, when a parcel or a letter does
not add up, or when a version is missing, used twice or older than the one it came from.

## Tests

- `far_family_tests.cpp`: all nine first children, the link, steps of any size, parcels, versions,
  forged states.
- `family_check.hpp`, in `docking_native_smoke.cpp`: the same on a real game, and an older save.
- `test_family.gd`: by the card's words alone from the first child's leaving to the last light, with
  `--better` and `--task` for another first child.
- `test_guided_start.gd`: the same at the end of the whole game.

## Known limits

- The letters are written, not generated: they differ by place, strength and task, but a second
  family says much the same as the first.
- A parcel arrives as a number. Nothing is seen flying to the dock.
- Nobody is ever lost.
