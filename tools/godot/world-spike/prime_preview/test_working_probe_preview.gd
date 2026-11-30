extends SceneTree

func mesh_count(node: Node) -> int:
	var count := 1 if node is MeshInstance3D and node.mesh != null else 0
	for child in node.get_children():
		count += mesh_count(child)
	return count

func _initialize() -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://prime_preview/manifest.json"))
	var packed := load("res://prime_preview/working_probe_preview.tscn") as PackedScene
	if packed == null:
		push_error("Working probe scene failed to load")
		quit(1)
		return
	var preview := packed.instantiate()
	root.add_child.call_deferred(preview)
	await process_frame
	var modules := preview.get_node("Modules")
	var total := 0
	if modules.get_child_count() != 16:
		push_error("Expected 16 independent modules")
		quit(1)
		return
	for item in manifest["modules"]:
		var module := modules.get_node_or_null(item["name"]) as Node3D
		if module == null:
			push_error("Missing module: " + item["name"])
			quit(1)
			return
		var count := mesh_count(module)
		var pos: Array = item["godot_position"]
		if count != int(item["renderable_meshes"]) or not module.position.is_equal_approx(Vector3(pos[0], pos[1], pos[2])):
			push_error("Mesh count or placement mismatch: %s (%d/%d)" % [item["name"], count, item["renderable_meshes"]])
			quit(1)
			return
		total += count
		print("PASS ", item["name"], " ", count)
	if total != 675:
		push_error("Expected 675 mesh instances")
		quit(1)
		return
	print("PRIME_PREVIEW_PASS 16 modules, 675 mesh instances")
	quit(0)
