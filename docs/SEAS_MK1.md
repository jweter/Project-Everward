# Seas Mk I

Status: **built; played by an automatic player, not yet by a person.** The slice after
[Growing Mk I](GROWING_MK1.md), for the owner's "repopulate oceans if we can learn it".

## Player view

1. **Learn.** As on land, nothing is taken. Having read the sea of the living world teaches iron and
   plankton, its leaves teach kelp, a mirror crab watched for long enough teaches how stone is made from
   water (reef), and the ribbons teach swimmers.
2. **Dive.** X puts the player into the lander's small diver, X again back into the rover. W swims where
   the eye looks, A and D turn, R and F go up and down. Each machine waits where it was left.
3. **Ask the water first.** Three samples, at least 80 m apart. What was found on land proves nothing
   about the sea.
4. **Feed it.** An empty sea is clear because it is starving. Keys 1 to 5 let something go: iron first
   (real plankton is often short of it), then plankton, kelp, reef and swimmers. A green shore feeds the
   water beside it, so growing on land helps.
5. **Balance.** Too much iron in green water blooms, rots and takes the air out of the water. Little and
   often is better. It clears by itself.
6. **A living sea** has swimmers in twelve squares. It goes on with nobody there. From orbit the coast is
   green.

Green water and a living sea are each celebrated, and the notes keep what was learned.

## Rules

`new_sea.hpp`, rules name `sea_minute_v1`: the same 47 by 47 squares of 20 m as on land, for those under
water, with iron, plankton, kelp, reef, swimmers and rot, stepped once a game minute together with the
land. Light falls off with depth; kelp reaches 20 m down, reef 14 m. The same save always grows the same
way. Saved as `sea` beside `grow` at a landing place, only once a diver was used. A save with something
the player could not have learned, or with a sea on another clock, is refused.

Without a green shore a living sea settles at fewer swimmers, because iron sinks and nothing brings more.

## Code

| Part | File |
| --- | --- |
| Rules and their test | `new_sea.hpp`, `new_sea_tests.cpp` |
| Calls | `dive`, `sow_sea`, `get_sea`, `get_sea_here`, `get_sea_map`, `get_sea_next`, `get_sea_plants` |
| The world under water | `new_sea_view.gd` |
| Words and list | `new_sea_guide.gd`, `new_sea_bar.gd` (both on top of those for growing) |
| Played through | `test_seas.gd` |

## Later

- Seas on worlds that were warmed first ([Warming Mk I](WARMING_MK1.md) melts their ice).
- Workers that tend, and harm by what does not belong.
- Larger animals for a sea that has been alive for long. They are not those of the living world.
