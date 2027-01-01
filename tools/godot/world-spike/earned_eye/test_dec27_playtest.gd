extends "res://earned_eye/test_short_road.gd"
## What the owner ran into on December 27 (docs/OWNER_PLAYTEST_2026-12-27_REMEDIATION.md),
## each from a save the automatic game made. Nothing here is the owner's own data.
const ORBIT_SAVE := "res://earned_eye/orbit_save.json"
const RockOutline = preload("res://earned_eye/building_outline.gd")
const ShedView = preload("res://earned_eye/shed_view.gd")
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		fail(label)

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	await process_frame
	await process_frame
	t = eye.terminal
	r = t.recovery
	if load_save(FileAccess.get_file_as_string(STRIP_SAVE), "the whole wreck"):
		one_list()
		await feed_rests()
	if load_save(FileAccess.get_file_as_string(TANK_SAVE), "every launch part cast"):
		beside_a_rock()
	outlines()
	await shed()
	in_orbit()
	print("DEC27_PASS checks=%d" % checks if failures == 0 else "DEC27_FAIL %d of %d" % [failures, checks])
	quit(1 if failures > 0 else 0)

## The list of pieces is kept, and is new the moment a piece comes loose or is taken in.
func one_list() -> void:
	var before: Array = r.sources()
	check(is_same(before, r.sources()), "the list of pieces is not built twice for one picture")
	check(before == r.sources_for(eye.sim), "the kept list is the one the simulation gives")
	var stamp: int = eye.sim.get_piece_stamp()
	settle(1.0)
	check(stamp == eye.sim.get_piece_stamp(), "time alone does not make a new list")

## Behind the onboard computer the eye draws now and then, and goes on as soon as it closes.
func feed_rests() -> void:
	t.menu.show()
	eye.running = true
	var drawn := 0
	for i in 60:
		eye._process(1.0/60.0)
		if eye.feed.render_target_update_mode != SubViewport.UPDATE_DISABLED:
			drawn += 1
	check(drawn >= 1 and drawn <= 12, "the world is drawn %d times in 60 pictures behind the menu" % drawn)
	t.menu.hide()
	eye._process(1.0/60.0)
	check(eye.feed.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "the eye is live again when the menu closes")
	t.menu.show()
	eye._process(1.0/60.0)
	eye.running = false
	eye._process(1.0/60.0)
	check(eye.feed.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "standing still hands the eye back")

## Near a crag both F and G drill, and Recovery shows the crag in place of the loose specimens.
func beside_a_rock() -> void:
	t.menu.hide()
	var rock := ""
	for place in r.jose_places():
		if String(place.get("id", "")).begins_with("crash-crag-") and r.jose_refusal(place).is_empty():
			rock = place["id"]
			break
	check(rock != "", "José can drive to a crag: %s" % [r.jose_places().map(func(p): return [p.get("id", ""), r.jose_refusal(p)])])
	if rock == "":
		return
	r.select_jose_place(r.jose_index(rock))
	r.toggle_jose()
	for i in 6000:
		eye.step(0.1)
		if not r.jose_engaged:
			break
	settle(1.0)
	t.show_module("Recovery")
	check(r.floor_rock().get("id", "") == rock, "the crag is the nearest rock")
	check(r.beside.visible and not r.plot.visible and not r.beside.near.is_empty(), "Recovery shows the crag beside the probe")
	check(not r.rock_order().is_empty() and r.beside.button.text.begins_with(r.rock_order()["text"]), "its button says what F does: " + r.beside.button.text)
	t.menu.hide()
	check(r.basin_prompt().contains("F: "), "the eye's line offers it: " + r.basin_prompt())
	var had: float = eye.sim.get_outcrop(rock)["drilled_kg"]
	for press in 3:
		var key := InputEventKey.new()
		key.keycode = KEY_G
		key.pressed = true
		eye._unhandled_key_input(key)
		for i in 3000:
			eye.step(0.1)
			if i > 5 and not r.jose_engaged and r.state in ["idle", "complete", "blocked"] and eye.sim.get_outcrop_job().is_empty():
				break
		settle(1.0)
	check(eye.sim.get_outcrop(rock)["drilled_kg"] > had, "G drills it: %s %s" % [r.rock_order(), r.survey_result])

