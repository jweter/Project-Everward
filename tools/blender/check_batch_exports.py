"""Compare exported reference assembly before and after static batching."""
import argparse
from collections import Counter
from pathlib import Path
import sys

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from batch_prime_assembly import material_triangles, world_bounds


def inspect(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path))
    bpy.context.view_layer.update()
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]

    def ancestor(o):
        while o.parent:
            o = o.parent
        return o.name

    return {
        "meshes": len(meshes),
        "arms": Counter(ancestor(o) for o in meshes if ancestor(o).startswith("arm_")),
        "radiators": sorted(o.name for o in bpy.context.scene.objects
                            if not o.parent and o.name.startswith("radiator_")),
        "bounds": world_bounds(meshes),
        "materials": material_triangles(meshes),
        "sockets": {o.name: tuple(v for row in o.matrix_world for v in row)
                    for o in bpy.context.scene.objects
                    if o.type == "EMPTY" and o.name.startswith("socket_")},
    }


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--before", required=True, type=Path)
    parser.add_argument("--after", required=True, type=Path)
    parser.add_argument("--standalone", action="store_true", help="Compare a single static part rather than four-arm assembly")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    a, b = inspect(args.before), inspect(args.after)
    for key in (("materials",) if args.standalone else ("arms", "radiators", "materials")):
        assert a[key] == b[key], (key, a[key], b[key])
    if not args.standalone:
        assert len(b["arms"]) == 4 and len(b["radiators"]) == 2
    assert 0 < b["meshes"] < a["meshes"]
    assert a["sockets"] and a["sockets"].keys() == b["sockets"].keys()
    assert max(abs(x - y) for k in a["sockets"]
               for x, y in zip(a["sockets"][k], b["sockets"][k])) < 1e-4
    assert max(abs(x - y) for x, y in zip(a["bounds"], b["bounds"])) < 1e-4
    print("PART_REIMPORT_PASS" if args.standalone else "ASSEMBLY_REIMPORT_PASS", a["meshes"], b["meshes"],
          dict(b["arms"]), b["radiators"], len(b["sockets"]), b["bounds"])


if __name__ == "__main__":
    main()
