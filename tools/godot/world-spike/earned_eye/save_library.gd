extends RefCounted
## Named save games on disk. A save file is an ordinary opening checkpoint with
## a few extra keys (name, wall-clock time, short summary), so the checkpoint
## contract and its validation stay the only authority over game state. Saving
## always writes a new file and never replaces another save.
const DIR := "user://saves"
## The single slot used before named saves existed. Still listed and loadable.
const LEGACY_PATH := "user://genesis-opening-v1.json"
const NAME_MAX := 60
const OpticalFeed = preload("res://earned_eye/optical_feed.gd")

var host: Node
var dir := DIR
var legacy_path := LEGACY_PATH

static func clean_name(raw: String) -> String:
	var out := ""
	for i in raw.length():
		out += raw[i] if raw.unicode_at(i) >= 32 and raw.unicode_at(i) != 127 else " "
	return out.strip_edges().left(NAME_MAX).strip_edges()

## Local wall-clock time, e.g. "Dec 21, 2026 9:14 PM".
static func stamp(unix: int) -> String:
	var local: int = unix + int(Time.get_time_zone_from_system()["bias"]) * 60
	var d: Dictionary = Time.get_datetime_dict_from_unix_time(local)
	var month: String = ["Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"][int(d["month"]) - 1]
	var hour: int = int(d["hour"])
	return "%s %d, %d %d:%02d %s" % [month, d["day"], d["year"], 12 if hour % 12 == 0 else hour % 12, d["minute"], "AM" if hour < 12 else "PM"]

static func number(value: Variant, fallback: float) -> float:
	return float(value) if (value is float or value is int) and is_finite(float(value)) else fallback

## Every save, newest first. A file that cannot be parsed is still listed, so a
## damaged save is visible instead of silently missing.
func entries() -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	if DirAccess.dir_exists_absolute(dir):
		for file in DirAccess.get_files_at(dir):
			if file.ends_with(".json"):
				all.append(describe(dir.path_join(file), "Unnamed save"))
	if FileAccess.file_exists(legacy_path):
		all.append(describe(legacy_path, "Opening checkpoint"))
	all.sort_custom(func(a, b): return a["path"] > b["path"] if a["unix"] == b["unix"] else a["unix"] > b["unix"])
	return all

func describe(path: String, fallback_name: String) -> Dictionary:
	var entry := {"path": path, "name": fallback_name, "unix": int(FileAccess.get_modified_time(path)), "played_s": -1.0, "reserve": -1.0, "readable": false}
	var reader := JSON.new()  # the instance parser reports errors without logging them
	if reader.parse(host.read_checkpoint_file(path)) != OK or not reader.data is Dictionary:
		return entry
	var data: Dictionary = reader.data
	entry["readable"] = data.get("native") is String
	if data.get("save_name") is String and not clean_name(data["save_name"]).is_empty():
		entry["name"] = clean_name(data["save_name"])
	entry["unix"] = int(clampf(number(data.get("saved_unix"), entry["unix"]), 0.0, 253402300799.0))
	entry["played_s"] = number(data.get("played_s"), -1.0)
	entry["reserve"] = number(data.get("reserve_fraction"), -1.0)
	return entry

func default_name(existing: Array[Dictionary]) -> String:
	var taken: Array = existing.map(func(e): return e["name"])
	var n := 1
	while "Save %d" % n in taken:
		n += 1
	return "Save %d" % n

## Writes a new save and returns its path, or "" if nothing was saved.
func save(raw_name: String) -> String:
	var checkpoint: String = host.capture_opening_checkpoint()
	if checkpoint.is_empty():
		return ""
	var data: Dictionary = JSON.parse_string(checkpoint)
	var now := int(Time.get_unix_time_from_system())
	var title := clean_name(raw_name)
	data["save_name"] = title if not title.is_empty() else default_name(entries())
	data["saved_unix"] = now
	data["played_s"] = float(host.sim.get_tick()) / 1000000.0
	data["reserve_fraction"] = host.sim.get_stored_energy_j() / maxf(host.sim.get_energy_capacity_j(), 1.0)
	if not DirAccess.dir_exists_absolute(dir) and DirAccess.make_dir_recursive_absolute(dir) != OK:
		return ""
	# The ordinal keeps saves made within one second separate and in order.
	var path := ""
	for n in range(1000):
		path = dir.path_join("save-%d-%03d.json" % [now, n])
		if not FileAccess.file_exists(path):
			if not host.write_checkpoint_file(path, JSON.stringify(data)):
				return ""
			host.saved_at_s = data["played_s"]
			keep_picture(path)
			return path
	return ""

static func picture_path(path: String) -> String:
	return path.get_basename() + ".jpg"

## What the eye saw last, small, beside the save. Only a help to recognise it: a save
## without one is as good. Grey while the eye has no colour filters.
func keep_picture(path: String) -> void:
	var image := eye_picture(Vector2i(348, 195))
	if image != null:
		image.save_jpg(picture_path(path), 0.88)

func eye_picture(size: Vector2i) -> Image:
	if DisplayServer.get_name() == "headless" or not host.eye_online or host.feed == null:
		return null
	var image: Image = host.feed.get_texture().get_image()
	if image == null or image.is_empty():
		return null
	image.resize(size.x, size.y, Image.INTERPOLATE_NEAREST if image.get_width() < size.x else Image.INTERPOLATE_LANCZOS)
	if OpticalFeed.colour_mode(host.sim.get_colour_filters() if host.sim.has_method("get_colour_filters") else {}, false)["bands"] == 0:
		image.convert(Image.FORMAT_L8)
		image.convert(Image.FORMAT_RGB8)
	return image

func load_save(path: String) -> bool:
	return host.restore_opening_checkpoint(host.read_checkpoint_file(path))

func delete(path: String) -> bool:
	# Only files this library lists can be removed.
	if path != legacy_path and path.get_base_dir() != dir:
		return false
	if path != legacy_path and FileAccess.file_exists(picture_path(path)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(picture_path(path)))
	return FileAccess.file_exists(path) and DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK
