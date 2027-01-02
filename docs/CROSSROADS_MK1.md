# Crossroads Mk I

Until now the NEXT card never offered a choice between here and orbit (270 steps in the automatic walk, none of them
a decision). Now the player says once what comes first. Both ways reach orbit, and neither closes the other.

## The choice, once the first collector is on

- **See first**: lens, full colour, then the ground drive.
- **Move first**: ground drive and down the ramp with the old grey eye, then the lens.

- The card says "Choose" and leads to two pictures on the Ship screen, each with what it gives and what it costs.
- Until the first piece of either way is built, **Choose again** on the card takes the answer back. Work that has begun is kept.
- A player who picks a project in Engineering has already decided, and is not asked.
- A game with a lens or a ground drive is never asked.

## What the ways are worth (automatic walk, game seconds)

| | See first | Move first |
|---|---|---|
| Full colour | 18,775 | 27,131 |
| Ground drive | 23,445 | 15,173 |
| Thruster | 37,196 | 38,412 |

Moving first is a different trip, not a shortcut: the old eye finds nothing from the foot of the ramp, so the probe has
to drive on and look again, and it climbs back up for the lens.

A second crossroads is still wanted. Two were built, walked and dropped, because one way was simply worse:

- **Mirrors or the great sun fan** for the first metal. The fan took three slow melts, put orbit off by about ten game
  hours and spared no sleep.
- **Dig or build a second collector** after the thruster. The 8 W it adds is little beside the 50 W of the old fragment,
  the sleeps were as long as before, and the furnace came two and a half game hours later.

A choice with one right answer is not a choice. A second one needs two gains of its own.

## Save

`crossroads` in the opening checkpoint: `{"first": "eye"|"drive"}`, or `again` for an answer that
was taken back. Optional, so older saves load. Anything else is refused.

## Tests

`test_crossroads.gd` (from a saved game: asking, taking back, saving, both window sizes) and
`test_guided_start.gd`, which takes the first way; `-- --other-ways` takes the other way.

Not known: whether the choice feels like one. Only a person playing can tell.
