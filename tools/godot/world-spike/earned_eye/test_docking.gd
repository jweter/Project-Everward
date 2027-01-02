extends SceneTree
## Whole Again Mk I in the game (docs/WHOLE_AGAIN_MK1.md): the G key, the eye on the stern, the
## words, and a save made in orbit. The start is a game saved beside the torn end.
const Scene = preload("res://earned_eye/awakening.tscn")
const DIR := "user://test-docking"
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("DOCKING_FAIL ", label)

func press(eye: Node, code: int, down: bool = true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	eye._unhandled_key_input(event)

func mouse(at: Vector2, down: bool, moved: bool) -> void:
	var event: InputEventMouse = InputEventMouseMotion.new() if moved else InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	if not moved:
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
	root.push_input(event, true)

## Holding the mouse button turns the probe toward the pointer, in either scheme.
func steer_by_mouse(eye: Node) -> void:
	var flight = eye.free_flight
	var middle: Vector2 = eye.markers.feed_rect().get_center()
	for scheme in ["six-degrees", "flight-assist"]:
		check(eye.sim.set_flight_scheme(scheme), scheme)
		mouse(middle, true, false)
		check(flight.aim != null, "the button takes hold of the nose")
		mouse(middle + Vector2(150, 0), true, true)
		wait(eye, 1.5)
		var rate: Vector3 = flight.info["rate_rps"]
		check(rate.z < -0.05 and absf(rate.y) < 0.03, "%s: it turns right toward the pointer: %s" % [scheme, rate])
		mouse(middle + Vector2(150, 0), true, true)
		wait(eye, 3.0)
		check(absf((flight.info["rate_rps"] as Vector3).z) < 0.7, "and does not run away")
		mouse(middle, true, true)
		wait(eye, 3.0)
		check((flight.info["rate_rps"] as Vector3).length() < 0.03, "back at the middle it stops turning: %s" % flight.info["rate_rps"])
		mouse(middle, false, false)
		check(flight.aim == null, "let go is let go")
	mouse(middle, true, false)
	eye.terminal.menu.show()
	wait(eye, 0.1)
	check(flight.aim == null, "opening the computer lets go of it")
	mouse(middle, true, false)
	check(flight.aim == null, "and a click there does not steer")
	eye.terminal.menu.hide()
	mouse(middle, true, false)
	eye.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(flight.aim == null, "so does leaving the window")

func wait(eye: Node, seconds: float) -> void:
	for i in range(int(seconds*10.0)):
		eye.step(0.1)
		eye.sync_hull()

func run() -> void:
	root.size = Vector2i(1280, 720)
	var eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	var t = eye.terminal
	check(eye.sim.load_json(FileAccess.get_file_as_string("res://earned_eye/orbit_save.json")), "the game saved in orbit loads")
	eye.route_optical_power(true)
	t.menu.hide()
	wait(eye, 1.0)
	var flight = eye.free_flight
	check(eye.eye_online and flight.visible and flight.can_dock() and not flight.stern_view(), "beside the stern, on its own eye")
	check(not eye.crash_ground.visible and not eye.crash_site.visible, "the basin does not hang in the sky")
	check(flight.order() == flight.DOCK_WORDS and eye.hud != null, "the picture says which key joins them")
	t.refresh()
	check("press G" in t.guidance.text, "and so does the NEXT card: " + t.guidance.text)
	wait(eye, 8.0)
	check(not eye.departure_view.asking(), "a game loaded up here does not tell the story again")
	for i in 3:
		await process_frame  # the panels take their places
	steer_by_mouse(eye)
	check(eye.sim.load_json(FileAccess.get_file_as_string("res://earned_eye/orbit_save.json")), "back to where it was")
	eye.route_optical_power(true)
	wait(eye, 1.0)

	press(eye, KEY_G)
	wait(eye, 0.2)
	check(flight.docking() and flight.stern_view() and eye.camera.global_position.distance_to(flight.stern_eye().origin) < 0.01, "G hands over, and the picture is the stern's")
	check(flight.order().contains("backs you onto the break"), "it says what is going on")
	press(eye, KEY_A)
	wait(eye, 0.2)
	press(eye, KEY_A, false)
	check(not flight.docking() and not flight.stern_view(), "a key takes the controls back, and the own eye")
	wait(eye, 6.0)
	press(eye, KEY_G)
	var seconds := 0.0
	while seconds < 120.0 and not flight.docked():
		wait(eye, 0.1)
		seconds += 0.1
	check(flight.docked(), "the halves join, after %.0f s" % seconds)
	var lugs: Vector3 = flight.aft.global_transform.affine_inverse()*eye.wreck_model.global_transform.origin
	check(Vector2(lugs.x, lugs.y).length() < 0.01 and absf(lugs.z + 4.70) < 0.01, "the wreck stands in line behind the break: %s" % lugs)
	check((flight.hull()*Vector3.FORWARD).dot(-flight.aft.global_basis.z) > 0.9999, "nose away from the stern")
	wait(eye, 1.0)
	check(flight.stern_view() and not eye.departure_view.asking(), "first a moment to look, from the stern")
	wait(eye, 2.5)
	check(flight.stern_view() and flight.admired > 0.5, "and it stays in the picture beside the card")
	check(eye.departure_view.asking() and eye.departure_view.words.text.begins_with("You are whole again"), "the card says so")
	eye.departure_view.stay.pressed.emit()
	wait(eye, 0.2)
	check(not flight.stern_view(), "then it is the own eye again")
	press(eye, KEY_Q)
	wait(eye, 0.2)
	check(flight.stern_view(), "Q looks through the stern's")
	press(eye, KEY_Q)
	wait(eye, 40.0)
	check(is_zero_approx(float(eye.flying_free["stern_gas_kg"])) and flight.prompt().contains("Joined"), "the last gas came over")

	check(flight.moored(), "still joined")
	mouse(eye.markers.feed_rect().get_center(), true, false)
	check(flight.aim == null, "a joined probe is not steered")

	# Saved up here, and loaded again.
	var library = t.saves.library
	library.dir = DIR
	check(eye.opening_checkpoint_blocker().is_empty(), "nothing stands in the way of a save")
	var path: String = library.save("In orbit")
	check(not path.is_empty(), "the game is saved in orbit")
	check(library.load_save(path), "and loads")
	eye.route_optical_power(true)
	t.menu.hide()
	wait(eye, 8.0)
	check(flight.docked() and not eye.departure_view.asking(), "still joined, and nothing is told twice")
	press(eye, KEY_G)
	wait(eye, 5.0)
	check(flight.docked() and "plates" in eye.last_command, "G never takes the halves apart again, and says what the weld needs: " + eye.last_command)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR))
	eye.queue_free()
	await process_frame
	print("DOCKING_", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
