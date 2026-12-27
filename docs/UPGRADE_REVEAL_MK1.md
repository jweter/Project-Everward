# Upgrade reveal Mk I

Jeremy, 26 December 2026: "I want to see what got upgraded when we upgrade things. it's so hard to tell. I need much more visual things."

An upgrade now answers three questions with pictures: what changed, where it is, and what it does better.

## The upgrade screen

`upgrade_reveal.gd`, opened by `achievement_show.gd` in place of the banner.

1. The probe (or the bot, building or furnace) stands in a dark hall. The place of the new part is a drawing in cold light.
2. The part flies in and locks on exactly when the horns land. Sparks, a flash, a glowing weld.
3. Beside it: its name, a moving before and after, one sentence, and what to try now.

- The game stands still meanwhile and goes on afterwards. The screen covers everything, so it never lies over a button that could still be pressed.
- Hold **B**: the same view without the part. Drag: turn it. **Space**: next new part, or back to the game. **Escape**: close.
- An upgrade of the eye compares one frame of the real feed as the old and the new eye see it. When it is dark outside both look at a test chart, and the screen says so.
- New mirrors throw their light on the hearth.
- Several wins at once queue up on the one screen.
- It waits up to 8 seconds for the probe to stand still. After that, and for small wins (`SMALL` in `upgrade_facts.gd`), the banner of `ACHIEVEMENTS_MK1.md` does the job.

## The Hardware screen

`upgrade_gallery.gd`: the probe in 3D with every fitted part named on it, and a picture of each thing built. What is not built yet is a drawing in light, in the place where it will go. A picture opens the part with its before and after, "Without it" and "Watch it again". The older drawing and the six mounts are behind "Mounts and plan".

## How it is put together

- `upgrade_subject.gd` finds the pieces an upgrade added, by copying the geometry that stands in the world. Nothing is drawn that is not there.
- `upgrade_studio.gd` is the hall: a viewport with a world of its own.
- `upgrade_facts.gd` has the words and the kind of picture; `upgrade_compare.gd` draws it. Numbers come from the simulation through `achievements.gd`.
- `probe_fittings.gd` has bodies for parts that were a plain box or could not be seen: collector wings, battery packs, sample rack, sieves, balance, gas tanks, nozzles. `station_tools.gd` does the same for the strong press and the reaction cell.

All of it only reads the simulation.

## Adding an upgrade

1. A line in `achievements.gd`.
2. A line in `WORDS` (or `SMALL`) in `upgrade_facts.gd`.
3. A case in `Subject.find` or `Subject.on_probe` that names its new nodes.
4. Its place in `ON_PROBE`, `ON_GROUND` or `IN_ORBIT` in `upgrade_gallery.gd`.

`test_upgrade_reveal.gd` fails when step 2 is missing, and when a part that is built in the test save cannot be shown.
