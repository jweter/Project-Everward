extends SceneTree
## Recycler Mk I through the real scene (docs/RECYCLER_MK1.md). The start is a saved game with a
## fabricator, hard rock and a shelf of leftovers: build it, give it orders in Workers, follow
## every gram, and save and load in the middle of a lot.
const Scene = preload("res://earned_eye/awakening.tscn")
const FixIt = preload("res://earned_eye/fix_it_program.gd")
var checks := 0
var failures := 0
var eye: Node

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("RECYCLER_FAIL ", label)

func stock(lot: String) -> float:
	return eye.sim.get_inventory_kg(lot)

## Seconds go by with the battery kept up, as a sunny day would.
func pass_time(seconds: int) -> void:
	for i in range(seconds):
		eye.sim.advance_ticks(1000000)

func run() -> void:
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	check(eye.sim.get_recycler().is_empty() and not eye.sim.set_recycler_automatic(true) and not eye.sim.order_recycling("x", true), "no recycler, no orders")
	check(eye.sim.load_json(FileAccess.get_file_as_string("res://earned_eye/recycler_save.json")), "the saved game loads")
	eye.set_survival_circuit(2, true)
	eye.step(0.05)
	eye.route_optical_power(true)
	var t = eye.terminal
	t.show_module("Workers")
	t.refresh_module()
	check(not t.workers.recycler["box"].visible, "no card before it is built")
	check(FixIt.RECIPES.has("recycler") and eye.sim.get_fabricator("crash-fab-a")["recipes"].has("recycler"), "Fix_It and the bench know the recipe")

	# Built at the bench through the panel's own request.
	var route = t.recovery
	var why := ""
	for i in range(400):
		why = route.fab_request_blocker("fabricate", "recycler")
		if why.is_empty() and route.state != "blocked":
			break
		eye.step(1.0)
	print("RECYCLER blocker before building: ", why)
	route.start_fab_job("fabricate", "recycler")
	for i in range(4000):
		if eye.sim.get_fabricator("crash-fab-a")["recycler"]:
			break
		eye.step(0.25)
	check(eye.sim.get_fabricator("crash-fab-a")["recycler"], "it is built: " + route.message)
	if not eye.sim.get_fabricator("crash-fab-a")["recycler"]:
		finish()
		return
	t.show_module("Workers")
	t.refresh_module()
	var card: Dictionary = t.workers.recycler
	check(card["box"].visible and card["doing"].text.begins_with("Resting"), "the card appears and waits for orders")
	eye._refresh()
	check(eye.crash_site.recycler_visual.visible, "it stands beside the bench")
	var info: Dictionary = eye.sim.get_recycler()
	check(not info["items"].is_empty() and card["rows"].size() == info["items"].size(), "every leftover has a line")
	check(not eye.sim.order_recycling("awakening-lot-99", true), "it refuses what is not there")
	for item in info["items"]:
		check(not String(item["lot"]).begins_with("campaign-battery:") and not String(item["lot"]).begins_with("bulk:"), "nothing in use is offered: " + item["lot"])

	# Nothing goes in without an order.
	var before: String = JSON.stringify(eye.sim.get_recycler()["items"])
	pass_time(30)
	check(JSON.stringify(eye.sim.get_recycler()["items"]) == before, "no order, nothing taken")

	# One lot by hand, saved and loaded half way.
	var pick := ""
	for item in info["items"]:
		if String(item["lot"]).begins_with("campaign-cast:"):
			pick = item["lot"]
			break
	check(not pick.is_empty(), "there is a casting to take")
	var kg := stock(pick)
	card["rows"][pick].button_pressed = true
	check(eye.sim.get_recycler()["queued"] == 1, "a tick is an order")
	pass_time(5)
	info = eye.sim.get_recycler()
	check(info["lot"] == pick and float(info["share"]) > 0.0 and stock(pick) == kg, "it works on the lot, which stays whole until it is done: " + info["status"])
	check(eye.machines_working(), "time goes on while it is watched")
	var kept: String = eye.sim.save_json()
	check(eye.sim.load_json(kept) and eye.sim.save_json() == kept, "half way, it saves and loads the same")
	for i in range(600):
		if stock(pick) == 0.0:
			break
		pass_time(1)
	info = eye.sim.get_recycler()
	check(stock(pick) == 0.0 and is_equal_approx(float(info["taken_kg"]), kg), "the lot is gone and on record")
	check(absf(float(info["reclaimed_kg"]) - 0.9*kg) < 1e-9, "nine tenths of it is rock again")
	kept = eye.sim.save_json()
	check(eye.sim.load_json(kept) and eye.sim.save_json() == kept, "the save with a recycled lot loads the same")
	check(absf(float(eye.sim.get_recycler()["reclaimed_kg"]) - 0.9*kg) < 1e-9 and stock(pick) == 0.0, "and nothing came back twice")

	# A save that claims more rock than was recycled is refused.
	var forged := kept.replace("\"bulk:reclaimed\":", "\"bulk:reclaimed\":1")
	check(forged != kept and not eye.sim.load_json(forged), "rock from nowhere is refused")
	check(eye.sim.load_json(kept), "the honest one still loads")

	# By itself it takes waste and nothing else.
	t.refresh_module()
	card["auto"].button_pressed = true
	var waste: Array = eye.sim.get_recycler()["items"].filter(func(i): return i["waste"]).map(func(i): return i["lot"])
	var rest: Array = eye.sim.get_recycler()["items"].filter(func(i): return not i["waste"]).map(func(i): return i["lot"])
	print("RECYCLER waste ", waste, " by choice ", rest)
	# It stops at 30% of the battery, so this takes as long as the light needs.
	var waited := false
	for i in range(2000):
		if not waste.any(func(lot): return stock(lot) > 0.0):
			break
		eye.sim.advance_ticks(30000000)
		if String(eye.sim.get_recycler()["status"]).begins_with("Waiting for the battery"):
			waited = true
	print("RECYCLER waited for light: ", waited)
	check(waste.all(func(lot): return stock(lot) == 0.0), "all the waste is gone: " + eye.sim.get_recycler()["status"])
	check(rest.all(func(lot): return stock(lot) > 0.0), "and nothing that was not waste")
	t.refresh_module()
	kept = eye.sim.save_json()
	check(eye.sim.load_json(kept) and eye.sim.save_json() == kept, "the last save loads the same")

	var saved: String = eye.capture_opening_checkpoint()
	check(not saved.is_empty() and eye.restore_opening_checkpoint(saved) and eye.sim.save_json() == kept, "the game's own save and load agree: " + eye.opening_checkpoint_blocker())

	# Down in the basin the waste is on board and the jaws are not, so it waits and says so.
	var far := FileAccess.get_file_as_string("res://earned_eye/workers_save.json").replace("\"scan-mirror\"", "\"scan-mirror\",\"recycler\"")
	check(eye.sim.load_json(far), "the save down in the basin loads")
	pick = "campaign-cast:crash-outcrop-b-portion-01"
	check(eye.sim.set_recycler_automatic(true) and eye.sim.order_recycling(pick, true), "an order can be given from the basin")
	pass_time(3)
	check(eye.sim.get_recycler()["status"].begins_with("Waiting for you") and stock(pick) > 0.0, "it waits: " + eye.sim.get_recycler()["status"])
	finish()

func finish() -> void:
	print("RECYCLER_%s checks=%d failures=%d" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(1 if failures else 0)
