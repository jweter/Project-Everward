extends SceneTree
## Living World Mk I in the game (docs/LIVING_WORLD_MK1.md): after the first child has gone the card
## leads to the blue light, over to it, down to its ground and home; a rover driven the way the
## guide says learns what lives there; and nothing is lost by a save in the middle of any of it.
const Scene = preload("res://earned_eye/awakening.tscn")
const Notes = preload("res://earned_eye/living_notes.gd")
const Land = preload("res://earned_eye/living_land.gd")
var checks := 0
var failures := 0
var eye: Node
var view: Node
var clock := 0.0
func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("LIVING_FAIL ", label)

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
	return eye.sim.get_living_world()

## Until something holds, at most this many seconds in front of the screen.
func until(done: Callable, most: float, what: String) -> void:
	var from := clock
	while not done.call() and clock - from < most:
		wait(0.5)
	check(done.call(), "%s, within %.0f s" % [what, most])

func again(where: String) -> void:
	var saved: String = eye.capture_opening_checkpoint()
	var json: String = eye.sim.save_json()
	check(eye.sim.load_json(json) and eye.sim.save_json() == json, "the game saves and loads " + where)
	if saved != "":
		check(eye.restore_opening_checkpoint(saved), "the save in the menu loads " + where)
	eye.terminal.menu.hide()
	eye.departure_view.resumed = true
	wait(0.3)

