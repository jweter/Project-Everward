"""Generate destructive, editable wreck stages from the exact working probe.
Run: blender -b probe_reference_boxy.blend -t 2 --python dismantle_probe.py -- OUTPUT
The source is never saved. Geometry placements in stage 05 are provisional art only.
"""
import bpy, bmesh, sys, json, hashlib, shutil
from pathlib import Path
from mathutils import Vector
src=Path(bpy.data.filepath).resolve()
out=Path(sys.argv[sys.argv.index("--")+1]).resolve()
assert not out.exists(), "Refusing to overwrite existing stage files"
out.mkdir(parents=True)
sha=lambda p: hashlib.sha256(p.read_bytes()).hexdigest()
source_sha=sha(src)
meshes=lambda: [o for o in bpy.context.scene.objects if o.type=="MESH"]
assert len(meshes())==676, "Unexpected source revision"
records=[]
bpy.context.preferences.filepaths.save_version=0
def remove_if(predicate):
    removed=[]
    for o in list(meshes()):
        if predicate(o.name):
            removed.append(o.name)
            bpy.data.objects.remove(o,do_unlink=True)
    return sorted(removed)
def bounds(objects):
    pts=[o.matrix_world @ Vector(v) for o in objects for v in o.bound_box]
    lo=Vector([min(p[i] for p in pts) for i in range(3)])
    hi=Vector([max(p[i] for p in pts) for i in range(3)])
    return lo,hi
def render(name, damaged=False):
    scene=bpy.context.scene
    lo,hi=bounds(meshes()); center=(lo+hi)/2
    cam=bpy.data.cameras.new("InspectionCamera")
    obj=bpy.data.objects.new("InspectionCamera",cam)
    scene.collection.objects.link(obj)
    direction=Vector((-1,0.65,0.78) if name.startswith(("05_","06_")) else (-1,-1,0.78)).normalized()
    obj.location=center+direction*max((hi-lo).length,2)*2
    obj.rotation_euler=(center-obj.location).to_track_quat("-Z","Y").to_euler()
    cam.type="ORTHO"; cam.ortho_scale=max((hi-lo).length,2)*1.15
    scene.camera=obj
    scene.render.engine="BLENDER_WORKBENCH"
    scene.display.shading.light="STUDIO"
    scene.display.shading.color_type="MATERIAL"
    scene.display.shading.show_shadows=True
    scene.display.shading.show_cavity=True
    scene.display.shading.cavity_type="BOTH"
    scene.display.shading.background_type="WORLD"
    if scene.world is None: scene.world=bpy.data.worlds.new('InspectionWorld')
    scene.world.color=(0.055,0.055,0.055)
    lights=[]
    if damaged:
        scene.render.engine="CYCLES"
        scene.cycles.device="CPU"
        scene.cycles.samples=8
        scene.cycles.use_denoising=True
        scene.render.threads_mode="FIXED"
        scene.render.threads=2
        scene.world.use_nodes=True
        scene.world.node_tree.nodes.get("Background").inputs[0].default_value=(0.10,0.10,0.10,1)
        scene.world.node_tree.nodes.get("Background").inputs[1].default_value=0.65
        for label,offset,power in [("Key",Vector((-4,-4,6)),950),("Fill",Vector((4,2,3)),550)]:
            light=bpy.data.lights.new(label,"AREA"); light.energy=power; light.shape="DISK"; light.size=5
            lamp=bpy.data.objects.new(label,light); scene.collection.objects.link(lamp)
            lamp.location=center+offset; lamp.rotation_euler=(center-lamp.location).to_track_quat("-Z","Y").to_euler()
            lights.append(lamp)
    scene.render.resolution_x=640
    scene.render.resolution_y=480
    scene.render.resolution_percentage=100
    scene.render.image_settings.file_format="PNG"
    scene.render.filepath=str(out/(name+".png"))
    bpy.ops.render.render(write_still=True)
    for lamp in lights: bpy.data.objects.remove(lamp,do_unlink=True)
    bpy.data.objects.remove(obj,do_unlink=True)
    bpy.data.cameras.remove(cam)
