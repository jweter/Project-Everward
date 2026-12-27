extends SceneTree
## Laboratory Mk I through the real scene (docs/LABORATORY_MK1.md). The start is a saved game with
## four samples nobody has tested: build the sample changer, tick the tests in Workers, and find
## the reports filed, with the player's own evidence rules and energy.
const Scene = preload("res://earned_eye/awakening.tscn")
const FixIt = preload("res://earned_eye/fix_it_program.gd")
const NEW := ["awakening-lot-05", "awakening-lot-06", "awakening-lot-07", "awakening-lot-08"]
var checks := 0
var failures := 0
var eye: Node

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("LABORATORY_FAIL ", label)

func lab() -> Dictionary:
	return eye.sim.get_laboratory()

func record(lot: String) -> Dictionary:
	for r in eye.sim.get_research_knowledge():
		if r.get("lot", "") == lot:
			return r
	return {}

func asked(lot: String, id: String) -> String:
	for q in eye.sim.get_research_questions(lot):
		if q["id"] == id:
			return q["state"]
	return ""

## The clock alone, with the scene's own say about who has the fixture.
func pass_time(seconds: int) -> void:
	for i in range(seconds):
		eye.share_the_lab()
		eye.sim.advance_ticks(1000000)

## A player who finds the battery low switches everything off and sleeps until it is full.
func recharge() -> void:
	var on := {}
	for i in [0,2,3]:
		on[i] = eye.sim.get_power_allocations()[i] > 0.0
		eye.set_survival_circuit(i, false)
	for i in range(8000):
		if eye.sim.get_awakening_energy()["charge_fraction"] > 0.9:
			break
		eye.sim.advance_ticks(60000000)
	for i in [0,2,3]:
		eye.set_survival_circuit(i, on[i])

func until(done: Callable, seconds: int) -> bool:
	for i in range(seconds):
		if done.call():
			return true
		if String(lab()["status"]).begins_with("Waiting for the battery"):
			recharge()
		pass_time(1)
	return done.call()

