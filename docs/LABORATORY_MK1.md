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
- **Tests**, always in this order, so that what leaves a sample whole comes first: look at it, electrical resistance, response to heat, bias pulse, tap test, reaction cell, press at 750 N. A test is only listed once its equipment is built.
- **Samples.** Every whole sample on board is in the program. Untick one to keep it out.
- **The press** can break a sample, so it only takes drilled test portions, and stops once one of them has shown what its rock does at 750 N.
- Samples that come in later are tested too.

It runs the same tests as the player, with the same needs, costs and results. The reports are in Materials. It cannot learn anything the player could not.

It says what it waits for: a circuit that is off, the port arm, the battery. The player goes first: while the fixture or the arm is in use, it waits. Melting is left to the player, because it changes a sample for good.

## Saves
`lab_program_v1` holds the program, the samples kept out, the time of the last test and the number of reports. The results are saved with each sample as always. A program without a sample changer, or with an unknown test, is refused. Older saves load unchanged.

## Tests
`test_laboratory.gd` starts from `recycler_save.json`: it builds the changer, writes a program through the panel, checks that a sample kept out is left alone and that the player goes first, saves and loads half way, and switches a circuit off to see that it says so and carries on afterwards.

## Not in this version
- Melting, and the 1500 N press.
- Several programs, and samples brought by the bots straight to the changer.
