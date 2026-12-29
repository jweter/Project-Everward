"""Reference-sheet Prime modules, differentiated editable previews in metres.

The exploded engineering reference governs shape and component identity. Keep
nominal mating faces; do not squeeze the parts to fit the conflicting overall
envelope. Shared material families remain compatible with the game fallback.
"""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import everward_build as eb


def pt(z, a, r):
    return (r * math.cos(a), -z, r * math.sin(a))


def rod(n, a, b, r, f, s=12):
    return eb.rod(n, a, b, r, f, sides=s)


def axial(n, z0, z1, r, f, s=32):
    return rod(n, (0, -z0, 0), (0, -z1, 0), r, f, s)


def ring(n, z, r, t, f):
    for i in range(24):
        rod(n, pt(z, i * math.tau / 24, r), pt(z, (i + 1) * math.tau / 24, r), t, f, 8)


def mesh_object(name, verts, faces, material):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.validate()
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(eb.material(material))
    return obj


def hollow_sleeve_geometry(z0, z1, outer_radius, inner_radius, sides=32):
    """Four annular walls; the forward aperture contains no solid end cap."""
    if not (z0 < z1 and 0 < inner_radius < outer_radius and sides >= 8):
        raise ValueError("Invalid hollow sleeve dimensions")
    rings = ((z0, outer_radius), (z1, outer_radius), (z0, inner_radius), (z1, inner_radius))
    verts = [pt(z, i * math.tau / sides, r) for z, r in rings for i in range(sides)]
    faces = []
    for a, b in ((0, 1), (3, 2), (2, 0), (1, 3)):
        for i in range(sides):
            j = (i + 1) % sides
            faces.append((a * sides + i, a * sides + j, b * sides + j, b * sides + i))
    return verts, faces


def hollow_sleeve(n, z0, z1, outer_radius, inner_radius, f, sides=32):
    verts, faces = hollow_sleeve_geometry(z0, z1, outer_radius, inner_radius, sides)
    return mesh_object(n, verts, faces, f)


def radial_point(z, a, r, tangent=0):
    x, y, h = pt(z, a, r)
    return (x - tangent * math.sin(a), y, h + tangent * math.cos(a))


def plate(name, z, a, r, width, length, depth, material):
    """Separate chamfered panel; tangent width, axial length and radial thickness."""
    w, h = width / 2, length / 2
    c = min(.05, w / 3, h / 3)
    outline = [(-w+c,-h),(w-c,-h),(w,-h+c),(w,h-c),
               (w-c,h),(-w+c,h),(-w,h-c),(-w,-h+c)]
    verts = [radial_point(z+ax, a, rr, t)
             for rr in (r-depth, r) for t, ax in outline]
    faces = [tuple(reversed(range(8))), tuple(range(8, 16))]
    faces.extend((i, (i+1)%8, (i+1)%8+8, i+8) for i in range(8))
    return mesh_object(name, verts, faces, material)


def flange(name, z, R, width=.12, inner=.68):
    hollow_sleeve(name, z-width/2, z+width/2, R, R*inner, "machined_alloy", 48)
    hollow_sleeve("collar_seal", z-.025, z+.025, R+.005, R-.025, "steel_joint", 48)
    for i in range(12):
        a=i*math.tau/12
        rod("collar_bolt",pt(z-width/2-.015,a,R-.10),
            pt(z-width/2+.025,a,R-.10),.033,"bronze_accent",8)


def end_flanges(L,R):
    flange("forward_mating_flange", .085, R-.035)
    flange("aft_mating_flange", L-.085, R-.035)


def sockets(L):
    eb.socket("socket_fwd")
    eb.socket("socket_aft", (0,-L,0))


def surface_fastener(z,a,r,t):
    rod("panel_fastener", radial_point(z,a,r-.018,t),
        radial_point(z,a,r+.018,t), .022, "bronze_accent", 8)


def computation_core():
    L,R=2.1,1.1
    axial("shielded_computer_housing",.08,L-.08,.72,"composite")
    end_flanges(L,R)
    flange("mid_bus_collar",L/2,R-.06,.09)
    for i in range(8):
        a=i*math.tau/8
        rod("structural_longeron",pt(.15,a,R-.13),pt(L-.15,a,R-.13),.047,"machined_alloy")
        for z in (.56,1.54):
            plate("compute_panel",z,a,.94,.58,.75,.075,"blasted_panel" if i%3==0 else "ceramic_tile")
            plate("access_latch",z-.20,a,.976,.14,.14,.04,"machined_alloy")
            plate("panel_inset",z+.13,a,.955,.28,.18,.025,"composite")
            for dz in (-.29,.29):
                for t in (-.22,.22):
                    surface_fastener(z+dz,a,.94,t)
        if i%2==0:
            rod("data_conduit",radial_point(.20,a,.89,.31),
                radial_point(L-.20,a,.89,.31),.028,"bronze_accent",8)
    sockets(L)


