# Flight Recovery Mk I (design note)

Status: **design; owner chose route B, "Build a new thruster from rock" (card, 2026-12-22). Slices 1 (gravity), 2 (outgassing), 3 (gas capture) 4 (cold-gas thruster: machine, fire-test, install; slice 4C) 5A (bulk degassing of drilled rock), 5B (guided hop) 5C (strip the wreck to a flight core; owner decision 2026-12-23) 5D (unattended propellant run) and 5E (hop destination: outcrop D behind a rubble ridge; owner choice 2026-12-23) implemented and native-tested; 5A–5E have headless Godot checks; not GODOT_VERIFIED by a human, not human-playtested. A full hop is native-tested only with a test-only tank fill. After 5C, the arithmetic says all of outcrop A funds a hop of 0.92–1.29 m for every opening thruster. Nobody has yet played the full route to a real hop.** Follows the owner's 2026-11-28 direction in [Landing and the stranded start](LANDING_AND_STRANDED_START.md): "fix it comes in handy and starts fixing your probe systems enough for basic flight to get to the next mining node." Engineering's propulsion plan currently ends in "Flight propulsion — NOT IN THIS BUILD YET".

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
3. **Capture gas** (`capture_gas`, sealed fixture heater at 1 kW; it starts only when the battery can carry the heat and the CPU and sensor load to the end): seat the whole gas-rich specimen (≥ 2 %), heat it to 373 K and bank its gas in `propellant:gas`. Energy = m·cp·80 K + gas × 2.5 MJ/kg (about 37 kJ for 0.2 kg at 4.3 %). The degassed rock stays in storage (mass conserved) but is no longer the whole specimen, so it can't be melted or cast. Saved as `gas_capture_v1`; loading refuses wrong energy or gas, too-short jobs, kept rock mass and more propellant than was captured.
4. **Make a nozzle and valve** from a qualified lot (a cast blank or a QC-passed part), then **qualify thrust** on the fixture: thrust F and effective exhaust speed vₑ are measured, not assumed.
5. **Install the thruster.** Take-off needs F > m·g; every second of thrust uses F / vₑ of propellant from storage. Flight stops when the tank is empty; landing uses the existing descent envelope.

## Slices

1. Local gravity for the crash-site body as a native constant, and the drop test that measures it. Gravity does not yet act on the probe (it still rests on the ground drive), so nothing else changes.
2. Outgassing measurement (thermogravimetry) per source.
3. Gas capture into propellant stock.
4. Nozzle, valve and thrust qualification; install. **Implemented (4C)** — see below.
5. Gravity and propellant in the native thrust path; take-off and landing in the opening; Godot controls and Engineering plan.
   - **5A, bulk degassing (implemented):** bake drilled outcrop rock for kg-scale propellant. See below.
   - **5B, guided hop (implemented):** native take-off, arc and landing along the drive axis; Power-module hop controls; Engineering plan step. See below.
   - **5C, flight core (implemented):** cut dead structure off the wreck down to 1,500 kg (owner decision 2026-12-23). See below.
   - **5D, propellant run (implemented):** one native work order that drills, bakes and recharges until the tank holds a chosen amount. See below.
   - **5E, hop destination (implemented):** outcrop D, out of arm and drive reach behind an aft rubble ridge, reached by a 0.80 m hop; the first bake of unmeasured rock is its assay. See below.
   - **Rift hop (implemented):** on the basin floor hops follow the heading and reach 4.9 m. See RIFT_HOP_MK1.md.
   - Later, not built: landing on uneven ground, real gravity acting on the probe outside a hop.

## Slice 4C: cold-gas thruster Mk I (implemented)

Native core (`cold_gas_thruster.hpp`, `save_data.hpp`, `everward_sim_core.hpp`), one physical lot at a time on the zero-load fixture:

| Question | Energy | Needs | Effect |
|---|---|---|---|
| `form_thruster` | 5 kJ | an available QC-passed electrical part of ≥ 100 g | consumes the whole part lot; 90 g `campaign-thruster:<lot>`, rest `campaign-thruster-scrap:<lot>` (mass conserved). The part can no longer become a collector, drive or instrument. |
| `test_thruster` | 100 J | gravity measured; ≥ 5 g in `propellant:gas` | burns 5 g of captured gas; records thrust F = vₑ·ṁ, measured per source (vₑ 600–760 m/s, ṁ 0.40–0.65 kg/s). |
| `install_thruster` | 400 J | F > m·g at the measured gravity; opening campaign; mount free | consumes the part; one thruster mount. |

