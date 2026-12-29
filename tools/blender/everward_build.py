"""Shared Blender helpers for Everward part generators.

Imported by every tools/blender/build_*.py script so that a part's geometry is the only thing its generator
has to think about. Everything here is deliberately engine-independent of Godot: these scripts run inside
Blender, know nothing about the game, and emit .blend plus .glb for the loader in
tools/godot/world-spike/probe_parts.gd to pick up.

Run a generator with:

    blender --background --factory-startup --python-exit-code 1 --python <generator>.py -- --output <dir>

--python-exit-code 1 matters in automation: without it a failing script still exits 0 and a broken asset
looks like a success.

Conventions enforced here, from docs/PROBE_MODEL_IMPORT.md:
  * metres, metric units, scale applied;
  * Blender is Z-up and exports with export_yup=True, which maps (x, y, z) -> (x, z, -y), so a part built
    flat in Blender's XY arrives flat in Godot's XZ -- which is how the procedural fallbacks lay their
    panels out. Build in XY and the axes come out right;
  * a socket_<name> empty for every attachment point;
  * material names from canonical sheet 07, because the loader and the fallback both key off them.
"""

import argparse
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

# Sheet 07 material families. These intentionally match the LIFTED values in
# tools/godot/world-spike/probe_mark1.gd rather than the sheet's literal PBR figures: sheet 07 describes
# near-pure metals, and this project has no reflection probe, so literal values render BLACK in Godot
# whatever the lighting does. Keeping the generators and the procedural fallback on one palette is what
# makes a modelled part and its fallback look like the same machine. Revisit both together when image-based
# lighting exists.
FAMILIES = {
    "machined_alloy": ((0.190, 0.196, 0.208), 0.62, 0.44),
    "blasted_panel": ((0.235, 0.240, 0.250), 0.46, 0.60),
    "ceramic_tile": ((0.105, 0.106, 0.115), 0.06, 0.84),
    "composite": ((0.130, 0.132, 0.145), 0.22, 0.55),
    "radiator_mesh": ((0.330, 0.182, 0.112), 0.40, 0.66),
    "optics": ((0.055, 0.050, 0.095), 0.70, 0.10),
    "engine_metal": ((0.215, 0.180, 0.150), 0.66, 0.36),
    "bronze_accent": ((0.520, 0.330, 0.150), 0.70, 0.36),
    "steel_joint": ((0.270, 0.275, 0.285), 0.60, 0.32),
}

TRIANGLE_BUDGET = 40000


def parse_output() -> Path:
    """The --output directory, read from the args after Blender's own '--' separator."""
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", required=True, type=Path)
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = parser.parse_args(argv).output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    return out


def new_scene() -> None:
    """An empty metric scene. factory-startup plus this means nothing from a previous run can leak in."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "METRIC"
    bpy.context.scene.unit_settings.scale_length = 1.0


_materials: dict = {}


def material(family: str):
    """One Blender material per sheet-07 family, created on first use and reused after."""
    if family in _materials:
        return _materials[family]
    if family not in FAMILIES:
        raise KeyError("unknown material family %r; sheet 07 defines %s"
                       % (family, ", ".join(sorted(FAMILIES))))
    rgb, metallic, roughness = FAMILIES[family]
    mat = bpy.data.materials.new(family)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    mat.diffuse_color = (*rgb, 1.0)
    _materials[family] = mat
    return mat


# Explicit art-preview opt-in, not a change to the lifted runtime fallback
# palette. Moderate metallic values allow review without a reflection probe;
# the material family names and shader types stay the same.
REFERENCE_FINISH = {
    "machined_alloy": (0.055, 0.061, 0.070),
    "blasted_panel": (0.125, 0.130, 0.140),
    "ceramic_tile": (0.026, 0.029, 0.034),
    "composite": (0.029, 0.033, 0.039),
    "optics": (0.022, 0.022, 0.048),
    "engine_metal": (0.070, 0.062, 0.053),
    "bronze_accent": (0.245, 0.119, 0.046),
    "steel_joint": (0.095, 0.100, 0.110),
}


def apply_reference_finish():
    """Darken only this generator's existing preview materials, not FAMILIES."""
    for family, mat in _materials.items():
        if family in REFERENCE_FINISH:
            rgb = (*REFERENCE_FINISH[family], 1.0)
            mat.node_tree.nodes.get("Principled BSDF").inputs["Base Color"].default_value = rgb
            mat.diffuse_color = rgb

