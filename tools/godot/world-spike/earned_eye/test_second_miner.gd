extends SceneTree
## The owner got lost between the first mining bot and the second (December 26, 2026): the bit
## was gone, and the grey button only said "The whole intact lot must still be in storage".
## A legacy save without a probe bit may still build an independently tooled miner.
## The start is a saved game with the second bot taken out and every hard sample used up.
const Scene = preload("res://earned_eye/awakening.tscn")
const Planner = preload("res://earned_eye/engineering_planner.gd")
const SECOND := "crash-bot-02"
const LAST := "crash-outcrop-b-portion-01"
var checks := 0
var failures := 0
var eye: Node
var t: Node

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("SECOND_MINER_FAIL ", label)

func start_save() -> String:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://earned_eye/team_save.json"))
	var p: Dictionary = d["probes"][0]
	for key in ["worker_bots", "static_bodies"]:
		p[key] = p[key].filter(func(x): return x["body_id"] != SECOND)
	p.erase("mining_team_v1")
	# The first bot took the last hard sample as its bit.
	for bot in p["worker_bots"]:
		if bot["body_id"] == "crash-bot-01":
			bot["drill_bit_lot"] = LAST
			bot["drill_bit_kg"] = 0.1
	p["probe"]["material_inventory_kg"].erase(LAST)
	p["opening_upgrades"] = p["opening_upgrades"].filter(func(x): return not x.begins_with("hard-faced-bit"))
	var kg := 0.0
	for lot in p["probe"]["material_inventory_kg"]:
		kg += float(p["probe"]["material_inventory_kg"][lot])
	p["probe"]["storage_used_kg"] = kg
	return JSON.stringify(d)

func settle(seconds: float) -> void:
	for i in int(seconds * 4.0):
		eye.step(0.25)

func recharge() -> void:
	for i in [0, 2, 3]:
		eye.set_survival_circuit(i, false)
	for i in range(48000):
		if eye.sim.get_awakening_energy()["charge_fraction"] > 0.9:
			break
		eye.sim.advance_ticks(10000000)
	for i in [2, 3]:
		eye.set_survival_circuit(i, true)
	eye.route_optical_power(true)
	settle(1.0)

func run() -> void:
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	var ok: bool = eye.sim.load_json(start_save())
	check(ok, "the saved game loads")
	if not ok:
		finish()
		return
	recharge()
	t = eye.terminal
	var r = t.recovery
	t.show_module("Recovery")
	t.refresh()
	t.refresh_module()
	print("SECOND_MINER ", r.bit_button.tooltip_text, "\n", r.bot2_build_button.tooltip_text)
	check(r.bit_button.disabled and r.bit_button.tooltip_text.contains("Prepare test portion") and r.bit_button.tooltip_text.contains("outcrop B"), "the grey button says what to do: " + r.bit_button.tooltip_text)
	check(r.outcrop_status.text.contains("Prepare test portion"), "and so does the text under it, without a hover")
	check(not r.bot2_build_button.tooltip_text.contains("Prepare test portion"), "the second bot recipe no longer requires a probe bit")
	var steps: Array = []
	for i in range(80):
		if eye.sim.get_bot(SECOND).get("working", false):
			break
		if eye.sim.get_awakening_energy()["charge_fraction"] < 0.4:
			recharge()
		t.refresh()
		var g: Dictionary = t.second_miner()
		steps.append(String(g.get("control", "")))
		print("SECOND_MINER ", i, " ", g.get("text", ""), " | ", g.get("control", ""), " | ", g.get("target", {}).get("question_id", ""))
		if g.is_empty():
			settle(5.0)
			continue
		follow(g)
		settle(2.0)
		for k in range(400):
			if r.state in ["idle", "complete", "blocked"] and eye.sim.get_outcrop_job().is_empty():
				break
			settle(1.0)
	check(not steps.any(func(x): return x.contains("Grind drill bit") or x.contains("Prepare test portion")), "no repeat sample or separately ground drill bit required")
	check(eye.sim.get_fitted_drill_bit().is_empty(), "legacy missing probe bit is not magically restored")
	check(eye.sim.get_bot(SECOND).get("working", false), "the card alone leads to a second bot at work")
	finish()

## What the card names, pressed as the player would press it.
func follow(g: Dictionary) -> void:
	if g["module"] == "release_fixture":
		eye.sim.release_campaign_crusher()
	elif g["module"] == "goal_research":
		t.research_lot = g["target"]["lot"]
		t.research_id = g["target"]["question_id"]
		t.show_module("Research")
		t.refresh_module()
		if t.research_run.disabled and not t.research_tool_button.disabled:
			t.research_tool_button.pressed.emit()
		else:
			t.research_run.pressed.emit()
	elif g.has("advice"):
		var button: Button = t.recovery_control(g["advice"]["control"])
		t.show_module("Recovery")
		t.refresh_module()
		check(button.visible and not button.disabled, "%s can be pressed: %s" % [button.text, button.tooltip_text])
		button.pressed.emit()

func finish() -> void:
	print("SECOND_MINER_%s checks=%d failures=%d" % ["PASS" if failures == 0 else "FAILED", checks, failures])
	quit(1 if failures else 0)
