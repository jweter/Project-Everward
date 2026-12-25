extends "res://earned_eye/native_arm_visual.gd"
## The repaired starboard arm: the port arm's parts, mirrored, with a foot for a
## tool. Folded, it follows the native starboard joints. While the port arm works
## it plants its foot on the rock beside the wreck. The planted pose is
## presentation only: nothing collides, and the native arm stays stowed.
const CrashSite=preload("res://earned_eye/crash_site.gd")
## The planted foot, in the wreck's frame (+x starboard, +y up, -z ahead).
const FOOT := Vector3(1.30,-1.03,-2.65)
const PLANT_S := 1.6
## Looking and reading use the eye alone; nothing pushes on the wreck.
const NO_BRACE := ["survey","reading"]
var foot: Node3D
var planted:=false
var share:=-1.0      # 0 folded, 1 planted

func mount(wreck: Node3D) -> bool:
	hull_mount=HULL_MOUNT*Vector3(-1,1,1)
	if not super.mount(wreck):
		return false
	tool.hide()
	palm.hide()
	foot=holder(links[2].get_child(0),"BraceFoot",PrimeArm.foot())
	return true

func repaired(sim: Object) -> bool:
	return sim.has_method("get_fabricator") and bool(sim.get_fabricator(CrashSite.FAB["id"]).get("starboard_arm",false))

func folded(sim: Object) -> Array:
	return sim.get_arm_points(1).map(func(p): return Vector3(p[1],p[2],-p[0]))

## Shoulder, elbow, wrist and foot with the segments at their native lengths.
func braced(shoulder: Vector3) -> Array:
	var tip:=body.global_transform*FOOT
	var wrist:=tip+body.global_basis.y.normalized()*PrimeArm.LENGTH[2]
	var way:=wrist-shoulder
	var a: float=PrimeArm.LENGTH[0]
	var b: float=PrimeArm.LENGTH[1]
	var d:=clampf(way.length(),absf(a-b)+0.01,a+b-0.01)
	var along:=way.normalized()
	var lift:=body.global_basis.y.slide(along).normalized()
	var x:=(a*a-b*b+d*d)/(2.0*d)
	return [shoulder,shoulder+along*x+lift*sqrt(maxf(a*a-x*x,0.0)),wrist,tip]

func sync(sim: Object, online: bool) -> void:
	visible=sim!=null and online and repaired(sim)
	if not visible:
		share=-1.0
		return
	var rest:=folded(sim)
	if rest.size()!=4:
		hide()
		return
	var job:=String(sim.get_outcrop_job().get("kind",""))
	planted=not job.is_empty() and not job in NO_BRACE
	var target:=1.0 if planted else 0.0
	share=target if share<0.0 else move_toward(share,target,get_process_delta_time()/PLANT_S)
	var eased:=smoothstep(0.0,1.0,share)
	var down:=braced(rest[0])
	# Turn each segment from one pose to the other, so none of them stretches.
	joints[0].global_position=rest[0]
	for i in range(3):
		var from: Vector3=rest[i+1]-rest[i]
		var to: Vector3=down[i+1]-down[i]
		var turned:=from.normalized().slerp(to.normalized(),eased)
		joints[i+1].global_position=joints[i].global_position+turned*lerpf(from.length(),to.length(),eased)
	for i in range(3):
		place_link(links[i],joints[i].global_position,joints[i+1].global_position)
	turn_hinges(eased)
