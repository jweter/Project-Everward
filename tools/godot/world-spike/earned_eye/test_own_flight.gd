extends SceneTree
## Own Flight Mk I (docs/SHIP_DESIGN_MK1.md): out of the berth, round the hoops, and home on the tug.
const Scene := preload("res://earned_eye/awakening.tscn")
var eye: Node
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("OWN_FLIGHT_TEST_FAIL ", what)

func press(code: Key, down := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	eye._unhandled_key_input(event)

func step(n: int, delta := 0.05) -> void:
	for i in range(n):
		eye.step(delta)

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	check(eye.sim.load_json(FileAccess.get_file_as_string("res://earned_eye/yard_late_save.json")), "the save loads")
	eye.departure_view.resumed = true
	eye.route_optical_power(true)
	eye.terminal.menu.hide()
	var sim = eye.sim
	var scout: Dictionary = sim.get_drawing_starts()[-1]
	check(sim.keep_drawing(scout, "") and sim.begin_ship(scout["name"]), "a small ship is ordered")
	sim.keep_station(true)
	var tries := 0
	while String(sim.get_own_ship_blocker(-1)) != "" and tries < 3000:
		sim.advance_ticks(20_000_000)
		tries += 1
	eye.sync_hull()
	step(3)
	var flight = eye.free_flight
	flight.look_at_berth()
	step(2)
	var berth: Vector3 = flight.shipyard.own.global_position
	var nose: Vector3 = -flight.shipyard.own.global_basis.z.normalized()
	check(flight.ready_craft() and flight.flying_keys()[0][0] == "F", "F is offered when it is whole: %s" % [flight.flying_keys()])
	eye.open_yard()
	await process_frame
	await process_frame
	check(eye.yard_desk.berth_fly.visible and not eye.yard_desk.berth_fly.disabled and eye.yard_desk.box.get_global_rect().end.y <= 720.5, "and a button on the desk, %.0f" % eye.yard_desk.box.get_global_rect().end.y)
	eye.yard_desk.berth_fly.pressed.emit()
	check(flight.craft_view() and not eye.yard_desk.visible and sim.get_berth().is_empty(), "it leaves the berth: " + eye.last_command)
	eye.sync_hull()
	var body: Node3D = flight.fleet.ships[0].body
	check(body.global_position.distance_to(berth) < 0.05 and (-body.global_basis.z.normalized()).dot(nose) > 0.9999, "from just where it stood: %.3f m" % body.global_position.distance_to(berth))
	check(eye.camera.global_position.distance_to(body.global_position) < 40.0 and not eye.camera.is_position_behind(body.global_position), "seen from behind")
	check(flight.prompt().contains("kg of gas") and flight.flying_keys().any(func(k): return k[0] == "T"), "the line under the picture is about it")

	# The keys fly this ship, and not the probe.
	var probe: Vector3 = sim.get_flight()["pivot_m"]
	press(KEY_W)
	step(40)
	check(flight.fleet.ships[0].fires[0].strength > 0.5 and flight.fire.strength < 0.01, "its own engine burns, and not the probe's")
	press(KEY_W, false)
	check(body.global_position.distance_to(berth) > 2.0 and flight.fleet.speed() > 1.0, "W pushes it: %.1f m" % body.global_position.distance_to(berth))
	check((sim.get_flight()["pivot_m"] as Vector3).distance_to(probe) < 0.05, "the probe stays where it is")
	press(KEY_A)
	step(10)
	check(flight.fleet.mine()["rate_rps"].z > 0.02 and flight.fleet.ships[0].puffs.any(func(p): return p["node"].visible), "A turns it left, and the small jets show it")
	press(KEY_A, false)
	flight.aim = Vector2(0.9, 0.0)
	step(30)
	check(flight.fleet.mine()["rate_rps"].z < -0.02, "the pointer turns it right")
	flight.aim = null
	press(KEY_SPACE)
	step(200)
	press(KEY_SPACE, false)
	check(flight.fleet.speed() < 0.05, "Space stops it: %.2f m/s" % flight.fleet.speed())
	press(KEY_V)
	check(sim.get_flight()["scheme"] == "six-degrees", "V changes how much the computer helps")
	press(KEY_V)

	# The hoops.
	press(KEY_T)
	step(1)
	check(flight.fleet.hoops.size() == 8 and flight.fleet.hoops[0].visible and "hoop" in flight.fleet.order().to_lower(), "T lights the hoops")
	press(KEY_T)
	step(1)
	check(not flight.fleet.hoops[0].visible, "and puts them out")
	press(KEY_G)
	check(flight.fleet.said != "", "G says what came of it: " + flight.fleet.said)
	var json: String = sim.save_json()
	check("\"ships\"" in json, "a save holds the ship")

	# Let go: it stays. Then the tug.
	press(KEY_L)
	step(2)
	check(not flight.craft_view() and flight.own_view(), "L goes back to the probe")
	var left: Vector3 = body.global_position
	step(40)
	check(body.global_position.distance_to(left) < 0.5, "it stays where it was left")
	eye.open_yard()
	check(eye.yard_desk.fleet_row.visible and scout["name"] in eye.yard_desk.fleet_line.text and eye.yard_desk.box.get_global_rect().end.y <= 720.5, "the desk lists it: %s, %.0f" % [eye.yard_desk.fleet_line.text, eye.yard_desk.box.get_global_rect().end.y])
	check(sim.begin_ship(scout["name"]), "the berth is free for the next one")
	flight.read_yard(sim)
	for id in ["bot", "spine", "engine"]:
		eye.yard_desk.choose(id)
		await process_frame
		await process_frame
		check(eye.yard_desk.berth_row.visible and eye.yard_desk.box.get_global_rect().end.y <= 720.5, "with a ship in each place the desk still fits, %s: %.0f" % [id, eye.yard_desk.box.get_global_rect().end.y])
	eye.yard_desk.fleet_buttons["home"].pressed.emit()
	check(eye.yard_desk.fleet_buttons["fly"].disabled and sim.get_own_ships()[0]["towed"], "the tug has it")
	sim.advance_ticks(120_000_000)
	eye.yard_desk.refresh()
	check(not eye.yard_desk.fleet_buttons["fly"].disabled, "and brings it home: " + eye.yard_desk.fleet_buttons["fly"].tooltip_text)
	eye.yard_desk.fleet_buttons["fly"].pressed.emit()
	check(flight.craft_view(), "from where it is flown again")
	check(sim.load_json(json) and sim.save_json() == json, "the save with the flown ship loads as it was")
	eye.sync_hull()
	step(2)
	check(flight.fleet.ships.size() == 1 and not flight.craft_view(), "and nobody is at the controls in it")
	# Two ships, and then a save where only the first of them is another one.
	var from := json.find("[", json.find("\"ships\"")) + 1
	var until := from
	var deep := 0
	while until < json.length():
		deep += {"{":1, "}":-1}.get(json[until], 0)
		until += 1
		if deep == 0 and json[until - 1] == "}":
			break
	var one := json.substr(from, until - from)
	var called: String = flight.fleet.all[0]["drawing"]["name"]
	# The gas in both was given by the dock.
	var given := RegEx.create_from_string("\"tanked_kg\":\\s*([0-9.e+]+)").search(json, until)
	var rest := json.substr(until, given.get_start(1) - until) + str(ceilf(2.0*float(given.get_string(1))) + 1.0) + json.substr(given.get_end(1))
	var two := json.substr(0, until) + "," + one + rest
	check(sim.load_json(two), "a save with two ships loads")
	if flight.fleet.all.is_empty() or failures > 0:
		print("OWN_FLIGHT_FAIL")
		quit(1)
		return
	eye.sync_hull()
	step(2)
	var second: Node = flight.fleet.ships[1].body
	check(sim.load_json(json.substr(0, from) + one.replace("\"%s\"" % called, "\"Other\"") + "," + one + rest), "and one where the first is another")
	eye.sync_hull()
	step(2)
	check(flight.fleet.ships.size() == 2 and flight.fleet.ships[1].body != second and flight.fleet.ships[0].body.drawing["name"] == "Other", "every ship in the row is drawn as the save has it")
	eye.queue_free()
	await process_frame
	print("OWN_FLIGHT_", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