func run() -> void:
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	check(lab().is_empty() and not eye.sim.set_lab_test("electrical", true) and not eye.sim.set_laboratory_working(true), "no sample changer, no program")
	check(eye.sim.load_json(FileAccess.get_file_as_string("res://earned_eye/recycler_save.json")), "the saved game loads")
	eye.set_survival_circuit(2, true)
	eye.step(0.05)
	eye.route_optical_power(true)
	var t = eye.terminal
	var route = t.recovery
	check(FixIt.RECIPES.has("sample-changer") and eye.sim.get_fabricator("crash-fab-a")["recipes"].has("sample-changer"), "Fix_It and the bench know the recipe")
	for i in range(400):
		if route.fab_request_blocker("fabricate", "sample-changer").is_empty():
			break
		eye.step(1.0)
	route.start_fab_job("fabricate", "sample-changer")
	for i in range(4000):
		if eye.sim.get_fabricator("crash-fab-a")["sample_changer"]:
			break
		eye.step(0.25)
	check(eye.sim.get_fabricator("crash-fab-a")["sample_changer"], "it is built: " + route.message)
	if lab().is_empty():
		finish()
		return
	t.show_module("Workers")
	t.refresh_module()
	var card: Dictionary = t.workers.laboratory
	check(card["box"].visible and card["work"].disabled and card["doing"].text == "Resting.", "the card appears, and there is nothing to start yet")
	eye._refresh()
	check(eye.crash_site.changer_visual.visible, "it stands on the station")
	check(card["rows"].size() == lab()["samples"].size() and card["rows"].has(NEW[0]), "every whole sample has a line")

	# The program, ticked out of order.
	card["tests"]["electrical"].button_pressed = true
	card["tests"]["inspect"].button_pressed = true
	check(lab()["tests"][0]["on"] and lab()["tests"][1]["on"] and not card["work"].disabled, "two tests ticked")
	card["rows"][NEW[3]].button_pressed = false
	check(lab()["samples"].any(func(s): return s["lot"] == NEW[3] and s["kept"]), "one sample is kept out")
	card["work"].pressed.emit()
	check(lab()["working"], "it starts")

	# The player comes first.
	t.menu.show()
	t.show_module("Research")
	pass_time(3)
	check(int(lab()["reports"]) == 0 and lab()["status"].begins_with("Waiting: the arm"), "not while the player is at the fixture: " + lab()["status"])
	t.show_module("Workers")

	var first := until(func(): return int(lab()["reports"]) > 0, 400)
	check(first, "the first report is filed: " + lab()["status"])
	check(eye.machines_working(), "time goes on while it is watched")
	var kept: String = eye.sim.save_json()
	check(eye.sim.load_json(kept) and eye.sim.save_json() == kept, "it saves and loads the same in the middle")
	for step in range(40):
		if range(3).all(func(i): return asked(NEW[i], "electrical") == "investigated"):
			break
		until(func(): return false, 60)
	print("LABORATORY after the first program: ", lab()["reports"], " ", lab()["status"])
	for i in range(3):
		check(asked(NEW[i], "inspect") == "investigated" and asked(NEW[i], "electrical") == "investigated", NEW[i] + " was looked at and measured")
		check(asked(NEW[i], "thermal") != "investigated", "and nothing nobody asked for")
	check(asked(NEW[3], "inspect") != "investigated", "the one kept out was left alone")
	check(eye.sim.get_campaign_crusher_lot().is_empty(), "the fixture is left empty")

	# A sample that is not ready for a test does not hold up the ones after it.
	for lot in NEW:
		eye.sim.set_lab_kept(lot, lot != NEW[1])
	eye.sim.set_lab_test("thermal", true)
	check(until(func(): return asked(NEW[1], "thermal") == "investigated", 1500), "the second sample alone is warmed: " + lab()["status"])
	eye.sim.set_lab_test("bias_pulse", true)
	for id in ["inspect", "electrical", "thermal"]:
		eye.sim.set_lab_test(id, false)
	eye.sim.set_lab_kept(NEW[0], false)
	check(until(func(): return asked(NEW[1], "bias_pulse") == "investigated", 1500), "the first is not ready, the second still gets its pulse: " + lab()["status"])
	check(asked(NEW[0], "bias_pulse") != "investigated" and String(lab()["status"]).length() > 0, "and the first still waits")
	for id in ["inspect", "electrical"]:
		eye.sim.set_lab_test(id, true)
	eye.sim.set_lab_test("bias_pulse", false)
	for lot in NEW:
		eye.sim.set_lab_kept(lot, lot == NEW[3])

	# With the heat circuit off it says what is missing, and carries on once it is there.
	t.refresh_module()
	card["tests"]["thermal"].button_pressed = true
	card["tests"]["bias_pulse"].button_pressed = true
	card["rows"][NEW[3]].button_pressed = true
	eye.set_survival_circuit(3, false)
	var looked := until(func(): return asked(NEW[3], "inspect") == "investigated", 1500)
	check(looked, "looking needs no heat, so that still gets done: " + lab()["status"])
	var said := until(func(): return String(lab()["status"]).contains("thermal circuit"), 200)
	check(said and asked(NEW[3], "thermal") != "investigated", "and it says what it waits for: " + lab()["status"])
	eye.set_survival_circuit(3, true)
	var all_done := until(func(): return lab()["status"].begins_with("Every sample"), 3000)
	print("LABORATORY after the second program: ", lab()["reports"], " ", lab()["status"])
	check(all_done and NEW.all(func(lot): return asked(lot, "thermal") == "investigated"), "with it on, all of them are finished: " + lab()["status"])
	for lot in NEW:
		check(eye.sim.get_inventory_kg(lot) > 0.0, "and every sample is still whole")

	# The press only gets drilled portions.
	t.refresh_module()
	var due: int = lab()["tests"].filter(func(x): return x["id"] == "crush")[0]["due"]
	check(due <= 1, "no starting specimen is ever offered to the press")
	check(eye.sim.set_lab_kept("nobody", true) == false and eye.sim.set_lab_test("melt", true) == false, "it refuses what it does not know")
	kept = eye.capture_opening_checkpoint()
	check(not kept.is_empty() and eye.restore_opening_checkpoint(kept), "the game's own save and load work: " + eye.opening_checkpoint_blocker())
	check(lab()["working"] and int(lab()["reports"]) >= 14, "with the program and its count")

	# Away from the crash site every fabricator button is grey: it says so once, and offers the way back.
	var panel = t.recovery
	t.show_module("Recovery")
	eye.sim.set_laboratory_working(false)
	recharge()
	for place in [1, 0]:
		if place == 1:
			panel.select_jose_place(1)
			panel.toggle_jose()
		else:
			t.refresh_module()
			check(panel.fab_why.text.contains("not parked at the crash site") and panel.fab_home_button.visible and not panel.fab_home_button.disabled, "it says why everything is grey: " + panel.fab_why.text)
			panel.fab_home_button.pressed.emit()
		check(panel.jose_engaged, "José drives: " + panel.jose_message)
		for i in range(3000):
			if not panel.jose_engaged:
				break
			eye.step(0.1)
	t.refresh_module()
	check(not panel.fab_home_button.visible and not panel.fab_why.text.contains("not parked"), "back home the line is gone: " + panel.fab_why.text)
	finish()

func finish() -> void:
	print("LABORATORY_%s checks=%d failures=%d" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(1 if failures else 0)
