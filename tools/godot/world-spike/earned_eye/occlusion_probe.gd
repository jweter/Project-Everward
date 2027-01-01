extends SceneTree
# Diagnostic only: mesh triangle intersection from actual optical socket to native tip.
# Ignores self-occlusion by the articulated arm and specimen. No camera or sim mutation.
const Visibility = preload("res://earned_eye/chaos_arm_visibility.gd")
var visibility := Visibility.new()
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	if not visibility.coverage_pass(30,22,24,16) or visibility.coverage_pass(60,22,24,16) or visibility.coverage_pass(40,30,36,16) or visibility.coverage_pass(29,29,24,24) or visibility.coverage_pass(30,30,23,23):
		push_error("Occlusion coverage gate self-test failed")
		quit(1)
		return
	var eye=load("res://earned_eye/awakening.tscn").instantiate()
	eye.running=false
	root.add_child(eye)
	if not eye.ready_for_boot or not eye.route_optical_power(true):
		quit(1)
		return
	var r=eye.terminal.recovery
	r.action.pressed.emit()
	eye.set_work_view(true)
	visibility.cache_meshes(eye.wreck_model)
	visibility.cache_meshes(eye.crash_site)
	var count:=0
	var blocked:=0
	var clear:=0
	var held_count:=0
	var held_clear:=0
	var hits: Dictionary={}
	for i in range(600):
		eye.step(0.25)
		var tip: Vector3=eye.native_arm.joints[3].global_position
		if eye.camera.is_position_in_frustum(tip):
			count+=1
			var held: bool=eye.sim.get_held_specimen(0)==r.TARGET
			if held:
				held_count+=1
			var hit:=visibility.blocking_mesh(eye.camera.global_position,tip)
			if hit.is_empty():
				clear+=1
				if held:
					held_clear+=1
			else:
				blocked+=1
				hits[hit]=int(hits.get(hit,0))+1
		if r.state in ["complete","blocked"]:
			break
	print("OCCLUSION ",JSON.stringify({"mesh_count":visibility.meshes.size(),"frustum":count,"clear":clear,"blocked":blocked,"held":held_count,"held_clear":held_clear,"blockers":hits,"route_state":r.state}))
	quit(0 if r.state=="complete" and visibility.coverage_pass(count,clear,held_count,held_clear) else 1)
