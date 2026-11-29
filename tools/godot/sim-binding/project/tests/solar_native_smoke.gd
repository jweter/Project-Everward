extends SceneTree

# Real GDExtension contract test. Unlike the Godot world-spike fixture, this
# intentionally instantiates the compiled EverwardSim class inside Godot and
# exercises its C++ solar motor -> binding -> Dictionary chain. Run only after
# building the pinned native extension and importing this project.
#
# Scenario assumption: one unobscured star at +simulation Y and 1 AU flux.
# It tests hardware state and power, not a production space environment.

func _fail(reason: String) -> void:
	printerr("SOLAR_NATIVE_SMOKE_FAIL: " + reason)
	quit(1)


func _equal_arrays(a: PackedFloat64Array, b: PackedFloat64Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if not is_equal_approx(a[i], b[i]):
			return false
	return true


func _initialize() -> void:
	call_deferred("_check_native")


func _check_native() -> void:
	if not ClassDB.class_exists("EverwardSim"):
		_fail("the compiled EverwardSim extension is not registered")
		return
	var sim: Object = ClassDB.instantiate("EverwardSim")
	if sim == null:
		_fail("could not instantiate EverwardSim")
		return
	for method in ["fit_mark1_solar_arrays", "set_solar_star",
			"get_solar_state", "advance_ticks", "get_position",
			"get_attitude"]:
		if not sim.has_method(method):
			_fail("missing native solar API: " + method)
			return
	var position_before: PackedFloat64Array = sim.call("get_position")
	var attitude_before: PackedFloat64Array = sim.call("get_attitude")
	sim.call("fit_mark1_solar_arrays")

	var installed: Variant = sim.call("get_solar_state")
	if not (installed is Dictionary):
		_fail("solar readout is not a Dictionary")
		return
	for side in ["dorsal", "ventral"]:
		var item: Variant = (installed as Dictionary).get(side)
		if not (item is Dictionary) or not bool((item as Dictionary).get("deployed", false)):
			_fail(side + " array missing or not deployed")
			return

	# Exercise automatic C++ tracking to convergence. The per-motor slew
	# rate is 0.35 rad/s and a 90-degree move takes about 4.5 s.
	sim.call("set_solar_star", Vector3(0.0, 1.0, 0.0), 1361.0, 0.0)
	sim.call("advance_ticks", 8_000_000)
	var state: Variant = sim.call("get_solar_state")
	if not (state is Dictionary):
		_fail("no runtime solar state after simulation tick")
		return
	var report := state as Dictionary
	for side in ["dorsal", "ventral"]:
		var value: Variant = report.get(side)
		if not (value is Dictionary):
			_fail("missing runtime side " + side)
			return
		var motor := value as Dictionary
		if not bool(motor.get("tracking", false)):
			_fail("automatic tracking did not engage for " + side)
			return
		if not is_finite(float(motor.get("gimbal_rad", INF))) or \
				not is_finite(float(motor.get("tilt_rad", INF))):
			_fail("nonfinite " + side + " native motor state")
			return
	if not is_equal_approx(float((report["dorsal"] as Dictionary)["gimbal_rad"]),
			-PI / 2.0):
		_fail("dorsal gimbal does not turn toward a +Y star")
		return
	var watts := float(report.get("generation_w", -1.0))
	# Two 6 m² collectors * 0.22 efficiency * 1361 W/m² = 3593.04 W
	# at normal incidence. This detects silent loss of one collector.
	if absf(watts - 3593.04) > 1.0:
		_fail("incorrect total generation; expected 3593.04 W, got " + str(watts))
		return
	if not _equal_arrays(position_before, sim.call("get_position")) or \
			not _equal_arrays(attitude_before, sim.call("get_attitude")):
		_fail("solar tracking applied propulsion or changed hull attitude")
		return

	# Complete occlusion must stop solar generation without changing the
	# existing motor readout ABI or attempting to steer the spacecraft.
	sim.call("set_solar_star", Vector3(0.0, 1.0, 0.0), 1361.0, 1.0)
	sim.call("advance_ticks", 200_000)
	var shadowed: Dictionary = sim.call("get_solar_state")
	if absf(float(shadowed.get("generation_w", -1.0))) > 0.01:
		_fail("occluded arrays generated energy")
		return
	if not _equal_arrays(position_before, sim.call("get_position")) or \
			not _equal_arrays(attitude_before, sim.call("get_attitude")):
		_fail("solar occlusion affected hull motion")
		return
	print("SOLAR_NATIVE_SMOKE_PASS arrays=2 tracking=automatic " +
			"motor_abi=valid watts=3593.04 eclipse=zero propulsion=untouched")
	quit(0)
