# Earned first eye — stationary playable acceptance slice
Run this scene directly in the existing Godot project with the native extension built:
godot --path tools/godot/world-spike res://earned_eye/earned_eye.tscn
O requests sensor power, X disconnects it. The world begins black, and a 160x90 monochrome feed is drawn only while live native allocations, battery and integrity meet the provisional optical gate. The camera is mounted at the stage 08 OpticsSocket, facing outward from the core. No time-based reveal, external camera, mining, movement, or audio. The placeholder crash site is not a canonical planetary environment.
This is an opt-in vertical slice, not the default game or an authoritative camera hardware/construction model. It uses the existing canonical EV-0001 runtime with its 75 W baseline generation, large existing battery and damaged-integrity fixture. Propulsion power is isolated and no movement action is exposed; the native hardware-presence model remains unfinished. No full solar arrays are fitted. The provisional 50 W sensor and 25 W CPU thresholds reuse the existing scan/policy floors, not a calibrated camera. The player energizes an existing damaged optical head; construction, signal repair, dedicated optical hardware state, solar-fragment accounting and actual acoustic progression are future work. No save files are written.
Test:
godot --headless --path tools/godot/world-spike --script res://earned_eye/test_earned_eye.gd
Azathoth Godot 4.7.2 native extension: EARNED_EYE_PASS checks=24, exit 0. Includes actual native commands, 20 seconds without reveal, blackout on lost computation power, legacy balanced load and net battery drain above baseline, and no movement. Existing awakening guide 43 checks and stage 08 import 43 checks passed. Headless tests verify node states and native readback, not displayed pixel content; interactive visual acceptance remains pending.

## Fix_It engineering terminal
The terminal now opens immediately in this scene; Tab toggles between the onboard computer and the optical feed. Inspect one of six projects and explicitly set an active project. Selection is independent of ranking and persists within the current scene session; it does not construct, repair, consume materials, or write a save. The optical test button alone routes a real native power command, and only when its project is inspected and the observed diagnostics permit a test. Missing recipes and prerequisites remain explicit. Actual battery energy, stored material mass, and sensor feed state are read from the runtime. Periodic samples rank generation and storage investigation higher when energy falls; no inference of battery capacity, chemistry, or solar output is made. The legacy 75 W runtime remains a fixture. Scores, six starter entries, layout and the sampling cadence are provisional design choices.
Test: godot --headless --path tools/godot/world-spike --script res://earned_eye/test_engineering_terminal.gd
Azathoth: ENGINEERING_TERMINAL_PASS checks=27; earned-eye 24, awakening guide 43, stage08 import 43 all passed. Headless tests exercise actual UI nodes/signals and native commands, not visible pixel layout. Construction, research, typed inventory/recipes and save persistence remain outstanding.


## Onboard computer modules
Engineering remains the default page. Power, Materials, Diagnostics and Knowledge pages are available before vision; they share a read-only native telemetry snapshot. Power distinguishes charge from unverified capacity/generation; Materials reports actual total mass and storage capacity, not fabricated composition. Diagnostics reports native CPU/sensor/thermal integrity and distinguishes the absent starting drive from the legacy runtime's drive integrity. Knowledge deliberately reports unidentified environment and unknown composition rather than inferring discoveries from a camera feed. Switching modules preserves project selection and does not change native state. Layout, module names and ordering are provisional; no persistent knowledge database, manufacturing, flight integration or new simulation authority. Godot headless terminal checks=49, earned eye=24, awakening guide=43, stage08=43, all passed. Interactive pixel acceptance outstanding.

## Named save games (Dec 22)

The onboard computer has a **Saves** tab, also opened by **F5** from anywhere and by **Save or load game** in Recovery. Type a name (or leave it blank for "Save 1", "Save 2" and so on) and select **Save game** or press Enter. Every save is a new file stamped with its date and time; saving never replaces an earlier save. The list shows name, local date and time, mission time and battery, newest first. Select one, then **Load selected save** or **Delete selected save**; both ask first.

Files are `user://saves/save-<unix time>-<nnn>.json`. Each is an ordinary version 1 opening checkpoint with extra keys (`save_name`, `saved_unix`, `played_s`, `reserve_fraction`) that `restore_opening_checkpoint` ignores, so the native save format and the checkpoint contract are unchanged. The single checkpoint from earlier builds (`user://genesis-opening-v1.json`) appears in the same list as "Opening checkpoint". A damaged file is listed but cannot be loaded.

Saving still waits for a quiet moment (no arm job, drive pulse or seated fixture) and says what it is waiting for. Loading does not: it replaces the whole game, so it works mid-job. The save is always checked on a separate simulation first, and the current game is kept if it is refused.

Test: `test_save_games.gd` (real scene and native extension, in its own folder).


## Research terminal and opt-in bench
The Research tab now reads question states and session observations from the native C++ laboratory via EverwardSim. Selection and actions are separate; the native bridge rechecks readiness, and exposes no hidden material threshold. In a normal opening there are no acquired research samples and execution is blocked. Production physical sample collection and tool-contact integration are not yet implemented.

For isolated developer testing, launch:
godot --path tools/godot/world-spike res://earned_eye/earned_eye.tscn -- --research-demo
This explicit bench seeds two opaque lots (0.5 kg and 0.75 kg), a ready port tool and synthetic sample placement/1000 N applied load. It does not represent earned gameplay hardware or real camera-to-sample contact. Fix_It automatic repair is disabled in the bench so it does not consume the test samples. Optics initially have no power; use the existing optical power test before inspection. One lot fractures, one resists, and the UI updates questions and displays actual native energy debits and mass conversion. The bench cannot export or import a campaign save; reset clears its journal and inventory. Normal startup never calls the bench initialization API. Journal persistence, thermal experiments, calibrated force, physical acquisition and production gameplay integration remain outstanding.

Validation on Azathoth: rebuilt the extension from current C++ sources with MSVC C++20 against the existing compatible godot-cpp static library; Godot 4.7.2 headless RESEARCH_TERMINAL_PASS checks=33, existing engineering terminal=49, earned eye=24, awakening guide=43, stage08 wreck import=43; all exit 0. SCons attempted a full dependency rebuild; stopped only that spawned build and used direct compile/link. DLL SHA256 F9AE1D8CB02A7371E25ABC4ABF95F11E7367575569AF10DE3F2863D1719ADCA2. Rendered layout and human playtest not verified.

## Genesis IV - Slice 1: integrated first recovery

Launch the new opt-in scene (the existing diagnostic scene and default world-spike entry point are unchanged):

```sh
godot --path tools/godot/world-spike res://earned_eye/awakening.tscn
```

