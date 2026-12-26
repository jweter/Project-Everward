# Technology dossiers

Status: **design rules and three worked examples. None of these technologies is built.** Written
2026-12-26 for the [ship evolution plan](SHIP_EVOLUTION_PLAN.md).

The owner asked that future technology use "our best working theory of how and why each technology
works". This is how the game does that and stays honest about where the science stops. The
[quantum science canon](QUANTUM_SCIENCE_CANON.md) still binds everything here.

## How sure are we

Every technology, and every claim in its dossier, carries one of these marks. The player sees them.

| Mark | Means | Example |
|---|---|---|
| **Flown** | working hardware has done it | ion engine |
| **Shown** | done in a laboratory | fusion giving back more energy than the laser delivered |
| **Extrapolated** | known physics, engineering nobody has done | fusion drive |
| **Hypothesis** | allowed by a published theory that may be wrong | extra dimensions of space |
| **Invented** | a law of this game | what lies on the other side |

A dossier may never use a stronger mark than its weakest necessary part. A success in the game is
evidence in the game, not in the world.

## What a dossier holds

1. What it does, in one sentence.
2. Principle, with its mark.
3. How the machine uses the principle.
4. What has to be known first, and the experiment that finds it out.
5. Materials, precision and tools.
6. Power, and where the waste heat goes.
7. The number that proves it works, chosen before the test.
8. What limits it, how it fails, what it makes worse.
9. The decision it gives the player.
10. What it might lead to. Shown only when within reach.

If 2, 7 or 9 cannot be filled in, the technology is not ready to build.

## Limits every design meets

These are why upgrades stay interesting. None of them is a level cap.

- **Rockets.** Change of speed = jet speed x ln(full mass / empty mass).
- **Push costs power.** Push = 2 x power x efficiency / jet speed. Ten times the jet speed is a tenth
  of the push from the same plant.
- **Heat leaves only by glowing.** A radiator loses heat as the fourth power of its temperature. One
  square metre at 1300 K, both faces, 90% black, sheds about 290 kW.
