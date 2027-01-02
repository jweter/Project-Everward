extends SceneTree
## Mirrors become a lens that pushes a star sail (docs/STAR_BEAM_MK1.md), through the buttons of the star screen.
const Scene := preload("res://earned_eye/awakening.tscn")
var eye: Node
var desk: CanvasLayer
var checks := 0
var failed := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("STAR_BEAM_CHECK_FAILED ", what)

func far() -> Dictionary:
	return eye.sim.get_works()["station"]["sun"]["swarm"]

func lens() -> Dictionary:
	return far()["lens"]

func watch() -> String:
	if not desk.watching():
		desk.let_go.pressed.emit()
	for i in range(3000):
		if not eye.time_lapse.active:
			break
		eye.step(0.1)
	check(not eye.time_lapse.active, "time stops by itself")
	desk.refresh()
	return eye.last_command

func load_game(file: String) -> void:
	check(eye.sim.load_json(FileAccess.get_file_as_string("res://earned_eye/%s.json" % file)), "the save loads")
	eye.departure_view.resumed = true
	eye.route_optical_power(true)
	eye.terminal.menu.hide()
	eye.sim.keep_station(true)
	eye.step(0.05)

func forged(rings: int) -> bool:
	var save: String = eye.sim.save_json()
	var find := RegEx.create_from_string("(\"lens\"\\s*:\\s*)\"\\d\"")
	check(find.search(save) != null, "the save holds the lens")
	return eye.sim.load_json(find.sub(save, "$1\"%d\"" % rings))

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	eye.terminal.saves.library.dir = "user://test-beam/"
	eye.terminal.saves.library.legacy_path = "user://test-beam/none.json"
	eye.feed.render_target_update_mode = SubViewport.UPDATE_DISABLED
	load_game("star_save")
	desk = eye.swarm_desk
	check(desk.open() and not desk.beam.visible, "no word of a beam before there is a mirror")
	check(not eye.sim.grow_lens(), "and none can be made")
	desk.close()
	load_game("heat_save")
	check(desk.open() and desk.beam.visible and not desk.beam_card.visible, "with mirrors there is a button for it")
	desk.beam.pressed.emit()
	check(desk.beam_card.visible and not desk.orders.visible and not desk.ore.visible, "its card takes the place of the stone's")
	check(not desk.lens_make.disabled and desk.lens_cost.text.contains("2%"), "it says what a lens would do: " + desk.lens_cost.text + " / " + desk.lens_make.text)
	var caught := float(far()["share"])
	desk.lens_make.pressed.emit()
	check(float(lens()["left_s"]) > 0.0 and desk.lens_make.disabled and float(far()["share"]) < caught, "mirrors leave for it, and their light is missed")
	eye.sim.advance_ticks(20_000_000)
	check(eye.sim.load_json(eye.sim.save_json()) and float(lens()["left_s"]) < float(lens()["make_s"]), "a save keeps it half made")
	eye.sim.keep_station(true)
	var said := watch()
	check(int(lens()["rings"]) == 1 and said.contains("lens"), "time stops when it is ready: " + said)
	check(int(eye.achievement_show.Achievements.read(eye)["star-beam"]["n"]) == 1, "which is a win")
	desk.view.follow(0.1)
	check(desk.view.ray.visible and desk.view.lens_rings[0].visible and not desk.view.lens_rings[1].visible, "the lens and its ray can be seen")
	for n in range(2, 5):
		desk.lens_make.pressed.emit()
		while float(lens()["left_s"]) > 0.0 and failed == 0:     # a stone that is used up stops the time too
			watch()
		check(int(lens()["rings"]) == n, "ring %d: %s" % [n, desk.lens_line.text])
	check(not desk.lens_make.visible and desk.lens_line.text.contains("16%") and desk.lens_line.text.contains("64,000 km"), "the widest: " + desk.lens_line.text)
	check(int(far()["reached"]) == 4, "the marks that were won stay won")
	desk.choose(6)
	check(not desk.beam_card.visible and desk.ore.visible, "a stone has its own card again")
	check(eye.sim.load_json(eye.sim.save_json()) and int(lens()["rings"]) == 4, "a save keeps it")
	check(not forged(5) and not forged(3), "a lens that nobody paid for is refused")
	check(int(lens()["rings"]) == 4, "a refused save changes nothing")
	print("STAR_BEAM_%s %d checks, %d failed" % ["PASS" if failed == 0 else "FAIL", checks, failed])
	quit(0 if failed == 0 else 1)
