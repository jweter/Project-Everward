# Research in a few steps, each with where and why

From the owner's playtest of December 26: "every research thing in engineering
should be telling you where you can find each step, why you need to do it, and
also I feel like there are entirely too many steps." And an hour later: "i'm
going in circles with every sample i must test 270 more things before i can find
what to use to make any part."

## One press, one stage

`one_press.gd` runs the tests of a stage one after the other, loads the sample,
fits the tool and turns on what a test needs. It stops when the stage is done,
when the goal wants another sample, or when the player presses Stop. Every
result is listed, and stays on screen for 2.5 seconds before the next test.

- It never starts a stage that uses the sample up without a press for that stage.
- It never goes past 750 N by itself.
- It runs the same native tests at the same cost. Nothing about it is saved, and
  loading a game drops a run that is under way.
- The single switches are under "Do it by hand".

## The plan

`plan_stages.gd` groups the steps of `engineering_plan.gd` into stages for the
screen. Each open stage shows WHERE, WHY, and what is next. No project may show
more than ten. `audit()` checks this, and the automatic playthroughs call it.

A new test, or a new step title, needs an entry in `TESTS` or `TITLES`.

## The need comes first

`part_needs.gd` says which rock a project needs, which of the player's rocks
have passed, which are worth trying, and which are ruled out. It lists rocks,
not samples: one tested sample speaks for all of its rock.

## Main path and optional research

`Planner.MAIN_PATH` names the projects on the way to launch. Everything else is
optional: its groups are folded in Engineering, its page says so, and the card
has a "Main path" button while such a project is the goal. The count on the
Research tab holds only new questions that the main path or the player's own
goal asks next.

An instrument's project is done after its first use. Before, the reaction cell,
the strong press and the tap sensor asked for the same test on every new sample,
so they never ended. The reaction cell also named its missing measurement and its
missing gas without leading to them; both are steps now.

## Tests

`test_one_press.gd`, `test_engineering_terminal.gd`, and `test_plan_walk.gd`,
which starts a new game and obeys only the card until a project is finished.
