# Claude Prime source → replaceable hardware and independent solar tracking

**Status:** Implementation candidate, not owner visual approval or finished gameplay integration.
**Source:** `assets/prime_gen1/source/probe001cl.blend` — Claude's owner-selected original file, preserved without edits. SHA-256 `260f0a348e41ec2cc71393c2b8bc0b37c664a05db108c70ab36b92a16f9651fa`.
**Design baseline:** [Prime Probe acceptance](PRIME_PROBE_ACCEPTANCE.md). This is not a NASA/JPL-affiliated asset.

## Invariants

1. **Everything is replaceable and upgradeable**, from whole axial modules to panels, clamps, joints, actuators, optics, antenna elements, cooling/solar segments, fittings and individual mesh hardware. A material-only batch must never destroy a replacement boundary.
2. Every source mesh receives a stable identity `prime/<module>/<source_mesh>` and a stable `socket_component_<hash>` with a child `component_<hash>` and its original mesh. That is a real, selectable Blender / glTF object hierarchy, not a list of proposed future parts.
3. Solar arrays are **separately replaceable appendages** with `socket_tracking_axis`, `solar_tracker_roll` and motor hardware slots. Their pivots lie on the central longitudinal probe axis, rather than at a detached fan tip. Tracking **rotates the array around the probe** to face a star; it never applies thrust or changes the probe's attitude. Propulsion and attitude remain governed by thrusters.
4. Powered tracking is rate-limited; a jammed or unpowered motor stays at its last angle. Solar generation remains `irradiance × area × efficiency × integrity × incidence × (1 - occlusion)`. The one-axis roll has a real singularity when the star lies on the body axis; a later upgraded tilt gimbal could solve that without steering the ship.
5. The source itself has **635 meshes** in 16 exportable categories (six axial modules, engine, dish, two fans, four primary arms, optional sample arm, sensor boom). The sample arm is **optional**, not an automatic fifth primary manipulator. The baseline contains no named component sockets or arm rig; the derived candidate adds hardware slots but does not invent articulated joint kinematics.
6. Every upgrade must retain a stable slot identity and verified mating transform. Changes to source mesh names, IDs, counts or material interfaces must be treated as explicit migrations, not silently reconciled.

## Non-destructive exporter

Run Blender 4.5.17 LTS with a **new output directory** for each module. The source checksum and exact expected mesh count are enforced; no source or shipping Godot assets are overwritten:

```powershell
$blender = 'C:\IronGod\Tools\blender-4.5.17-windows-x64\blender.exe'
$source = 'assets/prime_gen1/source/probe001cl.blend'
& $blender --background --factory-startup --threads 1 --python-exit-code 1 `
  $source --python tools/blender/claude_prime_parts.py -- `
  --part radiator_dorsal --output 'C:/IronGod/TestTemp/prime-solar-dorsal-candidate'
```

The result is an editable `.blend`, an importable `.glb`, `metadata.json` and `components.json`. The exported glTF carries `prime_<module>`, component sockets and (for either fan) `solar_tracker_roll`. Nodes under the roll joint follow the motor without changing the hull. Each leaf source mesh remains in the scene, so source fidelity can be compared.

The game loader's `ProbeParts.sockets_of` converts even **nested** mount/socket transforms back into part-local coordinates. A component mounted under a rotating fan will therefore have an accurate world transform when the parent joint moves.

## Physics separation

