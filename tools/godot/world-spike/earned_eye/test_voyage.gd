extends SceneTree
## Voyage Mk I in the game (docs/VOYAGE_MK1.md): after the first child has gone, the card alone
## leads to another place, to its ground, to its metal, and home to the dock with it.
const Scene = preload("res://earned_eye/awakening.tscn")
const DockWorks = preload("res://earned_eye/dock_works.gd")
var checks := 0
var failures := 0
var eye: Node
func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("VOYAGE_FAIL ", label)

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

func until(order: Callable, what: String) -> void:
	for i in range(6000):
		if order.call():
			return
		eye.sim.advance_ticks(20000000)
	check(false, "never happened: " + what)

## The engine mended, the child gone, the tanks full: what the earlier tests lead to.
func grown_up(sim: Object) -> void:
	sim.keep_station(true)
	until(func(): return sim.make_at_dock("freighter"), "a freighter")
	until(func(): return sim.order_freight(0, 3), "its order")
	until(func(): return sim.make_at_dock("engine"), "the metal for the engine")
	until(func(): return sim.get_works()["engine"], "the engine")
	sim.design_successor("engine", "look", "Ada")
	until(func(): return sim.get_successor()["whole"], "the child")
	until(func(): return sim.wake_successor(), "its waking")
	sim.release_successor()
	until(func(): return float(sim.get_successor()["gone_s"]) > 200.0, "its leaving")
	sim.order_freight(0, -1)
	until(func(): return float(sim.get_dock()["store_gas_kg"]) > 380.0, "a full store of gas")
	sim.keep_station(false)

## The picture is the ground the hull meets: every corner of the mesh lies on native's surface.
func same_ground(place: int) -> void:
	var node: Node3D = DockWorks.ground(eye.sim, eye.free_flight.rock, place, DockWorks.LOOKS.keys()[place])
	var worst := 0.0
	var ways := PackedVector3Array()
	var far := PackedFloat32Array()
	for lump in node.get_children():
		var body: MeshInstance3D = lump.get_child(0)
		var on: Transform3D = lump.transform*body.transform
		var corners: PackedVector3Array = body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in range(0, corners.size(), 97):
			ways.append((on*corners[i]).normalized())
			far.append((on*corners[i]).length())
	var truth: PackedFloat32Array = eye.sim.get_place_surface(place, ways)
	for i in range(ways.size()):
		# A corner may lie inside the other lump, never outside both.
		worst = maxf(worst, far[i] - truth[i])
	check(worst < 0.15 and ways.size() > 300, "%s: the picture stands %.2f m out of the ground" % [DockWorks.LOOKS.keys()[place], worst])
	node.free()

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	var sim = eye.sim
	check(sim.load_json(FileAccess.get_file_as_string("res://earned_eye/freight_save.json")), "the game saved with a full chart loads")
	check(sim.get_voyage().is_empty(), "without the engine there is nowhere to go")
	eye.departure_view.resumed = true
	eye.route_optical_power(true)
	eye.terminal.menu.hide()
	wait(0.5)
	press(KEY_J)
	check(not eye.voyage_desk.visible and "main engine" in eye.last_command, "and J says why: " + eye.last_command)
	grown_up(sim)
	for key in ["shown_lit", "shown_awake", "shown_gone"]:
		eye.departure_view.set(key, true)
	wait(3.0)
	read_letters()
	var flight = eye.free_flight
	for place in range(4):
		same_ground(place)
	check("press J" in next(), "the card says that you can go yourself: " + eye.terminal.guidance.text)
	eye.terminal.menu.hide()
	var desk = eye.voyage_desk
	press(KEY_J)
	check(desk.visible and not desk.rows[0]["box"].visible and desk.rows[4]["box"].visible, "J opens the list, without the place you are at")
	check("there and back" in desk.rows[4]["cost"].text and "71% iron" in desk.rows[4]["about"].text, "it says what is there and what it takes: " + desk.rows[4]["cost"].text)
	desk.close()
	check(not sim.get_voyage()["plotted"], "leaving it changes nothing")
	press(KEY_J)
	desk.rows[1]["go"].pressed.emit()
	check(flight.voyage.size() > 0 and sim.get_voyage()["plotted"] and int(sim.get_voyage()["to"]) == 0, "one press draws the road")
	wait(0.2)
	check(not "press G" in next() and "road" in eye.terminal.guidance.text, "the card is about the road now: " + eye.terminal.guidance.text)
	eye.terminal.menu.hide()
	press(KEY_J)
	desk.forget_button.pressed.emit()
	wait(0.2)
	check(not sim.get_voyage()["plotted"] and flight.at_rock(), "a road can be forgotten")
	var goal := 3 if not "--place" in " ".join(OS.get_cmdline_user_args()) else int(" ".join(OS.get_cmdline_user_args()).get_slice("--place=", 1))
	var out := go(goal)
	check(int(sim.get_voyage()["at"]) == goal and bool(sim.get_flight()["rock_found"]), "the card leads to the ground there: %s, then %s" % [out, next()])
	check(not flight.dock.visible and not flight.rock.visible and flight.ground.visible and not flight.rock_view(), "the dock is not there, and the other ground is")
	check(is_instance_valid(flight.child) and not flight.child.visible, "nor is the child")
	press(KEY_G)
	check("far from here" in eye.last_command, "the dock cannot be used from there: " + eye.last_command)
	var there: String = sim.save_json()
	check(sim.load_json(there) and sim.save_json() == there, "the game saves and loads there")
	eye.departure_view.resumed = true
	wait(1.0)
	var mined := as_told(func(): return float(sim.get_voyage()["places"][goal + 1]["dug_kg"]) > 0.0 and "press J" in eye.terminal.guidance.text)
	check(float(sim.get_voyage()["places"][goal + 1]["dug_kg"]) >= 100.0, "the hauler digs there: " + mined)
	var heavy := float(sim.get_works()["heavy_kg"])
	var back := go(-1)
	check(bool(sim.get_voyage()["home"]) and flight.arrived(), "and home again: %s, then %s" % [back, next()])
	wait(3.0)
	check(mined.count("H") <= 2, "H is asked for once, and once to come home: " + mined)
	check(goal != 3 or float(sim.get_works()["heavy_kg"]) > heavy + 5.0, "the dock has the metal you dug: %.1f kg, before %.1f" % [float(sim.get_works()["heavy_kg"]), heavy])
	check(flight.dock.visible and flight.rock.visible and (flight.ground == null or not flight.ground.visible), "the dock stands where it stood")
	read_letters()
	check("Ada" in next() and not "as far as the story goes" in eye.terminal.guidance.text, "the card goes on with the child that left: " + eye.terminal.guidance.text)
	print("VOYAGE_DONE %d checks, %d failures; out %s, there %s, back %s; gas left %.0f kg" % [checks, failures, out, mined, back, float(eye.flying_free["gas_kg"])])
	eye.queue_free()
	await process_frame
	quit(1 if failures > 0 else 0)

