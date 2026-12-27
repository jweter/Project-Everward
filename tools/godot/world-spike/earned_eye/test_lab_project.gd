extends SceneTree
## The laboratory follows the active project (docs/LABORATORY_MK1.md): it runs what that
## project's plan is waiting for before the rest of its list, and never presses a sample the
## project needs whole. The start is a saved game with rock and samples from three outcrops.
const Scene = preload("res://earned_eye/awakening.tscn")
const Plan = preload("res://earned_eye/engineering_plan.gd")
var checks := 0
var failures := 0
var eye: Node

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("LAB_PROJECT_FAIL ", label)

func lab() -> Dictionary:
	return eye.sim.get_laboratory()

func recharge() -> void:
	var on := {}
	for i in [0, 2, 3]:
		on[i] = eye.sim.get_power_allocations()[i] > 0.0
		eye.set_survival_circuit(i, false)
	for i in range(48000):
		if eye.sim.get_awakening_energy()["charge_fraction"] > 0.9:
			break
		eye.sim.advance_ticks(10000000)
	for i in [0, 2, 3]:
		eye.set_survival_circuit(i, on[i])

## Runs until this many reports are filed, and says which, in order.
func reports(count: int, seconds: int) -> Array:
	var out: Array = []
	var seen := int(lab()["reports"])
	for i in range(seconds):
		if out.size() >= count:
			break
		if eye.sim.get_awakening_energy()["charge_fraction"] < 0.4:
			recharge()
		eye.share_the_lab()
		eye.sim.advance_ticks(1000000)
		if int(lab()["reports"]) > seen:
			seen = int(lab()["reports"])
			out.append(String(lab()["status"]))
			eye.terminal.refresh()
	return out

func portions_whole(lots: Array) -> bool:
	var whole: Array = lab()["samples"].map(func(x): return x["lot"])
	return lots.all(func(lot): return lot in whole)