**The authoritative C++ solar gimbal physics was merged in [PR #488](https://github.com/jweter/Project-Everward/pull/488)** by Claude Code. The Blender/Godot visual work does **not** duplicate or replace the core solar physics. Claude's simulation tracks a gimbal around the **simulation-local +X** hull axis; the Blender-to-Godot candidate uses a motor named `solar_tracker_roll` around its **Godot-local longitudinal Z** axis. The integration must explicitly map these coordinate systems and rotation signs before feeding C++ tracker state into visual motor orientation. Nothing here provides thrust, torque or a spacecraft attitude command.

**Visual adapter slice:** `tools/godot/world-spike/solar_fan_visual.gd` receives already-authoritative `SolarArray.gimbal_rad` **and `tilt_rad`** from Claude's [two-axis simulation PR #491](https://github.com/jweter/Project-Everward/pull/491). The **existing game's actual bridge** `main.gd::_sim_to_godot` maps simulation `(x,y,z)` to Godot `(y,z,-x)`; this has determinant **−1 (reflection)**, not a right-handed basis rotation. Thus simulation +X (forward) → Godot −Z, simulation +Y (tilt axis) → Godot +X and simulation +Z → Godot **+Y**. Rotation signs **invert**: visual pose is `Basis(Vector3.FORWARD, -gimbal) * Basis(Vector3.RIGHT, -tilt)`, matching Claude's C++ order after the reflection. Godot's **actual imported dorsal hub** starts at `(0,+1.15,0)` and, when supplied simulation gimbal **+90°**, moves to **PORT** `(-1.15,0,0)`; applying the opposite sign wrongly moves it to starboard. This measured invariant is checked alongside the two-axis vector parity test. When a future GLB contains a separate nested `solar_tracker_tilt` joint, the adapter drives two independently replaceable bearings. **The currently approved code-source GLBs have only the roll node**, so they receive the composite orientation as a **non-production preview**; the missing physical tilt hinge is still an artwork/modeling gate. The adapter does not calculate sunlight, allocate motor power or change ship attitude. Godot `test_solar_fan_visual.gd` verifies parity, two motors, serial tilt/roll joints, single-pivot fallback, invalid input, idempotent updates, replacement/rebinding and a stationary hull. An isolated actual-GLB test on Azathoth imported both fan candidates in Godot 4.7.2 and verified two-angle pose updates and no hull movement. **The C++→Godot runtime state bridge is not yet implemented**; no live `main.gd` integration or production GLB staging is claimed.

**Not yet coupled:** Actual Godot scene animation driven by GDExtension's exposed per-fan gimbal/tilt state, motor electrical draw, persistence of motor angles/damage, shadow/occlusion and runtime use of the dynamic collision envelope from PR #491. A mechanically moving imported GLB is **not** proof that the runtime's energy generation follows it. A real longitudinal solar bearing cannot face a star located directly on the roll axis; a second articulation would be an independent upgrade.

## Verified evidence versus remaining gates

- **Verified on Azathoth, 2026-11-29:** original Blender source copied with identical SHA-256; 635 source meshes classified into 16 candidate groups; Python catalog tests; original source headless render; independent Blender GLB reimports, Godot nested socket tests and an **actual imported solar-fan GLB** whose rotor moved 19 component mounts without moving the hull. Solar C++ testing belongs to separate PR #488.
- **Separate checks before production:** compare world geometry and materials against the original, validate no rendering regressions, reconcile the original reference's radiator-versus-solar terminology, define safe rotation clearance and collision envelopes, validate physical motor power draw and permanent damage/repair, replace/upgrade through Fix_It and save/reload, and prove actual `modelled` entries in the Godot parts manifest. Do not stage these unapproved preview assets directly into `world-spike/parts/`.
- **Known geometric conflicts:** the original Claude assembled mesh measures roughly 7.646 m × 21.25 m × 6.809 m along Blender X/Y/Z; the exploded reference labels 15.80 m nominal assembled length. This PR preserves Claude's original source proportions rather than silently shortening or stretching it.
- **Tracking geometry:** the C++ simulation in Claude's [PR #491](https://github.com/jweter/Project-Everward/pull/491) has two-axis tracking and a moving collision envelope, but the source fan artwork still has only a physical roll bearing. A genuine nested lateral tilt hinge, motor power draw, save/load and an in-game simulation-to-Godot bridge remain requirements; the composite-pivot preview is not equivalent to those implemented hardware joints.
- **Original geometry exception:** Claude's `dish_ring_00` is a zero-face mesh. Its **replacement socket remains**, but the GLB importer legitimately exposes **26 renderable dish meshes for 27 source objects**. This exception is recorded in `metadata.json` as `source_non_renderable_meshes`, never silently counted as renderable geometry.

## Tests

```powershell
python tools/blender/test_claude_prime_parts.py -v
# Solar tracking physics is maintained in PR #488; do not duplicate its solver.
# Godot editor:
godot --headless --path tools/godot/world-spike --script res://test_component_sockets.gd
godot --headless --path tools/godot/world-spike --script res://test_solar_fan_visual.gd
```

Shipping a large module, a solar fan, or a single actuator should all use the same replaceable-component model; this source-level contract is the foundation, not a claim that gameplay replacement is complete.