The opening starts blind with empty inventory and one fixed, physically registered 0.42 kg local specimen at an authored reachable port-arm pose. Restore optics through Engineering or O, open Recovery, and explicitly request acquisition. The route follower deploys the surviving port arm, requests native target selection and collision-aware planning, submits one native waypoint at a time and waits for convergence, grasps, replans while carrying and delivers through the native intake. It never advances time independently or credits inventory. Pausing or losing optics prevents issuing subsequent commands; a previously issued native motion can finish. Blocked routes can be retried without spawning replacement material. A 15-second nonconverging waypoint timeout preserves native state. Closing the terminal does not stop a player-authorized acquisition. Open Research after the physical intake receipt appears; stage and inspect, fit the processing tool in Recovery, seat the lot and perform electrical screening. The journal and completed native save are authoritative. There is no new save-file UI; active-route persistence and cancellation/withdrawal UX remain open.

This is a scoped integration step, not the complete two-hour opening or a procedural scan/ore world. The fixed native target is a crash-site proxy, not a visible aligned world mesh; the Recovery tab is diagnostic telemetry, not a camera image of the arm. The existing 75 W baseline and legacy hardware fixture are unchanged. No propulsion or additional perception capabilities are granted. The developer research bench and ordinary first-eye scene remain separate.

Local verification: rebuilt native GDExtension against merged main, native specimen transport/processing regression and MAPS smoke passed; headless `test_awakening.gd` 30/30, research 432/432, engineering 58/58, earned eye 24/24. The existing engineering test's obsolete chemistry label was updated to match the current dependency graph. No visual pixel capture, performance measurement, human playtest, battery integration or G3-G5 acceptance is claimed.

```sh
godot --headless --path tools/godot/world-spike --script res://earned_eye/test_awakening.gd
```

## Genesis IV - Slice 2: opening energy and endurance

The integrated awakening scene alone opts into a native persisted fixed-fragment energy profile at initial setup. It replaces the legacy 75 W generator with a provisional 0.5 m² fragment, 20% conversion efficiency and 50% integrity (50 W peak at 1000 W/m² effective irradiance). A 600 s authored triangular light cycle begins at peak illumination, reaches darkness at 150 s, resumes at 450 s and repeats. Initial reserve is 24 kJ of 120 kJ. The fixed-step native bus accounts for allocated load and clamps reserve; no full Mark 1 arrays, baseline generation or propulsion can be enabled through the opening profile. The diagnostic/legacy scene retains existing behavior. The profile persists in the native snapshot; light is derived from saved simulation time, and restore discards residual wall ticks from the previous session.

The Power page exposes CPU (25 W), optics (50 W), thermal (25 W), reserve, generation, allocated load, net rate and conditional endurance. Hibernation isolates loads; depletion sheds powered circuits and stops scanning, and subsequent light recharges passively. Player explicitly restarts CPU and optics. Fix_It suspends repair execution when CPU power or reserve is unavailable and prioritizes critical energy advice. The visual direct light and ambient intensity use the same native effective irradiance; no simulated physical orbit or verified optical render is claimed.

Tests: native opening energy regression in specimen_native_smoke.cpp; Godot test_survival_energy.gd; test_awakening.gd, research, engineering, earned eye and MAPS regression. Parameters are provisional balancing choices, not identified planetary conditions or final battery specifications. Arm actuator work, standby leakage, individual battery pack dynamics, power-aware thermal/illumination geometry, active process saving, visual/performance acceptance and two-hour balancing remain future work.

## Genesis IV - Slice 3: installed component presentation

The actual imported stage-08 wreck now carries two independently addressable auxiliary mounts under CoreSocket. The center of each plate is placed at the nearest rear ray/triangle intersection on the imported core mesh. Tray geometry uses the nominal 100 mm length from the provisional recipe; its depth/width, battery envelope, mounting plates, bands and terminals are authored presentation proxies. The original rig and starting battery are unchanged. The new assemblies appear only when the native physical-intake tray receipt or experimental-cell installation record says installed, never merely because material is banked, a part is formed, or capacity is larger. Refresh derives visibility and lot identity from the current native snapshot; restoring earlier saves removes stale geometry. No installation, energy or material commands are issued by presentation.

Open Hardware in the onboard terminal after restoring optics. It renders a rear-core engineering inspection using a separate viewport into the actual scene; this is explicitly a reconstruction rather than a new sensor or physical external camera. The image is unavailable while blind, in the developer bench, or when the menu is closed. The view shows mounted lot identity, mass and native capacity contribution; no additional capacity or hardware is awarded by viewing. Native time continues independently.

Local Godot tests use the real manufactured tray sequence in test_research_terminal.gd (452 checks) and the physically earned experimental battery from experimental_cell_native_smoke.gd. To reproduce battery presentation tests, create an empty temporary directory and run:

```sh
godot --headless --path tools/godot/sim-binding/project --script res://tests/experimental_cell_native_smoke.gd -- --hardware-fixture-dir=/absolute/temp/dir
godot --headless --path tools/godot/world-spike --script res://earned_eye/test_installed_hardware.gd -- --hardware-fixture-dir=/absolute/temp/dir
```

The fixtures are test-only native saves generated by real acquisition, qualification, manufacture and installation; do not commit them. CI isolates the standard earned-eye scripts and actual wreck GLB from custom-voxel dependencies and runs both presentation regressions against the built Linux extension. Local Windows/Godot hardware test: 21/21 checks, including banked/installed/rollback, arm-transform independence, read-only refresh and camera gating. Native specimen/energy and MAPS, awakening, survival, engineering and earned-eye regressions passed.

Scope: visible socket-linked geometry only; no authoritative collision envelope, inertia/mass-distribution change, structural certification, separate electrical branch, installation animation, final art, pixel capture, frame-time measurement or human acceptance. Hardware refresh follows terminal snapshots (approximately one second) and immediate Hardware-tab entry. Existing native capability and conservation rules remain unchanged.

## Genesis IV - Slice 4: Earned material metrology
Research now permits installing a single fixture metrology attachment from an available QC-passed conductor, at 200 J of timed work. The entire conductor is committed to installed hardware provenance (not available for later battery recipes). On a distinct, optically inspected intact sample before phase research, the powered zero-load fixture can run a nondestructive 50 J volume-proxy measurement. Radius range 10-150 mm; sphere volume is rounded to 1 cubic centimetre, and apparent density is collected mass divided by this quantized volume. This is not a direct displacement measurement, chemical identification, true grain density, calibrated industrial instrument or XRF assay. CPU and optics power must remain available; abort or loss of power preserves material and spent work without a completed receipt. Native save validation enforces work, chronology, single instrument, exclusive part consumption, specimen eligibility and deterministic proxy volume. The Hardware view shows the new earned core-mounted geometry; Observe reconstructs live fixture progress, never reveals a final volume before completion, and does not drive simulation time. Native both-arm regression: 420 g sample, 905 cm3, 464.1 kg/m3; Godot Research 476/476, Hardware 21/21, Awakening 30/30, Survival 21/21, Engineering 60/60, Earned Eye 24/24, battery and MAPS PASS. Geometry is provisional; physical optical calibration, component supply chain beyond the conductor and reused fixture, assembly animation and rendered-image acceptance remain outstanding. The Linux parity workflow retries the known first-import shutdown crash only if extension cache exists, requiring a successful second import; failures of actual tests are never suppressed. Linux CI remains a separate gate.

