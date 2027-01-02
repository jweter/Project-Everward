# Achievements Mk I (design note)

Since 27 December most upgrades open a screen of their own instead of the banner: see `UPGRADE_REVEAL_MK1.md`. The horns and the paper are the same.

Status: **built.** The owner asked for it on 2026-12-26: "every time you build an upgrade it's not
just a number improves, it should feel like an achievement! a big deal! bring out the horns and
cymbals and cheer for your progress!" How it sounds has been measured; nobody has judged the new sounds of
2 January 2027 by ear yet.

## What happens

When something the player built is finished, horns call, light rises, and on the cymbal clash a
banner lands under falling paper while a crowd cheers. The banner says what is new, what it means,
and the number that changed (before → now). A part of the probe lights up on the drawing of the
probe; anything else gets a medal.

- **Every upgrade counts:** instruments and parts fitted in Research, everything the fabricator
  makes, everything cast from the wreck, every building and worker, and in orbit the weld, dock,
  diggers, survey probes, freighters, silos, engine, factory, dish, new probes, a new body, and what
  the living world teaches. `achievements.gd` holds the list and the words.
- **Two sizes:** the ones that change what kind of machine you are (`GREAT`) get the long fanfare,
  with two more clashes and voices. The rest take turns with three short ones, one of them the
  *Return Signal* theme on trumpets.
- Several finished together share one banner: the greatest leads and the others are named.

## The player chooses the sound (2 January 2027)

The owner: "some people don't want to hear all of that every time, something nicer to hear but
still feels like a big deal." So there are seven sounds, and an eighth choice that takes turns:

| Choice | What it is |
| --- | --- |
| Horns and cheer | The first one, and still what a new player hears. |
| Warm horns | Soft horns in a large hall, over low strings. |
| Strings and voices | Strings and a choir that swell up, with a drum and plucked strings where they arrive. |
| Piano | Climbs, opens out, strings held under it. |
| Harp and glass | A harp swept upwards, glass bells where it lands. |
| Deep space | Breath, a low wave, wide slow light. |
| One great bell | The quietest. |
| A different calm one each time | All of them in turn, except the horns with the cheer. |

- None of the new ones has a crowd or cymbals. Each has two short forms that take turns and a long
  one for the great achievements. They are 2 to 4 dB quieter than the horns with the cheer.
- **Esc, Settings** has the choice, the volume, and two buttons to hear it. Choosing one plays it,
  even with sound off. **Power** has the same choice and volume.
- The choice belongs to the player, not to a save. Making it on a fresh start does not count as
  turning sound off, and neither does changing any volume: only M and the sound switch do.
- All of them land at the same moments (`upgrade_sounds.gd`), so the picture is the same with each.
  A new sound needs a line there, a maker in `make_sounds.py`, and its hits at those moments.

## Rules


- **It only watches.** Twice a second `achievement_show.gd` reads the native state and compares. It
  changes no simulation and adds nothing to a save.
- **A loaded game celebrates nothing.** What a save holds is taken as known. Changing bodies and
  back wins nothing twice.
- **It never keeps a button from the player.** Nothing in it takes clicks or focus. With the onboard
  computer open it uses the half of the screen where the pointer is not, thins out under the pointer,
  and goes at the next click or key, which still does what it was meant to do.
- It waits for story cards, photo mode and the problem report.
- **A fresh start hears the fanfares.** Everything else stays silent until M is pressed, as before
  ([Sound and Music](SOUND_AND_MUSIC_MK1.md)). A player who has turned sound off hears none, and
  they have a volume of their own. Music and machines step back while one plays.

## Adding an upgrade

Add a line to `achievements.gd`. `test_achievements.gd` fails if the fabricator or the furnace can
make something that has no words here.

## Not built

A page that lists past achievements. The sounds are computed by `tools/godot/audio/make_sounds.py`
like all others; there are no recordings of real players or a real crowd.
