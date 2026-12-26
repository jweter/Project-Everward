extends SceneTree
## Far Family Mk I in the game (docs/FAR_FAMILY_MK1.md): after the first child has gone, the card
## alone leads through its letters, its question, the dish and the next child, until somebody has
## told about the last light. Run it with -- --better=eye --task=spread for another first child.
const Scene = preload("res://earned_eye/awakening.tscn")
const Words = preload("res://earned_eye/far_words.gd")
var checks := 0
var failures := 0
var eye: Node
var better := "hold"
var task := "look"
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--better="):
			better = arg.get_slice("=", 1)
		if arg.begins_with("--task="):
			task = arg.get_slice("=", 1)
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAMILY_FAIL ", label)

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

## The engine mended and the first child gone: what the earlier tests lead to.
func grown_up(sim: Object) -> void:
	sim.keep_station(true)
	until(func(): return sim.make_at_dock("freighter"), "a freighter")
	until(func(): return sim.order_freight(0, 3), "its order")
	until(func(): return sim.make_at_dock("engine"), "the metal for the engine")
	until(func(): return sim.get_works()["engine"], "the engine")
	check(sim.design_successor(better, task, "Ada", "First Light"), "the first design")
	until(func(): return sim.get_successor()["whole"], "the child")
	until(func(): return sim.wake_successor(), "its waking")
	sim.release_successor()
	sim.advance_ticks(20000000)
	sim.keep_station(false)

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	var sim = eye.sim
	check(sim.load_json(FileAccess.get_file_as_string("res://earned_eye/freight_save.json")), "the game saved with a full chart loads")
	eye.departure_view.resumed = true
	eye.route_optical_power(true)
	eye.terminal.menu.hide()
	wait(0.5)
	check(sim.get_family().is_empty(), "before anybody has left there is no family")
	press(KEY_I)
	check(eye.family_desk == null or not eye.family_desk.visible, "and I opens nothing")
	grown_up(sim)
	for key in ["shown_lit", "shown_awake", "shown_gone"]:
		eye.departure_view.set(key, true)
	wait(3.0)
	check("press J" in next(), "nobody has written yet, so the card is about your own voyage: " + eye.terminal.guidance.text)
	eye.terminal.menu.hide()
	press(KEY_I)
	var desk = eye.family_desk
	check(desk.visible and desk.subject.text == "Nothing yet", "I opens the letters, and says that none is here: " + desk.subject.text)
	check("First Light, version 2" in _texts(desk.who_list), "whoever left stands there with the version it is: " + _texts(desk.who_list))
	desk.close()
	# The voyage has a test of its own; here it is behind the player.
	var been: String = RegEx.create_from_string("\"orbit_v1\":\\s*\\{").sub(sim.save_json(), "\"orbit_v1\":{\"voyage\":{\"at\":\"-1\",\"to\":\"-2\",\"left_s\":0,\"road\":[0,0,0],\"side\":[0,0,0],\"reached\":false,\"relief_s\":0,\"been\":[true,false,false,false],\"dug_kg\":[0,0,0,0]},")
	check(sim.load_json(been) and int(sim.get_voyage()["been"]) == 1, "the player has been somewhere")
	wait(1.0)
	var walked := walk()
	var f: Dictionary = sim.get_family()
	check(f["light_told"], "the card leads to the last light: %s, then: %s" % [walked, next()])
	check("as far as the story goes" in next(), "and only then the story ends: " + eye.terminal.guidance.text)
	check("press B" in next(), "and the card says how to go back to the basin: " + eye.terminal.guidance.text)
	check(int(f["unread"]) == 0 and f["ear"], "every letter is read, and the dish stands")
	check(eye.free_flight.workers.dish != null and eye.free_flight.workers.dish.visible, "and can be seen")
	check("G" in walked and walked.count("G") <= 8, "G is asked for only when it does something: " + walked)
	var versions: Array = sim.get_designs()["all"]
	check(versions[0]["name"] == "First Light" and int(versions[0]["from"]) == 1, "the first version is remembered")
	check(f["children"].all(func(c): return int(c["version"]) >= 2 and c["design"] != ""), "and everybody has one")
	# Nothing that was read is news after a load.
	var saved: String = sim.save_json()
	check(sim.load_json(saved) and sim.save_json() == saved, "the game saves and loads with all of it")
	wait(1.0)
	check("as far as the story goes" in next(), "the card says the same after a load: " + eye.terminal.guidance.text)
	# Every letter has its words, and nobody speaks of a place that was not told.
	for l in f["letters"]:
		check(Words.letter(f, l).length() > 20 and not "%" in Words.letter(f, l) and Words.subject(f, l) != "", "%s about %d has words" % [l["kind"], int(l["place"])])
	# The next design: names that are taken, and a version that is built again.
	var design = eye.successor_design
	if String(sim.get_successor()["blocker"]) == "":
		press(KEY_G)
		check(design.visible, "another can be designed")
		design.pick("task", "look")
		design.pick("better", "engine")
		var offered: String = design.version_box.text
		check(offered != "" and design.had(offered).is_empty(), "a version name is offered: " + offered)
		design.pick("better", "eye")
		check(design.version_box.text != offered, "another for another strength: " + design.version_box.text)
		design.name_box.text = "Ada"
		design.refresh()
		check(design.begin_button.disabled and "already" in design.missing.text, "no two answer to one name: " + design.missing.text)
		design.name_box.text = "Nell"
		design.version_box.text = "First Light"
		design.refresh()
		check(design.begin_button.disabled == (better != "eye"), "a version keeps its strength: " + design.missing.text)
		design.pick("better", better)
		check(not design.begin_button.disabled and "version 2 once more" in design.version_note.text, "and can be built again: " + design.version_note.text)
		design.begin_button.pressed.emit()
		check(int(sim.get_successor()["version"]) == 2 and "First Light, version 2" in eye.last_command, "the dock builds it: " + eye.last_command)
	print("FAMILY_DONE %d checks, %d failures; %s told to %s, pressed %s, %d children, %d letters, %.1f h" % [checks, failures, better, task, walked, f["children"].size(), f["letters"].size(), float(f["clock_s"])/3600.0])
	eye.queue_free()
	await process_frame
	quit(1 if failures > 0 else 0)