## Genesis IV - Slice 5: First manufactured solar collector
A physically acquired, refined, QC-passed electrical conductor can undergo the separate photovoltaic screening, forming, load QC and installation sequence (100/400/100/100 J timed work). Screening uses a fictional source-derived loaded voltage at 1000 W/m2, 10 ohm reference load and zero dark response; negative screening blocks forming. Forming transfers the full precursor mass to campaign-solar: inventory. Independent modeled load QC can reject the formed collector. A successful QC result determines peak output V^2/R, and installation consumes the part into persistent mounted provenance, enabling a single fixed auxiliary collector on the awakening bus. Native output scales linearly with the existing effective irradiance; no power is credited during experiments or in darkness. CPU/optics and zero-load fixture are required, interruption retains inputs and spent work without completion. Save validation ties the peak rating, exclusive precursor consumption, stage work/ticks and mass to evidence; legacy snapshots remain compatible. Observe shows fixture progress and Hardware mounts the earned panel; Power and Fix_It use actual total generation. Example native test: 1.42884 W peak, on top of 50 W existing fragment. Local Research 516/516, Hardware 21/21, Awakening 30/30, Survival Energy 21/21, Engineering 60/60, Eye 24/24, native collector on both arm paths, MAPS and battery regression PASS. Tests earn the precursor via physical acquisition and manufacturing, then use an explicitly test-only opening-energy checkpoint because the current single authored opening specimen is insufficient for the full route. Expanded acquisition, final science/material chemistry, actual junction construction, independent insulator/cabling, rated efficiency, collector orientation/thermal/collision, real rendered acceptance and integrated player progression remain open. Do not interpret this provisional coupon recipe as an actual photovoltaic material qualification. CI repair #559 is a prerequisite for a clean merge.

## Genesis IV - Slice 6: bounded ground-mobility prototype
A physically earned QC-passed conductor can be qualified using a 100 J timed actuator force-proxy test. A result of at least 125 N enables 400 J combined fabrication/installation in the existing fixture, consuming the full conductor into installed provenance. The single opening drive rating is tied to the validated receipt. CPU and optics must remain powered during fixture work. Ground trials require both arms stowed, stationary native state, no active acquisition or fixture work, operational subsystems and more than 400 J reserve. The explicit +/- native X trials prepay 400 J, last at most approximately four seconds and use acceleration from modeled force / native mass with a 0.05 m/s speed cap. Existing swept-contact resolution remains authoritative; contact, loss of required power, manual brake or trial completion terminates movement. No refund or free energy; saves/loads blocked during active trial. General flight commands and propulsion allocation remain locked for the opening profile. The Power page exposes stow, forward/reverse trial and brake, while the optical camera and wreck translation follow native position. Native both-arm regression: 182 N proxy and 0.18325 m displacement, save roundtrip and forged rating rejection. Godot research 538/538, awakening 30/30, survival 21/21, engineering 60/60, earned eye 24/24, hardware 21/21, battery and MAPS pass. Tests use an explicitly test-only opening-energy checkpoint with a physically earned conductor. This is a provisional local traction demonstrator, not a validated motor design or real measured terrain friction, wheel geometry, slope, flight thruster, reaction mass or full natural opening progression. No new mounted actuator geometry or rendered acceptance is claimed.

## Ordered Engineering plans (owner request, Dec 20)

Every Engineering project now shows a numbered, color-coded plan at the top of its detail: each step says what to do and where (Research, Recovery, Power), and is marked DONE, NEXT, READY, BLOCKED (with the native refusal), TO DO or NOT IN THIS BUILD YET. Solar and ground mobility list the full specimen-to-installation route for the planner's chosen lot; battery and vibration sensor follow the prerequisite graph; optics, energy reserve and manipulator have short explicit plans; per-lot research and instruments show their own route. "Go to step N" only navigates to the right screen or Research question; it never runs, consumes or installs anything. The active-project line also names the next step. Logic: `engineering_plan.gd`; checks: `engineering_plan_checks.gd` (run inside `test_integrated_progression.gd`). Local Godot 4.7.2 headless with the rebuilt Linux extension: engineering 75, integrated progression 887, research 954, player experience 126, opening feedback 61, all PASS. Rendered legibility and a human playtest are not yet verified.
## Research readiness checklist (D02/D05/D06/D09/D10 slice, Dec 20)

The selected Research question now shows a READINESS checklist under its pinned summary: specimen in storage, CPU/optics/thermal power as the question needs, stored energy against the native work estimate (needed, stored, shortfall), staging, port tool, fixture seated or held by another lot (named, with Release), zero load or applied load, and finally the simulation's own gate, which also carries recipe limits such as the 0.400 g shortfall. Each unmet row is a button that focuses the existing control that fixes it; nothing is switched, seated or run for the player, and a green checklist never enables a blocked run. Logic: `research_readiness.gd`; checks: `research_readiness_checks.gd`. The integrated journey asserts that every real native-ready stage shows no unmet row. Local Godot 4.7.2 headless with the Linux extension: integrated progression 947, engineering 73, research 954, player experience 126, opening feedback 61, all PASS. Rendered legibility and a human playtest are not yet verified.

## Graphics pass 1: presets, tone and surface detail (Dec 20)

`visual_quality.gd` adds data-driven Low / Medium (default) / High presets for the opening world, chosen with the user argument `--graphics=low|medium|high`. All presets use AgX tone mapping with raised exposure, slight contrast, soft sun shadows and depth haze whose colour matches the lit background, so distant ground fades into the horizon instead of ending in a hard line; the haze follows native illumination and adds no light in darkness. Medium adds screen-space ambient occlusion (contact shading) and subtle glow; High adds screen-space indirect light and volumetric fog for light shafts. The crash-site rock and ground shader now derives surface relief normals, darker recesses and roughness variation from its existing procedural noise. Presentation only: collision, specimens, information and controls are identical at every preset, and the first eye remains the damaged 160x90 monochrome feed. Checks: `visual_quality_checks.gd` (in `test_integrated_progression.gd`). Rendered with Godot 4.7.2 Forward+ on software Vulkan (lavapipe) for before/after captures; frame cost on the Iris Xe laptop is not measured yet.

