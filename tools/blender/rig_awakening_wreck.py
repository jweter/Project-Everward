"""Build a mounted, hierarchical awakening wreck candidate from stage 06.

Run Blender 4.5 headless: -b 06_damage_shader.blend -t 2
 --python-exit-code 1 --python tools/blender/rig_awakening_wreck.py -- NEW_OUTPUT
No simulation capabilities, collision certification or baked shader are implied.
"""
import bpy
import hashlib
import json
import math
import sys
from pathlib import Path
from mathutils import Vector
from mathutils.bvhtree import BVHTree

source = Path(bpy.data.filepath)
out = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
out.mkdir(parents=True, exist_ok=False)
sha = lambda p: hashlib.sha256(p.read_bytes()).hexdigest()
source_hash = sha(source)
scene = bpy.context.scene
objects = {o.name: o for o in scene.objects if o.type == "MESH"}
assert len(objects) == 15, "Expected exact stage 06 geometry"
assert all(o.parent is None for o in objects.values())
core = objects["computation_core_core"]
hub = objects["solar_wing_dorsal_hub"]
sail = objects["solar_wing_dorsal_sail"]
prefix = "arm_port_upper_"
arm = {n[len(prefix):]: o for n, o in objects.items() if n.startswith(prefix)}
assert set(arm) == {"yoke", "upper", "elbow", "fore", "wrist", "ram", "finger_-1", "finger_+1"}
bpy.context.preferences.filepaths.save_version = 0

def center(o):
    return o.matrix_world.translation.copy()

def attach(o, p):
    world = o.matrix_world.copy()
    o.parent = p
    o.matrix_world = world
    bpy.context.view_layer.update()

def socket(name, pos, parent=None):
    o = bpy.data.objects.new(name, None)
    scene.collection.objects.link(o)
    o.empty_display_type = "ARROWS"
    o.empty_display_size = 0.15
    o.location = pos
    bpy.context.view_layer.update()
    if parent:
        attach(o, parent)
    return o

def world_vertices(o):
    return [o.matrix_world @ v.co for v in o.data.vertices]

def nearest(o, point):
    tree = BVHTree.FromPolygons(world_vertices(o), [tuple(p.vertices) for p in o.data.polygons])
    hit, _, _, dist = tree.find_nearest(point)
    assert hit is not None
    return hit, dist

def rod(name, a, b, radius, material, parent):
    direction = b-a
    assert direction.length > 0
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=radius, depth=direction.length,
                                       location=(a+b)/2)
    o = bpy.context.object
    o.name = name
    o.rotation_euler = direction.to_track_quat("Z", "Y").to_euler()
    o.data.materials.append(material)
    bpy.context.view_layer.update()
    attach(o, parent)
    return o

# Parent at the center of the remaining CPU; leave source scale and world
# geometry intact. The hierarchy is an editable transform rig, not an IK solver.
original_vertices = {name: world_vertices(o) for name,o in objects.items()}
root = socket("WreckRoot", center(core))
body = socket("CoreSocket", center(core), root)
eye = socket("OpticsSocket", center(objects["telescope_shroud"]), root)
solar = socket("SolarSocket", center(hub), root)
shoulder = socket("ShoulderPivot", center(arm["yoke"]), root)
elbow = socket("ElbowPivot", center(arm["elbow"]), shoulder)
wrist = socket("WristPivot", center(arm["wrist"]), elbow)
for n, o in objects.items():
    if n.startswith("computation_"):
        attach(o, body)
    elif n.startswith("telescope_"):
        attach(o, eye)
    elif n.startswith("solar_"):
        attach(o, solar)
for n, o in arm.items():
    attach(o, shoulder if n in {"yoke","upper","ram"} else elbow if n in {"elbow","fore"} else wrist)

# Verify parenting left every source vertex in its original world position.
for name, o in objects.items():
    assert all((a-b).length < 1e-5 for a,b in zip(original_vertices[name],world_vertices(o))), name

# Bridge measured gaps with provisional metallic attachment hardware.
# Original wing fragment, arm links and CPU mesh are not rescaled.
mat = core.data.materials[0]
core_top = max(v.z for v in world_vertices(core))
boom = objects["solar_wing_dorsal_boom"]
boom_bottom = min(v.z for v in world_vertices(boom))
mount = rod("SolarMountRepair", Vector((center(hub).x, center(hub).y, core_top-0.06)),
            Vector((center(hub).x, center(hub).y, boom_bottom+0.05)), 0.14, mat, solar)
hit, gap = nearest(sail, center(hub))
# A short strut connects the actual closest sail surface to the hub center,
# with penetration into the sail sufficient to avoid a floating contact.
direction = (hit-center(hub)).normalized()
assert gap > 0
strut = rod("SolarFragmentStrut", center(hub), hit+direction*0.025, 0.075, mat, solar)
def bvh(o):
    return BVHTree.FromPolygons(world_vertices(o), [tuple(p.vertices) for p in o.data.polygons])
# Triangle-surface overlap is a structural-fit check, not a force/load proof.
interfaces = [(mount,core),(mount,boom),(strut,hub),(strut,sail),(arm["yoke"],core)]
for a,b in interfaces:
    assert bvh(a).overlap(bvh(b)), (a.name,b.name)
interface_names=[[a.name,b.name] for a,b in interfaces]


# Verify pivots using motion rather than only checking names.
def near(a,b,tol=1e-5):
    return (a-b).length <= tol
