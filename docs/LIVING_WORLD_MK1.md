# Living World Mk I (design note)

Status: **built.** Not yet tried by a person or on a real graphics card.

The first planet with life: seas, weather, woods, seven kinds of animal, and seasons that come from
the lean of its axis. The player goes there with the whole ship, sets a rover down by a bay, and
learns what lives there by watching. Nothing there attacks, and nothing can be harmed or taken. What
the animals and the player will be to each other later is left open on purpose.

## How it plays

1. One of the family writes home about a blue light on a road of its own round the sun
   ([Far Family](FAR_FAMILY_MK1.md)). Then the NEXT card leads to it: **J** opens *Where to*, and *Look at it* turns the telescope there.
2. Ninety seconds of steady looking spread its light into colours. Oxygen, water, methane and a dent
   in the green show up one after another. **J** looks away, and what was gathered is kept.
3. The crossing takes gas for the engine and 180 kg of iron for the lander, which is made on the way.
   What is missing is named, and **T** waits exactly until it is there.
4. From high orbit the player sees the whole planet. **G** sends the lander down at the next sunrise:
   shell, parachute, jets.
5. The rover drives with **W A S D**, creeps with **Shift**, looks with the arrows or the mouse, and
   comes closer with **Z**. Holding an animal in the picture calmly fills a note. Coming too fast
   frightens it, and a frightened animal tells nothing.
6. **T** lets time run. It stops by itself when something can be watched that is not in the notes.
7. **N** opens the field notes. What was seen and what it may mean always stand apart. The player
   names the world there. **P** is a photo mode.
8. Two presses of **H** fly home. The rover stays, and the player can come back to it.

There are 28 notes: three for each animal (what it is, what it does, what the cold does to it), the
air, the sea, the leaves, and the four seasons. Once the player has watched the drifters come down at
dusk, the rover grows a balloon of its own (**B**) and can look from 46 m up.

## The animals

| | What it is | What it does | In the cold |
|---|---|---|---|
| Drifter | floating bell, 5 m | drinks from the bay at dusk | leaves in a line along the coast |
| Walking table | three legs, petals on its back | herd stands in a ring at night | shuts and waits in the snow |
| Ribbon | swimmer in schools | light runs down the school at night | goes on under the ice |
| Plume | fan in a tube on the shore | snaps shut when the ground shakes | puts a lid on |
| Mirror crab | eight legs, polished shell | comes to look at the rover | sits round the warm lander |
| Knife kite | six metres of wing | folds and falls on its prey | still flies |
| Longback | nearly forty metres | breathes, dives, travels | passes the other way |

## The science it stands on

- **Seasons come from tilt alone.** The axis leans 28 degrees and the bay lies 44 degrees north. The
  sun's height, the length of the day, warmth, snow, ice, leaves and animals all follow from that.
  The distance to the sun does not change.
- **Reading a planet by its light** is how it is done today. Oxygen together with methane is a strong
  sign, because each uses the other up.
- **Plum coloured plants.** Retinal takes in green light and leaves red and blue. It has been
  proposed that such life came before chlorophyll here on Earth (the "Purple Earth" idea). Teal
  plants in the shade live on what the tall ones leave over.
- **Dense air (2.6 bar) and little weight (4.6 m/s2)** make big floating and gliding animals likely.
- **Water** is densest a little above freezing and ice floats, so the bay stays alive under it.
- **Glowing surf** is made by small life that lights up when it is stirred, as on Earth.
- **The lander is baked first** and nothing comes back up, as planetary protection asks for.

## Honest simplifications

- A day lasts 20 minutes and a year 24 days, so one sitting can see a winter. The moon's clock is
  quick in the same way.
- The way over takes an eighth of that year, and the burns (80 m/s each way) are game balance and
  not a solved transfer.
- The ground is one bay. The rover hears the ship up to 460 m from the lander.
- The animals follow the clock and are not a population: nobody is born, eaten or lost.

## One source

`living_ground.hpp` (sun, weather, ground, trees), `living_beasts.hpp` (where every animal is and what
it does at any moment) and `living_world.hpp` (the trip, the rover, the notes) decide everything. All
of the first two is worked out from the time, so nothing of it is saved. The game only draws it: same
heights, same trees, same animals.

`living_view.gd` takes over picture, keys and pace while the ship is away or the telescope is on it.
`living_guide.gd` picks the NEXT line, `living_notes.gd` holds the words.

## Saves

`orbit_v1` gains an optional `world`, written only once the player has looked, so older games load and
save as before. Loading refuses a ship on its way to a light it never read, a lander nobody paid for, a rover in deep
water or beyond reach, notes made before landing, and names with other signs than letters, digits,
spaces and hyphens.

## Checks

- `living_world_tests.cpp`: sun and seasons, ground, animals, rules of the trip, refused saves.
- `living_world_check.hpp` in the docking smoke test: there and back in a whole game.
- `test_living_world.gd`: the trip in the game by what the card says, saves in every stage, a whole
  year, and all notes. It starts from `told_save.json`; `-- --grow` plays up to there first.

## Not built

- Sound of its own (wind, surf). The animals have voices since [Mk II](LIVING_WORLD_MK2.md).
- A second landing place, other climates, other living worlds.
- Animals that answer to the player came with [Mk II](LIVING_WORLD_MK2.md). Life that changes over the years.
- Frame rate on a real graphics card is unmeasured.
