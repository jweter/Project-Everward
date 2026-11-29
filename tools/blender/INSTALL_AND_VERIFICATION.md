# Blender on Azathoth — installation and pipeline verification

Owner assignment, 2026-11-29: obtain a working Blender, verify headless Python for ChatGPT and Iron God,
execute the radiator generator from PR #473, validate the outputs, and record the evidence. The objective is
a reusable autonomous asset pipeline, not merely a working install.

## Why winget failed, and what it was not

`winget install BlenderFoundation.Blender` failed for both 5.3.0 and 4.5.5 with HTTP 403 (0x80190193).

The cause is **not** a network block, a proxy, missing credentials or a broken winget source. Fetching
`https://download.blender.org/release/` directly returns:

```
HTTP/1.1 403 Forbidden
Cf-Mitigated: challenge
<title>Just a moment...</title>
```

That is a **Cloudflare bot challenge** on Blender's own download host. winget streams the installer from that
host, so the challenge rejects it and winget surfaces the 403. No winget setting fixes this, and the
challenge was **not** bypassed or defeated — the owner's instruction was explicit that security protections
stay up, and defeating bot detection is off limits regardless.

The supported route is Blender's **official mirror network**, which is not behind the challenge. All four
mirrors answered 200:

| Mirror | Status |
|---|---|
| `ftp.nluug.nl/pub/graphics/blender/release/` | 200 — used |
| `mirror.clarkson.edu/blender/release/` | 200 |
| `mirrors.dotsrc.org/blender/blender-release/` | 200 |
| `mirror.freedif.org/blender/release/` | 200 |

## What is installed

| | |
|---|---|
| Version | **Blender 4.5.17 LTS** (latest 4.5 LTS patch; build date 2026-11-24) |
| Package | `blender-4.5.17-windows-x64.zip`, 398,351,060 bytes (380 MiB) |
| Source | `https://ftp.nluug.nl/pub/graphics/blender/release/Blender4.5/` |
| SHA-256 | `282b9bfc14065d6341c0d70d83992f80bde09d99e0099bff260c94bbec93803d` |
| Verified | Yes — computed hash matches Blender's published `blender-4.5.17.sha256` |
| Install path | `C:\IronGod\Tools\blender-4.5.17-windows-x64\blender.exe` |
| Install type | **Portable zip.** No installer, no admin rights, no registry writes, no PATH change. |
| Bundled Python | 3.11.15 |

Portable was chosen deliberately: it needs no elevation, it can be removed by deleting one folder, and the
exact build in use is named by its path, so evidence can never be ambiguous about which Blender produced an
asset. It lives under `C:\IronGod\` with the other build tooling, which is Norton-excluded.

## Verified capabilities

Headless Python, which is what ChatGPT and Iron God need — no GUI, no interactive session:

```powershell
C:\IronGod\Tools\blender-4.5.17-windows-x64\blender.exe --background --factory-startup `
  --python-exit-code 1 --python <script.py> -- <args>
```

| Capability | Result |
|---|---|
| `bpy` available headless | 4.5.17 LTS, Python 3.11.15 |
| Create geometry | cylinder: 32 verts, 18 polys |
| Modify and inspect | normals, triangulation, polygon counts |
| glTF exporter present | `bpy.ops.export_scene.gltf`, `io_scene_gltf2` enabled |
| Render | EEVEE Next, 960x540 PNG written |

`--python-exit-code 1` matters for automation: without it a failing script still exits 0 and a broken asset
looks like a success.

## PR #473's generator: execution and validation

Run in an isolated workspace, **not** the game's parts directory, as #473's README requires:

```powershell
C:\IronGod\Tools\blender-4.5.17-windows-x64\blender.exe --background --factory-startup `
  --python-exit-code 1 --python tools/blender/build_radiator.py -- --output <workspace>/asset-preview
