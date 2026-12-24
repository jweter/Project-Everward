# Guided cold start

Part of roadmap R5 (candidate verification from a fresh start). The owner's
December 19 session stopped because the screen did not say what to do next.

**Rule:** a new player who does only what the NEXT card says must never stall,
repeat a step for nothing, run the battery flat or lose work.

## What the card covers

First eye, first specimen, solar collector, ground drive, the ramp and basin,
a survey that finds new rock, the way home, a specimen hard enough for a drill
bit, the storage cache, the research station and the mining bot at work. Then
the fabricator, the survey bot, proving a rock hard, and the first three
fabricator upgrades: cache wall, hard-faced bit and wider bot trays.

- Work that would outlast the battery is held back until it is charged.
- A blocked step names the action that clears it: finish the arm job, release
  the fixture, unfold the arm, drive back, wait for daylight.
- Specimens that can no longer answer a question are not suggested again.
- Test portions are followed by their tests. A rock that broke is not tried
  again; the survey bot looks for harder rock instead.
- When an upgrade needs one outcrop's rock, the card sends the mining bot
  there. It lets the bot unload before stopping it, because a bot parked with
  rock on board cannot change outcrop.
- Time-lapse stops by itself when what the card was waiting for has happened:
  enough rock, a bot back or unloaded, or daylight.
- The card's button opens the right screen, scrolls to the control it names
  and highlights it. It never does the work for the player.

Everything stays a suggestion. The player can ignore the card, and choosing a
project in Engineering still replaces it.

## Test

`test_guided_start.gd` starts a new game and obeys only the card. It fails if
the card repeats itself six times, goes round in circles, leads to a disabled or hidden button, says
nothing, runs the battery flat, or takes more than 520 steps. It runs in the
parity workflow.

With `-- --resume` it also saves, starts the game again and loads that save
every five steps. The card must lead on to the same end. A staged specimen is
not part of a save, so the card asks for it to be staged again.

## Limits

- The guided path ends after the wider bot trays. The lens and the thruster
  have plans in Engineering, but the card does not lead to them by itself yet.
- The drive home from the basin floor is by hand. José cannot climb the ramp.
- The test presses controls; it does not judge whether a person understands
  the words. That needs a human playtest.
