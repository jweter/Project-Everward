# Other Peoples Mk I

Round almost every other star, one world once had a people of its own. Nobody draws them by hand. The
seed of the star gives the world, the world gives the body, the body gives the voice, and all three
give the house. What they left sleeps, and wakes for whoever greets it in their own way. It is step 4
of [the plan for other peoples](expansion/CIVILIZATIONS.md), on top of
[other stars](OTHER_STARS_MK1.md) and [lost colonies](LOST_COLONIES_MK1.md).

Status: checked by native tests, an automatic playthrough and software-rendered pictures. Nobody has
played it by hand, and frame rate on a real graphics card is unmeasured.

## What the player does

1. Beside another sun, one world shines back too evenly. The chart and the NEXT card say so. From
   above, the ship sees straight lines and names the landing place.
2. There stand a house, a likeness of one of its builders, a slab with their marks, and a closed bud.
3. The bud sleeps. It can be greeted in three ways: **K** knocks, **L** flashes the lamp, **U** hums.
   Nothing says which is theirs. It can be read from the likeness (heavy hands, great eyes, horns)
   and from the air of the world: where there is none, nobody ever hummed.
4. A wrong greeting costs six quiet seconds and nothing else. Reading it right the first time earns
   its own achievement.
5. Awake, it counts in its own way and leaves one number out. The marks show how they counted. The
   same greeting, so many times, answers it.
6. The house lights up, shows what its pictures tell last, and a beam points to another star. That
   star is on the map from then on, with one dip already seen. Where the player has watched every near
   star already, it points to one of those the ship has not been to.

None of it is needed to go on, and nothing there can be taken or broken.

## How one follows from the other

| | What decides it |
|---|---|
| Body | low on many legs where things are heavy; tall on a few where they are light; coiled in a shell, without legs, by a sea; hung under a bag of light gas in thick air and low gravity |
| Speech | a knock always gets through the ground, but the hung ones never touch it; a flash needs clear air; a hum needs at least 0.3 bar |
| Counting | by their arms in steps, or doubling, or one more each time |
| House | the coiled grow shells; on hot worlds it is poured glass; the low lay stone; the rest spin masts and threads |
| Last pictures | the sky, few of them, the water, the cold, or the deep: only what that world can have had |

None of them has a human shape. In 98 stars tried by the test, 43 peoples were like no other in body,
limbs, speech, house and counting together, and every one could be reached by a straight road.

## What it leaves open

Where they went is not told. Their last pictures are shown as pictures, and the notes keep seen and
guessed apart. They are not the Veyrith or the Aethren, and nothing here touches the origin of that
war or how any people had children.

They have no name, no factions and no ships yet, and nobody of them is met alive.

## How it is built

- `other_peoples.hpp` has every rule. It uses the ground, the eye and the rhythm of
  `lost_colonies.hpp`, whose own houses did not change. `kin_at(seed)` gives the people of a star.
- `other_people.gd` is the look and voice, built on `lost_colony.gd`. `other_people_words.gd` has the
  texts, the next step and the dots.

| | v1 |
|---|---|
| Looking | the time of a lost colony; the house from 52 m, the likeness from 16 m, the marks from 14 m |
| Where | 200 to 290 m from the lander, on one of the first six worlds with a clear road |
| Quiet after a wrong greeting | 6 s |

## Saves

The worlds of a star gain an optional `kin`: seconds looked, greetings, whether it was answered, and
the star it pointed to. It is written only once something was done there, so older games load and save
as before. Loading refuses it round our own sun, where nobody landed, with an answer that had no
greeting before it, or with a star that is not on the map.

## Checks

`other_peoples_tests.cpp` makes the peoples of a hundred stars and checks the table above.
`new_worlds_check.hpp` holds our own sun free of them. `test_other_peoples.gd` plays it from the trip
to the star to the next star on the map, loads forged saves, and builds all 48 kinds of house and body.
