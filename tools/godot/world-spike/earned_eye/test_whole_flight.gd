extends SceneTree
## Whole Flight Mk I in the game (docs/WHOLE_FLIGHT_MK1.md): one hull again, the probe flies to
## the rock by the words on the screen, and its hauler mines it. The start is the save beside the
## stern, joined and welded by the simulation alone.
const Scene = preload("res://earned_eye/awakening.tscn")
var checks := 0
var failures := 0
var eye: Node
const KEYS := {"W":KEY_W,"A":KEY_A,"D":KEY_D,"Z":KEY_Z,"C":KEY_C,"R":KEY_R,"F":KEY_F,"Space":KEY_SPACE,"the up arrow":KEY_UP,"the down arrow":KEY_DOWN}

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("WHOLE_FLIGHT_FAIL ", label)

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

func until(done: Callable, step_ticks := 1_000_000, most := 40000) -> void:
	for i in range(most):
		if done.call():
			return
		eye.sim.advance_ticks(step_ticks)

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	var sim = eye.sim
	check(sim.load_json(FileAccess.get_file_as_string("res://earned_eye/orbit_save.json")), "the game saved in orbit loads")
	check(sim.start_docking(), "it docks")
	until(func(): return sim.get_flight()["docked"], 100_000)
	check(sim.send_hauler("plates", false), "plates are sent for")
	until(func(): return String(sim.get_hauler()["weld_blocker"]).is_empty())
	check(sim.start_weld(), "it welds")
	until(func(): return sim.get_hauler()["welded"])
	eye.route_optical_power(true)
	eye.terminal.menu.hide()
	wait(3.0)
	var flight = eye.free_flight
	check(flight.whole() and not flight.moored(), "one hull again, and it flies")
	if eye.departure_view.asking():
		eye.departure_view.stay.pressed.emit()
	wait(1.0)
	check("rock" in next().to_lower(), "the NEXT card says where to go: " + eye.terminal.guidance.text)
	check(flight.next_cargo() != "rock", "nothing to mine from here")

	# Fly it as a person would: hold what the view says for as long as it says so.
	var words := RegEx.create_from_string("[Hh]old (W|A|D|Z|C|R|F|Space|the up arrow|the down arrow)")
	var held := 0
	var seconds := 0.0
	var gas := float(sim.get_flight()["gas_kg"])
	while seconds < 600.0 and not bool(eye.flying_free["rock_found"]):
		var told := words.search(flight.advice())
		var code: int = KEYS[told.get_string(1)] if told != null else 0
		if code != held:
			if held != 0:
				press(held, false)
			if code != 0:
				press(code)
			held = code
		wait(0.1)
		seconds += 0.1
	if held != 0:
		press(held, false)
	press(KEY_SPACE)
	wait(8.0)
	press(KEY_SPACE, false)
	wait(1.0)
	# A big stone is closed and faces outward: seen from inside it would look like a hole.
	var rng := RandomNumberGenerator.new()
	var block: Array = eye.free_flight.SpaceRock.boulder(eye.free_flight.SpaceRock.blows(rng), 0, 18).surface_get_arrays(0)
	var corners: PackedVector3Array = block[Mesh.ARRAY_VERTEX]
	var order: PackedInt32Array = block[Mesh.ARRAY_INDEX]
	var inward := 0
	for t in range(0, order.size(), 3):
		var one := corners[order[t]]
		inward += int((corners[order[t + 1]] - one).cross(corners[order[t + 2]] - one).dot(one) > 0.0)
	check(order.size() > 3000 and inward == 0, "the boulders face outward: %d of %d do not" % [inward, order.size()/3])
	print("WHOLE_FLOWN seconds=%.0f gas=%.1f of %.1f gap=%.1f" % [seconds, gas - float(eye.flying_free["gas_kg"]), gas, flight.gap()])
	check(bool(eye.flying_free["rock_found"]), "the words lead to the rock: " + flight.prompt())
	check(flight.at_rock(), "and stop beside it: " + flight.prompt())
	check(eye.departure_view.asking() and "iron" in eye.departure_view.words.text, "which is worth a word")
	if eye.departure_view.asking():
		eye.departure_view.stay.pressed.emit()
	wait(1.0)
	check("press H" in next(), "the card says how to mine it: " + eye.terminal.guidance.text)
	press(KEY_H)
	wait(1.0)
	check(sim.get_hauler()["ordered"] and sim.get_hauler()["cargo"] == "rock" and flight.held_still(), "H sends the hauler and the ship holds still")
	check("press T" in next(), "and then to let time pass: " + eye.terminal.guidance.text)
	var saved := ""
	var dug := false
	press(KEY_T)
	check(eye.time_lapse.active, "T works beside the rock: " + eye.last_command)
	for i in range(9000):
		if not eye.time_lapse.active:
			break
		wait(0.1)
		var state := String(sim.get_hauler()["state"])
		if state == "loading" and saved.is_empty():
			saved = sim.save_json()
		if state == "loading":
			# Its feet are on the ground, not in it and not above it.
			var rel: Vector3 = flight.axes.inverse()*(flight.hauler.body.global_position - flight.rock.global_position)
			var high: float = rel.length() - sim.get_rock_surface(PackedVector3Array([rel.normalized()]))[0]
			dug = dug or flight.hauler.visible and high > 0.2 and high < 0.9
	check(dug, "the hauler stands on the rock while it digs")
	check(int(sim.get_hauler()["trips"]) == 2 and not eye.time_lapse.active, "time-lapse stops at the first load: %s %s" % [eye.last_command, sim.get_hauler()["trips"]])
	wait(120.0)
	check(float(sim.get_hauler()["iron_kg"]) > 20.0, "with iron in it")
	check(sim.get_hauler()["ordered"], "and it goes on by itself")
	press(KEY_H)
	until(func(): return not sim.get_hauler()["ordered"])
	wait(1.0)
	check(not flight.held_still(), "H calls it home and the controls come back")
	press(KEY_A)
	wait(2.0)
	press(KEY_A, false)
	check(flight.spinning() > 0.2 or flight.speed() > 0.01, "the probe answers again")
	press(KEY_SPACE)
	wait(4.0)
	press(KEY_SPACE, false)

	# The first thing it builds: a dock, by a builder it makes itself (docs/SPACE_DOCK_MK1.md).
	var pressed := ""
	var key_words := RegEx.create_from_string("press (H|G|T)\\b")
	var seen_builder := {}
	var most_arcs := 0
	for turn in range(40):
		if bool(sim.get_dock()["done"]):
			break
		var told := key_words.search(next())
		if told == null:
			break
		pressed += told.get_string(1)
		eye.terminal.menu.hide()
		press({"H":KEY_H, "G":KEY_G, "T":KEY_T}[told.get_string(1)])
		wait(0.5)
		for i in range(4000):
			if not eye.time_lapse.active:
				break
			wait(0.1)
			seen_builder[flight.builder_line(flight.building).get_slice(",", 0).get_slice(" piece", 0)] = true
			if flight.dock != null and flight.dock.visible:
				var standing := 0
				for piece in flight.dock.pieces:
					standing += int(piece.all(func(part): return part.visible))
				most_arcs = maxi(most_arcs, standing)
				check(standing >= int(sim.get_dock()["pieces"]), "what is welded is drawn")
	print("DOCK_BUILT keys=%s pieces=%d" % [pressed, int(sim.get_dock()["pieces"])])
	check(bool(sim.get_dock()["done"]), "doing what the card says builds the dock: " + eye.terminal.guidance.text)
	check("G" in pressed and seen_builder.size() >= 4, "the builder was made, flew over and welded: %s" % [seen_builder.keys()])
	wait(6.0)
	check(flight.rock_view() and eye.camera.global_position.distance_to(flight.rock_eye().origin) < 0.1, "the eye on the rock looks on")
	check(most_arcs == 8 and eye.departure_view.asking() and "stands" in eye.departure_view.words.text, "all of it is there, and that is worth a word")
	if eye.departure_view.asking():
		eye.departure_view.stay.pressed.emit()
	wait(1.0)
	if sim.get_hauler()["ordered"]:
		check("press H" in next(), "the card says the hauler can rest: " + eye.terminal.guidance.text)
		eye.terminal.menu.hide()
		press(KEY_H)
		until(func(): return not sim.get_hauler()["ordered"])
	wait(1.0)
	check(not flight.held_still(), "and the probe is free to go")
	press(KEY_L)
	wait(0.2)
	check(not flight.rock_view() and not flight.stern_view(), "L brings your own eye back")
	check("dock stands" in next(), "the card looks back on it: " + eye.terminal.guidance.text)

	eye.terminal.show_module("Workers")
	eye.terminal.workers.refresh()
	check(eye.terminal.workers.works["box"].visible and "0 of 3 diggers" in eye.terminal.workers.works["doing"].text, "the Workers screen has the dock")
	check(eye.terminal.workers.hauler["rock"].visible and not eye.terminal.workers.hauler["rock"].disabled, "the Workers screen can send it too")
	check(sim.load_json(saved) and sim.get_hauler()["state"] == "loading", "a save with the hauler on the rock loads")
	eye.queue_free()
	await process_frame
	print("WHOLE_FLIGHT_", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
