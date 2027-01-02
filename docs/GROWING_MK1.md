# Growing Mk I (design note)

Status: **built.** Checked by native tests, an automatic playthrough and software-rendered pictures.
Not yet tried by a person or on a real graphics card.

On January 1, 2027 the owner asked that the player learns "to mine but also to grow. Plant forests and
repopulate oceans if we can learn it". This is the first half: land. It is built on
[New Worlds Mk I](NEW_WORLDS_MK1.md). Seas come next.

All numbers are a versioned gameplay balance proposal (v1).

## Player view

1. **Learn.** Nothing is taken from the living world. What the player reads there teaches how a seed is
   written: the sea gives the crust, the leaves give moss, a spring or summer gives grass, and an autumn
   and a winter give the two trees. A seed that is not known yet says what is missing and where to learn it.
2. **Ask first.** Only on a *sleeper* world (seas and air, no life). The rover takes three samples, at
   least 80 m apart, by standing still for 5 s. Until all three are silent nothing can be sown.
3. **Sow.** Keys **1 to 5**, or a click on the seed, where the rover stands. A panel shows the land round
   the lander, damp and soil here, and for each seed whether it would take, or why not. The rover makes
   one packet of seed a minute and carries twelve at most.
4. **Succession.** Crust holds on to bare rock. Moss needs crust. What dies becomes soil. Grass needs a
   little soil, trees need more. Each spreads by itself, and a wood brings rain to drier ground.
5. **Mix.** Every two hours a sickness looks for a wood of one kind and takes most of it. Where two
   kinds stand together it does not get through.
6. **Come back.** It all goes on while the player is elsewhere. Twelve squares of wood are a forest. What
   is green can be seen from orbit, as a stain on the globe.

The card names the next thing to do, where the next good ground is, or what it is waiting for. **T** lets
time pass and stops when another seed would take. The first green ground and the first forest are
celebrated, and the notes tell the story.

In the automatic run, always doing what the card says, the forest stood after about six hours of game
time and six minutes on screen.

## The science, and where it is bent

- The order is the real one: crusts of microbes, then moss, then soil from what dies, then grasses and
  trees. Rain washes soil from bare ground. Each seed has a damp and a warmth below which it rests.
- Checking for life first is what planetary protection asks for. A world with life of its own cannot be
  planted over in this game.
- Bent: soil takes centuries and a tree takes decades. Here it takes hours.

## Code

- `new_growth.hpp`: 47 by 47 squares of 20 m round a lander, six numbers each (five kinds and soil),
  stepped once a game minute whether or not anybody is there. The same save always grows the same way.
- Saved as `grow` on a landing place in `new_worlds`, with its own rules name (`grow_minute_v1`); older
  saves load unchanged. Growth that the rules could not have made is refused.
- `new_growth_view.gd` draws it, `new_growth_bar.gd` is the panel, `new_growth_guide.gd` has the words.

### Scanning a place from orbit

[Swarms](SWARM_MK1.md) raise it by themselves, square by square. For swarms of small craft: `sim.scan_new_site(world, site, share)` with a share from 0 to 1. The ship has
to be at that world. The largest share is kept. `sim.get_growth(world, site)` gives it back as `scanned`,
and at 1 also `finds` (the five things worth finding) and `good_ground`.

## Not in this slice

- **Seas:** minerals, plankton, kelp, reefs, swimmers: [Seas Mk I](SEAS_MK1.md).
- Warming a cold world first, and thicker air for a thin one.
- Workers that sow and tend while the player is away; a laboratory for trying seeds before they go out.
- Species that are harmful where they do not belong, and worlds with life that need help.