func run() -> void:
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	check(not eye.sim.set_lab_project(true) and not eye.sim.set_lab_needs([], PackedStringArray()), "no sample changer, no project order")
	check(eye.sim.load_json(FileAccess.get_file_as_string("res://earned_eye/team_save.json")), "the saved game loads")
	eye.set_survival_circuit(2, true)
	eye.set_survival_circuit(3, true)
	eye.step(0.05)
	eye.route_optical_power(true)
	var t = eye.terminal
	t.show_module("Recovery")
	t.refresh_module()
	for i in range(400):
		if t.recovery.fab_request_blocker("fabricate", "sample-changer").is_empty():
			break
		eye.step(1.0)
	t.recovery.start_fab_job("fabricate", "sample-changer")
	for i in range(4000):
		if eye.sim.get_fabricator("crash-fab-a")["sample_changer"]:
			break
		eye.step(0.25)
	check(not lab().is_empty(), "the sample changer is built: " + t.recovery.message)
	if lab().is_empty():
		finish()
		return
	t.show_module("Workers")
	t.refresh_module()
	var card: Dictionary = t.workers.laboratory
	check(not lab()["project"] and not card["needs"].visible, "nobody ordered it yet")
	# One test ticked, without the look it depends on: a sample cut for it still gets its answer.
	var rested: String = eye.sim.save_json()
	for sample in lab()["samples"]:
		eye.sim.set_lab_kept(sample["lot"], true)
	eye.sim.set_lab_test("thermal", true)
	eye.sim.set_lab_cut(true)
	eye.sim.set_laboratory_working(true)
	var looked := reports(2, 3000)
	check(looked.size() == 2 and looked[0].contains("inspect") and looked[1].contains("thermal"), "it looks first, then warms it: " + str(looked) + " " + lab()["status"])
	check(eye.sim.load_json(rested) and not lab()["cut"], "back to where it was")
	eye.set_survival_circuit(2, true)
	eye.set_survival_circuit(3, true)
	eye.route_optical_power(true)
	t.refresh()

	t.chosen_id = ""
	card["project"].button_pressed = true
	check(lab()["project"] and lab()["jobs"].is_empty() and card["needs"].text.begins_with("No active project"), "without an active project it says so: " + card["needs"].text)

	# A battery needs four samples with four tests each, and all of them whole.
	t.chosen_id = "battery"
	t.refresh()
	t.refresh_module()
	var first: Array = lab()["jobs"]
	var spare := Array(lab()["spare"])
	print("LAB_PROJECT ", card["needs"].text, "\n", first, "\n", spare)
	check(not first.is_empty() and first.all(func(job): return job["test"] in Plan.CELL_SCREEN), "the battery asks for its four tests only")
	check(card["needs"].text.contains("Your project: ") and card["needs"].text.contains("Still to test for it"), "and the card says so")
	check(not spare.is_empty() and spare.size() >= 1, "it has samples to keep whole")
	eye.sim.set_lab_test("crush", true)
	check(eye.sim.set_laboratory_working(true), "it starts")
	var half: String = eye.sim.save_json()
	check(eye.sim.load_json(half) and eye.sim.save_json() == half and lab()["jobs"] == first and Array(lab()["spare"]) == spare, "the order is saved")
	var done := reports(first.size(), 6000)
	check(done.size() == first.size() and done.all(func(x): return x.begins_with("Report filed for your project")), "the project's tests come before the ticked one: " + str(done))
	check(portions_whole(spare), "and its samples are still whole")
	t.refresh_module()
	print("LAB_PROJECT ", card["needs"].text)
	var rest := reports(3, 1500)
	check(portions_whole(Array(lab()["spare"])) and portions_whole(spare), "the press leaves them alone: " + str(rest) + " " + lab()["status"])

	# The one press takes the project first too, and holding samples back does not make it cut for ever.
	card["all"].pressed.emit()
	check(lab()["project"] and lab()["cut"] and lab()["fetch"], "fetch and test everything keeps the project first")
	var cut := func(): return ["a", "b", "c"].map(func(x): return int(eye.sim.get_station("crash-station-a")["rock_portions"].get("crash-outcrop-" + x, 0)))
	var before: Array = cut.call()
	for i in range(9000):
		if String(lab()["status"]).begins_with("Every sample") and lab()["rocks"].all(func(r): return int(r["left"]) == 0):
			break
		reports(1, 60)
		t.refresh()
	print("LAB_PROJECT ", before, " ", cut.call(), " ", lab()["status"])
	check(lab()["rocks"].all(func(r): return int(r["left"]) == 0), "every rock gets its answers: " + str(lab()["rocks"]))
	for i in range(3):
		check(cut.call()[i] - before[i] <= 4, "no rock is cut to pieces: %s to %s" % [str(before), str(cut.call())])
	before = cut.call()
	reports(1, 600)
	check(cut.call() == before, "and then it stops")
	t.refresh_module()
	print("LAB_PROJECT ", card["needs"].text)

	# With nothing ticked the project alone is a program, and switched off it leaves none.
	for test in lab()["tests"]:
		eye.sim.set_lab_test(test["id"], false)
	check(lab()["working"], "a project is enough to work on")
	var forged := JSON.parse_string(eye.sim.save_json()) as Dictionary
	forged["probes"][0]["lab_program_v1"]["project"]["jobs"] = [{"lot":"x", "test":"guess"}]
	check(not eye.sim.load_json(JSON.stringify(forged)), "a save with an unknown test is refused")
	card["project"].button_pressed = false
	check(not lab()["project"] and not lab()["working"] and lab()["jobs"].is_empty() and lab()["spare"].is_empty(), "switched off, nothing is left of it")
	check(not eye.sim.set_lab_needs(first, PackedStringArray()), "and it takes no jobs")

	# Every project on the list gives jobs the laboratory knows, for samples that exist.
	var lots: Array = lab()["samples"].map(func(x): return x["lot"])
	for item in t.entries:
		t.chosen_id = item["id"]
		for job in t.lab_needs()["jobs"]:
			check(job["test"] in t.workers.LAB_WORDS and job["test"] != "burn" and job["lot"] in lots, "%s asks for something possible: %s" % [item["id"], str(job)])
	finish()

func finish() -> void:
	print("LAB_PROJECT_%s checks=%d failures=%d" % ["PASS" if failures == 0 else "FAILED", checks, failures])
	quit(1 if failures else 0)
