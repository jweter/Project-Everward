extends SceneTree
## Hauler Mk I in the game (docs/HAULER_MK1.md): H sends it, T passes the time, G welds the
## break, and the Workers screen gives it orders. The start is a game saved beside the stern.
const Scene = preload("res://earned_eye/awakening.tscn")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("HAULER_FAIL ", label)

func press(eye: Node, code: int) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	eye._unhandled_key_input(event)

func wait(eye: Node, seconds: float) -> void:
	for i in range(int(seconds*10.0)):
		eye.step(0.1)
		eye.sync_hull()

func next(eye: Node) -> String:
	eye.terminal.refresh()
	return eye.terminal.guidance.text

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
	check(eye.sim.get_hauler().is_empty(), "nobody knows of a hauler before the halves are joined")
	press(eye, KEY_G)
	for i in range(80):
		if eye.departure_view.asking():
			break
		wait(eye, 1.0)
	check(eye.departure_view.words.text.contains("hauler"), "the card that says you are whole tells of it")
	eye.departure_view.stay.pressed.emit()
	wait(eye, 1.0)
	check("press H" in next(eye), "the NEXT card says how to send it: " + t.guidance.text)

	press(eye, KEY_H)
	wait(eye, 1.0)
	check(eye.sim.get_hauler()["ordered"] and eye.sim.get_hauler()["cargo"] == "plates", "H sends it for hull plates")
	check(flight.prompt().contains("auler"), "the line under the picture follows it: " + flight.prompt())
	check("press T" in next(eye), "the card says to let time pass: " + t.guidance.text)
	press(eye, KEY_T)
	check(eye.time_lapse.active, "T passes the time up here too: " + eye.last_command)
	var seen_leaving := false
	var seen_coming := false
	for i in range(6000):
		if not eye.time_lapse.active:
			if String(eye.sim.get_hauler()["state"]) == "docked":
				break
			press(eye, KEY_T)
		wait(eye, 0.1)
		var place: Dictionary = flight.hauler.shown
		seen_leaving = seen_leaving or place.get("leaving", false) and flight.hauler.visible
		seen_coming = seen_coming or place.get("coming", false) and flight.hauler.visible
	var info: Dictionary = eye.sim.get_hauler()
	check(info["state"] == "docked" and info["trips"] == 1 and not eye.time_lapse.active, "time-lapse ends when it is back: " + eye.last_command)
	check(seen_leaving and seen_coming, "it was seen to leave and to come back")
	wait(eye, 1.0)
	check(is_equal_approx(float(eye.sim.get_hauler()["bay_plate_kg"]), 60.0), "with sixty kilograms of the old hull")
	check("press G" in next(eye) and "weld" in t.guidance.text, "the card says how to weld: " + t.guidance.text)

	press(eye, KEY_G)
	wait(eye, 30.0)
	check(flight.docked() and flight.stern_view() and float(eye.sim.get_hauler()["weld_share"]) > 0.05, "G welds, and the stern's eye watches")
	check(flight.straps.any(func(strap): return strap.visible) and not flight.straps.all(func(strap): return strap.visible), "strap by strap")
	press(eye, KEY_T)
	for i in range(900):
		if eye.sim.get_hauler()["welded"]:
			break
		wait(eye, 1.0)
	wait(eye, 3.0)
	check(eye.sim.get_hauler()["welded"] and flight.straps.all(func(strap): return strap.visible), "all the way round")
	check(not eye.time_lapse.active and eye.departure_view.asking(), "and that is worth a word")
	eye.departure_view.stay.pressed.emit()
	wait(eye, 1.0)
	press(eye, KEY_G)
	wait(eye, 2.0)
	check(flight.docked(), "G does not tear it off again")

	# The Workers screen has its card.
	t.show_module("Workers")
	var panel = t.workers
	panel.refresh()
	check(panel.hauler["box"].visible, "the hauler has a card among the workers")
	if float(eye.sim.get_hauler()["jar_kg"]) < 50.0:
		check(panel.hauler["gas"].disabled and "jar" in panel.hauler["gas"].tooltip_text, "with too little gas down there it says why not")
	while float(eye.sim.get_hauler()["jar_kg"]) < 50.0:
		eye.sim.advance_ticks(100_000_000)
	panel.refresh()
	panel.hauler["gas"].pressed.emit()
	check(eye.sim.get_hauler()["ordered"] and eye.sim.get_hauler()["cargo"] == "gas", "and can be sent for gas from there")
	panel.hauler["gas"].pressed.emit()
	check(not eye.sim.get_hauler()["ordered"], "and called off while it fills up")
	eye.queue_free()
	await process_frame
	print("HAULER_", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
