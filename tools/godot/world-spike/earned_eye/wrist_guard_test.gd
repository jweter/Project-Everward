extends SceneTree

func _initialize():
	call_deferred("check")

func check():
	var arm = preload("native_arm_visual.gd").new()
	root.add_child(arm)
	for i in 3:
		var node = MeshInstance3D.new()
		arm.add_child(node)
		arm.links.append(node)
	var wrist = arm.links[2]
	var previous = Vector3.ZERO
	for v in [0.94999, 0.95001, 0.94999]:
		var axis = Vector3(sqrt(1.0-v*v), 0, -v)
		arm.place_link(wrist, Vector3.ZERO, axis)
		if not wrist.visible or (previous != Vector3.ZERO and previous.dot(wrist.global_basis.x) < 0.9999):
			quit(1)
			return
		previous = wrist.global_basis.x
	arm.place_link(wrist, Vector3.ZERO, Vector3.UP * 0.00005)
	if wrist.visible:
		quit(1)
		return
	print("PASS wrist threshold round trip and collapsed link")
	quit(0)
