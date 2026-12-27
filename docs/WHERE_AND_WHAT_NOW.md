# Where things are, and what is happening now

From the owner's playtest of December 26: "we need a little better guide and more
visuals of what's happening while it happens and where things are spatially in
this world." He could not tell where the fabricator goes, which sample a test
needs, or how to get the damaged arm repaired.

## Where things are

- `rock_markers.gd` draws an amber box in the camera view on the spot of the
  next building ("FABRICATOR GOES HERE 3 m") and the names of those that stand.
  The places come from `CrashSite.BUILDINGS`. The player never picks a spot.
- `site_guide.gd` draws a small map in the corner of the camera view: ahead is
  up, the next building and the next specimen are marked. Rocks that have not
  been surveyed are never shown.
- The Map screen marks the same spot with a hollow square, "Goes here".
- NEXT adds a WHERE line when its step is about a building.

## What is happening now

`work_now.gd` reads the running job from the simulation: its name, what it does
and how much is left. `work_panel.gd` shows it with a small live picture under
the screen list, and `site_guide.gd` as a banner on the camera view.

## Which sample, in which words

- `plain_words.gd` turns stored names and refusals into words, for display only:
  `awakening-lot-02-fresh-04` is "Specimen 2, piece 4". Search still finds the
  stored name. A reason it does not know is shown as it came.
- One row for each rock, called by its material once tests show it: `docs/SAMPLE_NAMES_MK1.md`.
- In Research the sample NEXT asks for is first in the list, as "NEEDED NOW".
  Crushed and used-up samples go last. When the goal needs a sample that does
  not exist yet, a line under the list says what to do first.
- "BLOCKED" is kept for steps that lack something. A sample that only has to be
  put in the fixture is no obstacle: one press puts it there (`RESEARCH_STAGES.md`).

## The arm repair

The plan has five steps: optics, a specimen, the fabricator, a rock proven hard,
the repair. NEXT follows them, including the survey bot when the rock at hand
breaks at 750 N, and the mining bot when the cache lacks the proven rock.

A goal that is reached, or that the probe no longer needs, closes itself. The
card says so and goes on with the next useful step.

## Tests

`test_site_guide.gd`; `test_plan_walk.gd -- --project=arm`, which starts a new
game, obeys only the card until the arm is repaired, and checks that the needed
sample is first in the list.
