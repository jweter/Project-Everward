extends SceneTree
## Sun furnace Mk I through the real scene and the real Recovery panel: F builds
## it on the basin floor, F loads it, it bakes while the wreck is away, F
## collects. Only the rock already on board is a fixture.
const Scene = preload("res://earned_eye/awakening.tscn")
const CrashSite = preload("res://earned_eye/crash_site.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("SUN_FURNACE_FAIL ", label)

func run_until(eye: Node, done: Callable, seconds: float) -> bool:
	var elapsed := 0.0
	while elapsed < seconds:
		if done.call():
			return true
		eye.step(0.05)
		elapsed += 0.05
	return done.call()

func press(eye: Node, code: int) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = true
	eye._unhandled_key_input(key)

## Standing at a spot with rock from outcrop E on board and charge in the battery.
func placed(eye: Node, x: float, y: float, yaw: float, rock_kg: float) -> bool:
	var save: Dictionary = JSON.parse_string(eye.sim.save_json())
	var body: Dictionary = save["probes"][0]["probe"]
	body["position_m"] = {"x":x, "y":y, "z":-2.75}
	body["attitude_degrees"] = {"yaw":yaw, "pitch":0.0, "roll":0.0}
	body["stored_energy_j"] = 110000.0
	for d in save["probes"][0]["world_deposits"]:
		if d["body_id"] == CrashSite.FLOOR["id"]:
			d["remaining_kg"] -= rock_kg
			d["extracted_kg"] += rock_kg
	var key := "bulk:"+String(CrashSite.FLOOR["id"])
	if rock_kg > 0.0:
		body["material_inventory_kg"][key] = float(body["material_inventory_kg"].get(key, 0.0)) + rock_kg
		body["storage_used_kg"] += rock_kg
	return eye.sim.load_json(JSON.stringify(save))

func run() -> void:
	var eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	# One press at a time, as on the long road: the chained presses are in test_short_road.gd.
	eye.terminal.workshop_first = true
	var sim = eye.sim
	var panel = eye.terminal.recovery
	check(eye.route_optical_power(true), "optics on")
	eye.terminal.menu.hide()
	eye._refresh()
	panel.refresh()
	check(not panel.furnace_button.visible and not eye.sun_furnace.visible, "no furnace is offered or drawn at the crash point")
	check(placed(eye, 14.0, 22.0, 30.0, 5.0), "stand on the basin floor with 5 kg")
	eye._refresh()
	press(eye, KEY_F)
	check(panel.state == "idle" and panel.survey_result.contains("Needs 8 kg"), "F says how much rock is missing: "+panel.survey_result)
	check(placed(eye, 14.0, 22.0, 30.0, 7.0), "12 kg on board")
	eye._refresh()
	check(panel.basin_prompt() == "F: build the sun furnace", "the view offers it: "+panel.basin_prompt())
	press(eye, KEY_F)
	check(panel.state == "cut_deploy", "F starts the job: "+panel.message)
	check(run_until(eye, func(): return String(sim.get_outcrop_job().get("kind","")) == "furnace", 120.0), "the arm reaches the site: "+panel.message)
	for i in range(1240):
		eye.step(0.05)
	eye._refresh()
	check(eye.sun_furnace.visible and eye.sun_furnace.parts[0].visible and not eye.sun_furnace.parts[-1].visible, "it goes up stone by stone")
	check(run_until(eye, func(): return bool(sim.get_furnace(0)["built"]) and panel.state == "idle", 120.0), "built: "+panel.message)
	eye._refresh()
	check(eye.sun_furnace.parts.all(func(p): return p.visible) and not eye.sun_furnace.charge.visible, "drawn complete and empty")
	check(is_equal_approx(float(sim.get_furnace(0)["rock_on_board_kg"]), 4.0), "8 kg went into it")
	press(eye, KEY_F)
	check(run_until(eye, func(): return sim.get_furnace(0).has("load") and panel.state == "idle", 120.0), "loaded: "+panel.message)
	eye._refresh()
	var load: Dictionary = sim.get_furnace(0)["load"]
	check(is_equal_approx(float(load["rock_kg"]), 4.0) and not load["done"] and eye.sun_furnace.charge.visible, "all 4 kg on board goes in the hearth")
	check(panel.furnace_status.text.contains("% baked") and panel.furnace_order(sim.get_furnace(0))["blocker"].begins_with("Still baking"), "the panel reports progress: "+panel.furnace_status.text)
	eye.markers.refresh()
	check(eye.markers.marks.any(func(m): return m["name"] == "FURNACE" and String(m["tag"]).begins_with("baking")), "its mark says how far it is")
	check(eye.checkpoint_world_matches(sim), "a checkpoint with a furnace validates")
	var kept: String = eye.capture_opening_checkpoint()
	check(not kept.is_empty() and eye.restore_opening_checkpoint(kept) and sim.get_furnace(0)["load"]["outcrop"] == CrashSite.FLOOR["id"], "it survives saving and loading")
	sim = eye.sim
	# Away on the other side of the basin, asleep.
	check(placed(eye, 2.0, 30.0, 0.0, 0.0), "drive away")
	eye.hibernate()
	check(not eye.sim.get_furnace(0)["load"]["done"], "not done yet")
	for i in range(400):
		eye.sim.advance_ticks(10000000)
		if eye.sim.get_furnace(0)["load"]["done"]:
			break
	check(eye.sim.get_furnace(0)["load"]["done"], "it bakes while the wreck sleeps far away")
	for i in range(200):
		if float(eye.survival_energy()["irradiance_w_m2"]) > 600.0:
			break
		eye.sim.advance_ticks(10000000)
	check(placed(eye, 14.0, 22.0, 30.0, 0.0), "back beside it")
	eye.set_survival_circuit(2, true)
	eye.step(0.05)
	check(eye.route_optical_power(true), "optics back on")
	eye.terminal.menu.hide()
	eye._refresh()
	check(panel.basin_prompt() == "F: collect the gas", "the view says what to do: "+panel.basin_prompt())
	var before: float = float(sim.get_furnace(0)["gas_made_kg"])
	press(eye, KEY_F)
	check(run_until(eye, func(): return int(sim.get_furnace(0)["loads_done"]) == 1 and panel.state == "idle", 120.0), "collected: "+panel.message)
	check(before == 0.0 and float(sim.get_furnace(0)["gas_made_kg"]) > 0.25 and panel.message.contains("worth baking"), "the gas is in the tank and the rock is measured: "+panel.message)
	eye._refresh()
	check(eye.sun_furnace.spent.get_child(0).visible, "baked rock is heaped beside the hearth")
	print("SUN_FURNACE_GODOT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
