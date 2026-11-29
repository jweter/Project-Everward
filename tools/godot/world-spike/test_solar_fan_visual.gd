extends SceneTree

# Pure Godot tests for the authoritative-angle visual adapter. Real GLB
# import is validated separately; no production assets are required here.
const SolarFanVisual = preload("res://solar_fan_visual.gd")


func _fail(message: String) -> void:
	printerr("SOLAR_VISUAL_TEST_FAIL: " + message)
	quit(1)


func _fixture(parent: Node3D, label: String) -> Dictionary:
	var module := Node3D.new()
	module.name = label
	parent.add_child(module)
	var rotor := Node3D.new()
	rotor.name = "solar_tracker_roll"
	module.add_child(rotor)
	var socket := Node3D.new()
	socket.name = "socket_component_test"
	socket.position = Vector3(1, 0, 0)
	rotor.add_child(socket)
	return {"module": module, "rotor": rotor, "socket": socket}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var ship := Node3D.new()
	ship.name = "probe_hull"
	root.add_child(ship)
	ship.position = Vector3(5, 6, 7)
	ship.rotation_degrees = Vector3(14, -25, 30)
	var hull_before := ship.global_transform
	var dorsal := _fixture(ship, "dorsal")
	var ventral := _fixture(ship, "ventral")
	var controls := SolarFanVisual.new()
	if not controls.bind_fan("dorsal", dorsal["module"]):
		_fail("cannot bind dorsal motor")
		return
	if not controls.bind_fan("ventral", ventral["module"]):
		_fail("cannot bind ventral motor")
		return
	if controls.bind_fan("not_a_fan", dorsal["module"]):
		_fail("unknown side bound unexpectedly")
		return
	if not controls.apply_authoritative_angle("dorsal", PI / 2.0):
		_fail("dorsal angle rejected")
		return
	if not controls.apply_authoritative_angle("ventral", -PI / 2.0):
		_fail("ventral angle rejected")
		return
	var dorsal_basis := (dorsal["rotor"] as Node3D).transform.basis
	var ventral_basis := (ventral["rotor"] as Node3D).transform.basis
	# C++ +X rotation maps to Godot -Z; sim +Y normal is Godot +X.
	if not (dorsal_basis * Vector3.RIGHT).is_equal_approx(Vector3.DOWN):
		_fail("positive simulation angle mapped to wrong Godot basis")
		return
	if not (ventral_basis * Vector3.RIGHT).is_equal_approx(Vector3.UP):
		_fail("negative angle mapped to wrong Godot basis")
		return
	if not ship.global_transform.is_equal_approx(hull_before):
		_fail("solar motor modified hull pose or attitude")
		return
	if not controls.apply_authoritative_angle("dorsal", PI / 2.0):
		_fail("repeated motor update failed")
		return
	if not (dorsal["rotor"] as Node3D).transform.basis.is_equal_approx(dorsal_basis):
		_fail("repeat angle accumulated rotation instead of absolute orientation")
		return
	var dorsal_before := (dorsal["rotor"] as Node3D).transform.basis
	if controls.apply_authoritative_angle("dorsal", INF):
		_fail("nonfinite authoritative angle accepted")
		return
	if not (dorsal["rotor"] as Node3D).transform.basis.is_equal_approx(dorsal_before):
		_fail("invalid angle mutated motor")
		return
	if not (ventral["rotor"] as Node3D).transform.basis.is_equal_approx(ventral_basis):
		_fail("updating one motor altered the other motor")
		return

	controls.unbind_fan("dorsal")
	if controls.apply_authoritative_angle("dorsal", 0.0):
		_fail("unbound fan accepted a new command")
		return
	var replacement := _fixture(ship, "replacement_dorsal")
	if not controls.bind_fan("dorsal", replacement["module"]):
		_fail("cannot replace fan hardware")
		return
	if not controls.apply_authoritative_angle("dorsal", PI / 2.0):
		_fail("replacement fan cannot rotate")
		return
	if not (replacement["rotor"] as Node3D).transform.basis.x.is_equal_approx(Vector3.DOWN):
		_fail("replacement fan orientation differs from original")
		return
	if not ship.global_transform.is_equal_approx(hull_before):
		_fail("upgrading a fan altered probe transform")
		return
	print("SOLAR_FAN_VISUAL_PASS independent=2 parity=+X_to_-Z repeat=stable replace=yes hull_motion=none")
	quit(0)
