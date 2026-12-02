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
		if not _check(scene.sim.get_research_samples().is_empty() and not scene.sim.run_research_question(scene.LOT, "inspect").accepted, "no inspection before collection"):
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
		if not _check(scene.sim.get_research_samples().has(scene.LOT), "delivered sample is researchable"):
			return
		var energy: float = scene.sim.get_stored_energy_j()
		scene.buttons["inspect"].pressed.emit()
		var observations: Array = scene.sim.get_research_observations()
		if not _check(observations.size() == 1 and observations[0].outcome == "observed" and is_equal_approx(observations[0].mass_kg, 0.42) and is_equal_approx(energy - scene.sim.get_stored_energy_j(), 10.0), "native inspection and energy debit"):
			return
		if not _check(not scene.sim.run_research_question(scene.LOT, "crush").accepted and not scene.sim.run_research_question(scene.LOT, "inspect").accepted and is_equal_approx(scene.sim.get_inventory_kg(scene.LOT), 0.42), "no invented crusher or duplicate inspection"):
			return
		scene.buttons["seat"].pressed.emit()
		if not _check(_until(scene, "delivered") and scene.sim.is_preview_crusher_seated(), "restraint"):
			return
		var before: float = scene.sim.get_stored_energy_j()
		scene.buttons["low"].pressed.emit()
		scene.buttons["crush"].pressed.emit()
		var journal: Array = scene.sim.get_research_observations()
		if not _check(journal.size() == 2 and journal[1].outcome == "no fracture" and journal[1].force_n == 250.0 and is_equal_approx(scene.sim.get_inventory_kg(scene.LOT), 0.42) and is_equal_approx(before - scene.sim.get_stored_energy_j(), 100.0) and scene.buttons["higher_load"].disabled, "bounded negative result"):
			return
		scene.buttons["high"].pressed.emit()
		if not _check(not scene.buttons["higher_load"].disabled, "higher load unlocked"):
			return
		scene.buttons["higher_load"].pressed.emit()
		if not _check(scene.sim.get_research_observations().size() == 3 and scene.sim.get_research_observations()[2].outcome == "fractured" and scene.sim.get_research_observations()[2].force_n == 750.0 and is_equal_approx(scene.sim.get_inventory_kg(scene.LOT + "-F"), 0.42) and scene.sim.get_inventory_kg(scene.LOT) == 0.0 and is_equal_approx(before - scene.sim.get_stored_energy_j(), 200.0) and not scene.sim.is_preview_crusher_seated(), "fracture and mass conservation"):
			return
	print("MAPS_PREVIEW_PASS both_arms=2 buttons=pass visible_transport=pass mass=0.42 inspection=pass crush=pass")
	scene.queue_free()
	quit(0)