func grown_up(sim: Object) -> void:
	var sooner := func(order: Callable, what: String):
		for i in range(6000):
			if order.call():
				return
			sim.advance_ticks(20000000)
		check(false, "never happened: " + what)
	sim.keep_station(true)
	sooner.call(func(): return sim.make_at_dock("engine"), "the metal for the engine")
	sooner.call(func(): return sim.get_works()["engine"], "the engine")
	sim.design_successor("engine", "look", "Ada")
	sooner.call(func(): return sim.get_successor()["whole"], "the child")
	sooner.call(func(): return sim.wake_successor(), "its waking")
	sim.release_successor()
	sooner.call(func(): return float(sim.get_successor()["gone_s"]) > 200.0, "its leaving")
	check(sim.get_living_world().is_empty(), "nobody knows of the light yet")
	sooner.call(func(): return sim.make_at_dock("ear"), "the dish")
	sooner.call(func(): return sim.design_successor("engine", "look", "Eve", "Far Horizon"), "the design of the next one")
	sooner.call(func(): return sim.wake_successor(), "its waking")
	sim.release_successor()
	sooner.call(func(): return sim.get_family()["light_told"], "the letter about the light")
	for i in range(sim.get_family()["letters"].size()):
		sim.read_letter(i)
	sim.keep_station(false)

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	view = eye.living_view
	var sim = eye.sim
	check(sim.load_json(FileAccess.get_file_as_string("res://earned_eye/freight_save.json")), "the game with a finished dock loads")
	eye.departure_view.resumed = true
	eye.route_optical_power(true)
	eye.terminal.menu.hide()
	wait(0.5)
	check(info().is_empty() and not eye.at_living_world(), "before the first child has gone nobody speaks of it")
	if "--grow" in OS.get_cmdline_user_args():      # the whole way there, which takes many minutes
		grown_up(sim)
	else:
		check(sim.load_json(FileAccess.get_file_as_string("res://earned_eye/told_save.json")), "the game in which the family has told about the light loads")
	for one in ["shown_lit", "shown_awake", "shown_gone"]:
		eye.departure_view.set(one, true)
	wait(3.0)
	check(not info().is_empty() and not info()["read"], "then there is a light nobody has looked at")
	check(not eye.at_living_world() and eye.image.texture == eye.feed.get_texture(), "and the probe's own eye is still open")
	press(KEY_J)
	var desk = eye.voyage_desk
	check(desk.visible and desk.world_row["box"].visible and desk.world_row["go"].text == "Look at it" and not "alive" in desk.world_row["about"].text, "the list has it, and does not say what it is")
	desk.world_row["go"].pressed.emit()
	wait(1.0)
	check(eye.at_living_world() and view.reading() and "TELESCOPE" in view.phase() and "hold still" in next(), "one press turns the telescope to it: " + next())
	wait(3.0)
	press(KEY_J)
	wait(0.2)
	check(not eye.at_living_world() and float(info()["light_share"]) > 0.05, "looking away keeps what was gathered")
	check(eye.image.texture == eye.feed.get_texture(), "and gives the own eye back")
	again("with part of its light read")
	press(KEY_J)
	desk.world_row["go"].pressed.emit()
	until(func(): return info()["read"], 25.0, "its light is read")
	wait(0.3)
	check(not eye.at_living_world(), "then the eye comes home by itself")
	var asked := 0
	while String(info()["blocker"]) != "" and asked < 6:
		var told := next()
		check("press T" in told or "old" in told, "what is still missing is named, with a way to wait for it: " + told)
		press(KEY_T)
		for i in range(4000):
			if not eye.time_lapse.active:
				break
			wait(0.1)
		wait(1.0)
		asked += 1
	press(KEY_J)
	check(not desk.world_row["go"].disabled and "iron for a lander" in desk.world_row["cost"].text, "it can be gone to: " + desk.world_row["cost"].text)
	desk.world_row["go"].pressed.emit()
	wait(1.0)
	check(view.under_way() and "ON THE WAY" in view.phase() and "press T" in next(), "the ship is on its way: " + view.phase())
	check(not eye.markers.visible and not eye.free_flight.marks.visible, "nothing of the moon is marked in its picture")
	again("on the way")
	check(view.under_way(), "and is still on its way after loading")
	press(KEY_T)
	until(func(): return info()["there"], 60.0, "the way over takes no patience")
	wait(0.5)
	check("press G" in next(), "the card says what the lander is for: " + next())
	press(KEY_V)
	check(not view.on_ground(), "there is no rover to look through yet")
	press(KEY_G)
	wait(0.5)
	check(String(info()["lander"]) == "waiting" and "press T" in next(), "it waits for morning: " + next())
	again("while the lander waits")
	press(KEY_T)
	until(func(): return view.falling(), 60.0, "morning comes")
	wait(0.5)
	check(not view.fast and view.rate < 2.0, "the fall is shown at the pace it has")
	until(func(): return float(info()["fall_s"]) < 30.0, 70.0, "it comes through the air")
	check(view.land != null and view.land.jobs.is_empty() and view.land.is_inside_tree() and not view.globe.is_inside_tree(), "the bay is there when the shell comes off")
	again("under the chute")
	until(func(): return view.on_ground(), 60.0, "it stands on the ground")
	wait(1.0)
	check("ROVER" in view.phase() and "hold still" in next(), "the rover's eye is open: " + next())
	wait(5.0)
	check(int(info()["known"]) >= 2 and view.known.size() == int(info()["known"]), "the first notes are made by themselves")
	study()
	drive_to("water", Vector2(0, 130))
	drive_to("leaf", Vector2(52, -76))
	var there: Dictionary = info()
	again("on the ground")
	check(view.on_ground() and (info()["rover"] as Vector3).distance_to(there["rover"]) < 0.01 and int(info()["known"]) == int(there["known"]), "the rover stands where it stood")
	press(KEY_N)
	check(view.notes.visible and view.notes.list.get_child_count() >= 2*int(info()["known"]), "the notes can be read")
	view.notes.name_box.text = "No<way>"
	view.notes.give_name()
	check(String(info()["name"]) == "", "some names cannot be written")
	view.notes.name_box.text = "Violet Bay"
	view.notes.give_name()
	check(String(info()["name"]) == "Violet Bay", "it can be given a name")
	view.notes.close()
	press(KEY_P)
	var held: int = eye.sim.get_tick()
	wait(1.0)
	check(view.bare and eye.sim.get_tick() == held and not eye.status_panel.visible, "photo mode stops the clock and clears the picture")
	press(KEY_P)
	wait(0.2)
	year()
	press(KEY_V)
	wait(0.5)
	check(not view.on_ground() and "HIGH ORBIT" in view.phase() and "press V" in next(), "the ship's eye sees all of it")
	press(KEY_H)
	wait(0.2)
	check(info()["there"], "one press of H asks, and does nothing else")
	press(KEY_H)
	wait(0.5)
	check(view.under_way() and String(info()["stage"]) == "back", "two go home")
	press(KEY_T)
	until(func(): return info()["home"], 60.0, "and home it goes")
	wait(1.0)
	var missing := []
	for kind in Notes.KINDS:
		for part in Notes.PARTS:
			if view.guide.missing(kind, part):
				missing.append(kind + "/" + part)
	# To be taken for one of their own needs a body: test_living_bodies.gd.
	check(missing.is_empty() and int(info()["known"]) == int(info()["known_most"]) - 7, "a year of following the card fills the notes: %d of %d, not %s" % [int(info()["known"]), int(info()["known_most"]), missing])
	check(int(info()["knocks"]) == 0 and float(info()["wear"]) == 0.0, "who does as the card says is never hit: %d times" % int(info()["knocks"]))
	check(barren <= 5, "going where the guide points nearly always teaches something: %d times not" % barren)
	print("tried without a result: ", missed, ", ", barren, " times in all")
	check(not eye.at_living_world() and eye.image.texture == eye.feed.get_texture() and view.land == null and eye.free_flight.at_rock(), "the own eye is back, beside the dock")
	check(next() != "" and eye.terminal.guidance.text.length() > 20, "and the card knows how to go on: " + eye.terminal.guidance.text)
	again("at home, with what was seen")
	print("LIVING_WORLD_DONE %d checks, %d failures; %d of %d notes, %.0f s on screen" % [checks, failures, int(info()["known"]), int(info()["known_most"]), clock])
	eye.queue_free()
	await process_frame
	quit(1 if failures > 0 else 0)

