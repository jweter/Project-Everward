extends SceneTree
## Other Stars Mk I in the game (docs/OTHER_STARS_MK1.md): a world is found in the light of a star by
## folding it, a sail is made petal by petal, the ship sleeps its way across, lives from a stone beside
## the new sun, lands on a world there, and comes home to worlds that went on without it. Every stage
## is saved and loaded. With --keep, the game is also written down at every stage, for pictures.
const Scene = preload("res://earned_eye/awakening.tscn")
const Achievements = preload("res://earned_eye/achievements.gd")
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
		printerr("STARS_FAIL ", label)

func press(code: int) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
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

func stars() -> Dictionary:
	return eye.sim.get_stars()

func info() -> Dictionary:
	return eye.sim.get_new_worlds()

func until(done: Callable, most: float, what: String) -> void:
	var from := clock
	while not done.call() and clock - from < most:
		wait(0.5)
	check(done.call(), "%s, within %.0f s" % [what, most])

## Time beside the dock, or beside a stone, without drawing any of it.
func let_pass(done: Callable, most: int, what: String) -> void:
	eye.sim.keep_station(true)
	var i := 0
	while i < most and not done.call() and failures == 0:
		eye.sim.advance_ticks(20000000)
		i += 1
	eye.sim.keep_station(false)
	check(done.call(), "%s (%.1f hours)" % [what, i*20.0/3600.0])

func settle() -> void:
	eye.departure_view.resumed = true
	eye.route_optical_power(true)
	eye.terminal.menu.hide()
	for one in ["shown_lit", "shown_awake", "shown_gone"]:
		eye.departure_view.set(one, true)
	wait(0.5)

func again(where: String) -> void:
	var saved: String = eye.capture_opening_checkpoint()
	var json: String = eye.sim.save_json()
	check(eye.sim.load_json(json) and eye.sim.save_json() == json, "the game saves and loads " + where)
	check(saved != "" and eye.restore_opening_checkpoint(saved), "the save in the menu loads " + where)
	settle()
	if "--keep" in OS.get_cmdline_user_args():
		var f := FileAccess.open("user://star-%s.json" % where.replace(" ", "-"), FileAccess.WRITE)
		f.store_string(json)

## What goes round this sun, found without the screens: those have their own test.
func search(many: int) -> void:
	for n in range(many):
		if int(info()["found"]) >= int(info()["most"]) or not eye.sim.open_sky():
			return
		var h: Vector3 = eye.sim.get_sky_hint(0.13)
		var before := int(info()["found"])
		for p in eye.sim.get_sky_plates():
			for i in range(0, p.size(), 4):
				if int(info()["found"]) == before and Vector2(p[i], p[i + 1]).distance_to(Vector2(h.x, h.y)) < h.z:
					eye.sim.mark_sky(Vector2(p[i], p[i + 1]))

func visit(world: int, site: int) -> void:
	let_pass(func(): return String(eye.sim.get_new_world(world)["blocker"]) == "", 9000, "there is gas and iron for world %d: %s" % [world, eye.sim.get_new_world(world)["blocker"]])
	check(eye.sim.cross_to_new_world(world), "the ship leaves for it")
	while info()["stage"] == "out":
		eye.sim.advance_ticks(20000000)
	check(eye.sim.go_to_new_site(site), "a lander goes down")
	for i in range(8000):
		if info()["down"]:
			break
		eye.sim.advance_ticks(5000000)
	wait(1.0)
	check(eye.new_view.on_ground() and not view.showing and eye.new_view.showing, "the rover has the picture")

func back() -> void:
	check(eye.sim.leave_new_site() and eye.sim.cross_to_new_world(int(info()["at"])), "the ship flies back")
	while not info()["home"]:
		eye.sim.advance_ticks(20000000)
	wait(0.5)

