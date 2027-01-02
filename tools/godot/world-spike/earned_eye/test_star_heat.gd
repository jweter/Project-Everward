extends SceneTree
## A great stone holds its heat (docs/STAR_HEAT_MK1.md): its yards slow down, the player has them grow fins,
## and the mirrors catch a hundredth of the star. Through the buttons of the star screen.
const Scene := preload("res://earned_eye/awakening.tscn")
const EMBER := 8
var eye: Node
var desk: CanvasLayer
var checks := 0
var failed := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("STAR_HEAT_CHECK_FAILED ", what)

func far() -> Dictionary:
	return eye.sim.get_works()["station"]["sun"]["swarm"]

func ember() -> Dictionary:
	return far()["stones"][EMBER]

## Time flies until it stops by itself.
func watch() -> String:
	if not desk.watching():
		desk.let_go.pressed.emit()
	for i in range(6000):
		if not eye.time_lapse.active:
			break
		eye.step(0.1)
	check(not eye.time_lapse.active, "time stops by itself")
	desk.refresh()
	return eye.last_command

func forged(change: Callable) -> bool:
	var save: Dictionary = JSON.parse_string(eye.sim.save_json())
	var found := [0]
	_yards(save, func(yards): found[0] += 1; change.call(yards))
	check(found[0] > 0, "the save holds the yards")
	return eye.sim.load_json(JSON.stringify(save, "", true, true))

func _yards(node: Variant, act: Callable) -> void:
	if node is Dictionary:
		if node.has("yards") and node["yards"] is Array:
			act.call(node["yards"])
		for k in node:
			_yards(node[k], act)
	elif node is Array:
		for e in node:
			_yards(e, act)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	eye.terminal.saves.library.dir = "user://test-heat/"
	eye.terminal.saves.library.legacy_path = "user://test-heat/none.json"
	eye.feed.render_target_update_mode = SubViewport.UPDATE_DISABLED
	check(eye.sim.load_json(FileAccess.get_file_as_string("res://earned_eye/heat_save.json")), "the save loads")
	eye.departure_view.resumed = true
	eye.route_optical_power(true)
	eye.terminal.menu.hide()
	eye.sim.keep_station(true)
	eye.step(0.05)
	desk = eye.swarm_desk
	check(desk.open() and desk.view.stones.size() == 10, "the star, and ten stones")
	desk.choose(7)
	check(not desk.fins.visible, "a stone that stays cool asks for no fins")
	desk.choose(EMBER)
	check(desk.send.visible and not desk.send.disabled and desk.facts.text.contains("holds its heat"), "a thousandth of the star pushes a seed there, and the screen warns: " + desk.facts.text)
	desk.send.pressed.emit()
	watch()
	check(float(ember()["way_share"]) >= 1.0, "the yard is there")
	check(desk.fins.visible and desk.fins.disabled and desk.fins.text.begins_with("Cool enough for"), "it says how many yards stay cool: " + desk.fins.text)
	var said := watch()
	check(said.contains("too hot") and eye.time_lapse._heat() == 1 and ember()["hot"] and float(ember()["pace"]) > 0.3, "time stops when they get too hot: " + said)
	check(not desk.fins.disabled and desk.fins.text.begins_with("Grow fins") and desk.advice.text.begins_with("Too hot"), "the way out is a button: " + desk.fins.text)
	var slow := float(ember()["mirrors_in_s"])
	check(slow > 30.0*3600.0, "mirrors alone would take days")
	desk.fins.pressed.emit()
	check(ember()["finning"] and desk.fins.disabled and desk.fins.text.contains("left"), "they grow fins: " + desk.fins.text)
	eye.sim.advance_ticks(5_000_000)
	check(eye.sim.load_json(eye.sim.save_json()) and ember()["finning"] and float(ember()["fins_share"]) > 0.0, "a save keeps fins half grown")
	eye.sim.keep_station(true)
	said = watch()
	check(ember()["hot"] and not ember()["finning"] and float(ember()["yards_share"]) > 0.0039, "four times the yards, until it is hot again: " + said)
	check(float(ember()["mirrors_in_s"]) < 0.3*slow, "and mirrors would take a quarter of the time")
	desk.fins.pressed.emit()
	watch()
	desk.view.read(far())
	desk.view.follow(0.1)
	check(desk.view.stones[EMBER]["fins"].visible and desk.view.stones[0]["fins"] == null, "the fins stand round the stone")
	check(float(ember()["yards_share"]) > 0.015, "sixteen times the first")
	check(not forged(func(y): y[-1]["fins_kg"] = float(y[-1]["fins_kg"])*100.0), "fins that no yards could want are refused")
	check(not forged(func(y): y[0]["fins_kg"] = 1000.0; y[0]["finning"] = false), "and fins on a stone that stays cool")
	check(float(ember()["fins_share"]) > 0.0, "a refused save changes nothing")
	desk.turn.pressed.emit()
	check(not ember()["copying"], "now they make mirrors")
	watch()
	check(ember()["done"] and float(far()["share"]) > 0.01 and int(far()["reached"]) == 5, "more than a hundredth of the star: %f" % float(far()["share"]))
	check(int(eye.achievement_show.Achievements.read(eye)["starlight"]["n"]) == 5, "which is a win")
	desk.refresh()
	check(desk.gain.visible, desk.gain.text)
	check(eye.sim.load_json(eye.sim.save_json()) and ember()["done"], "a save keeps all of it")
	print("STAR_HEAT_%s %d checks, %d failed" % ["PASS" if failed == 0 else "FAIL", checks, failed])
	quit(0 if failed == 0 else 1)