## Whatever the child wrote in the meantime (test_family.gd is about that).
func read_letters() -> void:
	for i in range(20):
		if not "press I" in next():
			break
		eye.terminal.menu.hide()
		press(KEY_I)
		while eye.family_desk.next_button.visible:
			eye.family_desk.next_button.pressed.emit()
		if eye.family_desk.through.visible:
			eye.family_desk.through.pressed.emit()
		eye.family_desk.close()
		wait(0.2)

## Picks a place and does what the card says until the ship is still beside its ground.
func go(goal: int) -> String:
	eye.terminal.menu.hide()
	press(KEY_J)
	var row: Dictionary = eye.voyage_desk.rows[goal + 1]
	check(eye.voyage_desk.visible and not row["go"].disabled, "it can be chosen: " + row["cost"].text)
	row["go"].pressed.emit()
	wait(0.2)
	return as_told(func(): return int(eye.sim.get_voyage()["at"]) == goal and not eye.sim.get_voyage()["under_way"] and eye.free_flight.at_rock() and eye.free_flight.gap() < 20.0)

var words := RegEx.create_from_string("press (H|G|T|J)\\b|[Hh]old (W|A|D|Z|C|R|F|Space|the up arrow|the down arrow)")
var codes := {"H":KEY_H, "G":KEY_G, "T":KEY_T, "J":KEY_J, "W":KEY_W, "A":KEY_A, "D":KEY_D, "Z":KEY_Z, "C":KEY_C, "R":KEY_R, "F":KEY_F, "Space":KEY_SPACE, "the up arrow":KEY_UP, "the down arrow":KEY_DOWN}
func as_told(done: Callable) -> String:
	var pressed := ""
	var clock := 0.0
	var hits := 0.0
	while clock < 1500.0:
		var text := next()
		eye.terminal.menu.hide()
		if done.call():
			break
		var told := words.search(text)
		if "--talk" in OS.get_cmdline_user_args() and (int(clock) % 10 == 0 or told != null and told.get_string(1) != ""):
			print("%.0f  %s | %s" % [clock, text.get_slice("NOW: ", 1), eye.free_flight.prompt()])
		hits = maxf(hits, float(eye.flying_free["bump_mps"]))
		if told == null:
			wait(1.0)
			clock += 1.0
			continue
		if told.get_string(2) != "":
			press(codes[told.get_string(2)])
			wait(0.3)
			press(codes[told.get_string(2)], false)
			clock += 0.3
			continue
		if told.get_string(1) == "J":
			pressed += "J"
			break
		pressed += told.get_string(1)
		press(codes[told.get_string(1)])
		wait(0.3)
		clock += 0.3
		for i in range(6000):
			if not eye.time_lapse.active:
				break
			eye.step(0.1)
			if i % 20 == 0:
				eye.sync_hull()
	check(hits < 0.6, "it never strikes anything hard: %.2f m/s" % hits)
	return "%s in %.0f s" % [pressed, clock]