def save(name,removed,notes,copy_original=False,damaged=False):
    path=out/(name+".blend")
    if copy_original: shutil.copy2(src,path)
    else: bpy.ops.wm.save_as_mainfile(filepath=str(path))
    objects=meshes()
    assert objects and all(o.type=="MESH" for o in objects)
    if records: assert (len(objects)==records[-1]["meshes"] if damaged else len(objects)<records[-1]["meshes"]), "Unexpected mesh count"
    records.append({"stage":name,"meshes":len(objects),"renderable_meshes":sum(bool(o.data.polygons) for o in objects),"removed":removed,"notes":notes,"sha256":sha(path),"retained_names":sorted(o.name for o in objects)})
    render(name,damaged)
    print("STAGE",name,len(objects),flush=True)
save("00_working_copy",[],"Byte-exact source copy; no edits.",True)
r=remove_if(lambda n:n.startswith(("dish_","particle_","instrument_","sample_")))
save("01_science_stripped",r,"Remove communications, instrument payload, optional sampler and particle boom.")
r=remove_if(lambda n:(n.startswith("arm_") and not n.startswith("arm_port_upper_")) or n.startswith(("engine_","propulsion_")))
save("02_actuation_stripped",r,"Remove three manipulators and propulsion/bell; preserve one articulated port-upper arm.")
r=remove_if(lambda n:n.startswith(("reactor_","material_","solar_wing_ventral_")))
save("03_survival_shell",r,"Remove reactor, cargo and ventral array; retain computing and optical assemblies with one dorsal array.")
r=remove_if(lambda n:n.startswith("optical_telescope_") and n!="optical_telescope" or n.startswith("computation_core_") and ("_fin_" in n or "_header_" in n or "_radiator_" in n or "_seam_" in n) or n.startswith("solar_wing_dorsal_") and n not in {"solar_wing_dorsal_sail","solar_wing_dorsal_hub","solar_wing_dorsal_boom"})
sail=bpy.data.objects["solar_wing_dorsal_sail"]
bpy.context.view_layer.update()
lo,hi=bounds([sail])
# Cut toward the hub along the world axis of greatest panel extent, keeping
# the quarter nearest the hub. Existing panel mesh and materials are retained.
axis=1 # reference sail lies in Y/Z plane; retain central strip near hub
hub=bpy.data.objects["solar_wing_dorsal_hub"]
normal=Vector((0,1,0))
bm=bmesh.new(); bm.from_mesh(sail.data)
before=len(bm.faces)
for cut,clear_outer,clear_inner in [(hub.location.y-0.65,False,True),(hub.location.y+0.65,True,False)]:
    point=hub.location.copy(); point[axis]=cut
    local_point=sail.matrix_world.inverted() @ point
    local_normal=sail.matrix_world.to_3x3().transposed() @ normal
    bmesh.ops.bisect_plane(bm,geom=list(bm.verts)+list(bm.edges)+list(bm.faces),dist=0.0001,plane_co=local_point,plane_no=local_normal,clear_outer=clear_outer,clear_inner=clear_inner)
assert 0<len(bm.faces)<before,(len(bm.faces),before)
bm.to_mesh(sail.data); bm.free(); sail.data.update()
save("04_exposed_core",r,"Remove surface details and intact array framing; cut existing dorsal sail mesh to surviving hub-side fragment.")
keep={"computation_core_core","computation_core_core_box_01","telescope_aperture","telescope_shroud","solar_wing_dorsal_sail","solar_wing_dorsal_hub","solar_wing_dorsal_boom"} | {o.name for o in meshes() if o.name.startswith("arm_port_upper_")}
r=remove_if(lambda n:n not in keep)
assert {o.name for o in meshes()}==keep
# The reference positions are no longer connected after whole modules were
# removed. Re-seat the surviving optical head and solar fragment against the
# remaining core. No scaling, invented capability or source edits.
core=bpy.data.objects["computation_core_core"]
bpy.context.view_layer.update()
clo,chi=bounds([core])
eye=bpy.data.objects["telescope_aperture"]
eye_delta=Vector((0,clo.y-0.13,0))-eye.matrix_world.translation
for name in ["telescope_aperture","telescope_shroud"]:
    bpy.data.objects[name].location+=eye_delta
