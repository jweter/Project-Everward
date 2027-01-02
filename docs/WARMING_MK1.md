# Warming Mk I

Status: **built; played by an automatic player, not yet by a person.** The slice after
[Seas Mk I](SEAS_MK1.md) and [Other Stars Mk I](OTHER_STARS_MK1.md): a cold, dry world is not a dead end.

## Player view

1. **Read it first.** On a rust world the card speaks of mills once its air, ground and depth are read.
2. **Build mills.** B has the rover put one up nine metres ahead, where its eye sees it. The rover makes
   the parts out of red dust by itself, a set every four minutes, two at most on board. Iron from home is
   not needed. Mills stand at least 60 m apart, and never at a house that somebody left behind.
3. **Tip it over.** Three mills warm it a little and then it stalls. With six, frozen carbon leaves the
   ground and does the rest: that is the tipping point, and it is real physics of cold planets.
4. **Water.** In four to seven hours of game time the ice under the sand melts. The sky turns from
   butterscotch towards blue, clouds come, and the ground can be sown as in [Growing](GROWING_MK1.md).
   It goes on while the player is elsewhere.
5. **Keep it.** The rods fall out of the air, so the mills must go on. They do that by themselves.

The first mill and the first water are each celebrated, and three notes keep what was learned.

## What is real and what is not

- Real: iron or aluminium rods about as long as the heat they catch are a proposed way to warm Mars by
  more than 30 K (Ansari and others, 2024, arXiv 2409.03925).
- Real: Mars itself has too little carbon dioxide left to thicken its air much (Jakosky and Edwards,
  2018). The worlds here are not Mars; each has its own store, made from its seed.
- Not real: the speed. Decades are hours here, so that it is playable.
- The air is still not one to breathe. That would take far longer, and is not claimed.

## Rules

`new_warmth.hpp`, rules name `warm_minute_v1`: rods, freed carbon and thaw, one step a game minute,
together with what grows. Only rust worlds. A world remembers that it was opened even if it freezes
again. Saved as `mills` at a landing place and `warm` at the world, only once there is a mill. A save
with mills closer than the rules allow, or warmth without mills, is refused.

## Code

| Part | File |
| --- | --- |
| Rules and their test | `new_warmth.hpp`, `new_warmth_tests.cpp` |
| Calls | `get_mills`, `build_mill`, and `warm` in `get_new_world` |
| Words and thermometer | `new_warm_guide.gd`, `new_warm_bar.gd` |
| The mill | `new_mill.gd` |
| Played through | `test_warming.gd` |

## Later

- Open water in the low places of a warmed world, and then seas.
- Ice worlds, which need another way.
- Workers that build and mend mills.