def _finish(obj, name: str, family: str):
    obj.name = name
    obj.data.materials.append(material(family))
    return obj


def rod(name: str, a, b, radius: float, family: str, sides: int = 8):
    """A cylinder spanning a to b. The workhorse: the sheets are mostly thin members between nodes."""
    a, b = Vector(a), Vector(b)
    delta = b - a
    if delta.length < 1e-6:
        raise ValueError("%s has zero length" % name)
    bpy.ops.mesh.primitive_cylinder_add(vertices=sides, radius=radius, depth=delta.length,
                                        location=(a + b) / 2)
    obj = _finish(bpy.context.object, name, family)
    obj.rotation_euler = delta.to_track_quat("Z", "Y").to_euler()
    return obj


def disc(name: str, centre, radius: float, depth: float, family: str, sides: int = 24):
    bpy.ops.mesh.primitive_cylinder_add(vertices=sides, radius=radius, depth=depth, location=centre)
    return _finish(bpy.context.object, name, family)


def box(name: str, centre, size, family: str):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=centre)
    obj = _finish(bpy.context.object, name, family)
    obj.scale = Vector(size)
    return obj


def sphere(name: str, centre, radius: float, family: str, segments: int = 12):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=max(4, segments // 2),
                                         radius=radius, location=centre)
    return _finish(bpy.context.object, name, family)


def polar(radius: float, angle: float, z: float = 0.0) -> Vector:
    """A point in the build plane. Blender XY maps to Godot X/-Z under export_yup, so parts built flat in
    XY arrive flat in Godot's XZ, matching how the procedural fallbacks lay out panels and fans."""
    return Vector((radius * math.cos(angle), -radius * math.sin(angle), z))


def socket(name: str, location=(0.0, 0.0, 0.0)):
    """An attachment point. probe_parts.sockets_of() finds these by the socket_ prefix after import."""
    if not name.startswith("socket_"):
        name = "socket_" + name
    bpy.ops.object.empty_add(type="PLAIN_AXES", location=location)
    bpy.context.object.name = name
    return bpy.context.object


def meshes() -> list:
    return [o for o in bpy.context.scene.objects if o.type == "MESH"]


def finalise(part_name: str, out: Path, budget: int = TRIANGLE_BUDGET) -> int:
    """Apply transforms, make normals consistent, triangulate, check the budget, write .blend and .glb.

    Every generator ends here, so no part can be exported with unapplied scale, inside-out normals or a
    triangle count nobody looked at.
    """
    objects = meshes()
    if not objects:
        raise RuntimeError("%s produced no geometry" % part_name)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.normals_make_consistent(inside=False)
        bpy.ops.mesh.quads_convert_to_tris()
        bpy.ops.object.mode_set(mode="OBJECT")
        obj.select_set(False)

    triangles = sum(len(o.data.polygons) for o in objects)
    if not 0 < triangles <= budget:
        raise RuntimeError("%s triangle budget failed: %d (limit %d)" % (part_name, triangles, budget))

    sockets = [o.name for o in bpy.context.scene.objects if o.name.startswith("socket_")]
    if not sockets:
        raise RuntimeError("%s has no socket_* empty; gameplay would have nothing to attach to" % part_name)

    bpy.ops.wm.save_as_mainfile(filepath=str(out / ("%s.blend" % part_name)))
    bpy.ops.export_scene.gltf(filepath=str(out / ("%s.glb" % part_name)), export_format="GLB",
                              export_yup=True)
    print("ASSET_BUILT %s triangles=%d objects=%d sockets=%s"
          % (part_name, triangles, len(objects), ",".join(sorted(sockets))))
    return triangles
