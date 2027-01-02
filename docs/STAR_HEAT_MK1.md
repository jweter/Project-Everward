# Star Heat Mk I (design note)

Status: **built.** Not yet tried by a person or on a real graphics card.

Star Swarm Mk I (docs/STAR_SWARM_MK1.md) ended at a thousandth of the star. This slice leads past the
owner's next step, one hundredth, and brings the first obstacle that size itself makes: heat.
All numbers are a versioned gameplay balance proposal (v1).

## Player view

- Two more stones, far larger than the rest: **the Ember** (110 km) and **the Hermit** (250 km). A seed can
  be pushed there once the mirrors catch a thousandth of the star.
- Their yards double as always, until they are a thousandth of the stone. Then they are too hot: they work
  slower and slower, and doubling stops paying. Let time pass stops there and says so.
- **Grow fins** is the way out. The yards make plates that carry the heat away, enough for four times the
  yards there are, and then go on with what they did before.
- **The decision:** fins take time and metal, and are never mirrors. At the Ember, turning to mirrors at the
  first heat takes two days. After two orders of fins it takes three hours, and after three about one.
- The fifth mark is a hundredth of the star. Most of the Ember as mirrors is about three times that.

## The science, and where it is bent

- Heat leaves through the surface, and it is made in the volume. A stone ten times wider has a thousand
  times the metal and only a hundred times the surface, so the great ones overheat and the small ones do not.
- Radiators are the real answer: in empty space heat leaves only as light, so area is what counts.
- Bent: real yards this fast would overheat on the smaller stones too, and fins would have to be far larger.
  The threshold and the twentyfold effect of fins are a game's numbers.
- The sizes, the film of 2 g/m² and the share of the star they catch are arithmetic.

## Rules

- `SunStone.cools` is the share of a stone's metal that can be yards without fins; 0 means heat is no matter.
- `StarYard.pace()` is what the yards can keep cool over what there is, at most 1. It slows everything they make.
- A yard in the save gains `fins_kg` and `finning` only when there are fins. Older saves load unchanged.
  Saves are refused with fins on a stone that needs none, or more fins than any order could have asked for.

## Tests

`station_tests.cpp` (rules) and `test_star_heat.gd`, which plays the Ember through the screen's buttons from
`heat_save.json`, with fins, a save halfway and forged saves.

## Next slices (proposed)

1. Crowding: so many mirrors get in each other's light, and need roads of their own.
2. Beams that push the star sail: built, docs/STAR_BEAM_MK1.md. The yards of great ships are their own work (Great Ships).