```

Result: `ASSET_BUILT radiator_fan triangles=5844 panels=11`, exit 0.

| Output | Size |
|---|---|
| `radiator_fan.blend` | 1,790,133 bytes |
| `radiator_fan.glb` | 519,532 bytes |

### GLB reimport validation

The acceptance gate #473 asks for. Reimported into a clean Blender scene:

| Check | Result |
|---|---|
| Objects | 202 (201 meshes, 1 empty) |
| Triangles | 5,844 — within the 40k budget the script enforces |
| `socket_mount` survives export | **yes**, at (0.000, 0.000, 0.000) |
| Material names | `machined_alloy`, `bronze_accent`, `radiator_mesh` — all sheet-07 families |
| Extent (Blender, Z-up) | X 3.364, Y 4.891, Z 0.440 |
| Bounds | min (−0.900, −2.446, −0.220), max (2.464, 2.446, 0.220) |

### The axis contract holds

This is the check that decides whether #473's output actually fits #472's loader, and it is easy to get
wrong in a way nothing else catches.

glTF exported with `export_yup=True` maps Blender `(x, y, z)` to `(x, z, −y)`. So the Godot extents are
**X 3.364, Y 0.440, Z 4.891** — flat in XZ, thin in Y. PR #472's procedural fan lays its panels out in local
XZ with thickness along Y. They agree.

The dimensions agree too: bounds reach ±2.446 against #472's `span = RADIATOR_LENGTH_M * 0.5 = 2.45`, and
the mount shaft runs to −0.900, matching the fallback's `_strut(fan, ZERO, Vector3(-0.90, 0, 0))`.

## End-to-end: the asset in the running game

| Step | Evidence |
|---|---|
| Copy GLB to `tools/godot/world-spike/parts/radiator_fan.glb` | — |
| `--probeshot` | `PASS 7 views`, but manifest `modelled=0/12` |
| **`godot --headless --path . --import`** | creates `radiator_fan.glb.import` and `.godot/imported/*.scn` |
| `--probeshot` again | `PASS 7 views`, manifest **`modelled=1/12 modelled=[radiator_fan]`** |

### The import step is mandatory, and was the one real pipeline gap

A `.glb` dropped into `parts/` is **invisible to `ResourceLoader`** until Godot imports it. Without the
import pass the loader correctly reports the part as missing and silently uses the procedural fallback —
the game looks fine, `--probeshot` passes, and the new asset is simply not there. Any automated pipeline
must run the import step between producing a `.glb` and rendering acceptance shots, or it will report
success for work that never loaded.

The parts manifest in every run's evidence is what makes this visible: a render cannot tell you whether it
is showing real art or the fallback, but `modelled=1/12 modelled=[radiator_fan]` can.

## Reproducing the whole pipeline

One command does all four steps below, and is the route to prefer:

```powershell
python tools/blender/run_pipeline.py --parts radio_dish --stage --accept
```

The stages are spelled out here because each one is separately verifiable, and because the radiator
generator used for the measurements above (`build_radiator.py`) belongs to #473 and is **not on this
branch** -- substitute any generator in `tools/blender/`.

```powershell
$BL = "C:\IronGod\Tools\blender-4.5.17-windows-x64\blender.exe"
$GODOT = "C:\IronGod\TestTemp\godot-spike\godot-voxel\godot.windows.editor.x86_64.exe"
$SPIKE = "tools/godot/world-spike"

# 1. Generate
& $BL --background --factory-startup --python-exit-code 1 `
     --python tools/blender/build_radio_dish.py -- --output ./asset-preview

# 2. Stage (only after review -- see #473's acceptance gates)
Copy-Item ./asset-preview/radio_dish.glb "$SPIKE/parts/radio_dish.glb"

# 3. Import -- REQUIRED, see above
& $GODOT --headless --path $SPIKE --import

# 4. Accept
& $GODOT --path $SPIKE -- --probeshot  --out=<dir>
& $GODOT --path $SPIKE -- --spaceshot  --out=<dir>
& $GODOT --path $SPIKE -- --visualtest --out=<dir>
```

**`--out=<dir>`, joined by the equals sign.** `main.gd` matches `a.begins_with("--out=")` and nothing else, so
a split `--out <dir>` is ignored without complaint and the run writes to the default `user://spike_out`.
Anything then reading the directory you asked for finds it empty, or finds a previous run's results and
reports them as this one's.

Check `metrics.txt` for the `probe parts modelled=` line to confirm the asset actually loaded. Note that
`--visualtest` does not print that line; `--probeshot` does.

## Findings for PR #473

1. **The generator works and its geometry is correct.** Span, sweep, panel count, mount shaft and
   `socket_mount` all match #472's fallback, and the axis contract is right. This is a genuinely reusable
   slice.
2. **The import step is missing from the README.** Without it the acceptance gates pass while testing the
   fallback. Added above.
3. **The panel material diverges from the sheet and from #472.** `build_radiator.py` uses
   `radiator_mesh = (0.075, 0.085, 0.095)`, a dark grey-blue. Sheet 07 panel 5 describes a Kapton-like
   substrate with metallic traces, and #472's palette uses `(0.330, 0.182, 0.112)` — copper. The rendered
   fan is grey where the drawing is copper. Geometry is not affected; this is a material value to reconcile
   before the asset is accepted.
4. **Material values will need the same lift #472 documents.** This project has no reflection probe, so
   near-pure metal values render black in Godot. `probe_mark1.gd` records the adjusted figures and why.

## Blender MCP

**Installed, not started.** The owner directed on 2026-11-29 that MCP be set up alongside the headless
pipeline; `tools/blender/MCP_SETUP.md` records what is installed, the audit of its eight external asset
services (all off by default, three of them paid), and the one command left for the owner to run.

It does not replace the headless route and the pipeline does not depend on it: the addon is a socket server
inside a **running GUI Blender**, so an agent can only use it while someone has Blender open. Unattended
production uses `blender --background --python`, which needs no GUI, no socket, no third-party package and
no network.
