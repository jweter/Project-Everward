extends SceneTree
## F6 bug reports: the game holds still while the player types, a report keeps
## the note, the moment and a save that loads, and nothing is written unless it
## is submitted. Real awakening scene and GDExtension, isolated folder: the
## player's own reports are never touched.
const Scene = preload("res://earned_eye/awakening.tscn")
var checks := 0
var failures := 0
var dir := "user://bug-report-test-%d" % Time.get_ticks_usec()
var eye: Node
var reports: Node

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("BUG_REPORT_FAIL ", label)

func _initialize() -> void:
	call_deferred("run")

func press(keycode: Key, shift := false) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.pressed = down
		event.shift_pressed = shift
		root.push_input(event)

func frames(count: int) -> void:
	for i in count:
		await process_frame

## The files of one report inside the playthrough's zip.
func filed(number: int) -> Dictionary:
	var zip := ZIPReader.new()
	if zip.open(reports.archive) != OK:
		return {}
	var out := {}
	for path in zip.get_files():
		if path.begins_with("%02d/" % number):
			out[path.get_file()] = zip.read_file(path)
	zip.close()
	return out

func facts(number: int) -> Dictionary:
	var data: Variant = JSON.parse_string(filed(number).get("report.json", PackedByteArray()).get_string_from_utf8())
	return data if data is Dictionary else {}

func run() -> void:
	eye = Scene.instantiate()
	root.add_child(eye)
	eye.running = true
	if not eye.ready_for_boot:
		printerr("BUG_REPORT_FAIL native binding unavailable")
		finish()
		return
	reports = eye.bug_report
	reports.folders.assign([dir])
	await frames(2)

	# From the very first, blind moment.
	press(KEY_F6)
	check(reports.box.is_visible_in_tree() and reports.note.has_focus(), "F6 opens the box, ready to type")
	check(paused, "the game holds still while the player types")
	var tick: int = eye.sim.get_tick()
	await frames(5)
	check(eye.sim.get_tick() == tick, "no game time passes behind the box")
	var menu_open: bool = eye.terminal.menu.visible
	press(KEY_TAB)
	check(eye.terminal.menu.visible == menu_open, "keys typed in the box do nothing in the game")
	reports.note.text = "never mind"
	press(KEY_ESCAPE)
	check(not reports.box.is_visible_in_tree() and not paused, "Esc goes back to the game")
	check(not DirAccess.dir_exists_absolute(dir), "a cancelled report writes nothing")
	await frames(5)
	check(eye.sim.get_tick() > tick, "the game carries on")

	# Submit with Enter, with the computer open.
	eye.terminal.menu.show()
	eye.terminal.show_module("Power")
	press(KEY_F6)
	check(reports.note.text.is_empty(), "a new report starts empty")
	reports.note.text = "The CPU button does nothing.\nI pressed it twice."
	press(KEY_ENTER, true)
	check(reports.box.is_visible_in_tree(), "Shift+Enter is a new line, not a submit")
	reports.note.text = "The CPU button does nothing.\nI pressed it twice."
	press(KEY_ENTER)
	check(not paused and not reports.box.is_visible_in_tree() and eye.terminal.menu.visible, "submitting goes straight back to where the player was")
	check(reports.receipt.is_visible_in_tree() and reports.receipt_text.text.contains("Report 1 saved"), "the player is told it was saved")
	var first := facts(1)
	check(first.get("note") == "The CPU button does nothing.\nI pressed it twice.", "the note is kept word for word")
	check(first.get("screen") == "Power", "the report says which screen was open")
	check(first.get("next_step") == eye.terminal.guidance_card.source.text and not String(first.get("next_step")).is_empty(), "the report keeps what the NEXT card said")
	check(first.has("energy_j") and first.has("played_s") and first.has("fps") and first.has("graphics"), "the report keeps the state of the probe and the computer")
	check(first.get("save") == "save.json" and first.get("save_loads") == true, "the report says its save can be loaded")
	var saved: String = filed(1).get("save.json", PackedByteArray()).get_string_from_utf8()
	check(eye.restore_opening_checkpoint(saved), "that save loads, so the moment can be played again")
	check(first.has("screenshot") and (first["screenshot"] == "screenshot.jpg") == filed(1).has("screenshot.jpg"), "a missing screenshot is never claimed")

	# A second report joins the first. The button does the same as Enter.
	press(KEY_F6)
	reports.submit_button.pressed.emit()
	check(facts(2).get("note") == "" and facts(1) == first, "a second report, even without words, leaves the first alone")
	check(DirAccess.get_files_at(dir).size() == 1, "one playthrough is one file to send")

	# A key held when the box opens must not keep driving afterwards.
	eye.terminal.menu.hide()
	eye.held_drive[KEY_W] = true
	eye.terminal.recovery.state = "approach"
	press(KEY_F6)
	check(eye.held_drive.is_empty(), "opening the box lets go of the drive")

	# In the middle of a job there is no ordinary save; the raw state still goes in.
	reports.note.text = "arm stuck"
	press(KEY_ENTER)
	var third := facts(3)
	check(third.get("save_loads") == false and not String(third.get("save_blocker")).is_empty() and filed(3).has("save.json"), "mid-job reports keep the raw state and say so")
	eye.terminal.recovery.state = "idle"

	# A packaged copy has no checkout: it names the source it was built from.
	var stamp := FileAccess.open(dir.path_join("build.txt"), FileAccess.WRITE)
	stamp.store_string("abc123\n")
	stamp.close()
	check(reports.revision(dir.path_join("build.txt")) == "abc123", "a packaged copy reports the source it was built from")
	DirAccess.remove_absolute(dir.path_join("build.txt"))

	# Nowhere to write: say so and keep the words.
	var file := FileAccess.open(dir.path_join("plain-file"), FileAccess.WRITE)
	file.close()
	reports.archive = ""
	reports.folders.assign([dir.path_join("plain-file/reports")])
	press(KEY_F6)
	reports.note.text = "keep me"
	press(KEY_ENTER)
	check(reports.box.is_visible_in_tree() and reports.note.text == "keep me" and reports.status.text.contains("could not be saved"), "a failed save keeps the note and says so")
	reports.folders.assign([dir.path_join("plain-file/reports"), dir.path_join("second")])
	press(KEY_ENTER)
	check(not paused and facts(4).get("note") == "keep me", "the second folder is used when the first refuses")
	finish()

func finish() -> void:
	paused = false
	for sub in ["second", ""]:
		var at := dir.path_join(sub)
		if DirAccess.dir_exists_absolute(at):
			for name in DirAccess.get_files_at(at):
				DirAccess.remove_absolute(at.path_join(name))
			DirAccess.remove_absolute(at)
	print("BUG_REPORT_%s checks=%d" % ["PASS" if failures == 0 else "FAIL", checks])
	quit(0 if failures == 0 and checks > 0 else 1)
