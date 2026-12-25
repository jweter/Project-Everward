extends SceneTree
## Flyer Mk I in the game: its card, its controls, what it finds. The start is a saved
## game with a full launch jar and a flyer just cast.
const Scene = preload("res://earned_eye/awakening.tscn")
const CrashSite = preload("res://earned_eye/crash_site.gd")
const FLYER := "basin-flyer"
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FLYER_FAIL ", label)

func press(eye: Node, code: int, down: bool = true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	eye._unhandled_key_input(event)

func hold(eye: Node, code: int, seconds: float) -> void:
	press(eye, code)
	wait(eye, seconds)
	press(eye, code, false)

func wait(eye: Node, seconds: float) -> void:
	for i in range(int(seconds*10.0)):
		eye.worker_view.steer()
		eye.step(0.1)
		eye.drive_delta = 0.1
		eye.sync_hull()

func run() -> void:
	var eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	eye.route_optical_power(true)
	var t = eye.terminal
	check(eye.sim.get_flyer().is_empty() and not FLYER in eye.worker_view.built(), "no flyer at the start")
	var saved := FileAccess.get_file_as_string("res://earned_eye/flyer_save.json")
	# The same game before it was cast: the Workers screen says what could come next, and where.
	var cast := RegEx.create_from_string("\"flyer\": \"\\d+\",\\s*")
	var body := RegEx.create_from_string(",\\s*\\{\\s*\"body_id\": \"basin-flyer\"[^{}]*\\{[^{}]*\\}[^{}]*\\{[^{}]*\\}\\s*\\}")
	var earlier := body.sub(cast.sub(saved, ""), "").replace("\"flyer_v1\"", "\"no_flyer_yet\"")
	check(earlier != saved and eye.sim.load_json(earlier) and eye.sim.get_flyer().is_empty(), "the game from before the flyer loads")
	eye._refresh()
	t.show_module("Workers")
	t.refresh_module()
	check(not t.workers.cards[FLYER]["box"].visible and t.workers.next_one.visible, "a flyer nobody has cast has no card, but a line")
	check(t.workers.next_one.text.contains("flyer") and t.workers.next_one.text.contains("Recovery"), "the line says what it is and where to make it")
	check(eye.sim.load_json(saved), "the saved game loads")
	eye.step(0.05)
	eye.route_optical_power(true)
	eye._refresh()
	t.show_module("Workers")
	t.refresh_module()
	var card: Dictionary = t.workers.cards[FLYER]
	check(not t.workers.next_one.visible, "the line goes once it stands there")
	check(card["box"].visible and card["work"].text == "Search the basin", "it has a card with its one job")
	check(card["doing"].text.contains("100% full") and not card["wheel"].disabled, "the card says how full it is, and it can be flown")
	check(eye.flyer.visible and eye.flyer.shown.distance_to(eye.Flyer.scene(eye.sim.get_flyer()["pad"])) < 0.01, "it stands on its pad")

	card["wheel"].pressed.emit()
	check(eye.worker_view.flying() and not t.menu.visible, "the button hands over its controls")
	check(eye.worker_view.prompt().contains("Hold Space"), "it says how to take off")
	var gas := float(eye.sim.get_flyer()["gas_kg"])
	hold(eye, KEY_W, 1.0)
	check(is_equal_approx(gas, float(eye.sim.get_flyer()["gas_kg"])), "on its legs nothing burns")
	hold(eye, KEY_SPACE, 4.0)
	wait(eye, 4.0)
	var up := float(eye.sim.get_flyer()["height_m"])
	check(up > 3.0 and float(eye.sim.get_flyer()["gas_kg"]) < gas, "Space lifts it")
	check(eye.camera.global_position.distance_to(eye.flyer.shown) < 0.5, "the picture comes from its own eye")
	wait(eye, 3.0)
	check(absf(float(eye.sim.get_flyer()["height_m"]) - up) < 0.01, "let go, it hangs where it is")
	check(eye.worker_view.prompt().contains("m up"), "it says how high it is and what gas is left")
	var before: Vector3 = eye.flyer.shown
	hold(eye, KEY_W, 4.0)
	var gone: Vector3 = eye.flyer.shown - before
	check(Vector2(gone.x, gone.z).length() > 6.0 and gone.normalized().dot(Vector3(-sin(eye.flyer.heading), 0, -cos(eye.flyer.heading))) > 0.99, "W flies the way it faces")
	var face: float = eye.flyer.heading
	hold(eye, KEY_D, 1.0)
	check(angle_difference(face, eye.flyer.heading) < -1.0, "D turns it to the right")
	hold(eye, KEY_C, 2.0)
	check(float(eye.sim.get_flyer()["height_m"]) < up - 0.5, "C lets it down")
	# From up here every crag shows, named or not. The probe's own eye goes on as before.
	check(eye.crash_site.from_air and eye.crash_site.collision_visuals["crash-crag-x"].visible, "crags nobody has named show from the air")
	press(eye, KEY_E)
	check(not eye.worker_view.driving() and eye.last_command.contains("flyer comes home"), "E gives it back")
	wait(eye, 60.0)
	check(eye.sim.get_flyer()["state"] == "parked", "and it lands on its pad")
	check(not eye.crash_site.from_air and not eye.crash_site.collision_visuals["crash-crag-x"].visible, "the probe sees only what it has found")

	# By itself.
	t.show_module("Workers")
	card["work"].pressed.emit()
	check(eye.sim.get_flyer()["ordered"] and card["work"].text == "Call it home", "it takes the order")
	for i in range(700):
		eye.sim.advance_ticks(1000000)
		if not eye.sim.get_flyer()["ordered"] and eye.sim.get_flyer()["state"] == "parked":
			break
	eye._refresh()
	check(eye.sim.get_body_center("crash-crag-x").size() == 3 and eye.sim.get_body_center("crash-crag-z").size() == 3, "it finds the two sunk crags")
	check(String(eye.sim.get_last_outcrop_result()).contains("Crag X"), "and says so")
	check(eye.crash_site.collision_visuals["crash-crag-z"].visible, "now the probe sees them too")
	for rock in CrashSite.SUNK:
		check(not eye.sim.get_outcrop(rock["id"]).is_empty(), rock["id"] + " can be mined like any other")
	var kept: String = eye.opening_checkpoint_json() if eye.has_method("opening_checkpoint_json") else ""
	check(kept.is_empty() or eye.restore_opening_checkpoint(kept), "a saved game with the new crags loads again")
	eye.queue_free()
	await process_frame
	print("FLYER_", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
