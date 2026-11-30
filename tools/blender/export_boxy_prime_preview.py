"""Export the exact box-axis-corrected reference as individually replaceable preview modules."""
import bpy
import hashlib
import json
import math
import sys
from pathlib import Path
from mathutils import Matrix, Vector

source = Path(bpy.data.filepath)
out = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
out.mkdir(parents=True, exist_ok=True)
groups = {
    "optical_telescope": ("optical_", "telescope_"),
    "computation_core": ("computation_",),
    "reactor_module": ("reactor_",),
    "instrument_payload": ("instrument_",),
    "material_storage": ("material_",),
    "propulsion_module": ("propulsion_",),
    "engine_bell": ("engine_",),
    "radio_dish": ("dish_",),
    "solar_dorsal": ("solar_wing_dorsal_",),
    "solar_ventral": ("solar_wing_ventral_",),
    "arm_port_upper": ("arm_port_upper_",),
    "arm_port_lower": ("arm_port_lower_",),
    "arm_starboard_upper": ("arm_starboard_upper_",),
    "arm_starboard_lower": ("arm_starboard_lower_",),
    "sample_arm_optional": ("sample_",),
    "sensor_boom": ("particle_",),
}
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
assert len(meshes) == 676
for o in meshes:
    assert sum(o.name.startswith(prefixes) for prefixes in groups.values()) == 1, o.name
assert not bpy.data.images
rot = Matrix.Rotation(math.pi, 4, "Z")
records = []
for name, prefixes in groups.items():
    selected = [o for o in meshes if o.name.startswith(prefixes)]
    assert selected, name
    bounds = [o.matrix_world @ Vector(c) for o in selected for c in o.bound_box]
    lo = Vector(tuple(min(v[i] for v in bounds) for i in range(3)))
    hi = Vector(tuple(max(v[i] for v in bounds) for i in range(3)))
    mounts = [o for o in selected if o.name.endswith(("_yoke", "_hub"))]
    anchor = mounts[0].matrix_world.translation.copy() if mounts else (lo + hi) / 2
    if name in list(groups)[:7]:
        anchor = Vector((0, lo.y, 0))
    original = [(o, o.matrix_world.copy()) for o in selected]
    bpy.ops.object.select_all(action="DESELECT")
    for o, matrix in original:
        o.matrix_world = rot @ Matrix.Translation(-anchor) @ matrix
        o.select_set(True)
    bpy.context.view_layer.update()
    target = out / (name + ".glb")
    bpy.ops.export_scene.gltf(filepath=str(target), export_format="GLB", use_selection=True, export_yup=True, export_extras=True)
    for o, matrix in original:
        o.matrix_world = matrix
    bpy.context.view_layer.update()
    a = rot @ anchor
    records.append({"name": name, "mesh_objects": len(selected), "renderable_meshes": sum(bool(o.data.polygons) for o in selected), "nonrenderable_objects": [o.name for o in selected if not o.data.polygons], "godot_position": [a.x, a.z, -a.y],
                    "sha256": hashlib.sha256(target.read_bytes()).hexdigest()})
manifest = {"status": "working-probe visual preview only; not starting wreck or approved flight geometry",
            "source_sha256": hashlib.sha256(source.read_bytes()).hexdigest(), "source_mesh_objects": len(meshes),
            "modules": records}
(out / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
lines = ["[gd_scene load_steps=18 format=3]", ""]
for i, item in enumerate(records, 1):
    lines.append('[ext_resource type="PackedScene" path="res://prime_preview/%s.glb" id="%d"]' % (item["name"], i))
lines += ["", '[sub_resource type="Environment" id="Environment_preview"]', 'background_mode = 1',
          'background_color = Color(0.025, 0.035, 0.06, 1)', 'ambient_light_source = 3',
          'ambient_light_color = Color(0.7, 0.75, 0.85, 1)', 'ambient_light_energy = 0.8',
          "", '[node name="WorkingProbePreview" type="Node3D"]', "",
          '[node name="WorldEnvironment" type="WorldEnvironment" parent="."]',
          'environment = SubResource("Environment_preview")', "",
          '[node name="Camera3D" type="Camera3D" parent="."]', 'position = Vector3(26, 15, 25)',
          'rotation_degrees = Vector3(-23, 46, 0)', 'current = true', 'fov = 50.0', "",
          '[node name="Key" type="DirectionalLight3D" parent="."]', 'rotation_degrees = Vector3(-35, -40, 0)',
          'light_energy = 2.5', "", '[node name="Fill" type="DirectionalLight3D" parent="."]',
          'rotation_degrees = Vector3(-25, 140, 0)', 'light_energy = 1.5', "",
          '[node name="Modules" type="Node3D" parent="."]']
for i, item in enumerate(records, 1):
    lines += ["", '[node name="%s" parent="Modules" instance=ExtResource("%d")]' % (item["name"], i),
              'position = Vector3(%.8f, %.8f, %.8f)' % tuple(item["godot_position"])]
(out / "working_probe_preview.tscn").write_text("\n".join(lines) + "\n", encoding="utf-8")
print("PRIME_PREVIEW_EXPORTED", len(records), sum(x["mesh_objects"] for x in records))
