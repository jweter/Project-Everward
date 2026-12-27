extends "res://earned_eye/pretty_list.gd"
## The save list as cards: what the eye saw, the name, when it was saved, how long the
## mission had run and what the battery held. The ItemList underneath keeps words, keys
## and choice.
const SaveLibrary = preload("res://earned_eye/save_library.gd")
const PICTURE := Vector2(116, 65)
## Path -> Texture2D, or null when that save has no picture.
var pictures := {}
var entries := func() -> Array: return []

func mount(what: ItemList, all: Callable) -> void:
	entries = all
	dress(what, func(_index: int) -> String: return "", 55)

func picture(path: String) -> Texture2D:
	if not pictures.has(path):
		pictures[path] = null
		var file := SaveLibrary.picture_path(path)
		if FileAccess.file_exists(file):
			var image := Image.new()
			if image.load_jpg_from_buffer(FileAccess.get_file_as_bytes(file)) == OK:
				pictures[path] = ImageTexture.create_from_image(image)
	return pictures[path]

static func ago(seconds: int) -> String:
	if seconds < 90:
		return "just now"
	if seconds < 5400:
		return "%d minutes ago" % roundi(seconds / 60.0)
	if seconds < 129600:
		return "%d hours ago" % roundi(seconds / 3600.0)
	return "%d days ago" % roundi(seconds / 86400.0)

func _draw() -> void:
	var font := Look.lettering(0.2)
	var bold := Look.lettering(0.5)
	var bar := list.get_v_scroll_bar()
	var wide := size.x - (bar.size.x + 4.0 if bar.visible else 0.0)
	var over := list.get_item_at_position(list.get_local_mouse_position(), true) if list.get_global_rect().has_point(list.get_global_mouse_position()) else -1
	var all: Array = entries.call()
	if all.is_empty():
		var middle := size * 0.5
		draw_texture_rect(Icons.get_icon("Saves", 56, Look.LINE), Rect2(middle - Vector2(28, 52), Vector2(56, 56)), false)
		draw_string(font, Vector2(0, middle.y + 32.0), "Your saves appear here, each with a picture of what the eye saw.", HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, Look.MUTED)
	var now := int(Time.get_unix_time_from_system())
	for i in mini(list.item_count, all.size()):
		var at := list.get_item_rect(i)
		var plate := Rect2(0, at.position.y - bar.value + 1.0, wide, at.size.y - 5.0)
		if plate.end.y < 0.0 or plate.position.y > size.y:
			continue
		var entry: Dictionary = all[i]
		var picked := list.is_selected(i)
		draw_style_box(Look.box(Look.RAISED if picked else Look.PANEL.lightened(0.05) if i == over else Look.PANEL, 0, 0, 8, Look.AMBER if picked else Color.TRANSPARENT), plate)
		var frame := Rect2(plate.position + Vector2(5, (plate.size.y - PICTURE.y) * 0.5), PICTURE)
		var seen := picture(entry["path"])
		draw_style_box(Look.box(Look.BASALT, 0, 0, 5), frame)
		if seen != null:
			draw_texture_rect(seen, frame, false)
		else:
			draw_texture_rect(Icons.get_icon("Saves" if entry["readable"] else "warning", 28, Look.MUTED if entry["readable"] else Look.RED), Rect2(frame.get_center() - Vector2(14, 14), Vector2(28, 28)), false)
		var x := frame.end.x + 16.0
		var y := plate.position.y
		var right := wide - 230.0
		draw_string(bold, Vector2(x, y + 30.0), fit(bold, entry["name"], (right if entry["readable"] else wide) - x - 12.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Look.INK)
		var when := "%s, %s" % [SaveLibrary.stamp(entry["unix"]), ago(maxi(now - int(entry["unix"]), 0))]
		draw_string(font, Vector2(x, y + 53.0), fit(font, when if entry["readable"] else "Damaged, cannot be loaded", right - x - 12.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Look.MUTED if entry["readable"] else Look.RED)
		if entry["played_s"] >= 0.0:
			var minutes := int(entry["played_s"] / 60.0)
			draw_texture_rect(Icons.get_icon("clock", 18, Look.MUTED), Rect2(right, y + 15.0, 18, 18), false)
			draw_string(font, Vector2(right + 26.0, y + 30.0), "%d h %02d min awake" % [minutes / 60, minutes % 60], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Look.INK)
		if entry["reserve"] >= 0.0:
			var share := clampf(entry["reserve"], 0.0, 1.0)
			draw_texture_rect(Icons.get_icon("battery", 18, Look.MUTED), Rect2(right, y + 39.0, 18, 18), false)
			var tube := Rect2(right + 26.0, y + 45.0, 120.0, 7.0)
			draw_style_box(Look.box(Look.BASALT, 0, 0, 3), tube)
			draw_style_box(Look.box(Look.AMBER if share < 0.25 else Look.ICE, 0, 0, 3), Rect2(tube.position, Vector2(maxf(tube.size.x * share, 6.0), tube.size.y)))
			draw_string(font, Vector2(tube.end.x + 9.0, y + 54.0), "%.0f%%" % (100.0 * share), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Look.INK)
