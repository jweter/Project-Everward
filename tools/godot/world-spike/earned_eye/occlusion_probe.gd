extends SceneTree
# Diagnostic only: mesh triangle intersection from actual optical socket to native tip.
# Ignores self-occlusion by the articulated arm and specimen. No camera or sim mutation.
var meshes: Array[Dictionary]=[]
func _initialize() -> void:
	call_deferred("run")
func cache_meshes(parent: Node) -> void:
	for n in parent.find_children("*","MeshInstance3D",true,false):
		if n.is_visible_in_tree() and n.mesh!=null:
			var faces: PackedVector3Array=n.mesh.get_faces()
			if not faces.is_empty():
				meshes.append({"node":n,"faces":faces,"bounds":n.mesh.get_aabb()})
func blocking_mesh(origin: Vector3,tip: Vector3) -> String:
	var nearest:=1.0
	var label:=""
	for entry in meshes:
		var node: MeshInstance3D=entry.node
		if not node.is_visible_in_tree():
			continue
		var inv:=node.global_transform.affine_inverse()
		var a: Vector3=inv*origin
		var b: Vector3=inv*tip
		var bounds: AABB=entry.bounds
		if bounds.intersects_segment(a,b)==null and not bounds.has_point(a):
			continue
		var faces: PackedVector3Array=entry.faces
		for i in range(0,faces.size(),3):
			var hit=Geometry3D.segment_intersects_triangle(a,b,faces[i],faces[i+1],faces[i+2])
			if hit!=null:
				var ratio: float=a.distance_to(hit)/maxf(a.distance_to(b),0.000001)
				if ratio>0.001 and ratio<nearest and ratio<0.98:
					nearest=ratio
					label=str(node.get_path())
	return label
func coverage_pass(count: int, clear: int, held_count: int, held_clear: int) -> bool:
	# Absolute minima prevent a short route from passing; fractions prevent a longer,
	# more obstructed route from passing merely by accumulating enough clear poses.
	return count>=30 and clear>=22 and held_count>=24 and held_clear>=16 and clear*30>=count*22 and held_clear*24>=held_count*16
func run() -> void:
	if not coverage_pass(30,22,24,16) or coverage_pass(60,22,24,16) or coverage_pass(40,30,36,16) or coverage_pass(29,29,24,24) or coverage_pass(30,30,23,23):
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
	cache_meshes(eye.wreck_model)
	cache_meshes(eye.crash_site)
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
			var hit:=blocking_mesh(eye.camera.global_position,tip)
			if hit.is_empty():
				clear+=1
				if held:
					held_clear+=1
			else:
				blocked+=1
				hits[hit]=int(hits.get(hit,0))+1
		if r.state in ["complete","blocked"]:
			break
	print("OCCLUSION ",JSON.stringify({"mesh_count":meshes.size(),"frustum":count,"clear":clear,"blocked":blocked,"held":held_count,"held_clear":held_clear,"blockers":hits,"route_state":r.state}))
	quit(0 if r.state=="complete" and coverage_pass(count,clear,held_count,held_clear) else 1)
