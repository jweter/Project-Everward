# Station Modules Mk I (design note)

Status: **built.** Not yet tried by a person or on a real graphics card.

The second slice of the station (the first is docs/CONTROL_CENTER_MK1.md). It serves STA-01 in
docs/expansion/ORBITAL_STATION.md: a boom grows out of the dock's ring, and the player decides what
hangs on it. All numbers are a versioned gameplay balance proposal (v1).

## Player view

- Every level of the control center opens one more place on the boom, up to six. The center's panel
  (**K**) shows the places as a row of hexagons: taken, open and still to come.
- Four modules can go there, in any mix:

| Module | What it does |
| --- | --- |
| Foundry | finds 2 kg of heavy metal in every ton of plain rock the dock's diggers bring up |
| Laboratory | the control center works its programs out 50% faster |
| Hangar | berths for 2 more freighters |
| Observatory | narrows down where to look for new worlds ([docs/NEW_WORLDS_MK1.md](NEW_WORLDS_MK1.md)) |

- The observatory is offered once the sky can be searched. A circle then shows where to look from the
  start; a second and a third make it smaller. It finds nothing by itself. **Search the sky** is on its
  card, and it helps just as much when the search is opened from **J**.
- The first module takes 300 kg of iron, every further one 150 kg more, and each 24 kg of heavy
  metal. The dock needs half an hour for one.
- A finished module waits outside the dock, and has to be brought to its place. The player can take
  the controls of the tug behind it, or let the tug do it alone, which takes half an hour more.
  The player can also take over from the tug half way.

## Flying one in

**W S** in and out, **A D** sideways, **R F** up and down, **E** lets go. The picture is from behind
the tug. Hoops of light lead to the place, a small sight shows how far off the middle it is, and
both turn green when the latches would take it. An axis nobody steers is brought to rest by the tug.

The latches take a module that is no more than 0.45 m off and no faster than 0.40 m/s. Otherwise it
is pushed back gently and the line under the picture says why. Nothing can be lost or broken.

## Rules

- `station.hpp` holds the rules, and `dock_works.hpp` the costs. The next module waits until the
  last one is in its place.
- `works` in `orbit_v1` gains an optional `station`. Older saves load unchanged. A save with more
  modules than the iron, the heavy metal, the time or the control center's level allow is refused.
- A flight by hand is not saved: a loaded game finds the module where the dock let it out. A tug that
  goes alone is saved with its progress.

## Tests

`station_tests.cpp` (rules), `station_check.hpp` in the docking smoke test (orders, a whole flight by
hand, saving) and `test_station.gd` (panel, keys, a refused and a good arrival, the tug alone).

## Next slices (proposed)

1. Standing orders for the whole fleet.
2. Power for the station (STA-02): sun collectors on the boom, then free-flying ones in orbit. This is
   the near end of the road to Solaris, the owner's goal of harvesting a whole star's light
   (docs/BEYOND_PRIME_AND_ALIEN_CIVILIZATIONS.md).
