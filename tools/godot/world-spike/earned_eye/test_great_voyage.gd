extends "res://earned_eye/test_great_visit.gd"
## Travelling aboard a great ship (docs/GREAT_SHIPS_MK1.md): with a ship in its halls the player goes
## to another world and back. It takes none of their gas, and there is a lander for each ship.
## With --keep, the game is also written down at a few stages, for pictures.

func info() -> Dictionary:
	return eye.sim.get_new_worlds()

func keep(where: String) -> void:
	if OS.get_cmdline_user_args().has("--keep"):
		FileAccess.open("user://voyage-%s.json" % where, FileAccess.WRITE).store_string(eye.sim.save_json())

## The dot that is at another place in the second picture.
func find_world() -> void:
	var plates: Array = eye.sim.get_sky_plates()
	var before := int(info()["found"])
	var a: PackedFloat32Array = plates[0]
	for i in range(0, a.size(), 4):
		if eye.sim.mark_sky(Vector2(a[i], a[i + 1])):
			break
	check(int(info()["found"]) == before + 1, "a world is found")

## The small ship into the middle of the nearest hall, at rest.
func into_hall(json: String) -> String:
	var d: Dictionary = eye.sim.get_own_ships()[0]
	var at: Vector3 = (d["hall_floor_m"] as Vector3) + (d["hall_up"] as Vector3)*25.0
	var from := json.find("\"position_m\"", json.find("\"outside\"", json.find("\"ships\"", json.find("\"yard\""))))
	var open := json.find("[", from)
	return json.substr(0, open) + JSON.stringify([at.x, at.y, at.z], "", true, true) + json.substr(json.find("]", open) + 1)

func craft() -> Dictionary:
	return eye.sim.get_own_ships()[0]

## Steers the small ship toward a point, at no more than this speed, until it is near it.
func go(to: Vector3, mps: float, near: float) -> bool:
	for i in range(4000):
		var d := craft()
		var off := to - (d["position_m"] as Vector3)
		if off.length() < near:
			return true
		var want := off.normalized()*minf(mps, 0.12*off.length() + 0.4)
		var push := (Basis(d["attitude"] as Quaternion).inverse()*(want - (d["velocity_mps"] as Vector3))*2.0).limit_length(1.0)
		if not eye.sim.steer_own_ship(push, Vector3.ZERO, false):
			return false
		eye.sim.advance_ticks(100_000)
	return false

## In steps round the great ship, clear of its hull, to the side where a place on the world is, or to this point.
func round_to(k: int, to := Vector3.ZERO) -> bool:
	var view = eye.new_view
	var heart: Vector3 = (view.info["carrier"]["berth"] as Transform3D).origin
	for i in range(14):
		step(1)
		var fleet: Node3D = view.flight.fleet
		var goal := to - heart
		if k >= 0:
			goal = fleet.global_basis.orthonormalized().inverse()*(view.globe.place_of(view.sky, k) - fleet.ships[0].body.global_position)
			if eye.sim.look_from_own_ship(k, goal):
				eye.sim.look_from_own_ship(-1, goal)          # only asked: the nose is not on it yet
				eye.sim.steer_own_ship(Vector3.ZERO, Vector3.ZERO, true)
				eye.sim.advance_ticks(25_000_000)
				step(1)
				return float(view.world["sites"][k]["scanned"]) == 0.0
		var now := (craft()["position_m"] as Vector3) - heart
		var turn := now.normalized().angle_to(goal.normalized())
		if k < 0 and turn < 0.05:
			return go(to, 14.0, 8.0)
		var axis := now.cross(goal).normalized()
		if not go(heart + now.normalized().rotated(axis, minf(turn, 0.45))*1000.0, 22.0, 30.0):
			return false
	return false

