extends SceneTree
## Dock Works Mk I in the game (docs/DOCK_WORKS_MK1.md): from a finished dock, by the words on the
## card, to a digger on the rock and a survey probe's eye beside everything that goes round the moon.
const Scene = preload("res://earned_eye/awakening.tscn")
const SurveyChecks := preload("res://earned_eye/orbit_chart_report_checks.gd")
const Chart := preload("res://earned_eye/orbit_chart.gd")
var checks := 0
var failures := 0
var eye: Node
func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("DOCK_WORKS_FAIL ", label)

func press(code: int, down := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	eye._unhandled_key_input(event)

func wait(seconds: float) -> void:
	for i in range(int(seconds*10.0)):
		eye.step(0.1)
		eye.sync_hull()

func next() -> String:
	eye.terminal.refresh()
	return eye.terminal.guidance.text

func run() -> void:
	root.size = Vector2i(1280, 720)
	await SurveyChecks.run(self, check)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	var sim = eye.sim
	check(sim.load_json(FileAccess.get_file_as_string("res://earned_eye/dock_save.json")), "the game saved beside its first dock loads")
	eye.departure_view.resumed = true
	eye.route_optical_power(true)
	eye.terminal.menu.hide()
	wait(3.0)
	var flight = eye.free_flight
	var initial: Dictionary = sim.get_works()
	check(not initial["bodies"][3]["seen"] and "Diameter, composition and freight route remain unknown" in Chart.survey_record(initial, 3), "real unsurveyed native chart does not reveal composition")
	var key_words := RegEx.create_from_string("press (H|G|T)\\b")
	var pressed := ""
	# The dock makes a digger and a survey probe, and the probe looks at all there is (docs/DOCK_WORKS_MK1.md).
	var visited := {}
	var low := false
	var furthest := 0.0
	for turn in range(40):
		if bool(sim.get_works()["all_seen"]):
			break
		var told := key_words.search(next())
		if told == null:
			break
		pressed += told.get_string(1)
		eye.terminal.menu.hide()
		press({"H":KEY_H, "G":KEY_G, "T":KEY_T}[told.get_string(1)])
		wait(0.5)
		var from: Vector3 = eye.flying_free["rock_m"]
		for i in range(4000):
			if not eye.time_lapse.active:
				break
			wait(0.1)
		furthest = maxf(furthest, from.distance_to(eye.flying_free["rock_m"]))
		low = low or flight.foot_view() and eye.camera.global_position.distance_to(flight.workers.diggers[0]["root"].global_position) < 6.0
		if flight.far_view():
			visited[flight.workers.body_id] = flight.prompt()
			check(eye.camera.global_position.distance_to(flight.workers.FAR) < 2000.0, "the picture is the survey probe's")
	print("DOCK_WORKS keys=%s visited=%s" % [pressed, visited.values()])
	check(bool(sim.get_works()["all_seen"]) and int(sim.get_works()["diggers"]) == 1, "doing what the card says makes both and sees everything: " + eye.terminal.guidance.text)
	check(visited.size() == 4 and pressed.count("G") == 3, "each place opens an eye, and G is all it takes: " + pressed)
	check(furthest < 1.0, "the probe stays beside the rock while time passes: %.2f m" % furthest)
	check(flight.workers.diggers.size() == 1 and flight.workers.diggers[0]["root"].visible, "the digger is on the rock")
	wait(6.0)
	check(eye.departure_view.asking() and "map" in eye.departure_view.words.text, "all of it seen is worth a word")
	if eye.departure_view.asking():
		eye.departure_view.stay.pressed.emit()
	var rounds := 0
	while flight.far_view() and rounds < 5:
		press(KEY_L)
		wait(0.2)
		rounds += 1
	check(low, "a new digger is shown from close by")
	check(rounds == 1, "L goes on to your own eye")
	check("heavy metal" in next(), "the card says what the chart is good for: " + eye.terminal.guidance.text)

	eye.terminal.show_module("Workers")
	eye.terminal.workers.refresh()
	var card: Dictionary = eye.terminal.workers.works
	check(card["box"].visible and "1 of 3 diggers" in card["doing"].text and card["survey"].visible and not card["send"].visible, "the Workers screen has the dock: " + card["doing"].text)
	var chart: Control = card["chart"]
	var before_report: String = sim.save_json()
	chart.target_picker.select(3)
	chart.target_picker.item_selected.emit(3)
	var report_text: String = chart.target_detail.text
	check("Iron Splinter" in chart.target_picker.get_item_text(3) and "70 m" in report_text and "9%" in report_text, "real surveyed body gains earned name and composition")
	check(chart.survey_summary.text.contains("4 of 4"), "native chart reports survey completion")
	check(sim.save_json() == before_report, "opening real survey record does not mutate save")
	eye.terminal.workers.dig_for("iron")
	check("go for iron first" in eye.terminal.workers.message, "the answer to an order is in plain words")
	check(sim.get_works()["order"] == "iron" and card["dig"].selected == 2, "what to dig for is an order")
	var works_saved: String = sim.save_json()
	check(not works_saved.is_empty() and sim.load_json(works_saved) and bool(sim.get_works()["all_seen"]) and sim.save_json() == works_saved, "the works save and load")
	eye.terminal.workers.refresh()
	check(chart.selected_slot == 3 and chart.target_detail.text == report_text, "survey result and selection remain stable across native save reload")
	eye.queue_free()
	await process_frame
	print("DOCK_WORKS_", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