func _texts(node: Node) -> String:
	var all := ""
	for child in node.get_children():
		if child is Button or child is Label:
			all += child.text + "\n"
		all += _texts(child)
	return all

var words := RegEx.create_from_string("press (H|G|T|J|I)\\b|[Hh]old (W|A|D|Z|C|R|F|Space|the up arrow|the down arrow)")
var codes := {"H":KEY_H, "G":KEY_G, "T":KEY_T, "J":KEY_J, "I":KEY_I, "W":KEY_W, "A":KEY_A, "D":KEY_D, "Z":KEY_Z, "C":KEY_C, "R":KEY_R, "F":KEY_F, "Space":KEY_SPACE, "the up arrow":KEY_UP, "the down arrow":KEY_DOWN}

## Does what the card says and nothing else, until the story ends or stands still.
func walk() -> String:
	var pressed := ""
	var talk := "--talk" in OS.get_cmdline_user_args()
	for turn in range(1500):
		if eye.departure_view.asking():
			eye.departure_view.stay.pressed.emit()
			wait(0.5)
			continue
		var text := next()
		eye.terminal.menu.hide()
		if "as far as the story goes" in text:
			break
		var told := words.search(text)
		if told == null:
			wait(1.0)
			continue
		if told.get_string(2) != "":
			press(codes[told.get_string(2)])
			wait(0.3)
			press(codes[told.get_string(2)], false)
			continue
		if talk:
			print("%.1f h  %s" % [float(eye.sim.get_family()["clock_s"])/3600.0, text.get_slice("NOW: ", 1).replace("\n", " ")])
		pressed += told.get_string(1)
		if pressed.length() > 160 or pressed.ends_with("J"):
			break
		press(codes[told.get_string(1)])
		if eye.waking_desk != null and eye.waking_desk.visible:
			eye.waking_desk.wake_button.pressed.emit()
		if eye.family_desk != null and eye.family_desk.visible:
			read_all(talk)
		if eye.successor_design != null and eye.successor_design.visible:
			eye.successor_design.pick("better", "engine")
			eye.successor_design.pick("task", "look")
			eye.successor_design.name_box.text = "Bea %d" % eye.sim.get_family()["children"].size()
			eye.successor_design.refresh()
			eye.successor_design.begin_button.pressed.emit()
			check(not eye.successor_design.visible, "the next one is begun: " + eye.successor_design.missing.text)
		wait(0.3)
		for i in range(20000):
			if not eye.time_lapse.active:
				break
			eye.step(0.1)
			if i % 20 == 0:
				eye.sync_hull()
	return pressed

func read_all(talk: bool) -> void:
	var desk = eye.family_desk
	for i in range(40):
		if talk:
			print("    ", desk.subject.text, " | ", desk.words.text.replace("\n", " "))
		check(desk.words.text != "" and desk.subject.text != "", "a letter has words")
		if desk.through.visible:
			desk.through.pressed.emit()
			check(desk.reply.text != "", "it answers: " + desk.reply.text)
		if not desk.next_button.visible:
			break
		desk.next_button.pressed.emit()
	desk.cancel.pressed.emit()
