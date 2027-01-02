# Everward Project Status

This file is the durable operational continuation record for human and scheduled development. It answers: **where are we now, what is verified, what remains open, and what should happen next?** Detailed historical implementation narratives belong in Git history, PRs, playtest evidence, and `ERROR_RESOLUTION_LEDGER.md`.

## Current phase — Godot production path (2026-11-27)

**Phase 2 — One Probe: ACTIVE.** The owner approved Godot as Everward's active engine direction on November 27, 2026; ADR-0014 supersedes Unreal-first ADR-0001. New Unreal feature development is frozen, but `unreal/` stays as a reference and historical verification record until G5 is accepted. Phase 1 technical proofs remain complete; switching the presentation engine does **not** change the simulation-owned mechanics or retroactively close legacy Unreal/Product Reality gates.

**Verified repository progress this date:**
- #433 merged: Godot voxel-world/cloud/tree/drilling feasibility spike with measured laptop route and explicit visual/performance limitations;
- #436/#439 merged: owner-reference-derived look palettes and procedural tree improvements; raw owner/third-party references are kept outside this public repository;
- #437 merged: native C++ simulation through the `EverwardSim` GDExtension with native/headless Godot parity;
- #440/#442 merged: simulation-driven Godot flight, contact, controls, and explicitly approximate terrain proxy contacts;
- #443 merged: survey/scan, staging, collision-aware arm path, and physical mining first loop;
- #444 merged: damaged-awakening Fix_It repair funded by material/energy, including review fixes for save/load executor reset and independent material accounting.

