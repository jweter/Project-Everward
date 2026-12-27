extends SceneTree
## The laboratory's standing orders (docs/LABORATORY_MK1.md): one press, and the mining team
## fetches rock, the station cuts samples and the reports are filed, with nobody at the arm.
## The start is a saved game with two parked miners and three known outcrops.
const Scene = preload("res://earned_eye/awakening.tscn")
const A := "crash-bot-01"
const B := "crash-bot-02"
const ROCKS := ["crash-outcrop-a", "crash-outcrop-b", "crash-outcrop-c"]
const EMPTY := "crash-outcrop-c"
var checks := 0
var failures := 0
var eye: Node

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("LAB_ORDERS_FAIL ", label)

func lab() -> Dictionary:
	return eye.sim.get_laboratory()

func rock(id: String) -> Dictionary:
	for r in lab()["rocks"]:
		if r["rock"] == id:
			return r
	return {}

## The saved game with the sample changer already built and nothing of outcrop C in the cache.
func start_save() -> String:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://earned_eye/team_save.json"))
	for site in d["probes"][0]["opening_structures"]:
		if site["kind"] == "cache":
			site["stored_material_kg"].erase("bulk:" + EMPTY)
	return JSON.stringify(d)

func samples_of(id: String) -> int:
	return eye.sim.get_station("crash-station-a")["rock_portions"].get(id, 0)

## Who has been seen on the way, and whether ever both at once.
var went := {}
var both := false
func look() -> void:
	var out := [A, B].filter(func(id): return eye.sim.get_bot(id)["state"] != "docked")
	for id in out:
		went[id] = true
	both = both or out.size() > 1

func pass_time(seconds: int) -> void:
	for i in range(seconds):
		eye.share_the_lab()
		eye.sim.advance_ticks(1000000)
		look()

func recharge() -> void:
	var on := {}
	for i in [0, 2, 3]:
		on[i] = eye.sim.get_power_allocations()[i] > 0.0
		eye.set_survival_circuit(i, false)
	for i in range(48000):
		if eye.sim.get_awakening_energy()["charge_fraction"] > 0.9:
			break
		eye.sim.advance_ticks(10000000)
		look()
	for i in [0, 2, 3]:
		eye.set_survival_circuit(i, on[i])

func until(done: Callable, seconds: int) -> bool:
	for i in range(seconds):
		if done.call():
			return true
		if eye.sim.get_awakening_energy()["charge_fraction"] < 0.35:
			recharge()
		pass_time(1)
	return done.call()

