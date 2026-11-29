# Prime solar collectors: runtime and visual contract (2026-11-29)

**Status:** procedural/Godot interface integration only; **not** approved production artwork, a complete physical solar model, or finished playable solar-power acceptance. This builds on merged PRs #488–#490 and Claude Code's in-progress two-axis simulation/runtime PR #491.

## Independently replaceable hardware

- `solar_array_dorsal` and `solar_array_ventral` are separate from **thermal radiator fans** (`radiator_port`, `radiator_starboard`); neither is an alias for the other.
- Each solar assembly has its own `solar_tracker_roll` about the hull spine, followed by `solar_tracker_tilt` offset to the collector's physical hub, four named collector-section nodes with `socket_component_*` empties, and separate motor sockets.
- The procedural modules are blockout/fallback hardware. Full production GLB source, texture materials, clearance and articulated collision still require visual signoff and integration testing.
- The simulation's starting solar collision centres are `(-0.94, 0, +/-2.35)` (simulation X/Y/Z). The existing `main.gd::_sim_to_godot` mapping is `(x,y,z)->(y,z,-x)`, therefore both rendered collector hubs start at **Godot `(0,+/-2.35,+0.94)`**.
- The roll pivot must be at the **hull centreline**, not at the collector hub. Otherwise the physical collision centre moves with sunlight while the rendered collector spins at a stationary point.
- A **positive** simulation gimbal of **+90 degrees** moves the initially **upper** collector to **PORT (Godot negative X)**. The Godot visual adapter intentionally negates simulation roll and tilt angles because the existing world-axis bridge is a **reflection** (determinant -1).

## Native interface and clock ownership

The only valid motor state comes from the C++/GDExtension simulation API described by Claude's #491:

```gdscript
sim.fit_mark1_solar_arrays()
sim.set_solar_star(sim_sun_direction, irradiance_w_per_m2, occlusion)
var state: Dictionary = sim.get_solar_state()
# state["dorsal"], state["ventral"] each carry gimbal_rad, tilt_rad,
# tracking, deployed; state also carries generation_w
```

`SolarRuntimeBridge.sync_from_sim()` reads each side independently **after** `sim.advance_ticks()`; `SolarFanVisual.apply_authoritative_pose()` then drives the visual roll/tilt nodes. The visual code never computes sunlight tracking, chooses a motor angle or applies thrust. Missing native methods, missing records or invalid angles result in zero/partial updates rather than invented motor positions. No duplicate physics model is introduced in Godot.

**Legacy safety:** ordinary player/test modes do not auto-fit panels or alter power assumptions. `--solar-demo` explicitly configures the authoritative simulation with the starter-world **1 AU / 1361 W m^-2**, clear-sky, no-occlusion scenario. This is a developer mode, **not** an atmosphere, terrain-shadow or eclipse model; do not mistake the resulting watts for validated production energy accounting. This mode requires a working #491 native GDExtension build; no native output is fabricated when absent.

## Independent thermal radiator collision coverage

The first two moving collision samples (`kArraySampleA=3`, `kArraySampleB=4`) belong to the independently tracked **solar** collectors and follow the live gimbal angles. Two *additional, static* samples (`kThermalRadiatorPortSample=10`, `kThermalRadiatorStarboardSample=11`) protect the Gen-1 hull-bonded **thermal radiator** hubs at simulation `(-3.30,-1.20,0)` and `(-3.30,+1.20,0)`, mapping to Godot `(-1.20,0,3.30)` and `(+1.20,0,3.30)`. The visual radiator pivots sit ~0.10 m below these old coarse physics anchors, within the 1.0 m sample radius. This restores the pre-solar collision coverage without confusing energy collectors and heat-rejection surfaces, and preserves the same overall collision envelope limits. They do not rotate when the solar motors track.

These four appendage samples are coarse spheres, **not** precise articulated panel/finned radiator collision meshes. Full fan-span and moving fin clearance remain future production requirements; do not claim whole-surface protection or infer that an operational reactor exists in the crash survivor.

## Current validation and limitations

```powershell
$godot = "C:/IronGod/TestTemp/godot-spike/godot-voxel/godot.windows.editor.x86_64.exe"
$project = "tools/godot/world-spike"
& $godot --headless --path $project --script res://test_solar_runtime_bridge.gd
& $godot --headless --path $project --script res://test_solar_main_parse.gd
& $godot --headless --path $project --script res://test_solar_fan_visual.gd
& $godot --headless --path $project --script res://test_component_sockets.gd
```

The world-spike test verifies two independent top/bottom mounts, the above-to-port observable, two nested motor joints, eight replaceable panel sockets, a valid **simulated** native-telemetry schema, invalid telemetry fail-closed handling and zero spacecraft movement. The code also smoke-parses the real `main.gd` entrypoint.

**Native extension acceptance gate (added in #493 and passed on that current PR head, CI run 46279620824):** `tools/godot/sim-binding/project/tests/solar_native_smoke.gd` instantiates the **actual compiled EverwardSim** inside official Godot 4.7.2, fits both arrays, sets a controlled +simulation-Y sun at 1361 W/m², advances eight seconds, checks two independently deployed/tracking arrays and finite motor angles, and verifies expected 3593.04 W with neither position nor attitude altered. Complete occlusion must reduce generation to zero without steering. The existing `Godot parity` workflow runs this smoke test **after** native-vs-Godot transcript parity, so its success requires a real GDExtension build. A parse-only check against the local Godot binary is **not** native runtime evidence. The #493 GitHub parity job independently completed the real C++ extension build, native-vs-Godot transcript parity and the native solar motor/energy smoke test successfully (2026-11-29). Recheck current parent-branch CI before merging this additional collision change.

**Not established as complete gameplay acceptance:** real-world illumination/terrain occlusion and full energy ledger, motor electrical draw or damage, save/load of hardware and angle state, fully articulated production GLBs, accurate 6 m² panel area compared to the modest blockout primitives, complete solar collector collision meshes, or full-span protection of thermal radiator fins. The current coarse sphere envelope is not a production clearance certificate. Do not stage or approve final artwork from these tests alone.
