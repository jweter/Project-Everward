# Hunches Mk I

Testing a rock used to be a press and a wait. Now the player can first say what the test will show.

## What the player does

- In Research, above the test button, a white tile shows the streak the rock leaves. The question is: does current run through this rock?
- The player picks "It carries current" or "It blocks current", or ignores it. The pick can be changed until the test has run.
- When the current has been measured, by hand or by a worker, the answer stands there: called, or a surprise. The Knowledge screen keeps the count.
- After three right hunches the computer has learned to look too. From then on it says what it expects of an untested rock, and from how many measured rocks it knows.

## The clue

Rubbing a stone on a white tile is a real field test. Metal ores mostly leave a dark mark, plain stone a white one.

| Streak | The basin's 27 rocks | Carries current |
| --- | --- | --- |
| Black | 11 | 8 |
| Brown | 7 | 3 |
| White | 9 | none |

So the rule can be learned, and brown and some black rocks still surprise.

An earlier version used light shining through a thin chip. In the first 15 rocks it told nothing (5 of 8 clear ones blocked current, and 4 of 7 dark ones), so it was dropped.

## Rules

- A wrong hunch costs nothing, and a right one gives no material or energy. Nobody has to make one.
- One hunch for each rock, not for each piece, and none once the current is known.
- The streak is a word. It never replaces the test: goals still need the measured number.
- The save gains an optional `hunches` list only when there is one. Old saves load as before. A broken list is refused.

The streak is `SimCore::streak`, the screen `hunches.gd`, the test `test_hunches.gd`.

## Not known yet

Whether guessing is fun, whether three is the right number, and whether the player notices the rule without being told.