`flight_readiness_v1` (bound as `get_flight_readiness()`) reports the single blocker, in order: measure gravity, capture propellant, build, test, thrust below weight, install, not enough propellant, hop control not built. `can_fly` is always false in this slice. Saves reject: test gas refunded, thrust not equal to impulse/duration, install without test, duplicate mounts, thruster mass not matching the ledger, and thruster lots placed in the world.

The Engineering plan's propulsion route now lists the three steps, then a FUTURE "Hop flight" row with the measured propellant gap.

### Finding: propellant budget

A 1 m hop (Δv = 2√(g·d)) for the 2500 kg wreck at g ≈ 0.12 m/s² with vₑ ≈ 666 m/s needs about **2.6 kg** of gas (the native smoke run reports 2.60 kg). Specimen-scale capture yields grams: the smoke journey banks 8.6 g, spends 5 g on the fire test and leaves 3.6 g. **Slice 5 therefore needs bulk degassing** of drilled outcrop rock already in the cache (kg-scale, outcrop A ~5 % volatiles), in addition to hop guidance, landing and Godot controls.

Evidence: `everward_cold_gas_thruster_tests`; `specimen_native_smoke.cpp` prints `THRUSTER_NATIVE_PASS` (the install step uses the same test-only opening energy checkpoint as the collector and drive journeys; all thruster evidence before it is physically earned).

## Slice 5A: bulk degassing of drilled rock (implemented)

Native core (`bulk_degassing.hpp`, `save_data.hpp`, `everward_sim_core.hpp`). The sealed zero-load fixture bakes drilled outcrop rock from **probe storage** (`bulk:<outcrop>`; rock in the storage cache must be taken back first) at 373 K with the same heat model as specimen gas capture. Its gas goes to `propellant:gas`, and the baked rock stays as `degassed:<outcrop>`, so mass is conserved.

| Item | Value |
|---|---|
| Batch size | 0.25 kg |
| Gas per batch (outcrop A, 5.2 %) | 13.0 g |
| Heat per batch | 45.5 kJ |
| Bake time at 100 W | 455 s |
| Reserve needed (incl. CPU/sensor load) | ~80 kJ |

The yield uses the outcrop's measured gas fraction. Baking is refused, with the reason shown, when:

- it is outside the opening campaign, or the outcrop is not registered;
- no sample cut from that outcrop has been outgas-tested, or the rock is too dry to be worth capturing;
- there is less than 0.25 kg of that outcrop's rock in probe storage;
- the fixture is busy, the probe is moving, or the CPU and sensors are unpowered;
- the battery cannot cover the whole batch, heat plus running load ("Charge to X kJ first").

A 0.5 kg batch needed ~160 kJ with loads, which is more than the 120 kJ battery, so the batch is 0.25 kg. A bake stops, with no batch and the rock kept, if power drops, the rock leaves storage or the battery empties. While baking, the probe cannot drill, crush, run research, seat the crusher or ground-trial, and saving and loading are refused.

Saves store each batch (`bulk_degas_v1`). Loading rejects:

- a batch whose rock is not exactly 0.25 kg, or whose gas or energy does not match the recomputed values;
- a dry or unregistered outcrop, or one with no outgas test of a lot cut from it at or before the batch start;
- batches that are too short, overlapping, out of order or in the future;
- degassed rock beyond what the batches produced, or propellant beyond the captured plus baked gas;
- baked or reserved lots placed in the world.

Batches also count in the outcrop mass ledger.

Godot:

- The Recovery panel has a "Propellant: bake drilled rock" section with Bake, Stop bake and Keep baking, which starts the next batch only when the native gate allows it. Its status shows the measured gas fraction, rock in storage, yield per batch, tank contents, progress and the native refusal.
- The Engineering propulsion plan lists "Bake drilled rock for propellant" before "Hop flight". It is done once a batch is banked.

Evidence:

