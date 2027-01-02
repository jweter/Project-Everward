# Old Wrecks Mk I

The first trace of other peoples in the game. Two ships drift locked together above the great rock:
one was grown by the Veyrith, the other set out of crystal by the Aethren. Names are working names.
The owner asked for both peoples on January 1, 2027. What is planned after this is in
[CIVILIZATIONS.md](expansion/CIVILIZATIONS.md).

Status: checked by native tests, an automatic playthrough and software-rendered pictures. Nobody has
played it by hand, and frame rate on a real graphics card is unmeasured.

## What the player does

1. Once the living world has been visited, the NEXT card speaks of two glints above the great rock,
   the second place of [the voyages](VOYAGE_MK1.md). On arrival they have a mark of their own.
2. **Y** points the way up to them. They hang 380 m above the middle of the rock. José does not fly
   there, because looking is the point.
3. There are seven things to find. Each is found by coming within 40 m, on the side it can be seen
   from, holding still and keeping the nose on it for five seconds.
4. Two of the seven are records that still run. One knocks three times, one blinks four times. The
   player answers by flashing the lamp (**Y**) as often, and then the record tells its story.
5. **O** opens the notes: what was seen, and beside it, kept apart, what the probe makes of it.

Nothing here has to be done. It opens no gate, and leaving is always possible.

| Found | What it shows |
|---|---|
| The dark hull | It was grown. It has rings like a tree and no seam. |
| A doorway | Worn in three places all round: three legs, and no up or down. |
| What still beats (a record) | It knocks in threes. Its pictures say the pale ship struck first. |
| Where the two meet | After the fight somebody on each side kept the other's ship together. |
| A room without a floor | Loops in fours on every wall: they floated and held on with four arms. |
| What still shines (a record) | It blinks in fours. Its pictures say the dark ship struck first. |
| Parts that never touched | Bows with air between them, once held by something that needed power. |

## What stays open

Why the two peoples fought, and who struck first. Each record blames the other, and the notes say
that both cannot be right. How the Veyrith have children is also undecided, and the species record
holds an empty field for it. A test holds the texts to this. Only the owner can settle these.

Two things here are Claude's invention and the owner's to change: that survivors of both sides held
the wreck together afterwards, and that it happened some sixty thousand years ago.

## How it is built

- `civilizations.hpp` has one plain record for each people: body, count, hull, signal, ship. The
  doorway, the loops and the number of beats all follow from it.
- `old_wrecks.hpp` has the shape of both ships as chains of points with a thickness. The hull of the
  probe touches these, and `old_wrecks.gd` draws its picture from the same points. Thin dressing such
  as gold threads and the torn lips round the heart stands up to 3 m outside what is solid.
- Rules are native: reach, side, stillness, looking time and the counting of flashes. The answer
  counts once two seconds pass without another flash. A wrong number does no harm.

## Saves

`orbit_v1` gains an optional `wrecks`: seconds looked at each thing, and which records were answered.
It is written only once something was looked at, so older games load and save as before. Loading
refuses unknown names, a look without a visit to the rock, and an answer to something never seen.

## Checks

- `everward_old_wrecks_tests`: shape, reach, side, counting, and refusing forged saves.
- `docking_native_smoke`: touching the wrecks, and saving and loading beside them.
- `test_old_wrecks.gd`: plays all seven finds and both answers, following only the NEXT card.

## Not built

- Anything of theirs to take home. What the pale ship knew can be built:
  [Floating Ring Mk I](FLOATING_RING_MK1.md).
- Living Veyrith or Aethren, their languages, or a choice between them.
