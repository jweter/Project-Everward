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
	# main.gd::_sim_to_godot maps (x,y,z)->(y,z,-x), det=-1.
	# Positive simulation +X angle must rotate Godot +X toward +Y.
	if not (dorsal_basis * Vector3.RIGHT).is_equal_approx(Vector3.UP):
		_fail("positive simulation angle mapped to wrong Godot basis")
		return
	# At zero the dorsal array is ABOVE. +90 simulation gimbal must
	# carry that surface to PORT (-Godot X), per Claude's contract and
	# the observed original Blender GLB in an independent import test.
	if not (dorsal_basis * Vector3.UP).is_equal_approx(Vector3.LEFT):
		_fail("dorsal +90 simulation gimbal did not move ABOVE to PORT")
		return
	if not (ventral_basis * Vector3.RIGHT).is_equal_approx(Vector3.DOWN):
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
	if not (replacement["rotor"] as Node3D).transform.basis.x.is_equal_approx(Vector3.UP):
		_fail("replacement fan orientation differs from original")
		return
	if not ship.global_transform.is_equal_approx(hull_before):
		_fail("upgrading a fan altered probe transform")
		return
	# Claude's PR #491 adds fore/aft tilt after longitudinal roll.
	# The current source GLB has no separate tilt joint, so check the
	# mathematically equivalent preview composite on its roll node.
	var roll_rad := PI / 3.0
	var tilt_rad := PI / 6.0
	if not controls.apply_authoritative_pose("dorsal", roll_rad, tilt_rad):
		_fail("two-axis composite preview rejected")
		return
	var combined := Basis(Vector3.FORWARD, -roll_rad) * Basis(Vector3.RIGHT, -tilt_rad)
	if not (replacement["rotor"] as Node3D).transform.basis.is_equal_approx(combined):
		_fail("two-axis basis composition disagrees with Claude simulation order")
		return
	# C++ normal at rest sim +Z -> Godot +Y via the existing bridge.
	# C++ Ry(tilt) then Rx(gimbal) maps to Godot R(-Z,-gimbal)*R(+X,-tilt).
	var actual_normal := combined * Vector3.UP
	var expected_normal := Vector3(
		-cos(tilt_rad) * sin(roll_rad),
		cos(tilt_rad) * cos(roll_rad),
		-sin(tilt_rad)
	)
	if not actual_normal.is_equal_approx(expected_normal):
		_fail("two-axis local-normal parity failed")
		return
	# Rebinding the SAME already rotated part must preserve its zero datum.
	if not controls.bind_fan("dorsal", replacement["module"]):
		_fail("repeat bind refused")
		return
	if not controls.apply_authoritative_pose("dorsal", roll_rad, tilt_rad):
		_fail("repeat two-axis update refused")
		return
	if not (replacement["rotor"] as Node3D).transform.basis.is_equal_approx(combined):
		_fail("repeat bind rewrote baseline and accumulated angles")
		return

	# Future upgraded hardware may expose a true second nested hinge. Drive
	# each motor independently rather than composing both on the roll pivot.
	var serial := _fixture(ship, "ventral_serial_gimbal")
	var hinge := Node3D.new()
	hinge.name = "solar_tracker_tilt"
	(serial["rotor"] as Node3D).add_child(hinge)
	var tip := Node3D.new()
	tip.position = Vector3(0, 0, 2)
	hinge.add_child(tip)
	controls.unbind_fan("ventral")
	if not controls.bind_fan("ventral", serial["module"]):
		_fail("nested tilt hinge not bindable")
		return
	if not controls.has_independent_tilt_joint("ventral"):
		_fail("nested tilt hinge not detected")
		return
	if not controls.apply_authoritative_pose("ventral", roll_rad, tilt_rad):
		_fail("nested gimbal drive refused")
		return
	if not (serial["rotor"] as Node3D).transform.basis.is_equal_approx(
			Basis(Vector3.FORWARD, -roll_rad)):
		_fail("roll motor incorrectly absorbed tilt")
		return
	if not hinge.transform.basis.is_equal_approx(Basis(Vector3.RIGHT, -tilt_rad)):
		_fail("tilt motor did not receive independent tilt")
		return
	if not ship.global_transform.is_equal_approx(hull_before):
		_fail("two-axis tracking changed hull pose")
		return
	print("SOLAR_FAN_VISUAL_PASS independent=2 two_axis=parity+serial+fallback repeat=stable replace=yes hull_motion=none")
	quit(0)
