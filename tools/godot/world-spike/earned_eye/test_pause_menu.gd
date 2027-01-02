extends SceneTree
## Esc stops the game and offers save, load, settings and quitting; reading the
## onboard computer costs no energy; the next step stands on the picture.
## See docs/PAUSE_AND_READING.md.
const Scene = preload("res://earned_eye/awakening.tscn")
const CameraHud = preload("res://earned_eye/camera_hud.gd")
var checks := 0
var failures := 0
var dir := "user://pause-test-%d" % Time.get_ticks_usec()
var eye: Node
var menu: CanvasLayer
var t: CanvasLayer

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("PAUSE_MENU_FAIL ", label)

func _initialize() -> void:
	call_deferred("run")

func press(keycode: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.pressed = down
		root.push_input(event)

func frames(count: int) -> void:
	for i in count:
		await process_frame

func find(text: String) -> Button:
	for child in menu.body.find_children("*", "Button", true, false):
		if child.text.begins_with(text):
			return child
	return null

func click(text: String) -> void:
	var b := find(text)
	check(b != null and not b.disabled, "there is a button: " + text)
	if b != null and not b.disabled:
		b.pressed.emit()

func moved(ticks: int, energy: float) -> bool:
	return eye.sim.get_tick() != ticks or eye.sim.get_stored_energy_j() != energy

func run() -> void:
	eye = Scene.instantiate()
	root.add_child(eye)
	if not eye.ready_for_boot:
		check(false, "native binding unavailable")
		finish()
		return
	t = eye.terminal
	menu = eye.pause_menu
	t.saves.library.dir = dir
	t.saves.library.legacy_path = dir.path_join("none.json")
	check(not menu.live and not eye.hold_while_reading, "a test never quits the program")
	eye.running = true
	await frames(3)
	eye.route_optical_power(true)
	t.menu.hide()
	await frames(3)

	# Esc stops everything and starts it again.
	press(KEY_ESCAPE)
	check(menu.shade.visible and paused, "Esc opens the menu and stops the game")
	var ticks: int = eye.sim.get_tick()
	var energy: float = eye.sim.get_stored_energy_j()
	await frames(10)
	check(not moved(ticks, energy), "no time passes and no energy is used while paused")
	for text in ["Resume", "Save game", "Load game", "Settings", "Controls", "Report a problem", "Save and quit", "Quit to main menu", "Quit to desktop"]:
		check(find(text) != null, "the menu has " + text)
	press(KEY_ESCAPE)
	await frames(3)
	check(not menu.shade.visible and not paused and moved(ticks, energy), "Esc closes it and time goes on")

	# From the onboard computer too, on every screen; the keys below do nothing.
	t.menu.show()
	for module in t.MODULES + ["Map", "Recovery", "Workers", "Together", "Saves", "Fix_It"]:
		t.show_module(module)
		await frames(1)
		press(KEY_ESCAPE)
		if menu.shade.visible == false:
			press(KEY_ESCAPE)     # the first one leaves a text field
		check(menu.shade.visible, "Esc works on " + module)
		press(KEY_ESCAPE)
		check(not menu.shade.visible and t.menu.visible, "and returns to " + module)

	# Saving, sub-pages and the question before leaving.
	eye.step(0.25)
	press(KEY_ESCAPE)
	eye.saved_at_s = -100.0
	click("Quit to desktop")
	check(menu.page == "leave" and menu.left.is_empty() and menu.note.text.contains("since your last save"), "leaving asks about unsaved play")
	press(KEY_ESCAPE)
	check(menu.page == "main" and menu.leaving.is_empty(), "Esc goes back a page")
	click("Save game")
	check(t.saves.library.entries().size() == 1 and menu.note.text.begins_with("Saved as"), "the menu saves the game: " + menu.note.text)
	check(is_zero_approx(menu.unsaved_s()), "a save is remembered")
	click("Quit to main menu")
	check(menu.left == "menu", "nothing is asked when nothing would be lost")
	menu.left = ""
	menu.show_page("main")
	click("Controls")
	check(menu.body.find_children("*", "Label", true, false).size() >= 2 * menu.KEYS.size(), "the controls are listed")
	click("Back")
	click("Settings")
	var hold: CheckButton
	for b in menu.body.find_children("*", "CheckButton", true, false):
		if b.text.begins_with("Hold time"):
			hold = b
	check(hold != null and not hold.button_pressed, "holding time is a setting")
	if hold != null:
		hold.button_pressed = true
	check(eye.hold_while_reading, "and the setting works")
	var cues = eye.interface_cues
	var sounds: OptionButton
	for b in menu.body.find_children("*", "OptionButton", true, false):
		if b.text.begins_with("Upgrade sound"):
			sounds = b
	check(sounds != null and sounds.item_count >= 6, "there are at least five other upgrade sounds to choose from")
	if sounds != null:
		sounds.select(1)
		sounds.item_selected.emit(1)
	check(cues.wins_style == "warm" and cues.trial.playing and cues.trial.can_process() and not cues.wins.playing, "choosing one plays it, though the game stands still")
	click("Hear a great")
	check(cues.trial.stream == cues.Files.stream("fanfare_warm_grand"), "the long one can be heard too")
	click("Back")
	check(not cues.trial.playing, "and it ends with the page")
	click("Load game")
	var saved := find("Save 1")
	check(saved != null, "the save is listed")
	check(t.saves.library.save("Later").length() > 0, "a second save")
	var at: int = eye.sim.get_tick()
	menu.close()
	eye.step(5.0)
	press(KEY_ESCAPE)
	click("Load game")
	click("Save 1")
	check(not paused and not menu.shade.visible and eye.sim.get_tick() <= at, "loading goes straight back to the game")
	press(KEY_ESCAPE)
	click("Save and quit")
	check(menu.left == "desktop" and t.saves.library.entries().size() == 3, "save and quit writes the save first")
	menu.left = ""
	menu.close()

	# A save that cannot be written keeps the game open.
	t.saves.library.dir = "/proc/nowhere"
	press(KEY_ESCAPE)
	click("Save and quit")
	check(menu.left.is_empty() and menu.note.text.begins_with("Not saved"), "a failed save never quits")
	t.saves.library.dir = dir
	menu.close()

	# Reading costs nothing while the battery would only drain.
	t.menu.show()
	eye.route_optical_power(true)
	check(float(eye.survival_energy()["net_w"]) < 0.0, "the battery is draining")
	await frames(2)
	ticks = eye.sim.get_tick()
	energy = eye.sim.get_stored_energy_j()
	await frames(10)
	check(eye.time_held() and not moved(ticks, energy), "reading the computer costs no energy")
	check(t.hold_button.visible and t.hold_button.text.begins_with("Time held"), "and it says so")
	t.hold_button.button_pressed = true
	await frames(5)
	check(moved(ticks, energy), "the player can let time run")
	t.menu.hide()
	t.menu.show()
	check(eye.time_held(), "until the computer is opened again")
	eye.sim.toggle_arm(0)
	check(not eye.time_held(), "an arm that is moving is not held up")
	for i in 60:
		eye.step(0.25)
	check(eye.time_held(), "once it is done, time is held again")
	eye.hibernate()
	check(not eye.time_held(), "waiting for sunlight in hibernation is not held up")
	eye.sim.allocate_power(2, 25.0)
	eye.route_optical_power(true)
	t.menu.hide()
	ticks = eye.sim.get_tick()
	await frames(5)
	check(eye.sim.get_tick() > ticks, "time runs on the camera picture")

	# The next step stands on the picture.
	t.refresh()
	eye._refresh()
	check(eye.hud.next_line.visible and eye.hud.next_line.text.begins_with("NEXT"), "the picture shows the next step: " + eye.hud.next_line.text)
	check(CameraHud.next_step("Why.\nNEXT: View eye, hold W to drive 3 m") == "NEXT: Hold W to drive 3 m", "without telling a player who is looking to look")
	check(CameraHud.next_step("Why.\nNEXT: Recovery → Local specimen 04 → Acquire local specimen", true) == "NEXT: Press G to pick up Local specimen 04", "one key where one key does it")
	check(t.answer_box != null, "buttons answer")
	t.menu.show()
	await frames(2)
	eye.set_survival_circuit(3, true)
	await frames(2)
	check(t.answer_box.visible and not t.answer_text.text.is_empty(), "switching a circuit is confirmed")
	finish()

func finish() -> void:
	paused = false
	if DirAccess.dir_exists_absolute(dir):
		for file in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir.path_join(file))
		DirAccess.remove_absolute(dir)
	print("PAUSE_MENU checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
