"""Generate one editable Prime radiator and its GLB. Run with Blender in background."""
import argparse
import math
from pathlib import Path
import sys
import bpy
from mathutils import Vector

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "METRIC"
    bpy.context.scene.unit_settings.scale_length = 1
    # Blender XY maps to Godot X/-Z; build in the same local plane as the fallback.
    def point(r, a, h=0):
        return Vector((r*math.cos(a), -r*math.sin(a), h))
    def material(name, rgb, metallic, roughness):
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        p = m.node_tree.nodes.get("Principled BSDF")
        p.inputs["Base Color"].default_value = (*rgb, 1)
        p.inputs["Metallic"].default_value = metallic
        p.inputs["Roughness"].default_value = roughness
        m.diffuse_color = (*rgb, 1)
        return m
    alloy = material("machined_alloy", (.18,.19,.21), .55,.38)
    bronze = material("bronze_accent", (.36,.19,.09), .55,.42)
    panel = material("radiator_mesh", (.075,.085,.095), .25,.72)
    def finish(obj, name, mat):
        obj.name = name
        obj.data.materials.append(mat)
        return obj
    def rod(name, a, b, radius, mat, sides=8):
        a,b = Vector(a),Vector(b)
        delta = b-a
        bpy.ops.mesh.primitive_cylinder_add(vertices=sides, radius=radius, depth=delta.length, location=(a+b)/2)
        obj = finish(bpy.context.object,name,mat)
        obj.rotation_euler = delta.to_track_quat("Z","Y").to_euler()
        return obj
    span = 2.45
    count = 11
    arc = math.radians(166)
    angles = [-arc/2+arc*i/count for i in range(count+1)]
    rod("mount_hub",(-.15,0,0),(.15,0,0),.22,alloy,32)
    rod("mount_shaft",(-.90,0,0),(0,0,0),.08,alloy,16)
    for i,(a,b) in enumerate(zip(angles,angles[1:])):
        # Closed wedge panels, with small clearance between adjacent sectors.
        lo,hi = a+.004,b-.004
        steps = 8
        samples = [lo+(hi-lo)*j/steps for j in range(steps+1)]
        outline = [point(.20,t) for t in samples] + [point(span-.025,t) for t in reversed(samples)]
        n = len(outline)
        verts = [(v.x,v.y,z) for z in (-.006,.006) for v in outline]
        faces = []
        for j in range(steps):
            k = n-1-j
            faces.extend([(j,k,k-1,j+1),(n+j,n+j+1,n+k-1,n+k)])
        faces.extend((j,(j+1)%n,(j+1)%n+n,j+n) for j in range(n))
        mesh = bpy.data.meshes.new(f"panel_{i:02}")
        mesh.from_pydata(verts,[],faces)
        mesh.update()
        obj = bpy.data.objects.new(mesh.name,mesh)
        bpy.context.collection.objects.link(obj)
        finish(obj,mesh.name,panel)
        # Raised heat transfer traces on both faces.
        for t in (a+(b-a)*.25,a+(b-a)*.75):
            for h in (-.013,.013):
                rod("heat_trace",point(.26,t,h),point(span-.06,t,h),.005,bronze,6)
    for a in angles:
        rod("radial_rib",point(.18,a),point(span,a),.022,bronze)
    for frac in (.55,.88,1.0):
        for i in range(44):
            a,b = -arc/2+arc*i/44,-arc/2+arc*(i+1)/44
            rod("arc_stiffener",point(span*frac,a),point(span*frac,b),.014,alloy)
    bpy.ops.object.empty_add(type="PLAIN_AXES",location=(0,0,0))
    bpy.context.object.name = "socket_mount"
    bpy.ops.object.select_all(action="DESELECT")
    meshes = [o for o in bpy.context.scene.objects if o.type=="MESH"]
    # Recalculate consistent outward normals and triangulate export geometry.
    for obj in meshes:
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.normals_make_consistent(inside=False)
        bpy.ops.mesh.quads_convert_to_tris()
        bpy.ops.object.mode_set(mode="OBJECT")
        obj.select_set(False)
    triangles = sum(len(o.data.polygons) for o in meshes)
    if not 0 < triangles <= 40000:
        raise RuntimeError(f"Triangle budget failed: {triangles}")
    bpy.ops.wm.save_as_mainfile(filepath=str(out/"radiator_fan.blend"))
    bpy.ops.export_scene.gltf(filepath=str(out/"radiator_fan.glb"),export_format="GLB",export_yup=True)
    print(f"ASSET_BUILT radiator_fan triangles={triangles} panels={count}")

if __name__ == "__main__":
    main()
