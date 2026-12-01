extends SceneTree
func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> bool:
	if not ok:
		printerr("MAPS_PREVIEW_FAIL: " + message)
		quit(1)
	return ok

func _until(scene: Node, phase: String) -> bool:
	for i in range(2400):
		if scene.state == phase:
			return true
		if scene.state == "blocked" or scene.state == "error":
			return false
		scene.step()
	return false

func _run() -> void:
	var scene: Node = load("res://maps_preview.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	for arm in [0, 1]:
		scene.buttons["port" if arm == 0 else "starboard"].pressed.emit()
		if not _check(scene.state == "idle", "fixture: " + str(scene.messages)):
			return
		var initial: Vector3 = scene.sample_mesh.position
		scene.buttons["deploy"].pressed.emit()
		if not _check(_until(scene, "deployed"), "deploy"):
			return
		scene.buttons["approach"].pressed.emit()
		if not _check(_until(scene, "aligned"), "approach"):
			return
		if not _check(scene.sample_mesh.position.is_equal_approx(initial) and scene.sim.get_storage_used_kg() == 0.0, "stationary specimen before grasp"):
			return
		scene.buttons["grasp"].pressed.emit()
		if not _check(scene.state == "held", "grasp"):
			return
		scene.buttons["transport"].pressed.emit()
		if not _check(_until(scene, "at_intake"), "transport"):
			return
		var p: PackedFloat64Array = scene.sim.get_body_center(scene.SAMPLE)
		if not _check(scene.sample_mesh.visible and not scene.sample_mesh.position.is_equal_approx(initial) and scene.sample_mesh.position.is_equal_approx(scene._point(p)) and scene.sim.get_storage_used_kg() == 0.0, "visible transport follows native state"):
			return
		scene.buttons["deliver"].pressed.emit()
		if not _check(scene.state == "delivered" and not scene.sample_mesh.visible and is_equal_approx(scene.sim.get_inventory_kg(scene.LOT), 0.42), "delivery"):
			return
		scene.deliver()
		if not _check(is_equal_approx(scene.sim.get_inventory_kg(scene.LOT), 0.42), "duplicate credit"):
			return
	print("MAPS_PREVIEW_PASS both_arms=2 buttons=pass visible_transport=pass mass=0.42")
	scene.queue_free()
	quit(0)
