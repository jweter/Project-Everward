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
		if not _check(not scene.fixture_sample.visible and not scene.fixture_fragments[0].visible and not scene.closeup, "empty fixture on reset"):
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
		if not _check(scene.fixture_sample.visible and scene.closeup and not scene.fixture_fragments[0].visible, "intake representation and close-up"):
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
		if not _check(is_equal_approx(scene.fixture_jaw.position.y, scene.JAW_SEATED_Y) and scene.links[0].visible, "native restraint closes jaw and port arm visible"):
			return
		var before: float = scene.sim.get_stored_energy_j()
		scene.buttons["low"].pressed.emit()
		if not _check(is_equal_approx(scene.fixture_ram.position.y, 0.28) and is_equal_approx(scene.sim.get_preview_crusher_travel_m(), 0.01), "low load travel"):
			return
		scene.buttons["crush"].pressed.emit()
		var journal: Array = scene.sim.get_research_observations()
		if not _check(journal.size() == 2 and journal[1].outcome == "no fracture" and journal[1].force_n == 250.0 and is_equal_approx(scene.sim.get_inventory_kg(scene.LOT), 0.42) and is_equal_approx(before - scene.sim.get_stored_energy_j(), 100.0) and scene.buttons["higher_load"].disabled, "bounded negative result"):
			return
		if not _check(scene.fixture_sample.visible and not scene.fixture_fragments[0].visible, "negative result leaves specimen intact"):
			return
		scene.buttons["high"].pressed.emit()
		if not _check(is_equal_approx(scene.fixture_ram.position.y, 0.26) and is_equal_approx(scene.sim.get_preview_crusher_travel_m(), 0.03), "high load travel"):
			return
		if not _check(not scene.buttons["higher_load"].disabled, "higher load unlocked"):
			return
		scene.buttons["higher_load"].pressed.emit()
		if not _check(scene.sim.get_research_observations().size() == 3 and scene.sim.get_research_observations()[2].outcome == "fractured" and scene.sim.get_research_observations()[2].force_n == 750.0 and is_equal_approx(scene.sim.get_inventory_kg(scene.LOT + "-F"), 0.42) and scene.sim.get_inventory_kg(scene.LOT) == 0.0 and is_equal_approx(before - scene.sim.get_stored_energy_j(), 200.0) and not scene.sim.is_preview_crusher_seated(), "fracture and mass conservation"):
			return
		if not _check(not scene.fixture_sample.visible and is_equal_approx(scene.fixture_jaw.position.y, scene.JAW_OPEN_Y) and scene.sim.get_preview_crusher_travel_m() == 0.0, "fracture opens fixture"):
			return
		for fragment in scene.fixture_fragments:
			if not _check(fragment.visible, "native fragment lot shown"):
				return
		var checkpoint_path := "user://maps_checkpoint_smoke_%s.json" % str(OS.get_process_id())
		var snapshot: String = scene.sim.save_research_checkpoint()
		if not _check(not snapshot.is_empty() and scene.save_checkpoint(checkpoint_path), "disk checkpoint saved"):
			return
		scene.reset_preview(arm)
		if not _check(scene.load_checkpoint(checkpoint_path), "disk checkpoint loaded into fresh sim"):
			return
		DirAccess.remove_absolute(checkpoint_path)
		if not _check(scene.sim.save_research_checkpoint() == snapshot and scene.fixture_fragments[0].visible and not scene.fixture_sample.visible and scene.buttons["higher_load"].disabled, "journal and physical state restored"):
			return
		scene.buttons["camera"].pressed.emit()
		if not _check(not scene.closeup, "return to overview"):
			return
	print("MAPS_PREVIEW_PASS both_arms=2 buttons=pass visible_transport=pass mass=0.42 inspection=pass crush=pass fixture_visual=pass journal_checkpoint=pass")
	scene.queue_free()
	quit(0)
