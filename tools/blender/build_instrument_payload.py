"""Prime instrument payload, exploded reference item 7, metres."""
import math
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
import everward_build as eb
import bpy

def build():
    out=eb.parse_output()
    eb.new_scene()
    L=4.2
    n=12
    # Forward mating face at origin; Blender -Y exports to Godot +Z (aft).
    def p(z,a,r):
        return (r*math.cos(a),-z,r*math.sin(a))
    def rod(name,a,b,r,f,sides=8):
        return eb.rod(name,a,b,r,f,sides=sides)
    for z in (.10,1.40,2.80,4.10):
        for i in range(n):
            a,b=math.tau*i/n,math.tau*(i+1)/n
            rod("frame_ring",p(z,a,.98),p(z,b,.98),.045,"machined_alloy")
    for i in range(n):
        a,b=math.tau*i/n,math.tau*(i+1)/n
        rod("longeron",p(.10,a,.98),p(4.10,a,.98),.035,"machined_alloy")
        for z0,z1 in ((.10,1.40),(1.40,2.80),(2.80,4.10)):
            rod("diagonal",p(z0,a,.98),p(z1,b,.98),.024,"composite",8)
            rod("reverse_diagonal",p(z0,b,.98),p(z1,a,.98),.024,"composite",8)
        for z in (.10,1.40,2.80,4.10):
            eb.sphere("truss_joint",p(z,a,.98),.045,"bronze_accent",segments=8)
    for z in (.075,4.125):
        # Open annular mating flange, not a solid disc.
        for i in range(24):
            a,b=math.tau*i/24,math.tau*(i+1)/24
            rod("flange",p(z,a,.95),p(z,b,.95),.065,"steel_joint")
            rod("flange_bolt",p(z-.035,a,.95),p(z+.035,a,.95),.025,"bronze_accent",6)
    for x in (-.36,.36):
        rod("pressure_vessel",(x,-1.75,0),(x,-3.55,0),.30,"composite",24)
        for y in (-1.75,-3.55):
            eb.sphere("vessel_end",(x,y,0),.30,"composite",segments=20)
        for y in (-2.0,-3.2):
            rod("vessel_band",(x,y-.04,0),(x,y+.04,0),.32,"steel_joint",24)
    for i in range(4):
        a=i*math.pi/2
        obj=eb.box("equipment_panel",p(.83,a,.82),(.75,1.15,.12),"blasted_panel")
        obj.rotation_euler.y=math.pi/2-a
        for z in (.31,1.35):
            for off in (-.28,.28):
                pos=p(z,a,.90)
                t=(-math.sin(a),0,math.cos(a))
                v=tuple(pos[k]+off*t[k] for k in range(3))
                eb.sphere("panel_fastener",v,.025,"bronze_accent",segments=8)
    for a in (.3,2.0,3.6,5.2):
        rod("coolant_line",p(.2,a,.87),p(4.0,a,.87),.022,"bronze_accent",8)
    eb.socket("socket_fwd",(0,0,0))
    eb.socket("socket_aft",(0,-L,0))
    eb.socket("socket_radiator_top",(0,-1.25,1.05))
    eb.socket("socket_radiator_bottom",(0,-1.25,-1.05))
    eb.apply_reference_finish()
    eb.finalise("instrument_payload",out)

if __name__=="__main__":
    build()
