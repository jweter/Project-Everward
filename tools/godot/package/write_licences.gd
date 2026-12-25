extends SceneTree
## Writes the notices that must travel with a copy of the game: its own, the
## engine's, and those of everything built into the engine.
##   godot --headless --path <empty folder> --script write_licences.gd -- <file>
func _initialize() -> void:
	var out := PackedStringArray(["Everward", "Copyright (c) 2026 Jeremy Weter. All rights reserved.", "",
		"This game uses Godot Engine and godot-cpp, available under the following license:", "",
		Engine.get_license_text(), "", "Parts of Godot Engine by others:", ""])
	for part in Engine.get_copyright_info():
		out.append(part["name"])
		for piece in part["parts"]:
			out.append("  (c) " + "\n  (c) ".join(PackedStringArray(piece["copyright"])))
			out.append("  License: " + piece["license"])
		out.append("")
	var texts: Dictionary = Engine.get_license_info()
	for name in texts:
		out.append_array(["", "License: " + name, "", texts[name]])
	var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	if file == null:
		quit(1)
		return
	file.store_string("\n".join(out) + "\n")
	quit()
