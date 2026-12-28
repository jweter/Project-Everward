# The Everward asset pipeline

One command takes a part from Python source to rendered evidence in the running game:

```powershell
python tools/blender/run_pipeline.py --parts radio_dish --stage --accept
```

**Status: verified end to end on 2026-11-29**, once main carried both the probe rebuild (#472) and this
pipeline (#474) -- the earlier attempt ran on a branch that had the generators but not the parts loader, so
Godot did not know `--probeshot`, fell through to a default scene and drew the pre-rebuild probe.

```
[generate] ASSET_BUILT radio_dish triangles=3420 sockets=socket_boresight,socket_mount
[validate] materials=bronze_accent,ceramic_tile,machined_alloy,optics
           godot extent x=2.625 y=2.780 z=2.625
[stage]    radio_dish.glb -> world-spike/parts
[import]   godot --headless --import
[accept]   --probeshot  exit=0  modelled=1/12 ['radio_dish']
PIPELINE OK: 1 part(s)
```

`modelled=1/12 ['radio_dish']` is the line to read. The exit code alone would say the same thing if the
game had quietly drawn the procedural fallback instead.

It is built so that **adding a part is adding one file**. Drop `build_<part>.py` into `tools/blender/` and
the pipeline discovers it, generates it, validates it, stages it, imports it and accepts it with everything
else.

## What it does, and why each stage exists

| Stage | Why it is there |
|---|---|
| **1. Generate** | Runs `build_<part>.py` in Blender, headless, into an **isolated workspace** — never the game's `parts/` directory. Nothing reaches the game before it has been built and checked. |
| **2. Validate** | Reimports the `.glb` into a clean scene. Exporting and trusting the result is not validation: an exporter can drop a socket, rename a material or flip an axis, and every one of those is silent until the part is wrong in the game. |
| **3. Stage** | Copies validated `.glb` files into `parts/`. **Opt-in** (`--stage`), because the acceptance gate in #473 says assets stay out of the game directory until a human has looked at them. |
| **4. Import** | `godot --headless --import`. **Not optional** — see below. |
| **5. Accept** | Runs the game's own modes and reads the parts manifest back out of the evidence. |

**The accept stage needs PR #472.** `probe_parts.gd`, the `--probeshot` mode and the parts manifest all
arrive with the probe rebuild. On a branch without them Godot does not recognise `--probeshot`, falls
through to a default scene, draws the pre-rebuild probe, and nothing loads the staged `.glb` at all. Stages
1-4 work anywhere; stage 5 does not.

Exit code is non-zero if any requested stage fails, so this is safe to call from automation.

## The step that hides its own absence

A `.glb` sitting in `parts/` is **invisible to `ResourceLoader` until Godot imports it**. Skip the import
pass and:

- `probe_parts.gd` reports the part missing,
- the procedural fallback is used instead,
- the game looks completely fine,
- and **every acceptance gate passes** — against the fallback, not the new asset.

Measured directly on the first real asset: `modelled=0/12` before the import pass, `modelled=1/12` after,
with identical `PASS` output either side. Nothing in a rendered frame distinguishes the two.

This is why the pipeline reads the **parts manifest** rather than trusting an exit code. Every staged part
must appear by ID in each manifest-reporting acceptance mode; an unrelated previously loaded model
cannot satisfy that requirement. Missing IDs are recorded as `missing_staged` in the JSON report:

```
FAILED: staged parts not instanced in this acceptance mode: radiator
```

Modes without a manifest (such as visualtest) may still supply other evidence, but at least one
manifest-reporting mode is required when staging assets. This verifies instancing, not artistic approval.

## Writing a generator

`everward_build.py` carries the shared conventions so a generator only has to describe geometry:

```python
import everward_build as eb

def build():
    out = eb.parse_output()
    eb.new_scene()
    eb.rod("mast", (0, 0, 0), (0, 0, 1.35), 0.055, "machined_alloy")
    eb.socket("socket_mount", (0, 0, 0))
    eb.finalise("my_part", out)
```

`finalise()` applies transforms, makes normals consistent, triangulates, enforces the triangle budget,
refuses to export a part with no socket, and writes both the editable `.blend` and the `.glb`.

Three rules the helpers cannot enforce for you:

- **Build flat in Blender's XY.** `export_yup=True` maps `(x, y, z)` to `(x, z, −y)`, so XY arrives as
  Godot's XZ — which is how the procedural fallbacks lay their panels out.
- **Put the origin where the game positions the part**, which is usually a mating face or a mount pivot,
  not the centre of the mesh. The dish is positioned by its *mast base*; using the reflector centre would
  float it above the hull.
- **Use the sheet-07 family names.** The validator rejects anything outside them, because the loader and
  the fallback both key off those names.

## Materials: a deliberate divergence from the sheets

`everward_build.FAMILIES` matches the **lifted** values in `probe_mark1.gd`, not sheet 07's literal PBR
figures. Sheet 07 describes near-pure metals; this project has no reflection probe, so literal values
render **black** in Godot whatever the lighting does. Keeping the generators and the procedural fallback on
one palette is what makes a modelled part and its fallback look like the same machine.

Revisit both together when image-based lighting exists. Do not "correct" one of them alone.

## Usage

```powershell
# Everything with a generator, built and validated, nothing staged
python tools/blender/run_pipeline.py

# One part, all the way into the game
python tools/blender/run_pipeline.py --parts radio_dish --stage --accept

# Non-default tool locations
python tools/blender/run_pipeline.py --blender <blender.exe> --godot <godot.exe>
```

`--modes` selects acceptance runs (default `probeshot visualtest`); `--workspace` moves the isolated output
directory. Every run writes `pipeline_report.json` with per-part validation and the manifest from each
acceptance mode.

Blender install and provenance: `tools/blender/INSTALL_AND_VERIFICATION.md`.
Part conventions for a modeller: `docs/PROBE_MODEL_IMPORT.md`.
