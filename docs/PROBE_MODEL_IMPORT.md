# Importing probe models

> **2026-11-29 update:** This page records the original procedural-to-GLB import contract and includes historical statements about the asset backlog. For the current Prime Probe A visual specification, **four** manipulator assemblies, **two** dorsal/ventral radiator assemblies, dimensional conflicts, and release gates, see [Prime Probe engineering acceptance](PRIME_PROBE_ACCEPTANCE.md). Check current PRs and Godot manifests before interpreting older statements such as "There is no file today" or "the probe places two" arms as live facts. The owner-supplied reference image stays outside this public repository.

Owner question, 2026-11-28: *"What types of file is the probe 3d object? I hope it can be modular so we can
upgrade and build new bits and replace bits easy."*

## There is no file today

The probe is not a 3D asset. It is **generated at runtime by code** —
`tools/godot/world-spike/probe_mark1.gd` builds every module, strut and radiator panel from the figures on
the canonical sheets each time the game starts. There is nothing to open in Blender and nothing to export.

That was a deliberate choice and it still has one real advantage: changing a dimension is a reviewable
one-line diff, and the geometry can never drift out of step with the drawing. Its limit is equally real —
primitives cannot produce the panel breaks, fasteners and surface language of sheet 07, which is why the
build reads as a good blockout and not as the photograph.

## The format to use: glTF 2.0 binary (`.glb`)

One file carries meshes, materials, texture images and the node hierarchy, and Godot imports it natively
with no conversion step and no extra tools.

| Format | Verdict |
|---|---|
| **`.glb`** (glTF 2.0 binary) | **Use this.** Native, self-contained, PBR materials survive the trip. |
| `.gltf` + separate files | Works, but a folder of loose files per part is easy to break. |
| `.blend` | Imported only if Blender is installed on the machine doing the import. Fine as the *source*, not as the thing we ship. |
| `.fbx` | Needs a converter and carries unit/axis surprises. Avoid. |
| `.obj` | Geometry only — no hierarchy, no sockets, no PBR materials. Not enough. |
| `.dae` | Legacy. No reason to choose it. |

Keep the `.blend` as the editable source; export a `.glb` per part for the game.

## Modular by part, not one probe

This is the important half of the question. Do **not** build one model of the whole probe. Build **one file
per part**, because an upgrade is then a file swap rather than a re-model, and parts can arrive one at a
time instead of all at once.

The parts, matching what the code already builds and the sheet's own names:

| File | What it is |
|---|---|
| `optical_telescope.glb` | Forward barrel and aperture |
| `computation_core.glb` | Computation drum |
| `instrument_payload.glb` | The open lattice bay |
| `reactor_module.glb` | Reactor drum (the first big upgrade) |
| `material_storage.glb` | Cargo drum |
| `propulsion_module.glb` | Aft section |
| `engine_bell.glb` | Nozzle and thruster ring |
| `radiator_fan.glb` | **One** fan; the probe places two |
| `radio_dish.glb` | Reflector, mast and feed |
| `manipulator_arm.glb` | **One** arm; the probe places two, and the simulation poses them |
| `particle_boom.glb` | The long forward boom |
| `solar_array.glb` | The opening's power source, pre-reactor |

Each part is independent. A `reactor_module_mk2.glb` dropped in beside the first is a new upgrade tier, and
nothing else has to change.

## Conventions every file must follow

These are not style preferences — the loader relies on them.

**Units and transform**
- Metres. Scale must be **applied** (object scale 1.0), rotation applied, so the file measures what it says.
- Godot axes: **+Y up, −Z forward**. The probe's long axis runs along Z with the **nose toward −Z**.
- Dimensions come from `03_dimensions_and_scale`; the authoritative figures are also the constants at the
  top of `probe_mark1.gd`, which is the shorter thing to check against.

**Origin**
- Put each module's origin at its **forward mating face**, not its centre, so modules stack by position
  alone and a longer replacement part does not shift everything behind it.
- Put an arm's or fan's origin at its **mounting pivot**, because that is the point the simulation rotates
  about.

**Sockets**
- Add an Empty (glTF node, no mesh) for every attachment point, named `socket_<name>`:
  `socket_aft`, `socket_fwd`, `socket_mount`, `socket_tool`.
- The loader reads these by name. Gameplay attaches to a socket and never reaches into mesh internals, which
  is what lets a part be replaced without touching game code.

**Materials**
- Name each material for its family from `07_materials_and_surface_detail`: `machined_alloy`,
  `blasted_panel`, `ceramic_tile`, `composite`, `radiator_mesh`, `optics`, `engine_metal`, `bronze_accent`,
  `steel_joint`. Matching names let the game swap a whole family at once — damaged, iced, scorched.
- PBR set: albedo, normal, and an ORM/roughness-metallic map. 2048 px is plenty per part; 4096 only for a
  hero part.
- **A warning worth repeating:** sheet 07's values are near-pure metals, and this project has no reflection
  probe yet. Literal sheet values render **black** here. `probe_mark1.gd` documents the adjusted figures and
  why. Author to the sheet, and expect the in-game material to be lifted until image-based lighting exists.

**Budget and hygiene**
- Roughly 15k–40k triangles per module, 60k for a hero part. The whole probe wants to stay under ~300k.
- Apply modifiers. No n-gons. No cameras, lights or armatures in the file unless the part is animated.
- One UV set, no overlapping islands except deliberate mirroring.

## Your options

| | Cost | What it gets you |
|---|---|---|
| **1. Blender yourself** | Free, your time | Full control; the sheets are good enough to model straight from. Blender is a download, so it needs your say-so before anything is installed. |
| **2. Commission a modeller** | Money | Hand over the sheets plus this page; the spec is written to be handed over as-is. |
| **3. Kitbash / greeble pack** | Small | Buy a hard-surface detail pack and assemble parts from it. Fast route to sheet-07 density. Licensing needs checking for a public repo. |
| **4. Stay procedural** | Free | Keeps improving, never reaches the photograph. |
| **5. Hybrid — recommended** | Free to start | Procedural stays as the fallback; real parts replace it **one file at a time** as they are made. |

**Recommended: 5.** The loader (`probe_parts.gd`) prefers `res://parts/<name>.glb` when the file exists and
falls back to the procedural build when it does not. Nothing has to be finished for the game to keep
running, there is no big-bang import, and each part improves the probe the moment it is dropped in.

If you want the biggest visible gain first, do them in this order: **radiator fan**, **radio dish**,
**computation core**. The fans are the signature silhouette, the dish is the most-seen small part, and the
drums repeat along the whole spine.

## Dropping a part in

1. Export the part as `.glb` under `tools/godot/world-spike/parts/` — for example
   `parts/radiator_fan.glb`.
2. Start the game. No code change is needed; the loader picks it up.
3. Check it: `--probeshot` renders the sheet's six views, and `--spaceshot` renders it under hard vacuum
   light with stars and a lit body. Compare against `02_orthographic_six_view` panel for panel.
4. If a part looks misplaced, the cause is almost always the origin or the axis convention above.

The procedural version stays in the repository as the fallback, so a missing or broken file degrades the
probe's looks and never stops the game.
