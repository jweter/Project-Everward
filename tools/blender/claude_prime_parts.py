"""Extract swappable Prime components from the owner-selected Claude Blender source.

SOURCE: assets/prime_gen1/source/probe001cl.blend (sha256 pinned below).
Do not modify the source. Output one editable .blend + one .glb in an
isolated candidate directory, and retain each mesh/material exactly as authored.

Example:
 blender --background --factory-startup assets/prime_gen1/source/probe001cl.blend \
   --threads 1 --python-exit-code 1 --python tools/blender/claude_prime_parts.py -- \
   --part computation_core --output C:/IronGod/TestTemp/prime-core-candidate

Current output is a modular geometry preview, NOT approved production art.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import math
import sys
from pathlib import Path

# Blender's --python does not consistently add the script directory to sys.path.
sys.path.insert(0, str(Path(__file__).resolve().parent))

SOURCE_SHA256 = "260f0a348e41ec2cc71393c2b8bc0b37c664a05db108c70ab36b92a16f9651fa"

# Fixed source-specific split: if source geometry changes, the map and tests must
# be updated deliberately, not silently choose a new module boundary.
PREFIXES = {
    "optical_telescope": ("optical_telescope", "telescope_"),
    "computation_core": ("computation_core",),
    "reactor_module": ("reactor_module",),
    "instrument_payload": ("instrument_payload",),
    "material_storage": ("material_storage",),
    "propulsion_module": ("propulsion_module",),
    "engine_bell": ("engine_",),
    "radio_dish": ("dish_",),
    "radiator_dorsal": ("solar_wing_dorsal_",),
    "radiator_ventral": ("solar_wing_ventral_",),
    "arm_port_upper": ("arm_port_upper_",),
    "arm_port_lower": ("arm_port_lower_",),
    "arm_starboard_upper": ("arm_starboard_upper_",),
    "arm_starboard_lower": ("arm_starboard_lower_",),
    "sample_arm_optional": ("sample_arm_",),
    "sensor_boom": ("particle_",),
}

EXPECTED_MESHES = {
    "optical_telescope": 75, "computation_core": 73, "reactor_module": 73,
    "instrument_payload": 113, "material_storage": 73,
    "propulsion_module": 73, "engine_bell": 48, "radio_dish": 27,
    "radiator_dorsal": 19, "radiator_ventral": 19,
    "arm_port_upper": 8, "arm_port_lower": 8,
    "arm_starboard_upper": 8, "arm_starboard_lower": 8,
    "sample_arm_optional": 8, "sensor_boom": 2,
}
AXIAL = {"optical_telescope", "computation_core", "reactor_module",
         "instrument_payload", "material_storage", "propulsion_module"}


def classify(name: str) -> str:
    matches = [part for part, patterns in PREFIXES.items()
               if any(name.startswith(prefix) if prefix.endswith("_")
                      else name == prefix or name.startswith(prefix + "_")
                      for prefix in patterns)]
    if len(matches) != 1:
        raise ValueError("Cannot map source mesh %r: %r" % (name, matches))
    return matches[0]


def partition(names: list[str]) -> dict[str, list[str]]:
    groups = {part: [] for part in PREFIXES}
    for name in names:
        groups[classify(name)].append(name)
    actual = {key: len(values) for key, values in groups.items()}
    if actual != EXPECTED_MESHES:
        raise ValueError("Claude source geometry changed: expected %r got %r"
                         % (EXPECTED_MESHES, actual))
    return groups


def bounds(objects) -> tuple:
    from mathutils import Vector
    verts = [obj.matrix_world @ Vector(v) for obj in objects for v in obj.bound_box]
    if not verts:
        raise ValueError("No geometry in source module")
    return tuple(min(v[k] for v in verts) for k in range(3)), tuple(
        max(v[k] for v in verts) for k in range(3))


def anchor_for_part(part, objects, source_lo, source_hi):
    from mathutils import Vector
    if part in AXIAL or part == "engine_bell":
        # Preliminary face datums from visible bounds; not final CAD sockets.
        return Vector((0, source_lo[1], 0)), "measured_front_bound"
    if part.startswith("arm_") or part == "sample_arm_optional":
        yoke = next(o for o in objects if o.name.endswith("_yoke"))
        return yoke.matrix_world.translation.copy(), "original_yoke_center"
    if part.startswith("radiator_"):
        hub = next(o for o in objects if o.name.endswith("_hub"))
        # The motor bearing is ON THE CENTRAL SPINE, not at the fan hub.
        # It rolls the entire array around the longitudinal probe axis without
        # moving the probe or asking the attitude thrusters to steer sunlight.
        from mathutils import Vector
        return Vector((0, hub.matrix_world.translation.y, 0)), "central_spine_solar_roll_axis"
    if part == "radio_dish":
        mast = next(o for o in objects if o.name == "dish_mast")
        return Vector((mast.matrix_world.translation.x, mast.matrix_world.translation.y,
                       source_lo[2])), "mast_base_bound"
    if part == "sensor_boom":
        boom = next(o for o in objects if o.name == "particle_boom")
        return Vector((boom.matrix_world.translation.x, source_hi[1],
                       boom.matrix_world.translation.z)), "boom_mount_estimate"
    raise ValueError("Unknown anchor contract: " + part)


def build(part: str, output: Path, source: Path) -> dict:
    import bpy
    from mathutils import Matrix, Vector

    if part not in PREFIXES:
        raise ValueError("Unknown part: " + part)
    if source.resolve() != Path(bpy.data.filepath).resolve():
        raise ValueError("Blender must open the pinned input .blend as its scene")
    sha = hashlib.sha256(source.read_bytes()).hexdigest()
    if sha.lower() != SOURCE_SHA256:
        raise ValueError("Source hash differs from approved Claude baseline: " + sha)
    if output.exists():
        raise FileExistsError("Refusing to reuse/overwrite candidate output directory: " + str(output))
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    groups = partition([o.name for o in meshes])
    selected = set(groups[part])
    keep = [o for o in meshes if o.name in selected]
    source_lo, source_hi = bounds(keep)
    anchor, anchor_kind = anchor_for_part(part, keep, source_lo, source_hi)
    # Remove all unrelated source meshes/lights; the original file remains untouched.
    for obj in list(bpy.context.scene.objects):
        if obj.name not in selected:
            bpy.data.objects.remove(obj, do_unlink=True)

    from prime_component_contract import make_component_manifest
    component_manifest = make_component_manifest(part, [o.name for o in keep])
    non_renderable = sorted(o.name for o in keep if len(o.data.polygons) == 0)
    for component in component_manifest["components"]:
        component["source_has_renderable_mesh"] = component["source_mesh"] not in non_renderable
    component_by_name = {part_info["source_mesh"]: part_info
                         for part_info in component_manifest["components"]}

    # Claude's full assembly has the nose on Blender -Y. The game convention
    # is -Z nose after Y-up export, so rotate 180 degrees around Blender Z.
    normalize = Matrix.Rotation(math.pi, 4, "Z") @ Matrix.Translation(-anchor)
    for obj in keep:
        obj.matrix_world = normalize @ obj.matrix_world
    root = bpy.data.objects.new("prime_" + part, None)
    bpy.context.scene.collection.objects.link(root)
    root.empty_display_type = "PLAIN_AXES"
    root["source_asset_sha256"] = sha
    root["source_module"] = part
    root["preview_not_approved"] = True
    # Each hardware mesh gets its own replaceable, stable slot. The nested
    # scene graph is ROOT -> SLOT -> COMPONENT -> MESH, so upgrades can swap
    # the component while retaining the original attachment point and motion.
    # Solar arrays add a separate independently rotatable roll stage around
    # the main hull axis. The motor's rotation is not spacecraft thrust.
    attachment_parent = root
    if part.startswith("radiator_"):
        rotor = bpy.data.objects.new("solar_tracker_roll", None)
        bpy.context.scene.collection.objects.link(rotor)
        rotor.parent = root
        rotor.empty_display_type = "CIRCLE"
        rotor["powered_by"] = "solar_tracker_motor"
        rotor["moves_hull"] = False
        rotor["local_axis"] = "longitudinal_Z_after_gltf_yup_conversion"
        rotor["role"] = "orient_photovoltaic_surface_for_sunlight"
        attachment_parent = rotor

    for obj in keep:
        part_info = component_by_name[obj.name]
        world = obj.matrix_world.copy()
        mount = bpy.data.objects.new(part_info["socket"], None)
        bpy.context.scene.collection.objects.link(mount)
        mount.parent = attachment_parent
        mount.matrix_world = Matrix.Translation(world.translation)
        mount.empty_display_type = "PLAIN_AXES"
        mount["component_id"] = part_info["component_id"]
        mount["replaceable"] = True
        node = bpy.data.objects.new(part_info["node"], None)
        bpy.context.scene.collection.objects.link(node)
        node.parent = mount
        node.matrix_world = mount.matrix_world.copy()
        node["compatible_slot"] = part_info["compatible_slot"]
        node["upgradeable"] = True
        obj.parent = node
        obj.matrix_world = world

    def socket(name: str, position):
        node = bpy.data.objects.new(name, None)
        bpy.context.scene.collection.objects.link(node)
        node.empty_display_type = "PLAIN_AXES"
        node.parent = root
        node.location = Vector(position)
        return node

    # The solar roll motor's pivot is at the hull centreline. The array is a
    # replaceable appendage; only its rotor moves when tracking the star.
    if part.startswith("radiator_"):
        socket("socket_tracking_axis", (0, 0, 0))

    # Selected geometry was rotated 180 degrees: original Y aft (positive)
    # becomes negative Blender Y, exporting to positive Godot Z.
    if part in AXIAL:
        socket("socket_fwd", (0, 0, 0))
        socket("socket_aft", (0, -(source_hi[1] - source_lo[1]), 0))
    elif part == "engine_bell":
        socket("socket_mount", (0, 0, 0))
        socket("socket_exhaust", (0, -(source_hi[1] - source_lo[1]), 0))
    else:
        socket("socket_mount", (0, 0, 0))
        if part.startswith("arm_") or part == "sample_arm_optional":
            tool_objs = [o for o in keep if "finger" in o.name]
            tip = sum((o.matrix_world.translation for o in tool_objs), Vector()) / len(tool_objs)
            socket("socket_tool", tuple(tip))
        elif part == "radio_dish":
            feed = next(o for o in keep if o.name == "dish_feed_horn")
            socket("socket_boresight", tuple(feed.matrix_world.translation))
        elif part == "sensor_boom":
            sensor = next(o for o in keep if o.name == "particle_sensor")
            socket("socket_sensor", tuple(sensor.matrix_world.translation))

    output.mkdir(parents=True, exist_ok=False)
    bpy.context.scene.unit_settings.system = "METRIC"
    bpy.context.scene.unit_settings.scale_length = 1.0
    target = output / (part + ".blend")
    glb = output / (part + ".glb")
    bpy.ops.wm.save_as_mainfile(filepath=str(target))
    bpy.ops.export_scene.gltf(filepath=str(glb), export_format="GLB",
                              export_yup=True, export_extras=True)
    report = {
        "part": part, "source_sha256": sha, "source_mesh_count": len(keep),
        "anchor_kind": anchor_kind,
        "source_bounds": {"min": list(source_lo), "max": list(source_hi)},
        "orientation": "Blender+Y source nose -> Blender-Y aft after flip; Godot-Z nose",
        "preview_only": True, "production_staged": False,
        "solar_tracker": {"enabled": part.startswith("radiator_"),
                          "pivot": "central_spine", "moves_hull": False,
                          "power_generation_model": "separate_simulation_gate_pending"},
        "component_manifest": "components.json",
        "component_count": component_manifest["component_count"],
        "source_non_renderable_meshes": non_renderable,
        "expected_imported_meshes": len(keep) - len(non_renderable),
        "sockets": [o.name for o in bpy.context.scene.objects if o.name.startswith("socket_")],
        "blend": str(target), "glb": str(glb),
    }
    (output / "metadata.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
    (output / "components.json").write_text(json.dumps(component_manifest, indent=2), encoding="utf-8")
    print("CLAUDE_PART_EXPORTED",part,"meshes",len(keep),"sockets",
          ",".join(sorted(report["sockets"])),flush=True)
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--part", choices=sorted(PREFIXES), required=True)
    parser.add_argument("--output", type=Path, required=True)
    argv = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
    args = parser.parse_args(argv)
    build(args.part, args.output.resolve(), Path(__import__("bpy").data.filepath))


if __name__ == "__main__":
    main()
