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
	var craft: Vector3 = sim.get_own_ships()[0]["position_m"]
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
	# Two landers, two places.
	for k in range(2):
		check(sim.go_to_new_site(k), "a lander for place %d" % (k + 1))
		while not info()["down"]:
			sim.advance_ticks(5_000_000)
		check(sim.leave_new_site(), "back up")
	check(int(info()["aboard"]) == 0, "both are down")
	step(4)
	view._home_key()
	check(view.said.begins_with("Long Morning is ready"), view.said)
	view._home_key()
	check(String(info()["stage"]) == "back" and float(info()["gas_kg"]) == tank, "and home, still on its own gas")
	while not info()["home"]:
		sim.advance_ticks(10_000_000)
	step(14)
	check(not info().has("carrier") and float(eye.great_desk.great()["study_gain"]) == helps, "home, and it helps as before")
	check((sim.get_own_ships()[0]["position_m"] as Vector3).distance_to(craft) < 0.01 and sim.get_own_ships()[0].has("hall"), "the small ship stands where it stood")
	check(flight.take_craft(0) == "", "and can be flown")
	check(String(sim.get_new_world(0)["great"][0]["blocker"]) == "" or String(sim.get_new_world(0)["great"][0]["blocker"]).contains("iron"), "another voyage: " + String(sim.get_new_world(0)["great"][0]["blocker"]))
	var kept: String = sim.save_json()
	check(kept.contains("\"sailed\"") and not kept.contains("\"away\"") and sim.load_json(kept) and sim.save_json() == kept, "a save remembers the voyage")
	eye.queue_free()
	await process_frame
	print("GREAT_VOYAGE_%s checks=%d failures=%d" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
