# New Worlds Mk I (design note)

Status: **built.** Checked by native tests, an automatic playthrough and software-rendered pictures.
Not yet tried by a person or on a real graphics card.

On January 1, 2027 the owner asked for worlds and galaxies made by rules, to explore, and for a player
who learns "to mine but also to grow. Plant forests and repopulate oceans if we can learn it". This is
the first slice: worlds round the home sun that can be found, reached and driven on. Lanes SCI and GAL
of the [expansion program](expansion/README.md); growing life (LIF) is built on top of it.

All numbers are a versioned gameplay balance proposal (v1).

## Player view

1. Once the family's letter about the living world has come, **J** has another row: *Is there anything
   else out there?*
2. **Search the sky.** Two pictures of the same stars are shown one after the other, as Pluto was
   found in 1930. Stars stand still, a few change their brightness, a few specks are in one picture
   only. The dot that jumps is a world. A wrong click says what it was. After three, or after a while,
   a circle narrows it down.
3. What is found stands on a chart of the sun, with the time there, the gas and the iron. There are
   eight to find, and every game has its own.
4. The whole ship goes. The voyage takes 30 to 100 minutes of game time; **T** lets it pass.
5. In orbit the player chooses one of three landing places (**1 2 3** or a click). A lander takes
   180 kg of iron and waits for light to land by.
6. On the ground a rover reads the air, the ground, and, 60 m from the lander, what lies below it, and
   finds five things worth finding. The card names the next one, how far it is and on which side.
7. The rover stays. The player can name the world, come back to any rover, or land at another place.

Kinds: ember (lava), salt, sleeper (seas and air, but no life), rust, ice and haze. A sleeper, a rust
and an ice world are always among the first three. None has life, and none has anything made by others.

## The science, and where it is bent

- Warmth follows from the distance to the sun, how bright the ground is, and a fit for how much the
  air keeps in. A sleeper world's air is worked out from the warmth its water needs.
- Years follow Kepler's third law. Weight follows from size and density. Worlds without air have black
  skies by day and stones with hard shadows, and their landers come down on jets alone.
- Ice and haze worlds circle a great planet and always show it the same face, so it stands still.
- Bent: days last 13 to 35 minutes, voyages are far too short, and the sun is drawn a little larger.
- Nothing goes faster than light. Other stars need bigger ships and come later.

## How a world keeps its identity

A world is never saved as a shape. The save holds one seed, drawn when the sky is first opened, and
what the player did. Everything else is made again from the address:

`worlds:v1/seed:<seed>/home/world:<0 to 7>` is `NewWorldFacts::address` (`new_world_facts(seed, i)`).
A landing place is `NewWorldFacts::sites[0 to 2]`, and its own number is `NewSiteFacts::seed`. Both are
stable for version 1. `new_worlds_tests.cpp` pins one world, so a change that would move the ground
under a saved rover fails a test; such a change needs a new version beside the old one.

## Code

- `new_ground.hpp`: the generator. `new_worlds.hpp`: what is saved, the search, the trip and the rover.
  Saved as the optional `new_worlds` object in `orbit_v1`; older saves load unchanged.
- A lander's iron stays on the dock's iron ledger, so none is lost or made.
- `new_world_view.gd` and the other `new_world_*.gd` files show it, on the base of the living world's.

For an observatory, two calls on `host.new_world_desk`:

- `open_search()` opens the two pictures; false if the sky cannot be searched now.
- `sees_better(share)` from 0 to 1 narrows down where to look. It finds nothing by itself.

## Not in this slice

- Scanning a place from orbit (for swarms of small craft), with a share from 0 to 1.
- **Growing:** seeds written from what the living world taught, a check that a world is lifeless, then
  crust and moss, soil, grass and groves. Mixed forests stand storms that kill a single kind.
- **Seas:** minerals, plankton, kelp, reefs, swimmers. Cold worlds need warming first.
- Worlds that change while the player is away; workers that tend what grows; the harm a strange species
  does to a world with life of its own.
- Other stars, then other galaxies, with no last one.
