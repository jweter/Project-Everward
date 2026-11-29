"""Add a repeatable, embedded radiator weave texture to an editable radiator source.
Run on an isolated copy; no game files are staged. Original authored procedural pixels.
"""
import argparse
import math
from pathlib import Path
import sys
import bpy

def main():
    p = argparse.ArgumentParser()
    p.add_argument("--output", required=True, type=Path)
    out = p.parse_args(sys.argv[sys.argv.index("--")+1:]).output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    mat = bpy.data.materials["radiator_mesh"]
    panels = [o for o in bpy.context.scene.objects if o.type == "MESH"
              and o.name.startswith("panel_")]
    if len(panels) != 11:
        raise RuntimeError("Expected eleven separate source panels")
    # Planar UVs in world metres; repeat a 0.16 m tile across all sectors.
    for obj in panels:
        uv = obj.data.uv_layers.active or obj.data.uv_layers.new(name="UVMap")
        for loop in obj.data.loops:
            v = obj.matrix_world @ obj.data.vertices[loop.vertex_index].co
            uv.data[loop.index].uv = (v.x / .16, v.y / .16)
    n = 128
    img = bpy.data.images.new("radiator_weave_albedo", width=n, height=n, alpha=False)
    pixels = []
    for y in range(n):
        for x in range(n):
            # Eight threads per tile, alternating over-under crossings.
            u, v = x / 16, y / 16
            a = abs(math.sin(math.pi*u)) ** 8
            b = abs(math.sin(math.pi*v)) ** 8
            over = (int(u)+int(v)) % 2
            shade = .52 + .32 * max(a,b) + .16 * (a if over else b)
            pixels.extend((.33*shade, .182*shade, .112*shade, 1.0))
    img.pixels.foreach_set(pixels)
    img.update()
    img.pack()
    nodes = mat.node_tree.nodes
    bsdf = nodes.get("Principled BSDF")
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.extension = "REPEAT"
    mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bpy.ops.wm.save_as_mainfile(filepath=str(out/"radiator_fan.blend"))
    bpy.ops.export_scene.gltf(filepath=str(out/"radiator_fan.glb"), export_format="GLB", export_yup=True)
    print("WEAVE_EXPORT_PASS panels=11 tile=128x128")

if __name__ == "__main__":
    main()