## What a driver does with a tree in the way: back, and past it, now on one side and now on the other.
var turns := 0
func round_it() -> bool:
	if not "in the way" in String(info()["stopped"]) and not "steep" in String(info()["stopped"]):
		return false
	turns += 1
	var side: int = KEY_A if (turns/3)%2 == 0 else KEY_D
	for code in [KEY_W, KEY_A, KEY_D, KEY_S, KEY_SHIFT]:
		press(code, false)
	press(KEY_S)
	wait(2.0)
	press(KEY_S, false)
	press(side)
	wait(1.2)
	press(side, false)
	press(KEY_W)
	for i in range(15):
		if float(info()["stoop_s"]) > 0.0:   # a kite is falling on it: stop
			break
		wait(0.2)
	press(KEY_W, false)
	return true

## Drives straight for a place until what is there has been read.
func drive_to(reading: String, place: Vector2) -> void:
	var arrived := false
	for i in range(1200):
		if float(info()["readings"][reading]) >= 1.0:
			break
		if not (reading == "leaf" and "tree" in String(info()["stopped"])):
			round_it()
		var here: Vector3 = info()["rover"]
		var to := place - Vector2(here.x, here.z)
		var off := wrapf(atan2(-to.y, to.x) - float(info()["rover_yaw"]), -PI, PI)
		arrived = arrived or String(info()["reading"]) == reading or "tree" in String(info()["stopped"]) or to.length() < 2.0
		press(KEY_A, not arrived and off > 0.12)
		press(KEY_D, not arrived and off < -0.12)
		press(KEY_W, not arrived and absf(off) < 0.6)
		wait(0.2)
	for code in [KEY_W, KEY_A, KEY_D]:
		press(code, false)
	check(float(info()["readings"][reading]) >= 1.0, "the %s can be read by driving to it, from %s" % [reading, info()["rover"]])

## Goes where the guide points, slowly near the animal, and holds still with it in the picture.
func study(most := 240.0) -> void:
	var from := clock
	var began := int(info()["known"])
	while clock - from < most:
		var one: String = view.guide.pick()
		if one == "":
			break
		var kind := one.get_slice("/", 0)
		var part := one.get_slice("/", 1)
		var known := int(info()["known"])
		var tried := 0.0
		if part == "answer":
			ask(kind, known)
			if "--talk" in OS.get_cmdline_user_args():
				print("%.0f s  %s: %d notes, wear %.2f, knocks %d  | %s" % [clock, one, int(info()["known"]), float(info()["wear"]), int(info()["knocks"]), next()])
			if int(info()["known"]) == known:
				if "--talk" in OS.get_cmdline_user_args():
					print("      rover ", info()["rover"], " nearest ", view.guide.nearest(kind, "answer"), " ", info()["stopped"])
				missed[one] = int(missed.get(one, 0)) + 1
				break
			continue
		while int(info()["known"]) == known and tried < (150.0 if one == "kite/habit" else 50.0):
			tried += 0.2
			var near: Array = view.guide.nearest(kind, part)
			if near.is_empty():
				break
			var all: PackedFloat32Array = eye.sim.get_world_beasts()
			var at := Vector3(all[near[1] + 2], all[near[1] + 3], all[near[1] + 4])
			var to: Vector3 = at - (view.info["rover"] as Vector3) - Vector3(0, 1.35, 0)
			var flat := Vector2(to.x, to.z).length()
			var off := wrapf(atan2(-to.z, to.x) - float(view.info["rover_yaw"]), -PI, PI)
			var reach: float = {"drifter":60.0, "table":45.0, "ribbon":26.0, "plume":9.0, "crab":14.0, "kite":120.0, "longback":300.0}[kind]
			if one == "plume/habit":
				reach = 1.6 if tried < 12.0 else 6.0
			if flat > reach and round_it():
				tried += 6.0
				continue
			press(KEY_A, off > 0.12)
			press(KEY_D, off < -0.12)
			press(KEY_SHIFT, flat < 24.0 and one != "plume/habit")
			press(KEY_W, flat > reach and absf(off) < 0.6)
			view.gaze = Vector2(clampf(off, -0.5, 0.5), clampf(atan2(to.y, maxf(flat, 0.5)), -1.1, 1.1))
			wait(0.2)
		for code in [KEY_W, KEY_A, KEY_D, KEY_SHIFT]:
			press(code, false)
		if "--talk" in OS.get_cmdline_user_args():
			print("%.0f s  %s: %d notes  | %s" % [clock, one, int(info()["known"]), next()])
		if int(info()["known"]) == known:
			skipped.append(one)
			break
	if int(info()["known"]) == began and view.guide.pick() != "":
		barren += 1