- `everward_bulk_degassing_tests` prints `BULK_DEGAS_UNIT_OK batch_gas_g=13.0 batch_kj=45.5 all_A_kg=2.08`.
- `specimen_native_smoke.cpp` prints `BULK_DEGAS_NATIVE_PASS batch_gas_g=13.0 energy_kj=45.5 seconds=455 tank_g=13.0`. That run covers an interrupted bake, a full bake, save round-trip and forged-save rejection.
- `test_outcrop_mining.gd` bakes one batch through the panel and checks persistence.
- `engineering_plan_checks.gd` checks the plan step.

### Finding: outcrop A cannot fill a 1 m hop (owner decision needed)

All 40 kg of outcrop A at 5.2 % gives **2.08 kg** of gas over ~160 batches, below the ~2.6 kg a 1 m hop needs. Hop distance scales roughly with the square of the gas, so A alone gives a hop of about 0.6 m. Rock 04 (7.9 %) and 05 (3.6 %) are loose rocks, not drillable outcrops. B is 0 % and C is 0.3 %. Balance has **not** been retuned. The options, for the owner, are:

- a lighter flying mass (strip the wreck to a flight core);
- higher vₑ, for example heated gas;
- more volatile-rich outcrops;
- a shorter first hop.

~160 batches at ~80 kJ each is also a long grind at the opening's charge rate, so Keep baking exists for that reason.

## Slice 5B: guided hop (implemented)

The simulation owns the hop; Godot only shows controls and draws the wreck where the core puts it.

- **Profile** (`hop_flight.hpp`): boost at a fixed tilt, coast, then a mirrored brake, along the drive (x) axis. Mass is held constant over the hop (a few kg of gas against 2.5 t). Horizontal distance is \(d = a_x t_b^2 (1 + 2a_z/g)\) and gas is \(2\dot m t_b\). The tilt is the minimum-gas choice on a 4096-step grid whose arc peaks at least **10 cm** above the start (clearance over rubble). A thruster whose thrust cannot lift the wreck that far has no valid hop.
- **Readiness:** `flight_readiness` is `ready` once the tank holds the gas for the shortest (0.10 m) guided hop. `reference_hop_kg` is now the guided 1 m cost (it was the ideal impulsive cost), `min_hop_kg` is the 0.10 m cost, and `range_m` is the guided range of the tank, capped at 3 m.
- **Take-off checks** (`hop_blocker`): opening campaign, installed thruster, measured gravity, distance 0.10–4.90 m, gas, no active work, both arms stowed, stationary, powered CPU and sensors, and a charge covering 300 J of guidance plus the CPU/sensor load for the hop time. The whole arc is swept against every registered body; resting contact the probe moves away from is not an obstacle.
- **Flight:** gas and the 300 J are paid before take-off. Each fixed step the core steers the wreck onto the arc with a bounded opening-only velocity command (`set_opening_hop_velocity`, at most 2 m/s; the main drive stays dead). The hop ends at rest exactly on the landing point. Contact with a body mid-arc aborts it: the wreck falls straight down under the measured gravity, the landing speed is recorded and the gas is spent. A guidance fault (such as overheating) aborts the same way. While a hop is in flight, saves, loads, ground trials, arm commands and velocity commands are refused.
- **Save** (`hop_flights_v1`): each hop records its ticks, direction, start x, distance, gas, abort flag and landing speed. On load: an installed, fire-tested thruster and a gravity drop test must exist; the gas must equal the recomputed guided cost for that thruster; an unaborted hop must last its planned time; hops are ordered and never in the future; and the gas spent on hops is subtracted from everything ever captured, so a hop can never be funded by gas that was not made.
- **Godot:** the Power module shows a distance picker, Hop +X / Hop -X, and a status line with gas needed against the tank, the native blocker, flight progress and the last result. The Engineering propulsion plan's "Hop flight" step is TODO while gas is short (quoting the 1 m and shortest-hop costs), NEXT in Power when the core says it can fly, and DONE after a hop.

### Evidence

