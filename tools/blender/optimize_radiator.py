"""Batch static radiator meshes by material without modifying the editable source."""
import argparse
from pathlib import Path
import sys
import bpy

def main():
    p = argparse.ArgumentParser()
    p.add_argument("--output", required=True, type=Path)
    args = p.parse_args(sys.argv[sys.argv.index("--")+1:])
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    assert meshes and all(len(o.data.materials)==1 and o.data.materials[0] for o in meshes)
    before = sum(len(o.data.polygons) for o in meshes)
    groups = {}
    for o in meshes:
        groups.setdefault(o.data.materials[0].name, []).append(o)
    for name, objects in groups.items():
        bpy.ops.object.select_all(action="DESELECT")
        for o in objects:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objects[0]
        if len(objects)>1:
            bpy.ops.object.join()
        obj = bpy.context.object
        obj.name = "radiator_batch_" + name
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    remaining = [o for o in bpy.context.scene.objects if o.type=="MESH"]
    assert sum(len(o.data.polygons) for o in remaining)==before
    assert len(remaining)==len(groups)
    assert bpy.context.scene.objects.get("socket_mount") is not None
    bpy.ops.export_scene.gltf(filepath=str(out/"radiator_fan.glb"), export_format="GLB", export_yup=True)
    print(f"BATCH_PASS meshes={len(meshes)}->{len(remaining)} polygons={before}")

if __name__ == "__main__":
    main()