var skipped := []
var barren := 0                   # times it was tried and nothing came of it
var missed := {}

## Does what the card says about how to find out what a kind does about the rover.
func ask(kind: String, known: int) -> void:
	var tried := 0.0
	var lit := 0.0
	while int(info()["known"]) == known and tried < 150.0:
		tried += 0.2
		var near: Array = view.guide.nearest(kind, "answer")
		var now := info()
		if near.is_empty() and float(now["sing_s"]) <= 0.0:
			break
		var all: PackedFloat32Array = eye.sim.get_world_beasts()
		var i: int = near[1] if not near.is_empty() else all.size() - 12
		var to: Vector3 = Vector3(all[i + 2], all[i + 3], all[i + 4]) - (now["rover"] as Vector3) - Vector3(0, 1.35, 0)
		var flat := Vector2(to.x, to.z).length()
		var off := wrapf(atan2(-to.z, to.x) - float(now["rover_yaw"]), -PI, PI)
		var reach: float = {"drifter":25.0, "table":9.0, "ribbon":22.0, "plume":4.0, "crab":8.0, "kite":0.0, "longback":300.0}[kind]
		var close := flat < reach or kind == "ribbon" and "deep" in String(now["stopped"])
		var falls := float(now["stoop_s"]) > 0.0
		var back := kind == "table" and float(now["warned"]) > 0.35
		var hunt := kind == "kite" and not falls
		if not falls and (hunt or not close and not back) and round_it():
			tried += 6.0
			continue
		press(KEY_A, off > 0.12 and not hunt)
		press(KEY_D, off < -0.12 and not hunt)
		press(KEY_S, back)
		press(KEY_SHIFT, flat < reach + 12.0 and kind in ["plume", "crab"])
		press(KEY_W, not back and not falls and (hunt or not close and absf(off) < 0.6))
		view.gaze = Vector2(clampf(off, -0.5, 0.5), clampf(atan2(to.y, maxf(flat, 0.5)), -1.1, 1.1))
		if kind == "drifter" and close and not now["lamp"]:
			press(KEY_L)
		if kind in ["plume", "crab"] and close and not view.warm:
			press(KEY_K)
		if kind == "longback":
			press(KEY_U, close and float(now["sing_s"]) <= 0.0)
		if kind == "ribbon" and close and clock - lit > 14.0:
			lit = clock
			for flash in range(2):
				press(KEY_L)
				wait(0.3)
				press(KEY_L)
				wait(0.3)
		wait(0.2)
	for code in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SHIFT, KEY_U]:
		press(code, false)
	if info()["lamp"]:
		press(KEY_L)
	if view.warm:
		press(KEY_K)

## Time is let go again and again, as the card says, until a whole year has gone round.
func year() -> void:
	var from: float = view.sky["t_s"]
	var least := 1.0
	var nights := 0
	while float(view.sky["t_s"]) - from < float(view.sky["year_s"])*1.05 and nights < 60:
		nights += 1
		press(KEY_T)
		for i in range(1200):
			if not view.fast or float(view.sky["t_s"]) - from > float(view.sky["year_s"])*1.05:
				break
			wait(0.1)
			var power: Dictionary = eye.survival_energy()
			least = minf(least, float(power["reserve_j"])/float(power["capacity_j"]))
			if not eye.eye_online:
				check(false, "the eye goes out after %.0f s there" % (float(view.sky["t_s"]) - from))
				return
		if view.fast:
			press(KEY_T)
		if "--talk" in OS.get_cmdline_user_args():
			print("%.0f s  %s, %s: %s" % [clock, view.date(), view.said, view.guide.open_now()])
		study(60.0)
	var seasons: Array = info()["seasons"]
	check(not seasons.has(false), "all four seasons were seen: %s" % [seasons])
	check(least > 0.15, "the ship has power all year round: at least %.0f%%" % (100.0*least))
	var land: Node3D = view.land
	check(land != null and land.told.size() > 6, "one bay is shown in all of them")