def reactor_module():
    L,R=2.3,1.1
    axial("reactor_pressure_housing",.10,L-.10,.68,"composite")
    end_flanges(L,R)
    for z in (.37,1.15,1.93):
        flange("reactor_clamp",z,R-.09,.085,.78)
    for i in range(8):
        a=i*math.tau/8
        plate("thermal_tile",1.15,a,.87,.50,1.46,.085,"ceramic_tile")
        # Distinct long exchanger banks and short coupling cuffs.
        for t in (-.20,.20):
            rod("heat_exchanger",radial_point(.42,a,.93,t),
                radial_point(1.88,a,.93,t),.058,"machined_alloy",16)
            for z in (.45,1.85):
                rod("coolant_coupling",radial_point(z-.045,a,.93,t),
                    radial_point(z+.045,a,.93,t),.076,"bronze_accent",12)
        for z in (.23,2.07):
            plate("coolant_manifold",z,a,.98,.34,.16,.12,"steel_joint")
        rod("coolant_return",pt(.30,a+.18,.86),pt(2.00,a+.18,.86),.033,"bronze_accent",10)
    sockets(L)


def cage(L,R):
    end_flanges(L,R)
    for i in range(8):
        a=i*math.tau/8
        b=a+math.tau/8
        rod("carbon_longeron",pt(.15,a,R-.11),pt(L-.15,a,R-.11),.040,"composite")
        for z0,z1 in ((.16,L/2),(L/2,L-.16)):
            rod("cage_diagonal",pt(z0,a,R-.11),pt(z1,b,R-.11),.024,"composite",8)
        for z in (.19,L/2,L-.19):
            eb.sphere("cage_node",pt(z,a,R-.11),.045,"bronze_accent",8)
    flange("mid_cage_band",L/2,R-.045,.10,.84)


def tank(label,z0,z1,a,center_radius,r):
    rod(label,pt(z0,a,center_radius),pt(z1,a,center_radius),r,"composite",24)
    for z in (z0,z1):
        eb.sphere(label+"_end",pt(z,a,center_radius),r,"composite",16)
    for z in (z0+.18,z1-.18):
        rod("canister_band",pt(z-.04,a,center_radius),pt(z+.04,a,center_radius),
            r+.015,"machined_alloy",24)


def material_storage():
    L,R=2.4,1.05
    cage(L,R)
    axial("storage_spine",.14,L-.14,.29,"machined_alloy")
    for i in range(6):
        a=i*math.tau/6
        tank("storage_canister",.38,2.02,a,.57,.24)
        plate("storage_latch",1.20,a,.93,.25,.28,.13,"machined_alloy")
        surface_fastener(1.12,a,.93,0)
        if i%2==0:
            plate("storage_guard",.80,a,.93,.41,.58,.06,"ceramic_tile")
    sockets(L)


def propulsion_module():
    L,R=2.8,1.05
    cage(L,R)
    axial("propulsion_core",.14,L-.14,.36,"machined_alloy")
    for i in range(4):
        a=i*math.tau/4
        tank("propellant_tank",.50,2.20,a,.54,.29)
        for z in (.30,2.43):
            plate("feed_manifold",z,a,.93,.34,.20,.19,"steel_joint")
        rod("feed_line",pt(.31,a+.26,.84),pt(2.51,a+.26,.84),.043,"bronze_accent",12)
        plate("thermal_guard",1.45,a+.35,.94,.37,.75,.06,"ceramic_tile")
    hollow_sleeve("injector_collar",2.58,2.70,.84,.38,"engine_metal",48)
    sockets(L)


def telescope():
    # Slender telescoping boom and a larger, open optical objective.
    axial("boom_stage_outer",.31,1.15,.23,"machined_alloy")
    axial("boom_stage_middle",1.15,1.90,.17,"steel_joint")
    axial("boom_stage_inner",1.90,2.58,.12,"machined_alloy")
    axial("boom_base",2.52,2.69,.39,"composite")
    hollow_sleeve("objective_shroud",0,.32,.60,.50,"machined_alloy")
    axial("lens",.025,.065,.46,"optics")
    for z,r in ((.35,.30),(1.12,.29),(1.88,.23),(2.57,.42)):
        axial("coupling",z-.045,z+.045,r,"steel_joint")
        ring("seal",z,r,.014,"bronze_accent")
    for i in range(3):
        a=i*math.tau/3
        rod("boom_service_line",pt(.41,a,.25),pt(1.08,a,.25),.016,"composite",8)
    sockets(2.7)


