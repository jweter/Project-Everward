extends SceneTree
## First Successor Mk I in the game (docs/FIRST_SUCCESSOR_MK1.md): from a mended engine, by the
## words on the card, through the design, the building and the waking, to its leaving.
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
		printerr("SUCCESSOR_FAIL ", label)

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

## The freighter has been, and the engine is mended.
func mend(sim: Object) -> void:
	sim.keep_station(true)
	for order in [func(): return sim.make_at_dock("freighter"), func(): return sim.order_freight(0, 3), func(): return sim.make_at_dock("engine"), func(): return sim.get_works()["engine"]]:
		for i in range(4000):
			if order.call():
				break
			sim.advance_ticks(20000000)
	sim.order_freight(0, -1)
	for i in range(4000):
		if sim.get_works()["freighters"][0]["leg"] == "home":
			break
		sim.advance_ticks(20000000)
	sim.keep_station(false)

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	var sim = eye.sim
	check(sim.load_json(FileAccess.get_file_as_string("res://earned_eye/freight_save.json")), "the game saved with a full chart loads")
	mend(sim)
	check(bool(sim.get_works()["engine"]) and not sim.get_successor()["begun"], "the engine is mended, and nobody is designed yet")
	eye.departure_view.resumed = true
	eye.route_optical_power(true)
	eye.terminal.menu.hide()
	wait(3.0)
	var flight = eye.free_flight
	check("press G to design" in next(), "the card says what comes after the engine: " + eye.terminal.guidance.text)
	press(KEY_G)
	var desk = eye.successor_design
	check(desk != null and desk.visible, "G opens the design")
	check(desk.begin_button.disabled and desk.missing.text != "", "nothing is chosen for you, and it says what is missing")
	press(KEY_G)
	check(desk.visible and not sim.get_successor()["begun"], "a key pressed at the desk does not fly or build")
	desk.close()
	check(not desk.visible, "it can be left")
	press(KEY_G)
	desk.pick("better", "eye")
	desk.pick("task", "look")
	desk.name_box.text = "Ada"
	desk.refresh()
	check(not desk.begin_button.disabled, "with all three it can begin: " + desk.missing.text)
	desk.begin_button.pressed.emit()
	check(not desk.visible and sim.get_successor()["name"] == "Ada", "it is begun, under its name")
	wait(0.5)
	var words := RegEx.create_from_string("press (H|G|T)\\b|[Hh]old (W|A|D|Z|C|R|F|Space|the up arrow|the down arrow)")
	var codes := {"H":KEY_H, "G":KEY_G, "T":KEY_T, "W":KEY_W, "A":KEY_A, "D":KEY_D, "Z":KEY_Z, "C":KEY_C, "R":KEY_R, "F":KEY_F, "Space":KEY_SPACE, "the up arrow":KEY_UP, "the down arrow":KEY_DOWN}
	var pressed := ""
	var seen_parts := {}
	var through_child := false
	var said := ""
	var nearest := INF
	for turn in range(900):
		if eye.departure_view.asking():
			said += eye.departure_view.words.text + "\n"
			if "Ada is on its way" in said:
				break
			eye.departure_view.stay.pressed.emit()
			wait(0.5)
			continue
		var text := next()
		eye.terminal.menu.hide()
		var told := words.search(text)
		if told == null:
			wait(1.0)
			through_child = through_child or flight.child_view()
			nearest = minf(nearest, clearance())
			continue
		if told.get_string(2) != "":
			press(codes[told.get_string(2)])
			wait(0.3)
			press(codes[told.get_string(2)], false)
			continue
		pressed += told.get_string(1)
		press(codes[told.get_string(1)])
		if eye.waking_desk.visible:
			eye.waking_desk.wake_button.pressed.emit()
		wait(0.3)
		for i in range(6000):
			if not eye.time_lapse.active:
				break
			eye.step(0.1)
			if i % 20 == 0:
				eye.sync_hull()
				seen_parts[flight.child.shown()] = true
	check("Ada is on its way" in said, "the card leads to its leaving: %s, then: %s" % [pressed, next()])
	check("Ada is awake" in said and through_child, "it wakes, and the first thing it sees is shown")
	check(seen_parts.size() >= 7, "it grows piece by piece: %s" % [seen_parts.keys()])
	check(pressed.count("G") <= 4, "G is asked for only when it does something: " + pressed)
	check(nearest > 1.0, "it touches nobody on its way out: %.1f m" % nearest)
	check(bool(sim.get_successor()["gone"]), "native knows that it left")
	# Loaded again, nothing is said twice.
	var saved: String = sim.save_json()
	check(sim.load_json(saved), "the game saves and loads after it left")
	wait(300.0)
	check(not flight.child.visible, "it is out of sight in the end")
	check(not "press G" in next(), "nothing more is asked: " + eye.terminal.guidance.text)
	print("SUCCESSOR_DONE %d checks, %d failures; pressed %s, nearest %.1f m" % [checks, failures, pressed, nearest])
	eye.queue_free()
	await process_frame
	quit(1 if failures > 0 else 0)

## Between its middle line and the middle line of the player's own hull, less both of their widths.
func clearance() -> float:
	var child = eye.free_flight.child
	if not child.visible or not eye.free_flight.child.leaving():
		return INF
	var best := INF
	var ship: Node3D = eye.free_flight.aft
	for i in range(11):
		for k in range(11):
			var a: Vector3 = child.body.global_transform*Vector3(0, 0, lerpf(-6.0, 3.8, i/10.0))
			var b: Vector3 = ship.global_transform*Vector3(0, 0, lerpf(-6.0, 3.8, k/10.0))
			best = minf(best, a.distance_to(b))
	return best - 3.2
