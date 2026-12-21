extends SceneTree
## Mine slice 1: cut a crash-site outcrop sample, pick it up, bank it and
## persist it. Real awakening scene, real GDExtension, real Recovery buttons.
const Scene = preload("res://earned_eye/awakening.tscn")
const CrashSite = preload("res://earned_eye/crash_site.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("OUTCROP_MINING_FAIL ", label)

func _initialize() -> void:
	call_deferred("run")

func spawn_eye() -> Node:
	var eye := Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	return eye

# Steps the real scene (native clock plus the Recovery route follower) until
# done() is true or the simulated-time budget runs out.
func run_until(eye: Node, done: Callable, seconds: float) -> bool:
	var elapsed := 0.0
	while elapsed < seconds:
		if done.call():
			return true
		eye.step(0.05)
		elapsed += 0.05
	return done.call()

func run() -> void:
	var eye = spawn_eye()
	if not eye.ready_for_boot or not eye.sim.has_method("get_outcrop"):
		printerr("OUTCROP_MINING_FAIL native binding unavailable")
		quit(1)
		return
	var sim = eye.sim
	var panel = eye.terminal.recovery
	var id: String = CrashSite.OUTCROP["id"]
	var blind: String = eye.capture_opening_checkpoint()
	var info: Dictionary = sim.get_outcrop(id)
	check(info.get("remaining_kg") == 1.2 and info.get("cuts") == 0 and info.get("loose_chip") == "", "fresh opening registers an untouched 1.2 kg outcrop")
	check(not blind.is_empty() and eye.checkpoint_world_matches(sim), "fresh checkpoint includes the outcrop and validates")
	check(not sim.evaluate_mine(id)["ready"] and not sim.mine_deposit(id)["accepted"] and sim.get_storage_used_kg() == 0.0, "instant G3 mining refuses the outcrop and credits nothing")
	check(not sim.add_deposit("fake", 1, 1, 1, 0.2, "outcrop:fake", "x", 1.0, 0.1), "the reserved outcrop material prefix cannot be registered as an ordinary deposit")
	panel.refresh()
	check(panel.outcrop_button.disabled and panel.outcrop_blocker().contains("optical"), "cut needs the optical feed")
	check(eye.route_optical_power(true), "restore optical feed")
	panel.refresh()
	check(not panel.outcrop_button.disabled and panel.outcrop_status.text.contains("1.20 kg left"), "cut offered with honest cost and stock")
	check(panel.outcrop_button.text.contains("600 J") and panel.outcrop_button.text.contains("30 s"), "button states energy and time")

	# Stop mid-cut: the prepaid energy is gone and no sample appears.
	panel.outcrop_button.pressed.emit()
	check(panel.state == "cut_deploy", "cut route starts")
	check(run_until(eye, func(): return panel.state == "cutting", 120.0), "arm deploys, fits the tool and reaches the face")
	check(bool(sim.get_outcrop(id)["cutting"]) and sim.save_json().is_empty() and not eye.opening_checkpoint_blocker().is_empty(), "no save while a cut runs")
	eye.step(0.5)
	panel.outcrop_cancel_button.pressed.emit()
	info = sim.get_outcrop(id)
	check(panel.state == "idle" and not info["cutting"] and info["cuts"] == 0 and info["remaining_kg"] == 1.2 and info["loose_chip"] == "", "stopping a cut produces nothing")
	check(sim.get_last_outcrop_result().contains("not refunded"), "stop explains the forfeited energy")

	# A full cut.
	var before_j: float = sim.get_stored_energy_j()
	var before_tick: int = sim.get_tick()
	panel.outcrop_button.pressed.emit()
	check(run_until(eye, func(): return panel.state == "cutting", 60.0), "second cut reaches the face")
	check(run_until(eye, func(): return panel.state == "idle", 60.0), "cut completes")
	info = sim.get_outcrop(id)
	var chip: String = info["loose_chip"]
	check(info["cuts"] == 1 and is_equal_approx(info["remaining_kg"], 1.1) and chip == id + ":cut-01", "one cut debits exactly one 0.100 kg sample")
	check(sim.get_tick() - before_tick >= 30 * 1000000 and before_j - sim.get_stored_energy_j() >= 600.0, "cut spent at least 30 s and 600 J")
	check(sim.get_storage_used_kg() == 0.0, "cutting credits nothing to inventory")
	var center: PackedFloat64Array = sim.get_body_center(chip)
	check(center.size() == 3 and is_equal_approx(center[0], CrashSite.OUTCROP["pickup"][0]) and is_equal_approx(center[2], CrashSite.OUTCROP["pickup"][2]), "loose sample rests at the outcrop pickup point")
	check(panel.target() == chip and panel.source_name(panel.selected) == "Outcrop cut sample 01", "new sample is selected in Recovery")
	check(eye.specimen_markers.has(chip) and eye.specimen_markers[chip].visible, "loose sample is drawn")
	panel.refresh()
	check(panel.outcrop_button.disabled and panel.outcrop_blocker().contains("loose"), "one loose sample at a time")
	var loose_checkpoint: String = eye.capture_opening_checkpoint()
	check(not loose_checkpoint.is_empty(), "checkpoint with a loose sample")

	# Pick it up with the ordinary acquisition route and bank it.
	check(panel.acquisition_allowed(), "loose sample can be acquired")
	panel.action.pressed.emit()
	check(run_until(eye, func(): return panel.state in ["complete", "blocked"], 240.0) and panel.state == "complete", "gripper route banks the cut sample: " + panel.message)
	var lot: String = id + "-cut-01"
	var banked := false
	for r in sim.get_research_knowledge():
		if r.get("lot") == lot and r.get("provenance") == "physical intake receipt" and r.get("source_body_id") == chip:
			banked = is_equal_approx(float(r["collected_mass_kg"]), 0.1)
	check(banked and sim.get_research_samples().has(lot), "physical intake receipt and Research sample")
	check(sim.get_body_center(chip).is_empty() and sim.get_outcrop(id)["loose_chip"] == "", "sample left the world")
	panel.refresh()
	check(not panel.outcrop_button.disabled, "next cut available again")
	var banked_checkpoint: String = eye.capture_opening_checkpoint()
	check(not banked_checkpoint.is_empty(), "checkpoint after banking")

	# Persistence: both checkpoints restore exactly.
	check(eye.restore_opening_checkpoint(loose_checkpoint), "restore checkpoint with the loose sample")
	check(sim.get_outcrop(id)["loose_chip"] == chip and sim.get_outcrop(id)["cuts"] == 1, "loose sample persists")
	check(eye.restore_opening_checkpoint(banked_checkpoint), "restore checkpoint after banking")
	check(sim.get_research_samples().has(lot) and is_equal_approx(sim.get_outcrop(id)["remaining_kg"], 1.1), "receipt and outcrop stock persist")

	# An opening checkpoint saved before the outcrop existed still loads and
	# gains the untouched outcrop.
	var old_data: Dictionary = JSON.parse_string(blind)
	var native: Dictionary = JSON.parse_string(old_data["native"])
	var bodies: Array = []
	for body in native["probes"][0]["static_bodies"]:
		if body["body_id"] != id:
			bodies.append(body)
	native["probes"][0]["static_bodies"] = bodies
	native["probes"][0].erase("world_deposits")
	var probe = ClassDB.instantiate("EverwardSim")
	check(probe.load_json(JSON.stringify(native)), "pre-outcrop native save is a valid save")
	old_data["native"] = probe.save_json()
	check(probe.get_outcrop(id).is_empty() and eye.checkpoint_world_matches(probe), "pre-outcrop checkpoint passes the world contract")
	check(eye.restore_opening_checkpoint(JSON.stringify(old_data)), "pre-outcrop checkpoint loads")
	check(sim.get_outcrop(id).get("remaining_kg") == 1.2 and sim.get_outcrop(id).get("cuts") == 0, "and gains the untouched outcrop")

	# Forged cut state is rejected by the opening contract.
	var forged: Dictionary = JSON.parse_string(banked_checkpoint)
	var forged_native: Dictionary = JSON.parse_string(forged["native"])
	for d in forged_native["probes"][0]["world_deposits"]:
		if d["body_id"] == id:
			d["remaining_kg"] = 1.2
	probe = ClassDB.instantiate("EverwardSim")
	check(not probe.load_json(JSON.stringify(forged_native)) or not eye.checkpoint_world_matches(probe), "outcrop stock that disagrees with cuts is rejected")
	print("OUTCROP_MINING_", "PASS" if failures == 0 else "FAIL", " checks=", checks)
	quit(0 if failures == 0 else 1)
