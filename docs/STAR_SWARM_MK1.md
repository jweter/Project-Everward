# Star Swarm Mk I (design note)

Status: **built.** Not yet tried by a person or on a real graphics card.

Owner direction (January 1, 2027): the largest scale of building is round a whole star, to live on its
light, in steps of 0.1%, 1%, 10%, 50% and 90% (docs/BEYOND_PRIME_AND_ALIEN_CIVILIZATIONS.md, section 6).
Sun Collectors Mk I (docs/SUN_COLLECTORS_MK1.md) put twelve mirrors beside the dock. This slice goes to the
star itself, and ends near the first of those steps. All numbers are a versioned gameplay balance proposal (v1).

## Player view

- From level 3 of the control center, the sun station's card has **See your star**: the star, eight stones
  on their roads round it, and the station.
- The dock makes a **seed**: 400 kg of iron (150 kg more each time), 24 kg of heavy metal, 40 minutes. First
  twelve mirrors of your own have to fly.
- The player sends it to a stone. There it unfolds into a yard, which makes another like itself out of stone
  and sunlight. Two make four, and so on: the Pebble has room for 17 doublings, the Elder for more than 40.
- **The decision:** yards make yards, or yards make mirrors. What has become a yard is never a mirror. Turn
  early, and nearly the whole stone flies, but it takes very long. Turn late, and it is done soon with fewer
  mirrors. The screen says how long it would take now, and after one more doubling. Left alone, yards stop
  at half of the stone and turn by themselves.
- **Let time pass** keeps the star in sight, and the order can be changed while it runs.
- The light makes digging, building and thinking faster, all at once: 15% for every ten times more light.
  It also pushes the next seed farther, so four pairs of stones open one after the other.
- Four marks are celebrated: as much as all people on Earth use, then a billionth, a millionth and a
  thousandth of the star.
- From the dock, the mirrors are a band of glitter to both sides of the sun. It grows with them.

## The science, and where it is bent

- Film of 2 g/m². A stone's metal, spread that thin, covers so much of the sphere at its distance: that is
  the share of the star it can catch. Closer to the sun, the same metal catches more.
- A thousandth of the star takes stones of some 36 and 90 km. That is arithmetic, not balance.
- At 2 g/m² the sun gives back the energy of smelting a mirror within minutes to hours, so very fast
  doubling is not absurd. 430 s at one astronomical unit is a game's number all the same.
- Doubling time goes with the distance, not with its square: far stones would take days.
- Bent: waste heat, wear and traffic are left out. So is the delay of light for orders, up to 16 minutes.
- "All that Earth uses" is about 19 TW, the world's primary energy in 2024.

## Rules

- `star_swarm.hpp` holds it all, inside `Station`. `swarm_step_v1` uses exact growth over a step.
- `sun` in the save gains `swarm` when a seed was made. Older saves load unchanged. A save is refused when
  a stone holds more than its metal, when its yards grew faster than they can, when a seed went where there
  was no light to push it, or when nobody paid for it.

## Tests

`station_tests.cpp` (rules), `station_check.hpp` in the docking smoke test (orders, saving, forged saves) and
`test_star_swarm.gd`, which plays it through the screen's buttons from `star_save.json`.

## Next slices (proposed)

1. Heat, on the way to 1% of the star: built, docs/STAR_HEAT_MK1.md. Crowding comes after it.
2. What so much light is for: beams that push ships, and the yards of the first titans.
3. Other stars, from the worlds found with the observatory.

What its light can build: the great ships, docs/GREAT_SHIPS_MK1.md.
