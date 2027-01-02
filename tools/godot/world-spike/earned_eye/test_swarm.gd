extends SceneTree
## Swarm Mk I in the game (docs/SWARM_MK1.md): drawn and made at the desks, carried to a new world,
## let go into a ring; the map fills, places are told, and the swarm comes home. Starts from the
## yard of a late game. With --keep, the game is also written down at every stage, for pictures.
const Scene = preload("res://earned_eye/awakening.tscn")
var checks := 0
var failures := 0
var eye: Node
var sim: Object
var view: Node

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("SWARM_TEST_FAIL ", what)

func press(code: int, down := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	eye._unhandled_key_input(event)

func wait(n: int, frame := 0.1) -> void:
	for i in range(n):
		eye.step(frame)
		eye.sync_hull()

func again(where: String) -> void:
	var json: String = sim.save_json()
	check(sim.load_json(json) and sim.save_json() == json, "the game saves and loads " + where)
	if "--keep" in OS.get_cmdline_user_args():
		FileAccess.open("user://swarm-%s.json" % where.replace(" ", "-"), FileAccess.WRITE).store_string(json)

func until(done: Callable, most: int, what: String) -> void:
	var n := 0
	while not done.call() and n < most:
		wait(1)
		n += 1
	check(done.call(), "%s (%d pictures)" % [what, n])

func moved(desk: Node) -> Vector2:
	var lone := []
	for pair in [[desk.plates[0], desk.plates[1]], [desk.plates[1], desk.plates[0]]]:
		for i in range(0, pair[0].size(), 4):
			if desk._near(pair[1], Vector2(pair[0][i], pair[0][i + 1]), 0.004) < 0:
				lone.append(Vector3(pair[0][i], pair[0][i + 1], pair[0][i + 2]))
	var best := Vector2.ZERO
	var least := 1.0e9
	for p in lone:
		for q in lone:
			var d := Vector2(p.x - q.x, p.y - q.y).length()
			if p != q and absf(p.z - q.z) < 0.01 and d < least:
				least = d
				best = Vector2(p.x, p.y)
	return best

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	sim = eye.sim
	view = eye.new_view
	check(sim.load_json(FileAccess.get_file_as_string("res://earned_eye/yard_late_save.json")), "the save of a late yard loads")
	eye.departure_view.resumed = true
	eye.route_optical_power(true)
	eye.terminal.menu.hide()
	wait(3)
	await drawn()
	made()
	flown()
	home()
	print("SWARM_TEST_", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)

func drawn() -> void:
	var desk: Node = eye.design_desk
	eye.open_yard()
	desk.open()
	await process_frame
	desk.begin_from(range(desk.sources.size()).filter(func(i): return desk.sources[i]["drawing"]["name"] == "Mite")[0])
	check(desk.swarm_button.visible and desk.swarm_button.disabled, "a drawing so small can be a swarm, once it is kept")
	desk.keep()
	check(desk.swarm_button.text == "A swarm of 24" and not desk.swarm_button.disabled, "the rack holds 24 of them: " + desk.swarm_button.text + " " + desk.swarm_button.tooltip_text)
	await process_frame
	check(desk.swarm_button.get_global_rect().end.y < 720.0 and desk.swarm_button.get_global_rect().end.x <= 1280.0, "the button is on the screen: %s" % desk.swarm_button.get_global_rect())
	desk.swarm_button.pressed.emit()
	check(not desk.visible and sim.get_swarm().get("count", 0) == 24, "the helpers begin with it")
	check(sim.get_swarm_blocker("Mite").begins_with("You have a swarm") and not sim.begin_swarm("Mite", 3), "one swarm at a time")

func made() -> void:
	var s: Dictionary = sim.get_swarm()
	check(float(s["iron_kg"]) > 30.0 and not s["ready"], "it takes metal and time")
	sim.keep_station(true)
	var half := false
	for i in range(4000):
		sim.advance_ticks(10_000_000)
		s = sim.get_swarm()
		if not half and float(s["share"]) > 0.4:
			half = true
			eye.sync_hull()
			wait(2)
			var rack: Node = eye.free_flight.shipyard.rack
			check(rack != null and rack.many[0].multimesh.visible_instance_count == floori(24.0*float(sim.get_swarm()["share"])), "the finished ones hang in the rack")
			# The heavy ship may have had its first burn meanwhile, and that comes first.
			if eye.free_flight.shipyard.look != 4:
				check(eye.free_flight.shipyard.burn > 0.0, "only a first burn takes the eye off them")
				eye.free_flight.next_yard_look()
				while eye.free_flight.shipyard.look != 4 and eye.free_flight.shipyard.look != 0:
					eye.free_flight.next_yard_look()
			check(eye.free_flight.shipyard.look == 4 and "SWARM OF 24" in eye.free_flight.yard_title(), "and the eye in the yard looks at them: " + eye.free_flight.yard_title())
			eye.yard_desk.refresh()
			check(eye.yard_desk.swarm_row.visible and "%" in eye.yard_desk.swarm_line.text, "the desk says how far it is")
			check(eye.yard_desk.box.get_combined_minimum_size().y <= 720.0, "and still fits the screen: %.0f" % eye.yard_desk.box.get_combined_minimum_size().y)
			again("half made")
		if s["ready"] and float(s["gas"]) >= 1.0:
			break
	check(half and s["ready"] and float(s["gas"]) >= 1.0, "they are made, and the dock fills their tanks: %s" % [s["waits_for"]])
	eye.yard_desk.close()

func flown() -> void:
	var desk: Node = eye.new_world_desk
	# One that an eye can look down on; the haze of others hides the ground.
	for k in range(6):
		desk.open_search()
		check(desk.mark(moved(desk)), "a world is found")
		if not sim.get_new_world(k)["kind"] in ["haze", "salt"]:
			break
	desk.close()
	var at := int(sim.get_new_worlds()["found"]) - 1
	for i in range(3000):
		if String(sim.get_new_world(at)["blocker"]) == "":
			break
		sim.advance_ticks(20_000_000)
	sim.keep_station(false)
	check(sim.cross_to_new_world(at), "the ship goes there: " + String(sim.get_new_world(at)["blocker"]))
	wait(3)
	check(sim.get_swarm()["stage"] == "aboard", "and takes the swarm along")
	check(not sim.melt_swarm(), "nobody melts it down on the way")
	again("on the way")
	eye.departure_view.resumed = true
	press(KEY_T)
	until(func(): return sim.get_new_worlds()["there"], 1500, "the way over")
	wait(5)
	check(view.choosing() and not view.swarm.is_empty(), "in orbit, with the swarm in the rack")
	check("swarm" in view.guide.next()[0] and "F" in view.guide.next()[1], "the card says what it is for: %s" % [view.guide.next()])
	check(view.key_list().any(func(k): return k[0] == "F"), "and the keys are listed")
	var was: float = view.ring
	press(KEY_D)
	wait(5)
	press(KEY_D, false)
	check(view.ring > was + 5.0, "D leans the ring: %.0f" % view.ring)
	view.ring = 90.0
	wait(1)
	if float(view.swarm["reach_deg"]) < 89.0:
		press(KEY_F)
		check(sim.get_swarm()["stage"] == "aboard" and "tanks" in view.said, "a ring beyond their tanks is refused: " + view.said)
	view.ring = minf(70.0, floorf(float(view.swarm["reach_deg"])) - 1.0)
	wait(1)
	press(KEY_F)
	wait(20)
	check(sim.get_swarm()["stage"] == "out" and sim.get_swarm_spots().size() == 24, "F lets them go")
	check(view.globe.ring.visible and view.globe.ring.points.visible_instance_count == 24, "each of them is a light round the world")
	# The lights are where the simulation has them.
	wait(200)
	var spots: PackedVector2Array = sim.get_swarm_spots()
	var off := 0.0
	for k in range(24):
		var a: float = TAU*(float(view.swarm["age_s"])/float(view.swarm["round_s"]) + k/24.0)
		off = maxf(off, (view.globe.ring.on_ring(deg_to_rad(float(view.swarm["tilt_deg"])), float(view.swarm["node"]), a, 1.0) - view.globe.spot(spots[k].x, spots[k].y)).length())
	check(off < 0.01, "and where the simulation has it: %.4f" % off)
	check(float(view.world["charted"]) > 0.0 and view.globe.chart.begins_with("%s/0." % view.world["address"]), "the map begins")
	again("in the ring")
	eye.departure_view.resumed = true
	wait(3)
	check(not sim.cross_to_new_world(at) and sim.get_new_world(at)["blocker"] == "Call the swarm back first", "the ship does not leave without them")
	var stops := []
	for i in range(12):
		if view.choosing() and not view.fast:
			press(KEY_T)
		until(func(): return not view.fast, 4000, "time stops by itself when there is news")
		stops.append(view.said)
		if view.worn() or float(view.swarm["charted"]) >= 0.6 and view.world["sites"].all(func(q): return float(q["scanned"]) >= 1.0):
			break
	print("stops: ", stops, " charted ", view.world["charted"])
	check(stops.any(func(t): return "wholly seen" in t), "a place that is wholly seen is told")
	var k: int = range(3).filter(func(i): return float(view.world["sites"][i]["scanned"]) >= 1.0)[0]
	check("Worth a visit" in view.finds(k) and sim.get_growth(at, k).has("finds"), "and what stands out there: %s %s" % [view.finds(k), view.good(k)])
	check(not view.over.cards.is_empty() or view.over.card_box.visible, "on a card")
	check(float(view.world["charted"]) > 0.4, "most of the map is there: %.2f" % float(view.world["charted"]))
	again("with a map")

func home() -> void:
	eye.departure_view.resumed = true
	wait(2)
	press(KEY_R)
	wait(2)
	check(sim.get_swarm()["stage"] == "back" and "back" in view.guide.next()[0], "R calls them back")
	press(KEY_T)
	until(func(): return sim.get_swarm()["stage"] == "aboard", 1200, "they come back on board")
	wait(2)
	check(not view.fast, "and time stops")
	check(float(view.world["charted"]) > 0.4, "the map stays")
	var at := int(sim.get_new_worlds()["at"])
	check(sim.cross_to_new_world(at), "then the ship can leave: " + String(sim.get_new_world(at)["blocker"]))
	wait(2)
	press(KEY_T)
	until(func(): return sim.get_new_worlds()["home"], 1500, "the way home")
	check(sim.get_swarm()["stage"] == "dock", "the swarm is back in its rack")
	var iron := float(sim.get_dock()["iron_kg"])
	eye.sync_hull()
	wait(2)
	eye.yard_desk.melt_swarm()
	check(not sim.get_swarm().is_empty(), "melting it down is asked twice")
	eye.yard_desk.melt_swarm()
	check(sim.get_swarm().is_empty() and float(sim.get_dock()["iron_kg"]) >= iron, "and the dock keeps what fits")
	again("without a swarm")
