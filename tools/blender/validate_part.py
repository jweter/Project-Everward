"""Reimport an exported .glb and report what actually survived, as JSON.

    blender --background --factory-startup --python-exit-code 1 \
            --python tools/blender/validate_part.py -- --glb <part>.glb

Exporting and trusting the result is not validation. An exporter can drop a socket empty, rename a
material, collapse a transform or flip an axis, and every one of those is silent until the part is wrong
in the game. This reimports into a clean scene and reports what is really in the file.

It also converts the extent into Godot's axes, which is the check most worth making: glTF written with
export_yup=True maps Blender (x, y, z) to (x, z, -y), so a part that looks right in Blender can still
arrive lying on its side.
"""

import argparse
import json
import sys

import bpy


def socket_positions(empties):
    """Socket positions in the imported part/assembly coordinate system."""
    return {o.name: [round(c, 5) for c in o.matrix_world.translation]
            for o in empties if o.name.startswith("socket_")}


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--glb", required=True)
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    glb = parser.parse_args(argv).glb

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=glb)
    bpy.context.view_layer.update()

    objects = list(bpy.context.scene.objects)
    meshes = [o for o in objects if o.type == "MESH"]
    empties = [o for o in objects if o.type == "EMPTY"]
    sockets = sorted(o.name for o in empties if o.name.startswith("socket_"))
    triangles = sum(len(o.data.polygons) for o in meshes)
    # Strip Blender's .001 duplicate suffixes: a family used by several objects is still one family.
    materials = sorted({m.name.split(".")[0] for o in meshes for m in o.data.materials if m})

    lo = [float("inf")] * 3
    hi = [float("-inf")] * 3
    for obj in meshes:
        for vertex in obj.data.vertices:
            world = obj.matrix_world @ vertex.co
            for i in range(3):
                lo[i] = min(lo[i], world[i])
                hi[i] = max(hi[i], world[i])
    extent = [hi[i] - lo[i] for i in range(3)] if meshes else [0.0, 0.0, 0.0]

    report = {
        "glb": glb,
        "objects": len(objects),
        "meshes": len(meshes),
        "empties": len(empties),
        "sockets": sockets,
        "socket_positions": socket_positions(empties),
        "triangles": triangles,
        "materials": materials,
        "blender_extent": {"x": round(extent[0], 4), "y": round(extent[1], 4), "z": round(extent[2], 4)},
        # export_yup maps Blender (x, y, z) -> (x, z, -y).
        "godot_extent": {"x": round(extent[0], 4), "y": round(extent[2], 4), "z": round(extent[1], 4)},
        "bounds_min": [round(v, 4) for v in lo] if meshes else None,
        "bounds_max": [round(v, 4) for v in hi] if meshes else None,
    }

    problems = []
    if not sockets:
        problems.append("no socket_* empty survived export; gameplay has nothing to attach to")
    if triangles <= 0:
        problems.append("no triangles")
    unknown = [m for m in materials if m not in {
        "machined_alloy", "blasted_panel", "ceramic_tile", "composite", "radiator_mesh",
        "optics", "engine_metal", "bronze_accent", "steel_joint"}]
    if unknown:
        problems.append("materials outside the sheet-07 families: %s" % ", ".join(unknown))
    report["problems"] = problems

    print("VALIDATION_JSON " + json.dumps(report))
    if problems:
        for p in problems:
            print("VALIDATION_PROBLEM %s" % p)
        raise SystemExit(1)


if __name__ == "__main__":
    main()