- `hop_flight_tests` checks that the profile ends exactly at the target, is continuous, peaks at the 10 cm clearance, costs \(2\dot m t_b\), is never cheaper than the ideal hop, is refused by a thruster that cannot lift the wreck, and that range inverts gas. It prints `HOP_FLIGHT_UNIT_OK gas_1m_450N=3.30 kg total_s=6.23 peak_m=0.100 all_A_range_m=0.00..0.45`.
- `specimen_native_smoke.cpp` first checks the honest refusal ("Need 3.97 kg…", 3.6 g in the tank) and that an injected hop record is rejected on load. A **test-only** tank fill (`EVERWARD_SIM_TEST_HOOKS`) then flies a 1 m hop: `HOP_NATIVE_PASS thrust_n=373 dir=1 d=1.00 m gas=3.97 kg total=7.92 s peak=0.100 m landed dx=1.000000 dz=0.0e+00`. The landed save carries the hop and is rejected on load only because the test fill has no capture record.
- `test_outcrop_mining.gd` checks the binding's hop limits and its refusal before a thruster is installed. `engineering_plan_checks.gd` checks the plan step.
- Not native-tested: the contact-abort fall (no registered body lies on the smoke's arc). Not human-playtested, not GODOT_VERIFIED.

### Finding: even the shortest guided hop costs more gas than outcrop A holds for most thrusters (owner decision needed)

Gravity losses and the 10 cm climb make a guided hop much dearer than the ideal impulsive estimate slice 4C quoted. At 2.5 t, g ≈ 0.120 m/s²:

| Thruster | 0.10 m hop | 1 m hop | Ideal 1 m (4C estimate) | Range on all of A (2.08 kg) |
|---|---|---|---|---|
| 304 N (0.40 kg/s, 760 m/s) | 9.86 kg | 10.42 kg | 2.28 kg | 0 m |
| 333 N (0.50 kg/s, 666 m/s) | 3.76 kg | 4.92 kg | 2.60 kg | 0 m |
| 373 N (0.56 kg/s, 666 m/s) | 2.67 kg | 3.97 kg | 2.60 kg | 0 m |
| 420 N (0.60 kg/s, 700 m/s) | 2.11 kg | 3.43 kg | 2.48 kg | 0 m |
| 494 N (0.65 kg/s, 760 m/s) | 1.66 kg | 2.96 kg | 2.28 kg | 0.45 m |

So the 5A finding is sharper: with all of outcrop A, only the strongest thrusters can hop at all. Balance has **not** been retuned. The 5A options still apply (lighter flying mass, higher vₑ, richer outcrops); a lower clearance or a stronger valve are new ones. Thrust-to-weight matters more than vₑ here.

## Slice 5C: strip the wreck to a flight core (implemented)

Owner decision 2026-12-23 (ADR-0015 in the [decision log](DECISION_LOG.md)): answer the 5B finding by lightening the wreck, not by retuning gas, thrust or gravity.

- `flight_core.hpp` (v1 balance proposal): three dead sections the port arm's tool can cut free at 60 W.
  - Dead main-engine bell and gimbal: 420 kg, 30 kJ, 500 s.
  - Crushed forward debris shield: 330 kg, 24 kJ, 400 s.
  - Ruptured main-propellant tankage: 250 kg, 18 kJ, 300 s.
  - The wreck goes from 2,500 kg to a 1,500 kg flight core. Cuts can be made in any order, and each one already helps.
- `SimCore::start_strip` / `stop_strip` / `strip_blocker`. The checks run in this order: opening campaign only, known section, not already cutting, not in flight, not already cut free, gravity measured, no other active work, port arm deployed with its tool, probe stationary, CPU and sensors powered, and the battery holding energy + CPU/sensor load × duration.
  - A cut runs in the native step loop. It stops (energy spent, section still attached) if CPU/sensor power drops, the port arm stows or loses its tool, or the battery runs out.
  - Bakes, outcrop work, crusher seating, ground trials and hops refuse while a cut runs. Saving is refused mid-cut, like a bake.
- Mass is changed only by `strip_opening_mass_kg` (opening only). Thrust-to-weight uses today's mass, so stripping also lets a thruster that was too weak to install be mounted. The install refusal now says so.
- Save `flight_core_v1`: one record per cut (section, start, end). On load:
  - Each section must be known and appear once, with duration ≥ energy / 60 W.
  - Records must be in order, after the drop test, not overlapping a hop, and not in the future.
  - In the opening, `probe.mass_kg` must equal 2,500 kg minus the cut sections. Cuts outside the opening are refused.
  - Hop records are now validated against the wreck's mass at the time of each hop.
- Godot: Recovery "Flight core: strip the wreck" section (one button per section, Stop cut, mass and hop-gas status). It is shown once gravity is measured. The Engineering propulsion plan adds "Strip the wreck to a flight core" between the fire test and the install.
- Binding: `get_flight_core()`, `get_strip_blocker(id)`, `start_strip(id)`, `stop_strip()`.

### What the strip buys (g ≈ 0.120 m/s², 10 cm clearance, all of outcrop A = 2.08 kg)

| Opening thruster (source) | Thrust | 0.10 m hop | 1 m hop | Range on 2.08 kg at 1,500 kg | Range at 2,500 kg |
|---|---|---|---|---|---|
| outcrop A (0.53 kg/s, 694 m/s) | 368 N | 0.96 kg | 1.83 kg | 1.29 m | 0 m |
| outcrop C (0.55 kg/s, 634 m/s) | 349 N | 1.08 kg | 2.03 kg | 1.05 m | 0 m |
| outcrop B (0.54 kg/s, 604 m/s) | 326 N | 1.17 kg | 2.17 kg | 0.92 m | 0 m |

Across the whole v1 spread (0.40–0.65 kg/s, 600–760 m/s), the range on 2.08 kg at 1,500 kg is 0.65–1.73 m, so the shortest 0.10 m hop is always affordable. The weakest possible thruster (240 N) lifts the flight core (180 N weight) but not the full wreck (301 N).

### Evidence

- `flight_core_tests.cpp` (ctest): the section totals, the ranges above, and that no opening thruster can hop at 2.5 t. Output: `FLIGHT_CORE_UNIT_OK core_kg=1500 outcrop_thruster_range_m=0.92..1.29 hop_1m_373N=3.97->1.90 kg`.
- `specimen_native_smoke.cpp`, on the installed-thruster opening save:
  - It checks the refusals (unknown section, port arm without its tool, already cutting, hop during a cut, save during a cut).
  - An interrupted cut spends energy and leaves the mass and records unchanged.
  - All three cuts are then made through the real step loop. Generation is off in this test checkpoint, so a **test-only** save edit tops the battery up to 120 kJ between cuts.
  - The 1,500 kg save round-trips. Five forged saves are refused: mass without cuts, a lost record, a duplicate section, a too-short cut, and a cut before the drop test.
  - Output: `FLIGHT_CORE_NATIVE_PASS mass=1500 kg thrust_n=373 weight_n=180.4 hop_1m 3.97->1.90 kg min_hop 0.99 kg tank 3.6 g`.
- `test_outcrop_mining.gd` checks the binding keys and section costs, the refusal before gravity is measured, and that the controls stay hidden. `engineering_plan_checks.gd` checks the strip step (next, blocked, in progress, done, waiting on gravity).
- Not native-tested: a hop flown at 1,500 kg from real baked gas, and a cut stopped by power loss or by stowing the arm. Not GODOT_VERIFIED and not human-playtested.

### Caveats

- The cut-off structure is removed from the wreck's mass only. It is not a registered body, so it cannot be collected, mined or collided with.
- The wreck model does not change. The GLB has no engine, shield or tankage nodes, so there is nothing to hide.
- The section masses and energies are a v1 balance proposal chosen to meet the owner's target, not an engineering estimate.

## Slice 5D: propellant run (implemented)

### Why

Banking gas for a hop by hand is a grind, not a decision. Measured in the native core during the opening:

- While hibernating, the opening battery gains about 12 W on average across day and night (about 41 kJ per 3,333 s).
- One 0.25 kg bake costs about 80 kJ (45.5 kJ of heat plus the 75 W load over 455 s), so each batch needs about 1.8 simulated hours of recharge.
- The shortest hop needs about 1 kg of gas: roughly 80 batches, 40+ drill passes and about 150 simulated hours. By hand that is hundreds of hibernate, wait, wake, bake and drill clicks.

Probe storage (500 kg) is not the limit. No balance number changes in this slice.

### What it does

- **Native work order** (`SimCore::start_propellant_run(outcrop, target_kg)`, `stop_propellant_run`, `propellant_run_blocker`), advanced inside the step loop after the outcrop cut:
  - Bakes when at least 0.25 kg of rock is stored and the battery holds the bake reserve; otherwise drills a pass with an arm that is already at the face with its processing tool.
  - When energy is short it saves the four power allocations, sets them to zero (hibernate) and waits until the battery reaches the reserve, then restores them.
  - It finishes when the tank reaches the target. Any other native refusal stops it with that reason. If the player changes power by hand while it is charging, it stops ("power was changed by hand").
  - Each bake and drill pass goes through the same native jobs, gates, energy and records as the manual buttons. The run adds no shortcut.
- **Refusals before starting:** outside the opening; a run, bake, cut or drill already active; no target or a target the tank already meets; any bake gate except charge; no stored rock and no arm at the face; a target beyond the reachable gas ("Only X kg more gas is reachable…"); a batch costing more than a full battery at the current load.
- **Binding:** `get_propellant_run()`, `get_propellant_run_blocker()`, `start_propellant_run()`, `stop_propellant_run()`.
- **Recovery panel (bake section):** two run buttons (to the shortest hop or the reference hop for the installed thruster; with no thruster, tank + 100 g and tank + 500 g), "Fast-forward the run (up to 24 simulated h)" in 10-minute chunks, stop, and a "PROPELLANT RUN:" status line. Stopping a bake also stops the run.
- **Engineering plan:** while a run is active, the bake step reads "Propellant run: tank X of Y kg after N batches…". When the hop step cannot fly yet, it points at the propellant run.

### Evidence

- Native smoke (`specimen_native_smoke.cpp`, constant sun): blockers, the arm-at-face requirement, charging with all loads at zero, a save mid-run, completion, restored loads, a save with real baked gas that loads with no test hook, a hand power change stopping the run, stop restoring loads, and loading ending a run. Output: `PROPELLANT_RUN_NATIVE_PASS batches=4 passes=2 gas_g=52.0 sim_h=7.64 restored=yes save=real`.
- `test_outcrop_mining.gd`: binding keys, refusals (target met, no target, unreachable target), button visibility, a one-batch run started natively and finished by the panel's fast-forward button, and the gas persisting in a real save. Output: `PROPELLANT_RUN_GODOT tank_kg=0.026 wall_ms≈2600`.
- `engineering_plan_checks.gd`: the active run leads the bake step, and the hop step points at the run.

### Caveats

- The run lives in the session only. Loading a save ends it; a save made while charging stores the zeroed loads, so the player must restore power after loading.
- Drilling needs an arm and processing tool already at the outcrop face; the run does not move arms.
- No hop has yet been flown end to end from real run-banked gas at 1,500 kg. Not GODOT_VERIFIED and not human-playtested.

## Slice 5E: hop destination (implemented)

### Why

After 5D the probe could hop but had nowhere worth going. Outcrop A is 5.2% gas, B is 0% and C is 0.3%, and B and C are about 4 m away (more than a full hop). The owner chose "Add a hop destination" and then the "Rubble ridge body" option (card, 2026-12-23; ADR-0016).

### Geometry (native frame, z up; verified in the native core)

- **Outcrop D** `crash-outcrop-d`: centre (−0.55, −2.00, −3.80), radius 0.30 m, 40 kg. Its gas follows the existing per-outcrop hash rule (`outgas_measured_fraction_v1`): 6.3%. No balance number was tuned.
- **Out of reach from the start pose:** the best tool-tip face gap over the whole joint workspace of both arms is 0.644 m, above the 0.55 m working reach (`MiningSystem::kGeneration1ToolWorkingReachM`).
- **Rubble ridge** `crash-ridge-aft`: centre (−6.80, 0, −2.79), radius 1.30 m, under the tail hull sphere. It is a plain registered static sphere (`SimCore::add_opening_ridge`). Registration is refused for an empty id, a duplicate, a bad radius, or any overlap with the probe's compound envelope or another body.
  - The ground drive toward −X stops on it after 0.164 m.
  - A 0.80 m hop toward −X clears it. The minimum clearance is 1.85 cm, at the start and landing poses, checked at 36 array gimbal angles against every body in the real opening save.
- **Landed at x = −0.80:** the port arm at (90°, 90°, 20°) puts the tool tip 0.029 m from D's face, so drilling works. The gripper wrist cannot come within 0.906 m of D's surface, beyond the 0.60 m pickup reach, so **there is no cut route at D**: drill only.
- **Gas for the 0.80 m hop at 1,500 kg** (from `hop_profile_v1`): about 1.64–1.94 kg depending on the thruster's source rock (1.70 kg in the native smoke fixture). Every opening thruster fits within all of outcrop A (2.08 kg). A 0.40 m hop is refused because its landing site is on the ridge.

### Assay bake (rule change)

- Before 5E, baking needed a sample cut from the same outcrop and outgas-tested in Research. D has no cut route, so its rock could never be baked.
- Now the first bake of an unmeasured outcrop's drilled rock is its **assay**. It weighs the rock before and after, so the gas fraction counts as measured. The result reads "Assay bake: this outcrop's rock holds X% gas (worth baking | too dry to bake again)".
- After a measurement, a dry outcrop (below the propellant minimum) is refused as before.
- The unattended propellant run never assays. It refuses with "Bake one batch by hand first: it measures this outcrop's gas".
- Save loading:
  - The first batch of an unmeasured outcrop may have any fraction.
  - A batch after an outgas test or an earlier batch must be worth baking ("bulk degassing a measured dry outcrop").
  - Gas and energy are still recomputed exactly.

### Godot

- `crash_site.gd`:
  - `DEST` and `RIDGE` constants, with visuals drawn at the native bodies.
  - `seed_destination()` for new games and older checkpoints. In an older save whose probe already overlaps the ridge, the core refuses the ridge and the game continues without it.
- `earned_eye.gd` checkpoint contract: D and the ridge are optional. When present they must be exactly the authored spheres, and D is never cut. D is also an accepted research-station portion key.
- Recovery panel:
  - At x ≈ −0.80 the outcrop controls work D: its drill pose, and the status line "OUTCROP D (hop destination, no cut route; drill only)".
  - A cut at D is refused with the reason. D is in the bake list.
  - Unmeasured rock shows "Assay bake: bake drilled rock to measure its gas".
- Power module: "Hop to outcrop D (0.80 m −X)" and "Hop back to the crash site". They are visible when D exists and gated by the native `hop_to_blocker`.
- Engineering plan: "Hop to outcrop D and drill it" follows "Hop flight". It leads in Power when a 0.80 m hop is fundable, in Recovery once landed, and is done once rock has been drilled from D.

### Evidence

- Native smoke (`specimen_native_smoke.cpp`):
  - `RIDGE_DRIVE_NATIVE_PASS stopped_after_m=0.1639 pulses=31`: ridge registration refusals, then every pulse the battery allows; the probe never gets past the ridge.
  - `HOP_DEST_NATIVE_PASS reach_start=0.644 m gap_at_D=0.029 m hop=0.80 m gas=1.70 kg peak=0.131 m partial=refused back=clear`, on the 5C flight core with a test-only tank fill.
  - `ASSAY_BAKE_NATIVE_PASS fraction=0.052 gas_g=13.0 restored=yes`.
  - A forged save with a second batch of a measured dry outcrop is refused.
- `test_outcrop_mining.gd`:
  - D and the ridge are seeded at their authored places, with scene geometry.
  - The panel works A at the start.
  - D is unmeasured, and the hop to D waits for a thruster.
  - A pre-5E checkpoint validates and gains both bodies on restore; moved bodies are refused.
  - The assay-bake and run-refusal texts are checked.
- `engineering_plan_checks.gd`: the step's order, lead and done states.
- Full local runs on this branch:
  - native ctest 67/67;
  - Godot: outcrop mining 417, integrated progression 2845 (includes the plan checks), research 978, engineering 75, player experience 148, opening feedback 67, save games 35, control 29, explore 84, opening startup PASS;
  - Python 531 OK.

### Caveats

- D is visible from the start rather than found by survey. A real survey-found site would need a new scout or optics step.
- The hop to D is native-tested only with a test-only tank fill. No real save yet holds enough gas, and the panel's "at D" state is not exercised in Godot because no Godot test can fly the hop.
- Pressing the drive into the ridge settles the contact about 11 µm deeper per pulse (0.35 mm over a full battery). That is existing contact-step behaviour; passing the ridge would take roughly 900 pulses. It is not fixed here.
- The assay bake reveals the fraction only after a full batch's energy is spent. Its pre-bake energy quote, which depends on the fraction, is shown as before.
- Not GODOT_VERIFIED and not human-playtested.

