# Modular asset production — first slice

Build with Blender 5.x (no paid services):
```powershell
blender --background --factory-startup --python-exit-code 1 --python tools/blender/build_radiator.py -- --output ./asset-preview
```
Use an isolated preview directory, not the game parts directory, until reviewed. Outputs: editable radiator_fan.blend and radiator_fan.glb. Original geometry generated in Python; no external assets. The local plane, mounting pivot, 2.45 m radius, 166 degree sweep and 11 panels follow PR #472's procedural fan. The nominal width from the sheet and the actual fallback envelope are not identical; preserve the fallback geometry initially and reconcile against the approved sheet before acceptance.

Acceptance gates:
- Run Blender successfully and verify both outputs, triangle count and socket_mount after GLB reimport.
- Review silhouette, UVs, material response and mechanical details against canonical sheets. Initial panels are solid geometry, not true mesh; no texture maps yet.
- After PR #472 merges, copy the accepted GLB into tools/godot/world-spike/parts/ and run the existing --probeshot and --spaceshot captures plus core suite.
- Confirm both mounted fans align, gameplay remains unchanged, and asset evidence reports the imported part.
- Retain procedural fallback and editable source; record provenance and actual test evidence before merging production assets.

No cloud generation or scheduled tasks required.

## Static mesh batching: Prime dish and assembled preview

Verified with Blender 4.5.17 LTS (headless, two CPU threads) and Godot 4.7.2
custom build on 2026-12-28. This is preview/runtime optimization, not production
art approval. Keep the generated unbatched BLEND as the editable master; never
stage a monolithic assembly as a replaceable game part. The existing game
loader still uses individual GLBs and procedural fallbacks.

From a disposable repository checkout, set the Blender and Godot executable
paths and use a NEW evidence directory outside the game:

    $BL = "C:\IronGod\Tools\blender-4.5.17-windows-x64\blender.exe"
    $G = "C:\IronGod\Everward\runtime\godot.windows.editor.x86_64.exe"
    $E = "C:\IronGod\TestTemp\prime-batch-review-NEW"
    & $BL --background --factory-startup -t 2 --python-exit-code 1 --python tools/blender/build_radio_dish.py -- --output "$E/source"
    & $BL --background "$E/source/radio_dish.blend" -t 2 --python-exit-code 1 --python tools/blender/batch_prime_assembly.py -- --standalone-part radio_dish --output "$E/candidate"
    & $BL --background --factory-startup -t 2 --python-exit-code 1 --python tools/blender/validate_part.py -- --glb "$E/candidate/radio_dish.glb"
    & $BL --background --factory-startup -t 2 --python-exit-code 1 --python tools/blender/render_part.py -- --glb "$E/candidate/radio_dish.glb" --output "$E/renders"
    & $BL --background --factory-startup -t 2 --python-exit-code 1 --python tools/blender/check_static_batch.py
    & $BL --background --factory-startup -t 2 --python-exit-code 1 --python tools/blender/check_batch_sockets.py

Each command must exit zero. A standalone opt-in is deliberately restricted to
the explicit static module allowlist: articulated arms and unrelated unparented meshes must not be
combined. Within an assembly only static sibling leaves under the same parent
and with the same material are eligible. Arm roots, joint parents, animated,
weighted, constrained, modified, hidden or custom-property-bearing meshes
remain separate. Socket matrices, per-material triangle counts and world
vertex bounds must survive batching.

Optional all-module preview regression, still outside production:

    & $BL --background --factory-startup -t 2 --python-exit-code 1 --python tools/blender/preview_prime_modules.py -- --output "$E/parts"
    & $BL --background --factory-startup -t 2 --python-exit-code 1 --python tools/blender/build_instrument_payload.py -- --output "$E/parts"
    & $BL --background --factory-startup -t 2 --python-exit-code 1 --python tools/blender/build_radiator.py -- --output "$E/parts"
    Copy-Item "$E/candidate/radio_dish.glb" "$E/parts"
    & $BL --background --factory-startup -t 2 --python-exit-code 1 --python tools/blender/assemble_reference_modules.py -- --parts "$E/parts" --output "$E/assembly"
    & $BL --background "$E/assembly/prime_reference.blend" -t 2 --python-exit-code 1 --python tools/blender/batch_prime_assembly.py -- --output "$E/assembly-batched"
    & $BL --background --factory-startup -t 2 --python-exit-code 1 --python tools/blender/check_batch_exports.py -- --before "$E/assembly/prime_reference.glb" --after "$E/assembly-batched/prime_batched.glb"
    & $BL --background --factory-startup -t 2 --python-exit-code 1 --python tools/blender/render_part.py -- --glb "$E/assembly-batched/prime_batched.glb" --output "$E/assembly-renders" --assembly

Headless game-builder acceptance (only in the disposable checkout; require an
empty parts directory aside from .gitkeep, never overwrite an existing asset):

    $P = (Resolve-Path tools/godot/world-spike).Path
    Copy-Item "$E/candidate/radio_dish.glb" "$P/parts/"
    Copy-Item tools/blender/check_radio_dish_runtime.gd "$P/"
    & $G --headless --path "$P" --import
    & $G --headless --path "$P" --script res://check_radio_dish_runtime.gd

The check instantiates the real Prime builder and requires exactly the modeled
dish, no ignored parts, four dish meshes, a mount at zero and boresight at
(0, 2.87, 0) in Godot coordinates. Missing GLB must fail exit 1 (procedural
fallback); restore it and expect exit 0. This is not a graphical --probeshot
or gameplay repair/evolution acceptance.

Measured results (Azathoth, 2026-12-28):

