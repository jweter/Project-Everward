extends SceneTree
## Great Visit Mk I (docs/GREAT_SHIPS_MK1.md): a ship of the player's own flies up to a great ship.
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
		printerr("GREAT_VISIT_TEST_FAIL ", what)

func press(code: Key, down := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	eye._unhandled_key_input(event)

func step(n: int) -> void:
	for i in range(n):
		eye.step(0.05)

func read(json: String) -> bool:
	var ok: bool = eye.sim.load_json(json)
	eye.departure_view.resumed = true
	eye.route_optical_power(true)
	eye.terminal.menu.hide()
	eye.sync_hull()
	step(2)
	return ok

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	var json := FileAccess.get_file_as_string("res://earned_eye/visit_save.json")
	check(read(json), "the save loads")
	var sim = eye.sim
	var flight = eye.free_flight
	step(14)
	var hull: Node3D = flight.great_ships[0]
	check(flight.take_craft(0) == "", "the small ship answers, 4 km from the rock")
	step(2)
	var fleet = flight.fleet
	var body: Node3D = fleet.ships[0].body
	check(float(fleet.mine()["far_m"]) > 3000.0 and not fleet.wheel["weak"], "where the rock's own signal ends the great ship carries it")
	check(fleet.line().contains("m from the hull of Long Morning"), fleet.line())
	check(not fleet.mine()["at_hangar"] and sim.fill_own_ship() == 0.0, "no gas out here")
	check(int(eye.achievement_show.Achievements.read(eye)["great-visit"]["n"]) == 0, "not there yet")
	var far := float(fleet.mine()["great_m"])
	# As long as the numbers and the picture speak of the same hull, this is how far it is from the heart.
	var heart := hull.global_position.distance_to(body.global_position)
	check(far < heart and far > heart - 800.0, "%.0f m from the hull, %.0f m from the heart" % [far, heart])
	press(KEY_W)
	var tries := 0
	while fleet.speed() < 12.0 and tries < 600:
		step(1)
		tries += 1
	press(KEY_W, false)
	check(fleet.speed() >= 12.0, "W pushes it: %.1f m/s" % fleet.speed())
	tries = 0
	while float(fleet.mine()["great_m"]) > 72.0 and tries < 6000:
		step(1)
		tries += 1
	check(fleet.order().contains("Space stops you"), "a word of warning: " + fleet.order())
	press(KEY_SPACE)
	step(500)
	press(KEY_SPACE, false)
	check(fleet.speed() < 0.1 and float(fleet.mine()["great_m"]) < 120.0 and float(fleet.wheel["bump_mps"]) == 0.0, "it stops before the hull: %s" % fleet.line())
	check(fleet.mine()["at_hangar"] and fleet.order().contains("G fills"), "before a hangar: " + fleet.order())
	var had := float(fleet.mine()["gas_kg"])
	press(KEY_G)
	fleet.read(sim)
	check(float(fleet.mine()["gas_kg"]) > had and fleet.said.contains("came aboard"), fleet.said)
	check(int(eye.achievement_show.Achievements.read(eye)["great-visit"]["n"]) == 1 and String(eye.achievement_show.Achievements.read(eye)["great-visit"]["title"]) == "Beside Long Morning", "it is won")
	# On into the hull: it holds.
	press(KEY_W)
	tries = 0
	while float(fleet.wheel["bump_mps"]) == 0.0 and tries < 1500:
		step(1)
		tries += 1
	press(KEY_W, false)
	check(float(fleet.wheel["bump_mps"]) > 0.5, "the hull is solid: %s" % fleet.line())
	press(KEY_SPACE)
	step(200)
	press(KEY_SPACE, false)
	var there: Vector3 = fleet.mine()["position_m"]
	press(KEY_L)
	step(40)
	check(not flight.craft_view() and (sim.get_own_ships()[0]["position_m"] as Vector3).distance_to(there) < 1.0 and not sim.get_own_ships()[0]["towed"], "left there, it stays")
	var kept: String = sim.save_json()
	check(kept.contains("\"visited\"") and sim.load_json(kept) and sim.save_json() == kept, "a save keeps it")
	check(sim.tow_own_ship(0), "and the tug comes for it")
	sim.advance_ticks(1_000_000_000)
	check(float(sim.get_own_ships()[0]["far_m"]) < 200.0, "home again: %.0f m" % float(sim.get_own_ships()[0]["far_m"]))
	eye.queue_free()
	await process_frame
	print("GREAT_VISIT_%s checks=%d failures=%d" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