## Graphics pass 2, slice 1: ground and horizon (Dec 21)

`crash_ground.gd` dresses the crash-site basin. Each native collision rock now sits in a low rubble apron instead of hovering above the floor (the apron peaks inside the rock's lower third, so the rock's own size and silhouette are unchanged). Seeded regolith stones gather in patches around the probe, with a few larger cobbles that cast shadows; density follows the graphics preset (Low 500, Medium 1200, High 2400). A broken ring of eroded ridges and mesas 26-58 m out replaces the ruler-flat horizon and fades into the existing depth haze. Presentation only: no collision, specimen, deposit or information changes, and every stone keeps clear of specimens, shelves, the outcrop, its pickup point, the storage cache and the native rocks. Checks: `visual_quality_checks.gd` (in `test_integrated_progression.gd`). Measured on software Vulkan (lavapipe, CPU only) at the 160x90 first-eye size: Low 30 -> 35 ms, Medium 35 -> 44-47 ms, High 68 -> 78 ms per frame; software timing overstates per-vertex cost, and laptop GPU frame rate is not measured yet.

### Grounded wreck (Dec 21, owner: "we probably aren't magically hovering")

The native probe drives level at native z 0 while the basin bodies (rocks, outcrop, cache, station, worker bot) sit on a native floor near z -3.75, so the wreck used to hang ~3 m in the air. Without moving any native coordinate, `crash_ground.gd` now builds a bedrock spine under the wreck along its whole drive line: the crest sits at y -1.0, just under the hull's lowest part (the mount adapter), an undercut scarp drops to the basin on the arm side, and a broken rim and wide talus flank fall away on the far side, pulling in wherever a native rock sits. The crest's arm-side edge stops at x -0.30, so the hull overhangs the scarp lip and the first eye keeps a clear view down to the outcrop, pickup point, cache, station, bench and bot route (checked by ray tests; the recovery occlusion probe result is unchanged). A little grit lies on the crest ahead of and behind the wreck.

### Hull materials (graphics pass 2, slice 2)

`hull_materials.gd` adds surface detail to the wreck body in the probe material language of LOOK_DEVELOPMENT (canon sheet 07): machined and dark alloy get plates with recessed seams, corner fasteners and bead-blast roughness grain; composite gets a fine weave; bronze rails and steel joints get scuffed, edge-worn flats. Only per-surface overrides are added: authored colours and metalness stay, the imported materials (shared with the port arm) are untouched, and the `arm_*` meshes, optics, harness and installed hardware keep their own materials. Textures come from native Image calls once per family and size (Low 256, Medium 512, High 1024 px) and are projected in object space so they move with the wreck. The spine's far shoulder stays below the crest so the first eye still sees the far-side native rocks (ray-checked).

## Mine slice 1: crash-site outcrop (owner-approved crash-site scale, Dec 21)

First step of the mine → storage → research loop. A fixed, partly buried bedrock knob (`crash-outcrop-a`, 0.30 m sphere, 1.2 kg) sits beside the port arm at the crash site. Recovery → **Cut outcrop sample** deploys the port arm, fits the processing tool and moves the tool tip to the face (native planner, tool-tip gap rule shared with G3 mining). The cut is prepaid **600 J** and needs **30 simulated seconds** with CPU and optics powered and the tool held still; it then frees one **0.100 kg** loose sample at a fixed pickup point on the floor beside the knob. Stop cut, power loss, moving the arm or starting other fixture/arm work interrupts it: the energy is not refunded and no sample appears. Nothing is credited to inventory by cutting. The loose sample becomes "Outcrop cut sample NN" in Recovery and is collected with the ordinary Acquire route (tool removed, gripper grasp, intake), which records a normal physical intake receipt, so it can be tested in Research like any specimen. One loose sample at a time.

Native: `add_opening_outcrop`, `get_outcrop`, `get_outcrop_cut_blocker`, `start_outcrop_cut`, `cancel_outcrop_cut`, `get_last_outcrop_result` in `everward_sim_core.hpp`. The outcrop is an ordinary persisted world deposit whose material carries the reserved `outcrop:` prefix, so instant G3 `mine_deposit` refuses it and `add_deposit` cannot forge one. No new save fields: deposit stock, loose samples and receipts use the existing `world_deposits`, `static_bodies` and `specimen_provenance`. An active cut is session-only (save/load refused while cutting, like a ground trial). Opening checkpoints validate the outcrop, cut count against stock, and each cut sample as either loose at the pickup point or banked; checkpoints saved before this slice still load and gain the untouched outcrop.

