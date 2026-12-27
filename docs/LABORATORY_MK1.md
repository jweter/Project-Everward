# Laboratory Mk I

The second piece of the industry the owner asked for on December 25, 2026, after the [recycler](RECYCLER_MK1.md). You write a list once, on the Workers screen, and the laboratory works through it while you do something else.

## What it is
A sample changer on the research station: a small carousel that puts the next sample in the test fixture.

| | |
|---|---|
| Built from | 1.5 kg of proven hard rock, 3500 J, 100 s at the fabricator |
| Per test | 20 s to change the sample and 40 J, plus what the test costs by hand |
| Leaves alone | the last 30% of the battery |

Sample changers like this are ordinary equipment in real laboratories. The numbers are game balance.

## The program
- **Tests**, always in this order, so that what leaves a sample whole comes first: look at it, electrical resistance, response to heat, bias pulse, tap test, reaction cell, press at 750 N. A test is only listed once its equipment is built. Every other test needs a sample that has been looked at, so it looks first even when that is not ticked.
- **Samples.** Every whole sample on board is in the program. Untick one to keep it out.
- **The press** can break a sample, so it only takes drilled test portions, and stops once one of them has shown what its rock does at 750 N.
- Samples that come in later are tested too.

It runs the same tests as the player, with the same needs, costs and results. The reports are in Materials. It cannot learn anything the player could not.

It says what it waits for: a circuit that is off, the port arm, the battery. The player goes first: while the fixture or the arm is in use, it waits. Melting is left to the player, because it changes a sample for good.

## Standing orders: from the rock to the report
Asked for by the owner on December 26, 2026: once there are bots, collecting and testing should not be hand work. Orders on the same card, all off until ticked:

- **Cut a sample from the cache when a rock has a test left.** The station cuts one 100 g test portion, for the 300 J it costs by hand plus the 40 J of the changer. One report on any sample of a rock answers that test for the rock, so it cuts only when no sample on board could still answer, and stops by itself. The probe has to stand at the station (within 6 m).
- **Send the mining team for a rock when none is in the cache.** One member fetches one load of a rock the team knows the way to, before its next load for the player's list. The list itself is not touched. Ticking this ticks the cutting too.

**Fetch and test everything** does it all in one press: every test it can do except the hot reaction (which spends gas), both orders, and start. If nobody is on the mining team yet it puts the idle miners on it. A miner with orders of its own keeps them, and the card says how to add it.

- **Do first what my active project needs.** The laboratory follows the plan of the project made active in Engineering. Tests that plan waits for, on samples on board, go before the ticked list, and need not be ticked. Samples the project needs whole (the four for a test cell, the one to be melted) never go in the press; if a rock still has to be pressed, another sample is cut for it. The card names the project, what is still to test for it, and, when nothing is, the step that is the player's. The hot reaction is only done when ticked, because it spends gas. "Fetch and test everything" ticks this order too.

The card has a line for each rock: tests done, what was found (stands or breaks at 750 N, insulates or conducts), and whether it waits for rock. The player still builds the bots and the changer, finds the rocks, chooses the tests, and decides what to make of the answers.

Questions the laboratory has answered leave the "new" count on the Research tab.

## Saves
`lab_program_v1` holds the program, the samples kept out, the time of the last test and the number of reports, and `cut`, `fetch` and `project` (its jobs and the samples it keeps whole) when they are on. Fetching without cutting is refused. The results are saved with each sample as always. A program without a sample changer, or with an unknown test, is refused. Older saves load unchanged.

## Tests
`test_laboratory.gd` starts from `recycler_save.json`: it builds the changer, writes a program through the panel, checks that a sample kept out is left alone and that the player goes first, saves and loads half way, and switches a circuit off to see that it says so and carries on afterwards.

`test_lab_orders.gd` starts from `team_save.json` with no outcrop C in the cache: one press, one miner goes for it, a sample is cut, all three rocks have a report for every ticked test, and then it stops cutting. It also saves on the way.

`test_lab_project.gd` makes the battery the active project: its tests are filed before the ticked ones, its samples are not pressed, the order is saved, and the cutting still comes to an end.

## Not in this version
- Choosing which new rock to fetch from what the active project needs, and rocks nobody knows the way to.
- Melting, and the 1500 N press.
- Several programs.
