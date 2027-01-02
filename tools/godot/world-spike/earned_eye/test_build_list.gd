extends SceneTree
## The build list (docs/BUILD_LIST_MK1.md): the player plans the station, the dock builds it one after
## the other, and the freighters fetch what is short. All of it through the buttons of the screen.
const Scene := preload("res://earned_eye/awakening.tscn")
var eye: Node
var checks := 0
var failed := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("BUILD_LIST_CHECK_FAILED ", what)

func works() -> Dictionary:
	return eye.sim.get_works()

func items() -> Array:
	return works()["build_list"]["items"].map(func(x): return x["what"])

func run_time(done: Callable, most := 4000) -> bool:
	for i in range(most):
		if done.call() or not eye.time_lapse.active:
			return done.call()
		eye.step(0.05)
	return false

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	eye.terminal.saves.library.dir = "user://test-list/"
	eye.terminal.saves.library.legacy_path = "user://test-list/none.json"
	eye.feed.render_target_update_mode = SubViewport.UPDATE_DISABLED
	check(eye.sim.load_json(FileAccess.get_file_as_string("res://earned_eye/told_save.json")), "the save loads")
	eye.departure_view.resumed = true
	eye.route_optical_power(true)
	eye.terminal.menu.hide()
	eye.sim.keep_station(true)
	eye.step(0.05)
	for i in range(4000):
		if eye.sim.make_at_dock("center"):
			break
		eye.sim.advance_ticks(20_000_000)
	for i in range(400):
		if int(works()["center"]["level"]) == 1:
			break
		eye.sim.advance_ticks(20_000_000)
	check(int(works()["center"]["level"]) == 1 and works()["build_list"]["open"], "the first control center opens the list")
	eye.open_center()
	eye.center_desk.refresh()
	check(eye.center_desk.list_go.visible and eye.center_desk.list_go.text == "Plan your station", "the control center leads to the plan")
	eye.center_desk.list_go.pressed.emit()
	var desk: CanvasLayer = eye.plan_desk
	check(desk.visible and not eye.center_desk.visible and desk.empty.visible and not desk.work.visible, "an empty list says what it is for")
	var places := int(works()["station"]["places_most"]) - int(works()["station"]["modules"].size())
	for what in ["foundry", "center", "laboratory"]:
		desk.adds[what].pressed.emit()
		await process_frame
	check(items() == ["foundry", "center", "laboratory"] and desk.rows.size() == 3, "what is chosen is on the list")
	check(desk.view.drawn.size() == 3 and desk.view.drawn.all(func(d): return d.has("at")) and places >= 2, "and hangs at the station in light")
	check(desk.rows[1]["name"].text.contains("Level %d" % (int(works()["center"]["level"]) + 1)), desk.rows[1]["name"].text)
	desk.view.follow(1.0)
	for i in range(3):
		var at: Vector2 = desk.view.seen(i)
		check(at.x > 20.0 and at.x < 820.0 and at.y > 30.0 and at.y < 700.0, "in sight, left of the panel: %d at %s" % [i, at])
	desk.rows[2]["up"].pressed.emit()
	check(items() == ["foundry", "laboratory", "center"] and desk.rows[0]["up"].disabled, "sooner")
	desk.rows[2]["off"].pressed.emit()
	check(items() == ["foundry", "laboratory"] and desk.view.drawn.size() == 2, "and off the list")
	check(desk.state.text.contains("Nothing on it is being built") and not desk.let_go.visible, desk.state.text)
	var copy: String = eye.sim.save_json()
	check(copy.contains("build_list") and eye.sim.load_json(copy) and items().size() == 2, "it is in the save")
	eye.sim.keep_station(true)
	# Now the dock and the freighters do it.
	desk.work.pressed.emit()
	check(works()["build_list"]["working"] and desk.let_go.visible, "it begins: " + desk.state.text)
	desk.let_go.pressed.emit()
	check(desk.watching(), "time goes by: " + desk.state.text)
	check(run_time(func():
		return works()["making"] == "foundry" or items() == ["laboratory"]), "the dock takes up the first: " + eye.last_command)
	run_time(func(): return works()["station"]["adrift"] == "foundry")
	check(works()["station"]["adrift"] == "foundry", "it is made: " + eye.last_command)
	for i in range(3):
		eye.step(0.05)
	check(not eye.time_lapse.active and eye.last_command.contains("K: bring it to its place"), "then the player is needed: " + eye.last_command)
	desk.refresh()
	check(desk.state.text.contains("out of the dock") and desk.visible and items() == ["laboratory"], desk.state.text)
	eye.sim.send_tug()
	desk.refresh()
	check(desk.let_go.visible and desk.state.text.contains("The tug brings it"), desk.state.text)
	desk.let_go.pressed.emit()
	for i in range(4000):
		if not eye.time_lapse.active:
			break
		eye.step(0.05)
	desk.refresh()
	check(desk.state.text.contains("Level 2 of the control center opens the next place. Put it on the list before"), "it says what is missing: " + desk.state.text)
	desk.adds["center"].pressed.emit()
	desk.rows[1]["up"].pressed.emit()
	check(items() == ["center", "laboratory"], "the level comes first")
	# Freighters at rest go for what is short by themselves, and keep their own orders.
	for i in range(works()["freighters"].size()):
		eye.sim.order_freight(i, -1)
	for i in range(3000):
		if works()["freighters"].all(func(f): return f["leg"] == "home"):
			break
		eye.sim.list_work(false)
		eye.sim.advance_ticks(20_000_000)
	eye.sim.list_work(true)
	desk.refresh()
	desk.let_go.pressed.emit()
	check(run_time(func(): return works()["freighters"].any(func(f): return f["leg"] == "out" and int(f["bound"]) == -1), 8000), "a resting freighter sets off: %s %s" % [eye.last_command, works()["freighters"]])
	desk.refresh()
	check(int(works()["build_list"]["lent"]) > 0, "it is lent to the list")
	check(run_time(func(): return works()["station"]["adrift"] == "laboratory", 12000), "the second follows by itself: " + eye.last_command + " / " + desk.state.text)
	check(items().is_empty(), "nothing is left")
	for i in range(8):
		desk.adds["hangar" if i < 4 else "center"].pressed.emit()
	check(items().size() == 8 and desk.adds["hangar"].disabled and desk.adds["center"].disabled and desk.limit.text.contains("eight"), "no more than eight")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	desk._input(escape)
	check(not desk.visible and eye.center_desk.visible and eye.center_desk.list_go.text.contains("8 to come"), "Esc goes back: " + eye.center_desk.list_go.text)
	print("BUILD_LIST_%s %d checks, %d failed" % ["PASS" if failed == 0 else "FAIL", checks, failed])
	eye.queue_free()
	await process_frame
	quit(1 if failed else 0)