| Output | Meshes before / after | Triangles | Sockets |
| --- | ---: | ---: | ---: |
| Standalone radio dish | 165 / 4 | 3,420 | 2 |
| Reference assembly with optimized dish | 1,498 / 80 | 62,348 | 34 |

The dish source hash was unchanged; GLB re-import retained the four materials,
same bounds, and sockets. Three 640x640 before/after renders differed by at
most one 8-bit RGB level per channel. The assembly GLB comparison retained
four arm roots (nine meshes each), both radiator roots, all 34 socket matrices,
per-material triangle counts and actual vertex bounds. The real Godot builder
reported modelled=[radio_dish], ignored=[], and both socket positions; removing
the candidate produced exit 1 and restoring produced exit 0. Final repeated
exports matched the earlier tested GLB SHA-256 hashes byte-for-byte.

The assembled preview length is 18.525 m: the six nominal axial modules sum
to 16.50 m before the separate 0.90 m instrument head and nozzle. The overall
15.80 m envelope in the dimension reference is unresolved here; preserve
individual dimensions and reconcile mating overlap/overall envelope explicitly
before production. For the previous slice, the latest owner exploded image (EEBC743D-4061-4A6E-919B-
746B7EE4DBAA, WEBP attachment) was inspected; that preview showed the
major topology, but its uniform, lighter barrel structures and simplified
optical/mechanical features do not meet the dark detailed design. Two
radiators and four separate manipulators in this preview are not a claim that
every part is accepted or that all four are articulated in the live game.
Retain the source and record visual, socket, repair/replacement/evolution and
full-game acceptance before any production promotion.

## Differentiated Prime reference candidate (2026-12-28)

Reproduce in a fresh isolated evidence directory using Blender 4.5.17 LTS.
Generate all parts as in the optional all-module regression above; keep the
editable source BLENDs. Inspect the exact owner exploded reference and the
orthographic sheets, then run:

    & $BL --background --factory-startup -t 2 --python-exit-code 1 --python tools/blender/check_prime_fidelity.py -- --parts "$E/parts"
    $names = @("optical_telescope","front_instrument_head","computation_core","reactor_module","material_storage","propulsion_module","engine_bell","instrument_payload","radiator_fan")
    foreach ($n in $names) {
        & $BL --background "$E/parts/$n.blend" -t 2 --python-exit-code 1 --python tools/blender/batch_prime_assembly.py -- --standalone-part $n --output "$E/runtime"
        if ($LASTEXITCODE) { throw "Batch failed: $n" }
        & $BL --background --factory-startup -t 2 --python-exit-code 1 --python tools/blender/check_batch_exports.py -- --standalone --before "$E/parts/$n.glb" --after "$E/runtime/$n.glb"
        if ($LASTEXITCODE) { throw "Reimport comparison failed: $n" }
    }
    Copy-Item "$E/parts/manipulator_arm.glb","$E/parts/radio_dish.glb" "$E/runtime/"

Run the assembly comparison and assembly render commands above. Validator socket
positions are imported part/assembly-world coordinates, not parent-local
coordinates. Geometry bounds are calculated from transformed vertices.

In a disposable game checkout with no existing GLBs, stage the ten runtime
parts (exclude front_instrument_head, which is not yet routed by the game).
Never stage the monolithic assembly and never overwrite production parts.

    $P = (Resolve-Path tools/godot/world-spike).Path
    $runtime = $names | Where-Object { $_ -ne "front_instrument_head" }
    $runtime += @("manipulator_arm","radio_dish")
    foreach ($n in $runtime) {
        if (Test-Path "$P/parts/$n.glb") { throw "Existing part: $n" }
        Copy-Item "$E/runtime/$n.glb" "$P/parts/"
    }
    Copy-Item tools/blender/check_prime_reference_runtime.gd "$P/"
    & $G --headless --path "$P" --import
    & $G --headless --path "$P" --script res://check_prime_reference_runtime.gd

Require the exact ten modeled names, zero ignored, independent motion of two
stowed rigs, and preservation of two native-owned four-mesh active arm visual
arrays. An older arm GLB lacking the joint chain must fail that acceptance while
the procedural stowed fallback works; restore the current GLB and retest.

Azathoth measured: 1,616 -> 137 assembly meshes, 78,336 triangles unchanged,
34 socket matrices, four arms each with 21 meshes and both radiator roots.
Nine standalone batches retained actual bounds, socket matrices and
per-material triangles. Six axial module detail/envelope checks plus nested
arm articulation passed. The tool socket reports (2.7, 0, -0.13) m in arm
coordinates, not the misleading parent-local (0.32, 0, -0.03) m. Godot 4.7.2
import and actual builder test passed, old-arm rejection failed acceptance
as expected, and restored arm passed again. The disposable project lacks
the compiled native GDExtension: this verifies the visual builder, not the
full native simulation or repair/evolution gameplay.

Current candidate vertex bounds (width/length/height): 5.2826 / 18.525 /
7.3733 m. Sheet 03 calls for 7.80 deployed width, 15.80 length and 6.70 height.
Arm posture and deployment envelope still need reconciliation. The six axial
nominal dimensions sum to 16.50 m; 0.90 m head length is a preview assumption
and nozzle extends 1.10 m, plus rim. Resolve mating overlap/nesting and reach
before production; do not scale the parts silently. Visual review confirms
distinct internal modules, dark alloy, bronze accents, four manipulators,
two radiator fans, dish and optical boom. Surface detail, hardened mechanical
interfaces, radiator fidelity and final material quality remain incomplete.
The user-supplied future specialized versions and builder bot are separate
future design references, not changes to this Prime candidate.
