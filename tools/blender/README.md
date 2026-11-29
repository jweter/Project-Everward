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