- **Light speed.** Nothing carries news or matter faster.
- **Erasing a bit costs energy:** at least about 0.018 eV at room temperature
  ([measured](https://en.wikipedia.org/wiki/Landauer%27s_principle)). Computers can get far better,
  not free.
- **Precision takes time.** A faint signal needs a longer look, a quieter place or a larger instrument.

## Where the real science stands

| Field | Best real reference | Mark |
|---|---|---|
| Ion engine | NASA's [NEXT-C](https://en.wikipedia.org/wiki/NEXT_(ion_thruster)): 237 mN from 6.9 kW, jet about 41 km/s; flew on DART in 2021 | Flown |
| Laser link | [Psyche](https://www.jpl.nasa.gov/news/nasas-deep-space-communications-demo-exceeds-project-expectations/): 267 Mbit/s from 19 million miles, a link from 307 million | Flown |
| Fusion energy | [NIF, April 2025](https://annual.llnl.gov/sites/annual/files/2026-02/llnlannual25-3-national-ignition-facility.pdf): 8.6 MJ out for 2.08 MJ of laser light on the target. The whole plant uses far more | Shown |
| Fusion drive | [Direct Fusion Drive](https://en.wikipedia.org/wiki/Direct_Fusion_Drive): a concept, about 98 km/s and 5 to 10 N per MW. [Daedalus](https://en.wikipedia.org/wiki/Project_Daedalus): a paper study, about 10,000 km/s, 12% of light speed, no way to stop | Extrapolated |
| Laser-pushed sail | [Lubin](https://arxiv.org/abs/1604.01356): a gram-sized craft at about a quarter of light speed from a 10 km laser array; a 100 kg one at about 1.5% | Extrapolated |
| Antimatter | [CERN, March 2026](https://home.cern/base-experiment-cern-succeeds-transporting-antimatter/): 92 antiprotons driven across the site in a truck | Shown |
| Light-based computing | [2025](https://research-explorer.ista.ac.at/record/21549): over 16,000 optical parts on one chip, 3 ns a step, for one kind of sum; ordinary electronics still run it | Shown |
| Gravity sensing | [Birmingham, 2022](https://physicsworld.com/a/quantum-gravity-gradient-sensor-used-outdoors-to-find-tunnel/): atoms used to find a 2 m tunnel half a metre under a road | Shown |
| Self-mending metal | [Nature, 2023](https://www.nature.com/articles/s41586-023-06223-0): nanometre cracks in platinum closing by themselves | Shown |
| Building with atoms | [Review](https://arxiv.org/abs/2002.11003): single phosphorus atoms placed in silicon; the devices work below 4 K | Shown |
| Magnetic shield | [Study](https://pmc.ncbi.nlm.nih.gov/articles/PMC4896949/): about 96 t for a shield that cuts the dose by 40 to 50%, much of it by its own bulk | Extrapolated |
| Moving a shell of space | [Fuchs and others, 2024](https://arxiv.org/abs/2405.02709): works on paper with ordinary matter, slower than light. It still [needs an engine](https://arxiv.org/abs/2102.06824) | Hypothesis |
| Extra dimensions | None found. [Gravity behaves normally down to 52 µm](https://arxiv.org/abs/2002.11761), so the largest would be under 30 µm across | Hypothesis |
| Wormholes one could cross | [Maldacena and Milekhin, 2020](https://arxiv.org/abs/2008.06618): allowed in a five-dimensional theory. Under a second for the traveller, longer than the ordinary way for everyone else, a mouth thousands of km wide, no known way to make one | Hypothesis |
| Negative energy | [Ford and Roman](https://arxiv.org/abs/gr-qc/9510071): the deeper it is, the shorter it lasts, which makes large wormholes "very improbable" | Hypothesis |

Numbers from encyclopedia pages must be checked against the original paper before they appear in the
game. Check the whole table again when its slice starts.

## Example 1: ion engine

- **Does:** goes much farther on the same gas, slowly. **Flown.**
- **Principle:** strip atoms of an electron and throw them out with an electric field.
- **Find out first:** how well the gas at hand ionises. Real engines use xenon. Rock gas is a poor
  substitute, so a cleaner gas is a reason to go somewhere.
- **Needs:** two fine grids lined up to a fraction of a millimetre, and about 7 kW all the time.
- **Heat:** about 30% of that power stays in the ship.
- **Proof:** jet speed on a test stand, from push and gas used.
- **Limits:** grids wear away. The push is about 0.24 N.
- **Decision:** the second probe with 200 kg of gas gains 0.8 km/s with today's engine and could gain
  7.7 km/s with this one. It would burn for over a year. Send an ion ship ahead, or a fast one later?
- **Without it:** gas engines stay the only way off the ground and into a dock.

## Example 2: fusion drive

- **Does:** makes another star reachable. **Extrapolated:** fusion has given net energy at the target,
  and no fusion engine has run.
- **Principle:** heavy hydrogen and helium-3 fuse. The products are mostly charged, so a magnetic
  nozzle can steer them out of the back.
- **Find out first:** how long the hot gas can be held, in steps that each fail in an instructive way.
- **Needs:** helium-3, which is rare and a reason to visit a giant planet; strong superconducting
  magnets; a working reactor to start it.
- **Heat:** about a quarter of the fusion power in one concept. The radiator is likely the largest
  part of the ship, and that is how a Horizon ship should look.
- **Proof:** energy out over energy in, then jet speed.
- **Limits:** some neutrons remain, so parts age and a shadow shield is needed.
- **Decision:** a ship that is half fuel by mass and stops at the other end takes about 37,000 years to
  the nearest star at 98 km/s, and about 370 at 10,000 km/s. Leave now, or keep improving and overtake
  yourself?
- **Without it:** a sail pushed by lasers at home. It is quicker to build small and cannot easily stop.

## Example 3: the crossing

- **Does:** lets a ship leave this universe for a neighbouring one, and come back.
- **Principle:** some theories hold that our space is a thin sheet in a larger one. Light and matter
  are stuck to the sheet, and gravity is not. **Hypothesis.** That neighbours exist and can be
  reached is **Invented.**

### The game's laws for it

They start where experiments end, so nothing measured today is contradicted. Every value will be a
versioned gameplay number.

1. **Light still wins at home.** Nothing goes out and comes back, or sends word, sooner than light
   could have made the trip outside. *(Proposed; the owner has been asked.)*
2. **Short for you, long for them.** The traveller lives through moments. At home years go by. For a
   mind that does not age this is bearable, and it always costs something.
3. **Only gravity crosses by itself.** So the neighbour is first felt as weight with nothing there,
   long before it can be seen or visited.
4. **An opening is a loan.** It takes negative energy, and deeper means briefer. All of it is paid
   back with interest, as heat, in the ship's radiators.
5. **The books balance.** Whatever mass, charge or motion goes in, the mouth on this side keeps the
   account. Too much one way and it closes, so traffic must go both ways.
6. **The other side has its own rules.** A few constants differ, and with them which atoms hold, how
   fires burn and what glows. The ship brings a skin of home with it, and the skin wears out.
7. **No free power and no undoing.** A crossing cannot run an engine, change the past or bring back
   the dead.

### How the player gets there

| Step | What is found | Why it might fail |
|---|---|---|
| 1 | Two test masses attract slightly too strongly below a few micrometres | static charge and vibration imitate it, and have to be ruled out |
| 2 | The excess varies from place to place: the neighbour has shape | the map may only show the ship's own mass |
| 3 | A pulse makes the excess ring | the loan of law 4 comes due and the coil burns |
| 4 | A pinhole passes light one way and back | it lasts microseconds |
| 5 | A small probe crosses and returns, younger than its twin at home | it does not return |
| 6 | The ship goes | the skin of law 6 gives less time than planned |

- **Heat:** law 4 makes the radiators the limit on how wide and how long.
- **Proof:** a clock sent through and back disagrees with one that stayed, by the amount predicted.
- **Decision:** how long to stay, what to leave behind to balance the mouth, and who will still be
  there when you return.
- **What it opens:** places that cannot exist here, material that only lasts in the skin, and a reason
  to improve every other system again.
- **Must never be:** a loading screen with purple light, or a cure for every shortage.
