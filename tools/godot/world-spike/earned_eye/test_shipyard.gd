extends SceneTree
## Shipyard Mk I (docs/SHIPYARD_MK1.md): the desk takes orders, the builder bot and the first part
## are built, and from a later save the ship becomes whole and fires its engine.
const Scene = preload("res://earned_eye/awakening.tscn")
const Shipyard = preload("res://earned_eye/shipyard.gd")
var checks := 0
var failures := 0
var eye: Node

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("SHIPYARD_FAIL ", label)

func yard() -> Dictionary:
	return eye.sim.get_yard()

func load_game(file: String) -> bool:
	return eye.sim.load_json(FileAccess.get_file_as_string("res://earned_eye/" + file))

func pass_time(done: Callable, hours: float) -> bool:
	eye.sim.keep_station(true)
	for i in range(int(hours*180.0)):
		if done.call():
			return true
		eye.sim.advance_ticks(20_000_000)
	return done.call()

func press(code: int) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	check(load_game("freight_save.json"), "a game without a factory hall loads")
	eye.departure_view.resumed = true
	eye.route_optical_power(true)
	eye.sync_hull()
	check(yard().is_empty() and not eye.open_yard() and "factory hall" in eye.last_command, "there is no yard before the hall: " + eye.last_command)

	check(load_game("yard_save.json"), "a game with a factory hall and a small fleet loads")
	eye.sync_hull()
	eye.step(0.05)
	var desk = eye.yard_desk
	check("Y opens" in eye.terminal.workers_hint(), "the card advertises the yard shortcut: " + eye.terminal.workers_hint())
	eye.terminal.show_module("Workers")
	var panel = eye.terminal.workers
	panel.refresh()
	check(panel.works["hall"]["yard"].visible, "the Workers screen has a button for it")
	panel.works["hall"]["yard"].pressed.emit()
	check(desk.visible and not eye.terminal.menu.visible, "which opens the yard")
	await process_frame
	press(KEY_Y)
	check(not desk.visible, "Y closes the shipyard")
	await process_frame
	check(eye.free_flight.jose.blocker(eye.free_flight) == "", "the yard fixture permits autopilot")
	press(KEY_U)
	check(eye.free_flight.jose.on and not desk.visible, "U still engages autopilot after the factory hall is built")
	press(KEY_U)
	check(not eye.free_flight.jose.on and not desk.visible, "U takes control back without opening the yard")
	press(KEY_Y)
	check(desk.visible, "Y opens the shipyard")

	await process_frame
	await process_frame
	var inside: Rect2 = desk.box.get_global_rect()
	check(Rect2(0, 0, 1280, 720).encloses(inside), "the whole desk fits a 1280x720 screen: " + str(inside))
	for button in desk.box.find_children("*", "Button", true, false):
		if button.is_visible_in_tree():
			check(inside.encloses(button.get_global_rect()), "a button lies inside the desk: " + button.text)

	desk.choose("spine")
	check(desk.order.disabled and "builder bot first" in desk.note.text, "the ship waits for the bot: " + desk.note.text)
	desk.choose("bot")
	check(not desk.order.disabled, "the bot can be ordered")
	desk.order.pressed.emit()
	check("bot" in [String(yard()["next"]), String(yard()["making"])], "a press orders it")
	if String(yard()["next"]) == "bot":
		check(desk.called_off.visible, "an order that waits can be called off")
		desk.called_off.pressed.emit()
		check(String(yard()["next"]) == "", "and then nothing is wanted")
		desk.order.pressed.emit()
	press(KEY_ESCAPE)
	check(not desk.visible, "Esc closes the desk")
	check(pass_time(func(): return String(yard()["making"]) == "bot", 30.0), "the work begins by itself when the metal is there")
	var half: String = eye.sim.save_json()
	eye.free_flight.read_yard(eye.sim)
	eye.time_lapse.start()
	check(eye.time_lapse.active and eye.time_lapse.yarding == "bot", "time can be let go for the yard")
	for i in range(4000):
		if not eye.time_lapse.active:
			break
		eye.step(0.1)
	check(yard()["bot"] and "builder bot" in eye.last_command, "and stops when the bot is there: " + eye.last_command)
	eye.sync_hull()
	eye.step(0.05)
	check(eye.free_flight.shipyard != null and eye.free_flight.shipyard.bot.visible, "the bot stands in the yard")
	check(eye.sim.load_json(half) and eye.sim.save_json() == half, "a save in the middle of the work loads as it was")
	eye.sync_hull()
	eye.step(0.05)
	check(not yard()["bot"] and eye.free_flight.shipyard.bot == null, "restoring the unfinished bot removes its presentation")
	check(pass_time(func(): return yard()["bot"], 1.0), "and the work goes on")
	eye.sync_hull()
	eye.step(0.05)

	check(eye.free_flight.shipyard.bot != null and eye.free_flight.shipyard.bot.visible, "the rebuilt bot is visible again")
	check(eye.open_yard() and desk.visible and desk.chosen == "spine", "the desk then shows the spine first: " + desk.chosen)
	desk.name_edit.text = "Anvil"
	desk.give_name()
	check(String(yard()["name"]) == "Anvil", "the ship takes a name")
	desk.choose("engine")
	check(desk.order.disabled, "the engine waits for what it needs")
	desk.choose("spine")
	desk.order.pressed.emit()
	check("spine" in [String(yard()["next"]), String(yard()["making"])], "the spine is ordered")
	var flight = eye.free_flight
	check(flight.yard_view(), "the yard's eye looks on")
	var first: int = flight.shipyard.look
	press(KEY_X)
	check(flight.shipyard.look != first, "X changes the view")
	desk.close()

	check(load_game("yard_late_save.json"), "a game with seven parts on and the engine in hand loads")
	eye.sync_hull()
	eye.step(0.05)
	check(int(yard()["count"]) == 7 and String(yard()["making"]) == "engine", "seven of eight: %d" % int(yard()["count"]))
	check(flight.shipyard.burn <= 0.0, "nothing burns yet")
	check(pass_time(func(): return yard()["whole"], 4.0), "the last part makes it whole")
	eye.step(0.05)
	check(flight.shipyard.burn > 0.0 and flight.yard_view(), "its first burn is shown")
	for i in range(int(Shipyard.FIRE_S*10.0) + 20):
		eye.step(0.1)
	check(flight.shipyard.burn <= 0.0, "and ends")
	check(eye.open_yard(), "the desk opens on a whole ship")
	check("whole" in desk.work_line.text and desk.order.disabled, "and says so: " + desk.work_line.text)
	var whole: String = eye.sim.save_json()
	check(eye.sim.load_json(whole) and eye.sim.save_json() == whole, "a whole ship loads as it was")
	eye.sync_hull()
	eye.step(0.05)
	check(flight.shipyard.burn <= 0.0, "and does not fire again when a game is loaded")
	eye.queue_free()
	await process_frame
	print("SHIPYARD_", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
