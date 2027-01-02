# Other Stars Mk I

Status: **built; played by an automatic player, not yet by a person.** The slice after
[Seas Mk I](SEAS_MK1.md), for the owner's "galaxies to explore". Light still wins: nothing here is
faster than it.

## Player view

1. **Look up.** After the first landing on a world of the own sun, J lists "Other stars": a map of the
   nearest suns, which can be turned.
2. **Watch a light.** A world that passes in front of its sun takes a little of the light, always after
   the same time. The player cuts the long recording into pieces that are laid over each other, and
   changes how many until the dips fall on one place. Half as many pieces show two dips, and the screen
   says so. After two wrong tries, or a minute, a mark shows where to look. Some stars are quiet.
3. **Make a sail.** Six petals of iron film, 150 kg each, made beside the dock.
4. **Go.** It is asked twice, because centuries pass. The ship sleeps while the sail is pushed by the old
   sun and braked by the new one. That takes about a minute of watching, less with T.
5. **Another sun**, with its own colour and size. The worlds seen from afar are on its chart, and the
   others can be searched for as at home. A stone of ice and iron beside the ship gives gas and iron, as
   there is no dock. Landing, rovers, growing and seas work as they do at home.
6. **Onward or home.** From there other stars come into reach, without an end. What was grown at home
   has gone on growing in the meantime.

The finished sail and every new sun are celebrated.

## Science, and where it is bent

| In the game | In nature |
| --- | --- |
| Worlds are found by folding the light of a star | The transit method, with the same old trap of half the period |
| Most stars are small and red | So they are |
| The sail reaches 1% of the speed of light, so 4 light years take 400 years | Needs a film far thinner than any made so far, opened close to a sun. An ordinary sail is slower |
| The sail brakes on the light of the new sun | Possible in principle; faint red suns brake poorly |
| The ship lives through centuries, and the player waits about an hour of game time | The mind slows its own clock. What repairs itself does so slowly |
| At least some nearby stars show dips | Seen from one place, only about one system in a hundred would |
| The worlds of a faint star are as warm as those of ours, but much closer to it | So they are. Their years are kept between a fifth and four times those at home |
| What was grown goes on for centuries | Bounded: at most 1500 minutes of growth are caught up at a return |

## Rules

- A star has the address of its place in the star catalog. Its worlds follow from its seed by the rules
  of [New Worlds Mk I](NEW_WORLDS_MK1.md), so the same save always finds the same worlds there.
- The worlds of the own sun, their addresses and places are untouched.
- `new_worlds` in the save is always the system the ship is at. The others, and the sail, lie in the
  optional `stars` object of `orbit_v1`. Older saves load unchanged. A save with a star that does not
  exist, a trip without a sail, or a system in two places is refused.
- The speed of the sail comes from `sail_share()` in the core, and a crossing keeps the speed it left with.
- Counts for celebrations (worlds found, landings, forests, seas) run over all suns.

## Code

| Part | File |
| --- | --- |
| A sun's facts, the stars near a place | `new_sun.hpp`, `new_stars.hpp`, `new_stars_tests.cpp` |
| Watching, the sail, the way and its saves | `star_way.hpp`, `star_way_tests.cpp` |
| Calls | `get_stars`, `get_star_light`, `get_star_sharp`, `mark_star`, `make_sail_part`, `cross_to_star`, `name_star` |
| The map and the light | `star_desk.gd` |
| The way and the new sun | `star_view.gd`, `star_scene.gd`, `star_shaders.gd`, `star_over.gd`, `star_guide.gd` |
| Played through | `test_stars.gd` |

For others: at another star `get_new_worlds` and `get_new_world` answer for that star, with the same
indexes. `our_sun` is false then, so whatever belongs only to the home sun must ask for it first.

## Later

- A faster way across: beams that push the sail are built, docs/STAR_BEAM_MK1.md. Ships made for it come later.
- Messages from home that took years to arrive.
- Double stars, and stars at the ends of their lives.
- Other galaxies.
