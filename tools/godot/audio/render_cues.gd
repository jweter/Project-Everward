extends SceneTree
## Copied next to the runtime bank in a temporary, empty project.
const Bank = preload("res://opening_tones.gd")

func _initialize() -> void:
	var cues := {}
	for name in Bank.SCORE:
		var stream := Bank.render(name)
		if stream.save_to_wav(ProjectSettings.globalize_path("res://" + name + ".wav")) != OK:
			printerr("Failed to write " + name)
			quit(1)
			return
		cues[name] = Bank.SCORE[name]
	var output := FileAccess.open("res://score.json", FileAccess.WRITE)
	if output == null:
		quit(1)
		return
	output.store_string(JSON.stringify({"godot": Engine.get_version_info().string, "cues": cues}))
	output.close()
	quit(0)
