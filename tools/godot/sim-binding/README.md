# Everward simulation in Godot (Godot path phase G1)

A GDExtension that runs the real Everward simulation (`src/simulation`) inside Godot, plus a parity check proving that Godot gets exactly the same numbers as a native C++ run.

- `src/everward_sim_core.hpp`: a small engine-independent core that owns the real simulation objects (canonical probe runtime, manipulator rig, mining, save/load). Like the game's mining bridge, it builds a fresh `MiningSystem` for each attempt, so the runtime's storage is the only cargo account. Loads are validated and built in temporaries before anything is replaced.
- `src/everward_sim.*`, `src/register_types.cpp`: the Godot wrapper (`EverwardSim`, a `RefCounted`). It only converts types. Positions are returned as `PackedFloat64Array`, because Godot's `Vector3` is single precision.
- `src/parity_scenario.hpp` and `src/native_parity_main.cpp`: the native reference run.
- `project/tests/parity.gd`: the same steps from GDScript through the extension.
- `check_parity.py`: runs both and fails on any difference.

The scenario sets a velocity and advances 0.6 s, mines six cycles from a 250 kg deposit, saves, mines four more, loads the save, mines two more, then feeds in a corrupt save, which must be rejected with nothing changed. Three review regressions follow: a 600 kg deposit must fill the 500 kg hold (storage counted once, as the game's mining bridge does); loading a save taken before the deposit existed must clear the deposit; a well-formed save with an invalid value (`mass_kg` of -1) must be rejected, never thrown into Godot; and invalid commands (negative ticks, a NaN velocity, a negative deposit) must return false and leave the simulation untouched. No C++ exception crosses the Godot boundary: every command validates its input and contains simulation errors.

## Status vocabulary

`GODOT_VERIFIED` (approved by the owner on 2026-11-27) means: verified by an automated headless Godot run on the exact source commit, with the evidence recorded. It sits alongside `UNREAL_VERIFIED`; it does not replace or imply it, and neither implies a human playtest.

**The parity scenario is GODOT_VERIFIED:** 48 of 48 lines are identical between native and Godot 4.7.2 (headless, official build), covering the G1 tick/mining/save scenario, G2 flight and contact, the G3 first loop and Fix_It. The checker also fails correctly when the native side prints something else (negative control).

## Build (Windows)

Needs Visual Studio's C++ compiler, Python with `pip install scons`, and a godot-cpp checkout on the **4.5** branch. GDExtensions are forward-compatible, so one built against 4.5 loads in 4.7.

    git clone --depth 1 --branch 4.5 https://github.com/godotengine/godot-cpp.git C:\somewhere\godot-cpp
    REM from a "x64 Native Tools" / vcvars64 shell, in this folder:
    scons -j4 godot_cpp=C:\somewhere\godot-cpp platform=windows target=template_debug disable_exceptions=no use_static_cpp=no

`disable_exceptions=no` is required: the simulation's save parser reports bad input with exceptions.

On the dev laptop, SCons did not detect the preview (Insiders) Visual Studio 18. The local godot-cpp checkout was patched so that, inside a vcvars64 shell, `tools/windows.py` uses that environment instead of searching for an install. With a released Visual Studio this is not needed.

Native reference: compile `src/native_parity_main.cpp` with `-I../../../src/simulation/include` and C++20, using any compiler (`cl /std:c++20 /EHsc`, or `python -m ziglang c++ -std=c++20`).

## Check

    python check_parity.py --godot PATH\Godot_v4.7.2-stable_win64_console.exe --native PATH\native_parity.exe

## Known issue

On Godot 4.7.2 with this toolchain, the **first** headless `--import` of a project that registers **any** extension class crashes on exit (139 / 0xC0000005) after the import has finished and written its cache. This was narrowed down as follows:

- An extension that registers no classes imports cleanly.
- A trivial one-method class crashes the same way.
- It crashes with godot-cpp 4.5 and with godot-cpp master built for API 4.7, with the static or the shared C runtime.

Every later import and every run exits 0. So it is not caused by the simulation code, but its root cause (engine or preview compiler) is not established. `check_parity.py` reports it, checks that the cache exists, and re-imports once. It never accepts a crash or a mismatch in the parity run itself.

## G2 flight and contact

`EverwardSim` also exposes `adjust_attitude(yaw, pitch, roll)`, `adjust_local_velocity(x, y, z)` (the probe's own frame: x forward, y right, z up), `get_attitude()`, `get_velocity()`, `add_sphere_body(id, x, y, z, radius)`, `clear_bodies()`, `move_sphere_body(id, x, y, z)` (false for an unknown id; the simulation itself ignores unknown ids silently), `get_last_contact()` and `drain_contact_events()`. The parity scenario turns the probe, thrusts it and flies it into a rock: one contact event on that rock, identical natively and in Godot. The world spike uses this for simulation-driven flight (`--simflight`, see its README).

## G3 first loop

Time now advances in the Unreal adapter's fixed step (16667 ticks, about 1/60 s): `advance_ticks` accumulates wall time and steps the runtime and the manipulator rig together, so the arm path planner's frame time equals the follower's. The rig carries the adapter's collision guard (hull self-collision plus every registered body).

| Method | What it does |
|---|---|
| `add_deposit(id, x, y, z, radius, material_id, display_name, remaining_kg, kg_per_cycle)` | registers a body the probe collides with plus the resource it holds |
| `start_scan(id, seconds)`, `cancel_scan()`, `is_scanning()`, `get_scan_remaining_s()`, `get_scan_target()` | the simulation's scan lifecycle |
| `is_surveyed(id)` | latched from a genuine `ScanCompleted` event for that id (`first_loop_controls.hpp`); a later cancelled scan never clears it (#378 G05) |
| `toggle_arm(arm)` | 0 port, 1 starboard; the direction comes from `arm_toggle_command`, so a press mid-deploy stows and mid-stow deploys (G06) |
| `attach_tool(arm)`, `detach_tool(arm)`, `set_joint_targets(arm, s, e, w)`, `get_arm_state(arm)`, `get_arm_points(arm)` | the rig; points are world shoulder, elbow, wrist and tool tip for drawing |
| `plan_staging(arm, id)` | the #375 solver (`mining_staging_solution`), same call as the Unreal adapter |
| `plan_arm_path(arm, s, e, w)` | `plan_collision_free_joint_path` waypoints with the rig's guard |
| `mine_deposit(id)` | `MiningSystem::mine_once` from the probe's real pose; a fresh system per attempt, as `ProbeMiningBridge` does |

The parity scenario runs the loop natively and in Godot: mining before the survey is refused, the scan surveys, a cancelled rescan keeps the survey, mining from 40 m is refused, then staging, a 2 m/s approach, an 8-waypoint arm path and an accepted 5 kg cycle into named inventory.

Saves (#378 G08): `save_json` writes every world deposit (material, display name, remaining and extracted kg, yield, survey) into the canonical save's additive `world_deposits` field (`save_data.hpp`, tested by `src/simulation/tests/world_deposit_save_tests.cpp`), and `load_json` restores exactly those, so a load can no longer leave a later, smaller deposit beside an earlier inventory or carry over deposits and surveys from the session. Fix_It progress is not saved (a load resets it). Known limits: arm points use `compound_contact.hpp`'s roll sign, which differs from the core's (#441), so they are exact only at zero roll.

### Fix_It (#378 G02)

`enable_fix_it(seed_damaged_awakening)` runs Fix_It on the fixed step exactly as the Unreal `FixItRuntimeActor` does: when idle it asks `FixItPlanner::plan_next` for the next decision, starts a Repair only when stored material and energy cover it (otherwise it waits and spends nothing), advances `FixItRepairExecutor`, and reports completion with the materials consumed. Replacement waits (fabrication is not online); Upgrade, Redesign and Evolution are only shown. With the awakening seed an undamaged probe first drops to the Unreal Gen-1 startup integrity (computation 18%, thermal 22%, sensors 35%, propulsion 40%), and the simulation's damage rules then apply: trims are scaled by propulsion integrity and scans take longer with damaged sensors. Read it with `get_fix_it_status()` (state off/monitor/waiting/repairing, stage, subsystem, reason, progress, material and energy required and consumed, last event), `get_integrity()`, `get_stored_energy_j()` and `drain_fix_it_events()`. The parity lines show it waiting for 0.98 kg with nothing stored, then, after one mined cycle, repairing computation from 18% to 25% and thermal to 25% with the mined material and stored energy.

### Power and software policy (#378 G09)

`allocate_power(subsystem, watts)` (0 sensors, 1 propulsion, 2 computation, 3 thermal), `get_power_allocations()`, `install_basic_survival_policy()` (the Unreal adapter's GEN1 BASIC SURVIVAL policy rule for rule), `clear_policy()`, `get_policy_status()`, `get_scan_power_guidance()` (the simulation's `sensor_power_guidance`) and `get_last_scan_refusal()` (why the last `start_scan` was refused). The parity lines reproduce the G09 drop: at 50% stored energy the policy sheds sensors to 0 W, scans are refused with "Clear policy; raise power; scan", raising sensors alone does not hold while the policy is installed, and clear, raise, scan surveys.

`bounded_selection(index, delta, count)` is `first_loop_controls.hpp`'s HUD selection rule (#378 G11), used by the world spike's Systems panel. `get_approach_blocker(x, y, z)` (#378 G10) sweeps the probe's compound hull (`ProbeCompoundCollisionEnvelope`, the simulation's contact sweep) in a straight line from its position to that point at its current attitude and names the first body it would touch ("" when clear, blocked for a non-finite point); `get_body_center(id)` is where a body is now (empty for an unknown id). The parity lines cover a blocking boulder, a clear side path, a hit by a wing sample only, and a moved body. `set_sphere_body_velocity(id, x, y, z)` (#378 G07) gives a body its own motion, which the simulation advances and sweeps every step (`move_sphere_body` teleports instead); `get_hull_samples()` returns the probe's compound collision envelope at its current pose as flat `[x, y, z, radius]` per sample. The parity line covers the rotated nose sample and a moving body that hits the stationary probe once and carries it at its speed.

## Not covered yet

Fix_It replacement and fabrication, tractor field, sensor power policy (G09) and the remaining adapter surface (`docs/GODOT_PATH_PLAN.md`).

## MAPS collection-to-research preview

Run `res://maps_preview.tscn` in the binding project. Select either arm, deploy, approach, grasp, transport, deliver, then choose **What does it look like?**. The specimen begins outside the probe; the existing native intake transfers its 0.42 kg to inventory before the research catalog exposes it. The existing `PrimitiveMaterialLab` records one optical observation for 10 J, requires powered optics and computation, and leaves the mass unchanged. Repeated or premature tests are refused. Prepare the deployed port tool and seat the delivered sample in the diagnostic intake fixture, then select a calibrated spring detent. Test at 250 N to record no fracture, then increase to 750 N to observe fracture. Each completed test debits 100 J; the resulting fragment lot conserves the original mass. Refused and repeated tests debit nothing. Burn and melt require future instruments.

This is a deterministic stationary diagnostic fixture, not campaign hardware acceptance: intake visibility is a trusted preview proxy, the specimen profile is authored, and the journal is not persisted. Save/load is deliberately disabled for this mode. The ordinary specimen transport save roundtrip and standalone research bench remain separate. The restraint is a native logical intake fixture and the spring readback uses authored 25 kN/m stiffness with 10/30 mm detents, not a spatially simulated jaw, measured actuator or production hardware. Detaching the port tool clears the restraint; moving the probe while seated is refused. Production optical placement, spatial crusher mechanics, journal persistence and Fix_It use are still open. The existing `specimen_native_smoke.cpp` and `res://tests/maps_preview_smoke.gd` CI paths verify the integration for both arms.

The diagnostic scene now presents a separate intake tray, restraint jaw, spring ram and fragment proxies. The jaw follows native seating, the ram follows native travel (10/30 mm), and intact/fragment visibility follows native inventory. A close-up camera is available after delivery; both manipulator rigs are drawn. These are Godot primitive proxies, not production mesh assets or a spatial contact solver. Headless regression checks transforms, visibility, camera selection and native force/energy/mass; pixel rendering and visual acceptance remain separate.

### Project Genesis - The Machine Awakens: scientific memory (slice 1)
The MAPS diagnostic scene can save a versioned research checkpoint after delivering the specimen and releasing the fixture. It uses the existing native runtime serializer in a separate checkpoint envelope, with validated chronological optical and crushing observations, opaque specimen lineage, force, energy, mass and result. Reload does not replay tests or credit material. A failed load leaves the session unchanged; ordinary campaign saves reject the diagnostic envelope. The scene writes a temporary file and renames it to user://maps_research_checkpoint.json. A negative observation survives reload and permits a stronger test; a fractured lot and the original observation history survive without duplicate material. Only the stationary delivered diagnostic boundary is supported, not arbitrary campaign checkpoints, active restraint, or in-flight transport. Generalized campaign scientific memory and Fix_It consumption are subsequent Genesis slices.

### Genesis I - Slice 2: Scientific Knowledge Database
The native research knowledge projection summarizes each known specimen independently from the existing experiment journal and inventory. It exposes only observed optics, highest tested no-fracture load, observed fracture load, resulting fragment identity, observation count and energy spent; unknown properties are absent. Provenance distinguishes the authored developer bench from the physically collected MAPS diagnostic specimen. No hidden strength threshold or composition is exposed. The existing checkpoint gains a version-2 developer-bench envelope with explicit mode and per-lot mass and evidence validation. Existing version-1 MAPS checkpoints remain compatible; both diagnostic modes remain separate from campaign saves. The onboard Research terminal displays the evidence and its limitations. The multi-lot checkpoint currently supports the two authored bench lots; arbitrary collected campaign specimens, geographic provenance and Fix_It recommendations remain future integration work.

### Genesis I - Slice 3: Material provenance and generalized acquisition
The ordinary native physical intake path now records unique world-body and opaque lot identities, world-frame grasp coordinates in metres, grasp/delivery ticks, arm and collected mass. Only a successful delivery commits the receipt; released or failed acquisitions do not. Receipts enter the existing scientific knowledge view and canonical probe save, with absence on older saves interpreted as no recorded provenance. Loading validates unique identities, time ordering, finite coordinates, mass limits and absence of the collected source body; malformed records fail without changing the live simulation. Diagnostic checkpoints retain their separate contract. The Research terminal shows acquired lots but blocks experiments until campaign instrument placement and trusted material response are integrated. World generation still supplies unique opaque lot IDs; procedural spawning and general campaign experiment persistence are follow-ups.

### Genesis I - Slice 4: Campaign optical research
The ordinary native intake registers a geometry-only research profile from a successfully collected specimen. The Research terminal stages the intact lot logically at the intake using a deployed available manipulator while stationary. Existing sensor/computation and 10 J experiment energy gates control optical inspection; observations describe the native spherical geometry proxy and explicitly leave composition unknown. No fabricated fracture threshold or campaign crusher capability is enabled. The canonical save retains source radius and validated inspection tick/mass; load reconstructs the existing lab journal without replaying resource consumption. Older provenance records without radius remain uninspected and are not assigned invented geometry. Diagnostic checkpoints remain separate. Physical tray routing, rendered optics, world-generated material response and campaign crusher are later integration work.

### Genesis I - Slice 5: Campaign mechanical research
Newly acquired physical specimens have a versioned, deterministic fictional fracture-response model derived from their opaque source-body identity. It is provisional gameplay tuning, not a mineral property, hardness measurement or calibrated physical material law. Legacy optical-only receipts remain optical-only. The ordinary Research terminal can restrain one inspected, intact lot using the deployed port tool, select the existing 250 N or 750 N load, execute the native experiment, and release the logical fixture. The existing lab charges 100 J per accepted trial, prevents repeated or lower-load trials, and transfers all mass to a unique reserved fragment lot only on observed fracture. Negative results and fracture lineage survive canonical save/load without replaying transactions; loading validates trial chronology, model response, fragment identity and mass bounds. Saves require releasing the fixture; detaching the port tool releases it. Current staging is logical, not a visually integrated physical crusher, and world material generation remains a future integration dependency.

### Genesis II - Slice 3: Electrical resistance research
Campaign specimens with the version-1 mechanical response model now support a provisional deterministic two-terminal resistance response derived from opaque source identity. Seat an optically inspected intact lot using the existing port-tool fixture at zero mechanical load, then select Does it conduct electricity? The native lab models a 1 V test with I=V/R readback and a 5 J gameplay energy debit, releases the fixture after measurement, rejects repeat tests and preserves specimen mass. The validated campaign save retains electrical evidence and reconstructs the journal without replaying experiments. The Research terminal reports resistance and current; Fix_It resolves electrical screening from evidence but still requires separate wiring/insulation qualification. No bulk conductivity, chemistry, real meter accuracy, material identification or fabrication permission is inferred. Contacts and power cost are logical gameplay proxies, not a rendered or physically calibrated instrument. Prior unmeasured saves remain unmeasured; diagnostic bench and MAPS checkpoints are unchanged.

### Genesis II - Slice 4: Thermal material research
Campaign specimens with the version-1 response model now support a deterministic fictional calorimeter pulse. An optically characterized intact specimen is seated in the zero-load port-tool fixture, with operational computation and thermal circuits each allocated at least 25 W. The test models a baseline of 293.15 K, heat input of 1000 J/kg and 5 J overhead; temperature rise is rounded to millikelvin from a hidden provisional heat-capacity model. The native lab debits the total energy, preserves mass, releases the logical fixture after the pulse, and retains the bounded observation in canonical saves without replay. The fixture is assumed to cool back to baseline; no time-resolved heating, environmental temperature, phase transition or decomposition is modeled. Fix_It recommends thermal screening before destructive processing and uses recorded evidence to unlock investigation of phase behavior, not fabrication permission. Thermal evidence is absent until measured; previous saves remain compatible. The thermal circuit is a logical instrument proxy, not a rendered furnace or calibrated physical calorimeter.

### Genesis II - Slice 5: Phase transition research
A thermal-screened intact campaign specimen may undergo a native fixed-step sealed heat/cool experiment. The provisional fictional single-component model uses sensible heat and latent heat (25 kJ/kg), a 293.15 K baseline, 423.15 K limit, 1 kW additional battery-funded process heat and an ideal 1 kW passive rejection sink. Live telemetry exposes temperature and liquid fraction, not hidden targets. Successful cycles cool to baseline and preserve the original lot and mass; a positive result observes melting and resolidification, a negative result is bounded by the test limit. Loss of operational thermal/CPU power or explicit release aborts into cooldown, retains spent energy, and grants no completed observation. Save/load and other experiments are blocked while the fixture is occupied; no hot-state save is claimed. Completed phase evidence is a versioned provenance record, included in the knowledge projection and chronological Godot journal, validated against the model on load without replay. Fix_It records the phase observation prerequisite while recipe, qualification and fabrication remain unresolved. This ideal reversible model does not simulate chemical reactions, microstructure, actual reshaping or furnace visuals; no production hardware or material recipe is granted.
