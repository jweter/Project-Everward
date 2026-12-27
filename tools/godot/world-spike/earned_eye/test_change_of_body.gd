extends SceneTree
## Change of Body Mk I in the game (docs/CHANGE_OF_BODY_MK1.md): the player builds the second probe
## as told, moves into it instead of waking it, and flies it out of the ring by the words on the card.
const Scene = preload("res://earned_eye/awakening.tscn")
const Achievements = preload("res://earned_eye/achievements.gd")
var checks := 0
var failures := 0
var eye: Node
func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("BODY_FAIL ", label)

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

var words := RegEx.create_from_string("press (H|G|T|J)\\b|[Hh]old (W|A|D|Z|C|R|F|Space|the up arrow|the down arrow)")
const CODES := {"H":KEY_H, "G":KEY_G, "T":KEY_T, "J":KEY_J, "W":KEY_W, "A":KEY_A, "D":KEY_D, "Z":KEY_Z, "C":KEY_C, "R":KEY_R, "F":KEY_F, "Space":KEY_SPACE, "the up arrow":KEY_UP, "the down arrow":KEY_DOWN}

## Does what the card says until `done`; what it pressed.
func follow(done: Callable, turns: int) -> String:
	var pressed := ""
	for turn in range(turns):
		if done.call():
			break
		if eye.departure_view.asking():
			eye.departure_view.stay.pressed.emit()
			wait(0.5)
			continue
		var told := words.search(next())
		eye.terminal.menu.hide()
		nearest = minf(nearest, float(eye.sim.get_legacy().get("gap_m", INF)))
		if told == null:
			wait(0.5)
			continue
		if told.get_string(2) != "":
			press(CODES[told.get_string(2)])
			wait(0.3)
			press(CODES[told.get_string(2)], false)
			continue
		pressed += told.get_string(1)
		press(CODES[told.get_string(1)])
		wait(0.3)
		for i in range(6000):
			if not eye.time_lapse.active:
				break
			eye.step(0.1)
			if i % 20 == 0:
				eye.sync_hull()
	return pressed

var nearest := INF

