extends SceneTree
## Round the star itself (docs/STAR_SWARM_MK1.md): a seed is made and sent, its yards double while time
## flies, and the player says when they begin to make mirrors. All of it through the buttons of the screen.
const Scene := preload("res://earned_eye/awakening.tscn")
const SwarmDesk := preload("res://earned_eye/swarm_desk.gd")
var eye: Node
var checks := 0
var failed := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("STAR_SWARM_CHECK_FAILED ", what)

func far() -> Dictionary:
	return eye.sim.get_works()["station"]["sun"]["swarm"]

func stone(i: int) -> Dictionary:
	return far()["stones"][i]

func until(done: Callable, most := 4000) -> bool:
	for i in range(most):
		if done.call():
			return true
		eye.sim.advance_ticks(20_000_000)
	return false

func press(code: int) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	eye.swarm_desk._input(event)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	eye.terminal.saves.library.dir = "user://test-star/"
	eye.terminal.saves.library.legacy_path = "user://test-star/none.json"
	eye.feed.render_target_update_mode = SubViewport.UPDATE_DISABLED
	check(eye.sim.load_json(FileAccess.get_file_as_string("res://earned_eye/star_save.json")), "the save loads")
	eye.departure_view.resumed = true
	eye.route_optical_power(true)
	eye.terminal.menu.hide()
	eye.sim.keep_station(true)
	eye.step(0.05)
	var desk: CanvasLayer = eye.swarm_desk
	eye.open_center()
	eye.center_desk.refresh()
	var door: Button = eye.center_desk.light["star"]
	check(door.visible and eye.center_desk.light["far"].text.contains("A seed"), "the sun station's card leads to the star")
	door.pressed.emit()
	check(desk.visible and not eye.center_desk.visible and desk.view.stones.size() == 8, "the star is there, and eight stones")
	check(desk.line.text.contains("383 million billion GW") and not desk.gain.visible, "it says what the star gives: " + desk.line.text)
	check(until(func(): return String(far()["blocker"]) == ""), "there is enough for a seed")
	desk.refresh()
	check(desk.make.visible and not desk.make.disabled and desk.make.text.contains("400 kg of iron"), "the button says what a seed takes")
	desk.make.pressed.emit()
	check(String(eye.sim.get_works()["making"]) == "seed" and desk.seed_line.text.begins_with("The dock makes it"), "the dock makes it")
	# Time flies with the star in sight, and stops by itself.
	desk.let_go.pressed.emit()
	check(desk.watching() and desk.let_go.text.begins_with("Stop"), "time flies: " + eye.last_command)
	check(watch() and far()["seed"] and not desk.watching() and desk.visible, "it stops when the seed is ready")
	desk.refresh()
	check(not desk.make.visible and desk.seed_line.text.contains("ready"), "and the screen says so")
	desk.choose(2)
	check(desk.send.disabled and desk.send.text.contains("First catch one part in 50 billion"), "a far stone says what it needs: " + desk.send.text)
	desk.choose(0)
	check(not desk.send.disabled, "the first is open")
	desk.send.pressed.emit()
	check(stone(0)["sent"] and not desk.send.visible and desk.ore_line.text.contains("on its way"), "it is on its way")
	check(eye.sim.load_json(eye.sim.save_json()) and stone(0)["sent"], "a save keeps it")
	eye.sim.keep_station(true)
	desk.let_go.pressed.emit()
	check(watch() and float(stone(0)["way_share"]) >= 1.0 and not desk.watching(), "time stops when it is there")
	check(int(eye.achievement_show.Achievements.read(eye)["star-yard"]["n"]) == 1, "the first yard is a win")
	desk.refresh()
	check(desk.orders.visible and desk.copy.button_pressed, "a yard makes yards first: " + desk.ore_line.text)
	desk.let_go.pressed.emit()
	for i in range(2000):
		if float(stone(0)["yards_share"]) > 0.05:
			break
		eye.step(0.1)
	check(desk.watching() and float(stone(0)["yards"]) > 1000.0, "they double and double while time flies")
	desk.turn.pressed.emit()
	check(desk.watching() and not stone(0)["copying"], "the order changes without stopping time")
	check(watch() and stone(0)["done"], "and time stops when the stone is used up")
	desk.refresh()
	var show: CanvasLayer = eye.achievement_show
	show.place()
	check(Rect2(show.banner.position, show.banner.size).get_center().x < 420.0, "what is won is told at the left, off the buttons")
	check(float(stone(0)["mirrors_share"]) > 0.9 and desk.ore_line.text.contains("Every bit of it is used"), "most of it flies as mirrors")
	check(desk.gain.visible and desk.gain.text.contains("28% faster"), "all work goes faster: " + desk.gain.text)
	desk.view.read(far())
	desk.view.follow(0.1)
	check(desk.view.stones[0]["glints"].multimesh.visible_instance_count > 100 and desk.view.stones[0]["beam"].visible, "the mirrors and their light can be seen")
	check(int(eye.achievement_show.Achievements.read(eye)["starlight"]["n"]) == 1, "more light than all of Earth uses is a win")
	check(String(stone(2)["blocker"]) == "Make a seed at the dock first", "the next stones are open now")
	press(KEY_ESCAPE)
	eye.step(0.05)
	check(not desk.visible and eye.free_flight.belt != null, "back at the station")
	eye.free_flight.belt.follow(1e-6, Vector3(0.6, 0.2, 0.7).normalized(), eye.camera)
	check(eye.free_flight.belt.visible and float(eye.free_flight.belt.material_override.get_shader_parameter("grown")) > 0.6, "and the glitter stands in the sky")
	check(eye.sim.load_json(eye.sim.save_json()) and stone(0)["done"] and float(far()["gain"]) > 0.27, "a save keeps all of it")
	check(SwarmDesk.part(1e-3) == "one part in 1,000" and SwarmDesk.part(0.0) == "nothing" and SwarmDesk.big(3.2e6) == "3.2 million" and SwarmDesk.watts(2.0e13) == "20 thousand GW", "numbers in words")
	print("STAR_SWARM_%s %d checks, %d failed" % ["PASS" if failed == 0 else "FAIL", checks, failed])
	quit(0 if failed == 0 else 1)

## As the game does it, until time-lapse stops by itself.
func watch() -> bool:
	for i in range(4000):
		if not eye.time_lapse.active:
			return true
		eye.step(0.1)
	return false
