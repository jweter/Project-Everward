extends SceneTree
## The crossroads on the way to orbit (docs/CROSSROADS_MK1.md): the card asks, either
## answer leads somewhere, an answer can be taken back, and it travels in the save.
const Scene = preload("res://earned_eye/awakening.tscn")
const Crossroads = preload("res://earned_eye/crossroads.gd")
var eye: Node
var t: CanvasLayer
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", what)

func load_at(road: String) -> void:
	check(eye.restore_opening_checkpoint(FileAccess.get_file_as_string("res://earned_eye/crossroads_%s_save.json" % road)), "the save at the %s crossroads loads" % road)
	t.crossroads.load_taken({})
	eye.route_optical_power(true)
	t.menu.show()
	t.show_module("Ship")
	t.refresh()

func goal() -> String:
	return String(t.guidance_state().get("suggested_project", {}).get("id", ""))

func at(road: String, other_goal: String, near_goal: String) -> void:
	load_at(road)
	var ways: Array = Crossroads.ROADS[road]["ways"]
	check(t.guidance_state()["module"] == "choice" and t.crossroads.open == road and t.crossroads.is_visible_in_tree(), "%s: the card asks and the ways are on the screen: %s" % [road, t.guidance.text])
	check(t.guidance_button.text == "Choose" and not t.guidance_button.disabled and t.guidance.text.count("NEXT") == 1, "%s: one next step, with a live button" % road)
	check(not t.guidance_card.leave.visible, "%s: nothing to take back yet" % road)
	t.show_module("Research")
	check(not t.crossroads.visible, "%s: the ways stay on the first screen" % road)
	t.follow_guidance()
	for frame in 4:
		await process_frame
	check(t.active_module == "Ship" and root.gui_get_focus_owner() == t.crossroads.first_button(), "%s: the card's button leads to the ways" % road)
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(960, 600)]:
		root.size = size
		t.crossroads.first_button().grab_focus()
		for frame in 4:
			await process_frame
		for id: String in ways:
			var button: Button = t.crossroads.buttons[id]
			check(Rect2(Vector2.ZERO, size).encloses(button.get_global_rect()) and t.module_scroll.get_global_rect().encloses(button.get_global_rect()), "%s: %s can be pressed at %s: %s in %s" % [road, id, size, button.get_global_rect(), t.module_scroll.get_global_rect()])
	root.size = Vector2i(1280, 720)
	# The other way, back again, and then the short one.
	t.crossroads.buttons[ways[1]].pressed.emit()
	check(goal() == other_goal and not t.crossroads.visible, "%s: %s leads to %s, not %s" % [road, ways[1], other_goal, goal()])
	check(t.guidance_card.leave.visible and t.guidance_card.leave.text == "Choose again", "%s: the answer can be taken back" % road)
	var saved: String = eye.capture_opening_checkpoint()
	t.crossroads.load_taken({})
	check(eye.restore_opening_checkpoint(saved) and t.crossroads.way(road) == ways[1], "%s: the answer travels in the save" % road)
	eye.route_optical_power(true)
	t.refresh()
	var carried: float = eye.sim.get_storage_used_kg()
	t.guidance_card.leave.pressed.emit()
	check(t.guidance_state()["module"] == "choice" and eye.sim.get_storage_used_kg() == carried, "%s: taken back, it asks again and nothing is lost" % road)
	t.crossroads.buttons[ways[0]].pressed.emit()
	check(goal() == near_goal, "%s: %s leads to %s, not %s" % [road, ways[0], near_goal, goal()])
	# A project the player chose in Engineering is its own answer.
	t.crossroads.load_taken({})
	t.chosen_id = "propulsion"
	t.refresh()
	check(t.guidance_state()["module"] != "choice", "%s: nobody is asked who has already picked a project" % road)
	t.chosen_id = ""
	t.workshop_first = true
	t.refresh()
	check(t.guidance_state()["module"] != "choice", "%s: the workshop road has no crossroads" % road)
	t.workshop_first = false

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	await process_frame
	await process_frame
	t = eye.terminal
	check(t.guidance_state()["module"] != "choice", "a new game starts without a question")
	await at("first", "propulsion", "lens")
	for bad: Variant in [[], {"first": "sun"}, {"moon": "eye"}, {"first": 1}, {1: "eye"}]:
		check(not Crossroads.valid(bad), "refused: %s" % str(bad))
	check(Crossroads.valid({}) and Crossroads.valid({"first": Crossroads.AGAIN}), "a plain record is accepted")
	var forged: Dictionary = JSON.parse_string(eye.capture_opening_checkpoint())
	forged["crossroads"] = {"first": "moon"}
	check(not eye.restore_opening_checkpoint(JSON.stringify(forged)), "a forged answer does not load")
	forged.erase("crossroads")
	check(eye.restore_opening_checkpoint(JSON.stringify(forged)) and t.crossroads.taken.is_empty(), "a save from before the crossroads loads")
	print("CROSSROADS checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
