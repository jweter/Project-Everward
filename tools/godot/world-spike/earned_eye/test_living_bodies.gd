extends SceneTree
## Living World Mk II in the game (docs/LIVING_WORLD_MK2.md): what the animals do about the rover, what
## it teaches, and a body like each of them, built from the notes, driven with the keys the card names
## until they take the player for one of their own.
const Scene = preload("res://earned_eye/awakening.tscn")
const Notes = preload("res://earned_eye/living_notes.gd")
const DAY := 1200.0
var checks := 0
var failures := 0
var eye: Node
var view: Node
var clock := 0.0
var from_save := ""
func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("BODIES_FAIL ", label)

func press(code: int, down := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	eye._unhandled_key_input(event)

func tap(code: int) -> void:
	press(code)
	press(code, false)

func wait(seconds: float, frame := 0.1) -> void:
	for i in range(int(round(seconds/frame))):
		eye.step(frame)
		eye.sync_hull()
		clock += frame

func next() -> String:
	eye.terminal.refresh()
	eye.terminal.menu.hide()
	return eye.terminal.guidance.text.replace("\n", " | ")

func info() -> Dictionary:
	return eye.sim.get_living_world()

## The game after the first child has gone, with a rover in the bay at that moment of the year.
func at_bay(day: float, rover: Vector3, met := "", notes := "[10,7,6,10,7,6,10,7,6,10,7,6,10,7,6,10,7,6,10,7,6]") -> void:
	var world := '"world":{"light_s":90,"stage":"there","left_s":0,"lander":"down","fall_s":0,"paid_own_kg":180,"paid_dock_kg":0,"crossings":"1","name":"Violet Bay","rover":[%f,%f,%f],"lamp":false,"notes":%s,"readings":[4,4,4],"seasons":[true,true,true,true]%s},' % [rover.x, rover.z, rover.y, notes, met]
	var text := from_save.replace('"orbit_v1": {', '"orbit_v1": {' + world)
	var tick := RegEx.create_from_string('"simulation_tick": *"?(\\d+)"?').search(text)
	var quoted := '"' if '"simulation_tick":"' in text or '"simulation_tick": "' in text else ""
	text = text.replace(tick.get_string(), '"simulation_tick":%s%d%s' % [quoted, int((18*24 + day)*DAY*1.0e6), quoted])
	check(eye.sim.load_json(text), "the rover stands in the bay on day %.2f" % day)
	view.reset()
	eye.departure_view.resumed = true
	eye.terminal.menu.hide()
	wait(0.5)

func met(asked := "false,false,false,false,false,false,false", made := "0,0,0,0,0,0,0", bodies := "") -> String:
	return ',"met":{"answers":[4,4,4,4,4,4,4],"asked":[%s],"made":[%s],"wear":0,"own_kg":0,"dock_kg":0%s}' % [asked, made, bodies]

func button(text: String, near: String) -> Button:
	for b in view.notes.list.find_children("*", "Button", true, false):
		var words: String = b.get_parent().get_child(0).get_child(0).text
		if b.text == text and words.begins_with(near):
			return b
	return null

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	view = eye.living_view
	from_save = FileAccess.get_file_as_string("res://earned_eye/told_save.json")
	check(eye.sim.load_json(from_save), "the game in which the family has told about the light loads")
	eye.departure_view.resumed = true
	eye.route_optical_power(true)
	for one in ["shown_lit", "shown_awake", "shown_gone"]:
		eye.departure_view.set(one, true)
	wait(1.0)
	workshop()
	hits()
	var only := ""
	for one in OS.get_cmdline_user_args():
		if one in Notes.KINDS:
			only = one
	for kind in Notes.KINDS:
		if only == "" or only == kind:
			be_one(kind)
	if only == "":
		lose_one()
	print("LIVING_BODIES_DONE %d checks, %d failures; %.0f s on screen" % [checks, failures, clock])
	eye.queue_free()
	await process_frame
	quit(1 if failures > 0 else 0)

func workshop() -> void:
	at_bay(8.45, Vector3(0, -1.57, 5.5), met())
	check("press N" in next() and "idea" in next(), "the card says there is something to build: " + next())
	tap(KEY_N)
	check(view.notes.visible, "the notes open")
	var one := button("Build it", "Sprung legs")
	check(one != null and root.gui_get_focus_owner() != null, "the first idea can be built")
	if one == null:
		return
	one.pressed.emit()
	check(info()["notes"]["table"]["idea_asked"], "and is")
	check(button("Build it", "Folding sail") != null and button("Build it", "Knife kite") != null, "ideas for the ship and bodies are on the same page")
	view.notes.close()
	for i in range(14):   # the card names one thing after the other
		if not "press N" in next():
			break
		tap(KEY_N)
		root.gui_get_focus_owner().pressed.emit()
		if view.notes.visible:
			view.notes.close()
	check(not "press N" in next() and "lander" in next(), "then to stay beside the lander: " + next())
	wait(4.0*30.0 + 2.0, 0.2)
	for kind in ["table", "ribbon", "plume", "longback"]:
		check(info()["notes"][kind]["idea_made"], "the lander has made what the %s taught" % kind)
	check(info()["night_eye"] and float(info()["roam_m"]) > 590.0, "and the rover has it")
	press(KEY_W)
	wait(3.0)
	press(KEY_W, false)
	check(float(info()["rover_mps"]) > 4.5, "it drives faster: %.1f m/s" % float(info()["rover_mps"]))

func hits() -> void:
	at_bay(7.5, Vector3(0, 0, 5.5))
	var near: Array = view.guide.nearest("table", "answer")
	var all: PackedFloat32Array = eye.sim.get_world_beasts()
	var p := Vector2(all[near[1] + 2], all[near[1] + 4])
	at_bay(7.5, Vector3(p.x - 8.0, 0.0, p.y))
	wait(2.5)
	check("Back away" in view.prompt() and float(info()["warned"]) > 0.2, "a table stands up to the rover, and it is said: " + view.prompt())
	wait(6.0)
	check(float(info()["wear"]) > 0.2 and "kicked" in view.said and "WHEELS" in view.phase(), "who stays is kicked: " + view.said)

## In at the notes, over to them, and an answer to each call, all by the card and the keys.
func be_one(kind: String) -> void:
	var i: int = Notes.KINDS.find(kind)
	var day: float = {"drifter":8.9, "ribbon":8.9, "crab":8.9, "longback":14.462}.get(kind, 8.45)
	at_bay(day, Vector3(0, -1.57, 5.5), met("false,true,true,true,true,true,true", "0,30,30,30,0,0,30"))
	if kind == "longback":
		for t in range(40):
			if not view.guide.nearest(kind, "look").is_empty():
				break
			day += 0.03
			at_bay(day, Vector3(0, -1.57, 5.5), met("false,true,true,true,true,true,true", "0,30,30,30,0,0,30"))
	tap(KEY_N)
	var build := button("Build it", Notes.NAMES[kind])
	check(build != null, "a body like a %s can be built" % kind)
	if build == null:
		return
	build.pressed.emit()
	view.notes.close()
	wait(31.0, 0.2)
	check(info()["notes"][kind]["body_made"] and ("press X" in next() or "press N" in next()), "the card says it is ready: " + next())
	tap(KEY_X)
	var step_in := button("Step in", Notes.NAMES[kind])
	check(step_in != null, "it is ready")
	if step_in == null:
		return
	step_in.pressed.emit()
	wait(1.0)
	check(view.in_body() and Notes.NAMES[kind].to_upper() in view.phase(), "the player is in it: " + view.phase())
	var saved: String = eye.sim.save_json()
	check(eye.sim.load_json(saved) and eye.sim.save_json() == saved, "it can be saved in the middle")
	var body = view.body
	var pressed := 0
	var from := clock
	while view.in_body() and not body.accepted() and clock - from < 420.0:
		var q: Dictionary = info()["body"]
		var told := next()
		var near := float(q["near_m"]) < 0.55*float(q["reach_m"])
		var off := 0.0
		var rise := 0.0
		if int(q["near"]) >= 0:
			var to: Vector3 = q["near_at"] - q["at"]
			off = wrapf(atan2(-to.z, to.x) - float(q["yaw"]), -PI, PI)
			rise = to.y
		press(KEY_A, off > 0.15)
		press(KEY_D, off < -0.15)
		press(KEY_W, not near and absf(off) < 0.8)
		press(KEY_R, rise > 1.5)
		press(KEY_F, rise < -1.5)
		if "press U" in told and int(q["said"]) < int(q["call"]):
			tap(KEY_U)
			pressed += 1
			wait(0.3)
		wait(0.2)
		var here := view.camera.position as Vector3
		if here.y < view._floor(Vector2(here.x, here.z)) + 0.02:
			check(false, "the eye is in the ground at %s" % here)
			break
	for code in [KEY_W, KEY_A, KEY_D, KEY_R, KEY_F]:
		press(code, false)
	var note: Dictionary = info()["notes"][kind]
	print("%s: %.0f s, %d calls, %s | %s" % [kind, clock - from, pressed, info().get("body", {}).get("whole", "gone"), next()])
	check(float(note["kin"]) >= 1.0, "they take the player for one of them")
	wait(4.0)
	check("one of them" in view.prompt() and "own" in next(), "and it is said: " + next())
	tap(KEY_V)
	wait(0.5)
	check(body.inside, "out of its own eyes")
	tap(KEY_X)
	wait(0.5)
	check(not view.in_body() and "ROVER" in view.phase(), "and back in the rover")
	check(Notes.entries(info()).any(func(e): return e[1] == Notes.ANIMALS[kind][4][0]), "what it is to be one of them is in the notes")

func lose_one() -> void:
	at_bay(8.45, Vector3(0, -1.57, 5.5), met("false,false,false,false,false,false,false", "0,0,0,0,0,0,0", ',"bodies":{"asked":[false,true,false,false,false,false,false],"made":[0,30,0,0,0,0,0],"kin":[0,0,0,0,0,0,0],"in":"-1"}'))
	wait(0.5)
	check(view.be(1), "into a table")
	wait(0.5)
	for i in range(1500):
		if not view.in_body():
			break
		var q: Dictionary = info()["body"]
		var to: Vector3 = q["near_at"] - q["at"]
		var off := wrapf(atan2(-to.z, to.x) - float(q["yaw"]), -PI, PI)
		press(KEY_A, off > 0.1)
		press(KEY_D, off < -0.1)
		press(KEY_W)
		if i % 3 == 0:
			tap(KEY_U)
		wait(0.2)
	check(not view.in_body() and "You are not" in view.said and int(info()["lost"]) == 1, "a rude one is lost, and the player is not: " + view.said)
	check(view.on_ground() and "ROVER" in view.phase(), "the rover's eye is open again")
