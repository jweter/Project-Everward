extends SceneTree
## Named save games: several saves with typed names and times, loading any of
## them, the older single-slot checkpoint, damaged files, and loading while an
## arm job is running. Real awakening scene and GDExtension, isolated folder:
## the player's own saves are never read or written.
const Scene = preload("res://earned_eye/awakening.tscn")
const SaveLibrary = preload("res://earned_eye/save_library.gd")
const PlaytestEvidence = preload("res://earned_eye/playtest_evidence.gd")
var playtest: RefCounted = PlaytestEvidence.open("savetest")
var checks := 0
var failures := 0
var dir := "user://save-games-test-%d" % Time.get_ticks_usec()

func check(ok: bool, label: String) -> void:
	checks += 1
	if playtest != null:
		playtest.check(label, ok)
	if not ok:
		failures += 1
		printerr("SAVE_GAMES_FAIL ", label)

func _initialize() -> void:
	call_deferred("run")

func spawn_eye() -> Node:
	var eye := Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	eye.terminal.saves.library.dir = dir
	eye.terminal.saves.library.legacy_path = dir.path_join("legacy/old.json")
	return eye

func confirm(saves: Node) -> void:
	saves.dialog.confirmed.emit()
	saves.dialog.hide()

func pick(saves: Node, path: String) -> void:
	for i in saves.items.size():
		if saves.items[i]["path"] == path:
			saves.list.select(i)
			saves.list.item_selected.emit(i)

func path_of(saves: Node, title: String) -> String:
	for entry in saves.items:
		if entry["name"] == title:
			return entry["path"]
	return ""

func press_f5() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_F5
	event.pressed = true
	root.push_input(event)