assert near(center(shoulder),center(arm["yoke"]))
assert near(center(elbow),center(arm["elbow"]))
assert near(center(wrist),center(arm["wrist"]))
before = {n:center(o) for n,o in arm.items()}
fixed = center(core)
elbow.rotation_euler.z += math.radians(25)
bpy.context.view_layer.update()
assert near(center(arm["yoke"]),before["yoke"])
assert near(center(arm["elbow"]),before["elbow"])
assert (center(arm["wrist"])-before["wrist"]).length > 0.1
assert near(center(core),fixed)
elbow.rotation_euler.z -= math.radians(25)
bpy.context.view_layer.update()
assert all(near(center(o),before[n]) for n,o in arm.items())
shoulder.rotation_euler.z += math.radians(20)
bpy.context.view_layer.update()
assert near(center(arm["yoke"]),before["yoke"])
assert (center(arm["wrist"])-before["wrist"]).length > 0.1
assert near(center(core),fixed)
shoulder.rotation_euler.z -= math.radians(20)
bpy.context.view_layer.update()
assert all(near(center(o),before[n]) for n,o in arm.items())

# Store editable procedural material variant separately. Workbench is
# used for the structural inspection, not proof of shader equivalence.
blend = out/"07_mounted_rig.blend"
bpy.ops.wm.save_as_mainfile(filepath=str(blend))
# Use the geometry and simple per-material PBR approximations in GLB.
# Original Blender procedural textures remain in the saved .blend.
for o in [x for x in scene.objects if x.type=="MESH"]:
    for i,m in enumerate(list(o.data.materials)):
        if not m or not m.name.startswith("Wreck_"):
            continue
        name = "PreviewPBR_"+m.name
        simple = bpy.data.materials.get(name)
        if simple is None:
            simple = bpy.data.materials.new(name)
            simple.use_nodes = True
            bs = simple.node_tree.nodes.get("Principled BSDF")
            original = m.node_tree.nodes.get("Principled BSDF")
            color = original.inputs["Base Color"].default_value
            bs.inputs["Base Color"].default_value = tuple(v*0.65 for v in color[:3])+(1,)
            bs.inputs["Metallic"].default_value = original.inputs["Metallic"].default_value
            bs.inputs["Roughness"].default_value = 0.82
            simple.diffuse_color = bs.inputs["Base Color"].default_value
        o.data.materials[i] = simple

# Batch static meshes only after saving the editable source. Keep the
# eight articulated meshes and each independent module socket intact.
for module, name in [(body,"CoreMesh"),(eye,"OpticsMesh"),(solar,"SolarMesh")]:
    parts = [o for o in module.children if o.type == "MESH"]
    assert len(parts) > 1
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active=parts[0]
    bpy.ops.object.join()
    merged=bpy.context.object
    merged.name=name
    assert merged.parent==module and len(merged.data.polygons)>0
export_mesh_count=sum(o.type=="MESH" for o in scene.objects)
assert export_mesh_count==11

# Export in probe-local coordinates with root at origin, using the
# same 180 degree Z orientation as the working probe preview exporter.
root.location -= center(core)
root.rotation_euler.z += math.pi
bpy.context.view_layer.update()
assert near(center(root),Vector((0,0,0)))
bpy.ops.object.select_all(action="DESELECT")
for o in scene.objects:
    if o.type in {"EMPTY","MESH"}:
        o.select_set(True)
glb = out/"awakening_wreck_rig.glb"
bpy.ops.export_scene.gltf(filepath=str(glb), export_format="GLB", use_selection=True,
                          export_yup=True, export_extras=True)
assert glb.read_bytes()[:4]==b"glTF"

# Structural render, no camera/light included in export.
points = [v for o in scene.objects if o.type=="MESH" for v in world_vertices(o)]
lo=Vector([min(v[i] for v in points) for i in range(3)])
hi=Vector([max(v[i] for v in points) for i in range(3)])
mid=(lo+hi)/2
cam=bpy.data.cameras.new("InspectionCamera")
c=bpy.data.objects.new("InspectionCamera",cam)
scene.collection.objects.link(c)
c.location=mid+Vector((1,-0.65,0.8)).normalized()*(hi-lo).length*2
c.rotation_euler=(mid-c.location).to_track_quat("-Z","Y").to_euler()
cam.type="ORTHO";cam.ortho_scale=(hi-lo).length*1.15
scene.camera=c
scene.render.engine="BLENDER_WORKBENCH"
scene.display.shading.light="STUDIO"
scene.display.shading.color_type="MATERIAL"
scene.display.shading.show_cavity=True
scene.display.shading.cavity_type="BOTH"
scene.render.resolution_x=800;scene.render.resolution_y=600
scene.render.resolution_percentage=100
scene.render.image_settings.file_format="PNG"
scene.render.filepath=str(out/"07_mounted_rig.png")
bpy.ops.render.render(write_still=True)
c.location=mid+Vector((0.65,1,0.8)).normalized()*(hi-lo).length*2
c.rotation_euler=(mid-c.location).to_track_quat("-Z","Y").to_euler()
scene.render.filepath=str(out/"07_mounted_rig_eye.png")
bpy.ops.render.render(write_still=True)
assert sha(source)==source_hash
report={"source_sha256":source_hash,"blend_sha256":sha(blend),"glb_sha256":sha(glb),
        "editable_mesh_count":17,"export_mesh_count":export_mesh_count,
        "attachment_surface_intersections":interface_names,
        "unbridged_core_boom_gap_m":boom_bottom-core_top,
        "hub_to_nearest_sail_m":gap,"rig_motion_checks":"PASS",
        "status":"editable structural and transform-rig candidate; simplified GLB PBR, no gameplay or load-bearing approval"}
(out/"rig_manifest.json").write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")
print("WRECK_RIG_PASS",json.dumps(report),flush=True)
