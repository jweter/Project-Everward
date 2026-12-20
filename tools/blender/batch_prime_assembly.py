"""Batch static geometry within each assembly root, preserving editable original."""
import argparse
from pathlib import Path
import sys
import bpy

def socket_snapshot(scene):
    bpy.context.view_layer.update()
    result = {}
    for obj in scene.objects:
        if obj.type == "EMPTY" and obj.name.startswith("socket_"):
            result[obj.session_uid] = (obj.name, obj.matrix_world.copy())
    if not result:
        raise RuntimeError("Assembly has no sockets")
    return result


def verify_sockets(scene, before):
    after = socket_snapshot(scene)
    if before.keys() != after.keys():
        raise RuntimeError("Socket inventory changed during batching")
    for uid, (name, matrix) in before.items():
        current, world = after[uid]
        if current != name or not (world.translation - matrix.translation).length < 1e-5:
            raise RuntimeError(f"Socket renamed or moved: {name}")
        if not all(abs(world[i][j] - matrix[i][j]) < 1e-5
                   for i in range(4) for j in range(4)):
            raise RuntimeError(f"Socket transform changed: {name}")



def main():
    p=argparse.ArgumentParser()
    p.add_argument("--output",required=True,type=Path)
    out=p.parse_args(sys.argv[sys.argv.index("--")+1:]).output.resolve()
    out.mkdir(parents=True,exist_ok=True)
    scene=bpy.context.scene
    def root(o):
        while o.parent: o=o.parent
        return o
    meshes=[o for o in scene.objects if o.type=="MESH"]
    def triangles(objects):
        total=0
        for o in objects:
            o.data.calc_loop_triangles()
            total+=len(o.data.loop_triangles)
        return total
    before=triangles(meshes)
    sockets = socket_snapshot(scene)
    groups={}
    for o in meshes:
        r=root(o)
        # Keep manipulators separate for future rigging.
        if r.name.startswith("arm_"): continue
        if len(o.data.materials)!=1: continue
        groups.setdefault((r.name,o.data.materials[0].name),[]).append(o)
    for (r,mat),objs in groups.items():
        if len(objs)<2: continue
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs: o.select_set(True)
        bpy.context.view_layer.objects.active=objs[0]
        bpy.ops.object.join()
        bpy.context.object.name=r+"__"+mat
    bpy.context.view_layer.update()
    final=[o for o in scene.objects if o.type=="MESH"]
    assert triangles(final)==before
    verify_sockets(scene, sockets)
    bpy.ops.wm.save_as_mainfile(filepath=str(out/"prime_batched.blend"))
    bpy.ops.export_scene.gltf(filepath=str(out/"prime_batched.glb"),export_format="GLB",export_yup=True)
    print("BATCH_PASS",len(meshes),len(final),before,len(sockets))

if __name__=="__main__":
    main()
