extends SceneTree
## A ship of 1.2 km (docs/GREAT_SHIPS_MK1.md), from the heart to the day it hangs over the dock. All of it
## through the buttons of the screen, with the star's light from star_save.json on.
const Scene := preload("res://earned_eye/awakening.tscn")
const GreatDesk := preload("res://earned_eye/great_desk.gd")
var eye: Node
var desk: CanvasLayer
var checks := 0
var failed := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("GREAT_SHIP_CHECK_FAILED ", what)

func great() -> Dictionary:
	return eye.sim.get_works()["station"]["sun"]["great"]

func ship() -> Dictionary:
	return great()["ships"][-1]

func until(done: Callable, most := 6000) -> bool:
	for i in range(most):
		if done.call():
			return true
		eye.sim.advance_ticks(20_000_000)
	return false

## As the game does it, until time-lapse stops by itself.
func watch() -> bool:
	for i in range(6000):
		if not eye.time_lapse.active:
			return true
		eye.step(0.1)
	return false

func press(button: Button) -> void:
	check(button.is_visible_in_tree() and not button.disabled, "it can be pressed: " + button.text)
	button.pressed.emit()

func seed_there() -> void:
	check(until(func(): return String(eye.sim.get_works()["station"]["sun"]["swarm"]["blocker"]) == ""), "iron for a seed")
	check(eye.sim.make_at_dock("seed") and until(func(): return eye.sim.get_works()["station"]["sun"]["swarm"]["seed"]), "a seed")
	check(eye.sim.send_seed("pebble"), "it is sent")
	check(until(func(): return float(eye.sim.get_works()["station"]["sun"]["swarm"]["stones"][0].get("yards_share", 0.0)) > 0.02), "yards")
	eye.sim.order_yards("pebble", false)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	eye.terminal.saves.library.dir = "user://test-great/"
	eye.terminal.saves.library.legacy_path = "user://test-great/none.json"
	eye.feed.render_target_update_mode = SubViewport.UPDATE_DISABLED
	check(eye.sim.load_json(FileAccess.get_file_as_string("res://earned_eye/star_save.json")), "the save loads")
	eye.departure_view.resumed = true
	eye.route_optical_power(true)
	eye.terminal.menu.hide()
	eye.sim.keep_station(true)
	eye.step(0.05)
	desk = eye.great_desk
	check(eye.swarm_desk.open() and not eye.swarm_desk.ships.visible and not desk.open(), "nothing of it before there is light for it")
	seed_there()
	check(until(func(): return great()["open"]), "the first mark opens it")
	eye.swarm_desk.refresh()
	press(eye.swarm_desk.ships)
	check(desk.visible and not eye.swarm_desk.visible and desk.form_box.visible and not desk.work_box.visible, "the three forms are there")
	for i in range(3):
		desk.form_buttons[i].pressed.emit()
		for k in range(13):
			desk.view.follow(0.05)
		check(desk.view.hull.form == i and desk.view.hull.nodes.all(func(n): return n != null), "a form is drawn in light: %d" % i)
	check(until(func(): return String(great()["blocker"]) == ""), "iron and heavy metal for a heart: " + String(great()["blocker"]))
	desk.refresh()
	press(desk.make)
	check(String(eye.sim.get_works()["making"]) == "heart" and desk.state.text.contains("makes the heart"), desk.state.text)
	press(desk.let_go)
	check(watch() and great()["heart"] and eye.last_command.contains("ready"), "time stops when it is ready: " + eye.last_command)
	desk.pick_form(0)
	press(desk.send)
	check(ship()["form"] == 0 and desk.work_box.visible and desk.state.text.contains("on its way"), desk.state.text)
	# The choices can be made while it is on its way. First a drawing that cannot fly.
	for i in range(12):
		desk.choose(i)
		desk.kind_buttons[0].pressed.emit()
	check(ship()["orders"].size() == 12 and "power" in ship()["faults"] and "heat" in ship()["faults"] and "engines" in ship()["faults"], "twelve foundries: " + desk.advice.text)
	var plan := [3, 4, 1, 3, 2, 1, 2, 2, 0, 0, 6, 5]
	for i in range(12):
		desk.choose(i)
		if desk.planned(ship(), i) != plan[i]:
			press(desk.kind_buttons[plan[i]])
	check(ship()["faults"].is_empty() and desk.advice.text.contains("it will fly"), "a drawing that flies: %s %s" % [desk.advice.text, ship()["faults"]])
	check(eye.sim.load_json(eye.sim.save_json()) and ship()["orders"].size() == 12 and not ship()["ready"], "a save keeps it")
	eye.sim.keep_station(true)
	press(desk.let_go)
	check(watch() and float(ship()["way_s"]) <= 0.0 and eye.last_command.contains("wakes"), eye.last_command)
	desk.refresh()
	desk.let_go.pressed.emit()
	for i in range(3000):
		if ship()["done"] == 2 and float(ship()["work"]) > 0.5:
			break
		eye.step(0.1)
	check(desk.watching() and ship()["done"] == 2, "one after the other, while time flies")
	desk.refresh()
	for k in range(14):
		desk.view.follow(0.05)
	check(desk.stage.visible and desk.view.blocks.visible and desk.view.hull.shown[2][1] == "grown" and int(desk.view.hull.shown[2][2]) >= 5, "the third grows slice by slice: %s" % [desk.view.hull.shown[2]])
	check(float(great()["study_gain"]) > 0.0, "gardens help at home already")
	var half: String = eye.sim.save_json()
	check(watch() and ship()["done"] == 12 and ship()["ready"], "time stops when all of it stands: " + eye.last_command)
	desk.refresh()
	check(desk.name_row.visible and desk.advice.text.contains("Give it a name"), desk.advice.text)
	# One section built anew: the old one serves until then, and it stays a ship.
	desk.choose(11)
	press(desk.kind_buttons[4])
	check(ship()["done"] == 12 and not ship()["ready"] and desk.place_line.text.contains("anew"), desk.place_line.text)
	press(desk.drop)
	check(ship()["ready"], "taken back")
	check(not eye.sim.great_sets_out("") and not eye.sim.great_sets_out("x".repeat(200)), "no name, no way")
	desk.name_edit.text = "Long Morning"
	press(desk.go)
	check(String(ship()["name"]) == "Long Morning" and not ship()["home"] and desk.told.text.contains("sets out"), desk.told.text)
	press(desk.let_go)
	check(watch() and ship()["home"] and eye.last_command.contains("Look up"), eye.last_command)
	desk.refresh()
	check(desk.state.text.contains("Long Morning") and desk.state.text.contains("building 13%") and desk.heart_row.visible, desk.state.text)
	var won: Dictionary = eye.achievement_show.Achievements.read(eye)
	check(int(won["great-ship"]["n"]) == 1 and String(won["great-ship"]["title"]) == "Long Morning" and int(won["great-section"]["n"]) == 12 and int(won["great-heart"]["n"]) == 1, "it is won")
	press(desk.look)
	check(not desk.visible and not eye.swarm_desk.visible and eye.free_flight.great_view(), "seen from the dock")
	eye.free_flight.next_eye()
	check(not eye.free_flight.great_view() and desk.open(), "and back to your own eye")
	# Escape goes back the way one came; the ship hangs in the sky.
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	desk._input(event)
	check(not desk.visible and eye.swarm_desk.visible, "back at the star")
	eye.swarm_desk.close()
	for i in range(16):
		eye.step(0.05)
	var sky: Array = eye.free_flight.great_ships
	check(sky.size() == 1 and sky[0].nodes.all(func(n): return n != null) and absf(sky[0].position.length() - 3200.0) < 1.0, "it is there, 3 km off")
	check(eye.sim.load_json(eye.sim.save_json()) and ship()["home"] and String(ship()["name"]) == "Long Morning", "a save keeps it all")
	check(eye.sim.load_json(half) and ship()["done"] == 2 and float(ship()["work"]) > 0.5, "and one half built")
	for i in range(3):
		eye.step(0.05)
	check(eye.free_flight.great_ships.is_empty(), "an older save has no ship in the sky")
	if OS.get_environment("KEEP") != "":
		FileAccess.open(OS.get_environment("KEEP"), FileAccess.WRITE).store_string(half)
	print("GREAT_SHIP_%s %d checks, %d failed" % ["PASS" if failed == 0 else "FAIL", checks, failed])
	quit(0 if failed == 0 else 1)
