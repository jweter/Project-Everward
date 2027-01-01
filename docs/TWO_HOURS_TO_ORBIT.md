# Two hours to orbit (historical pacing investigation)

**Owner decision, 2027-01-01:** The two-hour target is retired as a gameplay requirement. Keep the efficient path optional, and use this document as historical evidence of avoidable friction; do not shorten meaningful research, exploration, engineering or optional workshop play simply to hit a timer. See [Vision](VISION.md) and [Roadmap](ROADMAP.md) for the growing orbital operations center and station direction.

The owner planned about two hours from a new game to the launch. On December 26 he had played about eight, and was
"not even close". Earlier estimates came from automatic playthroughs, which never read, get lost or test the wrong rock.

## The short road

The NEXT card now leads only through what a launch needs, and every stop is an upgrade you can see or feel:

1. Eye, first specimen, solar collector.
2. Lens, then full colour in one job ([Coated colour glass](COATED_COLOUR_GLASS_MK1.md)). If it is night by then, the card first lets the morning come, so that the first look in colour is a sunrise.
3. Ground drive and the way down to the basin, where the look round finds the ice seam.
4. Drill bit and thruster.
5. One load of rock for the sun furnace and its crawler, then the first flight.
6. Metal from the wreck: mirrors, sled, nozzle and tank in as few melts as the mirrors allow.
7. Gas from the ice, then the launch.

The storage cache, research station, bots, fabricator, road wheels, gas bottle and fan array are still there and still
worth having. They are chosen in Engineering, not asked for on the way. `workshop_first` in `engineering_terminal.gd`
brings back the long road, and the tests walk both.

## What was cut

- **Wrong rocks.** The card names a rock that is known to fit the next part (`PROMISING`) instead of trying them in turn.
- **Presses.** One press measures and makes a part, cuts all the scrap still needed, or casts everything there is metal
  for. Drilling and cutting sleep through a low battery and go on by themselves.
- **Metal.** The launch parts take about 53 kg instead of 200, and a cut brings 6 kg instead of 3. Mirrors are foil on a
  frame, so 0.3 kg a square metre is still generous.
- **A trap.** Scrap on board used to go back into the furnace after every melt, so rock for gas never got in. Poured
  metal now leaves the hearth free whenever the next flight is waiting for gas.

## What is not known

No person has timed the short road. `test_guided_start.gd` obeys the card in both modes, but it does not read, look
around or make mistakes.