## The plan of the round storage bin is round, not a box.
func outlines() -> void:
	var shape: Dictionary = RockOutline.new(eye.crash_site).shape("crash-cache-a")
	check(shape.get("loops", []).size() == 2 and shape["loops"][0].size() >= 8, "the bin's foot is round: %d corners" % (shape["loops"][0].size() if not shape.get("loops", []).is_empty() else 0))

## The dead engine hangs on the hull until it is cut, falls while an outside eye watches, and is then the hulk on the floor.
func shed() -> void:
	if not load_save(FileAccess.get_file_as_string(STRIP_SAVE), "the whole wreck again"):
		return
	settle(1.0)
	t.menu.hide()
	var burden = eye.hull_burden
	var view = eye.get_children().filter(func(child): return child.get_script() == ShedView)[0]
	check(burden.parts.values().all(func(p): return p["state"] == "hung" and p["node"].visible), "all three sections hang on the wreck")
	# The real cut ends here only after minutes of work, so the screen is told of it.
	var id := "main-engine"
	eye.wreck_salvage.hulks[id]["at"] = Vector3(2.6, -3.75, 4.4)
	eye.wreck_salvage.hulks[id]["root"].position = Vector3(2.6, -3.75, 4.4)
	var core := func(cut: Array) -> Dictionary: return {"cutting":"", "progress":0.0, "sections":burden.parts.keys().map(func(one): return {"id":one, "stripped":one in cut})}
	burden.sync(core.call([id]), true)
	check(burden.waiting() == id, "a cut section waits for someone to watch it fall")
	eye.set_process(false)
	eye.running = true
	view._process(0.01)
	check(view.id == id and not eye.running and view.camera.is_current(), "the outside eye opens, and the game waits")
	for i in 200:
		view._process(0.05)
		burden._process(0.05)
		if view.id == "":
			break
	check(view.id == "" and eye.running and burden.parts[id]["state"] == "gone" and eye.wreck_salvage.falling.is_empty(), "it ends by itself, and the section lies on the floor")
	check(view.line.text.contains("You weigh"), "it says what you weigh now")
	eye.running = false
	eye.set_process(true)
	await process_frame

func in_orbit() -> void:
	check(eye.sim.load_json(FileAccess.get_file_as_string(ORBIT_SAVE)), "the game saved in orbit loads")
	eye.route_optical_power(true)
	t.menu.hide()
	settle(1.0)
	var flight = eye.free_flight
	# Space and B belong to flying here: neither loads an older game (PR 774).
	var saved: int = eye.sim.get_tick()
	for code in [KEY_SPACE, KEY_B]:
		var key := InputEventKey.new()
		key.keycode = code
		key.pressed = true
		eye._unhandled_key_input(key)
		key = key.duplicate()
		key.pressed = false
		eye._unhandled_key_input(key)
		settle(0.5)
	check(eye.sim.get_tick() > saved and not flight.info.is_empty(), "Space and B never go back to an older save")
	if eye.departure_view.asking():
		eye.departure_view.stay.pressed.emit()
	# The keys José holds are not the player's: they go when the player takes over.
	flight.jose.on = true
	flight.held = {KEY_W:true}
	flight.key(KEY_A, true)
	check(not flight.jose.on and flight.held.keys() == [KEY_A], "a flying key takes over from José, and his own keys are let go")
	flight.key(KEY_A, false)
	check(flight.held.is_empty(), "and nothing goes on pushing afterwards")
	flight.jose.on = true
	flight.held = {KEY_W:true}
	flight.aim = Vector2(0.2, 0.0)
	flight.steer(eye.sim)
	check(not flight.jose.on and flight.held.is_empty(), "the mouse takes over the same way")
	flight.let_go()
	# The fixture is still in two halves, so José says why he waits.
	check(not flight.whole() and flight.jose.toggle(flight).contains("one hull") and not flight.jose.on, "José waits until the hull is whole")
