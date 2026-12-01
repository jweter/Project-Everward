# MAPS intake socket preview — native reach and isolated import proof

Base: merged #525. This is a new modular hardware candidate, not canonical art or an installed flight component. The current native rig models two arms, whereas the working-probe visual reference has four; no existing arm or hull geometry is modified.

Fixed capture centres in simulation-local metres: port (1.8198, -1.4422, -1.8230), starboard (1.8198, 1.4422, -1.8230). Capture radius 0.16 m; delivery pose shoulder 40, elbow 140, wrist 0 degrees. The native test drives both actual rigs through collision-checked waypoints from their deployed starting pose and tests socket clearance against the baseline compound hull. The planner accepts a live guard and refuses uninstalled, empty, or blocked delivery. It does not yet plan around the full intake mesh or the carried specimen envelope.

The standalone chamber preview is an original provisional design, with a 0.38 m internal bore and open mouth, bronze fasteners, replaceable mount and internal-transport interface. Origin is the capture centre; Blender +Z maps to Godot +Y. Instance placement would map simulation (x,y,z) to Godot (y,z,-x). A structural bracket, exact arm-to-mouth clearance, actual internal transport, and installation into the probe still require engineering validation. The exact owner exploded JPEG was not available by filename in Git; no fidelity comparison or approval is asserted. No changes to production assets.

Reproduce from repository root with Blender 4.5.17:
    blender --background --factory-startup --threads 2 --python-exit-code 1 --python tools/blender/preview_material_intake.py -- --output <isolated-output>
    blender --background --factory-startup --python-exit-code 1 --python tools/blender/validate_part.py -- --glb <isolated-output>/material_intake_preview.glb
    godot --headless --path tools/godot/intake-preview --import
    godot --headless --path tools/godot/intake-preview --script res://verify_intake.gd

Evidence on Azathoth: MSVC collection tests exit 0; Blender build and clean GLB reimport: 900 triangles, one static mesh, three sockets, five canonical material families, no validation problems. Godot 4.7.2 custom build: INTAKE_IMPORT_PASS sockets=3 mesh_batches=1, exit 0. Hero and mouth renders are stored alongside the editable BLEND and inspected; they show the isolated chamber, not a complete probe. The preview generator intentionally is not named build_* so the existing production pipeline cannot automatically stage it. No production gameplay acceptance is implied.

Next: bind fixed sockets to the actual player probe, account for installed geometry and payload clearance, animate acquisition and delivery, then register delivered research lots.


## Carried-specimen transport proof (2026-11-30)

The native carried_sample.hpp guard consumes the actual registered specimen radius, live hull envelope, environment bodies and current arm state. The held body is not treated as its own obstacle. Wrist/elbow and payload clearance are checked at planned and followed joint poses, with the registered specimen centre synchronized to the wrist on every successful proof step. No mass is credited until the existing intake transfer transaction succeeds.

For the preview configuration, both receiving chamber shells, rear caps and mount flanges use finite annular-cylinder collision approximations matching the nominal Blender dimensions. The proof is opt-in and does not silently install or activate hardware. Both mirrored arms carry an actual 0.42 kg, 60 mm radius registered specimen through the guarded path into storage; every fixed step checks clearance and zero premature inventory. A larger 150 mm radius sample is rejected by an obstacle that clears the bare wrist. Occupied intake, premature delivery and chamber wall/cap penetration are also refused. The same guard drives planning and following.

MSVC C++20 collection tests on Azathoth: PASS, exit 0. Scope excludes chamber exterior fittings, structural mounting brackets, continuous mesh sweeps, probe translation while carrying, and Godot player command/animation integration. Native sampled envelope evidence is not full hardware collision certification or visual acceptance. The exact exploded reference is not available for direct comparison in this slice; no production model changes are made.

## Godot native command boundary

EverwardSim exposes add_specimen, grasp_specimen, get_held_specimen, plan_specimen_delivery, deliver_specimen and release_specimen. Registration is a trusted world-authoring operation, not a player inventory grant. A grasp requires a deployed untooled arm, one stationary registered specimen, radius within the provisional intake limit, and its centre within 30 mm of the wrist. This stricter preview gate avoids the historical two-metre reach check becoming a teleport pickup. One arm may carry at a time. The actual fixed-step rig follows the live preview collision guard and updates the registered specimen centre; failure releases the sample without inventory credit. The preview prohibits commanded flight/rotation while carrying and refuses campaign save/load mid-carry. Delivered material uses the existing saved inventory; no separate cargo account.

The native smoke test exercises both arms, rejected remote/duplicate pickup, premature transfer, held-body editing, flight interlocks, position synchronization and delivered inventory roundtrip. The Godot parity workflow adds a real compiled-extension smoke check. The new commands are not yet connected to production world selection, controls, visuals, or installed hardware state. External contact-driven probe motion and continuous collision remain outside this stationary preview contract. Existing mining and synthetic research bench are unchanged.

Release withdrawal: only the releasing wrist may separate from the named released specimen while an existing overlap remains; each sampled motion must increase clearance. The exception expires at full separation. All other body and elbow checks remain active. Stowing, new grasp, commanded flight, stateless path planning and saving/loading are restricted during this transient preview state; direct guarded joint movement clears it. The specimen stays at its released position and no mass is credited. Native and compiled Godot smoke tests cover withdrawal on both arms and subsequent collision rejection.
