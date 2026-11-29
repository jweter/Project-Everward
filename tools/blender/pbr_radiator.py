"""Enhance the woven radiator preview with packed normal and roughness maps."""
import argparse
import math
from pathlib import Path
import sys
import bpy
from mathutils import Vector

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", required=True, type=Path)
    out = parser.parse_args(sys.argv[sys.argv.index("--")+1:]).output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    mat = bpy.data.materials["radiator_mesh"]
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    if not bsdf.inputs["Base Color"].is_linked:
        raise RuntimeError("Use the woven radiator source first")
    n = 128
    def height(x,y):
        u,v = (x%n)/16,(y%n)/16
        a,b = abs(math.sin(math.pi*u))**8,abs(math.sin(math.pi*v))**8
        return .6*max(a,b)+.4*(a if (int(u)+int(v))%2 else b)
    normals, roughness = [], []
    for y in range(n):
        for x in range(n):
            dx = (height(x+1,y)-height(x-1,y))*.5
            dy = (height(x,y+1)-height(x,y-1))*.5
            normal = Vector((-dx,-dy,1)).normalized()
            normals.extend((*[.5*c+.5 for c in normal],1))
            r = .82-.24*height(x,y)
            roughness.extend((r,r,r,1))
    def image_node(name,pixels):
        img = bpy.data.images.new(name,width=n,height=n,alpha=False)
        img.colorspace_settings.name = "Non-Color"
        img.pixels.foreach_set(pixels)
        img.update()
        img.pack()
        node = nodes.new("ShaderNodeTexImage")
        node.image = img
        node.extension = "REPEAT"
        return node
    normal = nodes.new("ShaderNodeNormalMap")
    normal.inputs["Strength"].default_value = .7
    links.new(image_node("radiator_weave_normal",normals).outputs["Color"],normal.inputs["Color"])
    links.new(normal.outputs["Normal"],bsdf.inputs["Normal"])
    links.new(image_node("radiator_weave_roughness",roughness).outputs["Color"],bsdf.inputs["Roughness"])
    bpy.ops.wm.save_as_mainfile(filepath=str(out/"radiator_fan.blend"))
    bpy.ops.export_scene.gltf(filepath=str(out/"radiator_fan.glb"),export_format="GLB",export_yup=True)
    print("PBR_EXPORT_PASS")

if __name__ == "__main__":
    main()
