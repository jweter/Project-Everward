extends SceneTree
## Ship design Mk I (docs/SHIP_DESIGN_MK1.md): the drawing board opens once the yard has its bot,
## takes parts, sizes and names, says what is wrong, and keeps drawings in the save.
const Scene = preload("res://earned_eye/awakening.tscn")
var checks := 0
var failures := 0
var eye: Node

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("DESIGN_FAIL ", label)

func press(code: int, ctrl := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	event.ctrl_pressed = ctrl
	root.push_input(event)

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	var desk = eye.design_desk
	check(eye.sim.load_json(FileAccess.get_file_as_string("res://earned_eye/yard_save.json")), "a game with an empty yard loads")
	eye.departure_view.resumed = true
	eye.route_optical_power(true)
	eye.sync_hull()
	eye.step(0.05)
	check(not desk.open() and not desk.visible, "without a builder bot there is no drawing board")
	check(eye.sim.load_json(FileAccess.get_file_as_string("res://earned_eye/yard_late_save.json")), "a game with a bot loads")
	eye.sync_hull()
	eye.step(0.05)
	check(eye.open_yard() and eye.yard_desk.design_button.visible, "the yard shows the way to it")
	eye.yard_desk.design_button.pressed.emit()
	check(desk.visible, "which opens the board")
	await process_frame
	await process_frame

	# Every ready-made drawing is a ship that would fly, and has a model for each part.
	check(desk.sources.size() == 14, "fourteen drawings to begin from: %d" % desk.sources.size())
	for i in range(desk.sources.size()):
		desk.begin_from(i)
		await process_frame
		check(desk.checked["faults"].is_empty(), "%s would fly" % desk.drawing["name"])
		check(desk.ship.seats.size() == desk.drawing["body"].size(), "and is drawn whole")
	for part in eye.sim.get_drawing_parts():
		check(desk.WORDS.has(part["base"]) and desk.part_buttons.has(part["base"]), "%s is on the board" % part["id"])
	desk.begin_from(0)
	await process_frame
	await process_frame

	# Nothing lies over anything else, and all of it is on the screen.
	var screen := Rect2(Vector2.ZERO, Vector2(root.size))
	for box in desk.shade.get_children().filter(func(n): return n is PanelContainer):
		check(screen.encloses(box.get_global_rect()), "a panel stays on the screen: %s" % box.get_global_rect())
	check(desk.keep_button.get_global_rect().end.y <= 720.0, "the button to keep it can be reached")

	# Parts.
	var body: Array = desk.drawing["body"].duplicate()
	var length: float = desk.checked["long_m"]
	var gas: float = desk.checked["gas_kg"]
	desk.pick_body(body.size() - 2)
	desk.add_part("tank")
	check(desk.drawing["body"].size() == body.size() + 1 and desk.checked["long_m"] > length and desk.checked["gas_kg"] > gas, "a tank makes it longer and holds more")
	check(desk.drawing["body"][desk.on_body] == "tank", "and is picked")
	var at: int = desk.on_body
	desk.move_part(-1)
	check(desk.on_body == at - 1 and desk.drawing["body"][at - 1] == "tank", "it moves forward")
	desk.take_off()
	check(desk.drawing["body"] == body, "it comes off again")
	for i in range(3):
		press(KEY_Z, true)
	check(desk.drawing["body"] == body and desk.past.size() > 0, "and three steps back is where it began")
	desk.add_part("twin")
	check(desk.drawing["body"].back() == "twin" and desk.drawing["body"].size() == body.size(), "a second stern takes the place of the first")
	desk.undo()

	# Small collars, by pointing at them.
	desk.begin_from(0)
	await process_frame
	desk.aim(0.0)
	var free: Array = desk.collars().filter(func(c): return not c["taken"])
	check(not free.is_empty(), "free collars can be seen")
	if not free.is_empty():
		desk.point_at(free[0]["at"])
		check(not desk.on_collar.is_empty(), "pointing at one picks it")
		var hung: int = desk.drawing["outside"].size()
		desk.around = 0
		desk.add_part("dish")
		check(desk.drawing["outside"].size() == hung + 1, "a dish goes on it")
		press(KEY_DELETE)
		check(desk.drawing["outside"].size() == hung, "and off")
	desk.on_collar = {}
	desk.around = 2
	var before: int = desk.drawing["outside"].size()
	desk.on_body = -1
	desk.add_part("tank")
	before = desk.drawing["outside"].size()
	desk.add_part("solar")
	check(desk.drawing["outside"].size() == before + 4, "four go all the way round: %d" % (desk.drawing["outside"].size() - before))

	# The forms (docs/SHIP_FORMS_MK1.md): the same parts, joined in another way.
	check(Array(eye.sim.get_drawing_forms()) == desk.FORMS.keys(), "every form has its button")
	desk.begin_from(0)
	await process_frame
	var parts_before: Dictionary = desk.drawing.duplicate(true)
	check(desk.drawing["form"] == "line" and desk.ship.beams == null, "the probe is a line")
	var straight: float = desk.checked["long_m"]
	var light: float = desk.checked["dry_kg"]
	for id in desk.form_buttons:
		var button: Button = desk.form_buttons[id]
		check(screen.encloses(button.get_global_rect()), "its button is on the screen")
		button.pressed.emit()
		check(desk.drawing["form"] == id and button.button_pressed, "%s is picked" % id)
		if id != "line":
			check(desk.checked["long_m"] < straight and desk.checked["dry_kg"] > light and desk.ship.beams != null, "it is shorter, and its beams weigh something")
		check(desk.drawing["body"] == parts_before["body"] and desk.drawing["outside"] == parts_before["outside"], "and has the same parts")
		await process_frame
		desk.aim(0.0)
		var inside := Rect2(desk.LEFT, 0, root.size.x - desk.LEFT - desk.RIGHT, root.size.y)
		for i in range(desk.ship.seats.size()):
			var spot: Vector2 = desk.screen(desk.ship.global_transform*desk.ship.seats[i]*Vector3(0, 0, desk._long(i)*0.5))
			check(inside.has_point(spot), "%s: part %d is in the picture" % [id, i])
		var seen := {}
		for turn in range(8):                # from all round, every part can be pointed at
			desk.yaw = TAU*turn/8.0
			desk.aim(0.0)
			for i in range(desk.ship.seats.size()):
				if desk.body_under(desk.screen(desk.ship.global_transform*desk.ship.seats[i]*Vector3(0, 0, desk._long(i)*0.5))) == i:
					seen[i] = true
		check(seen.size() == desk.ship.seats.size(), "%s: %d of %d parts can be pointed at" % [id, seen.size(), desk.ship.seats.size()])
	desk.undo()
	check(desk.drawing["form"] == "star", "undo brings back the form before: " + desk.drawing["form"])
	desk.yaw = 0.75

	# What is wrong is said in words.
	desk.begin_from(0)
	desk.pick_body(desk.drawing["body"].find("reactor"))
	desk.take_off()
	check(not desk.checked["faults"].is_empty(), "without a reactor something is wrong")
	await process_frame
	check(desk.faults.get_child_count() > 0, "and it says what")

	# Size, name, keeping.
	desk.begin_from(0)
	desk.resize(0.3)
	check(desk.checked["long_m"] < length*0.35, "a small one is small")
	desk.name_edit.text = "Dart"
	desk.name_edit.text_changed.emit("Dart")
	check(not desk.keep_button.disabled, "a named drawing can be kept: " + String(desk.checked["blocker"]))
	desk.keep()
	check(eye.sim.get_drawings().size() == 1 and desk.keep_button.disabled and desk.drop_button.visible, "and is kept")
	var json: String = eye.sim.save_json()
	check(eye.sim.load_json(json) and eye.sim.save_json() == json and eye.sim.get_drawings()[0]["name"] == "Dart", "a save holds it")
	desk.add_part("dish")
	desk.keep()
	check(eye.sim.get_drawings().size() == 1, "keeping it again changes it, and makes no second one")
	desk.drop()
	check(eye.sim.get_drawings().is_empty() and not desk.drop_button.visible, "and it can be thrown away")

	desk.begin_from(0)
	desk.reform("ring")
	desk.name_edit.text = "Hoop"
	desk.name_edit.text_changed.emit("Hoop")
	desk.keep()
	json = eye.sim.save_json()
	check(eye.sim.load_json(json) and eye.sim.save_json() == json and eye.sim.get_drawings()[0]["form"] == "ring", "a save holds its form")
	check(eye.sim.load_json(json.replace("\"ring\"", "\"knot\"")) == false, "and no form that there is not")
	desk.drop()

	# Undo goes back to an older drawing, and the board knows that the yard still holds the newer one.
	desk.begin_from(0)
	desk.name_edit.text = "Heron"
	desk.name_edit.text_changed.emit("Heron")
	desk.keep()
	desk.add_part("dish")
	desk.keep()
	desk.undo()
	check(eye.sim.get_drawings()[0] != desk.drawing and not desk.keep_button.disabled and desk.build_button.disabled, "after undo the older drawing counts as changed")
	desk.keep()
	check(eye.sim.get_drawings()[0] == desk.drawing and desk.keep_button.disabled, "and can be kept again")
	desk.drop()

	# A change that the yard refuses leaves the picked part alone.
	desk.begin_from(desk.sources.size() - 1)
	while desk.drawing["body"].size() > 1:
		desk.pick_body(desk.drawing["body"].size() - 1)
		desk.take_off()
	while desk.drawing["body"].size() < 16:
		desk.add_part("frame")
	desk.pick_body(15)
	desk.add_part("engine")
	check(desk.drawing["body"].size() == 16 and desk.on_body == 15, "a seventeenth part is refused: %d, %d" % [desk.drawing["body"].size(), desk.on_body])

	# The builder bot makes it real.
	desk.begin_from(desk.sources.size() - 1)
	desk.name_edit.text = "Dart"
	desk.name_edit.text_changed.emit("Dart")
	check(desk.build_button.disabled, "only a kept drawing can be built")
	desk.keep()
	check(not desk.build_button.disabled, "a kept one can: " + desk.build_button.text)
	desk.build_button.pressed.emit()
	check(not desk.visible and eye.sim.get_berth()["drawing"]["name"] == "Dart", "it is laid down in the berth")
	eye.sync_hull()
	eye.step(0.05)
	eye.step(0.05)
	var yard = eye.free_flight.shipyard
	check(yard.own != null and yard.look == 3 and yard.own.in_hand() != null, "and can be seen there, as a drawing in light")
	check("heavy ship" in eye.free_flight.yard_title().to_lower() or "DART" in eye.free_flight.yard_title(), "with its name over it: " + eye.free_flight.yard_title())
	check(eye.yard_desk.berth_row.visible and eye.yard_desk.box.get_global_rect().end.y <= 720.5, "the yard's desk tells of it and still fits: %.0f" % eye.yard_desk.box.get_global_rect().end.y)
	eye.sim.keep_station(true)
	check(eye.free_flight.berth_growing() and eye.time_lapse._yard_order() != "", "T passes the time until it is done")
	var tries := 0
	while not eye.sim.get_berth()["ready"] and tries < 3000:
		eye.sim.advance_ticks(20_000_000)
		tries += 1
	check(eye.sim.get_berth()["ready"], "it becomes whole: %.0f%%, %s" % [100.0*float(eye.sim.get_berth()["share"]), eye.sim.get_berth()["waits_for"]])
	eye.sync_hull()
	eye.step(0.05)
	check(yard.own.in_hand() == null, "and nothing of it is a drawing any more")
	check(desk.open(), "the board opens again")
	press(KEY_ESCAPE)
	check(not desk.visible and eye.yard_desk.visible, "Esc goes back to the yard")
	check(eye.open_center() and not eye.yard_desk.visible, "the control center does not lie over the yard's desk")
	check(eye.open_yard() and not eye.center_desk.visible, "nor the other way round")
	eye.queue_free()
	await process_frame
	print("DESIGN_", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
