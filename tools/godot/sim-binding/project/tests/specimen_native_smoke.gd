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
	for arm in [0, 1]:
		var sim: Object = ClassDB.instantiate("EverwardSim")
		if not check(sim.call("toggle_arm", arm) and sim.call("advance_ticks", 5000000), "release setup"):
			return
		var w: PackedFloat64Array = sim.call("get_arm_points", arm)[2]
		if not check(sim.call("add_specimen", "released", w[0], w[1], w[2], 0.06, "lot", 0.42) and sim.call("grasp_specimen", arm, "released") and sim.call("release_specimen", arm), "release"):
			return
		if not check(not sim.call("toggle_arm", arm) and sim.call("set_joint_targets", arm, 20.0, 20.0, 20.0) and sim.call("advance_ticks", 10000000), "withdrawal"):
			return
		var a: PackedFloat64Array = sim.call("get_arm_state", arm)["angles"]
		if not check(a[0] > 19.9 and a[1] > 19.9 and a[2] > 19.9, "released wrist still trapped"):
			return
		var p: PackedFloat64Array = sim.call("get_body_center", "released")
		if not check(p == w and sim.call("get_storage_used_kg") == 0.0, "released sample moved or credited"):
			return
		if not check(sim.call("set_joint_targets", arm, 0.0, 0.0, 0.0) and sim.call("advance_ticks", 10000000), "return command"):
			return
		var wrist: PackedFloat64Array = sim.call("get_arm_points", arm)[2]
		var distance := Vector3(wrist[0]-w[0], wrist[1]-w[1], wrist[2]-w[2]).length()
		if not check(distance >= 0.17999, "released specimen re-entered"):
			return
	for arm in [0, 1]:
		var reference: Object = ClassDB.instantiate("EverwardSim")
		if not check(reference.call("toggle_arm", arm) and reference.call("advance_ticks", 5000000) and reference.call("set_joint_targets", arm, 20.0, 20.0, 20.0) and reference.call("advance_ticks", 10000000), "reference pose"):
			return
		var target: PackedFloat64Array = reference.call("get_arm_points", arm)[2]
		var sim: Object = ClassDB.instantiate("EverwardSim")
		if not check(sim.call("add_specimen", "world-sample", target[0], target[1], target[2], 0.06, "lot", 0.42) and sim.call("toggle_arm", arm) and sim.call("advance_ticks", 5000000), "world specimen setup"):
			return
		if not check(not sim.call("grasp_specimen", arm, "world-sample") and sim.call("set_joint_targets", arm, 20.0, 20.0, 20.0) and sim.call("advance_ticks", 10000000) and not sim.call("grasp_specimen", arm, "world-sample"), "unselected approach must stop"):
			return
		if not check(sim.call("begin_specimen_acquisition", arm, "world-sample") and not sim.call("begin_specimen_acquisition", 1-arm, "world-sample"), "select acquisition"):
			return
		var approach: Dictionary = sim.call("plan_arm_path", arm, 20.0, 20.0, 20.0)
		if not check(approach.get("ok", false), "acquisition path"):
			return
		for a in approach["waypoints"]:
			if not check(sim.call("set_joint_targets", arm, a[0], a[1], a[2]) and sim.call("advance_ticks", 10000000), "acquisition follower"):
				return
		if not check(sim.call("get_body_center", "world-sample") == target and sim.call("get_storage_used_kg") == 0.0 and sim.call("grasp_specimen", arm, "world-sample"), "actual aligned grasp"):
			return
		var delivery: Dictionary = sim.call("plan_specimen_delivery", arm)
		if not check(delivery.get("ok", false), "delivery after world acquisition"):
			return
		for a in delivery["waypoints"]:
			if not check(sim.call("set_joint_targets", arm, a[0], a[1], a[2]) and sim.call("advance_ticks", 10000000), "delivery follower"):
				return
		if not check(sim.call("deliver_specimen", arm) and is_equal_approx(sim.call("get_inventory_kg", "lot"), 0.42), "world specimen delivered"):
			return
	print("SPECIMEN_GODOT_PASS both_arms=2 mass=0.42")
	quit(0)