func run() -> void:
	var eye = spawn_eye()
	if not eye.ready_for_boot:
		printerr("SAVE_GAMES_FAIL native binding unavailable")
		finish(1)
		return
	var t = eye.terminal
	var saves = t.saves
	check(saves.library.entries().is_empty() and not DirAccess.dir_exists_absolute(dir), "no saves to start with, and looking creates nothing")
	press_f5()
	check(t.active_module == "Saves" and t.menu.visible and saves.visible and not t.recovery.visible, "F5 opens the Saves tab")
	check(saves.name_edit.has_focus() and saves.name_edit.placeholder_text == "Save 1", "the name box is ready and offers a default name")
	check(saves.load_button.disabled and saves.delete_button.disabled and saves.status.text.contains("No saves yet"), "nothing to load yet")

	# Two saves with typed names and one with the default name.
	var started := int(Time.get_unix_time_from_system())
	var blind: String = eye.sim.save_json()
	saves.name_edit.text = "  Before the \"eye\"\t: ../é  "
	saves.save_button.pressed.emit()
	check(saves.items.size() == 1 and saves.items[0]["name"] == "Before the \"eye\" : ../é", "typed name is kept, whatever characters it uses")
	check(absi(int(saves.items[0]["unix"]) - started) <= 5 and saves.list.get_item_text(0).contains(SaveLibrary.stamp(saves.items[0]["unix"])), "the list shows the date and time it was saved")
	check(saves.status.text.contains("Saved \"Before") and saves.name_edit.text.is_empty(), "saving is confirmed on screen")
	check(eye.sim.save_json() == blind, "saving does not change the game")
	eye.route_optical_power(true)
	for i in range(100):
		eye.step(0.25)
	var sighted: String = eye.sim.save_json()
	saves.name_edit.text = "Eye working"
	saves.name_edit.text_submitted.emit("Eye working")
	eye.step(0.25)
	saves.save_button.pressed.emit()
	check(saves.items.size() == 3 and saves.items[0]["name"] == "Save 1" and saves.items[1]["name"] == "Eye working", "three separate saves, newest first; a blank name gets the default")
	saves.name_edit.text = "Eye working"
	saves.save_button.pressed.emit()
	check(saves.items.size() == 4, "reusing a name adds a save and replaces nothing")
	check(saves.items[1]["played_s"] > 20.0 and saves.items[1]["reserve"] > 0.0 and saves.items[1]["reserve"] < 1.0, "mission time and battery are recorded")
	saves.name_edit.text = "half typed"
	t.refresh()
	check(saves.name_edit.text == "half typed" and saves.items.size() == 4, "the periodic refresh keeps what is being typed")

	# Load asks first; cancelling changes nothing.
	var first := path_of(saves, "Before the \"eye\" : ../é")
	pick(saves, first)
	var live: String = eye.sim.save_json()
	saves.load_button.pressed.emit()
	saves.dialog.canceled.emit()
	saves.dialog.hide()
	confirm(saves)
	check(eye.sim.save_json() == live, "cancelled load changes nothing")
	saves.load_button.pressed.emit()
	check(eye.sim.save_json() == live and saves.dialog.dialog_text.contains("Before the"), "load names the save and waits for confirmation")
	confirm(saves)
	check(eye.sim.save_json() == blind and not eye.eye_online, "the oldest save loads exactly")
	check(t.active_module == "Recovery" and t.recovery.message.contains("Loaded \"Before"), "the player is told which save was loaded")

	# A new game session can load any of them.
	var second = spawn_eye()
	second.terminal.open_saves()
	check(second.terminal.saves.items.size() == 4, "a later session lists every save")
	# The first "Eye working" is the older of the two with that name.
	var older: String = second.terminal.saves.items[2]["path"]
	pick(second.terminal.saves, older)
	second.terminal.saves.load_button.pressed.emit()
	confirm(second.terminal.saves)
	check(second.sim.save_json() == sighted and second.eye_online, "a later session loads a chosen middle save exactly")
	second.queue_free()

	# Saving waits for a running arm job, but loading works in the middle of it.
	check(eye.route_optical_power(true), "optics on for an arm job")
	eye.terminal.recovery.refresh()
	eye.terminal.recovery.outcrop_button.pressed.emit()
	for i in range(2400):
		if eye.terminal.recovery.state == "cutting":
			break
		eye.step(0.05)
	check(eye.terminal.recovery.state == "cutting" and eye.sim.save_json().is_empty(), "the arm is cutting")
	t.open_saves()
	check(saves.save_button.disabled and saves.status.text.contains("Saving is paused"), "saving explains why it is waiting")
	var count: int = saves.items.size()
	saves.name_edit.text_submitted.emit("sneaky")
	check(saves.library.entries().size() == count, "Enter cannot save during the job either")
	pick(saves, older)
	check(not saves.load_button.disabled, "loading stays available during the job")
	saves.load_button.pressed.emit()
	confirm(saves)
	check(eye.sim.save_json() == sighted and eye.terminal.recovery.state == "idle", "loading mid-job restores the save and ends the job")
	eye.terminal.recovery.refresh()
	eye.terminal.recovery.outcrop_button.pressed.emit()
	for i in range(2400):
		if eye.terminal.recovery.state == "cutting":
			break
		eye.step(0.05)
	check(eye.terminal.recovery.state == "cutting", "the game plays on normally after that load")
	eye.terminal.recovery.outcrop_cancel_button.pressed.emit()

	# Playtest Dec 26: a furnace order given out of reach failed, and the game
	# then refused every save. A failed order is over: nothing is running.
	for i in range(400):
		eye.step(0.05)
	eye.terminal.recovery.arm_target = "no-such-place"
	eye.terminal.recovery.cut_job = "furnace_build"
	eye.terminal.recovery.state = "cut_deploy"
	for i in range(2400):
		if eye.terminal.recovery.state in ["blocked", "idle"]:
			break
		eye.step(0.05)
	var failed: String = eye.terminal.recovery.state
	check(failed in ["blocked", "idle"] and eye.terminal.recovery.message.contains("cannot reach the furnace"), "an order out of reach fails: " + eye.terminal.recovery.message)
	t.open_saves()
	check(not saves.save_button.disabled, "the game can be saved after a failed arm order: " + eye.opening_checkpoint_blocker())
	var stuck: String = eye.sim.save_json()
	saves.name_edit.text = "After a failed order"
	saves.save_button.pressed.emit()
	var after := path_of(saves, "After a failed order")
	check(not after.is_empty() and eye.terminal.recovery.state == failed, "that save is written and the game stays as it was")
	eye.step(1.0)
	check(saves.library.load_save(after) and eye.sim.save_json() == stuck and eye.terminal.recovery.state == "idle", "it loads exactly, with the arm free for a new order")

	# The number of saves has no limit.
	var before_many: int = saves.library.entries().size()
	for i in range(30):
		check(not saves.library.save("").is_empty(), "save %d of many" % i)
	t.open_saves()
	check(saves.items.size() == before_many + 30, "thirty more saves are all kept and listed")
	for i in range(30):
		saves.library.delete(saves.items[i]["path"])
	check(saves.library.entries().size() == before_many and FileAccess.file_exists(after), "only those thirty are removed again")
	saves.library.delete(after)

	# The earlier single-slot checkpoint is listed and loads.
	DirAccess.make_dir_recursive_absolute(dir.path_join("legacy"))
	var fresh = spawn_eye()
	check(fresh.write_checkpoint_file(saves.library.legacy_path, fresh.capture_opening_checkpoint()), "write an earlier-version checkpoint")
	var legacy_state: String = fresh.sim.save_json()
	fresh.queue_free()
	t.open_saves()
	check(not path_of(saves, "Opening checkpoint").is_empty(), "the earlier checkpoint is listed")
	pick(saves, path_of(saves, "Opening checkpoint"))
	saves.load_button.pressed.emit()
	confirm(saves)
	check(eye.sim.save_json() == legacy_state, "the earlier checkpoint loads")

	# Damaged files are shown, never loaded, and do not hide good saves.
	for bad in [["save-1-000.json", "{not json"], ["save-2-000.json", "[]"]]:
		var file := FileAccess.open(dir.path_join(bad[0]), FileAccess.WRITE)
		file.store_string(bad[1])
		file.close()
	var forged: Dictionary = JSON.parse_string(eye.read_checkpoint_file(older))
	forged["native"] = "{}"
	forged["save_name"] = 7
	forged["saved_unix"] = "soon"
	check(eye.write_checkpoint_file(dir.path_join("save-3-000.json"), JSON.stringify(forged)), "write a forged save")
	t.open_saves()
	check(saves.items.size() == 8, "damaged files are listed beside the good ones")
	pick(saves, dir.path_join("save-1-000.json"))
	check(saves.load_button.disabled and not saves.delete_button.disabled, "a damaged save can only be deleted")
	pick(saves, dir.path_join("save-3-000.json"))
	live = eye.sim.save_json()
	saves.load_button.pressed.emit()
	confirm(saves)
	check(eye.sim.save_json() == live and saves.status.text.contains("could not be loaded"), "a save with invalid contents is refused and the game kept")

	# Delete asks first and removes only the chosen file.
	for path in [first, older]:
		Image.create_empty(32, 18, false, Image.FORMAT_RGB8).save_jpg(SaveLibrary.picture_path(path))
	saves.cards.pictures.clear()
	check(saves.cards.picture(first) != null and saves.items.size() == 8, "a save shows what the eye saw, and the picture is not a save of its own")
	pick(saves, older)
	saves.delete_button.pressed.emit()
	check(FileAccess.file_exists(older), "delete waits for confirmation")
	confirm(saves)
	check(not FileAccess.file_exists(older) and saves.items.size() == 7 and FileAccess.file_exists(first), "only the chosen save is deleted")
	check(not FileAccess.file_exists(SaveLibrary.picture_path(older)) and FileAccess.file_exists(SaveLibrary.picture_path(first)), "its picture goes with it, and no other")
	check(not saves.library.delete("user://interface-elsewhere.json"), "files outside the save folder cannot be deleted")

	# A save from before Dec 26 holds the collector's smaller peak of that time.
	# The game works the number out anew, and everything else must match exactly.
	var dec25 := FileAccess.get_file_as_string("res://earned_eye/tank_save.json")
	var peak := 'awakening_collector_peak_w\\": 3.929310000000001'
	check(dec25.contains(peak) and eye.restore_opening_checkpoint(dec25.replace(peak, 'awakening_collector_peak_w\\": 1.4288400000000001')), "a save with the older collector figure still opens")
	eye.terminal.goal_closed="Your goal is done."
	check(eye.restore_opening_checkpoint(dec25) and eye.terminal.goal_closed.is_empty(), "a loaded save does not bring along the last game's finished goal")
	check(eye.as_written_now("a\nb", "a\nc").is_empty(), "a save that differs anywhere else is refused")

	eye.queue_free()
	cleanup(dir)
	print("SAVE_GAMES_", "PASS" if failures == 0 else "FAIL", " checks=", checks)
	finish(0 if failures == 0 else 1)

func cleanup(path: String) -> void:
	for sub in DirAccess.get_directories_at(path):
		cleanup(path.path_join(sub))
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)

func finish(code: int) -> void:
	if playtest != null:
		playtest.finish(code)
	quit(code)
