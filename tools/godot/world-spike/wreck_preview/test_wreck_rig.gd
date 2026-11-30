extends SceneTree
# Import the actual exported binary, independent of editor cache.
var failures: Array[String] = []
var checks := 0
func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures.append(description)
		printerr("WRECK_FAIL " + description)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var power_pack := "--power-pack" in OS.get_cmdline_user_args()
	var filename := "awakening_wreck_power.glb" if power_pack else "awakening_wreck_rig.glb"
	var path := ProjectSettings.globalize_path("res://wreck_preview/" + filename)
	var err := doc.append_from_file(path, state)
	check(err == OK, "actual GLB parsed")
	if err != OK:
		quit(1)
		return
	var imported := doc.generate_scene(state)
	check(imported != null, "GLB scene generated")
	if imported == null:
		quit(1)
		return
	get_root().add_child(imported)
	var root := imported.find_child("WreckRoot", true, false) as Node3D
	if root == null and imported.name == "WreckRoot":
		root = imported as Node3D
	var shoulder := imported.find_child("ShoulderPivot", true, false) as Node3D
	var elbow := imported.find_child("ElbowPivot", true, false) as Node3D
	var wrist := imported.find_child("WristPivot", true, false) as Node3D
	var core := imported.find_child("CoreSocket", true, false) as Node3D
	var solar := imported.find_child("SolarSocket", true, false) as Node3D
	var optics := imported.find_child("OpticsSocket", true, false) as Node3D
	check(root != null and shoulder != null and elbow != null and wrist != null and core != null and solar != null and optics != null, "all named sockets and pivots present")
	if root == null or shoulder == null or elbow == null or wrist == null or core == null or solar == null or optics == null:
		imported.queue_free()
		quit(1)
		return
	check(root.is_ancestor_of(shoulder) and shoulder.is_ancestor_of(elbow) and elbow.is_ancestor_of(wrist), "arm has nested joint transforms")
	check(root.is_ancestor_of(core) and root.is_ancestor_of(solar) and root.is_ancestor_of(optics), "independent module sockets")
	var meshes := imported.find_children("*", "MeshInstance3D", true, false)
	check(meshes.size() == (13 if power_pack else 11), "batched static modules and eight independent arm meshes imported")
	var battery := imported.find_child("BatterySocket", true, false) as Node3D
	var harness := imported.find_child("PowerHarnessSocket", true, false) as Node3D
	if power_pack:
		check(battery != null and harness != null, "separate battery and harness sockets")
		if battery != null and harness != null:
			check(root.is_ancestor_of(battery) and root.is_ancestor_of(harness), "power modules belong to wreck")
			check(not battery.is_ancestor_of(harness) and not harness.is_ancestor_of(battery), "power modules separately replaceable")
			check(battery.find_children("*", "MeshInstance3D", true, false).size() == 1, "battery statics batched")
			check(harness.find_children("*", "MeshInstance3D", true, false).size() == 1, "harness statics batched")
			var power_pose := battery.global_transform
			var harness_pose := harness.global_transform
			shoulder.rotate_y(0.25)
			check(battery.global_transform.is_equal_approx(power_pose) and harness.global_transform.is_equal_approx(harness_pose), "arm motion cannot move battery or harness")
			shoulder.rotate_y(-0.25)
			var parent := battery.get_parent()
			parent.remove_child(battery)
			check(is_instance_valid(harness) and root.is_ancestor_of(harness) and root.is_ancestor_of(core), "battery removal preserves harness and core")
			parent.add_child(battery)
			check(battery.global_transform.is_equal_approx(power_pose), "battery reattachment restores position")
	else:
		check(battery == null and harness == null, "stage 07 has no new power geometry")
	for node in meshes:
		var mesh_node := node as MeshInstance3D
		check(mesh_node.mesh != null and mesh_node.mesh.get_surface_count() > 0, "renderable mesh: " + String(node.name))
	for module in [core, solar, optics]:
		check(module.find_children("*", "MeshInstance3D", true, false).size() == 1, "static batch remains inside its module socket")
	check(shoulder.find_children("*", "MeshInstance3D", true, false).size() == 8, "all eight articulated arm meshes remain independent")
	var fingers := wrist.find_children("*", "MeshInstance3D", true, false)
	check(fingers.size() == 3, "wrist carries joint and two fingers")
	if fingers.size() == 3:
		var points: Array[Vector3] = []
		for finger in fingers:
			points.append((finger as Node3D).global_position)
		var hinge_wrist := wrist.global_position
		wrist.rotate_y(0.3)
		var moved := false
		for i in range(fingers.size()):
			moved = moved or (fingers[i] as Node3D).global_position.distance_to(points[i]) > 0.05
		check(moved and wrist.global_position.distance_to(hinge_wrist) < 0.001, "wrist moves fingers around its fixed pivot")
		wrist.rotate_y(-0.3)
		for i in range(fingers.size()):
			check((fingers[i] as Node3D).global_position.distance_to(points[i]) < 0.001, "wrist reset restores geometry")
	check(root.global_position.length() < 0.001, "probe-local root is centered")
	var before := wrist.global_position
	var hinge := elbow.global_position
	var body := core.global_position
	var wing := solar.global_position
	elbow.rotate_y(0.4)
	check(wrist.global_position.distance_to(before) > 0.1, "wrist moves under elbow")
	check(elbow.global_position.distance_to(hinge) < 0.001, "elbow pivot remains fixed")
	check(core.global_position.distance_to(body) < 0.001 and solar.global_position.distance_to(wing) < 0.001, "core and wing are unaffected by arm motion")
	elbow.rotate_y(-0.4)
	check(wrist.global_position.distance_to(before) < 0.001, "rest pose restored")
	shoulder.rotate_y(0.3)
	check(wrist.global_position.distance_to(before) > 0.1, "shoulder moves descendants")
	shoulder.rotate_y(-0.3)
	check(wrist.global_position.distance_to(before) < 0.001, "shoulder reset restores rest pose")
	print("WRECK_GODOT_", "PASS" if failures.is_empty() else "FAIL", " checks=", checks, " meshes=", meshes.size())
	imported.queue_free()
	quit(0 if failures.is_empty() else 1)