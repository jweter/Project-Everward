"""Refine radiator preview silhouette and palette; preserve the original source."""
import argparse
import math
from pathlib import Path
import sys
import bpy

def main():
    p=argparse.ArgumentParser()
    p.add_argument("--output",required=True,type=Path)
    out=p.parse_args(sys.argv[sys.argv.index("--")+1:]).output.resolve()
    out.mkdir(parents=True,exist_ok=True)
    # Flatten each of eleven outer sectors into a chord, preserving its boundary ribs.
    start=-math.radians(83)
    step=math.radians(166)/11
    for obj in bpy.context.scene.objects:
        if obj.type!="MESH":
            continue
        inv=obj.matrix_world.inverted()
        for v in obj.data.vertices:
            w=obj.matrix_world@v.co
            r=math.hypot(w.x,w.y)
            a=math.atan2(-w.y,w.x)
            if r<.23 or a<start or a>start+11*step:
                continue
            i=min(10,int((a-start)/step))
            mid=start+(i+.5)*step
            factor=math.cos(step/2)/math.cos(a-mid)
            # Apply uniformly to ribs and skin, leaving the central mount unchanged.
            blend=min(1,max(0,(r-.23)/.3))
            w.x*=1+blend*(factor-1)
            w.y*=1+blend*(factor-1)
            v.co=inv@w
        obj.data.update()
    mat=bpy.data.materials["bronze_accent"]
    b=mat.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value=(.19,.10,.045,1)
    b.inputs["Roughness"].default_value=.5
    panel=bpy.data.materials["radiator_mesh"]
    tex=next(n for n in panel.node_tree.nodes if n.type=="TEX_IMAGE" and "albedo" in n.image.name)
    pixels=list(tex.image.pixels[:])
    for i in range(0,len(pixels),4):
        for j in range(3):
            pixels[i+j]*=.48
    tex.image.pixels.foreach_set(pixels)
    tex.image.update()
    tex.image.pack()
    bpy.ops.wm.save_as_mainfile(filepath=str(out/"radiator_fan.blend"))
    bpy.ops.export_scene.gltf(filepath=str(out/"radiator_fan.glb"),export_format="GLB",export_yup=True)
    print("REFINEMENT_EXPORT_PASS")

if __name__=="__main__":
    main()
