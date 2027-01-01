extends SceneTree
## Control Center Mk I (docs/CONTROL_CENTER_MK1.md): the dock builds the room, its desk works out
## programs and says why when it cannot, and the workers left at the crash site are steered from orbit.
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
		printerr("CENTER_FAIL ", label)

func works() -> Dictionary:
	return eye.sim.get_works()

func center() -> Dictionary:
	return works()["center"]

func program(id: String) -> Dictionary:
	return center()["programs"].filter(func(p): return p["id"] == id)[0]

func pass_time(done: Callable, hours: float) -> bool:
	eye.sim.keep_station(true)
	for i in range(int(hours*180.0)):
		if done.call():
			return true
		eye.sim.advance_ticks(20_000_000)
	return done.call()

func press(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event)

func hold(code: Key, seconds: float) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)
	for i in range(int(seconds*20.0)):
		eye.step(0.05)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)
	eye.step(0.05)

func run_out() -> void:
	for i in range(30000):
		if not eye.time_lapse.active:
			return
		eye.step(0.1)

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	var desk = eye.center_desk
	var fly = eye.free_flight
	check(not eye.open_center() and not desk.visible, "without a dock there is no desk: " + eye.last_command)
	check(eye.sim.load_json(FileAccess.get_file_as_string("res://earned_eye/freight_save.json")), "a game with a finished dock loads")
	eye.departure_view.resumed = true
	eye.route_optical_power(true)
	eye.terminal.menu.hide()
	eye.step(0.05)
	check("K shows it" in eye.terminal.workers_hint(), "the card mentions it")
	check(fly.flying_keys().any(func(k): return k[0] == "K"), "and K is among the keys")
	check("control center" in eye.worker_view.blocker("crash-bot-01"), "without it the basin is out of reach: " + eye.worker_view.blocker("crash-bot-01"))
	press(KEY_K)
	check(desk.visible and not fly.center_view(), "K opens its desk before there is a room")
	check(not desk.programs_box.visible and not desk.camp_box.visible, "with nothing on it but the room itself")
	if desk.build.disabled:
		check("iron" in desk.level_note.text and desk.wait_level.visible, "it says what it waits for: " + desk.level_note.text)
		desk.wait_level.pressed.emit()
		check(not desk.visible and eye.time_lapse.active, "and time can be let go: " + eye.last_command)
		run_out()
		check("enough" in eye.last_command, "until there is enough: " + eye.last_command)
		press(KEY_K)
	check(not desk.build.disabled, "then it can be built")
	desk.build.pressed.emit()
	check(String(works()["making"]) == "center" and not desk.build.visible and "being built" in desk.level_line.text, "a press builds it: " + desk.level_line.text)
	press(KEY_K)
	check(not desk.visible, "K closes the desk again")
	check(pass_time(func(): return int(center()["level"]) == 1, 3.0), "it stands")
	eye.step(0.05)
	check(fly.workers.room != null and fly.workers.room.visible and fly.workers.room.parts.size() == 1, "on the dock")

	press(KEY_K)
	eye.step(0.05)
	check(desk.visible and fly.center_view() and eye.camera.global_position.distance_to(fly.workers.room.global_position) < 3.0, "the picture is from inside")
	check(desk.programs_box.visible and desk.rows.size() == 5 and not desk.keeps.visible, "five programs")
	desk.fleet.pressed.emit()
	check(not desk.visible and eye.terminal.menu.visible and eye.terminal.active_module == "Workers" and eye.terminal.workers.operations.is_visible_in_tree(), "its button opens the list of everything in orbit")
	eye.terminal.toggle()
	press(KEY_K)
	eye.step(0.05)
	check(pass_time(func(): return String(program("dig")["blocker"]) == "", 20.0), "enough for a step")
	desk.refresh()
	var dug := float(works()["dig_kgps"])
	desk.rows["dig"]["go"].pressed.emit()
	check(String(center()["study"]) == "dig" and not desk.rows["dig"]["go"].visible, "a press takes it up")
	check("One program at a time" in desk.rows["build"]["why"].text, "the others say why not: " + desk.rows["build"]["why"].text)
	press(KEY_ESCAPE)
	check(not desk.visible and not fly.center_view(), "Esc goes back to where you looked from")
	var half: String = eye.sim.save_json()
	check(eye.sim.load_json(half) and eye.sim.save_json() == half, "a save in the middle loads as it was")
	eye.step(0.05)
	press(KEY_T)
	check(eye.time_lapse.active and eye.time_lapse.studying == "dig", "T lets time pass")
	run_out()
	check(int(program("dig")["done"]) == 1 and "worked it out" in eye.last_command, "until it is done: " + eye.last_command)
	check(is_equal_approx(float(works()["dig_kgps"]), 1.15*dug), "and the dock digs faster")
	desk.open()
	check("15%" in desk.rows["dig"]["now"].text, "the desk says so: " + desk.rows["dig"]["now"].text)

	# Down to the crash site.
	var camp: Array = desk.camp.keys().filter(func(id): return desk.camp[id]["box"].visible)
	check(camp.size() >= 3, "the workers left there are listed: " + str(camp))
	desk.camp["crash-bot-01"]["go"].pressed.emit()
	check(eye.worker_view.driving() and not desk.visible, "one press takes the controls: " + desk.answer.text)
	eye.step(0.05)
	eye.step(0.05)
	check(eye.crash_site.visible and eye.crash_ground.visible and not fly.visible and not eye.departure_view.visible, "the picture is the basin, not the sky")
	check(absf(eye.camera.global_position.y - eye.crash_ground.floor_y) < 4.0 and eye.camera.far < 30000.0, "from its mast")
	check(eye.hud != null and eye.worker_view.key_list().any(func(k): return k[1] == "back to orbit"), "E goes back to orbit")
	var from: Vector3 = eye.camera.global_position
	hold(KEY_W, 3.0)
	hold(KEY_S, 3.0) if eye.camera.global_position.distance_to(from) < 0.2 else null
	check(eye.camera.global_position.distance_to(from) > 0.2, "it drives: %.2f m" % eye.camera.global_position.distance_to(from))
	check(eye.sim.get_flight()["whole"], "and the probe is where it was")
	press(KEY_E)
	eye.step(0.05)
	eye.step(0.05)
	check(not eye.worker_view.driving() and fly.visible and eye.departure_view.visible and not eye.crash_site.visible and eye.camera.far > 50000.0, "E comes back up")
	var after: String = eye.sim.save_json()
	check(eye.sim.load_json(after), "and the game saves")
	eye.step(0.05)

	# More of it.
	for level in [2, 3]:
		check(pass_time(func(): return not "iron" in String(works()["center_blocker"]), 30.0), "iron for level %d" % level)
		if level == 3:
			check("heavy metal" in String(works()["center_blocker"]), "the third takes heavy metal: " + String(works()["center_blocker"]))
			desk.open()
			check(desk.build.disabled and not desk.wait_level.visible and "freighter" in desk.level_note.text, "and waiting alone brings none")
			check(desk.keeps.visible, "from level 2 on it can go on by itself")
			desk.keeps.button_pressed = true
			check(center()["keeps"], "one tick is enough")
			desk.close()
			var began := int(program("build")["done"])
			check(pass_time(func(): return int(program("build")["done"]) > began, 2.0), "and it takes up the next one and works it out")
			check(String(center()["study"]) != "" , "and the one after that")
			break
		check(eye.sim.make_at_dock("center") and pass_time(func(): return int(center()["level"]) == level, 5.0), "level %d stands" % level)
	eye.step(0.05)
	check(fly.workers.room.parts.size() == 2, "and can be seen")
	check(is_equal_approx(float(eye.sim.get_dock()["store_iron_max_kg"]), 600.0 + 300.0*int(program("stores")["done"])), "the stores have the room their steps gave")
	var names := []
	for i in range(8):
		fly.next_eye()
		if fly.center_view():
			names.append("center")
	check(not names.is_empty(), "L comes past its windows too")
	var won: Dictionary = preload("res://earned_eye/achievements.gd").read(eye)
	check(int(won["center"]["n"]) == 2 and int(won["program-dig"]["n"]) >= 1, "each is a win of its own")
	check(not preload("res://earned_eye/upgrade_subject.gd").find(eye, "center").is_empty(), "and can be shown up close")
	eye.queue_free()
	await process_frame
	print("CONTROL_CENTER_", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
