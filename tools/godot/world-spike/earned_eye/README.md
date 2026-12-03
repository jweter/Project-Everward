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
