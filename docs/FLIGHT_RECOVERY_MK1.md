# Flight Recovery Mk I (design note)

Status: **design; owner chose route B, "Build a new thruster from rock" (card, 2026-12-22). Slices 1 (gravity), 2 (outgassing) and 3 (gas capture) implemented; not human-playtested.** Follows the owner's 2026-11-28 direction in [Landing and the stranded start](LANDING_AND_STRANDED_START.md): "fix it comes in handy and starts fixing your probe systems enough for basic flight to get to the next mining node." Engineering's propulsion plan currently ends in "Flight propulsion — NOT IN THIS BUILD YET".

All numbers are a versioned **gameplay balance proposal (v1)**.

## What exists today

- The core has a 6-DOF flight model, descent guidance and landing envelope from the earlier voxel slice (`angular_flight.hpp`, `surface_descent_guidance.hpp`, `surface_landing.hpp`), but its thrust uses **no reaction mass**.
- The opening (`awakening_fragment_v1`) forbids thrust and registers **no gravitating body**: the probe only moves by the bounded ground drive (400 J pulses, about 18 cm).
- Probe mass in the core is 2500 kg; opening battery 120 kJ.

## Physics every route needs

1. **Local gravity.** Give the crash-site body a gravitational parameter so a hop has a cost and a landing has a speed. A small icy body around **g = 0.12 m/s²** keeps hops affordable (hover thrust = m·g = 300 N for 2500 kg) while still making a fall dangerous over tens of metres. Players should **measure** it before trusting it: a drop test with a released specimen timed by the optical head (`t = sqrt(2h/g)`).
2. **Reaction mass.** Thrust F needs mass flow ṁ = F / vₑ. Cold gas (vₑ ≈ 700 m/s) hovering 2500 kg at 0.12 m/s² uses about 0.43 kg/s. A 5 m hop (up, across, down) costs on the order of 5–10 kg of propellant. Propellant is tracked in storage like any other stock; flight stops when it runs out.
3. **Landing.** Reuse the existing descent envelope (touchdown 0.5 m/s); faster arrival is a contact event with damage.
4. **Ground effects stay native.** Specimens, bots and structures already sit on the native floor (z = -3.75); gravity must not move them unless they are released.

## Route options (owner chooses)

| Option | Earned by | Propellant |
|---|---|---|
| A. Repair the original thruster | Fix_It, with mined material, raises propulsion integrity past a take-off floor (0.15) | what is left in the damaged tank (finite, stated) |
| B. Build a new thruster | heat volatile-bearing rock, capture gas, fabricate a nozzle and valve, qualify thrust on the fixture | made from rock; repeatable |
| C. Scanning first | Phase 3 survey/spectroscopy before flight | — |

Option A matches the owner's own direction and reuses the flight code; B is the natural later way to **refill** A's tank.

## Chosen route: a cold-gas thruster made from rock (B)

Owner decision 2026-12-22. Every stage is a measurement or a fabrication with its own energy cost, like the lens.

1. **Measure local gravity** (`drop_test`, 5 J): drop an intact specimen 0.30 m down the fixture's guide and time the fall with the optical head. g = 2h / t². No thrust can be planned without it.
2. **Find volatile rock** (`outgas_test`, 200 J): seal an intact specimen, warm it to 373 K and measure the gas it releases (headspace outgassing). The released gas is below the storage balance's resolution, so the specimen is not used up. The result is its volatile mass fraction to 0.1 %, fixed per source: 55 % of sources are nearly dry (0–0.3 %), the rest hold 2–12 %. At least 2 % is worth capturing. In the current opening: specimen 08 about 9 %, specimens 29 and 54 about 2 %, outcrop A about 5 % (so drilled bulk rock is real feedstock), the survey specimen and outcrop B dry.
3. **Capture gas** (`capture_gas`, fixture job at 100 W): seat the whole gas-rich specimen (≥ 2 %), heat it to 373 K and bank its gas in `propellant:gas`. Energy = m·cp·80 K + gas × 2.5 MJ/kg (about 37 kJ for 0.2 kg at 4.3 %). The degassed rock stays in storage (mass conserved) but is no longer the whole specimen, so it can't be melted or cast. Saved as `gas_capture_v1`; loading refuses wrong energy or gas, too-short jobs, kept rock mass and more propellant than was captured.
4. **Make a nozzle and valve** from a qualified lot (a cast blank or a QC-passed part), then **qualify thrust** on the fixture: thrust F and effective exhaust speed vₑ are measured, not assumed.
5. **Install the thruster.** Take-off needs F > m·g; every second of thrust uses F / vₑ of propellant from storage. Flight stops when the tank is empty; landing uses the existing descent envelope.

## Slices

1. Local gravity for the crash-site body as a native constant, and the drop test that measures it. Gravity does not yet act on the probe (it still rests on the ground drive), so nothing else changes.
2. Outgassing measurement (thermogravimetry) per source.
3. Gas capture into propellant stock.
4. Nozzle, valve and thrust qualification; install.
5. Gravity and propellant in the native thrust path; take-off and landing in the opening; Godot controls and Engineering plan.
