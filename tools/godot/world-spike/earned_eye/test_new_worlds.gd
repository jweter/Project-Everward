extends SceneTree
## New Worlds Mk I in the game (docs/NEW_WORLDS_MK1.md): the card leads to the sky; a world is found
## by the dot that moves; the ship goes there, the lander goes down, and a rover driven the way the
## guide says finds all there is; and nothing is lost by a save in the middle of any of it.
## With --keep, the game is also written down at every stage, for pictures.
const Scene = preload("res://earned_eye/awakening.tscn")
var checks := 0
var failures := 0
var eye: Node
var view: Node
var desk: Node
var clock := 0.0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("NEW_WORLDS_FAIL ", label)

func press(code: int, down := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	eye._unhandled_key_input(event)

func wait(seconds: float, frame := 0.1) -> void:
	for i in range(int(round(seconds/frame))):
		eye.step(frame)
		eye.sync_hull()
		clock += frame

func next() -> String:
	eye.terminal.refresh()
	eye.terminal.menu.hide()
	return eye.terminal.guidance.text

func info() -> Dictionary:
	return eye.sim.get_new_worlds()

func until(done: Callable, most: float, what: String) -> void:
	var from := clock
	while not done.call() and clock - from < most:
		wait(0.5)
	check(done.call(), "%s, within %.0f s" % [what, most])

func again(where: String) -> void:
	var saved: String = eye.capture_opening_checkpoint()
	var json: String = eye.sim.save_json()
	check(eye.sim.load_json(json) and eye.sim.save_json() == json, "the game saves and loads " + where)
	check(saved != "" and eye.restore_opening_checkpoint(saved), "the save in the menu loads " + where)
	eye.terminal.menu.hide()
	eye.departure_view.resumed = true
	wait(0.3)
	if "--keep" in OS.get_cmdline_user_args():
		var f := FileAccess.open("user://new-%s.json" % where.replace(" ", "-"), FileAccess.WRITE)
		f.store_string(json)

## The dot that is in another place in the second picture, found the way a player does: by looking.
func moved() -> Vector2:
	var a: PackedFloat32Array = desk.plates[0]
	var b: PackedFloat32Array = desk.plates[1]
	var lone := []
	for pair in [[a, b], [b, a]]:
		for i in range(0, pair[0].size(), 4):
			if desk._near(pair[1], Vector2(pair[0][i], pair[0][i + 1]), 0.004) < 0:
				lone.append(Vector3(pair[0][i], pair[0][i + 1], pair[0][i + 2]))
	# Of those that stand in one picture only, two belong together: as bright, and not far apart.
	var best := Vector2.ZERO
	var least := 1.0e9
	for p in lone:
		for q in lone:
			var d := Vector2(p.x - q.x, p.y - q.y).length()
			if p != q and absf(p.z - q.z) < 0.01 and d < least:
				least = d
				best = Vector2(p.x, p.y)
	return best

func look_for_one() -> void:
	var found := int(info()["found"])
	check(desk.searching and not desk.words.text.is_empty(), "the two pictures are shown")
	var star: PackedFloat32Array = desk.plates[0]
	for i in range(0, star.size(), 4):
		var at := Vector2(star[i], star[i + 1])
		if desk._near(desk.plates[1], at, 0.0005) >= 0:
			check(not desk.mark(at) and desk.told.text != "", "a star is no world, and the screen says why")
			break
	check(desk.hint() == Vector3.ZERO, "nothing is given away at first")
	desk.sees_better(1.0)
	check(desk.hint().z > 0.0 and Vector2(moved().x - desk.hint().x, moved().y - desk.hint().y).length() < desk.hint().z, "a better eye shows where to look")
	desk.sees_better(0.0)
	check(desk.mark(moved()) and int(info()["found"]) == found + 1 and not desk.searching, "the dot that moves is a world")

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	view = eye.new_view
	desk = eye.new_world_desk
	check(eye.sim.load_json(FileAccess.get_file_as_string("res://earned_eye/told_save.json")), "the game in which the family has told about the light loads")
	eye.departure_view.resumed = true
	eye.route_optical_power(true)
	eye.terminal.menu.hide()
	for one in ["shown_lit", "shown_awake", "shown_gone"]:
		eye.departure_view.set(one, true)
	wait(1.0)
	check(info()["open"] and not info()["looked"] and int(info()["found"]) == 0, "the sky is there, and nobody has looked")
	press(KEY_J)
	var row: Dictionary = eye.voyage_desk.sky_row
	check(eye.voyage_desk.visible and row["box"].visible and row["go"].text == "Search", "the list of places to go says that it can be searched")
	row["go"].pressed.emit()
	check(desk.visible, "and opens the pictures")
	wait(0.2)
	look_for_one()
	check(desk.list.get_child_count() == 1 and "chart" in desk.told.text, "what was found is on the chart: " + desk.told.text)
	desk._switch()
	look_for_one()
	desk.close()
	check(desk.open_search() and desk.searching, "an observatory can open the search by itself")
	desk.close()
	eye.voyage_desk.close()
	again("with two worlds found")
	# As much gas as it takes.
	eye.sim.keep_station(true)
	for i in range(4000):
		if String(eye.sim.get_new_world(0)["blocker"]) == "":
			break
		eye.sim.advance_ticks(20000000)
	eye.sim.keep_station(false)
	desk.open()
	var go: Button = desk.list.get_child(0).get_child(1)
	check(not go.disabled, "it can be gone to: " + String(eye.sim.get_new_world(0)["blocker"]))
	go.pressed.emit()
	wait(1.0)
	check(not desk.visible and eye.at_living_world() and view.under_way() and "ON THE WAY TO" in view.phase() and "press T" in next(), "the ship is on its way: %s, %s" % [view.phase(), next()])
	check(not eye.markers.visible and not eye.free_flight.marks.visible, "nothing of the moon is marked in its picture")
	check(eye.living_view.busy() == false, "and the living world is not mixed up with it")
	again("on the way")
	check(view.under_way(), "it is still on its way after loading")
	press(KEY_T)
	until(func(): return info()["there"], 90.0, "the way over takes no patience")
	wait(0.5)
	check("HIGH ORBIT" in view.phase() and "1, 2 or 3" in next(), "the card says how to choose a place: " + next())
	check(view.globe != null and view.globe.is_inside_tree(), "the world hangs in front of the window")
	again("in orbit")
	press(KEY_1)
	wait(0.3)
	if String(info()["lander"]) == "waiting":
		press(KEY_G)
		check(int(info()["site"]) < 0 and int(info()["aboard"]) == 1, "the lander can be held back")
		press(KEY_1)
		wait(0.3)
		check("press T" in next(), "it waits for light: " + next())
		press(KEY_T)
	until(func(): return view.falling(), 60.0, "there is light to land by")
	wait(0.5)
	check(not view.fast and view.rate < 2.0, "the fall is shown at the pace it has")
	again("falling")
	until(func(): return float(info()["fall_s"]) < 20.0, 90.0, "it comes down")
	check(view.land != null and view.land.jobs.is_empty() and view.land.is_inside_tree(), "the ground is there when it is needed")
	until(func(): return view.on_ground(), 40.0, "it stands on the ground")
	wait(1.0)
	check("ROVER" in view.phase() and "hold still" in next(), "the rover's eye is open: " + next())
	check(stones_seen() == eye.sim.get_new_stones(Rect2(-470, -470, 940, 940)).size()/4, "every stone a wheel can meet is drawn")
	wait(12.0)
	check(int(info()["site_known"]) >= 2, "the first notes are made by themselves")
	again("on the ground")
	find_all()
	press(KEY_N)
	check(view.notes.visible and view.notes.list.get_child_count() > 0, "the notes can be read")
	view.notes.name_box.text = "No<way>"
	view.notes.give_name()
	check(String(eye.sim.get_new_world(0)["name"]) == "", "some names cannot be written")
	view.notes.name_box.text = "First Light"
	view.notes.give_name()
	check(String(eye.sim.get_new_world(0)["name"]) == "First Light", "it can be given a name")
	view.notes.close()
	press(KEY_P)
	var held: int = eye.sim.get_tick()
	wait(1.0)
	check(view.bare and eye.sim.get_tick() == held and not eye.status_panel.visible, "photo mode stops the clock and clears the picture")
	press(KEY_P)
	wait(0.2)
	again("with all notes")
	press(KEY_V)
	wait(0.5)
	check(view.choosing() and "FIRST LIGHT" in view.phase(), "the ship's eye sees all of it")
	press(KEY_1)
	wait(0.5)
	check(view.on_ground() and int(info()["site_known"]) == int(info()["site_most"]), "and the rover still stands there, with its notes")
	press(KEY_V)
	wait(0.5)
	check("press H" in next(), "the card says how to go home: " + next())
	press(KEY_H)
	wait(0.2)
	check(info()["there"], "one press of H asks, and does nothing else")
	press(KEY_H)
	wait(0.5)
	check(view.under_way() and String(info()["stage"]) == "back", "two go home")
	press(KEY_T)
	until(func(): return info()["home"], 90.0, "and home it goes")
	wait(1.0)
	check(not eye.at_living_world() and eye.image.texture == eye.feed.get_texture() and view.land == null and eye.free_flight.at_rock(), "the own eye is back, beside the dock")
	check(next() != "" and eye.terminal.guidance.text.length() > 20, "and the card knows how to go on: " + eye.terminal.guidance.text)
	again("at home again")
	print("NEW_WORLDS_DONE %d checks, %d failures; %s, %d of %d notes, %.0f s on screen" % [checks, failures, eye.sim.get_new_world(0)["kind"], int(eye.sim.get_new_world(0)["sites"][0]["known"]), int(eye.sim.get_new_world(0)["sites"][0]["most"]), clock])
	eye.queue_free()
	await process_frame
	quit(1 if failures > 0 else 0)

func stones_seen() -> int:
	var many := 0
	for node in view.land.get_children():
		if node is MultiMeshInstance3D and node.material_override == view.land.stone("rock"):
			many += node.multimesh.instance_count
	return many

## Drives to what the guide names, looks at it until it is in the notes, and round what is in the way.
var turns := 0
func find_all() -> void:
	var from := clock
	while clock - from < 1500.0:
		var i: int = view.guide.unseen()
		if i < 0:
			break
		var said := next()
		check("drive there" in said or "give it a name" in said or "for your lamp" in said or (view.world["kind"] == "rust" and "away from the lander and hold still" in said), "the card names the next thing: " + said)
		var began := clock
		while float(info()["sights"][i]) < 1.0 and clock - began < 400.0:
			drive(Vector2(view.sights[i*7 + 1], view.sights[i*7 + 3]), 6.0 + 2.0*view.sights[i*7 + 5])
		check(float(info()["sights"][i]) >= 1.0, "what the card names can be driven to and seen: %d, from %s, %s" % [i, info()["rover"], info()["stopped"]])
	still()
	var began := clock
	while float(info()["readings"]["deep"]) < 1.0 and clock - began < 200.0:
		if Vector2(info()["rover"].x, info()["rover"].z).length() < float(info()["deep_m"]) + 2.0:
			drive(Vector2(200, 0), 1.0)
		else:
			still()
			wait(0.5)
	check(int(info()["site_known"]) == int(info()["site_most"]), "following the card fills the notes: %d of %d" % [int(info()["site_known"]), int(info()["site_most"])])

func still() -> void:
	for code in [KEY_W, KEY_A, KEY_D, KEY_S]:
		press(code, false)

func drive(place: Vector2, close: float) -> void:
	if String(info()["stopped"]) != "":
		turns += 1
		still()
		press(KEY_S)
		wait(2.0)
		press(KEY_S, false)
		var side: int = KEY_A if (turns/3) % 2 == 0 else KEY_D
		press(side)
		wait(1.4)
		press(side, false)
		press(KEY_W)
		wait(4.0)
		press(KEY_W, false)
	var here: Vector3 = info()["rover"]
	var to := place - Vector2(here.x, here.z)
	var off := wrapf(atan2(-to.y, to.x) - float(info()["rover_yaw"]), -PI, PI)
	press(KEY_A, off > 0.10)
	press(KEY_D, off < -0.10)
	press(KEY_W, to.length() > close and absf(off) < 0.6)
	wait(0.2)
