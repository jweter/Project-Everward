# Star Beam Mk I (design note)

Status: **built; played by an automatic player, not yet by a person or on a real graphics card.**

What the light of the star is for, beyond quicker work at the station: it pushes the sail of
[Other Stars Mk I](OTHER_STARS_MK1.md). All numbers are a versioned gameplay balance proposal (v1).

## Player view

- As soon as mirrors fly ([Star Swarm Mk I](STAR_SWARM_MK1.md)), the star screen has a **Sail beam** button.
- Some of the mirrors gather into a lens beside the station, in four steps of half an hour. They are
  taken from the stone with the most mirrors, and catch no more light for the station.
- **The decision:** the first lens takes about a third of the Pebble's mirrors. Later it is next to nothing,
  but each step needs sixteen times the mirrors of the one before, so it grows with the swarm.

| Lens | Film | Sail | Reach |
| --- | --- | --- | --- |
| none | | 1% of the speed of light | 12 light years |
| 1,000 km | 1.6 million t | 2% | 15 |
| 4,000 km | 25 million t | 4% | 18 |
| 16,000 km | 400 million t | 8% | 21 |
| 64,000 km | 6.4 billion t | 16% | 24 |

- The map of other stars gains four far ones for each ring, and every way is shorter: fewer years, and a shorter sleep.
- The lens stands at the home sun. It helps on every way that begins or ends there. Between two other
  stars the sail is as slow as before.
- Each ring is celebrated, and lens and ray can be seen on the star screen.

## The science, and where it is bent

- Robert Forward described this in 1984: a lens some 1,000 km wide, far out, keeps a laser on a sail over
  light years. A lens holds a beam together over a distance that grows with its width.
- A sail can only take so much light before it melts, so more power does not help. Pushing for longer does:
  speed grows with the square root of the distance, so a lens four times as wide gives twice the speed.
- On the way home the beam brakes the sail. Going out, a part of the sail would have to come off and send the
  light back to brake the rest. Forward proposed that too; the game does not show it.
- Bent: sunlight is not a laser, and mirrors alone could not hold it together that well.
- Light still wins. The sail never comes near its speed.

## Rules

- `StarSwarm.lens` counts rings, `lens_s` is what is left for the next, and `StarYard.lens_kg` is the film a
  stone gave. Film is conserved. What the lens once caught still counts for the marks and for seeds that left.
- `sail_share(to)` in the core holds the speed; a crossing keeps what it left with.
- The save gains `lens`, `lens_s` and `lens_kg` only when there is a lens. Older saves load unchanged. Saves are
  refused when the film does not fit the rings, when there was no time for them, or when a sail is faster than
  the beam allows.

## Tests

`station_tests.cpp`, `star_way_tests.cpp`, and `test_star_beam.gd`, which grows all four rings through the
buttons of the star screen from `heat_save.json`.

## Next slices (proposed)

1. Crowding: so many mirrors get in each other's light, and need roads of their own.
2. Mirrors at another sun, so that there is a beam at both ends.
