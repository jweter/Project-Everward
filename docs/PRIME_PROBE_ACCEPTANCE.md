# Prime Probe A — engineering build specification and acceptance gates

**Status:** Working design/acceptance contract; **not** a release certificate or approved production art.
**Reference baseline:** 2026-11-29 user-supplied *Deep Space Research Probe — Exploded View*, Configuration A (Science / Research).
**Canonical implementation:** [Project Everward](https://github.com/jweter/Project-Everward), Godot presentation plus engine-independent simulation.

**Claude 3D source and hardware-level modularity:** [owner-selected Blender source conversion and independent solar tracking](PRIME_CLAUDE_SOURCE_MODULARITY.md). It adds stable replacement slots below each major module and two independently rotating solar fan pivots; it does **not** certify finished in-game power/repair integration.
**Existing pipeline:** [Blender README](../tools/blender/README_PIPELINE.md) and [probe import contract](PROBE_MODEL_IMPORT.md).

## Reference ownership and interpretation

The owner-provided JPEG `EEBC743D-4061-4A6E-919B-746B7EE4DBAA.jpeg` is the **visual authority**; the earlier orthographic sheet is a dimensional cross-check. These images are supplied privately and **must not be committed to this public repository** without explicit permission and a provenance/licensing decision. The illustration's NASA/JPL labels are part of concept art, not evidence of institutional authorship or endorsement. Reviewers need separate authorized access to the image; file-name acknowledgement is not visual inspection.

The player **is** this evolving machine. Preserve hardware replaceability for Fix_It repair → replacement → upgrades → redesign → evolution. The initial Prime scientific explorer is a *starting configuration*, not an immutable spacecraft hull.

## Physical configuration and dimensional constraints

| Reference element | Nominal dimension or count | Acceptance notes |
|---|---|---|
| Forward sensor/telescope boom | L 2.70 m; diameter 1.20 m | Forward aperture visible; mounts to front instrument head |
| Front instrument head | Diameter 2.10 m | Sensor lenses and four manipulator root sockets |
| Manipulator arms | Exactly **4**, each L 2.70 m; reach from hull 5.20 m | Independently articulated; sample arm noted as 1.80 m |
| Computation core | 2.10 × 2.20 × 2.20 m (L/W/H) | Distinct protected metallic drum |
| Reactor | 2.30 × 2.20 × 2.20 m | Distinct reinforced power module |
| Radiator arrays | Exactly **2**, each L 4.90 m × W 4.40 m | Above and below main spine; articulated mounts |
| Instrument payload | 4.20 × 2.10 × 2.10 m | Open truss with visible equipment and pressure vessels |
| Material storage | 2.40 × 2.10 × 2.10 m | Separately replaceable cargo hardware |
| Propulsion module | L 2.80 m; diameter 2.10 m | Separate from engine |
| Primary engine | Nozzle diameter 1.60 m | **Hollow**, open exhaust, not capped discs |
| Complete assembly | Target 15.80 m longitudinally | Verify actual measured bounds after assembly |
| Orthographic cross-check | Max deployed width 7.80 m; max height 6.70 m | Verify orientation, datum and folded/deployed state |
| Dish | Orthographic target diameter 2.60 m | Distinct mounted dish on boom |

**Known conflicts, not permission to rescale:** The six specified axial lengths (boom, computation, reactor, payload, storage and propulsion) already total **16.50 m**, before adding the front instrument head or exposed nozzle. The 2.70 m per-arm length and 5.20 m stated reach are not directly interchangeable. Define forward/aft mating datums, buried interfaces, overlap lengths, deployed poses and the meaning of each external bounding dimension. Record any incompatible values and seek an owner design decision if geometry would materially depart from the image. **Never silently scale, clip, or stretch** components to force 15.80 m.

The sheet shows **two radiator fans** (dorsal + ventral), **not four solar wings**. The existing gameplay power/solar hardware is a separate functional requirement: retain it explicitly and reconcile its scene nodes, sockets, visuals and collision instead of silently deleting it or relabeling radiators as solar panels.

## Modular assembly contract

Expected independent assembly roots: **15** = seven axial sections (forward boom, head, computation, reactor, payload, storage, propulsion) + engine nozzle + four arms + two radiators + one dish. Confirm against the actual Blender object tree and Godot scene.

- Each replaceable axial module has stable `socket_fwd` and `socket_aft` mating datums, or an explicitly documented alternate interface.
- Each appendage has a `socket_mount` pivot; arms additionally expose tool/end-effector sockets. Preserve motion joints and articulated rotations.
- Batch **static geometry within individual modules**; never batch replaceable roots together or bake articulated arms into an uneditable static mesh.
- One editable `.blend` and one validated `.glb` per shippable module; local metre scale and export axes must match observed Godot import, not just source comments.
- Use the nine named material families from `PROBE_MODEL_IMPORT.md`; validate embedded images, UV maps, normal, roughness and metallic channels after GLB reimport.
- Preserve a damaged/fallback procedural representation and Fix_It repair/replacement interfaces throughout upgrades.

## Repeatable development and acceptance pipeline

All output is first generated in a unique **isolated candidate workspace**; no generator or test may overwrite approved files or `world-spike/parts/` as a side effect.

1. **Audit ownership and current PRs** — check paginated reviews and current head CI; respect SQLite/MCP claims, active worktrees and running Blender sessions.
2. **Generate** — from clean checkout with pinned Blender/Godot versions; capture exact command, source commit, input references, material names, mesh/triangle counts, socket transforms and output paths.
3. **Validate** — save editable BLEND, export GLB, independently reimport GLB in a clean Blender process, inspect node/material/texture bindings and log every warning.
4. **Assemble and compare** — load exact modular GLBs at socket transforms; render front three-quarter, side, top and underside plus close-ups of **radiators, telescope, arms, truss and hollow nozzle**. Compare with the privately supplied reference and earlier orthographic dimensions. An export log is **not** a render comparison.
5. **Optimize** — preserve triangle counts and material equivalence where intended, all sockets and independent motion pivots; compare batched vs. unbatched render results under identical cameras and lighting. Resolve glTF sampler conflicts rather than suppress warnings.
6. **Stage only approved candidates** — run the existing Blender pipeline's opt-in `--stage` and Godot `--headless --import` checks in an isolated test copy; **do not stage into the production game before artistic acceptance**.
7. **Godot acceptance** — check actual part scene/manifest showing the model loaded (not procedural fallback), orientation, scale, collisions, performance, persistence and gameplay sockets. Exercise relevant Fix_It replacement/repair behavior.
8. **Merge guarded** — current-head required CI passed, review threads resolved after verified correction, branch protection satisfied, squash merge where appropriate, and GitHub confirms MERGED with the merge SHA.

A **preview tool** can be merged after its own tested, stated acceptance criteria without claiming that its generated art is production-ready. Avoid a backlog of disconnected previews; use and extend the documented [end-to-end asset pipeline](../tools/blender/README_PIPELINE.md).

## PR-by-PR tracking (check live state; these are work scopes)

- [ ] [#482 — instrument payload](https://github.com/jweter/Project-Everward/pull/482): compare the open truss and interior equipment against reference; verify BLEND/GLB, sockets and Godot acceptance.
- [ ] [#483 — remaining modules](https://github.com/jweter/Project-Everward/pull/483): hollow objective shroud **and** engine, generator reproducibility, eight modules, GLB reimport and visual comparison.
- [ ] [#484 — exploded modular assembly](https://github.com/jweter/Project-Everward/pull/484): reconcile 18.525 m length / 5.31 m width / 8.595 m height preview bounds with stated design constraints **without silent distortion**.
- [ ] [#485 — module batching](https://github.com/jweter/Project-Everward/pull/485): resolve sampler warning, independently reimport and compare renders, preserve 34 reported sockets and articulation.
- [ ] **Unified integration:** clean-checkout generation → render evidence → independent reimport → Godot manifest showing modeled assets → actual playable probe.
- [ ] **Functional completion:** Fix_It damaged awakening → scan → mine → material storage → repair/replace → restored mobility, with saved-state and energy/material accounting tests.

#482's code and any other code-only preview PR may already be merged: **the checkbox is for artwork/runtime acceptance, not PR merge status**. This document does not close tasks automatically. Review PRs and issues as the live source of operational status.

## Evidence record for every acceptance

| Field | Required evidence |
|---|---|
| Repo and toolchain | Main/head SHA; Blender and Godot versions; command and exit code |
| Geometry | Mesh/triangle counts, per-module bounds, 15-root assembly tree, socket transforms |
| Materials | Named families, textures, sampler/normal/roughness verification and warnings |
| Renders | Actual files with paths for three-quarter/side/top/underside and details |
| Visual review | Explicit reference agreement, recorded deviations and owner's art signoff |
| Godot | Headless import logs; modeled-vs-fallback manifest; runtime/collision test output |
| Merge | PR URL; current-head check statuses; thread resolution; confirmed merge SHA |

**Not done means not done:** no screenshots from an earlier commit presented as current, no generic spacecraft substitutes, no hidden untracked temp dependency, no implicit artistic approval from green CI, and no unauthorized change to budgets, protections, automation schedules or other agents' ownership.