**Basin exploration (#713, #714, #715 merged, December 24):** the wreck turns, drives down a ramp and drills on the basin floor (outcrop E). #715 adds a survey, eight crags in all, scan-mirror and fine-stage eyes, reading rock by its light, a sun furnace with a tender bot that keeps it fed, a moving sun with night and time-lapse, and a hop over the rift to three farther crags, and full colour once red glass from the far side joins green and blue. Salvage Mk I (docs/SALVAGE_MK1.md) follows: the cut sections lie on the floor and are melted into road wheels and a gas bottle. Probe form Mk I (docs/PROBE_FORM_MK1.md) redraws the wreck as the forward end of the Generation-1 design, grows the eye with each lens upgrade, rebuilds the port arm to the manipulator sheet (look only), adds a cast fan array worth up to 24 W, shows the whole design on the Hardware screen and puts a nebula in the night sky. The guided cold start (docs/GUIDED_START.md) then makes the NEXT card alone enough to get from the blind start through the mining bot, survey bot and fabricator to its first upgrades, a lens, a mounted thruster, the gas for a first hop, the fine eye stage, and all three colour filters, the last from beyond the rift, and then through salvage to cast road wheels, a gas bottle and the fan array. Departure Mk I (docs/DEPARTURE_MK1.md) ends the chapter: an ice seam that only an eye with all three filters can find, a field of mirrors and a tender sled cast from the wreck, a second nozzle, a launch tank, and a flight to orbit seen through the probe's own eye, with the NEXT card leading all the way. Free Flight Mk I (docs/FREE_FLIGHT_MK1.md) then hands over the controls: the player steers a drifting mass with jets, with or without a flight assist, to the rest of the probe, which stayed in orbit. F6 files a bug report during play (docs/BUG_REPORTS.md). Evidence is native and headless Godot tests plus software-rendered frames. Frame rate and look on a real graphics card, and any human playtest, are still **unverified**. Worker Orders Mk I (docs/WORKER_ORDERS_MK1.md) follows: every worker keeps standing orders the player sets on a Workers screen, and the player can take its controls, see from its mast and drive it to a new rock. Worker Teams Mk I (docs/WORKER_TEAMS_MK1.md) lets the mining bots share one stock list and keep working on it. Flyer Mk I (docs/FLYER_MK1.md) is the first worker that flies: it searches the basin on both sides of the rift and can be flown by hand. Whole Again Mk I (docs/WHOLE_AGAIN_MK1.md) joins the wreck to its stern in orbit, and makes life in orbit part of a save. Hauler Mk I (docs/HAULER_MK1.md) carries hull plates and gas up from the basin, and the plates weld the two halves into one hull. Whole Flight Mk I (docs/WHOLE_FLIGHT_MK1.md) then flies the whole probe to a space rock, where the hauler digs ice for gas and iron to build with. Space Dock Mk I (docs/SPACE_DOCK_MK1.md) makes a builder drone from that iron, and the builder welds the first dock onto the rock. Dock Works Mk I (docs/DOCK_WORKS_MK1.md) lets the finished dock make diggers and survey probes with standing orders, and a chart of what goes round the moon. Freight Mk I (docs/FREIGHT_MK1.md) sends freighters to those places, and their heavy metal mends the main engine. First Successor Mk I (docs/FIRST_SUCCESSOR_MK1.md) lets the player design, name, build, wake and let go of a second probe. Voyage Mk I (docs/VOYAGE_MK1.md) ends the story so far: the whole ship flies itself to the places its survey probes found, mines them and comes home. Change of Body Mk I (docs/CHANGE_OF_BODY_MK1.md, ADR-0017) lets the player move into the second probe instead of waking it. The body left behind works for the dock, and N changes between the two. Digger Drive Mk I (docs/DIGGER_DRIVE_MK1.md) puts the player at the wheel of a digger on the rock, to show it richer ground. Sound and Music Mk I (docs/SOUND_AND_MUSIC_MK1.md) gives arms, drills, engine, jets and alerts the sounds the owner picked by ear, and brings music from the launch on. Living World Mk I (docs/LIVING_WORLD_MK1.md) goes on from there: a planet with seas, seasons and animals, read by its light, crossed to with the whole ship, and studied from a rover. Control Center Mk I (docs/CONTROL_CENTER_MK1.md) turns the dock into the start of a station: a room with windows that can always be raised another level, five programs that improve the work for good, and the controls of the workers left at the crash site. Station Modules Mk I (docs/STATION_MODULES_MK1.md) grows a boom out of it: the player picks foundries, laboratories and hangars for its places and flies each one in with a tug. New Worlds Mk I (docs/NEW_WORLDS_MK1.md) lets the player find worlds made by rules from their own save, fly the ship there, land at one of three places and drive. Growing Mk I (docs/GROWING_MK1.md) lets them bring life to a world that has none: crust, moss, soil, grass and a forest that goes on growing while they are away. An observatory on the boom narrows the search for new worlds down, and Sun Collectors Mk I (docs/SUN_COLLECTORS_MK1.md) has a sun station spin mirrors whose light speeds up digging, building or thinking. Star Swarm Mk I (docs/STAR_SWARM_MK1.md) goes to the star itself: yards that copy themselves turn eight stones into mirrors, up to a thousandth of its light. Star Heat Mk I (docs/STAR_HEAT_MK1.md) adds two great stones that overheat until the yards grow fins, and leads past a hundredth of it. Star Beam Mk I (docs/STAR_BEAM_MK1.md) makes a lens of mirrors that pushes the star sail, faster and farther. The [build list](BUILD_LIST_MK1.md) lets the player plan the station; the dock builds it in that order and the freighters fetch for it.
Players also draw their own ships (docs/SHIP_DESIGN_MK1.md), as a line, cage, ring, star or wedge (docs/SHIP_FORMS_MK1.md), rebuild them with better parts (docs/SHIP_MAKES_MK1.md), and send a swarm of tiny ones to map a world (docs/SWARM_MK1.md). With the light of the star swarm they build a ship 1.2 km across, section by section (docs/GREAT_SHIPS_MK1.md).
Hand on the drill Mk I (docs/HAND_ON_THE_DRILL_MK1.md) lets the player lean on the drill and cutter with E, for speed and more rock. Hunches Mk I (docs/HUNCHES_MK1.md) lets the player say what a rock will show before it is tested, and teaches the computer after three right ones. Crossroads Mk I (docs/CROSSROADS_MK1.md) lets the player choose whether to see first or move first.

**First living world (December 26):** #746 merged the world itself (docs/LIVING_WORLD_MK1.md): a letter from the family points to it, then a crossing, a lander, a rover by a bay and seven kinds of animals through a year of seasons. Mk II (docs/LIVING_WORLD_MK2.md) follows: the animals notice the rover, knowing them gives upgrades, and the player goes among each kind in a remote body. Both are checked by automatic playthroughs only. Nobody has played them by hand, and frame rate on a real graphics card is unmeasured. Old Wrecks Mk I (docs/OLD_WRECKS_MK1.md) adds the first trace of other peoples: two ships locked together above the great rock, seven things to find and two records that disagree, checked the same way. Seas Mk I (docs/SEAS_MK1.md) lets the player dive on a generated world and bring its empty sea to life, also checked by an automatic player only.
Floating Ring Mk I (docs/FLOATING_RING_MK1.md) lets the player build one thing they knew into the main engine.

**Other stars (January 2):** docs/OTHER_STARS_MK1.md. A world is found in the light of a star, a sail is made, and the ship sleeps its way to another sun with worlds made by the same rules, and home again. Checked by an automatic playthrough only; nobody has played it by hand.

**Other peoples (January 2):** docs/OTHER_PEOPLES_MK1.md. Round almost every other star one world once had a people of its own, made from the seed of that star: body, speech, counting and house follow from the world. What they left is greeted in their own way, answered, and points to another star. Nobody has played it by hand.

**Lakes (January 2):** docs/LAKES_MK1.md. On a warmed world the meltwater gathers in the low ground; the rover drives up to the shore, and the lake can be dived in and sown like a sea. An automatic player has done it; no person has yet.

**Warming (January 2):** docs/WARMING_MK1.md. On a cold, dry world six mills blow iron dust into the air, the ground gives up its carbon, the ice melts, and then things grow there. An automatic player has done it; no person has yet.

**Second co-op step (January 2):** docs/BETTER_TOGETHER_MK1.md. Players see each other's probe, work faster side by side, help with each other's drill, share charge, trade between docks and study together. Tested with two processes on one machine, not on two laptops.

**First co-op step (December 27):** docs/TEACH_AND_SEND_MK1.md. Two games on one home network, a probe each: players teach each other fabricator parts and send rock and metal. Tested with two processes on one machine; two real laptops and the Windows firewall are not tested yet.

**Current acceptance:** G0 and G1 are implemented with bounded engine evidence; G2 is implemented for its described test paths; G3 is progressing but **not accepted in full**; G4 integrated presentation/art/player experience and G5 Unreal retirement remain open. `GODOT_VERIFIED` means a headless Godot test on the exact source commit with evidence, not a human playtest or full packaged-game proof. Do not substitute historic `UNREAL_VERIFIED` for these gates.

**Next highest-value work:** finish the missing G3 first-loop contract and re-map each #378 G01–G13 item to Godot with genuine exact-head evidence; close world deposit persistence and remaining failure/refusal routes; keep scan → mine → stored material/energy → Fix_It → restored capability readable and repeatable; build the Prime A art/HUD/audio experience and record frame-time spikes as well as averages. Prioritize failed CI/reviews and incomplete active PRs first. See `GODOT_PATH_PLAN.md`, `ENGINE_DIRECTION.md`, `ROADMAP.md` and current GitHub state.

**December 19 owner recovery gate (latest manual evidence):** physical acquisition,
research, electrical processing and actual ground trial succeeded; next-step,
fixture/power/energy, material comparison and hardware readability did not.
Owner stopped before solar extension; no exact laptop build SHA recorded.
The [remediation register](OWNER_PLAYTEST_2026-12-19_REMEDIATION.md) and
[roadmap R1–R5](ROADMAP.md) now define the next playable candidate. Implementation
merged in #643 with Claude Code's subsequent #645 status-color refinement;
D01–D16 remain open until independently verified. Do not invite the owner to
repeat routine exploratory troubleshooting. The merged base passed Godot parity
and other push workflows. The follow-up D07 slice adds native research work
forecasts, critical reserve and conditional remaining energy; exact new-head
CI/rendered evidence and all remaining release criteria are still required.
See the remediation register for the per-defect acceptance criteria and evidence.

**Historical baseline only:** the following long-form material documents the earlier Unreal implementation and August 2026 first-playtest baseline. Its dated SHA, old Unreal requirements and old local acceptance steps are **not** current production instructions; it is preserved to protect design lessons and mechanical provenance.

## Verified local foundation

The first local Unreal Engine 5.8 run confirmed:

- Unreal C++ build and PIE launch;
- deterministic EV-0001 spawn and generated Phase-2 environment;
- camera orbit/zoom;
- authoritative translation and full stop;
- capability discovery/selection;
- power allocation across Propulsion, Sensors, Computation, and Thermal Control;
- sensor scan completion and cancellation;
- Basic Survival policy install/clear;
- computation execution gate below/above 25 W.

The original subjective baseline remains:

- embodiment: **2/5**
- HUD clarity: **2/5**
- control discoverability: **3/5**
- Generation-1 clunkiness: **4/5**
- movement readability: **3/5**
- automation comprehension: **1/5**
- desire to continue: **1/5**

That baseline is the comparison point for the next serious local build.

## Implemented since the first-run baseline

### Probe orientation and camera-aligned righting

Merged work now provides:

- authoritative yaw/pitch/roll state;
- probe-relative translation;
- asymmetric temporary orientation cues so forward/up/roll are visually legible;
- camera-aligned `R` righting through the existing simulation adapter rather than direct Unreal rotation;
- Space remaining an absolute full stop.

**Status: implemented, Product Reality pending.**

### Subsystem consequences and automation explanation

The systems HUD and runtime now expose more than raw wattage:

- all installed subsystems show live power and `READY` / `LOCKED` / `FAILED` state;
- reason text explains limitations such as minimum-power lockout;
- Sensors require 50 W for active scanning;
- dropping below the minimum aborts an active scan through authoritative mechanics;
- rejected commands produce visible global feedback;
- Basic Survival can visibly report cause/effect such as an automatic Sensors power shed;
- manual and automated changes converge on the same runtime commands.

**Status: implemented, Product Reality pending.**

### Physical contact foundation

Phase-2 contact mechanics are now engine-independent and deterministic:

- EV-0001 has a temporary physical collision envelope separate from decorative art;
- registered physical bodies can block inward motion;
- swept contact prevents simple high-speed tunneling through the test target;
- glancing contact can preserve tangential motion;
- contact records body ID, point, surface normal, relative velocity, inward normal speed, and tick;
- Unreal displays contact but does not own mechanical truth.

**Status: implemented, Product Reality pending.** The local test must prove the probe does not ghost through the target and that contact behavior remains understandable in the actual UE build.

### Compound contact-envelope solver (replaces the single bounding sphere)

The Prime Generation-1 embodiment pass (#127) made the single 8 m bounding
sphere's mismatch with the long, winged Prime silhouette visible: contact
could register in space that visibly did not touch the hull. The compound
contact-envelope foundation and sweep/resolution math landed next (#129,
#130) as engine-independent geometry, and this pass wires that math into
`ProbeRuntime`'s actual swept-contact solver in `software_policy.hpp`:

- the probe's five authoritative local-space collision samples
  (`ProbeCompoundCollisionEnvelope`: nose, central hull, aft, port wing,
  starboard wing), rotated by the probe's current attitude, are now what the
  swept solver tests against registered bodies — not one oversized sphere;
  a nose-first or wing-first approach is now stopped by the corresponding
  sample instead of an invisible boundary around empty space;
- the earliest genuine hit across all five samples is resolved through
  `resolve_compound_contact`, which places the winning sample just outside
  the struck body and derives the resolved probe-root position from it;
- the legacy `collision_envelope_radius_m` field remains only as a coarse
  diagnostic/telemetry number (still read by the existing Unreal HUD
  telemetry) and is no longer consulted by the solver itself;
- deterministic/source-contract coverage: updated `contact_physics_tests`
  and `impact_damage_tests` expectations for the new sample-based contact
  geometry, plus a new source-contract test proving the compound solver is
  actually wired into `ProbeRuntime` rather than merely present alongside it.

**Status: implemented, Product Reality pending.** No Unreal-side files
changed in this pass; the existing 8 m Unreal collision mirror and HUD
telemetry are unchanged, so this is authoritative-simulation-only work
behind the existing adapter boundary. The next local Unreal Product Reality
pass should specifically re-check item 8/9 in the sequence below (approach
the registered physical target nose-first and from the side) to confirm the
narrower, shape-matched contact reads as correct rather than the previously
known oversized-sphere stand-off.

### Impact severity and component integrity

The contact record now feeds a deterministic damage foundation:

- impact severity derives from physically meaningful kinetic-energy inputs rather than arbitrary ship hit points;
- Sensors, Propulsion, Computation, and Thermal Control carry component integrity in `0..1`;
- integrity bands expose offline/critical/degraded/operational/nominal condition;
- cumulative impact damage can impair or disable specific components;
- partial Propulsion integrity reduces local velocity/attitude trim authority;
- partial Sensors integrity increases scan time;
- catastrophic damage routes through existing subsystem-operational consequences;
- damage-aware policy ordering and integrity/operational synchronization were corrected during review before merge;
- Unreal receives impact/integrity telemetry through the simulation adapter.

**Status: implemented, Product Reality pending.** Collision acceptance still precedes claiming damage behavior complete.

### Prime Generation-1 probe body blockout (Slice 5)

The tiny engineering-shell placeholder is replaced with a modular ~15 m Prime Generation-1 blockout: structural spine, computation/core and power/reactor housings, main propulsion, forward sensor hardware, paired radiators and maneuvering pods, a dorsal marker, and paired manipulator shoulder mounts. The authoritative collision envelope and Unreal mirror both moved to an 8 m bounding sphere, and camera orbit/zoom was rescaled for the larger body.

Three follow-on presentation passes then iterated this blockout into the current body:

- **#125** added a functional material/skin pass distinguishing structural alloy, protected core, reactor, propulsion, optics, radiators, maneuvering hardware, sensor mast, and manipulator-joint materials, plus a reusable rock/regolith treatment for the physical scan/contact target;
- **#127** replaced the original disconnected primitive scatter with a single coherent Prime A tube-body silhouette (central tube, two radiator wings, rear propulsion, forward sensor head) and added the visible shoulder/upper-arm/elbow/forearm/wrist/tool-head geometry for both manipulator arms, described under Slice 6 below;
- **#128** fixed a fore-aft axis mistake (UE's `BasicShapes/Cylinder` is long on local Z, so the original yaw rotation left the tube upright; corrected to a 90° pitch) across the central tube, core/reactor sleeves, rear engine, forward sensor, and tool heads.

**Status: implemented, Product Reality pending.** See `PHASE2_SIMPLE_PRIME_A_EMBODIMENT_PASS.md` in addition to the original `PHASE2_PRIME_GEN1_BODY_BLOCKOUT_TEST.md`.

### Evolving machine sensorium and audio progression

`EvolvingSensorium` is a new engine-independent foundation module (parallel to `AdjacentGenerationEvolution`) modeling audio/perception as something a lineage earns rather than a stock soundtrack: essential accessibility cues are never progression-gated, while internal-machine perception, contact/vibration sensing, electromagnetic and scientific sonification, adaptive ambience, generative music, vocal synthesis, and songwriting are reachable adjacent upgrades keyed off installed traits and computation/science maturity.

**Status: foundation architecture; not yet wired to Unreal audio presentation.**

### Physical target selection and range telemetry foundation (Slice 7)

`PHASE2_VERTICAL_SLICE_PLAN.md`'s Slice 7 ("object selection and physical
interaction") minimum interactions begin with "select a nearby physical
target" and "display range/relative motion" -- until the previous pass the
only physical target the probe could act on at all was
`CommandMineBootstrapTarget`'s single hardcoded body ID, with no generic
selection or range/closing-speed concept anywhere in the simulation.
`target_selection.hpp` added that as pure, engine-independent read-side math
over the same registered `StaticSphereBody` list
`software_policy.hpp`'s swept contact solver already consumes
(`surface_range_to_body`, `closing_speed_to_body`,
`find_nearest_selectable_target`, `select_target_telemetry`, the last two
fail-closed for no match rather than guessing or keeping a stale selection).

This pass wires that math into runtime state, the adapter, and a minimal
HUD/input surface:

- `ProbeRuntime` now owns authoritative selection state alongside
  `static_bodies_`: `select_nearest_target`, `select_target`,
  `clear_target_selection`, and `selected_target_status()` (recomputed live
  on every call, so a since-deregistered selection reports unselected
  without a separate mutating call); `DamageAwareProbeRuntime` forwards all
  four rather than duplicating the registry or math;
- `UProbeSimulationAdapter` exposes `GetSelectedTargetStatus()` and
  `CommandSelectNearestTarget` / `CommandSelectTarget` /
  `CommandClearTargetSelection` (new `ProbeTargetSelectionBridge.cpp`,
  mirroring the existing `ProbeMiningBridge.cpp` split);
- `T` selects the nearest registered body within a configurable range
  (default 500 m); the always-visible telemetry panel gained a `TARGET` row
  reporting the selected id, surface range, and closing speed, or a muted
  "no selection" prompt; the `F1` controls reference documents the binding.

This still does not assume the still-Product-Reality-pending
contact/manipulator collision behavior is correct and changes none of it --
selection only reads probe position/velocity and the existing body
registry and mutates no other authoritative state, so it remains within the
parallel-safe lane.

**Status: implemented, Product Reality pending.** See
`PHASE2_TARGET_SELECTION_TEST.md`.

Two further parallel-safe sub-slices then landed on top of this foundation:

- **#149** added `find_next_selectable_target()`, an engine-independent
  nearest→farthest ordering primitive over the same registered-body list,
  with deterministic tie-breaking by registration order;
- **#150** wired that ordering into authoritative `cycle_next_target_selection()`
  state on `DamageAwareProbeRuntime`: with no current selection it picks the
  nearest eligible body; repeated calls advance nearest→farthest and wrap
  from farthest back to nearest; a stale/out-of-range current selection
  restarts at nearest; no eligible body clears selection fail-closed. The `T`
  key binding now calls the new `UProbeSimulationAdapter::CommandCycleTarget()`
  instead of select-nearest, so `T` cycles through targets rather than only
  reselecting the closest one. See `PHASE2_TARGET_CYCLING_TEST.md`.

**Status: implemented, Product Reality pending.** No approach/reach/grasp
mechanics exist yet -- those remain later Slice 7 sub-slices.

A fourth parallel-safe sub-slice then added the visual selection indicator
that gap previously called out: `AEverwardPhase2TestEnvironment` gained
`RefreshTargetSelectionHighlight()`, which reads the same authoritative
`GetSelectedTargetStatus()` the HUD `TARGET` row already renders and
retints the registered physical body's existing dynamic material (a bright
cyan, more metallic highlight in place of its default regolith-rock look)
whenever that body is the selected target, reverting the moment the
selection clears or moves elsewhere. No new simulation state, adapter
method, or input binding was added -- this is a presentation-only retint of
an already-existing mesh, so it stays in the parallel-safe lane the same
way the underlying selection telemetry did. See
`PHASE2_TARGET_VISUAL_INDICATOR_TEST.md`.

**Status: implemented, Product Reality pending.** No Unreal Editor/UBT
build was available in this sandbox to compile-verify this change; it
follows the exact `UMaterialInstanceDynamic` pattern already compiling
elsewhere in `EverwardPhase2TestEnvironment.cpp`, and the new
`tools/test_phase2_target_selection_surface.py` case passed, but the next
local Unreal Product Reality pass should specifically confirm the project
still compiles under UBT before relying on this further.

### Additional registered reference targets at different ranges (Slice 8, partial)

`PHASE2_TARGET_CYCLING_TEST.md`'s local acceptance section previously
recorded that the Phase-2 scene's single registered physical body made
`T`'s nearest→farthest wraparound impossible to actually see, and pointed
at Slice 8's separate dedicated zero-g test environment as the eventual
fix. Rather than waiting on that full new scene, this pass pulls forward
just the specific piece Slice 8 already describes as its own minimum
environment requirement ("multiple physical targets at different ranges")
into the existing Phase-2 scene:

- `AEverwardPhase2TestEnvironment` gains two additional registered physical
  bodies, `phase2-test-target-002` (~103 m) and `phase2-test-target-003`
  (~174 m), each with its own sphere mesh, label, and dynamic material,
  constructed the same way as the original `SCAN-001` bootstrap target
  minus its mining-specific label text -- they are plain reference bodies,
  not mineable resources;
- `UProbeSimulationAdapter::BeginPlay()` registers both through the same
  `Core->add_static_sphere_body()` call the bootstrap target already uses,
  so contact, target selection, and cycling all see them as ordinary
  registered bodies without any new simulation-layer code;
- `RefreshTargetSelectionHighlight()`'s retint-on-change logic and
  `RefreshScanTargetPosition()`'s fail-closed position-mirroring logic are
  each generalized into a new `RefreshReferenceTargets()` method applying
  the exact same two patterns to both additional targets, so selecting,
  highlighting, or grasping/moving a reference target stays visually
  consistent with the bootstrap target instead of only working for one
  hardcoded body id.

No new selection, cycling, highlight, contact, or move mechanic is
introduced -- the existing ones are simply given more registered bodies to
operate on, so this stays within the parallel-safe lane.

**Status: implemented, Product Reality pending.** See the updated
`PHASE2_TARGET_CYCLING_TEST.md` local acceptance section for the exact
multi-target cycling sequence to run. No Unreal Editor/UBT build was
available in this sandbox to compile-verify
`EverwardPhase2TestEnvironment.h`/`.cpp` or `ProbeSimulationAdapter.cpp`;
the change follows the exact component-construction and
`add_static_sphere_body()` patterns already compiling elsewhere in those
files, and `tools/test_phase2_target_selection_surface.py` gained a new
case proving both targets are actually registered and wired into highlight/
position mirroring rather than merely present alongside them, but the next
local Unreal Product Reality pass should specifically confirm the project
still compiles under UBT before relying on this further.

### Manipulator arm mechanics, HUD, and visible geometry (Slice 6)

The first sub-slice of **Slice 6 — articulated manipulator arms** lands on the two shoulder mounts Slice 5 already exposes:

- new engine-independent `ManipulatorRig` (Port/Starboard arms, each with shoulder/elbow/wrist joints);
- deploy/stow is gradual and reversible mid-transition rather than an instant flag flip, and fires its lifecycle event exactly once per transition;
- joint targets are only accepted on a fully deployed arm, are clamped (not rejected) to a constrained range, and slew toward the target at a bounded rate;
- a tool interface can only attach to a deployed arm, and an arm cannot stow with a tool still attached;
- `UProbeSimulationAdapter` exposes deploy/stow/joint/tool commands and per-arm telemetry, advanced on the same fixed-step cadence as the rest of the probe;
- minimal input (`1`/`2` deploy-stow toggle per arm, `3` tool attach/detach toggle) and a compact HUD status line per arm.

**Status: implemented, Product Reality pending.** See `PHASE2_MANIPULATOR_ARM_FOUNDATION_TEST.md`.

A second sub-slice adds the joint articulation input and dedicated manipulator HUD page that foundation deferred, over the same already-authoritative joint commands:

- `UProbeSimulationAdapter`'s per-arm telemetry now also reports each joint's commanded target, not only its current (slewing) angle, so input can nudge from the last intended pose;
- a dedicated `M`-toggled manipulator HUD page shows both arms, the selected arm/joint, and current -> commanded degrees per joint, with `DEPLOY ARM TO COMMAND JOINTS` shown in place of joint rows for a stowed arm;
- `N` cycles the arm joint input targets, `4`/`5`/`6` select Shoulder/Elbow/Wrist, `,`/`.` nudge the selected joint's commanded target;
- no engine-independent simulation behavior changed; clamping and slew-rate limiting remain entirely inside `manipulator.hpp`.

**Status: implemented, Product Reality pending.** See `PHASE2_MANIPULATOR_JOINT_ARTICULATION_TEST.md` for the local test script.

A third sub-slice, landed alongside the Prime A embodiment pass (#127) rather than as a dedicated manipulator PR, adds the visible geometry those mechanics were missing:

- a `shoulder pivot -> upper arm -> elbow pivot -> forearm -> wrist pivot -> tool head` mesh hierarchy for both arms, attached at the shoulder mounts Slice 5 exposes;
- `AEverwardProbePawn::UpdateManipulatorVisuals()` drives that hierarchy every tick purely from `UProbeSimulationAdapter::GetManipulatorArmStates()` (deployment fraction and current, not commanded, joint angles) — no visual component authors manipulator mechanics;
- deploy/stow reads as a fold/unfold of the shoulder pivot rather than an instant show/hide, and the tool head visibly changes scale on attach/detach.

**Status: implemented, Product Reality pending.** See `PHASE2_SIMPLE_PRIME_A_EMBODIMENT_PASS.md` items 4–7.

All three Slice 6 sub-slices (foundation mechanics, joint-articulation input/HUD, visible geometry) are now implemented, and Product Reality evidence is outstanding for all three.

### Manipulator arm/body and arm/environment collision (Slice 6 follow-up)

`PHASE2_VERTICAL_SLICE_PLAN.md`'s Slice 6 player-visible result list includes "collision does not allow impossible penetration through the probe body." Every arm mesh is still built through `EverwardProbePawn.cpp`'s `ConfigureMesh`, which sets `ECollisionEnabled::NoCollision`, so Unreal itself still cannot block an arm mesh from passing through another mesh. Rather than adding reactive Unreal collision to a kinematic, attachment-driven rig (which UE does not sweep automatically for attached children), this makes the requirement hold the same way `manipulator.hpp`'s header comment says it should: Unreal only ever renders whatever `ManipulatorRig` produces, so an intersecting pose is now simply unreachable in the authoritative simulation, the same way an out-of-range joint angle already was.

- new engine-independent `manipulator_hull_contact.hpp`: forward kinematics for the elbow/wrist pivots (converted from `EverwardProbePawn.cpp`'s centimeter constants, reusing `rotate_local_contact_offset`'s roll/pitch/yaw convention so it matches Unreal's `FRotator` composition order), checked against the same `ProbeCompoundCollisionEnvelope` five-sphere hull `software_policy.hpp` already sweeps external contact against — no second hull shape invented;
- `ManipulatorRig` takes an optional `SelfCollisionGuard` callback (default: none, so every existing test and call site is unaffected); when a commanded joint's next slewed step would intersect the hull, that step is held rather than applied, exactly scoped to the fully-deployed, not-mid-deploy/stow regime `command_joint_target_degrees` already requires — deploy/stow's own fold motion is deliberately left unguarded so this coarse hull approximation cannot deadlock it;
- this run closed the remaining arm/environment gap the same way: `manipulator_pose_intersects_environment` places the same elbow/wrist samples in world space (probe position plus `rotate_local_contact_offset` by the probe's current attitude) and checks them against every body `ProbeRuntime::static_bodies()` currently has registered — a static overlap test, not the swept/velocity-resolved contact response `software_policy.hpp` performs for the probe hull itself, so this stays independent of that still-pending behavior's correctness (PHASE2_VERTICAL_SLICE_PLAN.md's parallel-safe lane); `make_environment_collision_guard` takes the probe pose and registered-body list as injected callables so the guard always reasons about live state, never a snapshot fixed at rig-construction time; `make_combined_collision_guard` folds the hull and environment guards into the single `SelfCollisionGuard` `ManipulatorRig` accepts;
- `ProbeSimulationAdapter.cpp` wires `make_combined_collision_guard(make_hull_self_collision_guard(), make_environment_collision_guard(...))` into its `ManipulatorRig`, with the environment guard's callables reading `Core`'s live snapshot/registered bodies on every call;
- unit coverage (`everward_manipulator_hull_contact_tests`, 16 cases): the idle fully-deployed rest pose does not false-positive against the hull; folding the shoulder to its -90 degree limit does intersect the hull; a rig built with the real hull guard cannot reach that folded pose (stops short, and the pose it stops at is verified non-intersecting); an analogous case for a registered external body instead of the hull; environment intersection is false with no registered bodies, detects a body colocated with the wrist, ignores a distant body, and tracks the probe's current world pose rather than a fixed one; deploy/stow still completes normally with either guard installed; an ordinary 45 degree shoulder swing with a full elbow bend still reaches its exact commanded target; the combined guard rejects a pose either sub-guard rejects and matches unguarded behavior when both guards are empty. All 11 `src/simulation` ctest suites pass (Debug and Release), and the existing `tools/test_phase2_manipulator_arm_surface.py` source-contract test still passes unchanged against the new construction call.

**Status: implemented, Product Reality pending** for both the self-collision and environment-collision behavior (confirming a commanded fold-in, and a commanded pose that would sweep an arm into the registered physical scan target, both visibly stop rather than clip, in the actual UE build). No Unreal Editor/UBT build of `ProbeSimulationAdapter.cpp` was available in this sandbox to compile-verify the adapter wiring itself; the change there follows the exact accessor patterns (`Core->snapshot()`, aggregate-initializing `ProbeWorldPose`/`StaticSphereBody`) already used and compiling elsewhere in that file, and the source-contract test above passed, but the next local Unreal Product Reality pass should specifically confirm the project still compiles under UBT before relying on this further.

### Manipulator reach telemetry — "align a manipulator" (Slice 7)

`PHASE2_VERTICAL_SLICE_PLAN.md`'s Slice 7 loop is
`detect -> select -> approach -> scan -> reach -> grasp -> move -> release`.
Target selection/cycling/highlighting already covered `detect -> select`,
and the manipulator arms already existed on their own, but nothing
previously connected the two: there was no way to tell whether a deployed
arm was actually close enough to the selected target to do anything with
it. This pass adds exactly that minimum interaction and nothing past it —
**read-only telemetry, no new grasp/attach/dock physics**:

- new engine-independent `manipulator_reach.hpp`: `manipulator_reach_status()`
  reuses `manipulator_hull_contact.hpp`'s existing `manipulator_arm_contact_samples()`
  for the wrist's probe-local position and the same `rotate_local_contact_offset`
  local-to-world convention `software_policy.hpp`'s probe-vs-body contact and
  the arm/environment collision guard already use, then reuses
  `target_selection.hpp`'s `surface_range_to_body()` against the same
  registered `StaticSphereBody` list the `TARGET` HUD row already reads —
  no second forward-kinematics model, world-placement convention, or range
  formula invented;
- a fixed 2.0 m reach envelope (`ManipulatorReachEnvelopeMeters`), chosen
  relative to the arm's own geometry: the wrist-to-tool-tip extension is
  0.79 m and the shoulder-to-wrist arm length is 3.30 m, so 2.0 m stays
  comfortably inside full extension while leaving slack for the tool tip and
  final alignment rather than requiring the wrist itself to touch the
  surface;
- fails closed (no result) rather than fabricating a reading whenever there
  is no selected target, the selected target has since been deregistered, or
  the queried arm is not in the same fully-deployed/not-mid-transition
  steady state `command_joint_target_degrees` itself already requires before
  accepting a joint command;
- a `DamageAwareProbeRuntime`-based convenience overload mirrors
  `target_cycle_runtime.hpp`'s `cycle_next_target_selection()` pattern, since
  neither `ProbeRuntime` nor `DamageAwareProbeRuntime` owns manipulator arm
  state (that remains the Unreal adapter's separately-owned `ManipulatorRig`,
  the same architecture `GetManipulatorArmStates()` already reads directly);
- `UProbeSimulationAdapter::GetManipulatorReachStatus(ArmId)` combines
  `Core`'s live pose/target-selection state with `Manipulators`' live arm
  state and recomputes on every call, following the exact pattern
  `GetSelectedTargetStatus()` and `GetManipulatorArmStates()` already use;
- the existing `M` manipulator HUD page gains a `REACH` row for whichever
  arm the page currently has selected, shown only once a target is actually
  selected, reading "IN REACH" / "OUT OF REACH // *X* M REMAINING" once the
  arm is fully deployed or a muted "ARM NOT DEPLOYED" explanation otherwise
  — no new input binding was needed, since arm/target selection state
  already existed;
- deterministic/source-contract coverage: new `everward_manipulator_reach_tests`
  (in-reach, out-of-reach with expected remaining distance, no-target-selected,
  arm-not-deployed, arm-mid-deploy, arm-mid-stow, a stale/deregistered
  selected-target id, live pose tracking, and the runtime overload) plus
  `tools/test_phase2_manipulator_reach_surface.py` proving the math is
  engine-independent, fails closed, and is actually wired into the
  adapter/HUD rather than merely present alongside them.

**Status: implemented, Product Reality pending.** No Unreal Editor/UBT
build was available in this sandbox to compile-verify the
`ProbeSimulationAdapter.h`/`.cpp` or `EverwardHUD.cpp` changes; they follow
the exact accessor and HUD-row patterns already compiling elsewhere in
those files. See `PHASE2_MANIPULATOR_REACH_TELEMETRY_TEST.md`. This does not
advance Slice 7's completion gate by itself: approach-as-motion, grasp,
dock, move, and release still do not exist.

### Manipulator grasp — "grasp or dock with a simple object" (Slice 7)

The first Slice 7 interaction past read-only telemetry: `manipulator_grasp.hpp`'s
`attempt_grasp_selected_target()` reuses `manipulator_reach_status()`'s
existing `in_reach` result as the sole proximity gate — a grasp attempt
succeeds exactly when the manipulator page's REACH row would read "IN
REACH", never a second notion of "close enough". `ManipulatorRig` gains
`begin_grasp()`/`release_grasp()`, mirroring `attach_tool()`/`detach_tool()`'s
shape: deployed-only, one held object at a time, and stowing a still-
grasping arm is rejected the same way stowing with a tool attached already
is. `UProbeSimulationAdapter::CommandGraspSelectedTarget()`/
`CommandReleaseGraspedTarget()` expose the two commands; the manipulator
page's existing per-arm status line (both there and on the always-visible
telemetry panel) now appends `// HOLDING <target id>` while grasping; `F`
toggles grasp/release on whichever arm the manipulator page currently has
selected.

**Status: implemented, Product Reality pending.** No `move` mechanics exist
yet — a grasped object does not follow the probe or arm — and this does not
advance Slice 7's completion gate by itself. See
`PHASE2_MANIPULATOR_GRASP_TEST.md`. No Unreal Editor/UBT build was available
in this sandbox to compile-verify the `ProbeSimulationAdapter.h`/`.cpp`,
`EverwardHUD.cpp`, or `EverwardPlayerController.h`/`.cpp` changes; they
follow the exact accessor/command, HUD-row, and key-binding patterns already
compiling elsewhere in those files. The next local Unreal Product Reality
pass should specifically confirm the project still compiles under UBT
before relying on this further, and should exercise step 21 below.

### Manipulator move — read-only wrist-follow math foundation (Slice 7)

The same incremental pattern `target_selection.hpp` and
`manipulator_reach.hpp` already used: a pure, engine-independent math
foundation lands first, then a later sub-slice wires it into authoritative
runtime state, the adapter, and the Unreal-side actor. `manipulator_move.hpp`'s
`grasped_target_position()` reports, read-only, where a currently grasped
target should be positioned — the grasping arm's wrist world position —
reusing the exact same forward-kinematics and local-to-world convention
`manipulator_reach_status()` already establishes rather than inventing a
second one. It returns `nullopt` whenever the queried arm holds nothing.

This did **not** yet update the registered `StaticSphereBody`'s own
authoritative `center_m` when it first landed; that wiring is the subject of
the next pass below.

A follow-on pass wires that read-only math into authoritative state and
Unreal presentation. `ProbeRuntime`/`DamageAwareProbeRuntime` gain
`update_static_sphere_body_position()` — the single mutation point for a
registered body's `center_m`, so every existing reader (contact, target
selection, reach) automatically reflects a carried body's current position
without a second position path. `UProbeSimulationAdapter::TickComponent()`
calls `grasped_target_position()` for both arms after
`Manipulators->advance()` each fixed step and feeds a non-empty result
through that mutation point. A new `GetStaticBodyPositionMeters()` accessor
reads a registered body's current position back out, and
`AEverwardPhase2TestEnvironment::RefreshScanTargetPosition()` (new, called
from `Tick()` alongside the existing `RefreshTargetSelectionHighlight()`)
mirrors it onto the already-existing `ScanTargetMesh`/`ScanTargetLabel`
components every tick — no new Unreal-owned motion/physics system.

**Status: implemented, Product Reality pending.** New deterministic
coverage in `everward_manipulator_move_tests`: the original grasp-position
math tests (empty grasp returns `nullopt`, wrist-world-position matches
`manipulator_arm_contact_samples()` exactly at the probe origin, the result
translates with the probe, the query stays scoped to the actually-holding
arm, `release_grasp()` clears the result, and the runtime overload matches
the free function) plus new coverage for
`update_static_sphere_body_position()`: it moves only the matching
registered body's `center_m` and leaves everything else about it unchanged,
an unregistered id is a no-op rather than a fabricated registration, and an
end-to-end scenario proves `selected_target_status()`/`static_bodies()` both
report a held body's new wrist-following position once it is written
through this mutation point. See `PHASE2_MANIPULATOR_MOVE_TEST.md` and
`tools/test_phase2_manipulator_move_surface.py`. No Unreal Editor/UBT build
was available in this sandbox to compile-verify the
`ProbeSimulationAdapter.h`/`.cpp` or `EverwardPhase2TestEnvironment.h`/`.cpp`
changes; they follow the exact accessor/component-mutation patterns already
compiling elsewhere in those files (`GetSelectedTargetStatus()`,
`RefreshTargetSelectionHighlight()`). The next local Unreal Product Reality
pass should specifically confirm the project still compiles under UBT
before relying on this further, and should exercise the new step in the
sequence below.

### Manipulator release-with-consequence (Slice 7)

Every prior Slice 7 sub-slice document explicitly named the same
outstanding gap: `ManipulatorRig::release_grasp()` unconditionally lets go
of the held body wherever it currently is, with no re-collision against the
probe's own hull. `manipulator_release.hpp`'s new
`attempt_release_grasped_target()` closes exactly that gap the same way
`manipulator_grasp.hpp`'s `attempt_grasp_selected_target()` already gates
`begin_grasp()`: it fails closed (no mutation, the arm keeps holding the
target) whenever the held body's current registered position/radius would
overlap the probe's own five-sphere `ProbeCompoundCollisionEnvelope` — the
same envelope `software_policy.hpp`'s swept contact and
`manipulator_hull_contact.hpp`'s arm/hull guard already use, so no second
hull shape or placement convention is invented. `release_grasp()` itself
stays unconditional exactly as documented.
`UProbeSimulationAdapter::CommandReleaseGraspedTarget()` now routes through
this gate instead of calling `release_grasp()` directly, reporting "target
would collide with probe hull" through the existing
`RecordCommandResult`/global-feedback path on rejection.

A deterministic joint-range sweep performed during this pass found that the
current single-target test scene's `SCAN-001` placeholder (registered at
`BootstrapBodyRadiusMeters` = 2.0 m) already overlaps the hull by about
1.4 m at the default just-deployed pose, so release fails closed
immediately after grasp there; a release-eligible pose does exist within
the documented shoulder/elbow range (clears by roughly 1.2 m near
shoulder ≈ 90°, elbow ≈ 25°), so this is a real ergonomics finding to
verify locally, not a deadlock.

**Status: implemented, Product Reality pending.** New deterministic
coverage in `everward_manipulator_release_tests`: nothing held fails
closed; a body clear of the hull releases successfully; a body overlapping
the hull fails closed without clearing the grasp; a since-deregistered held
body fails closed; the gate stays scoped to the queried arm; a translated
probe pose (not just local origin) is accounted for; and the runtime
overload matches the free function. `tools/test_phase2_manipulator_release_surface.py`
(new) and `tools/test_phase2_manipulator_grasp_surface.py` (updated: its
adapter assertion now expects the gated wrapper instead of a direct
`release_grasp()` call) were run via `python3 -m unittest discover -s tools
-p "test_phase2*.py"`; all 132 Phase 2 source-contract tests pass. See
`PHASE2_MANIPULATOR_RELEASE_TEST.md`. No Unreal Editor/UBT build was
available in this sandbox to compile-verify the `ProbeSimulationAdapter.cpp`
change; it follows the exact `CommandGraspSelectedTarget` pattern already
compiling in the same file. The next local Unreal Product Reality pass
should specifically confirm the project still compiles under UBT before
relying on this further, and should exercise the new step in the sequence
below.

### Manipulator release near another registered body (Slice 7 follow-up)

`PHASE2_MANIPULATOR_RELEASE_TEST.md`'s own "explicitly not complete" list
named releasing near another registered body as the first still-open gap:
only the probe's own hull was checked. `manipulator_release.hpp` gains
`sphere_intersects_other_registered_body()`, the same sphere-overlap test
`sphere_intersects_compound_hull()` already runs against the hull's five
samples, run instead against every other currently registered
`StaticSphereBody` (skipping the held body itself by id, since it always
overlaps its own recorded position). `attempt_release_grasped_target()` now
rejects a release that would leave the held body overlapping the hull
**or** any other registered body; `release_grasp()` itself is unchanged and
still unconditional. `UProbeSimulationAdapter::CommandReleaseGraspedTarget()`'s
rejection message widened from "target would collide with probe hull" to
"target would collide with the probe hull or another object" to match; no
other adapter behavior changed.

**Status: implemented, Product Reality pending.** New deterministic
coverage in `everward_manipulator_release_tests`: a body overlapping
another registered body fails closed without clearing the grasp; a body
clear of every other registered body (but far from the hull) releases
successfully; and the overlap test itself correctly excludes the held body
from comparison against itself. All 20 `src/simulation` CTest suites pass.
`tools/test_phase2_manipulator_release_surface.py` gained an assertion that
the new gate is wired into `attempt_release_grasped_target`; all 134 Phase 2
source-contract tests pass via `python3 -m unittest discover -s tools -p
"test_phase2*.py"`. See `PHASE2_MANIPULATOR_RELEASE_TEST.md`'s new
"Eleventh sub-slice" section and its updated local acceptance step 8. No
Unreal Editor/UBT build was available in this sandbox to compile-verify the
one-line `ProbeSimulationAdapter.cpp` message change; the next local Unreal
Product Reality pass should confirm the project still compiles under UBT
and exercise the new release-near-another-body rejection.

### Mining tracks a carried target's live position (Slice 7 follow-up)

`PHASE2_MANIPULATOR_MOVE_TEST.md`'s own "explicitly not complete" list named
this exact gap: releasing over "the original scan/mining flow" had no
consequence. The underlying cause was that `CommandMineBootstrapTarget()`
built its `ResourceDeposit` from
`AEverwardPhase2TestEnvironment::BootstrapBodyCenter*Meters` -- the
`SCAN-001` target's spawn-time position -- on every call, never the live
registered position `update_static_sphere_body_position()` writes while an
arm grasps and carries that same body (the position the visible mesh/label
already mirror through `RefreshScanTargetPosition()`/
`GetStaticBodyPositionMeters()`). A grasped-then-carried `SCAN-001` would
therefore have its mining tool-tip surface gap computed against a location
the mesh no longer occupied, so mining could accept or reject at the wrong
place once the target had moved from its bootstrap position -- a direct
violation of Slice 7's own "keep object state authoritative and persistent
during the session" minimum interaction.

`ProbeMiningBridge.cpp`'s new `LiveBootstrapBodyCenterMeters()` reads the
body's current position back out of `Core->static_bodies()` -- the same
list `GetStaticBodyPositionMeters()` already searches -- and
`MakeBootstrapDeposit()` now takes that live center instead of the
spawn-time constants, which remain only as a defensive fallback for the
(not currently reachable) case where the body is not registered. No change
to `mining.hpp`'s engine-independent `mine_once()` math, the scan gate,
storage routing, or any manipulator grasp/move/release behavior.

**Status: implemented, Product Reality pending.** No Unreal Editor/UBT
build was available in this sandbox to compile-verify
`ProbeMiningBridge.cpp`; the change follows the exact `Core->static_bodies()`
loop pattern already compiling in `ProbeTargetSelectionBridge.cpp`'s
`GetStaticBodyPositionMeters()`. `tools/test_phase2_scan_to_mining_surface.py`
gained a case proving the live lookup is actually wired into the deposit
construction rather than merely present alongside it; all 135 Phase 2
source-contract tests pass via `python3 -m unittest discover -s tools -p
"test_phase2*.py"`, and all 20 `src/simulation` CTest suites still pass
(unaffected -- this change is Unreal-adapter-only). See the new "Mining
tracks a carried target's live position" section in
`PHASE2_SCAN_TO_MINING_TEST.md`. The next local Unreal Product Reality pass
should specifically confirm the project still compiles under UBT and
exercise mining a `SCAN-001` that has been grasped and carried away from its
spawn point.

### Approach-motion labeling — the "approach" step's missing player-legible state (Slice 7)

`PHASE2_VERTICAL_SLICE_PLAN.md`'s Slice 7 loop names `approach` as its own
step (`detect -> select -> approach -> scan -> reach -> grasp -> move ->
release`), and every prior sub-slice document flagged "approach-as-motion"
as the one loop step with no dedicated player-legible state of its own —
range and closing speed were already exposed as raw numbers on the `TARGET`
HUD row, but the row's label unconditionally read `CLOSING <rate> M/S` even
while the reported rate was negative, i.e. while the probe was actually
receding. This pass closes that specific, previously-undetected gap the
same minimal way reach/grasp/move/release each classified an existing
number into a player-legible state, without adding any new movement
mechanic: the probe still only approaches through existing manual
translation.

- new `target_selection.hpp` `ApproachMotionState` (`Closing` /
  `HoldingRange` / `Opening`) and `classify_approach_motion(closing_speed_mps,
  deadband_mps = 0.05)`, reusing the exact `closing_speed_mps` the `TARGET`
  row already computes — no second closing-speed formula;
- `TargetSelectionStatus` (`software_policy.hpp`) gains an `approach_motion`
  field, set by `selected_target_status()` alongside the existing
  `closing_speed_mps` it already derives;
- `UProbeSimulationAdapter`'s `FEverwardTargetSelectionStatus` gains
  `ApproachMotion` (new `EEverwardApproachMotion` UENUM), mapped from the
  authoritative classification in `ProbeTargetSelectionBridge.cpp`'s
  `GetSelectedTargetStatus()`;
- the `TARGET` HUD row's label now follows `ApproachMotion` instead of a
  hardcoded word: `CLOSING <rate> M/S` / `OPENING <rate> M/S` (absolute
  rate) / `HOLDING RANGE` (no misleading rate near a stable hold).

**Status: implemented, Product Reality pending.** New deterministic
coverage in `everward_target_selection_tests` (`classify_approach_motion`
above/below/within the deadband, and a custom deadband) and
`everward_software_policy_tests` (`selected_target_status()` reports
`Closing` while approaching head-on and `Opening` while receding, alongside
the existing closing-speed-sign coverage); `tools/test_phase2_target_selection_surface.py`
gained cases proving the classification is engine-independent and actually
wired into the adapter/bridge/HUD rather than merely present alongside
them. All 20 `src/simulation` ctest suites and all 133 `tools/test_phase2*.py`
source-contract tests pass. No Unreal Editor/UBT build was available in this
sandbox to compile-verify `ProbeSimulationAdapter.h`, `ProbeTargetSelectionBridge.cpp`,
or `EverwardHUD.cpp`; the change follows the exact `UENUM`/struct-field and
`DrawText` patterns already compiling elsewhere in those files. See the
updated `PHASE2_TARGET_SELECTION_TEST.md` local acceptance steps 4-6. This
does not by itself advance Slice 7's completion gate — no grasp/dock/move
physics changed, and the slice's completion gate remains the accumulated
local Product Reality pass, not the presence of this code.

### Mining routes extracted mass through authoritative storage

The scan-to-mining loop's `CommandMineBootstrapTarget` bridge previously
accumulated extracted material only in an adapter-local counter
(`BootstrapExtractedMaterialKilograms`) and never wrote it into `ProbeRuntime`'s
authoritative `storage_used_kg`, even though the always-visible telemetry
HUD's STORAGE row reads exactly that field. The general cargo readout therefore stayed at
0% regardless of how much had actually been mined, while the separate mining
status widget correctly showed the recovered mass — a truth split between two
HUD elements that should agree. `SimulationCore`/`ProbeRuntime`/
`DamageAwareProbeRuntime` now expose `add_stored_material_kg`, the sole
mutation boundary for collected material, and the bridge routes every
accepted mining cycle through it instead.

**Status: implemented, Product Reality pending.** No behavior other than
where extracted mass is recorded changed; `docs/PHASE2_SCAN_TO_MINING_TEST.md`
now also checks the always-visible STORAGE mass and percentage after mining.

### Per-material storage identity (Slice 12 foundation)

`docs/PHASE2_VERTICAL_SLICE_PLAN.md`'s Slice 12 ("resource/sample loop")
lists "item/material identity and provenance" as required scope, but
`storage_used_kg` was a single anonymous kilogram counter: mining already
carried a `ResourceDeposit::material_id` (e.g. `iron_bearing_silicate_regolith`),
yet that identity was discarded the moment extracted mass reached storage.
This pass closes exactly that gap as a pure data-model addition, with no new
Unreal-facing command, HUD row, or gameplay rule:

- `ProbeStateSnapshot` gains `material_inventory_kg`, a deterministic
  `std::map<material_id, kilograms>` breakdown of `storage_used_kg`; the sum
  of its values must always equal `storage_used_kg`, checked by
  `SimulationCore::restore_from_snapshot()` alongside the existing
  storage/capacity checks;
- `SimulationCore::add_stored_material_kg()` takes an optional `material_id`
  (defaulting to `"raw_regolith"`, matching `ResourceDeposit`'s own default)
  and credits the breakdown alongside the existing aggregate;
  `consume_stored_material_kg()` remains material-agnostic (repair/Fix_It
  consumption does not yet reason about which material it draws from) and
  depletes the breakdown deterministically in ascending `material_id` order
  so behavior is reproducible rather than proportionally-scaled float drift;
  `ProbeRuntime`/`DamageAwareProbeRuntime` forward both plus a new read-only
  `material_inventory_kg()` accessor;
- `MiningAttemptResult` gains `material_id` (the mined deposit's own id), and
  `ProbeMiningBridge.cpp`'s `CommandMineBootstrapTarget` now passes it to
  `add_stored_material_kg` instead of the previous unqualified call;
- `save_data.hpp` round-trips the breakdown as an additive v1 JSON field
  rather than a `save_version` bump: a save captured before this field
  existed has no entry for it, and deserialization infers a single
  `raw_regolith` entry equal to `storage_used_kg` (or an empty breakdown when
  nothing is stored) so the sum-consistency invariant holds for pre-existing
  saves without a migration.

**Status: implemented, Product Reality pending.** This is engine-independent
data-model work behind the existing storage boundary; no inventory HUD/readout
consumes the breakdown yet, and repair/Fix_It consumption still does not
select a specific material. New coverage in `simulation_core_tests.cpp`
(tracking, accumulation, deterministic ascending-order depletion, empty
material id rejected), `save_data_tests.cpp` (round trip, sum-mismatch and
empty-id fail closed, legacy-save inference with and without stored material),
and `mining_tests.cpp`/`tools/test_phase2_scan_to_mining_surface.py` (material
identity is actually wired from deposit through to storage). All 26
`src/simulation` ctest suites and all 154 `tools/test_phase2*.py`
source-contract tests pass.

### Material inventory HUD readout (Slice 12 foundation follow-up)

The gap the previous section explicitly named -- "no inventory HUD/readout
consumes the breakdown yet" -- is now closed with a read-only row and nothing
further: `UProbeSimulationAdapter::GetStoredMaterialInventory()` (new
`ProbeMiningBridge.cpp` accessor) reads `Core->material_inventory_kg()`
directly and returns it as a new `FEverwardMaterialInventoryEntry` array, and
the always-visible telemetry panel gains an `INVENTORY` row directly below
`KNOWLEDGE`, reading a muted "EMPTY" prompt with nothing stored or each
material id and kilograms once mining has credited storage. No new
authoritative state, save field, mutation point, or player command was
added -- `material_inventory_kg()` itself is unchanged.

**Status: implemented, Product Reality pending.** New
`tools/test_phase2_material_inventory_surface.py` confirms the adapter
struct/accessor exist, the bridge reads `Core->material_inventory_kg()`
without inventing a second breakdown and fails closed to an empty array with
no live simulation core, and the HUD extends `TelemetryHeight` from 10 to 11
lines rather than overlapping the manipulator panel drawn above it (the
existing `tools/test_phase2_science_knowledge_surface.py` row-budget
assertion was updated to match). All 281 `tools/test_*.py` source-contract
tests and the full canonical preflight pass at this exact head. No Unreal
Editor/UBT build was available in this sandbox to compile-verify
`ProbeSimulationAdapter.h`/`ProbeMiningBridge.cpp`/`EverwardHUD.cpp`; the
change follows the exact accessor/panel-row patterns already compiling
elsewhere in those files (`GetSelectedTargetKnowledgeStatus()`, the
`KNOWLEDGE` row). See `PHASE2_MATERIAL_INVENTORY_TEST.md`. The next local
Unreal Product Reality pass should specifically confirm the project still
compiles under UBT and that the new row does not clip against the panel
background or the manipulator page drawn above it.

### Fix_It reports which stored material it consumed (Slice 12 foundation follow-up)

`PHASE2_MATERIAL_INVENTORY_TEST.md`'s own "explicitly not complete" list named
this exact gap: `consume_stored_material_kg()` already depleted the
per-material breakdown deterministically in ascending `material_id` order, but
discarded which material(s) it actually took from the moment it returned,
so neither `FixItExecutionStatus` nor the in-editor Fix_It status line could
report anything past the aggregate kilogram figure. This pass closes exactly
that observability gap, with no change to which material Fix_It draws from or
in what order:

- `SimulationCore::consume_stored_material_kg()` now returns the
  `std::map<material_id, kilograms>` it actually depleted for that call,
  instead of `void`; `ProbeRuntime`/`DamageAwareProbeRuntime` forward the same
  return value rather than swallowing it, so every existing caller that
  ignores the result (the two prior `simulation_core_tests.cpp` call sites)
  is unaffected;
- `FixItExecutionStatus` gains `material_consumed_breakdown_kg`, accumulated
  by `FixItRepairExecutor::advance()`/`FixItReplacementExecutor::advance()`
  across every step of a repair/replacement and always summing to
  `material_consumed_kg`;
- `AFixItRuntimeActor`'s `fix_it_repair_completed`/`fix_it_replacement_completed`
  playtest events and on-screen status now name the specific material_id(s)
  consumed (e.g. `iron_bearing_silicate_regolith 2.00 kg`) alongside the
  existing aggregate kilogram figure.

Fix_It still does not select a preferred material, require a specific
material for a given component, or substitute between materials -- this is
observability over the existing deterministic depletion order, not a new
consumption rule.

**Status: implemented.** New `everward_fix_it_tests` coverage
(`test_repair_reports_which_materials_it_consumed`,
`test_replacement_reports_which_materials_it_consumed`) exercises a
multi-material inventory split across an ascending-id boundary and asserts
the reported breakdown sums to the existing aggregate figure. All 29
`src/simulation` ctest suites and all 164 `tools/test_phase2*.py`
source-contract tests pass; the full canonical preflight (`check_foundation`,
`git diff --check`, `configure`/`build`/`test_simulation`, the full
`tools/test_*.py` suite, and the prototypes/exit-gate suite) passes GREEN at
this exact head. No Unreal Editor/UBT build was available in this sandbox to
compile-verify `FixItRuntimeActor.cpp`; the change follows the exact
`FString::Printf`/on-screen-message patterns already compiling in the same
file. See the updated `PHASE2_FIX_IT_PLAYABLE_TEST.md` step 11 and
`PHASE2_MATERIAL_INVENTORY_TEST.md`'s "explicitly not complete" list for the
next local Unreal Product Reality pass.

### Named-material atomic consumption boundary (Slice 12 remainder, issue #274)

Issue #274 named the last unclosed piece of Slice 12's `consume`/`use` gap:
PR #273's `plan_material_consumption()` was a pure read-only planning
primitive that nothing outside its own tests ever called, and
`SimulationCore::consume_stored_material_kg(double)` remained the only
mutation boundary -- material-agnostic, always depleting in deterministic
ascending `material_id` order regardless of what a caller actually needed.
This pass adds the named-material mutation boundary the issue asked for,
without inventing a component-to-material recipe or balance policy that is
explicitly out of this slice's scope:

- `SimulationCore::consume_stored_material_kg(const std::string& material_id, double kilograms)`
  is a new overload alongside the existing generic one. It runs the merged
  `plan_material_consumption()` planner against the live
  `material_inventory_kg()` breakdown as its sole pre-mutation gate: an
  absent material, a present-but-insufficient material, or an
  invalid request (empty id, non-positive kilograms) all fail closed by
  throwing before any state is touched -- no partial draw, and never a
  silent substitution from a different material to make up a shortfall,
  which the existing generic overload's deterministic-order draw would
  otherwise do;
- on success it mutates `storage_used_kg` and the named
  `material_inventory_kg()` entry together, atomically, through the same
  single authority boundary every other storage mutation already uses,
  and returns the `{material_id: kilograms}` it actually drew, matching the
  generic overload's `std::map<material_id, kilograms>` return shape;
- `ProbeRuntime` (`software_policy.hpp`) and `DamageAwareProbeRuntime`
  (`impact_damage.hpp`) each gain a matching forwarding overload, so the
  named-material path sits at the exact same authority boundary the
  generic overload Fix_It already calls sits at, ready for any consumer
  that knows exactly which material a use requires.

Fix_It's own repair/replacement draw intentionally keeps calling the
existing generic overload: neither `FixItComponentPolicy` nor
`FixItDecision` carries a material_id today, and requiring one would mean
inventing a component-to-material selection/recipe policy, which issue #274
explicitly places out of this slice's scope. The named boundary now exists
and is available the moment such a policy is authorized.

**Status: implemented.** New `simulation_core_tests.cpp` coverage exercises
success (draws only the named material, leaves other materials/the
aggregate untouched), insufficient-material (fails closed with zero
mutation, not a partial draw of what is actually available), wrong-material
(a different material has capacity, but the requested id does not -- must
not substitute), invalid-request (empty id fails closed), and
exact-drain-removes-the-entry parity with the generic overload. All 31
`src/simulation` ctest suites (Debug and Release) and all 181
`tools/test_phase2*.py` source-contract tests pass; the full canonical
preflight passes GREEN at this exact head. This is engine-independent
`src/simulation` work behind the existing storage authority boundary --
no Unreal-facing command, HUD row, or gameplay rule changed, so there is no
new Product Reality debt from this pass.

### Science knowledge foundation wired into the scan lifecycle (Slice 11)

Issue #215 landed `science_knowledge.hpp` (`TargetKnowledgeState`,
`apply_observation()`) as a standalone, ctest-covered, engine-independent
module, but until this pass nothing outside its own tests ever called it.
This pass wires it into the existing scan lifecycle and nothing further:

- `ProbeStateSnapshot` gains `target_knowledge`, a `target_id`-keyed
  `std::map<std::string, TargetKnowledgeState>`, mirroring
  `material_inventory_kg`'s per-key breakdown pattern;
- `SimulationCore::integrate_scan()`'s existing per-tick
  `is_scanning && can_scan` guard now also calls the new
  `observe_active_scan_progress()`, the sole authoritative mutation point,
  which records an `ActiveScan` observation for the scanned target every
  fixed tick the scan actually progresses; confidence gain is
  `seconds / kNominalActiveScanConfidenceTimeConstantS` (10.0 s, matching
  `EverwardPlayerController.h`'s default `Phase2ScanDurationSeconds`), so
  one uninterrupted nominal-length scan reaches full (1.0) confidence, and a
  sensor-damage-elongated scan (`DamageAwareProbeRuntime::start_scan`
  already stretches duration by `1 / effectiveness`) still reaches the same
  confidence, only more slowly — duration remains the sole degradation
  channel rather than inventing a second one;
- fail-closed `target_knowledge()`/`target_knowledge_state(target_id)` read
  accessors are forwarded verbatim through `ProbeRuntime` and
  `DamageAwareProbeRuntime`, exactly like `material_inventory_kg()`;
  `restore_from_snapshot()` validates each entry's key/`target_id`
  agreement and numeric ranges;
- `save_data.hpp` persists `target_knowledge` as an additive v1 field
  (absent on any save captured before this pass, read back as an empty map,
  no schema migration required);
- `UProbeSimulationAdapter::GetSelectedTargetKnowledgeStatus()` reads
  whichever target `GetSelectedTargetStatus()` already reports selected —
  no second "which target" concept — and the always-visible telemetry panel
  gained a `KNOWLEDGE` row beneath the manipulator arm status lines,
  extending `TelemetryHeight` from 9 to 10 lines rather than renumbering any
  existing row's fixed pixel offset;
- classification/composition estimates are explicitly not produced by this
  pass: `KnowledgeLevel` only ever reaches `Observed`, never
  `Characterized`, and no passive-observation trigger exists yet.

**Status: implemented, Product Reality pending.** See
`PHASE2_SCIENCE_KNOWLEDGE_TEST.md`. New/updated coverage in
`simulation_core_tests.cpp` (partial/complete scan accumulation, an
unrelated target left untouched), `save_data_tests.cpp` (round trip,
mismatched-key and out-of-range-confidence fail closed, legacy-save
inference to an empty map), and `tools/test_phase2_science_knowledge_surface.py`
(the full wiring chain from snapshot through adapter/HUD). No Unreal
Editor/UBT build was available in this sandbox to compile-verify the
`ProbeSimulationAdapter.h`/`.cpp` or `EverwardHUD.cpp` changes; they follow
the exact accessor and HUD-row patterns already compiling elsewhere in
those files. The next local Unreal Product Reality pass should specifically
confirm the project still compiles under UBT and that the new row does not
clip against the panel background or the manipulator page drawn above it.

### Target composition/classification reveal (Slice 11 follow-up)

The previous section's own gap list named this exactly: `KnowledgeLevel`
only ever reached `Observed`, since nothing supplied
`ObservationEvidence::classification`. `SimulationCore` deliberately still
never fabricates one on its own -- it has no notion of registered physical
bodies at all, only `ProbeRuntime` does. This pass closes the gap without
weakening that boundary:

- `StaticSphereBody` (`types.hpp`) gains an optional `material_id`: a
  registered body's own ground-truth composition, empty by default (a plain
  reference target such as `REF-002`/`REF-003` has none) and round-tripped
  through save/load as an additive field exactly like
  `target_knowledge`/`material_inventory_kg`;
- `SimulationCore::set_target_classification(target_id, material_id)` is
  the sole new mutation point able to move a target from `Observed` to
  `Characterized`; it fails closed (no mutation) for a target never
  observed or an empty `material_id`, so a plain reference body can never
  be spuriously characterized;
- `ProbeRuntime::reveal_full_confidence_target_classifications()` (called
  from `advance_wall_ticks()` after `evaluate_policy()`) is the one place
  that actually holds both pieces of information `SimulationCore` lacks:
  for every registered body with a known `material_id`, once its
  `target_knowledge_state()` confidence has reached full (1.0) and it is
  not already `Characterized`, it reveals that exact composition through
  `set_target_classification()` -- `DamageAwareProbeRuntime` gets this for
  free since its `advance_wall_ticks()` delegates straight through;
- the Unreal-side `SCAN-001` bootstrap target is now registered with
  `material_id = "iron_bearing_silicate_regolith"`, the exact literal
  `ProbeMiningBridge.cpp`'s `MakeBootstrapDeposit()` already uses, so a
  fully-confident science scan reports the same composition mining later
  actually extracts rather than a second invented reading; the two
  additional reference targets remain composition-less by design;
- `FEverwardTargetKnowledgeStatus::Classification` was already declared but
  unused by the HUD; the `KNOWLEDGE` row now reads
  `CHARACTERIZED // <material_id>` in place of a now-constant, uninformative
  100% confidence readout once a target is actually characterized.

**Status: implemented, Product Reality pending.** New coverage in
`simulation_core_tests.cpp` (`set_target_classification()`'s fail-closed and
success cases), `software_policy_tests.cpp`
(`reveal_full_confidence_target_classifications()` end to end: a body with a
known material characterizes at full confidence, a body with none stays
Observed at the same full confidence, and a non-registered scan target is
never fabricated a classification), `save_data_tests.cpp` (a registered
body's `material_id` round-trips, and a legacy static-body JSON object
missing the key infers "no known composition"), and
`tools/test_phase2_science_knowledge_surface.py` (the new mutation point,
the reveal wiring, the save round trip, the bootstrap registration, and the
HUD line all actually wired together). All 29 `src/simulation` ctest suites
and all 170 `tools/test_phase2*.py` source-contract tests pass. No Unreal
Editor/UBT build was available in this sandbox to compile-verify
`ProbeSimulationAdapter.cpp` or `EverwardHUD.cpp`; the changes follow the
exact aggregate-init and HUD-row patterns already compiling elsewhere in
those files. See the updated `PHASE2_SCIENCE_KNOWLEDGE_TEST.md` local
acceptance steps 7-10. This does not by itself close Slice 11: composition
estimation (uncertainty, partial/incorrect readings) rather than a single
deterministic ground-truth reveal and passive observation remain
unimplemented. See "Persistent discoveries catalogue" below for the
follow-on pass that closed the persistent-discoveries gap this paragraph
previously named.

### Persistent discoveries catalogue (Slice 11 follow-up)

The previous section's own gap list, and `PHASE2_VERTICAL_SLICE_PLAN.md`'s
Slice 11 scope, both named "persistent discoveries" as still missing: the
`KNOWLEDGE` telemetry row only ever reports whichever single target the
`TARGET` row currently has selected, so a target's accumulated knowledge
became unreadable the moment it was deselected -- even though
`SimulationCore`'s own `target_knowledge` map already keeps every entry for
the life of the save (it is never cleared on deselection, or even once a
registered body is later mined out or manipulator-collected). This pass
exposes that already-persistent data as a read-only catalogue rather than
inventing a second store:

- `UProbeSimulationAdapter::GetDiscoveredTargets()` (new
  `ProbeTargetSelectionBridge.cpp` accessor, alongside the existing
  `GetSelectedTargetKnowledgeStatus()`) iterates `Core->target_knowledge()`
  directly and returns one `FEverwardDiscoveredTarget` (target id, level,
  confidence, classification) per entry whose level is not `Unknown`;
  a registered-but-never-observed target is not a discovery yet and is
  skipped rather than padding the list with a fabricated reading. The
  underlying map already iterates in ascending target_id order, so the
  result is deterministic without an explicit sort;
- the always-visible telemetry panel gains a `DISCOVERIES` row directly
  below `INVENTORY`, reading a muted "DISCOVERIES NONE YET" prompt with
  nothing yet observed or a compact, `TruncatedPanelLine`-bounded catalogue
  once one or more targets have been observed (e.g. `SCAN-001 //
  iron_bearing_silicate_regolith, REF-002 // 40%`), following
  `MaterialInventoryLine`'s exact formatting precedent;
- no new authoritative state, save field, mutation point, or player command
  was added -- `target_knowledge` itself is unchanged, and this reads the
  exact same map `GetSelectedTargetKnowledgeStatus()` already reads for the
  single currently-selected target.

**Status: implemented, Product Reality pending.** This is still read-only
telemetry, not a codex UI or a decision-enabling gameplay consequence.
`tools/test_phase2_science_knowledge_surface.py` gained coverage proving
`GetDiscoveredTargets()` is actually wired into the adapter/HUD (the new
`DISCOVERIES` row, the panel height's further bump from 11 to 12 lines, and
that never-observed entries are skipped) rather than merely present
alongside them; `tools/test_phase2_material_inventory_surface.py`'s
existing panel-height assertion was updated to match. All 183
`tools/test_phase2*.py` source-contract tests and the full canonical
preflight (`python3 tools/quality_preflight.py --full`, including all 31
`src/simulation` ctest suites) pass at this exact head. No Unreal
Editor/UBT build was available in this sandbox to compile-verify
`ProbeSimulationAdapter.h`/`.cpp` or `EverwardHUD.cpp`; the adapter change
follows the exact `GetSelectedTargetKnowledgeStatus()`/`GetStoredMaterialInventory()`
accessor patterns already compiling in those files, and the HUD change
follows the exact `INVENTORY`-row pattern (a new summary line plus a
panel-height bump the manipulator panel's own `PanelY` calculation already
derives from `TelemetryY`, so it repositions automatically rather than
needing a second edit). See the updated `PHASE2_SCIENCE_KNOWLEDGE_TEST.md`
local acceptance step 10, which specifically exercises the gap this closes:
confirming both catalogued entries remain visible after deselecting every
target.

### Passive-observation trigger (Slice 11 follow-up)

The previous two sections' own gap lists, and `PHASE2_VERTICAL_SLICE_PLAN.md`'s
Slice 11 scope, both named "passive observation" as still missing:
`science_knowledge.hpp`'s `ObservationMode::Passive` and
`SimulationCore::record_passive_observation()` (added as a foundation
boundary in an earlier pass) already existed, but nothing in the simulation
ever called `record_passive_observation()` -- merely operating sensors near
a registered body accumulated no knowledge at all unless it was actively
scanned. This pass adds the one thing that boundary was explicitly waiting
on: something that decides *when* a passive observation happens.

- `ProbeRuntime::observe_passive_targets()` (new, `software_policy.hpp`,
  called from `advance_wall_ticks()` after `evaluate_policy()` and before
  `reveal_full_confidence_target_classifications()`) is the sole new
  mutation-triggering point. Every fixed-tick batch the probe's sensors are
  powered at or above the exact same `kGeneration1MinimumSensorPowerW`
  (50 W) an active scan already requires -- no separate ambient/idle power
  tier is invented -- every registered `StaticSphereBody` within the new
  `kGeneration1PassiveObservationRangeM` (500 m, matching
  `EverwardPlayerController.h`'s existing `TargetSelectionRangeMeters`
  default, so passive sensing covers exactly the same "nearby" volume a
  player can already select a target within) accumulates passive evidence
  through the existing `record_passive_observation()` boundary, reusing
  `target_selection.hpp`'s `surface_range_to_body()` -- the same range math
  nearest-target selection already uses -- rather than inventing a second
  notion of range;
- confidence accumulates far more slowly than an active scan: the new
  `kGeneration1PassiveObservationConfidenceTimeConstantS` (120 s) is 12x
  `core.hpp`'s existing `kNominalActiveScanConfidenceTimeConstantS` (10 s),
  so loitering near a target with sensors on is a much weaker signal than
  deliberately spending a scan on it;
- the body currently under an active scan is skipped by the passive sweep
  in the same tick, so `integrate_scan()`'s existing `ActiveScan` evidence
  is never double-credited with a same-tick `Passive` observation of the
  same target -- a second, simultaneously-registered nearby body still
  accumulates its own passive evidence in that same tick.

**Status: implemented, Product Reality pending.** This is read-only
knowledge accumulation only: no new player command, and no HUD change
beyond what the existing `KNOWLEDGE`/`DISCOVERIES` rows already render
regardless of which observation mode produced the underlying evidence.
Composition *estimation* with uncertainty and a decision-enabling
discoveries UI remain the two Slice 11 gaps still unimplemented. New
`src/simulation/tests/software_policy_tests.cpp` coverage proves: a nearby
unselected, unscanned body accumulates exactly the expected
`passive_observation_s`/confidence from sensors alone over a fixed
duration; no observation happens below the minimum sensor power or beyond
the passive-observation range; and a body under an active scan is never
double-credited a passive observation in the same tick a second nearby
body correctly receives one. All 32 `src/simulation` ctest suites and the
full canonical preflight (`python3 tools/quality_preflight.py --full`)
pass at this exact head. See the updated `PHASE2_SCIENCE_KNOWLEDGE_TEST.md`
"Passive-observation trigger" section. This pass touches only
`src/simulation/` (no Unreal adapter or HUD file), so no Unreal Editor/UBT
build was needed to verify it.

### Surface hover guidance — read-only math foundation (Slice 10)

`PHASE2_VERTICAL_SLICE_PLAN.md`'s Slice 10 names "stable hover/translation if
hardware permits" as the next player-visible result past the already-wired
controlled-descent engage/cancel loop (#226). This pass lands only the
engine-independent math foundation, following the same incremental pattern
target selection, manipulator reach, and manipulator move each used before
their own runtime/adapter wiring landed separately:

- `surface_descent_guidance.hpp` gains `SurfaceHoverProfile` and
  `constrain_surface_hover_velocity()`, which decomposes a requested
  velocity into the body-relative radial and tangential components
  `constrain_surface_approach_velocity()` already establishes, then
  replaces only the radial component with a proportional correction toward
  `hover.target_altitude_m` (clamped to `max_vertical_correction_speed_mps`,
  and never targeting below the existing `ControlledDescentEnvelope`'s own
  `minimum_clearance_m`) while clamping tangential speed to the same
  envelope's `max_tangential_speed_mps` exactly as descent already does —
  no second velocity-decomposition or clamping convention invented;
- `controlled_hover_velocity_command()` mirrors
  `controlled_descent_velocity_command()`'s fail-closed
  `std::optional<SphericalPlanetaryBody>` convenience overload, returning
  `std::nullopt` with no registered planetary body rather than fabricating a
  hover target.

This did not yet expose a command, adapter accessor, HUD row, or input
binding — nothing outside this module's own tests called it, exactly like
`science_knowledge.hpp` and `manipulator_move.hpp`'s `grasped_target_position()`
before their own wiring passes.

**Status: math foundation only, not yet wired.** New coverage in
`surface_descent_guidance_tests.cpp`: hover correction below/above/at the
target altitude while preserving the requested tangential velocity, the
minimum-clearance floor combined with tangential rate limiting, and the
fail-closed no-registered-body case. All 29 `src/simulation` ctest suites and
all 160 `tools/test_phase2*.py` source-contract tests pass.

### Surface hover command wiring (Slice 10)

A follow-on pass wires the math foundation above into an authoritative
command, following the exact `GetControlledDescentVelocityCommand()`/
`CommandSetControlledDescentVelocityMetersPerSecond()` precedent the
controlled-descent command wiring pass established:

- `UProbeSimulationAdapter::GetControlledHoverVelocityCommand()`
  (`BlueprintPure`, new function in the existing `ProbeSurfaceDescentBridge.cpp`)
  reads `Core`'s live pose and registered planetary body plus the caller's
  tunable envelope/hover parameters and reports the constrained command, or
  `bHasResult=false` with none registered — no second read-only-query shape
  invented;
- `UProbeSimulationAdapter::CommandSetControlledHoverVelocityMetersPerSecond()`
  computes the identical constrained command and applies it through the
  exact same `Core->set_velocity_mps()` mutation boundary the descent
  command already uses — no second velocity-mutation path — rejecting
  ("no planetary body registered") rather than silently falling back to an
  unconstrained raw velocity command when none is registered;
- both reuse the existing `FEverwardControlledDescentCommand` Blueprint
  result struct rather than introducing a second one, since
  `constrain_surface_hover_velocity()` and `constrain_surface_approach_velocity()`
  already return the identical `SurfaceApproachVelocityCommand` shape.

**Status: implemented, Product Reality pending.** No key binding, HUD row,
or engage/cancel controller loop exists yet — unlike controlled descent,
hover has not had its own player-facing loop pass; the query/command are
reachable only from Blueprint or a temporary debug binding today.
`tools/test_surface_hover_command_surface.py` (new) proves the query/command
are actually wired into the adapter/bridge rather than merely declared. See
`PHASE2_SURFACE_HOVER_COMMAND_TEST.md`. No Unreal Editor/UBT build was
available in this sandbox to compile-verify `ProbeSimulationAdapter.h`/
`ProbeSurfaceDescentBridge.cpp`; the change follows the exact
`Core == nullptr` guard and `RecordCommandResult` pattern already compiling
in the same file's descent functions. The next pass should wire this
command into a player-facing engage/cancel loop and HUD readout, following
`EverwardPlayerControllerDescent.cpp`'s exact toggle/advance/cancel shape.

### Surface hover engage/cancel loop (Slice 10)

A follow-on pass wires the command above into a player-facing loop, exactly
as the previous pass named as the next step, following controlled descent's
own precedent:

- new `EverwardPlayerControllerHover.cpp`: `ToggleControlledHover()`
  previews `GetControlledHoverVelocityCommand()` with the probe's current
  velocity and rejects with an on-screen message when no planetary body is
  registered rather than engaging with nothing to hold altitude against;
  `AdvanceControlledHover()` re-reads the probe's own live
  `GetProbeTelemetry().VelocityMetersPerSecond` every fixed step (a
  velocity governor, not a destination autopilot) and re-issues it through
  `CommandSetControlledHoverVelocityMetersPerSecond()`, so ordinary WASDQE
  translation still steers laterally while the radial component corrects
  toward the configured target altitude; `CancelControlledHover()` mirrors
  `CancelControlledDescent()`'s stop-velocity/message shape exactly;
- `V` engages/cancels controlled hover (`EverwardPlayerControllerInteractionTick.cpp`);
  `SPACE` immediately releases it, but -- unlike José and controlled
  descent -- ordinary WASDQE translation deliberately does **not**, since
  hover's entire purpose is preserving the player's tangential translation
  request while only the radial component is governed toward the target
  altitude;
- controlled hover, controlled descent, José, and mining auto-approach are
  now mutually exclusive as a group of four: engaging any one releases the
  other three (`ToggleControlledDescent()`/`ToggleJoseTakeTheWheel()` each
  gained a `CancelControlledHover(false, false)` call, and the mining
  auto-approach `P` handler gained `CancelControlledHover(true, false)`),
  extending the exact three-way exclusivity controlled descent's own
  command-wiring pass established;
- a persistent `CONTROLLED HOVER` HUD readout mirrors the existing
  `CONTROLLED DESCENT`/`JOSÉ TAKE THE WHEEL` discoverability lines.

**Status: implemented, Product Reality pending.** New
`tools/test_controlled_hover_player_loop_surface.py` (mirroring
`tools/test_controlled_descent_player_loop_surface.py`) confirms the
controller declares the engage/advance/cancel loop and every tunable
`UPROPERTY` actually reaches the command; that the loop governs live
velocity through the existing telemetry/command boundaries rather than a
hardcoded direction or a `SetActorLocation`/`Teleport` shortcut; that `V`
and `SPACE` engage/release it while ordinary translation deliberately does
not; that it fails closed with no registered planetary body; that the HUD
readout is discoverable;
and that the four-way mutual exclusivity with José/controlled
descent/mining auto-approach is wired in both directions. All 154
`tools/test_phase2*.py`-pattern and related source-contract suites
(including this new file and the existing hover-command and
descent-player-loop tests) pass. No Unreal Editor/UBT build was available
in this sandbox to compile-verify `EverwardPlayerControllerHover.cpp` or
the other `EverwardPlayerController*` changes; the new file follows the
exact structure and `Core == nullptr`/on-screen-message patterns already
compiling in `EverwardPlayerControllerDescent.cpp`. See the updated
`PHASE2_SURFACE_HOVER_COMMAND_TEST.md` and `PHASE2_VERTICAL_SLICE_PLAN.md`'s
Slice 10 status. The next local Unreal Product Reality pass should
specifically confirm the project still compiles under UBT and exercise `V`
near a registered planetary body, including the four-way exclusivity with
`C`/`Y`/`P`, before relying on this further.

### Human-readable HUD and dedicated controls reference

The user-provided 2026-08-30 current-build captures confirm the prior HUD is a
Product Reality blocker: it exposes the correct categories, but most live
telemetry, system explanations, and manipulator bindings are too small to read
at normal laptop distance. This pass responds at the presentation layer:

- viewport-responsive layout sizing and Unreal's medium HUD font with a
  minimum readable text scale;
- wider, more opaque live panels with larger row spacing and shortened compact
  status explanations;
- exact authoritative storage mass/capacity/percentage in the always-visible
  telemetry panel;
- a short persistent entry bar for `F1` Controls, `Tab` Systems, and `M`
  Manipulator rather than one miniature all-bindings line;
- a dedicated `F1` controls reference grouped by Flight + Camera, Systems, and
  Manipulator + Mining, following the successful control-learning structure
  observed in *Delta-V: Rings of Saturn* without copying its visual styling;
- a materially larger/higher world-space resource instruction label;
- suppression of identical simultaneous command/automation rejection text.

**Status: implemented, Product Reality pending.** See
`PHASE2_HUD_LEGIBILITY_AND_CONTROLS_TEST.md`. Static source-contract coverage
protects the intended surface, but only the next local Unreal capture can
prove font rendering, clipping, overlap, and normal-distance readability.

### Canonical damaged awakening and Self Repair direction

The canonical opening is now durable project direction:

`damaged planetary/moon awakening -> minimal power -> reachable mining/manipulation -> staged self-repair -> capabilities return -> all required starter systems reach 100% -> first departure`

Self Repair follows the rule **restore capability before restoring perfection**:

1. preserve immediate existence;
2. restore important offline systems to minimum useful operation;
3. bring required systems online before polishing one system to 100%;
4. reassess integrity, strategic value, mission need, cost, and unlock value;
5. repair in useful stages toward 100%;
6. reassess after every repair.

The player retains agency over the recommendation and material/energy/time cost. Current component-integrity work is intentionally shaped so this later recovery loop does not require a replacement damage model.

### Open-ended successor evolution

Adjacent-generation evolution now explicitly preserves both:

- **improve an existing system**;
- **add a new capability**.

Specialization has no arbitrary maturity cap. Costs/tradeoffs grow instead of a hard technology ceiling, and the player sees only the reachable frontier rather than a spoiler-heavy complete technology tree. This is foundation architecture; it does not advance the current Phase-2 embodiment gate by itself.

### Repository security

The repository now has the pinned portfolio TruffleHog introduced-change gate with read-only history access, `--no-verification`, suppressed findings, and an ephemeral detection self-test. This is security-only and does not alter simulation/gameplay behavior.

### Deterministic save/load v1 for the canonical probe (#167)

`docs/SAVE_FORMAT.md` established the versioned-save-data direction, but no serialization code existed yet. A first, engine-independent slice now exists in `src/simulation`:

- `json_value.hpp`: a minimal, dependency-free JSON value/parse/serialize type scoped to exactly the shapes the save schema needs, failing clearly on malformed or trailing input;
- `save_data.hpp`: a `save_version`-tagged `SaveGameV1` schema covering everything that currently exists on the canonical probe — full `ProbeStateSnapshot` (position/velocity/attitude, mass, energy/thermal, storage, power allocation, scan state, subsystem-operational flags), `ComponentIntegritySnapshot`, registered static physical targets, an installed `SoftwarePolicy`, current target selection, and both manipulator arms' deploy/joint/tool/grasp state (`ManipulatorArmState`, captured/restored separately from `DamageAwareProbeRuntime` since `ManipulatorRig` is not composed into it — see `manipulator.hpp`);
- new `SimulationCore::restore_from_snapshot()`, `ImpactDamageModel::restore_from_snapshot()`, and `ManipulatorRig::restore_from_snapshot()` factories that reconstruct already-validated state (rejecting non-finite/out-of-range physical, energy, and thermal parameters, capacity/allocation contradictions, `is_scanning`/`active_scan_target_id` disagreement, and manipulator poses no live command sequence could reach) without replaying gameplay-command side effects, plus a `DamageAwareProbeRuntime::restore_from_snapshot()` composing the first two; static bodies, policy, and target selection are restored afterward through the same validated mutators live gameplay already uses (`add_static_sphere_body`, `install_policy`, `select_target`) rather than a parallel unvalidated path. Restoring a persisted contact also restores `ImpactDamageModel`'s internal assessment watermark, so a contact already baked into the saved integrity is not charged against it again on the first tick after loading;
- `capture_probe_save_data()` / `restore_probe_runtime()` / `restore_manipulator_rig()` bridge functions and `serialize_save_game()` / `deserialize_save_game()` round-trip the whole schema to/from human-inspectable JSON text.

Deterministic ctest coverage (`everward_save_data_tests`) proves an exact full-state round trip through a mutated canonical probe (movement, attitude, power reallocation, an in-progress scan, damaged component integrity, an installed policy, a selected target, and a deployed/tooled/grasping manipulator arm), an exact round trip at `int64` magnitudes a `double` cannot represent (tick fields are encoded as decimal strings rather than JSON numbers), that a restored contact is not reassessed on the next tick, and that an unsupported `save_version`, malformed/incomplete JSON, an out-of-range `generation`, internally-inconsistent snapshots, invalid energy/thermal parameters, and an unreachable manipulator pose all fail closed.

**Status: implemented and ctest-verified for the state that exists today.** The save layer now also has an explicit ordered migration framework: registered migrations must be deterministic contiguous `vN -> vN+1` transforms, duplicate/gapped/noncontiguous registrations fail closed, each transform must emit its declared target `save_version`, and the migration result records the exact ordered target-version chain. The production registry remains intentionally empty because `v1` is still the only real schema; tests use synthetic fixture migrations to prove the framework without inventing a `v2` campaign shape ahead of actual mechanics. **Still not done:** the top-level schema does not yet cover the many other categories `docs/SAVE_FORMAT.md` anticipates (lineages, infrastructure, civilizations, historical events, ...) because those systems do not exist in the simulation yet. This is parallel-safe deterministic data-model work per `PHASE2_VERTICAL_SLICE_PLAN.md`: it does not touch the collision/contact/damage behavior still awaiting local Product Reality evidence.

### Save/load Unreal UI wiring (issue #167 follow-up)

The previous pass left save/load engine-independent and untestable by an
actual player. This pass wires it to a real command surface:
`UProbeSimulationAdapter::CommandSaveGame()`/`CommandLoadGame()` write/read
a single `Saved/SaveGames/everward_save_v1.json` file through
`save_data.hpp`'s existing capture/serialize/restore functions (no new
save-data field or schema change); `F5`/`F6` are the new bindings (`F9` is
deliberately avoided -- see `PlaytestRecorderActor.cpp`'s existing PIE
wireframe-shortcut note); both commands report through the existing
`RecordCommandResult` global-feedback path; the `F1` controls reference
gained the two new rows. A rejected load (missing file, unsupported
`save_version`, malformed/inconsistent state) is fail-closed by
construction order: the new runtime/rig are fully built and validated
before anything currently live is replaced.

**Status: implemented, Product Reality pending.** No Unreal Editor/UBT
build was available in this sandbox to compile-verify
`ProbeSimulationAdapter.h`/`.cpp`, `EverwardPlayerController.h`/`.cpp`, or
`EverwardHUD.cpp`; the file-I/O follows the exact `FFileHelper`/`FPaths`/
`IFileManager` pattern already compiling in `PlaytestRecorderActor.cpp`,
and the command/binding/feedback wiring follows the exact patterns already
compiling elsewhere in the same files. See `PHASE2_SAVE_LOAD_UI_TEST.md`.
This closes the Unreal-side half of issue #167's persistence gap named in
`docs/INDUSTRY_REALITY_CHECK.md`'s P1 "prove save/load inside the first
vertical slice"; it does not itself advance any vertical-slice completion
gate.

### José Take the Wheel guidance law becomes engine-independent

`docs/JOSE_TAKE_THE_WHEEL.md`'s Phase-2 first playable autopilot landed
earlier (#207: destination locking from the existing target-selection
system, `Y` engage/cancel, progressive approach-speed shaping, arrival
stand-off, and manual-takeover release) but this status record never
caught up to that merge -- it is documented here retroactively. That
implementation put the actual guidance-law math (approach-speed clamping,
arrival-range detection, heading computation) directly in
`EverwardPlayerControllerAutopilot.cpp`, the one place in the Slice 6/7
automation stack where the navigation *decision* itself, not just its
Unreal wiring, was untestable without launching Unreal -- unlike
`target_selection.hpp`, `manipulator_reach.hpp`, `manipulator_move.hpp`, and
`manipulator_release.hpp`, which all keep their decision math pure and
ctest-covered behind the adapter boundary.

This pass closes exactly that gap, with no intended change to José's
player-facing behavior or tuning values:

- new engine-independent `jose_autopilot.hpp`: `jose_guidance_command()`
  reproduces the exact prior Unreal arithmetic (arrival-standoff/tolerance
  check, proportional approach-speed clamp between a minimum and cruise
  speed, direction toward the live destination) as a pure function, and
  `jose_guidance_command_for_body()` reuses `target_selection.hpp`'s
  existing `surface_range_to_body()` against the same registered
  `StaticSphereBody` list rather than inventing a second range formula,
  failing closed (`nullopt`) when the destination body is not registered;
- `UProbeSimulationAdapter::GetJoseGuidanceCommand()` (new
  `ProbeTargetSelectionBridge.cpp` method, alongside the existing
  `GetSelectedTargetStatus()`/`GetStaticBodyPositionMeters()`) reads Core's
  live pose/registered-body state, forwards the controller's existing
  `EditAnywhere` cruise-speed/arrival-standoff/arrival-tolerance/approach-gain
  tuning properties into the pure function, and maps the result onto a new
  Blueprint-visible `FEverwardJoseGuidanceCommand` (`Continue` /`Arrived` /
  `DestinationUnresolved` / `DestinationNotFound`);
- `EverwardPlayerControllerAutopilot.cpp`'s `AdvanceJoseTakeTheWheel()` no
  longer computes a heading, clamp, or arrival threshold itself; it now
  only reads the adapter's outcome and issues/cancels the resulting
  authoritative velocity command, exactly mirroring how the manipulator
  reach/grasp/move/release HUD code only ever interprets already-computed
  simulation results.

**Status: implemented and ctest-verified.** New `everward_jose_autopilot_tests`
(cruise-speed clamping at long range, proportional reduction inside the
clamp band, a floor at the minimum approach speed rather than stalling,
heading direction, arrival at/inside the standoff+tolerance boundary,
fail-closed `DestinationUnresolved` for a coincident probe/destination
without fabricating a heading, arrival taking priority over the coincidence
check, and `jose_guidance_command_for_body()` failing closed for an
unregistered destination and reusing `surface_range_to_body()` exactly).
All 27 `src/simulation` ctest suites pass; `tools/test_jose_autopilot_source_contract.py`
was updated to assert the guidance law lives in `jose_autopilot.hpp` (not
`FMath::Clamp` in Unreal C++) and that every existing `EditAnywhere` tuning
property still reaches it; all 154 `tools/test_phase2*.py` source-contract
tests pass. No Unreal Editor/UBT build was available in this sandbox to
compile-verify `ProbeSimulationAdapter.h`/`.cpp`,
`ProbeTargetSelectionBridge.cpp`, or `EverwardPlayerControllerAutopilot.cpp`;
the change follows the exact accessor/struct patterns already compiling
elsewhere in those files (`GetManipulatorReachStatus()`,
`FEverwardManipulatorReachStatus`). The next local Unreal Product Reality
pass should re-run `PLAYTESTING.md`'s existing José Take the Wheel
validation sequence to confirm cruise/approach/arrival/takeover behavior is
unchanged now that the decision is computed on the simulation side of the
adapter boundary.

### Planetary gravity and surface contact wired into the authoritative tick (Slice 9)

This status record had fallen behind actual `main`: an engine-independent
Slice 9 planetary-body math foundation (`planetary_body.hpp` -- gravitational
acceleration, altitude/local-surface-normal/local-horizon-frame, orbital
context, point-in-time and swept tunneling-safe surface-contact resolution,
plus `surface_descent_guidance.hpp`'s Slice 10 command-shaping helpers) had
already landed across several earlier PRs, each ctest-covered by its own
dedicated test file, but was never mentioned here and was not called from
`SimulationCore`, `ProbeRuntime`, `DamageAwareProbeRuntime`, or any Unreal
adapter file -- a standalone module exercised solely by its own unit tests.
This pass closes exactly that wiring gap for the Slice 9 half (gravity and
surface contact); Slice 10's descent-command shaping was wired in a later
pass, see "Controlled-descent command wiring (Slice 10)" below and
`PHASE2_VERTICAL_SLICE_PLAN.md`'s Slice 10 status.

- `SimulationCore` gains an optional registered `SphericalPlanetaryBody`
  (`set_planetary_body`/`clear_planetary_body`/`planetary_body()`), mirroring
  `add_static_sphere_body`'s registration idiom and validated the same
  fail-closed way (non-empty id, finite positive radius, finite
  center/velocity, finite non-negative gravitational parameter). With none
  registered -- every existing deep-space scenario -- the new
  `integrate_gravity()` step `advance_wall_ticks()` now runs immediately
  before position integration is exactly a no-op, so no prior test or
  gameplay behavior changed;
- with a body registered, `integrate_gravity()` applies
  `gravitational_acceleration()` to velocity each fixed tick (semi-implicit
  Euler, matching this class's existing accumulate-then-apply-once-per-step
  pattern) before `integrate_probe()` advances position;
- `ProbeRuntime::resolve_planetary_surface_contact()` runs alongside the
  existing static-body `resolve_static_contacts()` sweep each tick,
  reusing `resolve_swept_surface_contact()` so a fast approach cannot tunnel
  through the reference surface within one fixed step, and routes its
  resolution through the same authoritative `SimulationCore::resolve_contact()`
  mutation point static-body contact already uses (shared contact-history/
  event telemetry, no second contact-recording path). This deliberately
  treats the probe as a single point at zero clearance rather than sweeping
  the five-sample compound hull static-body contact uses -- an explicit,
  documented simplification (a planetary surface is enormous relative to the
  hull, unlike a nearby mineable target), not a silent one -- and does not
  yet compose with a static body registered in the same tick;
  `ProbeRuntime`/`DamageAwareProbeRuntime` forward the same three
  registration accessors rather than duplicating the state, matching the
  existing static-body/target-selection forwarding pattern;
- `save_data.hpp`'s `ProbeSaveData` gains an additive v1
  `planetary_body` field, absent-tolerant on read (a save captured before
  this field existed, or one that never registered a body, both restore to
  no registered body) exactly like `material_inventory_kg`'s precedent, so no
  save_version bump was needed.

New deterministic coverage: `simulation_core_tests.cpp` (no-registration is
byte-identical to prior behavior, fail-closed validation for each invalid
field, and a closed-form Newtonian point-mass check that a registered body's
gravity actually changes velocity by the expected amount and stops once
cleared); `software_policy_tests.cpp` (a fast radial descent that would
tunnel 50 m through the reference surface in one fixed step is instead
stopped exactly at the surface with inward velocity removed and contact
history recorded); `impact_damage_tests.cpp` (`DamageAwareProbeRuntime`
forwards registration rather than duplicating it); `save_data_tests.cpp`
(full round trip through a registered planetary body, and a legacy/absent
`planetary_body` key or an explicit null both restore to no registered
body). All 27 `src/simulation` ctest suites pass; `tools/check_foundation.py`,
`tools/validate_reference_assets.py`, and the full `tools/test_*.py` suite
(210 tests) pass unchanged, since this pass touches no Unreal or tooling
file.

**Status: implemented, Product Reality pending.** This is parallel-safe
deterministic simulation-core work behind the existing adapter boundary; it
does not depend on, and does not advance, the still-pending Slice 3/4
contact/damage Product Reality evidence, and it does not by itself complete
Slice 9 -- no Unreal scene, adapter telemetry/HUD, or local Product Reality
pass exists yet for planetary gravity or surface contact. See
`PHASE2_VERTICAL_SLICE_PLAN.md`'s updated Slice 9 status for what remains.

### Planetary surface contact sweeps the compound hull (Slice 9 follow-up)

The previous pass's own "explicitly not complete" note named this exact
gap: `resolve_planetary_surface_contact()` deliberately treated the probe as
a single point at zero clearance rather than sweeping the same five-sample
`ProbeCompoundCollisionEnvelope` `resolve_static_contacts()` already sweeps
against small registered bodies, so a wing-first or nose-first approach to a
planetary surface stopped at the wrong distance (or, for an off-axis
approach that only a wing sample would actually reach, might not stop at
all). This pass closes that gap by composing the same two already-existing
patterns rather than inventing new sweep math:

- `planetary_body.hpp` gains `sweep_compound_envelope_against_surface()`
  (finds the earliest of the five hull samples, rotated by the probe's
  current attitude via `compound_contact.hpp`'s existing
  `rotate_local_contact_offset`, to cross the reference sphere, mirroring
  `compound_contact.hpp`'s `sweep_compound_probe_against_body()` per-sample
  loop shape) and `resolve_compound_swept_surface_contact()` (places the
  winning sample just outside the surface, then subtracts its rotated local
  offset to recover the probe root, mirroring `resolve_compound_contact()`'s
  "resolve the winning sample, not the whole probe" pattern);
- an already-embedded-at-the-segment's-start sample only counts as a hit if
  the segment's *proposed end* is still under the combined radius too (the
  same check `resolve_surface_contact()`'s own overlap branch already makes
  for the point case) -- otherwise a sample that starts inside a huge
  reference sphere (e.g. the probe spawning at a registered body's center in
  a test) but integrates clear by the end of the tick is correctly left
  alone rather than snapped back to the surface;
- `ProbeRuntime::resolve_planetary_surface_contact()` now calls these
  instead of the single-point `resolve_swept_surface_contact()`, passing the
  same `state.compound_collision_envelope` and `state.attitude_degrees`
  `resolve_static_contacts()` already reads -- no second hull shape or
  attitude convention introduced.

This changes the exact stopping distance for every existing planetary-
contact scenario: for a purely vertical approach at x=y=0, the central hull
sample (local offset `{0,0,0}`, radius 1.60 m, the only sample with no
off-axis correction) is now the earliest to touch, so the probe root stops
100.0 + 1.60 = 101.6 m above a 100 m reference surface instead of exactly on
it -- the three existing `software_policy_tests.cpp` Slice 9 cases were
updated to this value (the composition semantics and the nearer/farther
static-body outcomes they were written to prove are otherwise unchanged).

**Status: implemented, Product Reality pending.** New deterministic
coverage in `planetary_body_tests.cpp`: a vertical descent caught by the
central sample; a lateral pass over a small body where only the port wing
sample (not the central hull) reaches the surface, including its tilted
(non-purely-radial) velocity resolution; and a pass that stays clear of
every sample reporting no contact at all. All 31 `src/simulation` ctest
suites pass (Debug and Release); the full `tools/test_phase2*.py` suite
(181 tests) passes unchanged, since this pass touches no Unreal or tooling
file. This still does not complete Slice 9 -- no Unreal scene, adapter
telemetry/HUD, or local Product Reality pass exists yet for planetary
surface contact.

### Controlled-descent command wiring (Slice 10)

`PHASE2_VERTICAL_SLICE_PLAN.md`'s Slice 10 status previously named this exact
gap: `surface_descent_guidance.hpp`'s altitude-tapered descent/tangential
velocity-command shaping landed as a standalone, ctest-covered module but no
authoritative command, adapter method, or player input ever called it. This
pass wires it in, following the same read-only-query pattern
`GetJoseGuidanceCommand()` already established for Slice 7 destination
navigation:

- new `controlled_descent_velocity_command()` in `surface_descent_guidance.hpp`
  reasons about `SimulationCore`'s *optional* registered planetary body
  directly (`std::optional<SphericalPlanetaryBody>`), failing closed to
  `std::nullopt` with none registered rather than requiring every caller to
  already have unwrapped it -- no change to the existing
  `constrain_surface_approach_velocity()` math it delegates to;
- new `UProbeSimulationAdapter::GetControlledDescentVelocityCommand()`
  (`BlueprintPure`, new `ProbeSurfaceDescentBridge.cpp`) reads `Core`'s live
  pose and registered planetary body plus the caller's tunable
  envelope/profile parameters and reports the constrained command, or
  `bHasResult=false` with none registered;
- new `UProbeSimulationAdapter::CommandSetControlledDescentVelocityMetersPerSecond()`
  computes the identical constrained command and applies it through the
  exact same `Core->set_velocity_mps()` mutation boundary
  `CommandSetVelocityMetersPerSecond()` already uses -- no second
  velocity-mutation path -- rejecting ("no planetary body registered")
  rather than silently falling back to an unconstrained raw velocity command
  when none is registered.

**Status: implemented, Product Reality pending.** New deterministic coverage
in `everward_surface_descent_guidance_tests` (fails closed with no
registered body; matches `constrain_surface_approach_velocity()` exactly
once one is registered); all 27 `src/simulation` ctest suites pass.
`tools/test_surface_descent_command_surface.py` (new) proves the wrapper is
ctest-covered and that the adapter query/command are actually wired to it
rather than merely declared. See `PHASE2_SURFACE_DESCENT_COMMAND_TEST.md`.
No Unreal Editor/UBT build was available in this sandbox to compile-verify
`ProbeSimulationAdapter.h`/the new `ProbeSurfaceDescentBridge.cpp`; the
change follows the exact `Core == nullptr` guard and
`RecordCommandResult`/try-catch-`std::exception` rejection pattern already
compiling in `ProbeTargetSelectionBridge.cpp`'s `GetJoseGuidanceCommand()`/
`CommandSetVelocityMetersPerSecond()`. This does not itself make controlled
descent reachable from ordinary play -- no key binding, HUD row, or
controller-side engage/cancel session state machine exists yet, and no
dedicated Unreal scene with a registered planetary body exists yet to
exercise it in PIE, mirroring how `GetJoseGuidanceCommand()` alone did not
make José reachable until a later pass added the controller loop. The next
local Unreal Product Reality pass should specifically confirm the project
still compiles under UBT before relying on this further.

### Sampleable object acquisition (Slice 12)

`PHASE2_VERTICAL_SLICE_PLAN.md`'s Slice 12 ("resource/sample loop") initial
scope named two items no prior pass implemented: "sampleable object/
material" and "manipulator/tool acquisition" of a sampled object, as opposed
to `mining.hpp`'s repeated-cycle tool-beam extraction from a deposit. This
pass adds exactly that minimum interaction:

- `StaticSphereBody` (`types.hpp`) gains `sample_mass_kg`: the mass a body
  contributes to authoritative storage if a manipulator arm collects it
  whole, in one action, rather than mining's repeated small cycles. Zero
  (default) means "not manipulator-collectible" -- every pre-existing
  reference/deposit body is unaffected;
- `ProbeRuntime::remove_static_sphere_body()` (forwarded through
  `DamageAwareProbeRuntime`) is the sole deregistration mutation point,
  mirroring `add_static_sphere_body()`'s sole registration boundary;
- new `manipulator_collection.hpp`: `attempt_collect_grasped_target()` fails
  closed (no mutation) whenever nothing is held, the held body is no longer
  registered, or it is not manipulator-collectible; only once eligible does
  it release the grasp and report what to credit. It deliberately does not
  itself deregister the body or credit storage -- `UProbeSimulationAdapter::CommandCollectGraspedTarget()`
  composes those two mutations after a successful gate, the same division of
  responsibility the "move" sub-slice already established between
  `grasped_target_position()` (a read) and `update_static_sphere_body_position()`
  (the runtime's own mutation);
- `X` (alongside `F`'s grasp/release) collects on whichever arm the
  manipulator HUD page currently has selected;
- the Phase-2 test environment gains a fourth registered body, `SAMPLE-001`
  (`phase2-test-target-004`), with a positive `sample_mass_kg` and its own
  `carbonaceous_chondrite_fragment` material identity, distinct from the
  mining deposit and the two plain reference bodies. Its mesh/label mirror
  the held body's live position while grasped and hide exactly once
  collected/deregistered, rather than leaving a ghost mesh behind.

**Status: implemented, Product Reality pending.** New
`everward_manipulator_collection_tests` coverage: nothing held, a
deregistered body, and a non-collectible body (`sample_mass_kg == 0`) all
fail closed without disturbing an existing grasp; a genuine sample succeeds,
releases the grasp, and reports the correct body/material/mass while leaving
the registered-body list itself untouched (the module's own contract); the
gate stays scoped to the queried arm; and the runtime overload matches the
free function. `save_data_tests.cpp` gained `sample_mass_kg` round-trip and
legacy-inference coverage (absent field reads back as `0.0`). All 30
`src/simulation` ctest suites pass. New `tools/test_phase2_manipulator_collection_surface.py`
proves the math is engine-independent and fails closed, that the collection
module performs neither the registry removal nor the storage credit itself,
and that the adapter/controller/HUD/environment wiring is actually present;
the pre-existing `tools/test_phase2_target_selection_surface.py` registered-
body count assertion was updated from 3 to 4 to match the new body. All 181
`tools/test_phase2*.py` source-contract tests pass, and the full canonical
preflight (`python3 tools/quality_preflight.py --full`) passes GREEN at this
exact head. No Unreal Editor/UBT build was available in this sandbox to
compile-verify `ProbeSimulationAdapter.h`/`.cpp`,
`EverwardPlayerController.h`/`.cpp`, `EverwardHUD.cpp`, or
`EverwardPhase2TestEnvironment.h`/`.cpp`; each change follows an exact
pattern that already compiles in the same file (`CommandReleaseGraspedTarget`'s
structure, `ToggleManipulatorGrasp`'s arm-resolution, `RefreshScanTargetPosition`'s
fail-closed position mirroring, and the existing `add_static_sphere_body`
aggregate-init calls). See `PHASE2_MANIPULATOR_COLLECTION_TEST.md`. This does
not by itself close Slice 12: material-specific consume/use still does not
exist (repair/Fix_It continues to draw generically from storage), and only
one sampleable body exists in the test scene.

### A second sampleable body with a distinct material identity (Slice 12 follow-up)

`PHASE2_VERTICAL_SLICE_PLAN.md`'s Slice 12 status and
`PHASE2_MANIPULATOR_COLLECTION_TEST.md`'s "explicitly not complete" list both
named the same remaining gap: "only one sampleable body exists in the test
scene; a richer variety of sample types/materials is future scope." This
pass closes exactly that, adding no new mechanic:

- `EverwardPhase2TestEnvironment.h` gains `SampleTarget2Id`
  (`phase2-test-target-005`) and its own center/radius/mass constants,
  distinct from `SampleTargetId`'s `phase2-test-target-004`;
- `ProbeSimulationAdapter.cpp` registers it via the same
  `Core->add_static_sphere_body()` call `SampleTargetId` already uses, with
  its own `nickel_iron_meteorite_fragment` material identity (distinct from
  `SAMPLE-001`'s `carbonaceous_chondrite_fragment`) and positive
  `sample_mass_kg`;
- `EverwardPhase2TestEnvironment` gains dedicated `SampleTarget2Mesh`/
  `SampleTarget2Label`/`SampleTarget2DynamicMaterial`/
  `bSampleTarget2Collected` fields and a `RefreshSampleTarget2()` method,
  each mirroring the corresponding `SampleTarget*` field/method exactly
  (fail-closed position mirroring while registered, hide mesh/label exactly
  once collected/deregistered) rather than refactoring the already-working
  single-sample path into a shared array;
- a bright, high-metallic nickel-iron tint (vs. `SAMPLE-001`'s dark
  carbonaceous tint) keeps the two visually distinct.

`manipulator_collection.hpp`'s `attempt_collect_grasped_target()`,
`UProbeSimulationAdapter::CommandCollectGraspedTarget()`, the player
controller's collect binding, and target selection/cycling are all already
generic over whichever registered body is grasped/selected -- none of them
needed a change for a second collectible body to work.

**Status: implemented, Product Reality pending.** New
`tools/test_phase2_manipulator_collection_surface.py` coverage
(`test_environment_registers_a_second_manipulator_collectible_sample_body`,
`test_environment_hides_the_second_sample_once_actually_collected`) proves
the registration and hide-on-collection source contract the same way the
first sample body's tests do; `tools/test_phase2_target_selection_surface.py`'s
registered-body count assertion was updated from 4 to 5. No `src/simulation`
code changed (only the Unreal-side test environment and adapter
registration), but the full canonical preflight
(`python3 tools/quality_preflight.py --full`) was re-run at this exact head
as a regression check anyway: all 32 `src/simulation` ctest suites and all
185 `tools/test_phase2*.py`-matching source-contract tests pass. No Unreal
Editor/UBT build was available in this sandbox to compile-verify the changed
files; each addition follows the exact pattern that already compiles for
`SampleTargetId`/`SampleTargetMesh`/`RefreshSampleTarget()` in the same
files. The next local Unreal Product Reality pass should confirm the project
still compiles and that `SAMPLE-002` behaves identically to `SAMPLE-001`
(visible, selectable, graspable, collectible into a distinct `INVENTORY`
entry) per `PHASE2_MANIPULATOR_COLLECTION_TEST.md`'s updated local
acceptance section.

### Input remapping/accessibility binding foundation (issue #165)

`docs/PHASE2_INPUT_REMAP_ACCESSIBILITY_ARCHITECTURE.md` (PR #267) defined the
device-input -> Enhanced Input -> semantic action -> authoritative command
boundary but was scope/design only (177 lines, one doc file, no code). Its
own review left two open findings, and PR #267 merged with both still
unresolved: the migration inventory was too narrow (it missed production
input consumers outside the main player controller), and this file never
registered the new architecture, risking duplicate future work. This pass
closes both gaps and lands migration-sequence steps 1 and 5 (of the doc's
eight-step sequence) as an engine-independent foundation, following the
same "math/logic foundation first, Unreal wiring later" pattern
`fix_it.hpp`/`target_cycle_runtime.hpp`/`surface_descent_guidance.hpp` each
used before their own later Unreal wiring passes:

- new `src/simulation/include/everward/simulation/input_binding.hpp`
  defines a 46-entry `SemanticAction` catalog with `MappingContext`
  (Gameplay/Manipulator/UI/Development) assignment per the doc's own named
  categories, derived from a fresh audit of every `EKeys::`/`BindKey` call
  in `unreal/Source/Everward` -- including the two production consumers
  PR #267's review found missing from the first inventory attempt
  (`EverwardProbePawn.cpp`'s `R` camera-aligned-righting binding and
  `PlaytestRecorderActor.cpp`'s `F12` development-only playtest marker),
  alongside the already-known `EverwardPlayerController.cpp`/
  `EverwardPlayerControllerInteractionTick.cpp` bindings;
- `BindingPreferences` is a versioned (`kBindingPreferencesSchemaVersion`,
  independent of `docs/SAVE_FORMAT.md`'s save schema per the doc's explicit
  requirement), player-mappable binding set with context-scoped conflict
  detection (`find_conflicts`), a fail-closed `rebind()` that refuses to
  create an ambiguous dispatch, `clear_binding()` that refuses to empty an
  `essential_navigation` action's last binding (the doc's "do not silently
  delete a binding required to reach the remapping UI" rule), and
  `restore_defaults()`/`restore_all_defaults()`;
- `to_json()`/`from_json()` (reusing `json_value.hpp`, the existing
  `save_data.hpp`-established dependency-free JSON type) round-trip every
  binding; `load_or_default()` is the doc's actual "fail closed on
  malformed or obsolete preference data by falling back to known defaults"
  boundary -- unlike gameplay save data, which fails loudly, a corrupted or
  obsolete preferences file silently reverts to the shipped default
  bindings rather than blocking play. A file that omits any action the
  current schema version knows about (for example one written before a
  later action was added) is treated the same as malformed/obsolete rather
  than silently leaving that action unbound.
- `SpaceBar` and the tractor field's press/release pair are each modeled as
  exactly one semantic action (`StopPropulsion`,
  `ToggleTractorFieldCoupling`) rather than several, matching the doc's
  "rebinding must never change action semantics" rule: in the live
  controller these already coordinate multiple authoritative side effects
  (cancelling José/controlled-descent/controlled-hover/mining-auto-approach,
  or coupling-on-press/decoupling-on-release) from one physical input, and a
  single semantic action keeps all of them moving together under rebinding.

This does not touch any Unreal source file or change any default binding,
key, or presentation behavior -- no Unreal Editor/UBT build was needed or
attempted. Steps 2-4 and 6-8 (Enhanced Input assets, controller defaults, a
live remapping UI, and the Product Reality acceptance pass) remain later,
separately reviewable slices per the doc's own "do not combine a broad
control rewrite... into one PR" rule; this is groundwork for them, not a
claim that remapping/controller/accessibility support exists in the actual
game yet.

**Status: engine-independent foundation only, no Unreal wiring.** New
`src/simulation/tests/input_binding_tests.cpp` (25 cases) covers catalog
completeness, stable wire-identifier round-tripping, default-binding
conflict-freedom, multi-binding dispatch to one semantic action (`W`/`Up`
both resolve to `IncreaseForwardVelocity`), context-scoped resolution,
conflict detection and refusal, essential-navigation clear refusal,
restore-defaults, JSON round-trip, and `load_or_default`'s fail-closed
fallback on malformed data, an unsupported schema version, and a file
missing a known action. Full canonical preflight
(`python3 tools/quality_preflight.py --full`) passes at this exact head: all
33 `src/simulation` ctest suites (32 prior plus the new
`everward_input_binding_tests`) and every `tools`/`prototypes` Python suite
are green.

## Current authoritative foundation

Everward continues to preserve:

- engine-independent C++20 simulation under `src/simulation/`;
- deterministic fixed-step simulation time;
- canonical EV-0001 identity, generation, mass, motion, power, thermal, storage, capability, component-integrity, and subsystem state;
- scan lifecycle and power-budget validation;
- energy/thermal lockouts and recovery hooks;
- Generation-1 software-policy evaluation;
- manual and automated actions converging on authoritative mechanics;
- capability-driven Unreal HUD/control shell and `UProbeSimulationAdapter` boundary;
- deterministic physical-body/contact records;
- component-specific impact/damage foundation;
- first simulation-authoritative `Fix_It` kernel over component integrity: canonical program identity/directive, survival-first staged repair planning, material/energy/time estimates, transactional repair execution, and explicit Replacement -> Upgrade -> Redesign -> Evolution eligibility gates; the integration includes Generation-1 subsystem replacement recipes plus a fabrication/install executor that consumes authoritative stored material and energy over fabrication time while keeping the old component mechanically authoritative until installation completes (Upgrade/Redesign execution, successor/lineage, and consciousness-transfer execution remain downstream);
- Prime A tube-body silhouette with functional materials and a rescaled collision envelope (Slice 5);
- adjacent-generation evolution foundation;
- evolving machine sensorium/audio progression foundation;
- physical target selection, nearest→farthest cycling, range/closing-speed telemetry, and a mesh-retint visual selection indicator, wired into `ProbeRuntime`/`DamageAwareProbeRuntime`, the adapter, and a minimal HUD/input/presentation surface, now over three registered physical bodies at different ranges so cycling's wraparound is actually visible (Slice 7 foundation plus Slice 8 partial; implemented, Product Reality pending);
- manipulator arm deploy/stow/joint/tool foundation, joint articulation input and a dedicated manipulator HUD page, visible shoulder/arm/tool-head geometry, and arm/body + arm/environment collision guards (Slice 6; implemented, Product Reality pending);
- manipulator reach telemetry connecting target selection to the arms: whether the currently selected arm's wrist is within a fixed reach envelope of the selected target's surface, reported on the existing manipulator HUD page (Slice 7 "align a manipulator"; implemented, Product Reality pending);
- manipulator grasp: an arm within reach of the selected target can grasp/release it (`F`), gated by the exact same reach result and rejecting stow while still holding something (Slice 7 "grasp or dock with a simple object"; implemented, Product Reality pending; no `move` mechanics yet);
- manipulator move: a currently grasped target's registered position now follows the holding arm's wrist every fixed step through a single authoritative mutation point (`update_static_sphere_body_position()`), with the Unreal-side scan-target mesh/label mirroring that same position each tick (Slice 7 "move"; implemented, Product Reality pending);
- manipulator release-with-consequence: releasing (`F`) now fails closed instead of embedding the held body in the probe's own hull or any other currently registered physical body, gated by the same five-sphere `ProbeCompoundCollisionEnvelope` the arm/hull and swept-contact guards already use plus a matching sphere-overlap test against the registered-body list (Slice 7 "release"; implemented, Product Reality pending; any place/hand-off-into-storage mechanic or released-object velocity/momentum still has no consequence);
- mining reads a carried target's live registered position rather than its spawn-time position, so a `SCAN-001` grasped and moved by a manipulator arm is mined (or correctly rejected as out of reach) at its actual current location instead of a stale one (Slice 7 follow-up; implemented, Product Reality pending);
- per-material storage identity: `storage_used_kg` now has an authoritative `material_inventory_kg` breakdown by `material_id`, credited by mining and depleted deterministically by generic consumption, with save/load round-tripping it as an additive v1 field, and now surfaced read-only through `UProbeSimulationAdapter::GetStoredMaterialInventory()` and an `INVENTORY` telemetry-panel row below `KNOWLEDGE` (Slice 12 foundation; implemented, Product Reality pending; no dedicated inventory HUD page yet — see "Material inventory HUD readout" above and `PHASE2_MATERIAL_INVENTORY_TEST.md`); `consume_stored_material_kg()` still depletes in the same deterministic ascending-`material_id` order rather than Fix_It choosing a preferred material, but now reports back which material_id(s) it actually drew from, surfaced through `FixItExecutionStatus::material_consumed_breakdown_kg` and the Fix_It completion status/playtest events (see "Fix_It reports which stored material it consumed" above);
- José Take the Wheel Phase-2 autopilot: destination-locking onto the existing target-selection system, `Y` engage/cancel, progressive approach-speed shaping toward a configurable cruise speed, arrival at a fixed surface stand-off, and immediate manual-translation/`SPACE` takeover, with the underlying guidance-law decision now engine-independent and ctest-covered (`jose_autopilot.hpp`) behind `UProbeSimulationAdapter::GetJoseGuidanceCommand()` rather than computed in Unreal C++ (implemented, Product Reality pending; no orbital/obstacle-avoidance/route-planning navigation yet — see `docs/JOSE_TAKE_THE_WHEEL.md`);
- canonical Prime Probe A / Scientific Explorer reference package with provenance validation;
- deterministic, versioned (`save_version`) save/load for the canonical probe's full physical/energy/thermal/storage/scan/power state, component integrity, registered targets, installed software policy, target selection, and manipulator arm state, round-tripped through human-inspectable JSON (`save_data.hpp`; engine-independent, ctest-verified), now wired to an actual player-facing `F5`/`F6` save/load command over a single `Saved/SaveGames/everward_save_v1.json` file (fail-closed on a rejected load; implemented, Product Reality pending — see "Save/load Unreal UI wiring" above); the schema already supports a multi-probe campaign (`SaveGameV1.probes`, unique/non-empty `probe_id` enforced) and an ordered vN -> vN+1 migration framework (registry now non-empty: see the generated-regions v1 -> v2 bullet below), and, additively, a top-level `lineages` list persisting `probe_lineage.hpp`'s data-only `probe_id`/`lineage_id`/`parent_probe_id`/`generation` records, fail-closed validated against this same save's persisted probe IDs (see `docs/SAVE_FORMAT.md`) — no authoritative successor/generation-change mechanic exists yet to ever populate more than a single root lineage record, so this is schema-only persistence, not Slice-advancing gameplay;
- Slice 9 planetary gravity and swept surface-contact: an optional registered spherical planetary body now actually affects the authoritative tick (gravitational acceleration each fixed step, tunneling-safe surface contact resolved through the same mutation point static-body contact uses), strictly opt-in so every existing deep-space scenario is unaffected, round-tripped through save/load as an additive v1 field (implemented, Product Reality pending; probe still treated as a point rather than the compound hull against the surface, and no Unreal scene/telemetry exists — see "Planetary gravity and surface contact wired into the authoritative tick" above). A follow-on pass proved, rather than merely documented, that a registered planetary body and static bodies compose correctly within the same tick: both sweeps share the same true pre-tick start position and a static-body contact's resolved probe root always lands exactly on the original straight-line segment, so the planetary sweep still catches and wins any true remaining crossing even after a static-body contact has already moved the probe (see the three new "Slice 9 composition" cases in `software_policy_tests.cpp`). That same pass surfaced and fixed a real correctness bug the new coverage exposed (flagged by automated PR review, not self-discovered): the planetary sweep was reading the probe's *current* velocity after `resolve_static_contacts` had already zeroed/deflected it against a body that turned out not to be the true earliest contact, so `last_contact_normal_speed_mps` — the figure `DamageAwareProbeRuntime` derives impact kinetic energy from — could read near-zero for a genuine high-speed planetary impact. `advance_wall_ticks()` now captures the probe's velocity immediately after this tick's integration (reflecting gravity/thrust, but before either contact resolution can touch it) and passes it into `resolve_planetary_surface_contact` for exactly this case, so a composed planetary impact still reports its true speed.
- Slice 10 controlled-descent command wiring: `controlled_descent_velocity_command()` fails closed to no result with no registered planetary body and otherwise constrains a requested velocity to the registered body's `ControlledDescentEnvelope`, exposed through `UProbeSimulationAdapter::GetControlledDescentVelocityCommand()` (read-only query) and `CommandSetControlledDescentVelocityMetersPerSecond()` (applies through the existing `set_velocity_mps()` boundary), mirroring the José-autopilot read-only-query pattern; a follow-on pass (#226) added the player-facing `C` engage/cancel loop, HUD readout, and José/mining-auto-approach exclusivity, so this is now reachable from ordinary play (implemented, Product Reality pending; no Unreal scene with a registered planetary body exists yet to exercise it in PIE — see "Controlled-descent command wiring (Slice 10)" above and `PHASE2_SURFACE_DESCENT_COMMAND_TEST.md`).
- Slice 10 surface hover command wiring and player loop: `controlled_hover_velocity_command()` is exposed through `UProbeSimulationAdapter::GetControlledHoverVelocityCommand()` (read-only query) and `CommandSetControlledHoverVelocityMetersPerSecond()` (applies through the same `set_velocity_mps()` boundary), reusing the existing `FEverwardControlledDescentCommand` result struct and the exact descent-command wiring shape; a follow-on pass added the player-facing `V` engage/cancel loop, HUD readout, and four-way exclusivity with José/controlled descent/mining auto-approach, so this is now reachable from ordinary play (implemented, Product Reality pending; no Unreal scene with a registered planetary body exists yet to exercise it in PIE — see "Surface hover command wiring" and "Surface hover engage/cancel loop (Slice 10)" below). A post-merge correctness pass (issue #235) fixed two Codex review findings: translation trim no longer disengages hover (#236, merged), and the altitude correction is now re-applied once per elapsed authoritative fixed step from inside `UProbeSimulationAdapter::TickComponent()`'s own accumulator loop via `AdvanceControlledHoverGovernorFixedStep()` rather than once per render frame from the player controller's `Tick()`, so its cadence tracks the deterministic tick sequence instead of frame rate (see `PHASE2_SURFACE_HOVER_COMMAND_TEST.md` and the `controlled-hover-render-cadence-dependent-correction` regression-memory entry). A follow-on pass (issue #239) closed the residual gap that entry named: controlled descent's velocity cap and José's guidance/arrival decision are now re-evaluated the same way, from `AdvanceControlledDescentGovernorFixedStep()`/`AdvanceJoseAutopilotGovernorFixedStep()` inside the same fixed-step loop, rather than once per render frame from `AEverwardPlayerController::Tick()` (see the `controlled-descent-jose-render-cadence-dependent-correction` regression-memory entry); no player-facing behavior, tuning value, or message text changed.
- Slice 11 science-knowledge foundation: `science_knowledge.hpp`'s `TargetKnowledgeState`/`apply_observation()` are now wired into `SimulationCore::integrate_scan()`'s existing per-tick scan progress, persisted as an additive `target_knowledge` save field, and surfaced read-only through `UProbeSimulationAdapter::GetSelectedTargetKnowledgeStatus()` and a new telemetry-panel `KNOWLEDGE` row for whichever target is currently selected (implemented, Product Reality pending; see "Science knowledge foundation wired into the scan lifecycle (Slice 11)" above and `PHASE2_SCIENCE_KNOWLEDGE_TEST.md`). A follow-on pass closed the classification/composition-estimate gap this bullet previously named: a registered `StaticSphereBody`'s optional ground-truth `material_id` (only `SCAN-001` has one today, matching mining's own material) is revealed through `ProbeRuntime::reveal_full_confidence_target_classifications()`/`SimulationCore::set_target_classification()` once a scan's confidence reaches full, surfaced as `KNOWLEDGE  CHARACTERIZED // <material_id>` (implemented, Product Reality pending; no passive-observation trigger or composition *estimation* with uncertainty yet — see "Target composition/classification reveal (Slice 11 follow-up)" above). A further follow-on pass closed the "persistent discoveries" gap: `UProbeSimulationAdapter::GetDiscoveredTargets()` surfaces every target `target_knowledge` has ever accumulated evidence for -- not only whichever target `KNOWLEDGE` currently has selected -- as a new `DISCOVERIES` telemetry row below `INVENTORY`, so a discovery stays reviewable after deselecting the target or after its registered body is later mined out/collected (implemented, Product Reality pending; still read-only telemetry, not a codex UI or a decision-enabling gameplay consequence — see "Persistent discoveries catalogue (Slice 11 follow-up)" above). A further follow-on pass closed the "passive-observation trigger" gap: `ProbeRuntime::observe_passive_targets()` now calls the already-existing `record_passive_observation()` boundary for every registered body within sensor range whenever sensors are powered, at a far slower confidence rate than an active scan, with no active-scan double-crediting (implemented, Product Reality pending; composition *estimation* with uncertainty and a decision-enabling discoveries UI remain the two open gaps — see "Passive-observation trigger (Slice 11 follow-up)" above). A further follow-on pass closed the composition-estimation gap at the engine-independent layer: `ProbeRuntime::composition_estimate_for_target()` (forwarded by `DamageAwareProbeRuntime`) wires the previously-standalone `composition_estimate.hpp` (#319) into the existing scan/classification state, reporting a confidence-scaled `CompositionEstimate` for a registered body's known material -- fraction/confidence equal to the scan's own accumulated `TargetKnowledgeState::confidence`, uncertainty equal to its complement -- well before `reveal_full_confidence_target_classifications()` reveals the deterministic classification outright at confidence 1.0, and failing closed to `std::nullopt` for a never-observed target, a plain reference body with no known `material_id`, or an unregistered id (implemented, Product Reality pending; no adapter/HUD surface exists yet, so a decision-enabling discoveries UI remains the one open gap — see the new coverage in `software_policy_tests.cpp` and `docs/PHASE2_VERTICAL_SLICE_PLAN.md`'s Slice 11 section).
- Generated-world persistence (issue #270, the decomposed generated-world remainder of #167): `generated_region.hpp` (new) implements `docs/SAVE_FORMAT.md`'s `LoadedRegion = Generate(seed, coordinate, algorithm_version) + PersistedObservations + PersistedModifications` rule for `generation_algorithm_version` 1 -- `generate_region_baseline` is `Generate(...)` (a deterministic, portable splitmix64-seeded minor-body generator reusing the existing `StaticSphereBody` type), `GeneratedRegionRecord` is the persisted per-region observation (reusing `science_knowledge.hpp`'s `TargetKnowledgeState`, keyed by generated `body_id`) / modification (`removed` or a reduced `remaining_sample_mass_kg`) delta, and `reconstruct_region_entities` recombines them; `validate_generated_regions` fails closed on a `region_id` inconsistent with its own coordinate, a duplicate region, or an observation/modification naming a body no generator run would ever produce. Wired into `SaveGameV1` as a new top-level `generated_regions` field and bumped `kSaveFormatVersion` from 1 to 2 -- the first real (non-empty) use of the pre-existing migration framework, via a new `migrate_v1_generated_regions_to_v2` step and fixture coverage proving a genuine pre-#270 legacy save migrates cleanly. This is, like `lineages`, a data-only persistence contract ahead of the mechanic: no gameplay/UI/Unreal system yet creates, explores, or presents a generated region, so Unreal Product Reality is correctly not a gate for this slice (engine-independent `src/simulation/` change only, full local `ctest` plus `tools/quality_preflight.py --full` both green). Remaining scope is a live region/exploration mechanic and its Unreal presentation, which this slice deliberately does not invent (implemented, no gameplay wiring yet).

## Historical Unreal baseline — former local UE 5.8 Product Reality pass (superseded)

Use the exact passed build and validate the accumulated Phase-2 chain in order:

Before the accumulated mechanics sequence, run
`PHASE2_HUD_LEGIBILITY_AND_CONTROLS_TEST.md`. If ordinary telemetry or the F1
reference is still unreadable, clipped, or overlapping, stop and repair the
HUD before attempting later mining/contact acceptance.

1. confirm EV-0001 reads as one continuous tube-bodied Prime A probe from front, side, rear, and top, with both radiator wings, rear propulsion, and forward sensor obvious at a glance;
2. confirm both manipulator arms' shoulder/upper-arm/elbow/forearm/wrist/tool-head geometry is visible under/alongside the body even while stowed, not represented by HUD state alone;
3. yaw, pitch, and roll both directions; confirm visible probe orientation changes correctly;
4. put EV-0001 into an awkward attitude, orbit the camera, press `R`, and verify the stepped camera-aligned righting aid is understandable and still simulation-authoritative;
5. translate after attitude changes and verify motion is probe-relative; confirm Space still performs an absolute full stop;
6. verify all subsystem rows show live watts, state, and reason text;
7. start a scan with Sensors at 50 W, reduce below minimum, and verify authoritative abort + visible lock/rejection reason;
8. restore Sensors and verify scanning returns;
9. install Basic Survival and verify a deterministic visible automation cause/effect event without fabricated discoveries;
10. approach the registered physical target at low speed and verify solid contact rather than ghosting through it, and that the narrower five-sample compound envelope reads as shape-matched rather than the previously known oversized-sphere stand-off;
11. repeat with a glancing approach and verify tangential motion is preserved plausibly;
12. create a damaging impact and verify impact severity, affected component, integrity change, and resulting subsystem consequences agree;
13. verify no stale policy action executes after Computation is destroyed and no operational/integrity state contradiction appears;
14. deploy an arm, open the manipulator page (`M`), and verify each joint's commanded target can be selected (`4`/`5`/`6`) and nudged (`,`/`.`) independently, with the current angle visibly slewing toward the commanded target rather than snapping, the visible upper-arm/forearm geometry moving in sync with that readout rather than only the HUD numbers changing, and joint commands rejected while the arm is not deployed;
15. deploy an arm, fold the shoulder toward its limit and confirm the arm visibly stops short of passing through the probe's own hull rather than clipping through it; then approach the registered physical scan target with an arm deployed and command a joint pose that would sweep the arm into it, and confirm that motion also stops short instead of clipping into the target;
16. press `T` within 500 m of the registered physical target and verify the telemetry panel's `TARGET` row shows its id, surface range, and closing speed that track live as you approach/retreat, that the row's label reads `CLOSING`/`OPENING`/`HOLDING RANGE` correctly rather than always `CLOSING` (including with a negative rate while receding), and that the target's own mesh visibly retints to its selected highlight color at the same moment (and reverts the moment selection clears), then press `T` again out of range and verify a clear rejection rather than a stale reading or stale highlight (`PHASE2_TARGET_SELECTION_TEST.md`, `PHASE2_TARGET_VISUAL_INDICATOR_TEST.md`);
17. with the target still selected, press `T` repeatedly and confirm selection advances nearest→farthest across all three registered bodies (`SCAN-001` -> `REF-002` -> `REF-003`), each retinting on selection and reverting when it loses selection, then wraps back to `SCAN-001` on a fourth press (`PHASE2_TARGET_CYCLING_TEST.md`);
18. with a target still selected, open the manipulator page (`M`) and confirm a `REACH` row appears for the currently selected arm, reading "ARM NOT DEPLOYED" while stowed and switching to a live "IN REACH" / "OUT OF REACH // remaining distance" reading once deployed that tracks smoothly as the probe approaches/retreats and updates correctly after `N` switches the selected arm (`PHASE2_MANIPULATOR_REACH_TELEMETRY_TEST.md`);
19. record visual overlap, clipping, unreadable telemetry, implausible contact, damage mismatch, or control confusion as Product Reality evidence;
20. repeat the embodiment/HUD/control/clunkiness/movement/automation/desire-to-continue ratings against the first-run baseline;
21. with the arm out of reach of the selected target, press `F` and confirm the grasp is rejected; approach until the REACH row reads "IN REACH", press `F`, and confirm the arm's status line (both the manipulator page and the always-visible telemetry panel) now reads `// HOLDING <target id>`; attempt to stow that arm and confirm it is rejected; press `F` again to release, confirm `HOLDING` disappears, and confirm the arm now stows normally (`PHASE2_MANIPULATOR_GRASP_TEST.md`);
22. while an arm is still holding the target, translate the probe and separately nudge the holding arm's joints (`,`/`.`) and confirm the `SCAN-001` mesh and its label visibly follow both the probe's motion and the arm's articulation rather than staying at their original position, that the `TARGET`/`REACH` rows keep reading correctly against the now-moved body, and that releasing (`F`) leaves the mesh at its current position rather than snapping back (`PHASE2_MANIPULATOR_MOVE_TEST.md`);
23. immediately after grasping `SCAN-001`, press `F` to release without articulating the arm and confirm it is rejected (`HOLDING` stays, global feedback reports the target would collide with the probe hull); articulate the holding arm's shoulder/elbow outward and away from the hull, release again, and confirm it now succeeds; re-grasp, move back near the hull boundary, and confirm the accept/reject boundary tracks the mesh's visible position rather than flickering or lagging; with a second registered reference target present, articulate the holding arm so the held target overlaps that other body and confirm release is rejected the same way, then move clear and confirm it succeeds (`PHASE2_MANIPULATOR_RELEASE_TEST.md`);
24. grasp `SCAN-001` and articulate the holding arm to carry it a few meters from its original spawn point; confirm a mining attempt (`G`) now reasons about the tool's distance to the *carried* position -- e.g. positioning near the original spawn point rejects mining as out of reach even though that is where the deposit used to be, and positioning near the carried location instead allows mining to succeed there (`PHASE2_SCAN_TO_MINING_TEST.md`'s "Mining tracks a carried target's live position" section);
25. change position/attitude/power allocation and manipulator state away from defaults, press `F5`, then continue playing so state changes further, then press `F6` and confirm the probe visibly snaps back to the saved state with a "probe state loaded" banner; delete/rename the save file and press `F6` again to confirm a clear "no save file found" rejection rather than a crash (`PHASE2_SAVE_LOAD_UI_TEST.md`).
26. with no target selected, confirm the telemetry panel's `KNOWLEDGE` row reads "NO TARGET SELECTED" and the panel's background still fully contains every row with no clipping; press `T` and confirm it switches to "NOT YET OBSERVED"; start a scan and confirm it climbs live to "OBSERVED // *X*% CONFIDENCE"; cancel the scan partway through and confirm the confidence is retained rather than resetting, then restart and confirm it continues climbing; deselect and reselect the target and confirm the accumulated confidence is still reported rather than a fresh "NOT YET OBSERVED" prompt; continue scanning `SCAN-001` to 100% confidence and confirm the row switches to "CHARACTERIZED // iron_bearing_silicate_regolith" and stays that way afterward, then cycle (`T`) to a plain reference target, scan it to 100% confidence too, and confirm it stays "OBSERVED // 100% CONFIDENCE" rather than ever characterizing (`PHASE2_SCIENCE_KNOWLEDGE_TEST.md`).
27. confirm the telemetry panel's new `INVENTORY` row (directly below `KNOWLEDGE`) reads "EMPTY" before anything has been mined and the panel background still fully contains every row with no clipping; mine the registered physical target (`G`) until at least one extraction cycle completes, and confirm the row switches to a live reading of the mined material's id and kilograms that agrees with the mining status widget's recovered mass and the `STORAGE` row's aggregate kilograms (`PHASE2_MATERIAL_INVENTORY_TEST.md`).
28. with `SCAN-001` already characterized and a reference target already scanned to 100% confidence (from step 26), confirm the telemetry panel's new `DISCOVERIES` row (directly below `INVENTORY`) lists both entries and the panel background still fully contains every row down through `DISCOVERIES` with no clipping or overlap against the manipulator page drawn above it; deselect every target (retreat past selection range) and confirm the row still reports both entries rather than clearing, unlike `KNOWLEDGE` above (`PHASE2_SCIENCE_KNOWLEDGE_TEST.md`'s updated local acceptance step 10).

A failure in orientation/control or physical contact outranks later roadmap work. A damage-layer failure blocks Slice 4 completion. Portable CI is not a substitute for this test.

## Historical Unreal baseline — former authorized next development (superseded)

Priority order:

1. complete the accumulated local Phase-2 Product Reality pass above;
2. repair any failed orientation, subsystem, contact, or damage behavior before building on it;
3. **Slice 6 — articulated manipulator arms**: mechanics, joint-articulation HUD, visible geometry, and arm/body + arm/environment collision are all now implemented (every arm mesh still has `ECollisionEnabled::NoCollision`, but a self- or environment-intersecting pose is unreachable in the authoritative `ManipulatorRig` regardless) — Slice 6 is not complete until the local Product Reality pass above is recorded across its three test scripts plus the new collision behavior (step 15);
4. **Slice 7 — object selection and physical interaction**: nearest-target selection, range/closing-speed telemetry, nearest→farthest target cycling, a visual selection indicator on the target's own mesh, manipulator reach telemetry ("align a manipulator"), manipulator grasp/release ("grasp or dock with a simple object"), manipulator move (a held target's registered position and its Unreal-side mesh/label now follow the holding arm's wrist), release-with-consequence (releasing now fails closed rather than embedding the held body in the probe's own hull or any other registered body), and approach-motion labeling (the `TARGET` row now reads `CLOSING`/`OPENING`/`HOLDING RANGE` instead of always `CLOSING`) are implemented (Product Reality pending, step 16/17/18/21/22/23/new-4-6 below); approach itself remains existing manual translation — no assisted-approach or auto-braking mechanic exists, and the slice's completion gate remains the accumulated local Product Reality pass above, not the presence of this code;
5. **Slice 11 — science as gameplay**: the foundation module is now wired into the scan lifecycle (per-tick knowledge accumulation, additive save persistence, and a read-only `KNOWLEDGE` telemetry row), and follow-on passes reveal a registered target's known composition once a scan reaches full confidence, surface a persistent `DISCOVERIES` catalogue, give passive observation an actual trigger, and provide an active-scan-gated confidence/uncertainty composition estimate before full characterization (Product Reality pending, step 26 above); richer multi-material/incorrect-reading estimation and a decision-enabling discoveries UI remain later work;
6. keep later planetary/resource/fabrication/repair slices aligned with the canonical damaged-awakening sequence.

While local Product Reality is unavailable, only work that satisfies the explicit parallel-safe lane in `PHASE2_VERTICAL_SLICE_PLAN.md` may merge. **Unavailability of the laptop/Unreal acceptance environment is not a stop condition for the project.** Scheduled development must immediately select and advance the highest-value eligible parallel-safe P4/P5 slice instead of reporting Everward as waiting. Park only the dependent acceptance lane, keep its Product Reality debt visible, and continue deterministic implementation that does not assume unverified contact/damage behavior is correct. Everward may be classified project-wide BLOCKED/PARKED only when authoritative roadmap/dependency evidence proves no parallel-safe eligible work remains.

## Product priorities after acceptance

### Prime Probe embodiment

The temporary orientation skin remains engineering scaffolding. The next serious embodiment test should use a recognizable Generation-1 Prime Probe A blockout with identifiable structural spine, core/computation region, power hardware, propulsion, sensors, thermal radiators, and manipulator mounts.

### Manipulators

At least two articulated arms should begin with constrained shoulder/elbow/wrist/tool-interface motion and a clean authoritative command/state path suitable for later servicing, instruments, grabbing, mining, and construction.

### Physical interaction

The next embodied gameplay loop remains:

`detect -> select -> approach -> scan -> reach -> grasp -> move -> release`

### Recovery architecture

Damage, mining, processing, fabrication, and Self Repair must converge on identifiable components and real materials/energy/time costs. Avoid a monolithic health bar or invisible resource teleportation.

## Open architecture decisions

### Final Generation-1 flight model

Current command-driven attitude and translation are deliberate Phase-2 mechanics, not a claim that final thruster/rigid-body flight is solved. Keep truth deterministic and simulation-owned while eliminating world-axis rail feel.

### Final player programming interface

Basic Survival remains an architectural proof. Richer scripts, priorities, diagnostics, and compute-scaled automation are later work. Manual and automated actions must continue to converge on shared authoritative commands.

### Final repair semantics

Current component integrity is the authoritative bridge into staged Self Repair, but exact repair recipes, minimum useful thresholds, fabrication requirements, and field-repair rates remain later industrial/recovery design work.

## Historical Unreal baseline — former Phase-2 production rules (superseded)

- Simulation owns mechanical truth.
- Unreal consumes authoritative state and submits commands through the adapter boundary.
- `src/simulation/` remains buildable/testable without Unreal dependencies.
- Manual and automated controls share authoritative mechanics.
- Canonical simulation units stay engine-independent; Unreal conversion happens at the presentation boundary.
- Deterministic headless execution remains required.
- Save data remains an explicit versioned schema.
- Later descendants expose capabilities from installed hardware/software, not a universal ability list.
- Better computation may enable richer automation/design capability but cannot bypass physical hardware, materials, manufacturing, or known science.

## Visual product constraint

Everward remains a cinematic, immersive, high-fidelity 3D scientific-realism project. It must not drift toward a primarily 2D, abstract-map, low-poly, deliberately quirky, or visually lightweight interpretation merely because that is easier to implement.

Temporary primitives are acceptable only as engineering scaffolding. Each serious embodiment test should move closer to the canonical Prime Probe A target.

## Automation operating state

Scheduled development follows `AGENT_DEVELOPMENT_POLICY.md`, `CURRENT_EXECUTION_PLAN.md`, and the parallel-safe lane in `PHASE2_VERTICAL_SLICE_PLAN.md`:

1. inspect open PRs/CI first;
2. repair red work before starting new work;
3. merge only independently verified green and merge-ready work;
4. otherwise advance one highest-value authorized slice or qualifying parallel-safe sub-slice;
5. keep this status current when repository reality changes;
6. preserve accepted design/architecture decisions;
7. never convert portable CI into a substitute for required local Product Reality evidence.

## Repository posture

- visibility: **Public by deliberate operational choice**;
- IP: **Proprietary, all rights reserved**;
- public visibility does not grant an open-source license;
- default branch: `main`;
- substantive development: branch + pull request, not direct-to-main.

### Self Repair planner foundation (Slice 14 groundwork, #164)

New engine-independent `self_repair.hpp` (`SelfRepairPlanner`) implements the staged "restore capability before restoring perfection" policy from `STARTER_AWAKENING_AND_SELF_REPAIR.md` as a deterministic, side-effect-free recommendation over `ComponentIntegritySnapshot`:

- priority 1 core/thermal below minimum operation, then offline/sub-minimum systems, then weakest-first staging through 25/50/75/100%;
- each step reports material, energy, duration, affordability and exact shortfalls (no silent substitution);
- `apply()` never lowers integrity; `is_fully_restored()` expresses the 100% departure gate.

Costs are provisional design constants. **Implemented, Product Reality pending**: not yet wired to mined-material stock, power draw, the tick, HUD, or an Unreal build; does not complete #164 or Slice 14. Verified: `everward_self_repair_tests`, full ctest (34/34), `tools/quality_preflight.py --full`.

### Audio event envelope and sensorium-gated dedup foundation (issue #355, Production slice A0)

Advances issue #355 ("Authoritative audio-event contract, essential alerts and Gen-1 silence"), explicitly named parallel-safe P0 in `docs/CURRENT_EXECUTION_PLAN.md` and unblocked once #353/#354 (the production-gate and generative-audio planning docs) merged. This implements scope items 1–2 of #355 ("Define versioned immutable audio-event envelope..."; "Implement deterministic source gating and dedup in C++ event adapter") as new, engine-independent `audio_events.hpp`:

- `AudioEventEnvelope`: a versioned, immutable-by-convention event carrying a caller-assigned stable `event_id`, `simulation_tick`, a reproducible `stable_audio_seed`, `source_entity_id`, a small canonical `AudioEventAction` set (room left for #360's mining/repair actions), and read-only optional `material_id`/contact-force/tool-load/damage/integrity fields plus `significance`, matching `GENERATIVE_AUDIO_PRODUCTION_PLAN.md`'s proposed source-event table.
- `AudioEventGate`: deterministic, side-effect-free-on-simulation-state admission. Essential/UI cues (`bypass_perception_gate=true`) are never progression-gated, per the plan's creative non-negotiables; other events gate on `sensorium.hpp`'s existing `AudioPerceptionState`. Dedup is keyed on `event_id`: a duplicate delivery of an already-admitted event is suppressed (no phantom/duplicate trigger), while an event that was correctly silent because its perception layer was not yet installed is *not* recorded as delivered, so the same real occurrence can still admit once perception is upgraded instead of being permanently lost.
- `AudioEventGate::validate` clamps NaN/infinite/out-of-range numeric fields (significance and tool-load to `[0,1]`, force to non-negative finite, damage/integrity to finite) rather than fabricating or rejecting an otherwise-real event; empty `event_id`/`source_entity_id` instead refuse closed, matching this module's existing validator convention (`material_processing.hpp`, `fix_it.hpp`).

**Status: implemented, Product Reality pending.** This sandbox has no Unreal Engine toolchain (`foundation.yml` itself only builds/tests `src/simulation` via CMake/ctest, not `unreal/Source/Everward/*`), so per this repo's established precedent (material-processing/fabrication landed the same way in #400) this PR is scoped to the engine-independent contract only. It does not claim:
- the "one Unreal 5.8 sound source and essential alert example" named in #355 item 2,
- the mix bus/independent volume/mute/captions/save-reload behavior in #355 item 3,
- source-sample rights/provenance recording (#355 item 4), or
- any exact-head unattended Unreal capture evidence.

Those remain open Product Reality debt against #355's own completion criteria and do not complete #355 or the parent #168/#159 umbrella. Issue #360 (tactile mining/Fix_It audio) still depends on this envelope but is not started. Verified: new `everward_audio_events_tests` (dedup, essential-cue bypass, sensorium gating with later-perception re-admission, empty-identity refusal, NaN/out-of-range clamping) plus full `ctest --test-dir build/simulation` (43/43), `python3 tools/check_foundation.py`, and `python3 tools/quality_preflight.py --full` (exit 0; includes `python -m unittest discover -s tools -p 'test_*.py'`, 458/458).