## Out of the hall with the world below, a look at a place, and back in again.
func fly_out() -> void:
	var sim = eye.sim
	var view = eye.new_view
	check(craft()["along"] and craft()["blocker"] == "", "it can be flown there: " + String(craft()["blocker"]))
	check(view.key_list().any(func(k): return k[0] == "E") and view.guide.next()[1].contains("or E to fly"), "and that is offered: " + view.guide.next()[1])
	var home: Vector3 = craft()["position_m"]
	var stays: Vector3 = (sim.get_own_ships()[1]["position_m"] if sim.get_own_ships().size() > 1 else Vector3.ZERO)
	press(KEY_E)
	step(3)
	check(view.flight.on() and view.flight.fleet.flying() and view.phase().begins_with("FLYING"), "the player flies it: " + view.phase())
	var middle: Vector2 = Vector2(view.view.size)*0.5
	check(view.camera.unproject_position(view.flight.fleet.ships[0].body.global_position).distance_to(middle) < 0.3*middle.y, "and sees it from behind")
	var spoken := String(view.prompt())
	check(not spoken.contains("dock") and not spoken.contains("rock"), "nothing of home is spoken of: " + spoken)
	check(not sim.start_trial(true), "there are no hoops out there")
	check(String(sim.get_new_world(int(info()["at"]))["blocker"]).contains("hall first"), "the great ship does not leave without it")
	var d := craft()
	var through: Vector3 = d["hall_through"]
	check(go((d["hall_floor_m"] as Vector3) + (d["hall_up"] as Vector3)*25.0 + through*400.0, 12.0, 8.0), "out between the lights: %s" % craft()["great_m"])
	check(not craft().has("hall") and craft()["great"] == "Long Morning", "it is outside")
	step(2)
	check(view.flight.next()[1].contains("place"), view.flight.next()[1])
	keep("flight")
	# A save in the middle of it: nobody is at the controls, and the tug of the great ship goes after it.
	var out: String = sim.save_json()
	check(out.contains("\"from_m\"") and sim.load_json(out) and sim.save_json() == out, "a save keeps a ship that is out")
	check(not sim.load_json(out.replace("\"away\":", "\"awry\":")), "without a great ship there it cannot be out")
	check(read(out) and not view.flight.on(), "loaded, the player is at the window")
	check(craft()["towed"] and not craft()["blocker"].is_empty(), "the tug has it: " + String(craft()["blocker"]))
	for i in range(60):
		sim.advance_ticks(1_000_000)
	check((craft()["position_m"] as Vector3).distance_to(home) < 0.01 and not craft()["out"] and craft()["blocker"] == "", "and brings it into its hall")
	# A look at a place: the nose is turned to it, as a player would.
	step(1)
	press(KEY_E)
	step(2)
	check(go((d["hall_floor_m"] as Vector3) + (d["hall_up"] as Vector3)*25.0 + through*400.0, 12.0, 8.0), "out again")
	sim.steer_own_ship(Vector3.ZERO, Vector3.ZERO, true)
	sim.advance_ticks(20_000_000)
	step(2)
	check(not sim.look_from_own_ship(0, (view.info["carrier"]["berth"] as Transform3D).origin - (craft()["position_m"] as Vector3)), "nothing is seen through the heart of the great ship")
	var near := range(3).filter(func(k): return view.flight._faces(k) and float(view.world["sites"][k]["scanned"]) < 1.0)
	check(not near.is_empty(), "a place is on this side")
	if not near.is_empty():
		var k: int = near[0]
		check(round_to(k), "round the great ship, to where place %d can be seen" % (k + 1))
		var was := 0.0
		for i in range(2400):
			var body: Node3D = view.flight.fleet.ships[0].body
			var to: Vector3 = body.global_basis.orthonormalized().inverse()*(view.globe.place_of(view.sky, k) - body.global_position).normalized()
			# Ahead is -z, right is x, up is y: the pointer goes where the place is.
			view.flight.aim = Vector2(to.x, -to.y).normalized()*minf(1.0, 0.12 + 1.2*Vector2(to.x, to.y).length()) if Vector2(to.x, to.y).length() > 0.02 or to.z > 0.0 else null
			step(1)
			if view.flight.place == k and was == 0.0:
				was = float(view.world["sites"][k]["scanned"])
				keep("look")
			if float(view.world["sites"][k]["scanned"]) >= 1.0:
				break
		view.flight.aim = null
		check(float(view.world["sites"][k]["scanned"]) >= 1.0, "place %d is seen from above: %s" % [k + 1, view.world["sites"][k]["scanned"]])
		check(view.over.card_head.text.contains("SEEN FROM ABOVE") or not view.over.cards.is_empty(), "and a card says what is there: " + view.over.card_head.text)
	# Back in by hand, and the arms.
	check(round_to(-1, (d["hall_floor_m"] as Vector3) + through*700.0), "round it again")
	check(go((d["hall_floor_m"] as Vector3) + (d["hall_up"] as Vector3)*25.0 + through*120.0, 12.0, 6.0) and go((d["hall_floor_m"] as Vector3) + (d["hall_up"] as Vector3)*25.0, 4.0, 2.0), "back into the hall")
	sim.steer_own_ship(Vector3.ZERO, Vector3.ZERO, true)
	sim.advance_ticks(8_000_000)
	step(2)
	press(KEY_L)
	step(4)
	check(view.flight.wheel["held"], "the arms take hold: " + view.flight.fleet.order())
	press(KEY_L)
	step(4)
	check(not view.flight.on() and not craft()["out"] and view.choosing(), "back at the window")
	if sim.get_own_ships().size() > 1:
		check((sim.get_own_ships()[1]["position_m"] as Vector3) == stays, "those at home were left alone")

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	check(read(FileAccess.get_file_as_string("res://earned_eye/visit_save.json")), "the save loads")
	var sim = eye.sim
	var flight = eye.free_flight
	var view = eye.new_world_view if "new_world_view" in eye else eye.new_view
	step(14)
	check(sim.open_sky(), "the sky can be searched: " + String(info()["blocker"]))
	while int(info()["found"]) < 2:
		find_world()
	var aboard := func(i: int) -> Dictionary: return sim.get_new_world(i)["great"][0]
	check(aboard.call(0)["name"] == "Long Morning" and String(aboard.call(0)["blocker"]).begins_with("Set a ship"), "first one of your ships has to stand in it: " + String(aboard.call(0)["blocker"]))
	check(not sim.cross_to_new_world(0, 0) and not sim.cross_to_new_world(0, 1) and not sim.cross_to_new_world(0, 63), "and until then it goes nowhere")
	check(read(into_hall(sim.save_json())), "a small ship is put into a hall")
	step(14)
	check(flight.take_craft(0) == "", "it answers there")
	step(2)
	press(KEY_L)
	step(60)
	check(flight.fleet.wheel["held"] and flight.fleet.said.contains("other worlds"), "the arms have it: " + flight.fleet.said)
	press(KEY_L)
	step(4)
	# The chart offers both ways.
	eye.new_world_desk.open()
	step(1)
	var buttons: Array = eye.new_world_desk.list.find_children("*", "Button", true, false).filter(func(b): return b.text == "Aboard Long Morning")
	check(buttons.size() == 2, "the chart offers it for each world")
	var tank := float(info()["gas_kg"])
	var iron := float(info()["iron_kg"])
	var offer: Dictionary = aboard.call(0)
	check(offer["blocker"] == "" and int(offer["ships"]) == 1 and int(offer["landers"]) == 2, "nothing stands in the way: %s" % offer)
	check(absf(float(offer["way_s"]) - 1.5*float(sim.get_new_world(0)["way_s"])) < 1e-6, "with two engines it takes half as long again")
	var helps := float(eye.great_desk.great()["study_gain"])
	keep("before")
	buttons[0].pressed.emit()
	check(String(info()["stage"]) == "out" and info()["carrier"]["name"] == "Long Morning" and not eye.new_world_desk.visible, "it sets out")
	step(6)
	check(float(info()["gas_kg"]) == tank and int(info()["aboard"]) == 2 and iron - float(info()["iron_kg"]) > 350.0, "no gas is used, and there are two landers: %s" % [[tank, info()["gas_kg"], info()["aboard"], iron, info()["iron_kg"]]])
	check(view.busy() and view.globe.ship.visible and view.phase().begins_with("ABOARD LONG MORNING // ON THE WAY"), view.phase())
	check(helps > 0.0 and float(eye.great_desk.great()["study_gain"]) == 0.0, "while it is away nobody at home walks in its gardens")
	check(not sim.take_own_ship(0) if sim.has_method("take_own_ship") else true, "the ship in its hall cannot be flown now")
	var on_way: String = sim.save_json()
	check(on_way.contains("\"away\"") and sim.load_json(on_way) and sim.save_json() == on_way, "a save on the way keeps it: " + String(sim.get_last_error() if sim.has_method("get_last_error") else ""))
	check(not sim.load_json(on_way.replace("\"landed\":", "\"lended\":")), "a ship nobody set foot in carries nobody")
	check(read(on_way), "and it goes on")
	keep("out")
	var all := float(sim.get_new_world(0)["way_s"])
	while float(info()["left_s"]) > 0.50*all:
		sim.advance_ticks(5_000_000)
	step(2)
	check(absf(view.globe.ship.turned - 0.5) < 0.3 and view.guide.line().contains("turns round"), "half way it turns round: " + view.guide.line())
	keep("turn")
	while not info()["there"]:
		sim.advance_ticks(10_000_000)
	for i in range(20):
		step(1)
	check(view.globe.ship.visible and view.globe.ship.turned == 0.0 and view.phase().begins_with("ABOARD LONG MORNING // HIGH ORBIT"), view.phase())
	var won: Dictionary = eye.achievement_show.Achievements.read(eye)["great-voyage"]
	check(int(won["n"]) == 1 and won["title"] == "A voyage aboard Long Morning", "that is won")
	check(view.guide.next()[0].contains("2 landers"), view.guide.next()[0])
	keep("there")
	fly_out()
	var stood: Vector3 = craft()["position_m"]
	# Two landers, two places.
	for k in range(2):
		check(sim.go_to_new_site(k), "a lander for place %d" % (k + 1))
		while not info()["down"]:
			sim.advance_ticks(5_000_000)
		check(sim.leave_new_site(), "back up")
	check(int(info()["aboard"]) == 0, "both are down")
	step(4)
	check(float(info()["gas_kg"]) <= tank, "what the small ship took came out of the probe's tank")
	tank = float(info()["gas_kg"])
	view._home_key()
	check(view.said.begins_with("Long Morning is ready"), view.said)
	view._home_key()
	check(String(info()["stage"]) == "back" and float(info()["gas_kg"]) == tank, "and home, still on its own gas")
	while not info()["home"]:
		sim.advance_ticks(10_000_000)
	step(14)
	check(not info().has("carrier") and float(eye.great_desk.great()["study_gain"]) == helps, "home, and it helps as before")
	check((sim.get_own_ships()[0]["position_m"] as Vector3).distance_to(stood) < 0.01 and sim.get_own_ships()[0].has("hall"), "the small ship stands where it stood")
	check(flight.take_craft(0) == "", "and can be flown")
	check(String(sim.get_new_world(0)["great"][0]["blocker"]) == "" or String(sim.get_new_world(0)["great"][0]["blocker"]).contains("iron"), "another voyage: " + String(sim.get_new_world(0)["great"][0]["blocker"]))
	var kept: String = sim.save_json()
	check(kept.contains("\"sailed\"") and not kept.contains("\"away\"") and sim.load_json(kept) and sim.save_json() == kept, "a save remembers the voyage")
	eye.queue_free()
	await process_frame
	print("GREAT_VOYAGE_%s checks=%d failures=%d" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
