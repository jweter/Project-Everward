extends SceneTree
## One press in Research: a whole stage for the goal, one test for a player who
## picks freely, a stop that keeps what is finished, and nothing left over after a load.
const Scene = preload("res://earned_eye/awakening.tscn")
const Press = preload("res://earned_eye/one_press.gd")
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

func settle(seconds: float) -> void:
	for i in int(seconds * 10.0):
		eye.step(0.1)

func state_of(lot: String, id: String) -> String:
	for q in eye.sim.get_research_questions(lot):
		if q["id"] == id:
			return q["state"]
	return ""

func pick(id: String) -> void:
	for i in t.research_rows.size():
		if t.research_rows[i]["id"] == id:
			t.pick_question(i)

func run() -> void:
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	await process_frame
	await process_frame
	t = eye.terminal
	t.menu.show()
	eye.route_optical_power(true)
	for n in 2:
		t.show_module("Recovery")
		t.recovery.cycle_local()
		t.recovery.action.pressed.emit()
		settle(90.0)
	var lots: PackedStringArray = eye.sim.get_research_samples()
	check(lots.size() == 2, "two samples to work with: " + str(lots))
	t.show_module("Research")
	t.research_lot = lots[0]
	t.refresh()
	# No goal and not the card's step: one test, and only that one.
	t.chosen_id = "arm"
	pick("inspect")
	t.refresh()
	var before: String = Press.label("inspect", t.press.goal_here())
	check(t.press_button.text == before and not t.press_button.disabled, "the button says what it does: " + t.press_button.text)
	check(not t.by_hand.visible, "the single controls are folded away")
	# The goal's whole stage in one press.
	t.chosen_id = "solar"
	t.refresh()
	t.guidance_button.pressed.emit()
	var lot: String = t.research_lot
	check(t.press_button.text == "Run the harmless tests" and t.press_button.text in t.guidance.text, "the card names the button: " + t.guidance.text)
	t.press_button.pressed.emit()
	check(t.press.active and t.press_button.text == "Stop", "it works on, and can be stopped")
	settle(40.0)
	for id in ["inspect", "electrical", "thermal"]:
		check(state_of(lot, id) == "investigated", "one press did " + id)
	check(not t.press.active and t.press.log.size() == 3 and t.press_log.text.count("✓") == 3, "and lists three results: " + t.press_log.text)
	check(state_of(lot, "melt") != "investigated" and eye.sim.get_phase_cycle().is_empty(), "it does not spend the sample without being asked")
	# Stopping keeps the sample.
	t.chosen_id = "solar"
	t.refresh()
	pick("melt")
	t.refresh()
	check("uses the material up" in t.press_note.text or t.press.goal_here().is_empty(), "it says what gets used up: " + t.press_note.text)
	t.press_button.pressed.emit()
	settle(3.0)
	check(not eye.sim.get_phase_cycle().is_empty(), "melting has begun")
	t.press_button.pressed.emit()
	check(not t.press.active and state_of(lot, "melt") != "investigated", "Stop stops it")
	settle(60.0)
	# A test picked by hand, on a sample that is not the goal's.
	t.chosen_id = ""
	t.research_lot = lots[0] if lots[1] == lot else lots[1]
	var other: String = t.research_lot
	t.refresh()
	eye.sim.release_campaign_crusher()
	t.press.start(other, "inspect", "")
	settle(20.0)
	check(state_of(other, "inspect") == "investigated" and state_of(other, "electrical") != "investigated", "a free pick runs that one test: " + t.research_message)
	# A load drops a run that is under way.
	var saved: String = eye.capture_opening_checkpoint()
	t.press.start(other, "electrical", "")
	check(not saved.is_empty() and eye.restore_opening_checkpoint(saved) and not eye.terminal.press.active, "a loaded game starts with a free bench: " + eye.opening_checkpoint_blocker())
	print("ONE_PRESS_", "PASS" if failures == 0 else "FAIL", " checks=", checks)
	eye.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
