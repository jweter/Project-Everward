extends SceneTree

# Staged only in a disposable world-spike checkout. This test verifies actual
# part selection, independent stowed arm rigs, and the unchanged two active
# arm visual contract. It does not claim four native actuators are installed.
const ProbeMark1 = preload("res://probe_mark1.gd")
const ProbeParts = preload("res://probe_parts.gd")

const EXPECTED = ["optical_telescope", "computation_core", "instrument_payload",
	"reactor_module", "material_storage", "propulsion_module", "engine_bell",
	"radiator_fan", "radio_dish", "manipulator_arm"]


func _initialize() -> void:
	_run.call_deferred()


func _fail(message: String) -> void:
	printerr("PRIME_REFERENCE_RUNTIME_FAIL: " + message)
	quit(1)


func _run() -> void:
	var ship := Node3D.new()
	root.add_child(ship)
	var ship_sockets: Dictionary = ProbeMark1.build(ship)
	var manifest: Dictionary = ProbeParts.manifest()
	print("PRIME_REFERENCE_MANIFEST ", manifest)
	if manifest["modelled"] != EXPECTED or not manifest["ignored"].is_empty():
		_fail("exact expected modelled parts not instanced")
		return
	if not ship_sockets.has("arm_port") or not ship_sockets.has("arm_starboard"):
		_fail("active native attachment sockets lost")
		return
	var stowed: Array[Node3D] = []
	for child in ship.get_children():
		if child is Node3D and child.find_child("joint_shoulder", true, false) != null:
			stowed.append(child as Node3D)
	if stowed.size() != 2:
		_fail("expected exactly two stowed modeled arms")
		return
	for arm in stowed:
		var shoulder := arm.find_child("joint_shoulder", true, false) as Node3D
		var elbow := arm.find_child("joint_elbow", true, false) as Node3D
		var wrist := arm.find_child("joint_wrist", true, false) as Node3D
		var tool := arm.find_child("socket_tool", true, false) as Node3D
		var mount := arm.find_child("socket_mount", true, false) as Node3D
		if shoulder == null or elbow == null or wrist == null or tool == null or mount == null:
			_fail("arm hierarchy incomplete")
			return
		if elbow.get_parent() != shoulder or wrist.get_parent() != elbow or tool.get_parent() != wrist:
			_fail("broken pivot ancestry")
			return
		var base := mount.global_position
		var before := tool.global_position
		var other: Node3D = stowed[1] if arm == stowed[0] else stowed[0]
		var other_tool := other.find_child("socket_tool", true, false) as Node3D
		var other_before := other_tool.global_position
		elbow.rotate_z(0.35)
		elbow.force_update_transform()
		tool.force_update_transform()
		if before.distance_to(tool.global_position) < 0.15 or not base.is_equal_approx(mount.global_position):
			_fail("elbow failed to move its own tool about fixed mount")
			return
		if not other_before.is_equal_approx(other_tool.global_position):
			_fail("stowed arms are not independent")
			return
	var dynamic_parent := Node3D.new()
	ship.add_child(dynamic_parent)
	var live_arms: Array = ProbeMark1.build_manipulators(dynamic_parent)
	if live_arms.size() != 2 or live_arms[0].size() != 4 or live_arms[1].size() != 4:
		_fail("native-owned two-active-arm visual contract changed")
		return
	print("PRIME_REFERENCE_RUNTIME_PASS modeled=10 stowed_pivots=2 native_visual_arms=2")
	ship.free()
	quit(0)
