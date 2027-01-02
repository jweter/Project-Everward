extends SceneTree
## Nothing that was reached in space is taken away again (docs/NO_LOST_PROGRESS.md): no key leads
## back to the ground or undoes a joint, each step is saved by itself, and an empty tank is no end.
const Scene = preload("res://earned_eye/awakening.tscn")
const DIR := "user://test-no-lost-progress"
var checks := 0
var failures := 0
var eye: Node

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("NO_LOST_PROGRESS_FAIL ", label)

## Through the window, like a real key: a focused button gets it first.
func press(code: int) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event)
		await process_frame

func wait(seconds: float) -> void:
	for i in range(int(seconds*10.0)):
		eye.step(0.1)
		eye.sync_hull()

func in_orbit() -> bool:
	return bool(eye.sim.get_departure().get("in_orbit", false))

func names() -> Array:
	return eye.terminal.saves.library.entries().map(func(e): return e["name"])

func clean() -> void:
	if DirAccess.dir_exists_absolute(DIR):
		for file in DirAccess.get_files_at(DIR):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR.path_join(file)))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR))

func run() -> void:
	root.size = Vector2i(1280, 720)
	clean()
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	var t = eye.terminal
	t.saves.library.dir = DIR
	t.saves.library.legacy_path = DIR + "/none.json"
	check(not t.saves.library.save(eye.BEFORE_LAUNCH).is_empty(), "a save from the ground lies there, as after a launch")
	check(eye.sim.load_json(FileAccess.get_file_as_string("res://earned_eye/orbit_save.json")), "the game saved in orbit loads")
	eye.route_optical_power(true)
	t.menu.hide()
	wait(1.0)
	await process_frame
	check(in_orbit() and "Reached orbit" in names(), "reaching orbit is saved by itself: %s" % [names()])

	# The card that comes up once the halves are joined used to answer the next key with the ground.
	await press(KEY_G)
	wait(70.0)
	check(eye.free_flight.docked() and eye.departure_view.asking(), "G joins the halves, and the card is up")
	check("Joined the main ship" in names(), "which is saved by itself")
	await press(KEY_G)
	wait(1.0)
	check(in_orbit() and eye.free_flight.docked() and not eye.departure_view.asking(), "G with the card up puts the card away, and undoes nothing")
	for code in [KEY_G, KEY_SPACE, KEY_ENTER, KEY_B, KEY_G, KEY_B, KEY_SPACE, KEY_B, KEY_ENTER, KEY_G]:
		await press(code)
		wait(0.5)
		check(in_orbit() and eye.free_flight.docked(), "%s leaves it in orbit, and joined" % OS.get_keycode_string(code))
	check("plates" in eye.last_command, "and G says what the weld still needs: " + eye.last_command)
	check(not eye.free_flight.joined_keys().any(func(k): return k[0] == "G"), "no key is offered that lets go")

	# Closed and opened again: the newest save is the last thing reached, and loading it saves nothing twice.
	var before := names().size()
	var newest: Dictionary = eye.pause_menu.newest() if eye.get("pause_menu") != null else t.saves.library.entries()[0]
	check(newest["name"] == "Joined the main ship", "Continue goes on from the last thing reached: %s" % newest["name"])
	check(t.saves.library.load_save(newest["path"]), "it loads")
	eye.route_optical_power(true)
	t.menu.hide()
	wait(3.0)
	check(in_orbit() and eye.free_flight.docked() and names().size() == before, "where it was, without another save")

	# Out of gas, far off and drifting away: the hauler comes.
	check(eye.sim.load_json(FileAccess.get_file_as_string("res://earned_eye/orbit_save.json")), "back beside the break")
	eye.route_optical_power(true)
	wait(0.5)
	eye.sim.set_flight_scheme("six-degrees")
	var burned := 0
	while float(eye.sim.get_flight()["gas_kg"]) > 0.0 and burned < 600:
		eye.sim.fly(Vector3(1 if burned % 20 < 11 else -1, 1, 0), Vector3.ZERO, false)
		eye.sim.advance_ticks(1000000)
		burned += 1
	eye.free_flight.let_go()
	wait(0.5)
	t.refresh()
	check(eye.free_flight.adrift() and "press H" in t.guidance.text, "an empty tank, and the card knows the way: " + t.guidance.text)
	check(eye.free_flight.order().contains("Press H") and eye.free_flight.flying_keys()[0][0] == "H", "so does the picture")
	check(eye.opening_checkpoint_blocker().is_empty(), "it can be saved like that")
	await press(KEY_H)
	check(eye.sim.get_flight()["towing"], "H calls the hauler")
	wait(0.5)
	check("tow" in eye.free_flight.order(), "the picture says so: " + eye.free_flight.order())
	var seconds := 0.0
	while seconds < 300.0 and not eye.free_flight.docked():
		wait(1.0)
		seconds += 1.0
	check(eye.free_flight.docked() and in_orbit(), "and it brings the halves together, after %.0f s" % seconds)
	wait(1.0)
	check(not eye.free_flight.towing(), "then the tow is over")

	# And a launch from the ground starts the marks anew.
	check(t.saves.library.load_save(t.saves.library.entries().filter(func(e): return e["name"] == eye.BEFORE_LAUNCH)[0]["path"]), "the ground can still be loaded on purpose, from Saves")
	wait(0.3)
	check(eye.progress_kept == -1 and not in_orbit(), "and has no marks")
	clean()
	eye.queue_free()
	await process_frame
	print("NO_LOST_PROGRESS_", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
