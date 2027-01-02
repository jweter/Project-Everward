extends SceneTree
## Growing Mk I in the game (docs/GROWING_MK1.md): on a lifeless world the card leads from the first
## sample of bare ground to a forest; seeds have to be learned on the living world first; what was
## sown is drawn, saved, seen from orbit, and goes on while the ship is at home.
## With --keep, the game is also written down at a few stages, for pictures.
const Scene = preload("res://earned_eye/awakening.tscn")
const Steps := preload("res://earned_eye/achievements.gd")
## A visit to the living world, as a save tells it: the light read, the lander down, the air, the sea and the leaves known.
const WORLD := {"light_s":90, "stage":"home", "left_s":0, "lander":"down", "fall_s":0, "crossings":"1", "paid_own_kg":180, "paid_dock_kg":0, "name":"", "rover":[0, 5.5, -1.5707963267948966], "lamp":false,
	"notes":[0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "readings":[4, 4, 4], "seasons":[false, false, false, false]}
var checks := 0
var failures := 0
var eye: Node
var view: Node
var clock := 0.0
var turns := 0
var sort := "sleeper"        # the kind of world it goes to

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("GROWING_FAIL ", label)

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

func info() -> Dictionary:
	return eye.sim.get_new_worlds()

func here() -> Dictionary:
	return eye.sim.get_growth_here()

func settle() -> void:
	eye.departure_view.resumed = true
	eye.route_optical_power(true)
	eye.terminal.menu.hide()
	for one in ["shown_lit", "shown_awake", "shown_gone"]:
		eye.departure_view.set(one, true)
	wait(0.3)

func again(where: String) -> void:
	var saved: String = eye.capture_opening_checkpoint()
	var json: String = eye.sim.save_json()
	check(eye.sim.load_json(json) and eye.sim.save_json() == json, "the game saves and loads " + where)
	check(saved != "" and eye.restore_opening_checkpoint(saved), "the save in the menu loads " + where)
	settle()
	if "--keep" in OS.get_cmdline_user_args():
		FileAccess.open("user://grow-%s.json" % where.replace(" ", "-"), FileAccess.WRITE).store_string(json)

## The player as somebody who has been to the living world. seasons: which of them they lived through there.
## Written into the text of the save, because numbers would lose their last digits on the way through Godot.
func taught(seasons: Array) -> void:
	var text: String = eye.sim.save_json()
	var from := text.find('"world": {')
	var visit := WORLD.duplicate(true)
	visit["seasons"] = seasons
	var told := '"world": ' + JSON.stringify(visit)
	if from < 0:
		text = text.replace('"new_worlds": {', told + ', "new_worlds": {')
	else:
		text = text.substr(0, from) + told + text.substr(text.find("}", from) + 1)
	check(eye.sim.load_json(text), "a player who has seen the living world")
	settle()

## From a save of somebody in orbit to the ground of a dead world with rain. place: which of its three.
func arrive(place: Callable) -> int:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	view = eye.new_view
	check(eye.sim.load_json(FileAccess.get_file_as_string("res://earned_eye/told_save.json")), "the game in which the family has told about the light loads")
	settle()
	# To a world with air and rain and nothing alive: one is always among the first three.
	var sim: Object = eye.sim
	sim.open_sky()
	while int(info()["found"]) < 3:
		var plates: Array = sim.get_sky_plates()
		_find(plates)
	var at := -1
	for i in range(3):
		if sim.get_new_world(i)["kind"] == sort:
			at = i
	check(at >= 0, "a %s world is among the first three" % sort)
	sim.keep_station(true)
	for i in range(6000):
		if String(sim.get_new_world(at)["blocker"]) == "":
			break
		sim.advance_ticks(20000000)
	sim.keep_station(false)
	check(sim.cross_to_new_world(at), "the ship leaves for it: " + String(sim.get_new_world(at)["blocker"]))
	while not info()["there"]:
		sim.advance_ticks(20000000)
	var site: int = place.call(at)
	check(sim.go_to_new_site(site), "the lander goes down")
	while not info()["down"]:
		sim.advance_ticks(5000000)
	settle()
	wait(12.0)
	return at

func run() -> void:
	var at := arrive(func(_at): return 0)
	# Nobody has taught this player anything yet.
	check(view.on_ground() and here()["can"] and not view.over.bar.visible, "nothing is said about sowing to somebody who knows no seed")
	press(KEY_1)
	check("sea of the living world" in view.said, "and a try says where to learn it: " + view.said)
	check(view.grow.next().is_empty() and "living world" in str(view.grow.waits()), "the card knows it too")
	taught([true, false, false, false])
	check(view.over.bar.visible, "who has read the sea there sees the field")
	press(KEY_1)
	check("lives here" in view.said, "nothing is sown before the ground was asked: " + view.said)
	tend(func(): return here()["lifeless"], 400.0, "three samples say that nothing lives here")
	check(view.known.any(func(n): return n[0] == "Nothing lives here"), "and it stands in the notes")
	again("with the ground asked")
	# Two saves of the same minute, with and without what was sown in it.
	var bare: String = eye.capture_opening_checkpoint()
	view.field()
	var minute := [here()["step"], here()["packs"]]
	check(eye.sim.sow_seed(0), "a seed is sown")
	var sown: String = eye.capture_opening_checkpoint()
	for quote in ["\"", "\\\""]:
		for gap in ["", " "]:
			sown = sown.replace("%spacks%s:%s%s%d%s" % [quote, quote, gap, quote, int(minute[1]) - 1, quote], "%spacks%s:%s%s%d%s" % [quote, quote, gap, quote, int(minute[1]), quote])
	check(eye.restore_opening_checkpoint(bare), "the save without it loads")
	settle()
	view.read_native()
	var without := patches(0)
	check(eye.restore_opening_checkpoint(sown), "the save with it loads")
	view.read_native()
	check(without == 0 and patches(0) > 0 and [here()["step"], here()["packs"]] == minute, "a save shows its own field, not that of the last one: %d, %d" % [without, patches(0)])
	check(eye.restore_opening_checkpoint(bare), "and back again")
	settle()
	tend(func(): return patches(0) >= 9, 400.0, "a first crust is sown where the card says")
	press(KEY_3)
	check("soil" in view.said or "already" in view.said, "grass does not take on bare stone: " + view.said)
	tend(func(): return patches(1) >= 9, 900.0, "moss follows")
	tend(func(): return patches(2) >= 9, 900.0, "and then grass")
	again("with grass")
	var steps := Steps.read(eye)
	check(int(steps["green-ground"]["n"]) == 1, "that something lives there counts as a win")
	# What a tree needs to know about the year was not learned yet.
	check(String(here()["knows"][3]) != "" and String(here()["knows"][4]) != "", "trees are not known yet")
	wait(1.0)
	check("autumn" in str(view.grow.waits()), "the card says what is missing: " + str(view.grow.waits()))
	taught([true, true, true, true])
	tend(func(): return patches(3) >= 6 and patches(4) >= 6, 1500.0, "both kinds of tree are sown")
	again("with young trees")
	tend(func(): return here()["forest"], 1500.0, "and a forest stands there")
	wait(1.0)
	view.land.growth.build_all()
	check(trees_seen() == eye.sim.get_growth_trees(-23, -23, 47).size()/6 and trees_seen() > 40, "every tree is drawn, and only once: %d" % trees_seen())
	check(view.land.growth.grass.size() == 2 and view.land.growth.green > 0.01, "there is grass to be seen")
	check(int(Steps.read(eye)["forest"]["n"]) == 1, "a forest is a win of its own")
	check(view.known.any(func(n): return n[0] == "A forest"), "and a note")
	again("with a forest")
	press(KEY_N)
	check(view.notes.visible and view.notes.list.get_child_count() > 12, "the notes tell what was grown")
	view.notes.close()
	var wood := int(here()["wood"])
	var green := int(here()["green"])
	# Small craft can look at a place from above.
	check(eye.sim.scan_new_site(at, 1, 0.4) and not eye.sim.scan_new_site(at, 1, 1.5) and not eye.sim.scan_new_site((at + 1) % 3, 1, 0.5), "a scan is taken of the world the ship is at")
	check(not eye.sim.get_growth(at, 1).has("finds") and eye.sim.scan_new_site(at, 1, 1.0) and eye.sim.scan_new_site(at, 1, 0.2) and float(eye.sim.get_growth(at, 1)["scanned"]) == 1.0, "what was scanned stays scanned")
	check(eye.sim.get_growth(at, 1)["finds"].size() == 5 and float(eye.sim.get_growth(at, 1)["good_ground"]) > 0.1, "a whole scan shows what there is to find")
	press(KEY_V)
	wait(0.5)
	check(view.choosing() and not view.over.bar.visible and float(eye.sim.get_new_world(at)["sites"][0]["green"]) > 0.0, "it can be seen from orbit")
	var stain: Vector4 = view.globe.paint.get_shader_parameter("grown_0")
	check(stain.w > 0.04, "as a stain on the globe")
	again("with a scan")
	check(eye.sim.cross_to_new_world(at), "home it goes")
	for i in range(900):
		eye.sim.advance_ticks(20000000)
		if i % 90 == 0 and info()["home"] and int(eye.sim.get_growth(at, 0)["green"]) > green + 20:
			break
	check(info()["home"] and int(eye.sim.get_growth(at, 0)["green"]) > green + 20, "and it goes on growing with nobody there: %d squares, then %d" % [green, int(eye.sim.get_growth(at, 0)["green"])])
	again("at home with a forest far away")
	print("GROWING_DONE %d checks, %d failures; %d wood, %d green, %.0f s on screen" % [checks, failures, wood, green, clock])
	eye.queue_free()
	await process_frame
	quit(1 if failures > 0 else 0)

func _find(plates: Array) -> void:
	var a: PackedFloat32Array = plates[0]
	for i in range(0, a.size(), 4):
		if eye.sim.mark_sky(Vector2(a[i], a[i + 1])):
			return

func patches(k: int) -> int:
	return view.grow.patches(k)

func trees_seen() -> int:
	var many := 0
	for block in view.land.growth.groups:
		for node in view.land.growth.groups[block]:
			if node.visibility_range_begin == 0.0:
				many += node.multimesh.instance_count
	return many

## What differs between the ground and the water.
func words() -> RefCounted:
	return view.grow

func next_place(k: int) -> PackedVector2Array:
	return eye.sim.get_growth_next(k)

func next_sample(had: int) -> Vector2:
	return Vector2(0, -400) if had == 1 else Vector2(400, -100)

## Does what the card says, as a player would, until something is so.
func tend(done: Callable, most: float, what: String) -> void:
	var from := clock
	while not done.call() and clock - from < most:
		var g := here()
		if view.fast:
			wait(0.5)
			continue
		var step: Array = words().next()
		if step.is_empty():
			still()
			press(KEY_T)
			wait(0.5)
		elif String(step[1]).begins_with("press "):
			still()
			press(KEY_0 + int(String(step[1]).get_slice(" ", 1)))
			wait(0.1)
		elif "hold still" in String(step[1]) and g["sample_due"]:
			still()
			wait(0.5)
		elif not g["lifeless"]:
			drive(next_sample(int(g["samples"])), 1.0)
		else:
			var k := int(String(step[1]).get_slice("press ", 1).get_slice(" ", 0)) - 1
			var to := next_place(k)
			if not to.is_empty():
				drive(to[0], 1.0)
	still()
	check(done.call(), "%s, within %.0f s. The card: %s. %s" % [what, most, words().next(), here().get("why", [])])
	print("  %s after %.0f s, minute %d" % [what, clock, int(here().get("minutes", 0))])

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
	var at: Vector3 = view.standing()
	var to := place - Vector2(at.x, at.z)
	var off := wrapf(atan2(-to.y, to.x) - float(view.facing()), -PI, PI)
	press(KEY_A, off > 0.10)
	press(KEY_D, off < -0.10)
	press(KEY_W, to.length() > close and absf(off) < 0.6)
	wait(0.2)
