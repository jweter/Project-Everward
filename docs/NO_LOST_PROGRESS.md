# No Lost Progress (design rule and Tow Mk I)

Status: **built.** Not yet tried by a person.

## Why

Owner playtest, late December 2026: a hotkey in space kept leading back to the ground, and then the
launch, the docking and the flight to the asteroid had to be done again, over and over. Owner, 2027-01-02:
"That's the kind of game logic we must avoid at all costs."

What happened: **G** joined the probe to its stern, and the card that then came up held the button "Go back
to the basin, just before the launch", already selected. The next Space (the brake) or Enter pressed it and
loaded the save from before the launch. PR #774 took that button out on 2026-12-27. Three traps of the same
kind were left, and are closed here.

## The rule

No key, card, menu or NEXT step may take the player back to an earlier state, or make them repeat what they
have already done. Only loading a save on purpose, from Saves or the pause menu, does that, and it says
that what came after is lost. A way to get stuck counts as well, when an old save is the only way out.

## What changed

- **Saved by itself.** The newest save after a launch was the one from the ground, so Continue led back
  there. Reaching orbit, joining the main ship, the weld, the asteroid, the dock, the main engine and the
  first child each write one new save. None replaces another, and loading one writes nothing.
- **G never lets go.** Pressed again, it took the joined halves apart. It now joins and welds, and otherwise
  says what the weld still needs. With a card up, a flight key puts the card away first.
- **Tow Mk I.** An empty tank in orbit could only be answered with an old save. Now **H** calls the hauler.
  While the halves are apart it pushes the probe to the break, 10 kg of the stern's gas lets the computer
  dock, and no key can spoil that. Welded, with less than the 6 kg that one trip for rock takes, it pushes
  the ship to the rock and brings a hold of rock along, whose ice is gas to go on with. Away from home the
  dock's relief does the same, as before.

Numbers (`tow.hpp`, a versioned gameplay balance proposal, v1): at least 1.5 m/s, or the distance in 50
seconds; 7 m in front of the break; 13 m from a bare rock and 34 m from one with a dock on it.

## Limits

- In tow the ship still cannot go through the rock, the dock, the yard, other ships or the body left behind. When it
  knocks against one on the way it gets a push to the side and goes round. Away from the rock, gas in the hauler's own
  tank does not count: the ship cannot fly on it.
- The tow is not in a save: a game saved in tow goes on adrift, and H calls the hauler again.
- The hauler is not drawn while it tows. Its push is not charged to any tank.

## Tests

- `tow_check.hpp`, in `docking_native_smoke.cpp`: nine places to run dry, keys pressed all the while, saves.
- `test_no_lost_progress.gd`: real key presses at the card that led back, the saves, and the tow.
