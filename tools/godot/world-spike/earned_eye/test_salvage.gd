extends SceneTree
## Salvage Mk I (docs/SALVAGE_MK1.md) played through the optical view: F cuts up a
## fallen section, F melts the scrap, F casts road wheels. The save comes from
## specimen_native_smoke.cpp, which cut the wreck to a flight core first:
##   EVERWARD_RIFT_SAVE=rift.json ./specimen_native_smoke
##   ... --script res://earned_eye/test_salvage.gd -- --rift-save=rift.json
## Only where the wreck stands and its charge are set by this test.
const Plan = preload("res://earned_eye/engineering_plan.gd")
const ProbePlan := preload("res://earned_eye/probe_plan.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("SALVAGE_FAIL ", label)

func press(eye: Node, code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = true
	eye._unhandled_key_input(key)

func run_until(eye: Node, done: Callable, seconds: float) -> bool:
	var elapsed := 0.0
	while elapsed < seconds:
		if done.call():
			return true
		eye.step(0.1)
		elapsed += 0.1
	return done.call()

func swap(text: String, pattern: String, with: String) -> String:
	return RegEx.create_from_string(pattern).sub(text, with)

## Stow, then stand somewhere else with a full battery. The save stays text: parsing
## and rewriting its numbers would not return them all exactly.
func stand(eye: Node, x: float, y: float) -> bool:
	var sim = eye.sim
	sim.release_campaign_crusher()
	for arm in range(2):
		if sim.get_arm_state(arm)["tool_attached"]:
			sim.detach_tool(arm)
		if sim.get_arm_state(arm)["deployed"]:
			sim.toggle_arm(arm)
	for i in range(100):
		sim.advance_ticks(100000)
	var text: String = sim.save_json()
	text = swap(text, "\"position_m\":\\s*\\{[^}]*\\}", "\"position_m\":{\"x\":%f,\"y\":%f,\"z\":-2.75}" % [x, y])
	text = swap(text, "\"attitude_degrees\":\\s*\\{[^}]*\\}", "\"attitude_degrees\":{\"yaw\":0,\"pitch\":0,\"roll\":0}")
	text = swap(text, "\"stored_energy_j\":\\s*[-0-9.eE+]+", "\"stored_energy_j\":110000")
	var ok: bool = sim.load_json(text)
	sim.allocate_power(0, 50.0)
	sim.allocate_power(2, 25.0)
	sim.advance_ticks(100000)
	eye.route_optical_power(true)
	eye._refresh()
	return ok

## The untouched opening world with one section fallen in it. The fixture save has no
## authored specimens and cutting a real section takes a whole campaign, so the two
## answers that a cut changes are added on top of the real simulation.
class CutWorld:
	extends RefCounted
	var sim: Object
	var body_saved := true
	var hulk: Dictionary
	func save_json() -> String:
		var save: Dictionary = JSON.parse_string(sim.save_json())
		if body_saved:
			save["probes"][0]["static_bodies"].append({"body_id":hulk["body"], "radius_m":hulk["radius"]})
		return JSON.stringify(save)
	func get_salvage(_arm: int) -> Dictionary: return {"hulks":[hulk]}
	func get_body_center(id: String) -> PackedFloat64Array: return sim.get_body_center(id)
	func get_bot(id: String) -> Dictionary: return sim.get_bot(id)
	func get_cache(id: String) -> Dictionary: return sim.get_cache(id)
	func get_fabricator(id: String) -> Dictionary: return sim.get_fabricator(id)
	func get_furnace(arm: int) -> Dictionary: return sim.get_furnace(arm)
	func get_outcrop(id: String) -> Dictionary: return sim.get_outcrop(id)
	func get_research_knowledge() -> Array: return sim.get_research_knowledge()
	func get_station(id: String) -> Dictionary: return sim.get_station(id)
	func get_specimen_pieces(id: String) -> int: return sim.get_specimen_pieces(id)
	func get_tender(arm: int) -> Dictionary: return sim.get_tender(arm)

## The steps under Salvage: the number of the one in hand, counted from 1.
func step_now(panel: Node) -> int:
	panel.refresh()
	var steps: Array = panel.SalvageSteps.read(panel).get("steps", [])
	for i in steps.size():
		if steps[i]["state"] == "now":
			return i + 1
	return 0

func listed_title(panel: Node) -> String:
	return panel.SalvageSteps.read(panel).get("title", "")

func listed(panel: Node) -> String:
	return "\n".join(panel.salvage_steps.get_children().map(func(line): return line.text))

## The card has the salvage step in hand, and never sends the player up the ridge for it.
func card_leads(eye: Node, number: int, words: String) -> void:
	eye.terminal.refresh()
	var said: String = eye.terminal.guidance.text
	check(said.contains("Step %d of 5." % number) and said.contains(words) and not said.contains("crash site"), "NEXT leads step %d: %s" % [number, said])

## The owner's report of December 26: the pieces cut off up on the ridge were on the
## floor all along, and nothing said so in time.
func steps_before_cutting(eye: Node, panel: Node) -> void:
	check(stand(eye, -4.0, 20.0), "stand on the open floor")
	check(step_now(panel) == 3, "the pieces are down, the furnace stands: cutting up is next")
	check(listed(panel).contains("nothing to fetch from the ridge") and listed(panel).contains("Cut up a fallen piece for 12 kg of metal") and listed(panel).contains("°"), "the list says where: "+listed(panel))
	check(panel.salvage_steps.get_index() == 0, "above the buttons")
	for button in panel.strip_buttons.values():
		check(not button.tooltip_text.contains("beside the wreck") and button.tooltip_text.contains("slid down"), "the hint on a cut section says where it went: "+button.tooltip_text)
	check(panel.strip_status.text.contains("on the basin floor"), "so does the flight core: "+panel.strip_status.text)
	check(eye.terminal.pieces_below().contains("already down there"), "and the drive down")
	eye.terminal.map_screen.refresh()
	var pieces: Array = eye.terminal.map_screen.spots.filter(func(s): return s["kind"] == "salvage")
	check(pieces.size() == 3 and pieces.any(func(s): return s["name"] == "Engine Bell"), "the map marks all three")
	eye.terminal.map_screen.choose(pieces[0]["id"])
	check(eye.terminal.map_screen.detail.text.contains("press F to cut it up"), "and says what to do there: "+eye.terminal.map_screen.detail.text)
	check(not eye.terminal.salvage_hint().is_empty() and not panel.salvage_lead_button.is_queued_for_deletion() and panel.salvage_lead_button.visible, "an offer, until the player takes it")
	panel.salvage_lead_button.pressed.emit()
	card_leads(eye, 3, "drive")
	check(not panel.salvage_lead_button.visible and eye.terminal.salvage_hint().is_empty(), "then the offer is gone")
	check(eye.terminal.drive_goal.is_finite(), "the picture marks the spot to drive to")

## The third part: metal for it, the casting, the light it adds and what is drawn.
func fan_array(eye: Node, hearth: PackedFloat64Array) -> void:
	var sim = eye.sim
	var panel = eye.terminal.recovery
	var hull: Node3D = eye.hull_detail.hull
	var shield: Dictionary = sim.get_salvage(0)["hulks"].filter(func(h): return h["section"] == "debris-shield")[0]
	eye._refresh()
	check(hull.fan == null and eye.wreck_model.find_child("SolarMesh", true, false).visible, "only the torn strip stands at first")
	check(Plan.fan_step({"salvage":sim.get_salvage(0)})["state"] == Plan.TODO, "Engineering lists the fan")
	check(ProbePlan.read(eye)["dorsal"][0] == ProbePlan.PART, "the design shows one strip of it")
	check(stand(eye, shield["center"][0] - 1.0, shield["center"][1] + 1.8), "stand beside the shield")
	press(eye, KEY_F)
	check(run_until(eye, func(): return panel.state == "idle" and is_equal_approx(sim.get_salvage(0)["scrap_kg"], 18.0), 700.0), "one press fetches the scrap for the fan: "+panel.message)
	for n in range(4):
		check(stand(eye, hearth[0] - 3.0, hearth[1] + 1.7), "stand at the furnace")
		press(eye, KEY_F)
		check(run_until(eye, func(): return panel.state == "idle", 150.0), "worked the hearth: "+panel.message)
		var melt: Dictionary = sim.get_salvage(0).get("melt", {})
		if not melt.is_empty():
			sim.advance_ticks(int(float(melt["seconds_left"])*1e6) + 2000000)
	check(is_equal_approx(sim.get_salvage(0)["metal_kg"], 18.0), "18 kg of metal: "+panel.message)
	eye._refresh()
	check(panel.basin_prompt() == "F: cast fan array", "the furnace offers it: "+panel.basin_prompt())
	press(eye, KEY_F)
	check(run_until(eye, func(): return panel.state == "idle", 240.0), "cast: "+panel.message)
	eye._refresh()
	var power: Dictionary = eye.survival_energy()
	check(is_equal_approx(power["fan_peak_w"], 24.0) and is_equal_approx(power["generation_w"], (50.0 + power["collector_peak_w"] + 24.0)*power["irradiance_w_m2"]/1000.0), "it adds its light: %s" % power["generation_w"])
	check(hull.fan.visible and hull.opening >= 0.0 and not eye.wreck_model.find_child("SolarMesh", true, false).visible, "it unfolds in place of the strip")
	hull._process(20.0)
	check(hull.petals.size() == 14 and absf(hull.petals[13].rotation.x - hull.petals[0].rotation.x) > 3.3, "and stands open")
	check(ProbePlan.read(eye)["dorsal"][0] == ProbePlan.HAVE and Plan.fan_step({"salvage":sim.get_salvage(0)})["state"] == Plan.DONE, "the design and Engineering tick it off")
	var text: String = sim.save_json()
	check(not text.is_empty() and sim.load_json(text) and is_equal_approx(eye.survival_energy()["fan_peak_w"], 24.0), "it survives saving and loading")

func opening_checkpoint_accepts(hulk: Dictionary) -> bool:
	var fresh: Node = load("res://earned_eye/awakening.tscn").instantiate()
	fresh.running = false
	root.add_child(fresh)
	var cut := CutWorld.new()
	cut.sim = fresh.sim
	cut.hulk = hulk
	var with_body: bool = fresh.checkpoint_world_matches(cut)
	cut.body_saved = false
	var without: bool = fresh.checkpoint_world_matches(cut)
	fresh.queue_free()
	return with_body and not without

func run() -> void:
	var path := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--rift-save="):
			path = arg.trim_prefix("--rift-save=")
	var kept := FileAccess.get_file_as_string(path)
	check(not kept.is_empty(), "a save with the wreck cut down was given with --rift-save=")
	var eye: Node = load("res://earned_eye/awakening.tscn").instantiate()
	eye.running = false
	root.add_child(eye)
	for i in range(3):
		await process_frame
	eye.terminal.menu.hide()
	eye._refresh()
	var sim = eye.sim
	var panel = eye.terminal.recovery
	check(sim.get_salvage(0)["hulks"].is_empty() and not panel.salvage_button.visible, "nothing to salvage before a section is cut off")
	check(sim.load_json(kept), "the native save loads")
	if failures > 0:
		quit(1)
		return
	var hulks: Array = sim.get_salvage(0)["hulks"]
	check(hulks.size() == 3, "all three cut sections lie on the floor")
	check(opening_checkpoint_accepts(hulks[0]), "an opening checkpoint accepts a fallen section, and only one that is really there")
	var bell: Dictionary = hulks.filter(func(h): return h["section"] == "main-engine")[0]
	steps_before_cutting(eye, panel)
	# One press at a time, as on the long road: the chained presses are in test_short_road.gd.
	eye.terminal.workshop_first = true
	check(stand(eye, bell["center"][0] - 1.0, bell["center"][1] + 1.8), "stand beside the engine bell")
	check(step_now(panel) == 3 and listed(panel).contains("in reach: press F"), "the step says F works here")
	eye.markers.refresh()
	check(eye.markers.marks.any(func(m): return m["name"] == "ENGINE BELL" and m["tag"] == "105 kg of metal"), "its mark says what it holds")
	check(eye.wreck_salvage.hulks["main-engine"]["root"].visible, "it is drawn")
	check(panel.basin_prompt() == "F: cut up the engine bell", "the view offers the cut: "+panel.basin_prompt())
	var bites: Array = eye.wreck_salvage.hulks["main-engine"]["bites"]
	check(bites.all(func(b): return b.visible), "whole before the first cut")
	press(eye, KEY_F)
	check(run_until(eye, func(): return String(sim.get_outcrop_job().get("kind","")) == "salvage", 120.0), "the arm gets to work: "+panel.message)
	eye._refresh()
	check(eye.wreck_salvage.sparks.emitting, "sparks fly while it cuts")
	check(panel.salvage_progress().contains("12 kg still to go"), "the card says how much this press fetches: "+panel.salvage_progress())
	check(run_until(eye, func(): return panel.state == "idle", 400.0), "one press cuts all the metal the wheels need: "+panel.message)
	eye._refresh()
	check(not eye.wreck_salvage.sparks.emitting, "and stop with the cut")
	check(is_equal_approx(sim.get_salvage(0)["scrap_kg"], 12.0), "four passes in a row bring 12 kg: "+panel.message)
	check(bites.filter(func(b): return b.visible).size() < bites.size() and bites[0].visible, "the bell has lost plates")
	panel.refresh()
	check(panel.salvage_status.text.contains("12.0 kg of scrap") and panel.melt_button.disabled and panel.melt_button.tooltip_text.contains("out of arm reach"), "Recovery says what is on board and where to go: "+panel.melt_button.tooltip_text)
	eye.terminal.refit.asked = false
	check(step_now(panel) == 4 and listed(panel).contains("2 loads"), "enough scrap: melting is next, in two loads")
	card_leads(eye, 4, "ready to melt")
	var hearth: PackedFloat64Array = sim.get_furnace(0)["hearth"]
	for n in range(2):
		check(stand(eye, hearth[0] - 3.0, hearth[1] + 1.7), "stand at the furnace")
		var words := "F: melt the scrap" if n == 0 else "F: pour the metal and reload"
		check(panel.basin_prompt() == words, "the furnace offers it: "+panel.basin_prompt())
		press(eye, KEY_F)
		check(run_until(eye, func(): return panel.state == "idle", 150.0), "worked the hearth: "+panel.message)
		eye._refresh()
		var melt: Dictionary = sim.get_salvage(0).get("melt", {})
		check(is_equal_approx(melt.get("kg", 0.0), 6.0) and eye.sun_furnace.crucible.visible, "6 kg is in the hearth")
		eye.markers.refresh()
		check(eye.markers.marks.any(func(m): return m["name"] == "FURNACE" and String(m["tag"]).begins_with("melting")), "its mark says how far it is")
		check(eye.time_lapse.furnace_baking() and eye.time_lapse.metal_melting(), "a time-lapse waits for the metal")
		check(panel.furnace_order(sim.get_furnace(0))["blocker"].begins_with("Still melting"), "nothing else goes in meanwhile")
		check(step_now(panel) == 4 and listed(panel).contains("Press T"), "the step says how to wait: "+listed(panel))
		sim.advance_ticks(int(float(melt["seconds_left"])*1e6) + 2000000)
	check(stand(eye, hearth[0] - 3.0, hearth[1] + 1.7), "back at the furnace")
	check(panel.basin_prompt() == "F: pour the metal", "the last of it is ready: "+panel.basin_prompt())
	press(eye, KEY_F)
	check(run_until(eye, func(): return panel.state == "idle", 150.0) and is_equal_approx(sim.get_salvage(0)["metal_kg"], 12.0), "12 kg of metal: "+panel.message)
	eye._refresh()
	check(Plan.salvage_step({"salvage":sim.get_salvage(0), "sun_furnace":sim.get_furnace(0)})["state"] == Plan.TODO, "Engineering still has the wheels to do")
	check(panel.basin_prompt() == "F: cast road wheels", "wheels come first: "+panel.basin_prompt())
	check(step_now(panel) == 5, "casting is the last step")
	card_leads(eye, 5, "enough metal")
	check(not panel.cast_buttons["road-wheels"].disabled and panel.cast_buttons["gas-bottle"].tooltip_text.begins_with("Build the furnace tender first"), "both parts are listed, the bottle waits for the tender")
	check(not panel.cast_buttons["mirror-row-1"].visible and panel.launch_text().is_empty(), "nothing hints at a launch before the ice is found")
	press(eye, KEY_F)
	check(run_until(eye, func(): return panel.state == "idle", 240.0), "cast: "+panel.message)
	eye._refresh()
	check(is_equal_approx(sim.get_salvage(0)["drive_mps"], 1.1) and sim.get_salvage(0)["metal_kg"] < 0.001, "the drive is faster and the metal is used")
	check(not eye.terminal.refit.wheels_first() and listed_title(panel) == "Fan array", "the list goes on with the next part")
	check(eye.hull_detail.wheels[0].get_child(1).get_meta("cast", false), "the new wheels are drawn")
	check(Plan.salvage_step({"salvage":sim.get_salvage(0), "sun_furnace":sim.get_furnace(0)})["state"] == Plan.DONE, "Engineering ticks it off")
	var text: String = sim.save_json()
	check(not text.is_empty() and sim.load_json(text) and is_equal_approx(sim.get_salvage(0)["drive_mps"], 1.1), "it survives saving and loading")
	fan_array(eye, hearth)
	print("SALVAGE_TEST checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