func run() -> void:
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	check(not eye.sim.set_lab_cut(true) and not eye.sim.set_lab_fetch(true), "no sample changer, no standing orders")
	check(eye.sim.load_json(start_save()), "the saved game loads")
	eye.set_survival_circuit(2, true)
	eye.set_survival_circuit(3, true)
	eye.step(0.05)
	eye.route_optical_power(true)
	var t = eye.terminal
	t.show_module("Recovery")
	t.refresh_module()
	check(t.recovery.fab_why.text.contains("Install Lens Mk I first") and not t.recovery.fab_home_button.visible, "a grey fabricator button says why without a hover: " + t.recovery.fab_why.text)
	var route = t.recovery
	for i in range(400):
		if route.fab_request_blocker("fabricate", "sample-changer").is_empty():
			break
		eye.step(1.0)
	route.start_fab_job("fabricate", "sample-changer")
	for i in range(4000):
		if eye.sim.get_fabricator("crash-fab-a")["sample_changer"]:
			break
		eye.step(0.25)
	check(eye.sim.get_fabricator("crash-fab-a")["sample_changer"], "the sample changer is built: " + route.message)
	if lab().is_empty():
		finish()
		return

	# Outcrop C has nothing in the cache, and its only sample is kept out: it has to be fetched.
	for sample in lab()["samples"]:
		if String(sample["lot"]).begins_with(EMPTY):
			eye.sim.set_lab_kept(sample["lot"], true)
	t.show_module("Workers")
	t.refresh_module()
	var card: Dictionary = t.workers.laboratory
	check(card["all"].visible and not card["cut"].button_pressed and not card["fetch"].button_pressed and not card["rocks"].visible, "the card offers it, and nothing is ordered yet")
	var before := {}
	for id in ROCKS:
		before[id] = samples_of(id)
	card["all"].pressed.emit()
	var on: Array = lab()["tests"].filter(func(x): return x["on"]).map(func(x): return x["id"])
	check(on == ["inspect", "electrical", "thermal", "bias_pulse", "crush"], "one press ticks every test it can do, but the one that spends gas: " + str(on))
	check(lab()["working"] and lab()["cut"] and lab()["fetch"], "the laboratory works, cuts and asks")
	var team: Dictionary = eye.sim.get_team()
	check(team["working"] and Array(team["members"]) == [A, B] and team["want"].is_empty(), "both idle miners are on the team, with no list of the player's")
	check(rock(EMPTY)["fetching"] and card["rocks"].text.contains("The mining team is asked for some."), "it asks for outcrop C: " + card["rocks"].text)
	check(not card["all"].visible, "and the button has done its work")
	check(until(func(): return not went.is_empty(), 4000), "one of them sets out")
	var half: String = eye.sim.save_json()
	check(eye.sim.load_json(half) and eye.sim.save_json() == half and lab()["fetch"], "it saves and loads the same on the way")
	check(until(func(): return samples_of(EMPTY) > before[EMPTY], 4000), "a sample of what it brought is cut by itself: " + lab()["status"])
	check(went.size() == 1 and not both, "one of them went, not both: " + str(went.keys()))
	var held: String = eye.sim.save_json()
	check(eye.sim.load_json(held) and eye.sim.save_json() == held, "and that sample is a sample like any other in a save")
	var done := until(func(): return ROCKS.all(func(id): return int(rock(id)["left"]) == 0 or not rock(id)["needs_sample"]) and String(lab()["status"]).begins_with("Every sample"), 6000)
	print("LAB_ORDERS ", lab()["reports"], " reports. ", lab()["status"], " ", lab()["rocks"])
	check(done, "all of it is answered: " + lab()["status"])
	for id in ROCKS:
		check(int(rock(id)["left"]) == 0 and int(rock(id)["done"]) == on.size(), id + " has a report for every test")
		check(samples_of(id) - before[id] <= 2, id + " was not cut to pieces: %d" % (samples_of(id) - before[id]))
	check(String(eye.sim.get_station("crash-station-a")["loose_portion"]).is_empty() and eye.sim.get_campaign_crusher_lot().is_empty(), "nothing is left lying about")
	var cut := ROCKS.map(func(id): return samples_of(id))
	pass_time(600)
	check(ROCKS.map(func(id): return samples_of(id)) == cut and eye.sim.get_team()["want"].is_empty(), "and then it stops cutting and fetching")
	t.refresh_module()
	check(card["rocks"].text.contains("5 of 5 tests done") and card["rocks"].text.contains("750 N") and not card["rocks"].text.contains("crash-"), "the card says what was found: " + card["rocks"].text)
	print(card["rocks"].text, "\n", card["doing"].text)

	# Without the order it leaves the cache alone, and the fetching goes with the cutting.
	card["cut"].button_pressed = false
	check(not lab()["cut"] and not lab()["fetch"] and not card["fetch"].button_pressed, "no cutting, no fetching")
	card["fetch"].button_pressed = true
	check(lab()["cut"] and card["cut"].button_pressed, "fetching is for cutting")
	var forged := JSON.parse_string(eye.sim.save_json()) as Dictionary
	forged["probes"][0]["lab_program_v1"].erase("cut")
	check(not eye.sim.load_json(JSON.stringify(forged)), "a save that fetches without cutting is refused")

	# The count on the Research tab: what the laboratory has answered is no longer news.
	var lot: String = lab()["samples"][0]["lot"]
	t.newly_ready_questions = {lot + ":inspect":1, lot + ":nothing-of-the-kind":2}
	t.lab_reports_seen = -1
	t.drop_answered_questions()
	check(t.newly_ready_questions.keys() == [lot + ":nothing-of-the-kind"], "an answered question leaves the count")
	finish()

func finish() -> void:
	print("LAB_ORDERS_%s checks=%d failures=%d" % ["PASS" if failures == 0 else "FAILED", checks, failures])
	quit(1 if failures else 0)