def head():
    L,R=.9,1.05
    axial("instrument_head_core",.05,L-.05,.70,"composite")
    end_flanges(L,R)
    axial("sensor_face",.015,.085,.69,"machined_alloy")
    hollow_sleeve("optical_bearing",.10,.20,.48,.29,"steel_joint",32)
    for i in range(8):
        a=i*math.tau/8
        plate("instrument_panel",.45,a,.91,.48,.42,.10,"blasted_panel" if i%2 else "ceramic_tile")
        for z in (.30,.60):
            surface_fastener(z,a,.91,0)
    for i in range(4):
        a=math.pi/4+i*math.pi/2
        rod("arm_bearing",pt(.45,a,.77),pt(.45,a,1.04),.15,"steel_joint",24)
        rod("arm_bearing_seal",pt(.45,a,1.00),pt(.45,a,1.05),.127,"bronze_accent",24)
        eb.socket("socket_arm_"+str(i),pt(.45,a,1.05))
        eb.sphere("sensor",pt(.23,a,.72),.077,"optics",16)
    sockets(L)


def parent_keep_world(obj,parent):
    bpy.context.view_layer.update()
    world=obj.matrix_world.copy()
    obj.parent=parent
    obj.matrix_world=world


def pivot(name,pos,parent=None):
    obj=bpy.data.objects.new(name,None)
    bpy.context.scene.collection.objects.link(obj)
    obj.location=pos
    if parent:
        parent_keep_world(obj,parent)
    return obj


def arm():
    points=[Vector(v) for v in ((0,0,0),(1.25,0,.22),(2.38,0,-.1))]
    shoulder=pivot("joint_shoulder",points[0])
    elbow=pivot("joint_elbow",points[1],shoulder)
    wrist=pivot("joint_wrist",points[2],elbow)
    joints=(shoulder,elbow,wrist)
    for i,p in enumerate(points):
        r=(.16,.135,.115)[i]
        motor=rod("joint_motor",p+Vector((0,-.13,0)),p+Vector((0,.13,0)),r,"steel_joint",24)
        parent_keep_world(motor,joints[i])
        for sign in (-1,1):
            cover=rod("bearing_cover",p+Vector((0,sign*.13,0)),
                      p+Vector((0,sign*.16,0)),r*.82,"bronze_accent",20)
            parent_keep_world(cover,joints[i])
    for i,(a,b) in enumerate(zip(points,points[1:])):
        # Pair of structural rails with a parallel actuator and dark link shell.
        for sign in (-1,1):
            off=Vector((0,sign*.075,0))
            parent_keep_world(rod("link_rail",a+off,b+off,.048,"machined_alloy"),joints[i])
        parent_keep_world(rod("actuator_body",a+(b-a)*.20,a+(b-a)*.67,.086,"composite",16),joints[i])
        parent_keep_world(rod("actuator_rod",a+(b-a)*.62,a+(b-a)*.92,.036,"steel_joint",16),joints[i])
        parent_keep_world(rod("power_line",a+Vector((0,.16,0)),b+Vector((0,.16,0)),.019,"bronze_accent",8),joints[i])
    for sign in (-1,1):
        obj=rod("tool_finger",points[-1],(2.7,sign*.12,-.13),.044,"machined_alloy")
        parent_keep_world(obj,wrist)
    eb.socket("socket_mount")
    parent_keep_world(eb.socket("socket_tool",(2.7,0,-.13)),wrist)


def engine():
    # Hollow tapered bell, outward-facing exhaust at aft end.
    verts=[];faces=[];n=48
    for z,r in ((-.55,.43),(.55,.80),(-.55,.36),(.55,.73)):
        verts.extend(pt(z,i*math.tau/n,r) for i in range(n))
    for a,b in ((0,1),(3,2),(2,0),(1,3)):
        for i in range(n):
            j=(i+1)%n
            faces.append((a*n+i,a*n+j,b*n+j,b*n+i))
    mesh_object("nozzle",verts,faces,"engine_metal")
    ring("mount_flange",-.55,.43,.05,"steel_joint")
    ring("exhaust_rim",.55,.765,.025,"machined_alloy")
    hollow_sleeve("throat_collar",-.49,-.36,.49,.365,"steel_joint",48)
    for i in range(8):
        a=i*math.tau/8
        rod("nozzle_mount_bolt",pt(-.52,a,.45),pt(-.40,a,.45),.026,"bronze_accent",8)
    eb.socket("socket_mount")
    eb.socket("socket_exhaust",(0,-.55,0))


def main():
    out=eb.parse_output()
    specs={"computation_core":computation_core,"reactor_module":reactor_module,
           "material_storage":material_storage,"propulsion_module":propulsion_module,
           "optical_telescope":telescope,"front_instrument_head":head,
           "manipulator_arm":arm,"engine_bell":engine}
    for name,fn in specs.items():
        eb.new_scene()
        eb._materials.clear()
        fn()
        eb.apply_reference_finish()
        eb.finalise(name,out)


if __name__=="__main__":
    main()
