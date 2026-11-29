"""Add mechanical mounting detail to the refined radiator preview."""
import argparse
import math
from pathlib import Path
import sys
import bpy
from mathutils import Vector

def main():
    p=argparse.ArgumentParser()
    p.add_argument("--output",required=True,type=Path)
    out=p.parse_args(sys.argv[sys.argv.index("--")+1:]).output.resolve()
    out.mkdir(parents=True,exist_ok=True)
    def rod(name,a,b,r,material,sides=12):
        a,b=Vector(a),Vector(b)
        d=b-a
        bpy.ops.mesh.primitive_cylinder_add(vertices=sides,radius=r,depth=d.length,location=(a+b)/2)
        o=bpy.context.object
        o.name=name
        o.rotation_euler=d.to_track_quat("Z","Y").to_euler()
        o.data.materials.append(bpy.data.materials[material])
    for x in (-.70,-.40,-.18,.18):
        rod("bearing_collar",(x-.035,0,0),(x+.035,0,0),.14 if x<-.2 else .245,"machined_alloy",24)
    for a in range(8):
        t=math.tau*a/8
        y,z=.185*math.cos(t),.185*math.sin(t)
        rod("hub_fastener",(.18,y,z),(.21,y,z),.024,"bronze_accent",6)
    for sign in (-1,1):
        for z in (-.055,.055):
            rod("deployment_brace",(-.62,sign*.085,z),(.28,sign*.30,z),.027,"machined_alloy")
        rod("coolant_feed",(-.85,sign*.09,.10),(-.28,sign*.13,.10),.024,"bronze_accent")
        rod("coolant_elbow",(-.28,sign*.13,.10),(.25,sign*.24,.025),.024,"bronze_accent")
    assert bpy.context.scene.objects.get("socket_mount")
    bpy.ops.wm.save_as_mainfile(filepath=str(out/"radiator_fan.blend"))
    # Triangulate and batch on export only, retaining editable source.
    meshes=[o for o in bpy.context.scene.objects if o.type=="MESH"]
    groups={}
    for o in meshes:
        groups.setdefault(o.data.materials[0].name,[]).append(o)
    for name,objs in groups.items():
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs: o.select_set(True)
        bpy.context.view_layer.objects.active=objs[0]
        if len(objs)>1: bpy.ops.object.join()
        o=bpy.context.object
        o.name="radiator_batch_"+name
        bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.normals_make_consistent(inside=False)
        bpy.ops.mesh.quads_convert_to_tris()
        bpy.ops.object.mode_set(mode="OBJECT")
    final=[o for o in bpy.context.scene.objects if o.type=="MESH"]
    count=sum(len(o.data.polygons) for o in final)
    assert len(final)==3 and 0<count<=40000
    bpy.ops.export_scene.gltf(filepath=str(out/"radiator_fan.glb"),export_format="GLB",export_yup=True)
    print("MOUNT_EXPORT_PASS",len(final),count)

if __name__=="__main__":
    main()