## The way a player does it: slide along, stop where it is sharpest, and go over that place again slowly.
func fold() -> float:
	var at := 0.0
	var best := 0.0
	var slider: HSlider = desk.slider
	var t := slider.min_value
	while t <= slider.max_value:
		slider.value = t
		if desk.sharp > best*(1.0 if t < at*1.8 else 0.85):
			best = desk.sharp
			at = t
		t += 0.05
	return at

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	view = eye.star_view
	desk = eye.star_desk
	check(eye.sim.load_json(FileAccess.get_file_as_string("res://earned_eye/told_save.json")), "the game loads")
	settle()
	check(not stars()["open"] and not desk.able(), "nobody speaks of other stars before a world of this one was walked on")
	search(2)
	visit(0, 0)
	back()
	check(stars()["open"] and stars()["home"], "after the first landing the stars are there")
	press(KEY_J)
	var row: Dictionary = eye.voyage_desk.star_row
	check(eye.voyage_desk.visible and row["box"].visible and not row["go"].disabled, "the list of places to go has them")
	row["go"].pressed.emit()
	check(desk.visible and not eye.voyage_desk.visible and desk.stars.size() >= 3, "and opens the map: %d stars" % desk.stars.size())
	check(desk.stars.all(func(s): return float(s["ly"]) <= float(desk.info["reach_ly"]) and int(s["index"]) == -2), "all in reach, and none watched")
	check(desk.go_button.disabled and "light" in desk.road.text, "nobody goes to a light without knowing of a world: " + desk.road.text)
	# One star after the other, until something passes in front of one.
	var k := -1
	var quiet := 0
	for i in range(desk.stars.size()):
		desk.choose(i)
		desk.watch()
		if not desk.steady:
			k = i
			break
		quiet += 1
		check("steady" in desk.told.text, "a quiet star says so")
		desk.back()
	check(k >= 0, "one of them has a world that passes in front of it, after %d quiet ones" % quiet)
	desk.slider.value = desk.slider.min_value
	check(not desk.mark() and desk.told.text != "", "a wrong fold is no world: " + desk.told.text)
	check(desk.hint() == 0.0, "nothing is given away at first")
	var right := fold()
	desk.slider.value = right*0.5 if right*0.5 > desk.slider.min_value else desk.slider.min_value + 0.4
	check(not desk.mark(), "nor is half of it: " + desk.told.text)
	for i in range(80):
		desk._process(0.05)
	check(desk.hint() > 0.0 and absf(desk.hint() - right) < 0.11, "who cannot find it is shown where to look: %.2f, %.2f" % [desk.hint(), right])
	desk.slider.value = right
	check(desk.mark() and "world" in desk.told.text, "the right one is: " + desk.told.text)
	var target: Vector4i = desk.star()["key"]
	check(int(desk.star()["index"]) == 0 and int(desk.star()["found"]) == 1, "and it is on the map")
	while not desk.steady and desk.watching:
		desk.slider.value = fold()
		if not desk.mark():
			break
	desk.back()
	check(desk.visible and not desk.watching and "petals" in desk.road.text, "now only the sail is missing: " + desk.road.text)
	desk.close()
	again("with a world found in a star")
	desk.open()
	check(desk.star()["key"] == target, "the map opens on the star that waits")
	check(not desk.sail_button.disabled or "iron" in desk.sail_words.text or "dock" in desk.sail_words.text, "the sail says what it needs: " + desk.sail_words.text)
	desk.close()
	for p in range(6):
		let_pass(func(): return String(stars()["sail_blocker"]) == "", 9000, "there is iron for petal %d: %s" % [p + 1, stars()["sail_blocker"]])
		desk.open()
		desk.make_petal()
		desk.close()
	check(int(stars()["sail"]) == 6 and Achievements.read(eye)["star-sail"]["n"] == 1, "the sail is whole, and that is something to be proud of")
	again("with a sail")
	let_pass(func(): return String(stars()["stars"].filter(func(s): return s["key"] == target)[0]["blocker"]) == "", 400, "the ship can go")
	desk.open()
	check(not desk.go_button.disabled, "the button is there: " + desk.road.text)
	desk.go()
	check(desk.visible and not stars()["asleep"] and "years" in desk.go_button.text, "it asks once more: " + desk.go_button.text)
	var found_before := int(info()["found_all"])
	desk.go()
	wait(1.0)
	check(stars()["asleep"] and not desk.visible and view.busy() and eye.away_view() == view and "ASLEEP" in view.phase(), "the ship sleeps: " + view.phase())
	check(view.showing and eye.image.texture == view.view.get_texture() and view.over.visible, "and the picture is that of the sail")
	check(not eye.markers.visible and not eye.free_flight.marks.visible, "with nothing of the moon marked in it")
	check(int(info()["found_all"]) == found_before and int(info()["landed"]) == 1, "nothing that was done before is forgotten")
	press(KEY_J)
	press(KEY_K)
	check(not desk.visible and not eye.new_world_desk.visible, "nothing can be chosen while it sleeps")
	until(func(): return view.share() > 0.25, 60.0, "a quarter of the way")
	check(view.year() > 50 and view.prompt() != "", "years have gone by: %d, %s" % [view.year(), view.prompt()])
	again("between the stars")
	check(view.busy() and view.under_way(), "it still sleeps after loading")
	press(KEY_T)
	until(func(): return not view.under_way(), 90.0, "the whole way takes no patience")
	wait(0.5)
	check(view.busy() and view.showing and not view.fast and view.over.title_s > 0.0 and "BESIDE" in view.phase(), "the new sun is there, with its name: " + view.phase())
	check(int(stars()["been"]) == 1 and Achievements.read(eye)["first-star"]["n"] == 1, "it is the first")
	check(int(info()["found"]) >= 1 and not info()["our_sun"], "the world seen from afar is on its chart")
	check("press" in next().to_lower(), "the card says what to do: " + next())
	again("beside another sun")
	var ready: bool = view.guide.ready() >= 0
	press(KEY_T)
	check(view.fast, "time can be let go")
	wait(3.0)
	if ready:
		press(KEY_C)   # what came from home was enough, so nothing is waited for
	until(func(): return not view.fast, 120.0, "and stops by itself when a world can be gone to")
	print("STARS_NOTE ready on arrival: %s, %.0f kg of gas, %.0f kg of iron" % [ready, float(info()["gas_kg"]), float(info()["own_iron_kg"])])
	check("press J" in next(), "which the card says: " + next())
	press(KEY_J)
	check(eye.new_world_desk.visible, "J opens the worlds of this sun")
	eye.new_world_desk._search(false)
	check("YOUR SUN" not in eye.new_world_desk.title.text, "under its name: " + eye.new_world_desk.title.text)
	eye.new_world_desk.to_stars()
	check(desk.visible and desk.stars.any(func(s): return s["ours"]), "from there the other stars, and ours among them")
	check(desk.stars.all(func(s): return s["ours"] or int(s["index"]) != 0), "but not the one the ship is at")
	desk.close()
	visit(0, 1)
	check(eye.new_view.world["sun"]["heat_k"] == stars()["here"]["heat_k"], "its sky has the light of its own sun")
	check(int(info()["landed"]) == 2, "landings are counted over all suns")
	again("on a world of another sun")
	check(eye.new_view.on_ground(), "the rover still stands there")
	back()
	check(view.busy() and view.showing, "and the ship is beside its sun again")
	check(String(stars()["stars"].filter(func(s): return s["ours"])[0]["blocker"]) == "", "the way home is open")
	desk.open()
	for i in range(desk.stars.size()):
		if desk.stars[i]["ours"]:
			desk.choose(i)
	desk.go()
	desk.go()
	check(stars()["asleep"], "the ship goes home")
	wait(1.0)
	press(KEY_T)
	until(func(): return not view.busy(), 120.0, "and comes home")
	wait(0.5)
	check(stars()["home"] and info()["our_sun"] and int(info()["found"]) == 2 and int(info()["landed"]) == 2, "to the worlds it knew")
	check(not view.showing and not view.over.visible and eye.image.texture == eye.feed.get_texture(), "the picture is the ship's own again")
	check("years" in eye.last_command, "it says how long it was: " + eye.last_command)
	again("home again")
	print("STARS_%s checks=%d failures=%d" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(1 if failures else 0)
