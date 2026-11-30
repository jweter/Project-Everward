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
args = sys.argv[sys.argv.index("--")+1:]
assert len(args) in (1,2) and (len(args)==1 or args[1]=="--power-pack")
power_pack = len(args)==2
out = Path(args[0]).resolve()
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

# Optional next stage: physical placeholder power pack on the non-arm side.
# No cell chemistry, voltage, capacity, power production or mass is assigned.
batches = [(body,"CoreMesh"),(eye,"OpticsMesh"),(solar,"SolarMesh")]
power_interfaces = []
if power_pack:
    def material(name, color, metallic, roughness):
        m=bpy.data.materials.new(name)
        m.use_nodes=True
        bs=m.node_tree.nodes.get("Principled BSDF")
        bs.inputs["Base Color"].default_value=color
        bs.inputs["Metallic"].default_value=metallic
        bs.inputs["Roughness"].default_value=roughness
        m.diffuse_color=color
        return m

    def box(name, pos, dims, material, parent):
        bpy.ops.mesh.primitive_cube_add(size=1,location=pos)
        o=bpy.context.object
        o.name=name
        o.dimensions=dims
        bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
        o.data.materials.append(material)
        bpy.context.view_layer.update()
        attach(o,parent)
        return o

    def overlap(a,b):
        assert bvh(a).overlap(bvh(b)), (a.name,b.name)
        power_interfaces.append([a.name,b.name])

    # Coordinates in existing stage-07 source units, not calibrated physical scale.
    # The new battery can be removed independently of CPU and cable harness.
    battery=socket("BatterySocket",Vector((0.99,-3.95,-0.24)),root)
    harness=socket("PowerHarnessSocket",Vector((0.8,-4.25,0.30)),root)
    pack_mat=material("BatteryDarkAlloy",(0.075,0.095,0.11,1),0.78,0.72)
    rail_mat=material("BatteryBronzeRail",(0.28,0.15,0.065,1),0.82,0.65)
    cable_a=material("HarnessDarkInsulation",(0.07,0.055,0.045,1),0.05,0.9)
    cable_b=material("HarnessOxideInsulation",(0.28,0.095,0.045,1),0.08,0.9)
    plate=box("BatteryMountPlate",(0.77,-3.95,-0.24),(0.12,0.76,0.68),rail_mat,body)
    pack=box("BatteryHousing",(0.99,-3.95,-0.24),(0.40,0.64,0.56),pack_mat,battery)
    overlap(plate,core)
    overlap(plate,pack)
    # Two visible hold-down bands cross the housing and touch its mounting plate.
    for i,y in enumerate((-4.16,-3.74)):
        band=box("BatteryBand"+str(i),(0.99,y,-0.24),(0.44,0.065,0.60),rail_mat,battery)
        overlap(band,pack)
        overlap(band,plate)

    def route(name, points, material):
        # Extend adjacent straight sections into one another; every route
        # segment is validated at the joins before static batching.
        pieces=[]
        for i,(a,b) in enumerate(zip(points,points[1:])):
            a,b=Vector(a),Vector(b)
            unit=(b-a).normalized()
            pieces.append(rod(name+str(i),a-unit*0.02,b+unit*0.02,0.027,material,harness))
        for a,b in zip(pieces,pieces[1:]):
            # Short overlap alone can be enclosed rather than crossing
            # surfaces at collinear joins. Routes here have nonzero bends.
            overlap(a,b)
        return pieces

    # Provisional dual conductors per path, deliberately not a schematic.
    # Contacts penetrate the actual housing and destination surface slightly.
    cpu_port=objects["computation_core_core_box_01"]
    for i,(y,mat_c) in enumerate(((-3.89,cable_a),(-4.01,cable_b))):
        terminal=box("SolarTerminal"+str(i),(1.04,y,0.07),(0.11,0.07,0.10),rail_mat,battery)
        overlap(terminal,pack)
        z=0.88+i*0.065
        target_y=-4.20-i*0.10
        pieces=route("SolarLead"+str(i)+"_",[(1.04,y,0.08),(1.04,y,z),(0.30,y,z),
                          (0.30,target_y,z),(0.17,target_y,0.89)],mat_c)
        overlap(pieces[0],terminal)
        overlap(pieces[-1],hub)
    for i,(y,mat_c) in enumerate(((-4.15,cable_a),(-4.21,cable_b))):
        terminal=box("CoreTerminal"+str(i),(1.06,y,0.07),(0.09,0.045,0.10),rail_mat,battery)
        overlap(terminal,pack)
        target_z=0.245+i*0.085
        target_y=-4.82-i*0.08
        pieces=route("CoreLead"+str(i)+"_",[(1.06,y,0.08),(1.06,y,target_z),
                      (1.06,target_y,target_z),(0.84,target_y,target_z)],mat_c)
        overlap(pieces[0],terminal)
        overlap(pieces[-1],cpu_port)
    assert all((a-b).length < 1e-5 for n,o in objects.items()
               for a,b in zip(original_vertices[n],world_vertices(o)))
    batches.extend([(battery,"BatteryMesh"),(harness,"PowerHarnessMesh")])

editable_mesh_count=sum(o.type=="MESH" for o in scene.objects)
stage="08_power_pack" if power_pack else "07_mounted_rig"
# Store editable procedural material variant separately. Workbench is
# used for the structural inspection, not proof of shader equivalence.
blend = out/(stage+".blend")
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
for module, name in batches:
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
assert export_mesh_count==(13 if power_pack else 11)

# Export in probe-local coordinates with root at origin, using the
# same 180 degree Z orientation as the working probe preview exporter.
root.location -= center(root)
root.rotation_euler.z += math.pi
bpy.context.view_layer.update()
assert near(center(root),Vector((0,0,0)))
bpy.ops.object.select_all(action="DESELECT")
for o in scene.objects:
    if o.type in {"EMPTY","MESH"}:
        o.select_set(True)
glb = out/("awakening_wreck_power.glb" if power_pack else "awakening_wreck_rig.glb")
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
scene.render.filepath=str(out/(stage+".png"))
bpy.ops.render.render(write_still=True)
c.location=mid+Vector((0.65,1,0.8)).normalized()*(hi-lo).length*2
c.rotation_euler=(mid-c.location).to_track_quat("-Z","Y").to_euler()
scene.render.filepath=str(out/(stage+"_eye.png"))
bpy.ops.render.render(write_still=True)
if power_pack:
    # Inspect from opposite side: battery and cabling are not hidden behind arm.
    c.location=mid+Vector((-1,0.45,0.7)).normalized()*(hi-lo).length*2
    c.rotation_euler=(mid-c.location).to_track_quat("-Z","Y").to_euler()
    scene.render.filepath=str(out/(stage+"_battery.png"))
    bpy.ops.render.render(write_still=True)
assert sha(source)==source_hash
report={"source_sha256":source_hash,"blend_sha256":sha(blend),"glb_sha256":sha(glb),
        "editable_mesh_count":editable_mesh_count,"export_mesh_count":export_mesh_count,
        "power_interfaces":power_interfaces,
        "attachment_surface_intersections":interface_names,
        "unbridged_core_boom_gap_m":boom_bottom-core_top,
        "hub_to_nearest_sail_m":gap,"rig_motion_checks":"PASS",
        "status":"editable structural and transform-rig candidate; simplified GLB PBR, no gameplay or load-bearing approval"}
(out/("power_manifest.json" if power_pack else "rig_manifest.json")).write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")
print("WRECK_RIG_PASS",json.dumps(report),flush=True)
