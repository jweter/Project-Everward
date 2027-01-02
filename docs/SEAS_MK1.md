# Seas Mk I (design note)

Status: **designed, not built.** The next slice after [Growing Mk I](GROWING_MK1.md), for the owner's
"repopulate oceans if we can learn it".

## Player view

1. **Learn.** As on land, nothing is taken. The sea of the living world teaches plankton, its leaves teach
   kelp, and the ribbon and the longback, once the player has been accepted among them, teach swimmers.
   Reef is learned from both: it needs plankton to eat and something that builds stone.
2. **A sea body.** The lander builds a small swimming machine, driven from the ship by radio like the
   bodies on the living world. It sees under water: red light goes first and nothing is far.
3. **Ask the water first.** Three samples again, now below the surface. Crust on the land proves nothing
   about the sea.
4. **Feed it.** A dead sea is clear because it is starved. Rain carries minerals down from ground where
   something grows, so a green shore feeds the water beside it. The player can also carry iron from
   the ship, which real plankton is often short of.
5. **Succession.** Plankton turns the water green and gives the first food. Kelp stands on rock where
   light still reaches. Reef grows slowly in warm, clear, shallow water. Swimmers come last, and only
   where there is enough to eat: too many, and they eat the kelp bare.
6. **Balance.** Too much iron at once gives a bloom that dies, rots and takes the air out of the water.
   Small amounts, often, are better.

From orbit the coast turns from blue to green. The first school of swimmers and a sea that keeps itself
going for a year of that world are celebrated.

## Rules to build on

- The same 47 by 47 squares as on land, on those under water, with their own numbers and their own rules
  name (`sea_minute_v1`), stepped once a game minute and saved beside `grow`.
- The sea body reuses `BodyMove::swim` of `living_bodies.hpp`, and the sight under water of `tune()` in
  `living_land.gd`.
- Swimmers that the player made are not the animals of the living world. They are simpler, and the notes
  say so.

## Later

Warming cold worlds and thickening thin air first; workers that tend; harm by what does not belong.