func from_dock(node: Node3D) -> Transform3D:
	return eye.free_flight.dock.global_transform.affine_inverse()*node.global_transform

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	var sim = eye.sim
	check(sim.load_json(FileAccess.get_file_as_string("res://earned_eye/freight_save.json")), "the game saved with a full chart loads")
	mend(sim)
	eye.departure_view.resumed = true
	eye.route_optical_power(true)
	eye.terminal.menu.hide()
	wait(3.0)
	check(sim.design_successor("eye", "look", "Ada"), "a second probe is begun")
	wait(0.5)
	var flight = eye.free_flight
	var desk = eye.waking_desk
	var pressed := follow(func(): return desk.visible, 700)
	check(desk.visible, "the card leads to the choice: %s, then: %s" % [pressed, next()])
	check(not sim.get_successor()["awake"] and sim.get_legacy().is_empty(), "nothing is chosen by opening it")
	check("Ada" in desk.move_button.text and not desk.move_button.disabled, "it can be moved into: " + desk.missing.text)
	desk.close()
	check(not desk.visible and not sim.get_successor()["awake"], "it can be left")
	wait(1.0)
	var before: String = sim.save_json()
	check(Achievements.read(eye)["child"]["n"] == 1, "the finished probe is an achievement")
	var wreck: Transform3D = from_dock(eye.wreck_model)
	var stern: Transform3D = from_dock(flight.aft)
	press(KEY_G)
	desk.move_button.pressed.emit()
	eye.sync_hull()
	check(flight.moved() and sim.get_legacy()["name"] == "Ada", "the player is in the new body")
	check(Achievements.read(eye)["child"]["n"] == 1 and Achievements.read(eye)["body"]["n"] == 1, "which still counts as a probe that was built, so the next one is won too")
	check(eye.terminal.saves.library.entries().any(func(it): return "Just before the new body" in str(it)), "the game was saved first")
	check(flight.eye_opened() < 0.05, "it begins in the dark")
	wait(1.0)
	check(not eye.departure_view.asking() and flight.arriving > 10.0, "and nothing is said before it has seen anything")
	check(from_dock(eye.wreck_model).origin.distance_to(wreck.origin) < 0.05 and from_dock(eye.wreck_model).basis.get_rotation_quaternion().angle_to(wreck.basis.get_rotation_quaternion()) < 0.01, "the old front stays where it was: %.3f m" % from_dock(eye.wreck_model).origin.distance_to(wreck.origin))
	check(from_dock(flight.old_aft).origin.distance_to(stern.origin) < 0.05, "and so does the stern: %.3f m" % from_dock(flight.old_aft).origin.distance_to(stern.origin))
	check(absf(float(sim.get_flight()["tank_kg"]) - 200.0) < 0.1, "with a tank of its own: %.0f kg" % float(sim.get_flight()["tank_kg"]))
	wait(7.0)
	check(flight.eye_fov(82.0) < 50.0 and flight.skin.glance.visible, "close enough to know it again, and lit: %.0f" % flight.eye_fov(82.0))
	var toward: Vector3 = (flight.old_middle() - eye.camera.global_position).normalized()
	check(-eye.camera.global_basis.z.dot(toward) > 0.98, "the first thing it sees is the old body: %.2f" % -eye.camera.global_basis.z.dot(toward))
	check(flight.eye_opened() > 0.99 and flight.flying_keys().is_empty(), "with its eye open, and nothing to press yet")
	wait(7.0)
	check(-eye.camera.global_basis.z.dot((flight.old_middle() - eye.camera.global_position).normalized()) > 0.98, "and it keeps looking while it is told what happened")
	check(eye.departure_view.asking() and "This is you now" in eye.departure_view.words.text, "then it is told what happened")
	eye.departure_view.stay.pressed.emit()
	wait(4.0)
	check(-eye.camera.global_basis.z.dot(-flight.aft.global_basis.z) > 0.999, "it looks where its nose points: %s, %s, arriving %.2f" % [-eye.camera.global_basis.z, -flight.aft.global_basis.z, flight.arriving])
	pressed = follow(func(): return not flight.in_ring, 300)
	check(not flight.in_ring and flight.ring_way().length() > 11.0, "the card leads out of the ring: %s" % next())
	check(nearest > 0.5, "without touching the old body: %.1f m" % nearest)
	check("press J" in next(), "and on to a voyage: " + eye.terminal.guidance.text)
	# The better eye, close up, only through its own eye.
	eye.terminal.menu.hide()
	press(KEY_X)
	check(flight.closer and flight.eye_fov(70.0) < 25.0, "X looks closer with the eye it was built with")
	press(KEY_X)
	check(not flight.closer, "and wide again")
	# The old body does as told.
	var panel = eye.terminal.workers
	if panel.host == null:
		panel.mount(eye)
	panel.refresh()
	check(panel.old_body["box"].visible, "the old body has a card on the Workers screen")
	panel.order_old_body()
	check(not sim.get_legacy()["digs"] and "rests" in panel.old_body["doing"].text, "it can be told to rest")
	panel.order_old_body()
	check(sim.get_legacy()["digs"], "and to dig")
	# Back into the old one and into the new one again, as often as the player likes.
	var ada_at: Transform3D = from_dock(flight.aft)
	var tank: float = sim.get_flight()["tank_kg"]
	var gas: float = sim.get_flight()["gas_kg"]
	var left: float = sim.get_legacy()["gas_kg"]
	eye.terminal.menu.hide()
	check(["N", "into your old body"] in flight.flying_keys(), "the way back is on a key: %s, %s" % [flight.flying_keys(), sim.get_legacy()["switch_blocker"]])
	press(KEY_N)
	eye.sync_hull()
	check(not flight.moved() and flight.skin != null and flight.eye_opened() < 0.1, "N, and it goes dark")
	wait(3.0)
	check(flight.eye_opened() > 0.99 and flight.aft == flight.old_aft and eye.wreck_model.visible, "then the old eye sees")
	check(from_dock(eye.wreck_model).origin.distance_to(wreck.origin) < 0.3, "from where the old body was left: %.2f" % from_dock(eye.wreck_model).origin.distance_to(wreck.origin))
	check(eye.camera.global_position.distance_to(eye.wreck_model.global_position) < 6.0, "through its own eye, not the new one's: %.1f" % eye.camera.global_position.distance_to(eye.wreck_model.global_position))
	check(from_dock(flight.skin.body).origin.distance_to(ada_at.origin) < 0.3 and flight.skin.body.visible, "the new one stays where it was: %.2f" % from_dock(flight.skin.body).origin.distance_to(ada_at.origin))
	check(absf(float(sim.get_flight()["gas_kg"]) - left) < 0.5 and float(sim.get_flight()["tank_kg"]) > tank and absf(float(sim.get_legacy()["gas_kg"]) - gas) < 0.5, "each keeps its own gas")
	check(not flight.sharp() and not eye.departure_view.asking(), "the better eye stays with the new one, and nothing is told twice")
	check("press J" in next(), "the card still has a next step: " + eye.terminal.guidance.text)
	panel.refresh()
	check("Ada" in panel.old_body["title"].text and not panel.old_body["move"].disabled, "the Workers screen has the empty one: " + panel.old_body["title"].text)
	var plan = eye.terminal.probe_plan
	plan.present(eye)
	check("mended" in plan.states["drive"][1] and plan.fresh.is_empty(), "the Hardware screen shows the body the player is in: " + plan.states["drive"][1])
	var split: String = sim.save_json()
	check(sim.load_json(split), "it saves and loads that way round")
	eye.departure_view.resumed = true
	wait(1.0)
	check(not flight.moved() and flight.eye_opened() > 0.99, "and goes on there")
	panel.old_body["move"].pressed.emit()
	wait(3.0)
	check(flight.moved() and flight.sharp() and from_dock(flight.aft).origin.distance_to(ada_at.origin) < 0.3, "and into the new one again")
	press(KEY_W)
	wait(1.0)
	press(KEY_W, false)
	press(KEY_N)
	check(flight.moved() and "still" in eye.last_command, "not on the move, and it says so: " + eye.last_command)
	press(KEY_SPACE)
	wait(8.0)
	press(KEY_SPACE, false)
	# Loaded again: still the new body, and nothing is told twice.
	var after: String = sim.save_json()
	check(sim.load_json(after), "the game saves and loads in the new body")
	eye.departure_view.resumed = true
	wait(1.0)
	check(flight.moved() and flight.arriving <= 0.0 and not eye.departure_view.asking(), "it goes on where it was")
	# And the game from before it: the old body again.
	check(sim.load_json(before), "the save from before loads")
	eye.departure_view.resumed = true
	wait(1.0)
	check(not flight.moved() and flight.aft == flight.old_aft and flight.aft.visible and eye.wreck_model.visible, "the player is back in the old body")
	check(from_dock(eye.wreck_model).origin.distance_to(wreck.origin) < 0.05, "in its place")
	print("BODY_DONE %d checks, %d failures; nearest %.1f m" % [checks, failures, nearest])
	eye.queue_free()
	await process_frame
	quit(1 if failures > 0 else 0)
