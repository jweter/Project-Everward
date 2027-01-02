extends SceneTree
## Ship makes and refits (docs/SHIP_MAKES_MK1.md): the yard learns better parts by building them, a ship
## that flies comes back for them, keeps what stays, and its history shows what it was before.
const Scene := preload("res://earned_eye/awakening.tscn")
const DrawnShip := preload("res://earned_eye/drawn_ship.gd")
const ShipHistory := preload("res://earned_eye/ship_history.gd")
const Achievements := preload("res://earned_eye/achievements.gd")
var eye: Node
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("REFIT_TEST_FAIL ", what)

func finish(sim: Object) -> void:
	var tries := 0
	while String(sim.get_own_ship_blocker(-1)) != "" and tries < 4000:
		sim.advance_ticks(20_000_000)
		tries += 1
	check(tries < 4000, "the yard gets it done: %s" % sim.get_own_ship_blocker(-1))

func home(sim: Object) -> void:
	sim.let_go_own_ship()
	for i in range(sim.get_own_ships().size()):
		if not sim.get_own_ships()[i]["moored"]:
			sim.tow_own_ship(i)
	var tries := 0
	while sim.get_own_ships().any(func(s): return not s["moored"]) and tries < 400:
		sim.advance_ticks(5_000_000)
		tries += 1
	check(tries < 400, "everything is at its mooring")

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	check(eye.sim.load_json(FileAccess.get_file_as_string("res://earned_eye/yard_late_save.json")), "the save loads")
	eye.departure_view.resumed = true
	eye.route_optical_power(true)
	eye.terminal.menu.hide()
	var sim = eye.sim
	var desk = eye.design_desk
	var makes: Dictionary = sim.get_drawing_makes()
	check(makes.size() == desk.WORDS.size() and makes.values().all(func(m): return m["known"] == 1), "to begin with the yard knows the first make of everything")
	check(Achievements.read(eye)["makes"]["n"] == 0 and Achievements.read(eye)["refit"]["n"] == 0, "and nothing was celebrated")
	for id in sim.get_drawing_parts().map(func(p): return p["id"]):
		var n := DrawnShip.model(id, 3.0, "body")
		check(n.get_child_count() > 0, "%s has a model" % id)
		n.free()

	# The same small ship, over and over, until the yard knows better.
	sim.keep_station(true)
	var scout: Dictionary = sim.get_drawing_starts()[-1]
	scout["size"] = 1.0
	scout["name"] = "Scout"
	check(sim.keep_drawing(scout, ""), "it is kept")
	eye.sync_hull()
	check(eye.open_yard() and desk.open(), "the board opens")
	check(not desk.acts["make"].visible and not desk.acts["newest"].visible, "with one make of each there is nothing to choose")
	desk.tell("tank")
	check("0 of 3" in desk.said.text, "it says how far the yard is: " + desk.said.text)
	desk.close()
	eye.yard_desk.close()
	for i in range(3):
		check(sim.begin_ship("Scout"), "number %d is ordered: %s" % [i + 1, sim.get_ship_blocker("Scout")])
		finish(sim)
		check(sim.fly_own_ship(-1), "and flies")
		home(sim)
		if i == 0:                           # the only ship there is, back in the berth
			var smaller: Dictionary = sim.get_own_ships()[0]["drawing"]
			smaller["size"] = 0.9
			check(sim.refit_ship(0, smaller) and sim.get_own_ships().is_empty(), "the only ship goes into the berth")
			var own: Dictionary = Achievements.read(eye).get("yard-own", {})
			check(own.get("n", 0) == 1 and own.get("title", "") == "Scout", "and is still counted: %s" % own)
			check(sim.call_off_ship() and sim.get_own_ships().size() == 1, "and comes out as it was")
	makes = sim.get_drawing_makes()
	check(makes["tank"]["known"] == 2 and makes["lab"]["known"] == 1, "three built, and the yard knows better: %s" % makes["tank"])
	check(Achievements.read(eye)["makes"]["n"] > 0, "which is a thing to celebrate")
	eye.sync_hull()
	eye.step(0.05)

	# The refit.
	eye.open_yard()
	await process_frame
	await process_frame
	check(eye.yard_desk.box.get_global_rect().end.y <= 720.5, "the desk fits: %.0f" % eye.yard_desk.box.get_global_rect().end.y)
	check(eye.yard_desk.fleet_acts.visible and eye.yard_desk.fleet_buttons["history"].disabled, "a new ship has no history")
	var at := -1
	for i in range(sim.get_own_ships().size()):
		if sim.get_own_ships()[i]["moored"]:
			at = i
			break
	check(at >= 0, "one of them is at its mooring")
	eye.yard_desk.fleet_at = at
	eye.yard_desk.fleet_buttons["refit"].pressed.emit()
	check(desk.visible and desk.refitting == at, "the board opens for it")
	await process_frame
	await process_frame
	var screen := Rect2(Vector2.ZERO, Vector2(root.size))
	for box in desk.shade.get_children().filter(func(n): return n is PanelContainer):
		check(screen.encloses(box.get_global_rect()), "a panel stays on the screen: %s" % box.get_global_rect())
	check(desk.build_button.disabled and desk.build_button.text != "", "nothing changed, nothing to build: " + desk.build_button.text)
	check(not desk.keep_button.visible and desk.acts["newest"].visible and not desk.acts["newest"].disabled, "newer makes are offered")
	desk.pick_body(0)
	desk.change_make()
	check(DrawnShip.make_of(desk.drawing["body"][0]) == 2, "one part in its next make")
	var one: float = desk.refit["work_s"]
	desk.change_make()
	check(DrawnShip.make_of(desk.drawing["body"][0]) == 1, "and in its first again")
	desk.acts["newest"].pressed.emit()
	check(desk.drawing["body"].all(func(id): return DrawnShip.make_of(id) == 2), "or all of them: %s" % [desk.drawing["body"]])
	check(float(desk.refit["work_s"]) >= one and desk.acts["newest"].disabled, "which is more work")
	check(not desk.build_button.disabled and "1.1" in desk.build_button.text, "it would be version 1.1: " + desk.build_button.text)
	check(float(desk.checked["dry_kg"]) < float(sim.check_drawing(sim.get_own_ships()[at]["drawing"], "")["dry_kg"]), "and lighter")
	await process_frame
	for box in desk.shade.get_children().filter(func(n): return n is PanelContainer):
		check(screen.encloses(box.get_global_rect()), "a panel stays on the screen: %s" % box.get_global_rect())
	desk.build_button.pressed.emit()
	check(sim.get_own_ships().size() == 2 and sim.get_berth()["refit"], "it is in the berth: " + eye.last_command)
	check(desk.refitting == -1, "the board is the player's again")
	check(not sim.get_berth()["new_form"] and sim.get_berth()["version"] == "1.1", "as the same form")
	check(Achievements.read(eye)["refit"]["n"] == 0, "no horns before it is done")
	var saved: String = sim.save_json()
	check(sim.load_json(saved) and sim.get_berth()["refit"] and sim.get_own_ships().size() == 2, "a save in the middle of it holds")
	finish(sim)
	check(Achievements.read(eye)["refit"]["n"] == 1 and "1.1" in Achievements.read(eye)["refit"]["title"], "then there are: %s" % Achievements.read(eye)["refit"]["title"])
	check(Achievements.read(eye)["yard-own"]["n"] == 3, "and it is not a ship more")
	check(sim.fly_own_ship(-1), "it flies as what it is now")
	home(sim)
	check(Achievements.read(eye)["refit"]["n"] == 1, "and that is celebrated once")
	var found := -1
	for i in range(sim.get_own_ships().size()):
		if sim.get_own_ships()[i]["version"] == "1.1":
			found = i
	check(found >= 0 and sim.get_own_ships()[found]["past"].size() == 1, "it knows what it was")

	# The history.
	eye.sync_hull()
	eye.step(0.05)
	eye.yard_desk.close()
	eye.open_yard()
	check(eye.ship_history.open(found), "its history opens")
	await process_frame
	check(eye.ship_history.cards.get_child_count() == 2, "two versions side by side")
	check(screen.encloses(eye.ship_history.close_button.get_global_rect()), "and a way out on the screen")
	var s: Dictionary = sim.get_own_ships()[found]
	var news := ShipHistory.news(s["drawing"], s["past"][0]["drawing"])
	check(news.size() > 0 and "2" in news[0], "the new parts are named: %s" % [news])
	check(ShipHistory.when(-1.0) == "Nobody wrote down when", "a date that was not kept is not made up")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	root.push_input(esc)
	check(not eye.ship_history.visible and eye.yard_desk.visible, "Esc closes only the history")
	print("REFIT_%s %d checks" % ["FAIL" if failures else "PASS", checks])
	quit(1 if failures else 0)
