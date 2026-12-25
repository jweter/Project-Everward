extends SceneTree
## Freight Mk I in the game (docs/FREIGHT_MK1.md): from a finished chart, by the words on the
## card, to a freighter's load of heavy metal, a mended main engine, and its first burn.
const Scene = preload("res://earned_eye/awakening.tscn")
var checks := 0
var failures := 0
var eye: Node
func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FREIGHT_FAIL ", label)

func press(code: int, down := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	eye._unhandled_key_input(event)

func wait(seconds: float) -> void:
	for i in range(int(seconds*10.0)):
		eye.step(0.1)
		eye.sync_hull()

func next() -> String:
	eye.terminal.refresh()
	return eye.terminal.guidance.text

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	var sim = eye.sim
	check(sim.load_json(FileAccess.get_file_as_string("res://earned_eye/freight_save.json")), "the game saved with a full chart loads")
	eye.departure_view.resumed = true
	eye.route_optical_power(true)
	eye.terminal.menu.hide()
	wait(3.0)
	var flight = eye.free_flight
	check(not eye.departure_view.asking(), "what was said before is not said again")
	check("heavy metal" in next(), "the card says what the chart is good for: " + eye.terminal.guidance.text)
	var key_words := RegEx.create_from_string("press (H|G|T)\\b|hold (W|A|D|Up|Down)\\b")
	var codes := {"H":KEY_H, "G":KEY_G, "T":KEY_T, "W":KEY_W, "A":KEY_A, "D":KEY_D, "Up":KEY_UP, "Down":KEY_DOWN}
	var pressed := ""
	var away := false
	var home := false
	var fire := 0.0
	var watched := false
	for turn in range(400):
		if flight.lit_s > 1.5 and flight.held.is_empty():
			break
		var told := key_words.search(next())
		if told == null:
			break
		eye.terminal.menu.hide()
		if told.get_string(2) != "":
			var code: int = codes[told.get_string(2)]
			press(code)
			for i in 3:
				wait(0.1)
				fire = maxf(fire, flight.fire.strength)
				watched = watched or flight.rock_view() and eye.camera.fov < 60.0
			if told.get_string(2) != "W" or flight.lit_s > 1.5:
				press(code, false)
			continue
		pressed += told.get_string(1)
		press(codes[told.get_string(1)])
		wait(0.5)
		for i in range(6000):
			if not eye.time_lapse.active:
				break
			wait(0.1)
			for f in flight.works["freighters"]:
				away = away or f["leg"] == "dig"
				home = home or int(flight.works["bodies"][3]["loads"]) > 0
	var works: Dictionary = sim.get_works()
	print("FREIGHT keys=%s heavy=%.0f engine=%s lit=%.1f fire=%.2f" % [pressed, float(works["heavy_kg"]), works["engine"], flight.lit_s, fire])
	check(bool(works["engine"]) and works["freighters"].size() == 1, "doing what the card says mends the main engine: " + eye.terminal.guidance.text)
	check(away and home and int(works["bodies"][3]["loads"]) >= 1, "a freighter went to the iron splinter and came back")
	check(pressed.count("G") == 3, "one G each for the freighter, its order and the engine: " + pressed)
	check(fire > 0.9 and flight.lit_s > 1.5, "the engine burns while W is held")
	check(watched, "the first burn is seen from the rock")
	for code in codes.values():
		press(code, false)
	press(KEY_SPACE)
	wait(8.0)
	press(KEY_SPACE, false)
	check(flight.fire.strength < 0.01, "and goes out")
	check(not flight.rock_view(), "the picture is your own eye again")
	check(eye.departure_view.asking() and "engine" in eye.departure_view.words.text, "a first burn is worth a word")
	if eye.departure_view.asking():
		eye.departure_view.stay.pressed.emit()
	check("as far as the game goes" in next() and "press B" in next(), "the card says where the road ends for now: " + eye.terminal.guidance.text)

	eye.terminal.show_module("Workers")
	eye.terminal.workers.refresh()
	var card: Dictionary = eye.terminal.workers.works
	check("1 of 2 freighters" in card["doing"].text and card["routes"][0].visible and not card["routes"][1].visible and not card["engine"].visible, "the Workers screen has the freighter: " + card["doing"].text)
	eye.terminal.workers.route(0, 1)
	check(int(sim.get_works()["freighters"][0]["bound"]) == 0 and card["routes"][0].selected == 1, "where it goes is an order")
	eye.terminal.workers.route(0, 0)
	check(int(sim.get_works()["freighters"][0]["bound"]) == -1, "and so is a rest")
	var saved: String = sim.save_json()
	check(not saved.is_empty() and sim.load_json(saved) and bool(sim.get_works()["engine"]) and sim.save_json() == saved, "it all saves and loads")
	eye.queue_free()
	await process_frame
	print("FREIGHT_", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
