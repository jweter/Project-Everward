"""Reference-sheet remaining Prime modules; preview only until assembled acceptance."""
import math
import sys
from pathlib import Path
import bpy
from mathutils import Vector
sys.path.insert(0,str(Path(__file__).resolve().parent))
import everward_build as eb

def pt(z,a,r):
    return (r*math.cos(a),-z,r*math.sin(a))

def rod(n,a,b,r,f,s=12):
    return eb.rod(n,a,b,r,f,sides=s)

def axial(n,z0,z1,r,f,s=32):
    return rod(n,(0,-z0,0),(0,-z1,0),r,f,s)

def ring(n,z,r,t,f):
    for i in range(24):
        rod(n,pt(z,i*math.tau/24,r),pt(z,(i+1)*math.tau/24,r),t,f,8)

def hollow_sleeve_geometry(z0,z1,outer_radius,inner_radius,sides=32):
    """Four annular walls; the forward aperture contains no solid end cap."""
    if not (z0 < z1 and 0 < inner_radius < outer_radius and sides >= 8):
        raise ValueError("Invalid hollow sleeve dimensions")
    rings=((z0,outer_radius),(z1,outer_radius),(z0,inner_radius),(z1,inner_radius))
    verts=[pt(z,i*math.tau/sides,r) for z,r in rings for i in range(sides)]
    faces=[]
    # Outside, inside, front annulus, aft annulus. None crosses the central opening.
    for a,b in ((0,1),(3,2),(2,0),(1,3)):
        for i in range(sides):
            j=(i+1)%sides
            faces.append((a*sides+i,a*sides+j,b*sides+j,b*sides+i))
    return verts,faces

def hollow_sleeve(n,z0,z1,outer_radius,inner_radius,f):
    verts,faces=hollow_sleeve_geometry(z0,z1,outer_radius,inner_radius)
    mesh=bpy.data.meshes.new(n)
    mesh.from_pydata(verts,[],faces)
    mesh.validate()
    mesh.update()
    obj=bpy.data.objects.new(n,mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(eb.material(f))
    return obj

def barrel(name,L,R):
    axial("inner_housing",.08,L-.08,R*.79,"composite")
    for z in (.07,L/2,L-.07):
        ring("structural_ring",z,R-.065,.055,"steel_joint")
    for i in range(8):
        a=i*math.tau/8
        b=a+math.tau/8
        rod("longeron",pt(.07,a,R-.065),pt(L-.07,a,R-.065),.035,"machined_alloy")
        for z0,z1 in ((.07,L/2),(L/2,L-.07)):
            rod("brace",pt(z0,a,R-.065),pt(z1,b,R-.065),.018,"bronze_accent",6)
        for z in (.07,L-.07):
            eb.sphere("fastener",pt(z,a,R-.03),.025,"bronze_accent",8)
        if name=="computation_core":
            panel=eb.box("access_panel",pt(L/2,a,R*.82),(.48,L*.72,.10),"blasted_panel")
            panel.rotation_euler.y=math.pi/2-a
        elif name in ("material_storage","propulsion_module"):
            # Separate visible auxiliary tank canisters.
            x,_,h=pt(0,a,R*.62)
            rod("canister",(x,-.35,h),(x,-L+.35,h),.18,"composite",20)
            for z in (.35,L-.35):
                eb.sphere("tank_cap",(x,-z,h),.18,"composite",16)
        else:
            rod("cooling_conduit",pt(.25,a,R*.9),pt(L-.25,a,R*.9),.04,"bronze_accent")
    eb.socket("socket_fwd")
    eb.socket("socket_aft",(0,-L,0))

def telescope():
    axial("optical_barrel",.12,2.7,.38,"machined_alloy")
    # The glass sits inside an annular shroud. A capped cylinder hid the
    # objective completely from the forward camera, despite valid GLB export.
    hollow_sleeve("objective_shroud",0,.32,.60,.50,"machined_alloy")
    axial("lens",.025,.065,.46,"optics")
    for z in (.35,1.0,1.8,2.57):
        axial("coupling",z-.065,z+.065,.48,"steel_joint")
        ring("seal",z,.48,.025,"bronze_accent")
    eb.socket("socket_fwd")
    eb.socket("socket_aft",(0,-2.7,0))

def head():
    barrel("front_instrument_head",.9,1.05)
    axial("sensor_face",0,.09,.75,"machined_alloy")
    for i in range(4):
        a=math.pi/4+i*math.pi/2
        eb.socket("socket_arm_"+str(i),pt(.45,a,1.05))
        eb.sphere("sensor",pt(.10,a,.68),.11,"optics",16)

def arm():
    points=[Vector(v) for v in ((0,0,0),(1.25,0,.22),(2.38,0,-.1))]
    for i,p in enumerate(points):
        eb.sphere("joint",p,.16 if i==0 else .12,"steel_joint",20)
    for a,b in zip(points,points[1:]):
        rod("link",a,b,.085,"machined_alloy")
        off=Vector((0,.11,0))
        rod("actuator",a+off,b+off,.035,"bronze_accent")
    for sign in (-1,1):
        rod("finger",points[-1],(2.7,sign*.12,-.13),.035,"machined_alloy")
    eb.socket("socket_mount")
    eb.socket("socket_tool",(2.7,0,-.13))

def engine():
    # Hollow tapered bell, outward-facing exhaust at aft end.
    verts=[];faces=[];n=48
    for z,r in ((-.55,.43),(.55,.80),(-.55,.36),(.55,.73)):
        verts.extend(pt(z,i*math.tau/n,r) for i in range(n))
    for a,b in ((0,1),(3,2),(2,0),(1,3)):
        for i in range(n):
            j=(i+1)%n
            faces.append((a*n+i,a*n+j,b*n+j,b*n+i))
    mesh=bpy.data.meshes.new("bell");mesh.from_pydata(verts,[],faces);mesh.update()
    o=bpy.data.objects.new("nozzle",mesh);bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(eb.material("engine_metal"))
    ring("mount_flange",-.55,.43,.05,"steel_joint")
    ring("exhaust_rim",.55,.765,.025,"machined_alloy")
    eb.socket("socket_mount")
    eb.socket("socket_exhaust",(0,-.55,0))

def main():
    out=eb.parse_output()
    specs={"computation_core":lambda:barrel("computation_core",2.1,1.1),
           "reactor_module":lambda:barrel("reactor_module",2.3,1.1),
           "material_storage":lambda:barrel("material_storage",2.4,1.05),
           "propulsion_module":lambda:barrel("propulsion_module",2.8,1.05),
           "optical_telescope":telescope,"front_instrument_head":head,
           "manipulator_arm":arm,"engine_bell":engine}
    for name,fn in specs.items():
        eb.new_scene()
        eb._materials.clear()
        fn()
        eb.finalise(name,out)

if __name__=="__main__":
    main()
