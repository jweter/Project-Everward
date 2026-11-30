"""Provisional MAPS receiving chamber. Not an approved Prime flight asset.

Origin is the capture centre. Blender +Z points inward/up toward the hull;
the mouth is open toward -Z. The paired mounts are defined by the native
material_intake_layout.hpp; never infer installation from this preview.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import everward_build as eb
import bpy


def build():
    out = eb.parse_output()
    eb.new_scene()
    # The capture sphere has radius 0.16 m. Keep its entire interior clear.
    # Construct a hollow tube with a rear wall and an open annular mouth.
    n = 32
    rings = [(0.19, 0.0), (0.25, 0.0), (0.25, 0.36),
             (0.19, 0.36)]
    vertices = [(r*math.cos(math.tau*i/n), r*math.sin(math.tau*i/n), z)
                for r, z in rings for i in range(n)]
    faces = [(j*n+i, j*n+(i+1)%n, ((j+1)%4)*n+(i+1)%n, ((j+1)%4)*n+i)
             for j in range(4) for i in range(n)]
    mesh = bpy.data.meshes.new("hollow_chamber")
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    obj = bpy.data.objects.new("hollow_chamber", mesh)
    bpy.context.collection.objects.link(obj)
    mesh.materials.append(eb.material("machined_alloy"))
    eb.disc("rear_bulkhead", (0, 0, 0.39), 0.25, 0.06, "composite")
    eb.disc("mount_flange", (0, 0, 0.45), 0.31, 0.055, "steel_joint")
    for i in range(8):
        a = math.tau*i/8
        x, y = 0.285*math.cos(a), 0.285*math.sin(a)
        eb.disc("mount_fastener", (x, y, 0.415), 0.018, 0.025, "bronze_accent", 8)
        eb.rod("stiffener", (0.265*math.cos(a), 0.265*math.sin(a), 0.08),
               (x,y,0.37), 0.016, "steel_joint", 8)
    eb.box("actuator_housing", (0.30,0,0.24), (0.10,0.13,0.20), "blasted_panel")
    # Batch the static module into one render object; named sockets stay editable.
    bpy.ops.object.select_all(action="DESELECT")
    for item in eb.meshes():
        item.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.join()
    eb.socket("socket_capture")
    eb.socket("socket_mount", (0,0,0.48))
    eb.socket("socket_transport", (0,0,0.42))
    eb.finalise("material_intake_preview", out, budget=5000)


if __name__ == "__main__":
    build()

