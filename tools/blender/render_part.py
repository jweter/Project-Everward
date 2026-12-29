"""Render an isolated GLB under repeatable studio lighting for visual review."""
import argparse
import sys
from pathlib import Path
import bpy
from mathutils import Quaternion, Vector

def main():
    p = argparse.ArgumentParser()
    p.add_argument("--glb", required=True, type=Path)
    p.add_argument("--output", required=True, type=Path)
    p.add_argument("--assembly", action="store_true", help="Landscape hero and orthographic Prime assembly views")
    args = p.parse_args(sys.argv[sys.argv.index("--")+1:])
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(args.glb.resolve()))
    scene = bpy.context.scene
    points = [o.matrix_world @ Vector(v) for o in scene.objects if o.type=="MESH" for v in o.bound_box]
    if not points:
        raise RuntimeError("No mesh geometry")
    lo = Vector(tuple(min(v[i] for v in points) for i in range(3)))
    hi = Vector(tuple(max(v[i] for v in points) for i in range(3)))
    center = (lo+hi)/2
    size = (hi-lo).length
    if size <= 0:
        raise RuntimeError("Degenerate bounds")
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 16
    scene.cycles.use_denoising = True
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 2
    scene.render.resolution_x = scene.render.resolution_y = 640
    if args.assembly:
        scene.render.resolution_x = 1280
        scene.render.resolution_y = 768
        scene.cycles.samples = 24
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.world = bpy.data.worlds.new("Review environment")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = (.14,.14,.14,1)
    scene.world.node_tree.nodes["Background"].inputs[1].default_value = .35
    def aim(obj):
        obj.rotation_euler = (center-obj.location).to_track_quat("-Z","Y").to_euler()
    for direction, power in [((2,-3,4),350),((-3,1,2),200),((1,3,-2),220)]:
        data = bpy.data.lights.new("Studio", "AREA")
        data.energy = power * size**2 / 16
        data.shape = "DISK"
        data.size = size
        obj = bpy.data.objects.new("Studio",data)
        scene.collection.objects.link(obj)
        obj.location = center + Vector(direction).normalized()*size
        aim(obj)
    cam = bpy.data.objects.new("Review camera",bpy.data.cameras.new("Review camera"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = size*1.12
    views = [("hero",(1,-1,1.4)),("top",(0,0,1)),("edge",(0,1,0))]
    if args.assembly:
        views = [("hero",(2,.55,1.2)),("side",(1,0,0)),("top",(0,0,1)),("front",(0,1,0))]
    for name,direction in views:
        cam.location = center + Vector(direction).normalized()*size*2
        aim(cam)
        if args.assembly and name == "top":
            cam.rotation_euler = (cam.rotation_euler.to_quaternion() @ Quaternion((0, 0, 1), 1.57079632679)).to_euler()
        scene.render.filepath = str(out/(name+".png"))
        bpy.ops.render.render(write_still=True)
        if not Path(scene.render.filepath).is_file():
            raise RuntimeError("Missing render "+name)
        print("RENDER_PASS "+name,flush=True)

if __name__ == "__main__":
    main()
