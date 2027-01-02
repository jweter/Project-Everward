# Lakes Mk I

Status: **built; played by an automatic player, not yet by a person.** The slice after
[Warming Mk I](WARMING_MK1.md): the ice that melts has to go somewhere.

## Player view

1. **The water comes.** Once the ice of a rust world has melted, water gathers in the low ground. It
   takes an hour and a half of game time to rise, quickly at the narrow bottom and slowly at the wide top.
   A rover that stands in its way drives up to the shore by itself. Mills that stand in the bed float.
2. **A lake.** When the water stops rising this is celebrated, and a note keeps it.
3. **Dive and sow.** From then on X dives, and the lake can be read and sown as in [Seas](SEAS_MK1.md).
4. **Not everywhere.** About two landing places in five have low ground that holds a lake. A place
   with a house that somebody left behind stays dry, and so does one where something grows in the bed.
5. **Before that.** New mills can't be put where water will stand, and the game says why.

## What is real and what is not

- Real: water gathers in the lowest ground. Old shores and lake beds on Mars show that it once did there.
- Simplified: one level for a landing place, and no rivers. Only the largest water counts as the lake.
- Not real: the speed, as with the warming itself.

## Rules

- The ground never moves. `new_lake_fit` in `new_ground.hpp` finds one level for each landing place on a
  rust world: as high as it can stand with the lander and every sight dry and within reach, at least
  40 squares of 20 m, at most 38 m deep. Heights are measured from that level before the water comes, too.
- `risen` (0 to 90 game minutes) is saved with the world's warmth, and only once it is above zero.
  Older saves load as they are; their lakes start to fill when the game goes on.
- Worlds of the home sun keep their addresses and their places.
- Nothing is lost: where something was sown or sampled in the bed, no water comes.

## Code

| Part | File |
| --- | --- |
| Where a lake fits | `new_ground.hpp` |
| Rising, the shore, who is in the way | `new_warmth.hpp`, `new_worlds.hpp` |
| Test of the rules | `new_lake_tests.cpp` |
| The water drawn as it rises | `new_world_land.gd`, `living_shaders.gd` (`still`) |
| Played through | `test_lakes.gd` |

## Later

- Rivers and rain that feed a lake.
- Ice worlds, which need another way.
