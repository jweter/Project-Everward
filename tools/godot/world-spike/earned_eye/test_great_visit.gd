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

## Into a hall, held by its arms, and out again (docs/GREAT_SHIPS_MK1.md).
func halls(json: String) -> void:
	check(read(json), "the save loads again")
	var sim = eye.sim
	var flight = eye.free_flight
	var fleet = flight.fleet
	var d: Dictionary = sim.get_own_ships()[0]
	check(d.has("mouth_m") and not d.has("hall") and not d["hall_floor_m"] == Vector3.ZERO, "it knows where the nearest hall is")
	# Put down 260 m before the mouth, its nose to it. Found by name in the save, wherever that keeps it.
	var through: Vector3 = d["hall_through"]
	var up: Vector3 = d["hall_up"]
	var at: Vector3 = (d["hall_floor_m"] as Vector3) - through*325.0 + up*25.0
	var turn := Basis(through, up.cross(through), up).get_rotation_quaternion()
	# The text itself is changed: read and written again, its whole numbers would come out as fractions.
	var n := sqrt(turn.w*turn.w + turn.x*turn.x + turn.y*turn.y + turn.z*turn.z)
	var from := json.find("\"position_m\"", json.find("\"outside\"", json.find("\"ships\"", json.find("\"yard\""))))
	var put := {"position_m":[at.x, at.y, at.z], "attitude":[turn.w/n, turn.x/n, turn.y/n, turn.z/n]}
	for key in put:
		var open := json.find("[", json.find("\"%s\"" % key, from))
		json = json.substr(0, open) + JSON.stringify(put[key], "", true, true) + json.substr(json.find("]", open) + 1)
	var gas := json.find(":", json.find("\"gas_kg\"", from)) + 1
	json = json.substr(0, gas) + "8" + json.substr(json.find(",", gas))
	check(read(json), "put before the mouth")
	step(14)
	check(flight.take_craft(0) == "", "it answers there")
	step(2)
	check(absf(float(fleet.mine()["mouth_off_m"]) - 260.0) < 8.0 and not sim.hold_own_ship(), "%.0f m to the mouth, and no arms reach that far" % float(fleet.mine()["mouth_off_m"]))
	press(KEY_W)
	var tries := 0
	while fleet.speed() < 9.0 and tries < 900:
		step(1)
		tries += 1
	press(KEY_W, false)
	tries = 0
	while not fleet.mine().has("hall") and tries < 3000:
		step(1)
		tries += 1
	check(fleet.mine().has("hall") and fleet.order().contains("Space stops you"), "inside: " + fleet.order())
	step(40)
	press(KEY_SPACE)
	step(300)
	press(KEY_SPACE, false)
	check(float(fleet.wheel["bump_mps"]) == 0.0 and fleet.order().begins_with("L: its arms"), "nothing touched: %s" % fleet.order())
	var inside: Transform3D = fleet.eye()
	var eye_m: Vector3 = fleet.global_transform.affine_inverse()*inside.origin
	var high := (eye_m - (fleet.mine()["hall_floor_m"] as Vector3)).dot(up)
	check(high > 1.0 and high < 59.0, "the eye is in the hall too, %.0f m above its floor" % high)
	var had := float(fleet.mine()["gas_kg"])
	press(KEY_L)
	step(60)
	check(flight.craft_view() and fleet.wheel["held"] and fleet.ships[0].arms != null and fleet.ships[0].reach == 1.0, "the arms have it")
	check(float(fleet.mine()["gas_kg"]) > had and fleet.speed() == 0.0, "and the tanks fill")
	check(int(eye.achievement_show.Achievements.read(eye)["great-hall"]["n"]) == 1, "it is won")
	var there: Vector3 = fleet.mine()["position_m"]
	press(KEY_W)
	step(20)
	press(KEY_W, false)
	check(not fleet.wheel["held"] and fleet.speed() > 0.2 and (fleet.mine()["position_m"] as Vector3).distance_to(there) > 0.05, "W, and they open")
	press(KEY_SPACE)
	step(200)
	press(KEY_SPACE, false)
	press(KEY_L)
	step(10)
	press(KEY_L)
	step(10)
	check(not flight.craft_view() and sim.get_own_ships()[0].has("hall") and fleet.ships[0].arms != null, "L twice: it stays in the arms, and the player leaves")
	check(fleet.about(sim.get_own_ships()[0]).contains("in a hall of Long Morning"), fleet.about(sim.get_own_ships()[0]))
	var kept: String = sim.save_json()
	check(kept.contains("\"landed\"") and sim.load_json(kept) and sim.save_json() == kept and sim.get_own_ships()[0].has("hall"), "a save keeps it there")
	check(flight.take_craft(0) == "", "and it can be flown again from there")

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
	check(far < heart and far > heart - 840.0, "%.0f m from the hull, %.0f m from the heart" % [far, heart])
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
	halls(kept)
	eye.queue_free()
	await process_frame
	print("GREAT_VISIT_%s checks=%d failures=%d" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