Provisional design constants: energy, time, sample mass and outcrop size are balancing choices, not a measured rock. (Mine slice 2 grew the outcrop to 40 kg and made every cut sample share the outcrop's material identity.)

Tests: `test_outcrop_mining.gd` (real scene and Recovery buttons: stop forfeits energy, full cut, pickup, Research receipt, loose and banked checkpoints, pre-outcrop checkpoint migration, forged stock rejection) and the `outcrop_cut=pass` block in `specimen_native_smoke.cpp`. Local Godot 4.7.2 headless with the rebuilt Linux extension: outcrop mining 38, integrated progression 1598, research 954, player experience 129, opening feedback 67, opening startup and occlusion probe pass; native specimen smoke and parity (49 lines) pass. One rendered capture (llvmpipe, OpenGL) shows the knob, tool contact and loose sample; no human playtest yet.

## Mine slice 2: drill bit, bulk drilling and material categories (Dec 21)

Owner request: a drill that goes back to the rock we only took scrapings of and mines it in bulk, and categorized materials.

- **One material per rock.** `material_source.hpp` maps a cut sample's source (`crash-outcrop-a:cut-NN`) to its rock, and every hash-derived property model (fracture threshold, resistance, heat capacity, melt, refinement, tray, lens, XRF, drive and so on) keys on the rock. All cut samples and all drilled rock from one outcrop test the same. Checkpoints from slice 1 that already recorded tests on a cut sample may fail validation, because that sample's recorded results came from its old per-sample model.
- **Drill bit.** Recovery → **Grind drill bit from <lot>** turns one whole intact banked lot into the bit, if its crush receipt shows *no fracture at 750 N* and it weighs at least 50 g. Prepaid 400 J, 20 simulated seconds, CPU and optics powered; stopping forfeits the energy and keeps the lot. The lot's mass moves to stored material `drill-bit:<lot>`, so the fitted bit persists as ordinary inventory with no new save field. One bit at a time; save validation rejects a bit without matching hard-lot evidence.
- **Bulk drilling.** Recovery → **Drill outcrop (1500 J, 60 s, 0.5 kg)** uses the same arm route and face pose as a cut. Each pass is prepaid and needs the bit on the face for 60 simulated seconds; the cuttings go straight into probe storage as `bulk:crash-outcrop-a` and debit the outcrop. **Keep drilling** starts the next pass whenever the native gate allows it. Stopping or interruption forfeits that pass's energy and produces nothing. Storage capacity is enforced; save validation rejects bulk rock beyond what its outcrop gave up.
- **Bigger outcrop.** The outcrop is now authored at 40 kg. Cut samples are counted by their identities, so drilling never changes the cut count. A slice-1 checkpoint (1.2 kg outcrop) still loads and grows once to 40 kg, keeping its cuts.
- **Drill head, arm and sound.** While a bit is fitted the port tool shows a drill head (motor collar, warning band, fluted bit). It spins from simulation time (fast while drilling, slow while cutting) and throws dust only while the native job runs. The load-bearing arm links gained cosmetic actuator rams and cable looms; collision and reach are unchanged. A new `drill` machine-sound loop plays only during a native drill pass; cutting and bit grinding use the existing forming-work loop.
- **Material categories.** The Materials catalog tags every lot from its own measurements: Conductor / Insulator (refined QC) or conductor / insulator candidate / resistive (raw screen), Hard (drill-bit grade) or Brittle (broke at N), Meltable or Refractory under test, otherwise Untested. A BULK ROCK section lists drilled rock with the categories of its tested cut samples, and the fitted drill bit.

Native: `grow_opening_outcrop`, `get_fitted_drill_bit`, `get_drill_bit_blocker`, `start_drill_bit`, `get_drill_blocker`, `start_drill_pass`, `get_outcrop_job`, plus `drilling`, `drilled_kg` and `bulk_stock_kg` in `get_outcrop`.

Tests: `test_outcrop_mining.gd` now 70 checks (adds slice-1 checkpoint growth, soft lot refused for a bit, banking and crush-testing a hard lot, bit grinding, Keep drilling over two passes, stop, drill head, dust, spin and sound, Materials categories and bulk rock, persistence) and the `outcrop_drill=pass` block in `specimen_native_smoke.cpp` (including forged bit and bulk saves). Local Godot 4.7.2 headless: outcrop mining 70, integrated progression 1599, research 954, player experience 129, opening feedback 67, occlusion probe pass; native smoke and ctest (60) pass. One rendered capture shows the drill head and dust at the face; no human playtest yet.

## Mine slice 3: storage cache (Dec 21)

The first structure the probe builds. Recovery → **Build storage cache** routes the port arm to a fixed site beside the outcrop (`CACHE` in `crash_site.gd`, 0.30 m sphere, tool gap about 0.03 m at [55, 60, 40]). Building uses **5.0 kg of drilled rock**, a prepaid **3000 J** and **60 simulated seconds** with the tool held at the site and CPU and optics powered. Stopping or interruption forfeits the energy and uses no rock. The cache is a rubble-walled bin that holds **30 kg**.

**Store rock in cache** moves drilled rock from probe storage into the cache, one arm load at a time: up to 2.0 kg per load, 200 J and 15 s each. It repeats until the rock is all stored or the cache is full. **Take rock from cache** moves one load back. An interrupted load moves nothing.

The scene draws the bin once the native body exists, with a fill level that rises with the stored mass. The Materials catalog's BULK ROCK line now shows rock in storage and rock in the cache separately. Building and transfers use the existing forming-work machine sound.

**Save data.** This adds the owner-approved save field `opening_structures`: body id, kind `cache`, built tick, 30 kg capacity and stored `bulk:<outcrop>` masses. It is written only when a structure exists, so older saves serialize byte-identically.
- Load validation requires a matching `cache:<id>` collision body and contents within capacity.
- Drilled rock in probe storage plus rock in caches must not exceed what its outcrop gave up.
- Opening checkpoints validate the cache's position and radius.
- Save and load are refused while a build or transfer runs.

Native: `get_cache`, `get_cache_build_blocker`, `start_cache_build`, `get_cache_transfer_blocker`, `start_cache_transfer`. `get_outcrop_job` kinds now include `build`, `store` and `take`.

**Tests.**
- `test_outcrop_mining.gd` grew to 87 checks. The new checks drill 6 kg, build the cache, store all the rock, take one load back, check the visual, catalog, sound and checkpoint persistence, and reject forged cache contents.
- `specimen_native_smoke.cpp` has a new `storage_cache=pass` block that checks the site gap, an obstructed site, build, store, an interrupted take, the save round trip, and forged saves.

## Mine slice 4: research station (Dec 21)

The second structure, built beside the cache from cache rock. Recovery → **Build research station** routes the port arm to a fixed site (`STATION` in `crash_site.gd`, 0.25 m sphere, tool gap about 0.03 m at [65, 30, 60]). Building needs the cache and uses **8.0 kg of cache rock**, a prepaid **4000 J** and **90 simulated seconds** with the tool held at the site and CPU and optics powered. Stopping or interruption forfeits the energy and uses no rock.

**Prepare test portion** has the station turn **0.100 kg of cache rock** into a loose test portion on its bench for **300 J** and **20 s**. The portion is `<outcrop>:portion-NN` (lot `<outcrop>-portion-NN`), the same material as the outcrop (`material_source_key`). It is collected with the normal **Acquire** route (gripper wrist on the bench point at [75, 30, 0]) and then banked and tested in Research like any lot. One loose portion at a time; up to 99 per outcrop. An interrupted preparation uses no rock.

The scene draws a rubble plinth with a metal deck, a bench post and tray under the portion, and a status lamp that turns amber while a portion is prepared. The Materials catalog counts banked portions with the outcrop's rock. Building and preparation use the forming-work machine sound.

**Save data.** `opening_structures` gains kind `station` (capacity 0, nothing stored). Older saves serialize byte-identically.
- Load validation requires a matching `station:<id>` body and a cache that was built no later than the station.
- Test portions must weigh 0.100 kg. Their mass, plus drilled rock in storage and in caches, must not exceed what the outcrop gave up.
- Opening checkpoints validate the station's position and radius, and each portion loose on the bench or banked with its receipt.

Native: `get_station`, `get_station_build_blocker`, `start_station_build`, `get_portion_blocker`, `start_portion`. `get_outcrop_job` kinds now include `station` and `portion`.

**Tests.**
- `test_outcrop_mining.gd` grew to 119 checks. The new checks drill and store 9 kg, build the station, prepare a portion, acquire it from the bench, inspect and crush it, check the visual, catalog, sound and checkpoint persistence, and reject a station without a cache and a forged portion.
- `specimen_native_smoke.cpp` has a new `research_station=pass` block that checks the site gap, build, an interrupted preparation, the bench point, the save round trip, and forged saves.

## Mine slice 5: first worker bot, the miner (Dec 21)

A small tracked bot that drills the outcrop and hauls the rock to the cache on its own, so the arm stays free for Research. Recovery → **Build mining bot** needs the station, the cache and a fitted drill bit. It uses **4.0 kg of cache rock**, a prepaid **6000 J** and **120 s** at the station. The fitted bit moves into the bot.

**Start/Stop mining bot.** The bot works a fixed loop (`BOT` route in `crash_site.gd`): dock → outcrop → drill → cache → unload → back. It has its own **12 kJ** battery and carries **1.0 kg**. It charges from the probe at **40 W** only while docked and working, and never takes the probe below **20 kJ**. It leaves the dock once it holds 4000 J (two drill passes, the trip and the unload). It drives at 0.05 m/s for 6 W. Each drill pass is the same 1500 J / 60 s / 0.5 kg as the arm's, prepaid from the bot's battery. Unloading costs 100 J and 15 s and fills the cache. When stopped, it finishes its current step, returns and parks.

The scene draws a chassis on tracks with a cargo tray, a load that grows with cargo, a drill cone that spins only while drilling, and a lamp coloured by state. The bot faces the rock while drilling and the cache while unloading.

**Save data.** New `worker_bots` field, written only when a bot exists, so older saves serialize byte-identically. Load validation:
- Requires a cache, a station built no later than the bot, the outcrop, and a matching `bot:<id>` body (radius 0.12).
- The bot's bit lot must have a 750 N no-fracture receipt and must not also be fitted to the arm.
- Battery, cargo and job timers must be in range, and cargo counts in the outcrop's mass balance.

Native: `get_bot`, `get_bot_build_blocker`, `start_bot_build`, `set_bot_working`. `get_outcrop_job` kinds include `bot`.

**Tests.**
- `test_outcrop_mining.gd` grew to 143 checks: build the bot, charge it, drive, drill, checkpoint mid-pass, haul 1 kg into the cache, stop and park, and reject a forged battery and a forged outcrop.
- `specimen_native_smoke.cpp` has a new `mining_bot=pass` block.

## Mine slice 6: survey bot and outcrop B (Dec 21)

A light tracked scout that finds new rock past the arm's reach. Recovery → **Build survey bot** needs the station and the cache, uses **3.0 kg of cache rock**, a prepaid **4000 J** and **90 s**, and needs no drill bit. It shares the mining bot's 12 kJ battery size, 40 W dock charging and 20 kJ probe floor.

**Send survey bot** makes one trip on a fixed route (`SCOUT` in `crash_site.gd`): dock → cache stop → survey stop beside an unseen site on the open floor (dock (3.75, -2.20) since slice 7; site native (5.6, -3.9, -3.80), radius 0.35, clear of the rock spine under the wreck). It leaves once it holds 3300 J. The survey costs **2000 J** from its battery and **120 s**. When it finishes, native state registers the site as outcrop `crash-outcrop-b` (40 kg), and the scout brings a **0.50 kg core** to the cache as `bulk:crash-outcrop-b`. Then it parks, and further sends report that no other site is in range. Stopping it mid-survey forfeits that energy.

Outcrop B is its own material: its property models key on `crash-outcrop-b`. It is resistive (about 98 Ω) and survives the 750 N crush (915 N threshold), so a tested B portion can be ground into a drill bit. The station gains **Portion rock**, which picks which outcrop's cache rock the next test portion uses. It shows once the cache holds more than one rock. Portions are `crash-outcrop-b:portion-NN` and are listed as "Station test portion NN (outcrop B)".

The scene draws the scout with a sensor mast whose dish sweeps while surveying, a core tube, a core bin, a state lamp and a small work light for night surveys. Outcrop B (a blue-grey knob) and a survey beacon appear only once the site is registered.

**Save data.** `worker_bots` entries may now be `kind: "surveyor"` with `site_m` and `site_radius_m`, written only for surveyors. Older saves serialize byte-identically. Load validation:
- A surveyor carries no bit, carries at most 0.5 kg, and its survey stop is within 0.10 m of its site.
- Before the find there is no body or deposit at the site and no cargo. After it, the deposit must sit exactly on the site with 40 kg in total.
- One bot of each kind.

The opening checkpoint contract checks outcrop B (authored site, 40 kg, no cuts), the scout body, and portions of both rocks.

Native: `get_scout_build_blocker`, `start_scout_build`. `get_portion_blocker` and `start_portion` take an optional `rock`. `get_station` adds `rock_portions` and `rock_cache_kg`. `get_bot` adds `site_found`, `survey_energy_j`, `survey_seconds` and `leave_j` for a surveyor.

**Tests.**
- `test_outcrop_mining.gd` grew to 177 checks. The new checks refill the cache with the miner, build and send the scout, checkpoint mid-survey, find B, bring back the core, check the drawn outcrop and that there is no second survey, prepare and list a B portion, and reject a moved site and extra B rock.
- `specimen_native_smoke.cpp` has a new `survey_bot=pass` block.

## Mine slice 7: send the mining bot to outcrop B (Dec 21)

Once outcrop B is known, Recovery shows **Mining bot: work outcrop B** (or **A** to send it back). The miner can change outcrop only when it is parked, idle and empty. Its dock and cache stop stay where they are. Only the outcrop and its stop change: `BOT["b_stop"]` (5.45, -3.40, -3.65) is on B's north side, clear of the survey bot's routes. It then drills and hauls B rock (`bulk:crash-outcrop-b`) exactly as it does at A, with the same bit, energy and timing. Its status line names the outcrop it works, and it faces whichever rock it drills.

The survey bot's dock moved to (3.75, -2.20, -3.65) so that the miner's route to B stays clear of it.

No new save field: a retargeted miner saves its existing `outcrop_id` and `outcrop_point_m`, and cargo counts against that outcrop.

Native: `get_bot_target_blocker`, `set_bot_target`.

**Tests.**
- `test_outcrop_mining.gd` grew to 189 checks. The new checks retarget the parked miner, haul 1.0 kg of B rock into the cache, refuse retargeting while it works, and check a checkpoint.
- `specimen_native_smoke.cpp` has a new `miner_retarget=pass` block.


## Mine slice 8: fabricator and upgrades from hard rock (Dec 21)

Once the research station exists, Recovery offers **Build fabricator**: a press bench beside the station (`crash-fab-a`, native (2.451, -1.324, -3.773), radius 0.25), built by the arm at `FAB["angles"]` [75, 40, 60] from 6.0 kg of cache rock, 5000 J and 120 s. The site is clear of every bot route, pickup and the rock spine.

The fabricator turns cache rock into upgrades, but only rock **proven hard**: a banked lot from that outcrop must have survived the 750 N crush with no fracture. Outcrop B (915 N) qualifies once one of its test portions is crushed; brittle outcrop A (405 N) never does. Each recipe uses the proven rock with the most cache stock.

- **Raise cache wall** (2.0 kg rock, 3000 J, 90 s): a second course of hard blocks lifts the cache from 30 to 45 kg.
- **Hard-face drill bit** (1.0 kg rock, 2500 J, 60 s): the probe's fitted bit, or else the bit of the parked mining bot. A hard-faced bit drills each 0.5 kg pass for 900 J and 36 s instead of 1500 J and 60 s, for the probe's drill and for the miner.

Like other arm jobs, energy is prepaid and never refunded, and stopping a job uses no rock. The bench's ram strokes and its lamp turns amber while a job runs; the cache shows the wall once it is raised.

New save data (additive, approved with the crash-site plan): `opening_structures` kind `"fabricator"` (capacity 0, built after a station) and `opening_upgrades` (`"cache-wall"`, `"hard-faced-bit:<lot>"`), written only when non-empty. Native load validation refuses upgrades without a fabricator or without hard proof, a hard-faced bit that is neither fitted nor on a miner, and a cache whose capacity disagrees with its wall. Older saves load unchanged.

Native: `get_fabricator`, `get_fabricator_build_blocker`, `start_fabricator_build`, `get_fabricate_blocker`, `start_fabricate`.

**Tests.**
- `test_outcrop_mining.gd` adds `fab_checks`: build, proof gate, crush B at 750 N, raise the wall (45 kg, drawn), hard-face the miner's bit, a shorter miner pass, checkpoint round trip and forged saves.
- `specimen_native_smoke.cpp` has a new `fabricator=pass` block (site and arm pose verified natively, interrupted job, both recipes, forged saves, a hard-faced miner pass).

## The evolving Fix_It program, slice 1 (Dec 22)
The onboard computer has a **Fix_It** tab. It looks at the whole machine (power, research, storage, structures, worker bots, outcrops, upgrades), ranks what is limiting it, and for each item states the limit, why it matters now, the gain, the cost in material, energy and time, what it needs, the trade-off and other ways. "Show me where" only opens the right screen and focuses the control; "Not now" moves advice to the bottom for this session, except a critical reserve. When Engineering has no route left, the guide line shows Fix_It's top advice.

The program has a version, 0.1 Survive to 0.7 Improve. Each version is earned by something the machine did (restored feed, first test, drill bit, cache, bot, fabricated upgrade) and is worked out from the current state, so old saves get the right version and there is no new save data. From 0.6 it times the bots at work once per simulated second. Charging is named as the miner's limit only after ten watched minutes with at least 30% spent charging, and an outcrop's remaining life is forecast from the measured rate. This log lasts for the session, is cleared when a checkpoint loads, and does not count waits that jump time.

Logic: `fix_it_program.gd`; screen: `fix_it_panel.gd`; pure checks: `fix_it_checks.gd`. `test_outcrop_mining.gd` plays it through the real campaign at eight points. New fabricator recipes get advice from their native cost without a change here; add words in `RECIPES` to explain them better.

## The evolving Fix_It program, slice 2: repair the damaged arm (Dec 25)
Engineering's **Repair or replace the damaged arm** is now a real step. The fabricator recipe **Repair starboard arm** (`starboard-arm`: 2.0 kg of proven-hard cache rock, 4000 J, 120 s), presses new bearings for the seized starboard arm.

The repaired arm plants its foot on the rock and braces the wreck while the port arm works, so the tool can press harder. Every arm job (cut, drill, grind, build, store, portion, fabricate, and the furnace, tender, salvage and casting jobs) then does the same work for the same energy in two thirds of the time. Worker bots keep their own pace. The starboard arm does not carry a tool or a sample in the opening.

Save data: `opening_upgrades` accepts `"starboard-arm"`. A save is refused when it appears without a fabricator or without rock proven hard. Older saves load with the arm still seized.

Native: `arm_job_seconds`, `arm_job_step_ticks`; `get_fabricator` adds `starboard_arm` and `arm_job_time_factor`, and all reported arm job times include the brace. Visual: `brace_arm_visual.gd` (the port arm's parts mirrored, with a foot; folded at the native starboard joints while idle, planted during a job, no collision). Tests: `arm_checks` in `test_outcrop_mining.gd`, `starboard_arm=pass` in `specimen_native_smoke.cpp`, and the plan states in `engineering_plan_checks.gd`.

The NEXT card offers it after the wider trays, from Fix_It's upgrade list. In orbit the card offers no fabricator upgrades, because the fabricator stays on the ground.

## Graphics pass 3 and interface redesign (Dec 22, owner: "beautiful scenes", "shaders and shadows and light rays")

Presentation only: no simulation, save, collision or native-coordinate change.

- **Rock:** `rock_material.gd` is one shared shader (two baked seamless maps, world-projected, dust on upward faces). Carving only cuts inward, so a native collision sphere stays the outer envelope.
- **Arch:** `rock_arch.gd` replaces the eleven plank supports with one broken natural arch behind the specimens. Shelves are rooted in it.
- **Ground:** `crash_ground.gd` gains swells and craters, two mountain ranges, a fractured spine and blocks wedged under the hull. Terrain stays level at every native body and work route.
- **Light:** `opening_sky.gd` (sky, sun disc, unnamed stars in the dark), `dust_air.gd` (low dust that shows sun shafts), a warm ground bounce, four shadow splits, `hull_dust.gd`. All of it follows the native light fraction and goes dark with it. Low preset has no light shafts.
- **Interface:** `interface_theme.gd` is the shared look (amber = act, ice = sensed, red = blocked). The computer has a left navigation rail (`module_tabs`), a guidance card, readouts and grouped Recovery sections (`section()` / `note()` in `recovery_panel.gd`). `camera_hud.gd` lays out the eye's status bar; `status.text` stays the plain-text source.
- **Window:** `window_fit.gd` maximizes the launched game, scales the interface with the window and toggles full screen with F11. Automated fixtures never attach it.
- **Photo mode:** P in the eye view (`photo_mode.gd`). Pauses the clock, hides the HUD, orbits and zooms, Enter saves a PNG to `user://photos`. It needs a working eye and changes nothing in the simulation.

Not measured: frame rate on real graphics hardware. Use `--graphics=low` if the default is too slow.

## Mine slice 9: bank test portions without fetching them (Dec 22)

The station's **Bank portion when ready** option (on by default) sends the arm to the bench as soon as a test portion is ready. The arm then picks the portion up and banks it through the intake. This is the same physical route and native receipt as **Acquire**, so the bench is clear again for the next portion. Turn the option off to leave portions on the bench.

A separate hauler bot was considered and dropped. The bench is already in the arm's reach, and every banked sample has to pass through the arm's intake to get its receipt, so a hauler would only duplicate the arm.

No native or save change.

**Tests.** `test_outcrop_mining.gd` checks that a new outcrop B portion is banked without pressing Acquire, that the bench is clear afterwards and that the receipt is a physical intake receipt (228 checks).

## Mine slice 10: a second survey finds outcrop C (Dec 22)

Once outcrop B is found, the parked survey bot offers **Send survey bot farther**. Native `set_scout_site` gives it a second unseen site, `SCOUT["next_site"]` `crash-outcrop-c` at native (6.3, -2.0, -3.80), radius 0.35, with a new survey stop at (5.784, -2.064, -3.65). Its dock and cache stop stay where they are. The trip then works like the first one: the bot charges, drives out, surveys, registers 40 kg outcrop C, brings a 0.5 kg core to the cache and parks. When C is found, no further site is offered.

Outcrop C is a **hard insulator**: it fractures at 962 N and has very high resistance. That sets it apart from conductive, hard B and from brittle A. The mining bot cycles A → B → C → A with **Mining bot: work …**, and its C stop is `BOT["c_stop"]` (6.3, -2.52, -3.65). The station can portion C rock, and Engineering lists C as bulk rock.

No new save field. The re-targeted scout saves its existing `outcrop_id`, `site_m`, `site_radius_m` and stop, and the existing surveyor validation applies to C. The checkpoint contract only allows C at its authored site with 40 kg, no cuts, and both the scout and B present.

Native: `get_scout_site_blocker`, `set_scout_site`.

**Tests.**
- `test_outcrop_mining.gd` adds `outcrop_c_checks` (243 checks). It sends the bot farther, finds and draws C, checks that no third survey is offered, round-trips a checkpoint, sends the miner to C and hauls C rock, portions C, and refuses a forged C.
- `specimen_native_smoke.cpp` adds `outcrop_c=pass`.

## Mine slice 11: an insulated charging lead from outcrop C (Dec 22)

The fabricator gains a third recipe, **Insulate bot charging lead**. It uses 1.0 kg of cache rock, 2000 J and 60 s. Afterwards worker bots charge from the probe at 80 W instead of 40 W. The 20 kJ probe floor and the docked-and-working rule still apply.

The reason is physical. The bare lead is current-limited because conductive drill dust (from B) would short it. A sleeve needs rock that neither conducts nor cracks, so the recipe needs rock that is **both** proven hard (a banked lot survived the 750 N crush) **and** proven insulating (a banked lot measured at least 10 kohm at 1 V in Research). Of the current rocks only C qualifies: A is brittle and B conducts. The panel chooses the qualifying rock with the most cache stock.

The sleeved lead is drawn along the floor from the bots' dock toward the wreck, as a dark cable with pale C-rock beads. It is visual only.

Save data: `opening_upgrades` accepts `"insulated-lead"`. A save is refused when the lead appears without a fabricator, without a worker bot, or without one outcrop that has both hard and insulating proof among its banked lots.

Native: the recipe's `proof` field (`"hard"` or `"insulator"`), `rock_proven_insulator`, `bot_charge_w`. `get_fabricator` adds `rock_proven_insulator`, `insulated_lead` and `insulated_charge_w`, and `get_bot` reports the current `charge_w`.

**Tests.**
- `test_outcrop_mining.gd` adds `lead_checks` (266 checks). It checks the blocked recipe, then auto-banks a C portion, crushes it and measures its resistance. It then fabricates the lead and checks the C rock used, the 80 W charge, the drawn lead, a checkpoint round trip, and the refusal of a forged lead.
- `specimen_native_smoke.cpp` adds `insulated_lead=pass`.

## Mine slice 12: a second mining bot (Dec 22)

Once outcrop C is found and the first mining bot exists, Recovery offers **Build second mining bot**. It costs the same as the first: 4.0 kg of cache rock, the probe's fitted drill bit (so grind a second bit from another hard lot), 6000 J and 120 s. `BOT2` `crash-bot-02` has its own dock (3.55, -1.45), a cache stop on the north-east side of the cache (3.113, -1.813) and a stop on the north side of C (6.3, -1.50). Its route crosses no other bot's dock or stops. It starts at C, so the two bots can drill at once (C from both sides, or the first bot at A or B). Both charge from the probe, which never drops below 20 kJ. The darker hull tells the two apart.

Native: `start_bot_build` now picks the outcrop whose stop is beside the new bot (gap at most 0.10 m), instead of the first outcrop. At most `kWorkerBotMaxMiners` = 2 miners. With two parked miners, hard-facing goes to the one whose bit isn't faced yet.

Save data: `worker_bots` may hold two miners and one surveyor, each miner with its own bit lot. The checkpoint contract requires the second miner to come with the first, the station, the cache and outcrop C.

**Tests.**
- `test_outcrop_mining.gd` adds `bot2_checks` (287 checks). It grinds the second bit, refills the cache with the first bot, then builds and draws the second bot. It checks a checkpoint, has both bots drilling C at once without overlapping, round-trips the checkpoint, and refuses a forged second bot that uses the first bot's bit.
- `specimen_native_smoke.cpp` adds `second_miner=pass`.

## Mine slice 13: wider cargo trays (Dec 22)

A fourth fabricator recipe, **Widen bot cargo trays**: 1.5 kg of proven-hard rock, 3000 J and 90 s. Hard rock plates widen every mining bot's tray from 1.0 kg to 1.5 kg, so a trip brings three drill passes instead of two. A miner waits at its dock for enough charge to make all three passes (`bot_leave_j`: each extra pass adds its energy plus 400 J of drive margin). The survey bot is unchanged. The tray and its load are drawn half as wide again.

Save data: `opening_upgrades` accepts `"wide-tray"`, which needs a fabricator, hard proof and a mining bot. A miner's saved cargo may go up to 1.5 kg only with the upgrade.

**Tests.**
- `test_outcrop_mining.gd` adds `tray_checks` (303 checks). It fabricates the trays from proven-hard rock and checks the 1.5 kg capacity on both miners, a full 1.5 kg trip, the drawn tray, a checkpoint round trip with the load, and the refusal of a forged load without the upgrade.
- `specimen_native_smoke.cpp` adds `wide_tray=pass`.
