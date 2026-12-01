extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, reason: String) -> bool:
	if not ok:
		printerr("SPECIMEN_GODOT_FAIL: " + reason)
		quit(1)
	return ok

func _run() -> void:
	if not check(ClassDB.class_exists("EverwardSim"), "extension missing"):
		return
	for arm in [0, 1]:
		var sim: Object = ClassDB.instantiate("EverwardSim")
		if not check(sim != null and sim.has_method("add_specimen") and sim.has_method("deliver_specimen"), "ABI missing"):
			return
		if not check(sim.call("toggle_arm", arm) and sim.call("advance_ticks", 5000000), "deployment"):
			return
		var w: PackedFloat64Array = sim.call("get_arm_points", arm)[2]
		if not check(sim.call("add_specimen", "sample", w[0], w[1], w[2], 0.06, "opaque-lot", 0.42), "register"):
			return
		if not check(sim.call("grasp_specimen", arm, "sample"), "grasp"):
			return
		if not check(not sim.call("deliver_specimen", arm) and not sim.call("set_velocity", 1.0, 0.0, 0.0), "premature delivery or movement"):
			return
		var path: Dictionary = sim.call("plan_specimen_delivery", arm)
		if not check(path.get("ok", false) and not path["waypoints"].is_empty(), "path"):
			return
		for a in path["waypoints"]:
			if not check(sim.call("set_joint_targets", arm, a[0], a[1], a[2]), "joint command"):
				return
			for i in range(600):
				if not check(sim.call("advance_ticks", 16667), "advance"):
					return
				var p: PackedFloat64Array = sim.call("get_body_center", "sample")
				var wrist: PackedFloat64Array = sim.call("get_arm_points", arm)[2]
				if not check(p.size() == 3 and abs(p[0]-wrist[0])+abs(p[1]-wrist[1])+abs(p[2]-wrist[2]) < 0.0001 and sim.call("get_storage_used_kg") == 0.0, "carry or premature credit"):
					return
		if not check(sim.call("deliver_specimen", arm) and not sim.call("deliver_specimen", arm), "delivery exactly once"):
			return
		if not check(sim.call("get_body_center", "sample").is_empty() and sim.call("get_held_specimen", arm) == "" and is_equal_approx(sim.call("get_inventory_kg", "opaque-lot"), 0.42), "mass or registry"):
			return
	print("SPECIMEN_GODOT_PASS both_arms=2 mass=0.42")
	quit(0)
