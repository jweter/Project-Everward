# Hand on the drill Mk I

Drilling, cutting a rock sample and cutting up wreckage used to be a press of a button and a wait. They still can be. Now the player may also hold **E** and lean on the tool.

## What the player does

- Holding E presses harder, letting go eases off. A gauge shows the force, a green band where the bit bites, and red beyond it.
- In the green the tool throws big chips and cuts up to 24 times as fast as creeping. Left alone it creeps, hurried to 12 times by the game as before.
- Past the green the bit chokes and heats. Let go in time and nothing happens. Lean on and it sticks for 1.2 seconds.
- The green band lies elsewhere in every rock and wanders from layer to layer, so it has to be followed.
- A drill pass cut in chips brings up as much as twice the rock, for the same 1500 J. Cutting a sample or wreckage only goes faster.
- The eye turns to the tool and closes in while a hand is on it, the hull hums and judders, and the motor labours.

## Why it is true

A drill turns energy into broken rock best when it makes big chips: crushing rock to dust wastes it. More weight on the bit helps until the cuttings can no longer get away. Drillers call that the founder point. Beyond it the bit grinds its own dust and heats.

## Rules

- Hands off is the old drill to the tick, with the old half kilogram.
- Nothing is ever lost by trying. A stuck bit costs a moment and some of the extra rock, never rock already cut.
- The extra rock comes out of the same deposit and must fit in storage.
- The computer, the time-lapse or another window takes the hand away. The work goes on by itself.
- Nothing new is saved: a game cannot be saved during an arm job, as before.

The rules are in `hand_drill.hpp`, the screen in `hand_drill.gd`. Tests: `hand_drill_tests.cpp`, `test_hand_drill.gd`.

## Not known yet

Whether it feels good, whether E is the right key, and whether the shake is too much or too little. Only playing can tell.
