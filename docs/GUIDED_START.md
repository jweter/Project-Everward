# Guided cold start

Part of roadmap R5 (candidate verification from a fresh start). The owner's
December 19 session stopped because the screen did not say what to do next.

**Rule:** a new player who does only what the NEXT card says must never stall,
repeat a step for nothing, run the battery flat or lose work.

## What the card covers

Since December 27 the card leads the **short road** ([Two hours to orbit](TWO_HOURS_TO_ORBIT.md)):
sight, sunlight, lens, full colour, road wheels, drill bit, thruster, sun furnace,
first hop, mirrors, launch engine, orbit. The storage cache, the station, the bots
and the fabricator are offered beside it and never needed. Once the card asks what comes first ([Crossroads](CROSSROADS_MK1.md)). The longer order below
is the **workshop road** (`workshop_first`), which the walk `-- --workshop` keeps playable.

First eye, first specimen, solar collector, ground drive, the ramp and basin,
a survey that finds new rock, the way home, a specimen hard enough for a drill
bit, the storage cache, the research station and the mining bot at work. Then
the fabricator, the survey bot, proving a rock hard, and the first three
fabricator upgrades: cache wall, hard-faced bit, wider bot trays and the
repaired starboard arm. After
those, a lens for the eye and a scan mirror behind it, a thruster strong enough to lift the wreck, and the
gas for the first hop. After the first flight it leads out into the basin: a
probe drill recovery if needed, clear crystal for the eye's fine stage, green and blue glass,
and over the rift and back for the red glass that completes the colour picture.

Then the wreck itself (`refit_guide.gd`): cut up the sections that lie on the
basin floor, melt the scrap in the sun furnace, and cast road wheels, the
tender's gas bottle and the fan array. The last card says that the basin is the
player's and stops suggesting work.

- Work that would outlast the battery is held back until it is charged.
- A blocked step names the action that clears it: finish the arm job, release
  the fixture, unfold the arm, drive back, wait for daylight.
- Specimens that can no longer answer a question are not suggested again.
- For the lens and the thruster the card warms and measures real rock from the
  cache before loose crumbs, and moves to another rock when one turns out dull,
  empty or unmelted. A sample is inspected before its gas is captured.
- Time-lapse is refused during a bake or an arm cut, because the probe would
  sleep through it and lose the work.
- Test portions are followed by their tests. A rock that broke is not tried
  again; the survey bot looks for harder rock instead.
- When an upgrade needs one outcrop's rock, the card sends the mining bot
  there. It lets the bot unload before stopping it, because a bot parked with
  rock on board cannot change outcrop.
- A first hop of 1 m takes about 3.4 kg of gas. The card says so, loads rock from
  the cache, drives to the basin floor, builds the sun furnace and its tender
  there, and waits until the jar holds enough. A player who wanders off is
  steered back to the furnace when the gas is ready.
- The cache hands over rock known to hold gas first. Walls, hearth and tender
  are built from other rock while there is any, so the gassy rock gets baked.
- Time-lapse stops by itself when what the card was waiting for has happened:
  enough rock, enough gas, a bot back or unloaded, or daylight. A battery within
  5% of its recharge target no longer ends it early.
- Out in the basin the card names a crag only by what the survey showed: pale, or
  tinted. Whether the rock is hard, clear or full of gas is never said before a
  test has shown it, and a rock that fails a test is not fetched again.
- The way there and back goes round the furnace and the crags. The card charges
  first when the drive would run the battery low.
- It will not send the wreck over the rift without gas for both hops. It has the
  arm cut dead weight off first, because that makes every later hop cheaper.
- **Space** warns once when the tank only reaches the far side. A player who goes
  anyway is led to gassy rock over there and to a propellant run. That is slow: a
  day of fast-forward gives about 0.2 kg and the hop back takes almost 4 kg.
- The hearth holds rock or metal, never both. The card calls the tender home
  before the first melt and sends it out again before the last casting.
- A melt takes about three minutes at full time-lapse, so the card fetches the
  scrap for the next parts while the first load melts.
- For the launch it never fetches scrap for more than two parts ahead, because
  every cut is small until the sled is cast.
- Time-lapse also stops when the tank holds enough gas to launch, and again when
  the light is right for it.
- On the ramp the card counts the turn from where the hull points now. "Right to
  about 90°" left a wreck that was not parked square stuck against its edge.
- After the last filter it waits for daylight, so the first look in full colour
  is not a night view.
- A job that lacks rock says so even while the wreck stands down in the basin, so
  the card never sends the player home for something that cannot be done.
- The card is drawn from the current state of the Recovery buttons. The test
  fails if looking twice gives two different steps.
- The card's button opens the right screen, scrolls to the control it names
  and highlights it. It never does the work for the player.

Everything stays a suggestion. The player can ignore the card, and choosing a
project in Engineering still replaces it.

Under the next step the card can add one line that starts with ALSO: something the
workers could do meanwhile. In this order: a miner whose rock ran out, driving a
worker for the first time, a team once there are two miners, and casting the
flyer. It is never the next step, and following the card does not need it.

## Test

`test_guided_start.gd` starts a new game and obeys only the card. It fails if
the card repeats itself six times, goes round in circles, leads to a disabled or hidden button, says
nothing, runs the battery flat, or takes more than 1600 steps. It runs in the
parity workflow.

With `-- --resume` it also saves, starts the game again and loads that save
every four steps. The card must lead on to the same end. With
`-- --from-save=<file>` it plays on from a saved game. A staged specimen is
not part of a save, so the card asks for it to be staged again.

## Limits

- The guided path ends when the family has told about the last light ([Far Family Mk I](FAR_FAMILY_MK1.md)). Reading rock by its light and the
  open experiments are left to Engineering.
- The second mining bot is on the path once outcrop C is known and nothing at the
  fabricator is waiting: its own cutter is included in the 4 kg fabrication.
  Even a legacy save without a probe bit can build it; manual drilling still
  needs a fitted bit and the guide gives the recovery path.
- The last melts are mostly waiting: about 12 minutes at full time-lapse, during
  which the player is free to explore.
- The drive home from the basin floor is by hand. José cannot climb the ramp.
- The test presses controls; it does not judge whether a person understands
  the words. That needs a human playtest.
