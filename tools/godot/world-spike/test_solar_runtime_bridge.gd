extends SceneTree

const ProbeMark1 = preload("res://probe_mark1.gd")
const SolarVisual = preload("res://solar_fan_visual.gd")
const SolarBridge = preload("res://solar_runtime_bridge.gd")


class FakeSolarSim:
	extends RefCounted
	var state: Dictionary = {}
	var fitted := false
	var star_direction := Vector3.ZERO
	var irradiance := -1.0
	var occlusion := -1.0

	func get_solar_state() -> Dictionary:
		return state

	func fit_mark1_solar_arrays() -> void:
		fitted = true

	func set_solar_star(direction: Vector3, flux: float, shadow: float) -> void:
		star_direction = direction
		irradiance = flux
		occlusion = shadow


func _fail(message: String) -> void:
	printerr("SOLAR_MOUNTS_RUNTIME_FAIL: " + message)
	quit(1)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var ship := Node3D.new()
	ship.name = "Ship"
	root.add_child(ship)
	ship.position = Vector3(3.0, 6.0, 2.0)
	ship.rotation_degrees = Vector3(7.0, -11.0, 18.0)
	var before := ship.global_transform
	var sockets: Dictionary = ProbeMark1.build(ship)
	var visual := SolarVisual.new()
	var rotor: Dictionary = {}
	var hinge: Dictionary = {}
	for side in ["dorsal", "ventral"]:
		var part := ship.get_node_or_null("solar_array_" + side) as Node3D
		if part == null or not visual.bind_fan(side, part):
			_fail("missing independently bindable " + side + " collector")
			return
		if not visual.has_independent_tilt_joint(side):
			_fail("no replaceable second-axis tilt hinge for " + side)
			return
		rotor[side] = part.find_child("solar_tracker_roll", true, false) as Node3D
		hinge[side] = part.find_child("solar_tracker_tilt", true, false) as Node3D
		if hinge[side] == null or rotor[side] == null:
			_fail("solar mount scene hierarchy missing " + side)
			return
		var expected: Vector3 = sockets["solar_" + side]
		var actual: Vector3 = ship.to_local((hinge[side] as Node3D).global_position)
		if not expected.is_equal_approx(actual):
			_fail("rendered fan and C++ rest collision mount differ: " + side)
			return
		for index in 4:
			var section := (hinge[side] as Node3D).get_node_or_null(
					"solar_panel_section_%02d" % index) as Node3D
			if section == null or section.get_node_or_null(
					"socket_component_panel_%02d" % index) == null:
				_fail("replaceable panel section/socket missing: " + side)
				return
	if not sockets.has("radiator_port") or not sockets.has("radiator_starboard"):
		_fail("solar modules replaced thermal radiators rather than coexisting")
		return

	var sim := FakeSolarSim.new()
	if not SolarBridge.configure_solar_demo(sim, Vector3.UP):
		_fail("opt-in demo star configuration refused")
		return
	if not sim.fitted or not sim.star_direction.is_equal_approx(Vector3(0, 0, 1)):
		_fail("Godot to simulation star coordinate bridge wrong")
		return
	if not is_equal_approx(sim.irradiance, 1361.0) or not is_zero_approx(sim.occlusion):
		_fail("demo scenario inputs wrong")
		return
	sim.state = {
		"dorsal": {"gimbal_rad": PI / 2.0, "tilt_rad": PI / 7.0,
				"deployed": true, "tracking": true},
		"ventral": {"gimbal_rad": -PI / 4.0, "tilt_rad": -PI / 6.0,
				"deployed": true, "tracking": true},
		"generation_w": 3500.0,
	}
	if SolarBridge.sync_from_sim(sim, visual) != 2:
		_fail("did not consume both independent native-compatible motor records")
		return
	var dorsal_pos := ship.to_local((hinge["dorsal"] as Node3D).global_position)
	# The owner's observable: sim +90 degrees rotates the ABOVE collector
	# around the hull's spine to PORT, not starboard. Tilting the panel
	# must not move its pivot/collision centre.
	if not dorsal_pos.is_equal_approx(Vector3(-2.35, 0, 0.94)):
		_fail("C++ +90 dorsal ABOVE-to-PORT collision/render parity: " + str(dorsal_pos))
		return
	var ventral_basis := (rotor["ventral"] as Node3D).transform.basis
	if not ship.global_transform.is_equal_approx(before):
		_fail("solar motors steered the probe")
		return
	# Native state is authoritative; bad/missing per-array telemetry must
	# leave that array at its LAST SAFE POSE, without changing the other.
	sim.state = {
		"dorsal": {"gimbal_rad": INF, "tilt_rad": 0.0},
		"ventral": {"gimbal_rad": -PI / 4.0, "tilt_rad": -PI / 6.0},
	}
	if SolarBridge.sync_from_sim(sim, visual) != 1:
		_fail("invalid dorsal telemetry was not rejected")
		return
	if not (rotor["ventral"] as Node3D).transform.basis.is_equal_approx(ventral_basis):
		_fail("bad dorsal state altered ventral motor")
		return
	if not ship.global_transform.is_equal_approx(before):
		_fail("invalid state modified hull")
		return
	if SolarBridge.sync_from_sim(RefCounted.new(), visual) != 0:
		_fail("missing native API should fail closed")
		return
	print("SOLAR_MOUNTS_RUNTIME_PASS mounts=2 independent_tilt=2 slots=8 " +
			"above_to_port=yes native_schema=2 invalid_state_safe=yes " +
			"thermal_radiators_separate=yes hull_motion=none")
	quit(0)
