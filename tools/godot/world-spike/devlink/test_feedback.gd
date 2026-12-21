extends SceneTree
const Console = preload("res://devlink/feedback_console.gd")

func _initialize() -> void:
	var queue := "user://devlink-test-" + Crypto.new().generate_random_bytes(8).hex_encode()
	var frame := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	frame.fill(Color.RED)
	var ok := Console.persist_feedback(queue, " ", frame) == ERR_INVALID_PARAMETER
	ok = ok and Console.persist_feedback(queue, "test note", frame) == OK
	var dir := DirAccess.open(queue)
	if dir == null:
		quit(1)
		return
	var ids := dir.get_directories()
	ok = ok and ids.size() == 1
	for id in ids:
		var path := queue.path_join(id)
		var data = JSON.parse_string(FileAccess.get_file_as_string(path.path_join("feedback.json")))
		ok = ok and data is Dictionary and data.get("note") == "test note" and data.get("id") == id
		var saved := Image.load_from_file(path.path_join("screenshot.png"))
		ok = ok and saved != null and not saved.is_empty() and saved.get_pixel(0, 0) == Color.RED
		DirAccess.remove_absolute(path.path_join("feedback.json"))
		DirAccess.remove_absolute(path.path_join("screenshot.png"))
		DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(queue)
	print("DEVLINK_PERSISTENCE_", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
