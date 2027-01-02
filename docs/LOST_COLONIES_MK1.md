# Lost Colonies Mk I

Each of the two peoples once had a house on a world that goes round the player's own sun: the Veyrith
on a rust world, the Aethren on one of ice. Both were left in a single night. It is step 3 of
[the plan for other peoples](expansion/CIVILIZATIONS.md), on top of the
[generated worlds](NEW_WORLDS_MK1.md).

Status: checked by native tests, an automatic playthrough and software-rendered pictures. Nobody has
played it by hand, and frame rate on a real graphics card is unmeasured.

## What the player does

1. A record answered at the [old wrecks](OLD_WRECKS_MK1.md) names the world its people lived on: the
   chart and the notes say so, and which landing place. Without it, a house can still be found by
   landing there and looking round.
2. Keep the house in the picture for six seconds. By night that takes the lamp.
3. Three roots, or three threads of gold, run out from it. At each end, stop and hold still. Two are
   dead. One is alive, and knocks or shines.
4. It says three numbers over and over and leaves one out. The dots on the screen stay, so it can be
   counted without sound and without hurry. **K** knocks back, or flashes the lamp.
5. A wrong answer costs nothing and brings a clearer hint. The right one wakes the house: light runs
   along the roots, the torn skin glows, the crystal bows rise and hang free.
6. Awake, it shows what it remembers. In each house stands something the other people made.

None of it is needed to go on, and nothing there can be taken or broken.

## What it tells, and what it does not

Seen and guessed are kept apart in the notes. Both houses were left in one night, each with a ship of
the others in the sky. Neither was harmed. A Veyrith hall had grown arms round an Aethren crystal over
many years, and a Veyrith rib holds up a cracked Aethren bow. So the two lived near each other before
the fight at the wrecks.

Why it came to war, and who began, is for the owner to decide. A test holds the texts to that. The
gifts and the single night are this slice's own proposals, and the owner can change them.

## How it is built

- `lost_colonies.hpp` has every rule. The place follows from the seed of the worlds: between 150 and
  400 m from the lander, on ground a rover can reach, more than 45 m from the five sights, and with a
  straight road where there is one. Which end lives and which number is missing follow from it too.
- They count by their arms, as `civilizations.hpp` says: the Veyrith in threes, the Aethren in fours.
- `lost_colony.gd` is the look, the light and the voice. `lost_colony_words.gd` has the texts, the
  next step and the dots.

| | v1 |
|---|---|
| Looking | 6 s; the house from 48 m, what stands in it from 15 m |
| Listening | 3 s, standing still, within 5 m |
| Answer | counts 1.5 s after the last knock, at most 12 |

## Saves

`new_worlds` gains an optional `colonies`: whose, seconds looked and listened, answered. It is written
only once something was seen there, so older games load and save as before. Where the houses stand is
worked out again from the seed. Loading refuses a house nobody landed at, and an answer to something
never heard.

## Checks

- `everward_lost_colonies_tests`: 60 seeds of places and roads, the row, answers right and wrong.
- `docking_native_smoke` (`NEW_WORLDS_NATIVE_PASS`): saves, and forged ones.
- `test_lost_colonies.gd`: both houses from landing to the last find, led by the NEXT card alone.

## Not built

- Peoples made from a seed, with their own ruins (step 4).
- Anything to learn there and build into the ship.
- Veyra and Aetheris. These two houses are far outposts, not home worlds.
