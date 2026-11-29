"""Assemble exploded-reference Prime preview from independently exported GLBs."""
import argparse
import math
from pathlib import Path
import sys
import bpy
from mathutils import Vector, Matrix

def main():
    p=argparse.ArgumentParser()
    p.add_argument("--parts",required=True,type=Path)
    p.add_argument("--output",required=True,type=Path)
    args=p.parse_args(sys.argv[sys.argv.index("--")+1:])
    out=args.output.resolve();out.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    def load(part,label,position,rotation=None,anchor="socket_fwd"):
        before=set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=str(args.parts/(part+".glb")))
        objects=set(bpy.data.objects)-before
        socket=next((o for o in objects if o.name==anchor or o.name.startswith(anchor+".")),None)
        if socket is None: raise RuntimeError("Missing "+anchor+" in "+part)
        origin=socket.matrix_world.translation.copy()
        rot=rotation or Matrix.Identity(4)
        transform=Matrix.Translation(Vector(position))@rot@Matrix.Translation(-origin)
        root=bpy.data.objects.new(label,None);scene.collection.objects.link(root)
        for o in objects:
            if o.parent not in objects:
                world=o.matrix_world.copy()
                o.parent=root
                o.matrix_world=transform@world
        bpy.context.view_layer.update()
        return root
    # Preserve nominal module lengths and reference order; do not compress to 15.8 m.
    z=0
    stations={}
    for name,length in [("optical_telescope",2.7),("front_instrument_head",.9),
                        ("computation_core",2.1),("reactor_module",2.3),
                        ("instrument_payload",4.2),("material_storage",2.4),
                        ("propulsion_module",2.8)]:
        stations[name]=z
        load(name,name,(0,-z,0))
        z+=length
    load("engine_bell","engine",(0,-z-.55,0),anchor="socket_mount")
    for i in range(4):
        a=math.pi/4+i*math.pi/2
        r=Matrix.Rotation(-a,4,"Y")@Matrix.Rotation(math.radians(24),4,"Z")
        load("manipulator_arm","arm_"+str(i),(1.05*math.cos(a),-3.15,1.05*math.sin(a)),r,"socket_mount")
    load("radio_dish","antenna",(0,-stations["computation_core"]-1.05,1.08),anchor="socket_mount")
    # Radiators lie on the vertical plane containing the longitudinal axis.
    # Local +X opens away from the mount; sweep the bisector toward aft.
    for sign in (1,-1):
        r=Matrix.Rotation(-sign*math.pi/2,4,"Y")@Matrix.Rotation(-math.radians(25),4,"Z")
        # Original socket is at the end of the mounting strut.
        load("radiator_fan","radiator_"+str(sign),(0,-stations["instrument_payload"]-1.25,sign*1.05),r,"socket_mount")
    bpy.context.view_layer.update()
    meshes=[o for o in scene.objects if o.type=="MESH"]
    points=[o.matrix_world@Vector(v) for o in meshes for v in o.bound_box]
    extent=[max(v[i] for v in points)-min(v[i] for v in points) for i in range(3)]
    print("REFERENCE_ASSEMBLY",len(meshes),sum(len(o.data.polygons) for o in meshes),"extent",extent)
    bpy.ops.wm.save_as_mainfile(filepath=str(out/"prime_reference.blend"))
    bpy.ops.export_scene.gltf(filepath=str(out/"prime_reference.glb"),export_format="GLB",export_yup=True)

if __name__=="__main__":
    main()