solar_delta=Vector((0,core.location.y,chi.z+0.12))-hub.matrix_world.translation
for name in ["solar_wing_dorsal_sail","solar_wing_dorsal_hub","solar_wing_dorsal_boom"]:
    bpy.data.objects[name].location+=solar_delta
# Re-seat the entire existing arm rigidly as a group, preserving its joints.
arm_yoke=bpy.data.objects["arm_port_upper_yoke"]
arm_delta=Vector((clo.x+0.08,core.location.y-0.22,0.20))-arm_yoke.matrix_world.translation
for o in meshes():
    if o.name.startswith("arm_port_upper_"):
        o.location+=arm_delta
# Keep the existing boom as a mounting remnant. The short surviving
# sail-to-hub clearance is bridged with a cut spar from the reference in a
# future mechanical fit pass, not silently represented as a functional joint.
bpy.context.view_layer.update()
save("05_bare_bones",r,"Minimal retained CPU, one articulated arm, optical head, dorsal solar fragment and retained box (unclassified; not verified battery). Eye, arm and solar assembly moved as groups onto remaining core; no scale changes. Solar attachment still needs fit verification. Provisional visual candidate, not physical or gameplay acceptance.")
# An independent damage-shader candidate, not an alteration to stage 05.
# Keep the optical and solar materials distinct; do not imply a working panel.
for o in meshes():
    if o.name.startswith(("telescope_","solar_wing_dorsal_sail")):
        continue
    for index,mat in enumerate(list(o.data.materials)):
        if mat is None:
            continue
        dirty=bpy.data.materials.get("Wreck_"+mat.name)
        if dirty is None:
            dirty=mat.copy(); dirty.name="Wreck_"+mat.name; dirty.use_nodes=True
            tree=dirty.node_tree; nodes=tree.nodes; links=tree.links
            bsdf=next(n for n in nodes if n.type=="BSDF_PRINCIPLED")
            base=tuple(bsdf.inputs["Base Color"].default_value)
            coords=nodes.new("ShaderNodeTexCoord")
            noise=nodes.new("ShaderNodeTexNoise"); noise.inputs["Scale"].default_value=8.0; noise.inputs["Detail"].default_value=4.0
            links.new(coords.outputs["Generated"],noise.inputs["Vector"])
            ramp=nodes.new("ShaderNodeValToRGB")
            ramp.color_ramp.elements[0].position=0.28; ramp.color_ramp.elements[0].color=(0.023,0.017,0.012,1)
            ramp.color_ramp.elements[1].position=0.66; ramp.color_ramp.elements[1].color=base
            links.new(noise.outputs["Fac"],ramp.inputs["Fac"])
            links.new(ramp.outputs["Color"],bsdf.inputs["Base Color"])
            rough=nodes.new("ShaderNodeMapRange"); rough.inputs["To Min"].default_value=0.44; rough.inputs["To Max"].default_value=0.92
            links.new(noise.outputs["Fac"],rough.inputs["Value"]); links.new(rough.outputs["Result"],bsdf.inputs["Roughness"])
            bump=nodes.new("ShaderNodeBump"); bump.inputs["Strength"].default_value=0.22; bump.inputs["Distance"].default_value=0.025
            links.new(noise.outputs["Fac"],bump.inputs["Height"]); links.new(bump.outputs["Normal"],bsdf.inputs["Normal"])
        o.data.materials[index]=dirty
save("06_damage_shader",[],"Separate procedural grime/pitting shader candidate; original material datablocks unchanged. Rendered with CPU Cycles; GLB requires baked or simplified material.",damaged=True)
assert sha(src)==source_sha
(out/"manifest.json").write_text(json.dumps({"source":src.name,"source_sha256":source_sha,"stages":records,"status":"editable dismantling art candidates only; no gameplay changes or artistic acceptance"},indent=2),encoding="utf-8")
print("DISMANTLE_PASS",[(r["stage"],r["meshes"]) for r in records],flush=True)
