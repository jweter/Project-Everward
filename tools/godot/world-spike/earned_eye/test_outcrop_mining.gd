extends SceneTree
## Mine slices 1 to 5: cut a crash-site outcrop sample, pick it up, bank it
## and persist it; grind a drill bit from a hard lot and drill the outcrop in
## bulk; build a storage cache; build a research station that prepares test
## portions from cache rock; build a mining bot that drills and hauls on its own. Real awakening scene, real GDExtension, real Recovery buttons.
const Scene = preload("res://earned_eye/awakening.tscn")
const CrashSite = preload("res://earned_eye/crash_site.gd")
const Plan = preload("res://earned_eye/engineering_plan.gd")
const Planner = preload("res://earned_eye/engineering_planner.gd")
const FixItChecks = preload("res://earned_eye/fix_it_checks.gd")
const SurveyEvidence = preload("res://earned_eye/survey_evidence.gd")
var checks := 0
var failures := 0

## Desktop playtest mode "miningtest" (tools/godot/playtest/run_playtest.py).
const PlaytestEvidence = preload("res://earned_eye/playtest_evidence.gd")
var playtest: RefCounted = PlaytestEvidence.open("miningtest")
func finish_playtest(code: int) -> void:
	if playtest != null:
		playtest.finish(code)
	quit(code)
func check(ok: bool, label: String) -> void:
	checks += 1
	if playtest != null:
		playtest.check(label, ok)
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
		finish_playtest(1)
		return
	var sim = eye.sim
	var panel = eye.terminal.recovery
	var id: String = CrashSite.OUTCROP["id"]
	var blind: String = eye.capture_opening_checkpoint()
	for result in FixItChecks.verify():
		check(result["ok"], result["name"])
	fix_it_stage(eye, 0, "optics", "blind start")
	var info: Dictionary = sim.get_outcrop(id)
	check(info.get("remaining_kg") == 40.0 and info.get("cuts") == 0 and info.get("loose_chip") == "", "fresh opening registers an untouched 40 kg outcrop")
	check(not blind.is_empty() and eye.checkpoint_world_matches(sim), "fresh checkpoint includes the outcrop and validates")
	destination_checks(eye, blind)
	check(not sim.evaluate_mine(id)["ready"] and not sim.mine_deposit(id)["accepted"] and sim.get_storage_used_kg() == 0.0, "instant G3 mining refuses the outcrop and credits nothing")
	check(not sim.add_deposit("fake", 1, 1, 1, 0.2, "outcrop:fake", "x", 1.0, 0.1), "the reserved outcrop material prefix cannot be registered as an ordinary deposit")
	panel.refresh()
	check(panel.outcrop_button.disabled and panel.outcrop_blocker().contains("optical"), "cut needs the optical feed")
	check(eye.route_optical_power(true), "restore optical feed")
	fix_it_stage(eye, 1, "specimen", "eye restored")
	panel.refresh()
	check(not panel.outcrop_button.disabled and panel.outcrop_status.text.contains("holds 40.00 kg"), "cut offered with honest cost and stock")
	check(panel.outcrop_button.text.contains("600 J") and panel.outcrop_button.text.contains("30 s"), "button states energy and time")

	# Stop mid-cut: the prepaid energy is gone and no sample appears.
	panel.outcrop_button.pressed.emit()
	check(panel.state == "cut_deploy", "cut route starts")
	check(run_until(eye, func(): return panel.state == "cutting", 120.0), "arm deploys, fits the tool and reaches the face")
	check(bool(sim.get_outcrop(id)["cutting"]) and sim.save_json().is_empty() and not eye.opening_checkpoint_blocker().is_empty(), "no save while a cut runs")
	eye.step(0.5)
	panel.outcrop_cancel_button.pressed.emit()
	info = sim.get_outcrop(id)
	check(panel.state == "idle" and not info["cutting"] and info["cuts"] == 0 and info["remaining_kg"] == 40.0 and info["loose_chip"] == "", "stopping a cut produces nothing")
	check(sim.get_last_outcrop_result().contains("not refunded"), "stop explains the forfeited energy")

	# A full cut.
	var before_j: float = sim.get_stored_energy_j()
	var before_tick: int = sim.get_tick()
	panel.outcrop_button.pressed.emit()
	check(run_until(eye, func(): return panel.state == "cutting", 60.0), "second cut reaches the face")
	check(run_until(eye, func(): return panel.state == "idle", 60.0), "cut completes")
	info = sim.get_outcrop(id)
	var chip: String = info["loose_chip"]
	check(info["cuts"] == 1 and is_equal_approx(info["remaining_kg"], 39.9) and chip == id + ":cut-01", "one cut debits exactly one 0.100 kg sample")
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
	var dynamic_source: Dictionary=eye.terminal.next_goal_source(panel.SOURCES.size())
	check(dynamic_source.get("index",-1)==panel.selected and dynamic_source.get("local",false), "goal guidance recognizes live mined source beyond original eleven")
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
	check(sim.get_research_samples().has(lot) and is_equal_approx(sim.get_outcrop(id)["remaining_kg"], 39.9), "receipt and outcrop stock persist")

	# An opening checkpoint saved before the outcrop existed still loads and
	# gains the untouched outcrop.
	var old_data: Dictionary = JSON.parse_string(blind)
	var native: Dictionary = JSON.parse_string(old_data["native"])
	var bodies: Array = []
	for body in native["probes"][0]["static_bodies"]:
		# Slice 5E bodies postdate any pre-outcrop save.
		if not (String(body["body_id"]) in [id, CrashSite.DEST["id"], CrashSite.FLOOR["id"], CrashSite.RIDGE["id"]]):
			bodies.append(body)
	native["probes"][0]["static_bodies"] = bodies
	native["probes"][0].erase("world_deposits")
	var probe = ClassDB.instantiate("EverwardSim")
	check(probe.load_json(JSON.stringify(native)), "pre-outcrop native save is a valid save")
	old_data["native"] = probe.save_json()
	check(probe.get_outcrop(id).is_empty() and eye.checkpoint_world_matches(probe), "pre-outcrop checkpoint passes the world contract")
	check(eye.restore_opening_checkpoint(JSON.stringify(old_data)), "pre-outcrop checkpoint loads")
	check(sim.get_outcrop(id).get("remaining_kg") == 40.0 and sim.get_outcrop(id).get("cuts") == 0, "and gains the untouched outcrop")

	# A slice-1 checkpoint (1.2 kg outcrop, one sample banked) grows to bulk size.
	var legacy: Dictionary = JSON.parse_string(banked_checkpoint)
	var legacy_native: Dictionary = JSON.parse_string(legacy["native"])
	for d in legacy_native["probes"][0]["world_deposits"]:
		if d["body_id"] == id:
			d["remaining_kg"] = 1.1
	probe = ClassDB.instantiate("EverwardSim")
	check(probe.load_json(JSON.stringify(legacy_native)), "slice-1 native save loads")
	legacy["native"] = probe.save_json()
	check(eye.checkpoint_world_matches(probe), "slice-1 outcrop passes the world contract")
	check(eye.restore_opening_checkpoint(JSON.stringify(legacy)), "slice-1 checkpoint restores")
	info = sim.get_outcrop(id)
	check(is_equal_approx(info["remaining_kg"], 39.9) and info["cuts"] == 1 and sim.get_research_samples().has(lot), "and grows to 40 kg keeping its cut sample")

	# Forged cut state is rejected by the opening contract.
	var forged: Dictionary = JSON.parse_string(banked_checkpoint)
	var forged_native: Dictionary = JSON.parse_string(forged["native"])
	for d in forged_native["probes"][0]["world_deposits"]:
		if d["body_id"] == id:
			d["remaining_kg"] = 41.0
	probe = ClassDB.instantiate("EverwardSim")
	check(not probe.load_json(JSON.stringify(forged_native)) or not eye.checkpoint_world_matches(probe), "more rock than an outcrop holds is rejected")
	drill_checks(eye, banked_checkpoint)
	floor_checks(eye)
	bake_checks(eye)
	fix_it_stage(eye, 3, "cache", "bit and first rock")
	cache_checks(eye)
	fix_it_stage(eye, 4, "station", "cache built")
	station_checks(eye)
	fix_it_stage(eye, 4, "miner", "station built")
	bot_checks(eye)
	fix_it_stage(eye, 5, "scout", "miner built")
	scout_checks(eye)
	retarget_checks(eye)
	fab_checks(eye)
	fix_it_stage(eye, 6, "", "first upgrades")
	outcrop_c_checks(eye)
	lead_checks(eye)
	bot2_checks(eye)
	tray_checks(eye)
	lab_part_checks(eye)
	arm_checks(eye)
	fix_it_final(eye)
	print("OUTCROP_MINING_", "PASS" if failures == 0 else "FAIL", " checks=", checks)
	finish_playtest(0 if failures == 0 else 1)

# Flight slice 5E: outcrop D and the aft ridge in the real opening. The hop
# itself is native-tested only (no real save holds enough gas to fly).
func destination_checks(eye: Node, blind: String) -> void:
	var sim = eye.sim
	var panel = eye.terminal.recovery
	var dest: Dictionary = CrashSite.DEST
	var basin: Dictionary = CrashSite.FLOOR
	var ridge: Dictionary = CrashSite.RIDGE
	var d: Dictionary = sim.get_outcrop(dest["id"])
	var dc: PackedFloat64Array = sim.get_body_center(dest["id"])
	var rc: PackedFloat64Array = sim.get_body_center(ridge["id"])
	check(not d.is_empty() and float(d["remaining_kg"]) == 40.0 and int(d["cuts"]) == 0 and dc.size() == 3 and is_equal_approx(dc[0], -0.55) and is_equal_approx(dc[1], -2.0) and is_equal_approx(dc[2], -3.8), "a new game registers outcrop D at its authored place")
	check(rc.size() == 3 and is_equal_approx(rc[0], -6.8) and is_equal_approx(rc[2], -2.79) and sim.get_outcrop(ridge["id"]).is_empty(), "a new game registers the aft rubble ridge as plain collision")
	check(eye.crash_site.collision_visuals.has(dest["id"]) and eye.crash_site.collision_visuals.has(ridge["id"]), "outcrop D and the ridge have scene geometry")
	check(not panel.at_destination() and panel.work_outcrop()["id"] == CrashSite.OUTCROP["id"], "at the crash site the panel works outcrop A")
	check(not bool(sim.get_bulk_degas(dest["id"]).get("measured", true)), "outcrop D's gas is unknown until tested or baked")
	check(sim.get_hop_to_blocker(float(dest["hop_x"])) == "Install the thruster first", "the hop to D waits for a thruster: " + sim.get_hop_to_blocker(float(dest["hop_x"])))
	eye.terminal.refresh_hop_controls()
	check(not eye.terminal.hop_row.visible or eye.terminal.hop_dest_button.disabled, "the hop-to-D button is never live without a thruster")
	var e: Dictionary = sim.get_outcrop(basin["id"])
	check(not e.is_empty() and float(e["remaining_kg"]) == 40.0 and eye.crash_site.collision_visuals.has(basin["id"]), "a new game registers outcrop E on the basin floor")
	# A checkpoint saved before outcrops D and E and the ridge gains them on restore.
	var old: Dictionary = JSON.parse_string(blind)
	var native: Dictionary = JSON.parse_string(old["native"])
	native["probes"][0]["static_bodies"] = native["probes"][0]["static_bodies"].filter(func(b): return not (String(b["body_id"]) in [dest["id"], basin["id"], ridge["id"]]))
	native["probes"][0]["world_deposits"] = native["probes"][0]["world_deposits"].filter(func(w): return not (String(w["body_id"]) in [dest["id"], basin["id"]]))
	var probe = ClassDB.instantiate("EverwardSim")
	check(probe.load_json(JSON.stringify(native)) and eye.checkpoint_world_matches(probe), "a pre-5E checkpoint without D or the ridge still validates")
	old["native"] = probe.save_json()
	var legacy := JSON.stringify(old)
	check(eye.restore_opening_checkpoint(legacy) and not sim.get_outcrop(dest["id"]).is_empty() and not sim.get_outcrop(basin["id"]).is_empty() and sim.get_body_center(ridge["id"]).size() == 3, "restoring a pre-5E checkpoint seeds D and the ridge")
	# Forged geometry is refused.
	for which in [dest["id"], basin["id"], ridge["id"]]:
		var forged: Dictionary = JSON.parse_string(JSON.parse_string(blind)["native"])
		for b in forged["probes"][0]["static_bodies"]:
			if b["body_id"] == which:
				b["center_m"]["x"] = float(b["center_m"]["x"]) - 0.1
		probe = ClassDB.instantiate("EverwardSim")
		check(not probe.load_json(JSON.stringify(forged)) or not eye.checkpoint_world_matches(probe), "a moved " + which + " is rejected")
	check(eye.restore_opening_checkpoint(blind) and eye.capture_opening_checkpoint() == blind, "the opening is restored exactly after the destination checks")

# Fix_It at one point of the real campaign: the right version, advice that
# names the next build, honest build costs, and no change to the simulation.
func fix_it_stage(eye: Node, version: int, wanted: String, label: String) -> void:
	var t = eye.terminal
	if version > 0:
		eye.route_optical_power(true)
	t.show_module("Fix_It")
	var before: String = eye.sim.save_json()
	t.refresh()
	var fix = t.fix_it
	var ids: Array = fix.findings.map(func(item): return item["id"])
	check(fix.Program.level(fix.state) == version, "Fix_It %s: version %d, got %d" % [label, version, fix.Program.level(fix.state)])
	check(wanted.is_empty() or ids.has(wanted), "Fix_It %s: advises %s: %s" % [label, wanted, ids])
	check(not fix.version_label.text.is_empty() and (fix.findings.is_empty() or fix.detail.text.contains("LIMIT: ")), "Fix_It %s: screen explains itself" % label)
	for i in fix.findings.size():
		if fix.findings[i]["module"] == "eye":
			continue
		t.show_module("Fix_It")
		fix.picker.select(i)
		fix.inspect(i)
		var module: String = fix.findings[i]["module"]
		fix.go_button.pressed.emit()
		check(t.active_module == ("Research" if module == "goal_research" else module), "Fix_It %s: %s opens %s, got %s" % [label, ids[i], module, t.active_module])
	check(eye.sim.save_json() == before, "Fix_It %s: advice and navigation change nothing" % label)
	t.show_module("Recovery")

# Costs written in the program match what each build really is, a hard-faced
# bit is not advised twice, and setting advice aside keeps it at the bottom.
func fix_it_final(eye: Node) -> void:
	var sim = eye.sim
	var fix = eye.terminal.fix_it
	var build: Dictionary = fix.Program.BUILD
	check(is_equal_approx(build["cache"]["kg"], sim.get_cache(CrashSite.CACHE["id"])["build_kg"]) and is_equal_approx(build["station"]["kg"], sim.get_station(CrashSite.STATION["id"])["build_kg"]) and is_equal_approx(build["miner"]["kg"], sim.get_bot(CrashSite.BOT["id"])["build_kg"]) and is_equal_approx(build["scout"]["kg"], sim.get_bot(CrashSite.SCOUT["id"])["build_kg"]), "Fix_It build costs match the native costs")
	sim.set_bot_working(CrashSite.BOT["id"], true)
	recharge(eye, 40000.0)
	fix.clear_session()
	run_until(eye, func(): return float(fix.program.watched.get(CrashSite.BOT["id"], {}).get("total", 0.0)) >= 900.0, 1500.0)
	var row: Dictionary = fix.program.watched.get(CrashSite.BOT["id"], {})
	check(row.get("total", 0.0) >= 900.0 and is_equal_approx(row["total"], row["charging"] + row["moving"] + row["working"] + row["unloading"]), "Fix_It timed the miner at work: %s" % row)
	# Park it, or it takes the charge the probe needs for its own computer.
	sim.set_bot_working(CrashSite.BOT["id"], false)
	run_until(eye, func(): return sim.get_bot(CrashSite.BOT["id"])["state"] == "docked", 600.0)
	recharge(eye, 40000.0)
	row = fix.program.watched[CrashSite.BOT["id"]]
	eye.terminal.show_module("Fix_It")
	eye.terminal.refresh()
	var ids: Array = fix.findings.map(func(item): return item["id"])
	check(ids.has("upgrade:hard-faced-bit") and fix.history_label.text.contains("Second mining bot built") and not ids.has("upgrade:starboard-arm") and not ids.has("upgrade:cache-wall"), "finished upgrades are not advised again: %s" % [ids])
	check(ids.has("miner-charge") == (row["charging"] / row["total"] >= 0.3), "charging advice follows the measured share")
	check(fix.watch_label.text.contains("Mining bot") and fix.history_label.text.contains("Storage cache built") and fix.history_label.text.contains("hard faced bit"), "watched work and repair log shown: " + fix.watch_label.text)
	print("FIX_IT_SCREEN\n", fix.version_label.text, "\n", ids, "\n", fix.detail.text, "\n", fix.watch_label.text, "\n", fix.history_label.text)
	if not fix.findings.is_empty() and fix.findings[0]["severity"] != "CRITICAL":
		var first: String = fix.findings[0]["id"]
		fix.picker.select(0)
		fix.inspect(0)
		fix.defer_button.pressed.emit()
		check(fix.findings.back()["id"] == first and fix.findings.back()["deferred"], "Not now moves advice to the bottom")

# Mine slice 2: bank a hard lot, grind a drill bit from it, drill the outcrop.
func drill_checks(eye: Node, banked_checkpoint: String) -> void:
	var sim = eye.sim
	var panel = eye.terminal.recovery
	var id: String = CrashSite.OUTCROP["id"]
	check(eye.restore_opening_checkpoint(banked_checkpoint), "restore the banked checkpoint for drilling")
	check(eye.route_optical_power(true), "optics on for drilling")
	panel.refresh()
	check(panel.drill_button.disabled and panel.drill_request_blocker().contains("drill bit"), "drilling needs a drill bit")
	check(panel.bit_button.disabled and panel.drill_bit_candidate()["lot"] == "", "the soft cut sample cannot become a bit")
	check(sim.get_drill_bit_blocker(id + "-cut-01") == "Needs a crush test with no fracture at 250 N or more", "bit gate names the missing evidence")
	# Bank "second-low" (fracture threshold above 750 N) with the ordinary route.
	var hard_lot := ""
	for i in panel.sources().size():
		if panel.sources()[i]["id"] == "second-low":
			panel.selected = i
			hard_lot = panel.sources()[i]["lot"]
	panel.refresh()
	panel.action.pressed.emit()
	check(run_until(eye, func(): return panel.state in ["complete", "blocked"], 300.0) and panel.state == "complete", "bank the hard specimen: " + panel.message)
	check(sim.stage_campaign_optics(hard_lot) and sim.run_research_question(hard_lot, "inspect")["accepted"], "inspect the hard lot")
	check(sim.attach_tool(0) and sim.seat_campaign_crusher(hard_lot) and sim.set_campaign_crusher_load(1) and sim.run_research_question(hard_lot, "crush")["accepted"], "crush test at 250 N")
	var high: Dictionary = {}
	if sim.set_campaign_crusher_load(2):
		high = sim.run_research_question(hard_lot, "higher_load")
	check(high.get("accepted", false) and String(high["observation"].get("outcome", "")).to_lower().contains("no"), "no fracture at 750 N")
	sim.release_campaign_crusher()
	panel.refresh()
	check(panel.drill_bit_candidate()["lot"] == hard_lot and not panel.bit_button.disabled and panel.bit_button.text.contains(hard_lot), "Recovery offers the hard lot for a bit")
	var before_j: float = sim.get_stored_energy_j()
	panel.bit_button.pressed.emit()
	check(sim.get_outcrop_job().get("kind", "") == "bit", "bit grinding runs")
	# Work that needs nothing from the player goes faster the longer it runs
	# (docs/TIME_LAPSE_MK1.md). Frames drive it, so step() alone stays at true speed.
	check(eye.work_rate_after(0.5) == 1.0, "work begins at true speed")
	for i in range(8):
		eye.work_rate = eye.work_rate_after(1.0)
	check(is_equal_approx(eye.work_rate, eye.WORK_RATE), "a long job speeds up: %.1f" % eye.work_rate)
	var tick_before: int = sim.get_tick()
	eye.step(0.05)
	check(absf(float(sim.get_tick()-tick_before)-0.05e6*eye.WORK_RATE) <= 16667.0 and eye.status.text.contains("TIME ×"), "the simulation takes every step of the faster time and the picture says so: %d" % (sim.get_tick()-tick_before))
	eye.work_rate = 1.0
	check(run_until(eye, func(): return sim.get_outcrop_job().is_empty(), 40.0), "bit grinding finishes")
	check(eye.work_rate_after(1.0) == 1.0, "true speed again once the job is done")
	check(sim.get_fitted_drill_bit() == hard_lot and sim.get_inventory_kg(hard_lot) == 0.0 and is_equal_approx(sim.get_inventory_kg("drill-bit:" + hard_lot), 0.31), "the whole lot became the bit")
	check(before_j - sim.get_stored_energy_j() >= 399.0, "the bit cost its prepaid energy")
	panel.refresh()
	check(not panel.bit_button.visible, "no second bit offered")
	# Drilling stops by itself at a quarter of the battery: recharge past that,
	# with enough for three passes, then drill with Keep drilling on.
	sim.allocate_power(2, 25.0)
	hibernate_until(eye, panel.DRILL_FLOOR * sim.get_energy_capacity_j() + 20000.0)
	eye.route_optical_power(true)
	panel.refresh()
	check(panel.drill_request_blocker() == "" and not panel.drill_button.disabled and panel.drill_button.text.contains("1500 J"), "drill offered with honest cost: " + panel.drill_request_blocker())
	panel.keep_drilling.button_pressed = true
	panel.drill_button.pressed.emit()
	check(run_until(eye, func(): return bool(sim.get_outcrop(id).get("drilling", false)), 120.0), "arm takes the drill to the face")
	check(eye.native_arm.drill_head.visible and eye.native_arm.drill_dust.emitting, "drill head shows and throws dust while drilling")
	var spin_a: float = eye.native_arm.drill_spin.rotation.y
	eye.step(0.3)
	check(not is_equal_approx(eye.native_arm.drill_spin.rotation.y, spin_a), "drill head spins with simulation time")
	const Machine = preload("res://earned_eye/machine_sounds.gd")
	check(Machine.observe(sim)["process"] == "drill", "the drill loop sound follows the native pass")
	check(run_until(eye, func(): return float(sim.get_outcrop(id).get("drilled_kg", 0.0)) >= 0.99, 200.0), "Keep drilling runs a second pass")
	panel.outcrop_cancel_button.pressed.emit()
	var info: Dictionary = sim.get_outcrop(id)
	check(panel.state in ["idle", "complete"] and not info["drilling"] and is_equal_approx(info["drilled_kg"], 1.0) and is_equal_approx(info["bulk_stock_kg"], 1.0), "two passes put 1.0 kg of rock in storage; stop ends the third")
	check(is_equal_approx(info["extracted_kg"], 1.1) and info["remaining_kg"] <= 40.0 and info["cuts"] == 1, "drilling debits the same outcrop without changing the cut count")
	check(not eye.native_arm.drill_dust.emitting, "dust stops with the drill")
	var catalog: String = eye.terminal.module_text("Materials", eye.terminal.snapshot())
	if catalog.is_empty():
		const Catalog = preload("res://earned_eye/material_catalog.gd")
		catalog = Catalog.catalog_text(sim.get_research_knowledge(), "all", [{"source":id,"label":"Crash-site outcrop rock","stock_kg":info["bulk_stock_kg"],"drilled_kg":info["drilled_kg"],"remaining_kg":info["remaining_kg"]}], sim.get_fitted_drill_bit())
	check(catalog.contains("BULK ROCK") and catalog.contains("1.000 kg in storage") and catalog.contains("DRILL BIT"), "Materials lists drilled bulk rock and the bit")
	check(catalog.contains("Hard (drill-bit grade)") and catalog.contains("Category:"), "Materials categorizes lots from their tests")
	var drilled: String = eye.capture_opening_checkpoint()
	check(not drilled.is_empty(), "checkpoint after drilling")
	check(eye.restore_opening_checkpoint(drilled) and sim.get_fitted_drill_bit() == hard_lot and is_equal_approx(sim.get_outcrop(id)["bulk_stock_kg"], 1.0), "bit and bulk rock persist")

# Outcrop E: park beside it on the basin floor, drill it with the panel's own
# button and bake the rock there. The drive itself is covered by
# test_integrated_progression; here a saved position stands in for it.
func floor_checks(eye: Node) -> void:
	var sim = eye.sim
	var panel = eye.terminal.recovery
	var id: String = CrashSite.FLOOR["id"]
	var home: String = eye.capture_opening_checkpoint()
	check(not home.is_empty(), "checkpoint before the basin floor")
	# The wreck only drives with both arms folded, so fold them as a player would.
	for arm in 2:
		if sim.get_arm_state(arm)["deployed"]:
			if sim.get_arm_state(arm)["tool_attached"]:
				sim.detach_tool(arm)
			check(sim.toggle_arm(arm), "arm %d folds" % arm)
	check(run_until(eye, func(): return not sim.get_arm_state(0)["deployed"] and not sim.get_arm_state(1)["deployed"], 90.0), "arms fold for the drive")
	recharge(eye, 20000.0)
	var parked: Dictionary = JSON.parse_string(eye.capture_opening_checkpoint())
	var native: Dictionary = JSON.parse_string(parked["native"])
	var at := [5.2, 12.5, -2.75]
	for axis in 3:
		native["probes"][0]["probe"]["position_m"]["xyz"[axis]] = at[axis]
	var probe = ClassDB.instantiate("EverwardSim")
	check(probe.load_json(JSON.stringify(native)), "the native save accepts a wreck on the basin floor")
	parked["native"] = probe.save_json()
	if not check_ok(eye.restore_opening_checkpoint(JSON.stringify(parked)), "a checkpoint parked on the basin floor restores"):
		return
	eye.route_optical_power(true)
	panel.refresh()
	check(panel.work_outcrop()["id"] == id and panel.floor_in_reach() and panel.outcrop_blocker() == panel.NO_CUT_ON_FLOOR, "down here the panel works outcrop E: " + panel.outcrop_blocker())
	check(panel.drill_request_blocker() == "" and not panel.drill_button.disabled and panel.outcrop_status.text.contains("OUTCROP E"), "drilling E is offered: " + panel.drill_request_blocker())
	panel.keep_drilling.button_pressed = false
	panel.drill_button.pressed.emit()
	check(run_until(eye, func(): return float(sim.get_outcrop(id)["drilled_kg"]) >= 0.49 or panel.state == "blocked", 300.0) and panel.state != "blocked", "the arm finds its own way to E and drills it: " + panel.message)
	run_until(eye, func(): return panel.state in ["idle", "complete"], 20.0)
	check(is_equal_approx(float(sim.get_outcrop(id)["bulk_stock_kg"]), 0.5), "0.5 kg of outcrop E is in storage")
	hibernate_until(eye, 95000.0)
	panel.refresh()
	check(String(sim.get_bulk_degas(id)["blocker"]).is_empty(), "E's rock can be baked down here: " + String(sim.get_bulk_degas(id)["blocker"]))
	check(panel.bake_target()["outcrop"] == id, "the panel offers E's rock first down here")
	panel.bake_button.pressed.emit()
	check(bool(sim.get_bulk_degas(id)["baking"]) and run_until(eye, func(): return not bool(sim.get_bulk_degas(id)["baking"]), 600.0), "an assay bake of E runs")
	var gas: Dictionary = sim.get_bulk_degas(id)
	check(bool(gas["measured"]) and float(gas["gas_fraction"]) > 0.10, "the bake measures E's gas: %.3f" % float(gas["gas_fraction"]))
	check(SurveyEvidence.report(sim,panel.navigation_ids(),id).contains("%.2f%%" % (100.0 * float(gas["gas_fraction"]))) and SurveyEvidence.report(sim,panel.navigation_ids(),id).contains("Physical gas assay"),"field report labels the native measured gas fraction without claiming a specific assay method")
	const Plan = preload("res://earned_eye/engineering_plan.gd")
	var step: Dictionary = Plan.floor_step(eye.terminal.snapshot())
	check(step["state"] == Plan.DONE and String(step["note"]).contains("10.6% gas"), "the flight plan quotes it: " + String(step["note"]))
	var saved: String = eye.capture_opening_checkpoint()
	check(not saved.is_empty() and eye.restore_opening_checkpoint(saved) and bool(sim.get_bulk_degas(id)["measured"]), "outcrop E's progress is saved")
	crag_checks(eye, parked)
	check(eye.restore_opening_checkpoint(home) and eye.route_optical_power(true), "back to the crash site")
	panel.refresh()
	check(panel.work_outcrop()["id"] == CrashSite.OUTCROP["id"], "on the spine the panel works outcrop A again")

# Basin survey: a wreck parked far out turns its eye, finds crag G and drills it.
func crag_checks(eye: Node, parked: Dictionary) -> void:
	var sim = eye.sim
	var panel = eye.terminal.recovery
	var g: Dictionary = CrashSite.CRAGS[0]
	check(sim.get_outcrop(g["id"]).is_empty() and sim.get_basin_survey()["found"].is_empty(), "crags are unknown until surveyed")
	var native: Dictionary = JSON.parse_string(parked["native"])
	var at := [float(g["native"][0]) - 2.8, float(g["native"][1]) + 1.5, -2.75]
	for axis in 3:
		native["probes"][0]["probe"]["position_m"]["xyz"[axis]] = at[axis]
	var probe = ClassDB.instantiate("EverwardSim")
	check(probe.load_json(JSON.stringify(native)), "the basin floor is drivable far out")
	var far := parked.duplicate()
	far["native"] = probe.save_json()
	if not check_ok(eye.restore_opening_checkpoint(JSON.stringify(far)), "a checkpoint parked beside a crag restores"):
		return
	eye.route_optical_power(true)
	eye.terminal.menu.hide()
	eye._refresh()
	panel.refresh()
	check(panel.known_floor_rocks().size() == 1 and eye.markers.marks.size() == 1, "only outcrop E is known and marked out here")
	check(not panel.navigation.ids.has(g["id"]), "an unsurveyed crag cannot be selected as a waypoint")
	wait_for_light(eye)
	check(panel.survey_button.visible and not panel.survey_button.disabled, "the survey is offered: " + panel.survey_blocker())
	var before: float = sim.get_stored_energy_j()
	var facing: Vector3 = -eye.camera.global_transform.basis.z
	var key := InputEventKey.new()
	key.keycode = KEY_B
	key.pressed = true
	eye._unhandled_key_input(key)
	check(panel.survey_progress() == 0.0 and before - sim.get_stored_energy_j() >= 1199.0, "B starts a survey and prepays it: " + panel.message)
	check(run_until(eye, func(): return panel.survey_progress() >= 0.5 or panel.survey_progress() < 0.0, 30.0) and facing.dot(-eye.camera.global_transform.basis.z) < -0.3, "half way through, the eye looks behind the wreck")
	check(run_until(eye, func(): return panel.survey_progress() < 0.0, 30.0) and facing.dot(-eye.camera.global_transform.basis.z) > 0.999, "the eye comes back round")
	eye._refresh()
	check(panel.survey_result.contains("Crag G") and eye.status.text.contains("Crag G"), "the find is described on screen: " + panel.survey_result)
	check(panel.floor_rock()["id"] == g["id"] and eye.markers.marks.size() == 1 + sim.get_basin_survey()["found"].size() and eye.crash_site.collision_visuals[g["id"]].visible, "crag G is drawn and marked")
	check(panel.survey_status.text.contains("Crag G") and panel.survey_status.text.contains("It looks pale"), "Recovery lists it: " + panel.survey_status.text)
	# Select the surveyed target in the actual Recovery UI, then close the computer.
	eye.terminal.show_module("Recovery")
	eye.terminal.menu.show()
	panel.refresh()
	var index: int = panel.navigation.ids.find(g["id"])
	check(index > 0, "surveyed crag is offered in the waypoint picker")
	var native_before: String = sim.save_json()
	panel.navigation.picker.select(index)
	panel.navigation.picker.item_selected.emit(index)
	check(panel.navigation.selected_id == g["id"] and sim.save_json() == native_before, "waypoint selection is not a native order")
	check(panel.light_target()["id"] == g["id"] and panel.navigation_report.text.contains("FIELD RECORD") and panel.navigation_report.text.contains("pale") and panel.navigation_report.text.contains("not measured"), "selected surveyed rock has an evidence record and is the optical target")
	var read_energy: float = sim.get_stored_energy_j()
	check(not panel.read_light() and sim.get_stored_energy_j() == read_energy and sim.get_outcrop_job().is_empty(), "blocked selected optical target does not spend or start another reading")
	eye.terminal.menu.hide()
	eye._refresh()
	check(eye.hud.navigation.visible and eye.hud.navigation.text.contains("Crag G"), "waypoint stays readable in the optical HUD")
	check(eye.markers.marks.any(func(m): return m.get("selected",false) and m["name"] == "G"), "selected mark is highlighted")
	var waypoint_save: String = eye.capture_opening_checkpoint()
	check(not waypoint_save.is_empty() and eye.restore_opening_checkpoint(waypoint_save) and panel.navigation.selected_id == g["id"], "waypoint survives a checkpoint")
	var invalid_waypoint: Dictionary = JSON.parse_string(waypoint_save)
	invalid_waypoint["basin_waypoint"] = "crash-crag-x"
	check(not eye.restore_opening_checkpoint(JSON.stringify(invalid_waypoint)) and panel.navigation.selected_id == g["id"], "forged unknown waypoint refuses before changing selection")
	invalid_waypoint["basin_waypoint"] = "crash-crag-u"
	check(sim.get_outcrop("crash-crag-u").is_empty() and not eye.restore_opening_checkpoint(JSON.stringify(invalid_waypoint)), "authored but undiscovered destination cannot be restored")
	var legacy_waypoint: Dictionary = JSON.parse_string(waypoint_save)
	legacy_waypoint.erase("basin_waypoint")
	check(eye.restore_opening_checkpoint(JSON.stringify(legacy_waypoint)) and panel.navigation.selected_id.is_empty(), "legacy checkpoint clears a previous waypoint")
	check(eye.restore_opening_checkpoint(waypoint_save), "restore selected waypoint for optical loss check")
	eye.terminal.menu.hide()
	eye.route_optical_power(false)
	eye._refresh()
	panel.refresh()
	check(not eye.hud.navigation.visible and panel.navigation.selected_id == g["id"] and panel.navigation.picker.disabled, "power loss hides but retains waypoint")
	eye.terminal.menu.show()
	panel.refresh()
	check(not panel.navigation_report.visible and panel.navigation_report.text.is_empty(), "no optical field record while feed is unavailable")
	check(eye.route_optical_power(true), "optical feed restored")
	eye.terminal.menu.hide()
	eye._refresh()
	check(eye.hud.navigation.visible and panel.navigation.selected_id == g["id"], "power restoration resumes waypoint guidance")
	eye.terminal.menu.show()
	panel.refresh()
	check(panel.navigation_report.visible and panel.navigation_report.text.contains("Crag G".to_upper()), "field record resumes for the selected waypoint")
	eye.terminal.menu.hide()
	eye._refresh()
	panel.refresh()
	check(panel.light_button.visible and panel.light_button.disabled and panel.light_blocker().contains("colour filter"), "reading its light needs a filter: " + panel.light_blocker())
	check(panel.floor_in_reach() and panel.drill_request_blocker() == "", "crag G can be drilled from here: " + panel.drill_request_blocker())
	recharge(eye, 20000.0)
	panel.keep_drilling.button_pressed = false
	panel.drill_button.pressed.emit()
	check(run_until(eye, func(): return float(sim.get_outcrop(g["id"])["drilled_kg"]) >= 0.49 or panel.state == "blocked", 300.0) and panel.state != "blocked", "the arm drills crag G: " + panel.message)
	run_until(eye, func(): return panel.state in ["idle", "complete"], 20.0)
	check(eye.terminal.snapshot()["bulk_rock"].any(func(r): return r["source"] == g["id"] and r["label"] == "Crag G rock"), "Materials lists crag G rock")
	var saved: String = eye.capture_opening_checkpoint()
	check(not saved.is_empty() and eye.restore_opening_checkpoint(saved) and not sim.get_outcrop(g["id"]).is_empty(), "a surveyed crag is saved")
	var moved: Dictionary = JSON.parse_string(saved)
	moved["native"] = String(moved["native"]).replace("crash-crag-g", "crash-crag-x")
	check(not eye.restore_opening_checkpoint(JSON.stringify(moved)), "a save with an unknown crag is refused")

# Hibernate (CPU off) and wait in bounded native steps, as the native smoke does.
## Sleeps through the night when it is too dark for the eye to survey.
func wait_for_light(eye: Node) -> void:
	var guard := 0
	while eye.terminal.recovery.survey_blocker().begins_with("Too dark") and guard < 200:
		hibernate_until(eye, minf(eye.sim.get_energy_capacity_j(), eye.sim.get_stored_energy_j() + 2000.0))
		eye.sim.advance_ticks(10000000)
		guard += 1
	eye.terminal.recovery.refresh()

func hibernate_until(eye: Node, joules: float) -> void:
	var sim = eye.sim
	var allocations = sim.get_power_allocations()
	eye.route_optical_power(false)
	sim.allocate_power(0, 0.0)
	var guard := 0
	while sim.get_stored_energy_j() < joules and guard < 4000 and sim.advance_ticks(10000000):
		guard += 1
	for i in allocations.size():
		sim.allocate_power(i, float(allocations[i]))
	eye.route_optical_power(true)

func check_ok(ok: bool, label: String) -> bool:
	check(ok, label)
	return ok

# Flight Recovery Mk I slice 5A: bake drilled rock for propellant from the
# Recovery panel, then put the campaign back exactly as it was.
func bake_checks(eye: Node) -> void:
	var sim = eye.sim
	var panel = eye.terminal.recovery
	var id: String = CrashSite.OUTCROP["id"]
	var before: String = eye.capture_opening_checkpoint()
	check(not before.is_empty(), "checkpoint before baking")
	panel.refresh()
	# Slice 5E: unmeasured rock offers an assay bake; an unattended run waits for a measurement.
	check(panel.bake_button.visible and panel.bake_button.text.begins_with("Assay bake") and panel.bake_status.text.contains("assay bake") and panel.bake_button.tooltip_text != "Outgas-test a sample cut from this outcrop first", "unmeasured rock offers an assay bake: " + panel.bake_button.text + " / " + panel.bake_button.tooltip_text)
	check(not panel.run_short_button.visible and String(sim.get_propellant_run_blocker(id, 0.01)) == "Bake one batch by hand first: it measures this outcrop's gas", "a propellant run waits for a measurement: " + String(sim.get_propellant_run_blocker(id, 0.01)))
	check(sim.run_research_question(id + "-cut-01", "outgas_test")["accepted"], "outgas-test the cut outcrop sample")
	# A whole batch must be covered before it starts; charge through any night.
	hibernate_until(eye, 95000.0)
	panel.refresh()
	var b: Dictionary = sim.get_bulk_degas(id)
	check(String(b["blocker"]).is_empty() and not panel.bake_button.disabled, "bake offered once charged: %s (%.1f of %.1f kJ)" % [String(b["blocker"]), sim.get_stored_energy_j() / 1000.0, sim.get_energy_capacity_j() / 1000.0])
	check(panel.bake_status.text.contains("5.2% gas") and panel.bake_status.text.contains("1.00 kg of it in probe storage") and panel.bake_status.text.contains("13.0 g of gas"), "bake status states the measured yield: " + panel.bake_status.text)
	panel.bake_button.pressed.emit()
	check(bool(sim.get_bulk_degas(id)["baking"]) and panel.bake_stop_button.visible and panel.bake_status.text.contains("Baking:"), "the bake runs: " + panel.message)
	# Sleeping would cool the rock and lose the heat already spent (Codex review of PR 739).
	var at: int = sim.get_tick()
	eye.terminal.power_screen.sleep_to_target()
	check(sim.get_tick() == at and bool(sim.get_bulk_degas(id)["baking"]) and eye.terminal.power_screen.note.text.contains("baking"), "a bake is not slept through: " + eye.terminal.power_screen.note.text)
	check(run_until(eye, func(): return not bool(sim.get_bulk_degas(id)["baking"]), 600.0), "the bake finishes")
	b = sim.get_bulk_degas(id)
	check(int(b["batches"]) == 1 and is_equal_approx(float(b["rock_in_storage_kg"]), 0.75) and is_equal_approx(float(b["gas_made_kg"]), 0.013) and String(b["last_result"]).begins_with("Baked"), "one batch: 0.25 kg of rock gave 13.0 g of gas: " + String(b["last_result"]))
	panel.refresh()
	check(panel.bake_status.text.contains("Baked so far: 1 batch,") and not panel.bake_stop_button.visible, "bake status counts the batch: " + panel.bake_status.text)
	var baked: String = eye.capture_opening_checkpoint()
	check(not baked.is_empty() and eye.restore_opening_checkpoint(baked) and int(sim.get_bulk_degas(id)["batches"]) == 1, "the baked batch persists")
	# Slice 5D: the unattended propellant run, through the panel and the native gates.
	var run: Dictionary = sim.get_propellant_run()
	var tank0 := float(run["tank_kg"])
	check(not bool(run["active"]) and tank0 >= 0.013 - 1e-9 and is_equal_approx(tank0, float(sim.get_flight_readiness()["propellant_kg"])), "run binding reports the tank")
	check(sim.get_propellant_run_blocker(id, tank0) == "The tank already holds that much gas" and sim.get_propellant_run_blocker(id, -1.0) == "Choose how much gas to bank", "run refuses a target it already meets")
	check(panel.run_short_button.visible and panel.run_short_button.text.begins_with("Propellant run: bank gas for"), "the run controls show once the outcrop is measured: " + panel.run_short_button.text)
	var far := String(sim.get_propellant_run_blocker(id, tank0 + 1000.0))
	check(far.begins_with("Only "), "a target beyond the stored rock is refused with what is reachable: " + far)
	check(sim.start_propellant_run(id, tank0 + 0.013) and bool(sim.get_propellant_run()["active"]), "a one-batch run starts: " + String(sim.get_propellant_run_blocker(id, tank0 + 0.013)))
	panel.refresh()
	check(panel.run_wait_button.visible and panel.run_stop_button.visible and not panel.run_short_button.visible and panel.bake_status.text.contains("PROPELLANT RUN:"), "the active run shows fast-forward, stop and progress: " + panel.bake_status.text)
	var wall := Time.get_ticks_msec()
	panel.run_wait_button.pressed.emit()
	wall = Time.get_ticks_msec() - wall
	run = sim.get_propellant_run()
	check(not bool(run["active"]) and String(run["last_result"]).begins_with("Propellant run complete.") and float(run["tank_kg"]) >= tank0 + 0.013 - 1e-9, "fast-forward finishes the run: " + panel.message)
	check(int(sim.get_bulk_degas(id)["batches"]) == 2, "the run baked one more batch")
	var banked: String = eye.capture_opening_checkpoint()
	check(not banked.is_empty() and eye.restore_opening_checkpoint(banked) and int(sim.get_bulk_degas(id)["batches"]) == 2, "run gas persists in a real save")
	print("PROPELLANT_RUN_GODOT tank_kg=%.3f wall_ms=%d" % [float(sim.get_propellant_run()["tank_kg"]), wall])
	# Slice 5B: the hop is native and refuses honestly before a thruster is installed.
	var fr: Dictionary = sim.get_flight_readiness()
	check(not bool(fr["can_fly"]) and int(fr["hops_flown"]) == 0 and is_equal_approx(float(fr["min_hop_m"]), 0.10) and is_equal_approx(float(fr["max_hop_m"]), 4.9), "flight readiness reports hop limits and no flights: " + String(fr["blocker"]))
	check(sim.get_hop_blocker(1, 1.0) == "Install the thruster first" and sim.get_hop_to_blocker(float(sim.get_position()[0]) + 1.0) == "Install the thruster first", "hop refused without a thruster: " + sim.get_hop_blocker(1, 1.0))
	check(not sim.start_hop(1, 1.0) and not sim.start_hop_to(float(sim.get_position()[0]) - 1.0) and not bool(sim.get_hop()["in_flight"]) and int(sim.get_hop()["flights"]) == 0, "a refused hop never takes off")
	# Slice 5C: the flight core is native; cutting waits on measured gravity and the port arm's tool.
	var fc: Dictionary = sim.get_flight_core()
	check(is_equal_approx(float(fc["mass_kg"]), 2500.0) and is_equal_approx(float(fc["core_mass_kg"]), 1500.0) and (fc["sections"] as Array).size() == 3 and int(fc["stripped_count"]) == 0 and String(fc["cutting"]).is_empty(), "flight core binding reports the 2.5 t wreck and three sections")
	var fsum := 0.0
	for e in fc["sections"]:
		fsum += float(e["mass_kg"])
		check(e.has("id") and e.has("name") and e.has("energy_j") and e.has("seconds") and e.has("reserve_j") and not bool(e["stripped"]) and is_equal_approx(float(e["seconds"]), float(e["energy_j"]) / float(fc["power_w"])), "section %s has its cost and status" % String(e.get("id", "")))
	check(is_equal_approx(fsum, 1000.0), "the three sections weigh 1000 kg")
	check(sim.get_strip_blocker("hull") == "Unknown wreck section" and not sim.start_strip("hull") and not sim.stop_strip(), "unknown section and idle stop are refused")
	if not bool(sim.get_flight_readiness()["gravity_measured"]):
		check(sim.get_strip_blocker("main-engine").begins_with("Measure local gravity first") and not sim.start_strip("main-engine"), "a cut waits on the drop test: " + sim.get_strip_blocker("main-engine"))
		panel.refresh()
		check(not panel.strip_buttons["main-engine"].visible and panel.strip_status.text.is_empty(), "the flight core controls stay hidden before gravity is measured")
	else:
		check(not sim.get_strip_blocker("main-engine").is_empty() or sim.start_strip("main-engine"), "a cut is native-gated: " + sim.get_strip_blocker("main-engine"))
		sim.stop_strip()
	check(is_equal_approx(float(sim.get_flight_core()["mass_kg"]), 2500.0), "no cut changed the wreck's mass")
	# On a low battery the card asks for sleep, but not while that would ruin a bake: the button refuses then,
	# and the card would repeat itself for ever.
	var need := float(sim.get_bulk_degas(id)["reserve_j"])
	var stored := RegEx.create_from_string("\"stored_energy_j\":\\s*[-0-9.e+]+")
	check(sim.load_json(stored.sub(sim.save_json(), "\"stored_energy_j\":%.1f" % (need + 500.0))) and sim.start_bulk_degas(id), "a bake begins with just enough: " + String(sim.get_bulk_degas(id)["blocker"]))
	check(run_until(eye, func(): return eye.survival_energy()["critical"] and eye.survival_energy()["net_w"] < 0.0, 600.0) and bool(sim.get_bulk_degas(id)["baking"]), "the battery runs low with the rock still baking")
	var low: Dictionary = eye.terminal.guidance_state()
	check(low["module"] == "view" and "baking" in low["text"], "the card says to wait for the rock: " + String(low["text"]))
	sim.stop_bulk_degas()
	check(eye.restore_opening_checkpoint(before) and int(sim.get_bulk_degas(id)["batches"]) == 0, "restore the campaign before baking")
	eye.route_optical_power(true)
	panel.refresh()

func recharge(eye: Node, joules: float) -> void:
	eye.route_optical_power(false)
	var guard := 0
	while eye.sim.get_stored_energy_j() < joules and guard < 20000:
		eye.step(0.5)
		guard += 1
	eye.sim.allocate_power(2, 25.0)
	eye.route_optical_power(true)

# Mine slice 3: drill enough rock, build the cache, store and take rock.
func cache_checks(eye: Node) -> void:
	var sim = eye.sim
	var panel = eye.terminal.recovery
	var id: String = CrashSite.OUTCROP["id"]
	var cache_id: String = CrashSite.CACHE["id"]
	panel.keep_drilling.button_pressed = false
	panel.refresh()
	check(sim.get_cache(cache_id).is_empty() and panel.cache_build_button.visible and panel.cache_build_button.disabled and panel.cache_request_blocker("build").contains("5.0 kg"), "cache needs 5 kg of drilled rock")
	var passes := 0
	while float(sim.get_outcrop(id)["bulk_stock_kg"]) < 6.0 - 1e-6 and passes < 14:
		passes += 1
		recharge(eye, 7000.0)
		panel.refresh()
		panel.drill_button.pressed.emit()
		run_until(eye, func(): return bool(sim.get_outcrop(id).get("drilling", false)), 120.0)
		run_until(eye, func(): return not bool(sim.get_outcrop(id).get("drilling", false)) and panel.state != "cutting", 120.0)
	check(is_equal_approx(float(sim.get_outcrop(id)["bulk_stock_kg"]), 6.0), "drilled 6.0 kg in %d more passes" % passes)
	recharge(eye, 9000.0)
	panel.refresh()
	check(not panel.cache_build_button.disabled and panel.cache_request_blocker("build") == "", "cache build offered: " + panel.cache_request_blocker("build"))
	panel.cache_build_button.pressed.emit()
	check(run_until(eye, func(): return sim.get_outcrop_job().get("kind", "") == "build", 120.0), "arm takes the tool to the cache site and builds")
	check(sim.save_json().is_empty(), "no save while building")
	eye.step(2.0)
	var work: Dictionary = eye.site_guide.work
	check(work.get("title", "") == "Building the storage cache" and work["site"] == cache_id and work["share"] > 0.0 and work["share"] < 1.0 and work["left_s"] > 0.0, "the picture says what is being built and how far it is: %s" % work)
	check(run_until(eye, func(): return not sim.get_cache(cache_id).is_empty() and panel.state != "cutting", 120.0), "cache built: " + panel.message)
	var cache: Dictionary = sim.get_cache(cache_id)
	check(cache.get("stored_kg") == 0.0 and is_equal_approx(float(sim.get_outcrop(id)["bulk_stock_kg"]), 1.0), "building used 5.0 kg of rock")
	check(eye.crash_site.cache_visual.visible and not eye.crash_site.cache_fill.visible, "the empty cache is drawn")
	panel.refresh()
	check(not panel.cache_build_button.visible and panel.cache_store_button.visible and not panel.cache_store_button.disabled, "store offered once built")
	recharge(eye, 3000.0)
	panel.cache_store_button.pressed.emit()
	check(run_until(eye, func(): return float(sim.get_cache(cache_id)["stored_kg"]) >= 1.0 - 1e-9 and panel.state != "cutting", 200.0), "store moves all the drilled rock: " + panel.message)
	check(float(sim.get_outcrop(id)["bulk_stock_kg"]) < 1e-9 and eye.crash_site.cache_fill.visible, "rock left probe storage and fills the cache")
	var catalog: String = eye.terminal.module_text("Materials", eye.terminal.snapshot())
	check(catalog.contains("1.000 kg in the cache"), "Materials shows rock in the cache")
	const Machine = preload("res://earned_eye/machine_sounds.gd")
	var stored: String = eye.capture_opening_checkpoint()
	check(not stored.is_empty() and eye.checkpoint_world_matches(sim), "checkpoint with a filled cache")
	recharge(eye, 3000.0)
	panel.refresh()
	panel.cache_take_button.pressed.emit()
	check(run_until(eye, func(): return sim.get_outcrop_job().get("kind", "") == "take", 120.0) and Machine.observe(sim)["process"] == "work", "taking rock runs as arm work")
	check(run_until(eye, func(): return sim.get_outcrop_job().is_empty() and panel.state != "cutting", 60.0) and is_equal_approx(float(sim.get_outcrop(id)["bulk_stock_kg"]), 1.0), "take moves the rock back to probe storage")
	check(eye.restore_opening_checkpoint(stored) and is_equal_approx(float(sim.get_cache(cache_id)["stored_kg"]), 1.0) and eye.crash_site.cache_visual.visible, "cache and its rock persist")
	# Forged cache contents are refused by native load validation.
	var forged: Dictionary = JSON.parse_string(stored)
	var native: Dictionary = JSON.parse_string(forged["native"])
	native["probes"][0]["opening_structures"][0]["stored_material_kg"]["bulk:" + id] = 25.0
	var probe = ClassDB.instantiate("EverwardSim")
	check(not probe.load_json(JSON.stringify(native)), "cache rock beyond what was drilled is rejected")

# Mine slice 4: build the research station from cache rock, prepare a test
# portion, acquire it from the bench and test it like any banked lot.
func station_checks(eye: Node) -> void:
	var sim = eye.sim
	var panel = eye.terminal.recovery
	var id: String = CrashSite.OUTCROP["id"]
	var cache_id: String = CrashSite.CACHE["id"]
	var station_id: String = CrashSite.STATION["id"]
	check(eye.route_optical_power(true), "optics on for the station")
	panel.keep_drilling.button_pressed = false
	panel.refresh()
	eye.terminal.menu.hide()
	eye.terminal.refresh_guidance()
	eye.set_work_view(true)
	var marked: Array = eye.markers.places.map(func(m): return m["name"])
	check("STORAGE CACHE" in marked and "RESEARCH STATION GOES HERE" in marked and not "FABRICATOR GOES HERE" in marked, "the picture names the cache and the place of the next building: %s" % [marked])
	check(eye.terminal.map_screen.collect().any(func(s): return s["kind"] == "planned" and s["name"] == "Research station goes here"), "the map has that place too")
	eye.terminal.menu.show()
	check(sim.get_station(station_id).is_empty() and panel.station_build_button.visible and panel.station_build_button.disabled and panel.station_request_blocker("station").contains("8.0 kg"), "station needs 8 kg of cache rock: " + panel.station_request_blocker("station"))
	var passes := 0
	while float(sim.get_cache(cache_id)["stored_kg"]) + float(sim.get_outcrop(id)["bulk_stock_kg"]) < 9.0 - 1e-6 and passes < 20:
		passes += 1
		recharge(eye, 7000.0)
		panel.refresh()
		panel.drill_button.pressed.emit()
		run_until(eye, func(): return bool(sim.get_outcrop(id).get("drilling", false)), 120.0)
		run_until(eye, func(): return not bool(sim.get_outcrop(id).get("drilling", false)) and panel.state != "cutting", 120.0)
	recharge(eye, 6000.0)
	panel.refresh()
	panel.cache_store_button.pressed.emit()
	check(run_until(eye, func(): return float(sim.get_outcrop(id)["bulk_stock_kg"]) < 1e-9 and panel.state != "cutting", 400.0), "stored the new rock: " + panel.message)
	check(is_equal_approx(float(sim.get_cache(cache_id)["stored_kg"]), 9.0), "the cache holds 9.0 kg after %d passes" % passes)
	recharge(eye, 12000.0)
	panel.refresh()
	check(not panel.station_build_button.disabled and panel.station_request_blocker("station") == "", "station build offered: " + panel.station_request_blocker("station"))
	panel.station_build_button.pressed.emit()
	check(run_until(eye, func(): return sim.get_outcrop_job().get("kind", "") == "station", 120.0), "arm takes the tool to the station site and builds: " + panel.message)
	check(sim.save_json().is_empty(), "no save while building the station")
	const Machine = preload("res://earned_eye/machine_sounds.gd")
	check(Machine.observe(sim)["process"] == "work", "station building runs as arm work")
	check(run_until(eye, func(): return not sim.get_station(station_id).is_empty() and panel.state != "cutting", 150.0), "station built: " + panel.message)
	var station: Dictionary = sim.get_station(station_id)
	check(is_equal_approx(float(station["cache_rock_kg"]), 1.0) and station["portions"] == 0 and station["source_outcrop"] == id, "building used 8.0 kg of cache rock")
	check(eye.crash_site.station_visual.visible, "the station is drawn")
	panel.refresh()
	check(not panel.station_build_button.visible and panel.portion_button.visible and not panel.portion_button.disabled, "portion offered once built: " + panel.station_request_blocker("portion"))
	check(panel.station_status.text.contains("0 test portions"), "station status: " + panel.station_status.text)
	recharge(eye, 3000.0)
	panel.refresh()
	panel.bank_portion.button_pressed = false  # these checks inspect the loose portion on the bench
	panel.portion_button.pressed.emit()
	check(run_until(eye, func(): return sim.get_outcrop_job().get("kind", "") == "portion", 120.0), "portion preparation runs")
	check(run_until(eye, func(): return sim.get_outcrop_job().is_empty() and panel.state != "cutting", 60.0), "portion prepared: " + panel.message)
	station = sim.get_station(station_id)
	var portion: String = id + ":portion-01"
	check(station["portions"] == 1 and station["loose_portion"] == portion and is_equal_approx(float(station["cache_rock_kg"]), 0.9), "one 0.100 kg portion from cache rock")
	var center: PackedFloat64Array = sim.get_body_center(portion)
	check(center.size() == 3 and is_equal_approx(center[2], CrashSite.STATION["bench"][2]), "portion rests on the bench")
	check(panel.target() == portion and eye.specimen_markers.has(portion) and eye.specimen_markers[portion].visible, "portion is selected and drawn")
	panel.refresh()
	check(panel.portion_button.disabled and panel.station_request_blocker("portion").contains("bench"), "one loose portion at a time")
	var loose: String = eye.capture_opening_checkpoint()
	check(not loose.is_empty() and eye.checkpoint_world_matches(sim), "checkpoint with a loose portion")
	check(panel.acquisition_allowed(), "portion can be acquired")
	var dynamic_portion: Dictionary=eye.terminal.next_goal_source(panel.SOURCES.size())
	check(dynamic_portion.get("index",-1)==panel.selected and dynamic_portion.get("local",false), "goal guidance recognizes prepared portion beyond original eleven")
	panel.action.pressed.emit()
	check(run_until(eye, func(): return panel.state in ["complete", "blocked"], 300.0) and panel.state == "complete", "gripper route banks the portion: " + panel.message)
	var lot: String = id + "-portion-01"
	check(sim.get_research_samples().has(lot) and sim.get_body_center(portion).is_empty(), "portion banked for Research")
	# Same material as the outcrop: inspect and crush agree with cut sample 01.
	check(sim.stage_campaign_optics(lot) and sim.run_research_question(lot, "inspect")["accepted"], "inspect the portion")
	check(sim.attach_tool(0) and sim.seat_campaign_crusher(lot) and sim.set_campaign_crusher_load(1) and sim.run_research_question(lot, "crush")["accepted"], "crush the portion")
	sim.release_campaign_crusher()
	var knowledge: Array = sim.get_research_knowledge()
	var portion_record: Dictionary = {}
	for r in knowledge:
		if r.get("lot") == lot:
			portion_record = r
	check(portion_record.get("source_body_id") == portion, "portion has a physical intake receipt")
	var catalog: String = eye.terminal.module_text("Materials", eye.terminal.snapshot())
	check(catalog.contains(lot) and catalog.contains("test portions"), "Materials lists the portion with the outcrop rock")
	var banked: String = eye.capture_opening_checkpoint()
	check(not banked.is_empty() and eye.checkpoint_world_matches(sim), "checkpoint after banking the portion")
	check(eye.restore_opening_checkpoint(loose) and sim.get_station(station_id)["loose_portion"] == portion and eye.crash_site.station_visual.visible, "station and loose portion persist")
	check(eye.restore_opening_checkpoint(banked) and sim.get_research_samples().has(lot), "banked portion persists")
	# A station without its cache, or a forged portion, is refused.
	var forged: Dictionary = JSON.parse_string(banked)
	var native: Dictionary = JSON.parse_string(forged["native"])
	var structures: Array = []
	for st in native["probes"][0]["opening_structures"]:
		if st["kind"] != "cache":
			structures.append(st)
	native["probes"][0]["opening_structures"] = structures
	var probe = ClassDB.instantiate("EverwardSim")
	check(not probe.load_json(JSON.stringify(native)), "a station without a cache is rejected")
	native = JSON.parse_string(forged["native"])
	for r in native["probes"][0]["specimen_provenance"]:
		if r["lot_id"] == lot:
			r["collected_mass_kg"] = 0.5
	probe = ClassDB.instantiate("EverwardSim")
	check(not probe.load_json(JSON.stringify(native)), "a forged portion mass is rejected")

# Mine slice 5: assemble the mining bot at the station from cache rock and the
# probe's drill bit, let it charge, drill and haul, then stop it.
func bot_checks(eye: Node) -> void:
	var sim = eye.sim
	var panel = eye.terminal.recovery
	var id: String = CrashSite.OUTCROP["id"]
	var cache_id: String = CrashSite.CACHE["id"]
	var bot_id: String = CrashSite.BOT["id"]
	check(eye.route_optical_power(true), "optics on for the bot")
	panel.refresh()
	check(sim.get_bot(bot_id).is_empty() and panel.bot_build_button.visible and panel.bot_build_button.disabled and panel.station_request_blocker("bot").contains("4.0 kg"), "bot needs 4 kg of cache rock: " + panel.station_request_blocker("bot"))
	var passes := 0
	while float(sim.get_cache(cache_id)["stored_kg"]) + float(sim.get_outcrop(id)["bulk_stock_kg"]) < 4.5 - 1e-6 and passes < 12:
		passes += 1
		recharge(eye, 7000.0)
		panel.refresh()
		panel.drill_button.pressed.emit()
		run_until(eye, func(): return bool(sim.get_outcrop(id).get("drilling", false)), 120.0)
		run_until(eye, func(): return not bool(sim.get_outcrop(id).get("drilling", false)) and panel.state != "cutting", 120.0)
	recharge(eye, 6000.0)
	panel.refresh()
	panel.cache_store_button.pressed.emit()
	run_until(eye, func(): return float(sim.get_outcrop(id)["bulk_stock_kg"]) < 1e-9 and panel.state != "cutting", 400.0)
	recharge(eye, 30000.0)
	panel.refresh()
	var bit: String = sim.get_fitted_drill_bit()
	check(not bit.is_empty() and not panel.bot_build_button.disabled, "bot build offered: " + panel.station_request_blocker("bot"))
	var cache_before: float = float(sim.get_cache(cache_id)["stored_kg"])
	panel.bot_build_button.pressed.emit()
	check(run_until(eye, func(): return sim.get_outcrop_job().get("kind", "") == "bot", 120.0), "arm assembles the bot at the station: " + panel.message)
	check(run_until(eye, func(): return not sim.get_bot(bot_id).is_empty() and panel.state != "cutting", 200.0), "bot assembled: " + panel.message)
	var bot: Dictionary = sim.get_bot(bot_id)
	check(bot["state"] == "docked" and bot["drill_bit_lot"] == bit and sim.get_fitted_drill_bit() == "", "the bot took the probe's drill bit")
	check(is_equal_approx(float(sim.get_cache(cache_id)["stored_kg"]), cache_before - 4.0), "assembly used 4.0 kg of cache rock")
	check(eye.crash_site.bot_visual.visible, "the bot is drawn at its dock")
	panel.refresh()
	check(panel.bot_work_button.visible and panel.bot_work_button.text == "Start mining bot" and panel.bot_status.text.contains("at its dock"), "bot controls: " + panel.bot_status.text)
	check(panel.drill_request_blocker().contains("drill bit"), "the probe needs a new bit to drill again")
	var docked: String = eye.capture_opening_checkpoint()
	check(not docked.is_empty() and eye.checkpoint_world_matches(sim), "checkpoint with a docked bot")
	# Work: it charges from the probe, then drills and hauls with the arm stowed or busy.
	var extracted_before: float = float(sim.get_outcrop(id)["extracted_kg"])
	var cache_mid: float = float(sim.get_cache(cache_id)["stored_kg"])
	recharge(eye, 60000.0)
	panel.refresh()
	panel.bot_work_button.pressed.emit()
	check(bool(sim.get_bot(bot_id)["working"]) and panel.bot_work_button.text == "Stop mining bot", "bot started")
	check(eye.machines_working(), "a bot at work is watched in real time on its own screens")
	# The probe rests with optics off so its solar surplus can charge the bot.
	eye.route_optical_power(false)
	check(run_until(eye, func(): return sim.get_bot(bot_id)["state"] == "to_outcrop", 900.0), "bot charges and sets off: " + String(sim.get_bot(bot_id)["status"]))
	check(float(sim.get_bot(bot_id)["battery_j"]) >= 3900.0 and sim.get_stored_energy_j() >= 20000.0, "charging came from the probe and kept its reserve")
	var start_pos: PackedFloat64Array = sim.get_bot(bot_id)["position"]
	check(run_until(eye, func(): return sim.get_bot(bot_id)["state"] == "drilling", 200.0), "bot drives to the outcrop and drills")
	var moved: PackedFloat64Array = sim.get_bot(bot_id)["position"]
	check(absf(moved[0] - start_pos[0]) > 0.5, "the bot moved along its route: %s -> %s" % [start_pos, moved])
	var working: String = eye.capture_opening_checkpoint()
	check(not working.is_empty() and eye.checkpoint_world_matches(sim), "checkpoint while the bot drills")
	check(run_until(eye, func(): return float(sim.get_cache(cache_id)["stored_kg"]) >= cache_mid + 1.0 - 1e-6, 900.0), "bot hauled 1.0 kg into the cache: " + String(sim.get_bot(bot_id)["status"]))
	check(is_equal_approx(float(sim.get_outcrop(id)["extracted_kg"]), extracted_before + 1.0), "the rock came out of the outcrop")
	eye.route_optical_power(true)
	panel.refresh()
	panel.bot_work_button.pressed.emit()
	check(run_until(eye, func(): return sim.get_bot(bot_id)["state"] == "docked", 300.0) and not bool(sim.get_bot(bot_id)["working"]), "stopped bot parks at its dock")
	check(eye.crash_site.bot_visual.visible and eye.crash_site.bot_visual.global_position.distance_to(CrashSite.point([2.86,-2.93,-3.65])) < 0.3, "the parked bot is drawn at its dock")
	check(eye.restore_opening_checkpoint(working) and sim.get_bot(bot_id)["state"] == "drilling" and bool(sim.get_bot(bot_id)["working"]), "a working bot persists mid-pass")
	# Forged bot state is refused.
	var forged: Dictionary = JSON.parse_string(working)
	var native: Dictionary = JSON.parse_string(forged["native"])
	native["probes"][0]["worker_bots"][0]["battery_j"] = 50000.0
	var probe = ClassDB.instantiate("EverwardSim")
	check(not probe.load_json(JSON.stringify(native)), "a bot battery beyond capacity is rejected")
	native = JSON.parse_string(forged["native"])
	native["probes"][0]["worker_bots"][0]["cargo_kg"] = 1.0
	native["probes"][0]["worker_bots"][0]["outcrop_id"] = "nowhere"
	probe = ClassDB.instantiate("EverwardSim")
	check(not probe.load_json(JSON.stringify(native)), "a bot without its outcrop is rejected")

# Mine slice 6: build the survey bot, send it, find outcrop B and test it.
func scout_checks(eye: Node) -> void:
	var sim = eye.sim
	var panel = eye.terminal.recovery
	var cache_id: String = CrashSite.CACHE["id"]
	var bot_id: String = CrashSite.BOT["id"]
	var scout_id: String = CrashSite.SCOUT["id"]
	var site: Dictionary = CrashSite.SCOUT["site"]
	check(eye.route_optical_power(true), "optics on for the survey bot")
	panel.refresh()
	check(sim.get_bot(scout_id).is_empty() and sim.get_outcrop(site["id"]).is_empty() and not eye.crash_site.outcrop_b_visual.visible, "outcrop B is unknown before the survey")
	check(panel.scout_build_button.visible, "survey bot build offered at the station")
	# Let the mining bot refill the cache, then park it.
	eye.route_optical_power(false)
	if not bool(sim.get_bot(bot_id)["working"]):
		sim.set_bot_working(bot_id, true)
	check(run_until(eye, func(): return float(sim.get_cache(cache_id)["stored_kg"]) >= 3.2, 4000.0), "the mining bot refills the cache: %.2f kg" % float(sim.get_cache(cache_id)["stored_kg"]))
	sim.set_bot_working(bot_id, false)
	check(run_until(eye, func(): return sim.get_bot(bot_id)["state"] == "docked", 400.0), "mining bot parks")
	recharge(eye, 40000.0)
	panel.refresh()
	check(not panel.scout_build_button.disabled, "survey bot can be built: " + panel.station_request_blocker("scout"))
	var cache_before: float = float(sim.get_cache(cache_id)["stored_kg"])
	panel.scout_build_button.pressed.emit()
	check(run_until(eye, func(): return sim.get_outcrop_job().get("kind", "") == "bot", 120.0), "arm assembles the survey bot at the station: " + panel.message)
	check(run_until(eye, func(): return not sim.get_bot(scout_id).is_empty() and panel.state != "cutting", 200.0), "survey bot assembled: " + panel.message)
	var scout: Dictionary = sim.get_bot(scout_id)
	check(scout["kind"] == "surveyor" and scout["state"] == "docked" and String(scout["drill_bit_lot"]).is_empty() and not bool(scout["site_found"]), "the survey bot carries no drill bit")
	check(is_equal_approx(float(sim.get_cache(cache_id)["stored_kg"]), cache_before - 3.0), "assembly used 3.0 kg of cache rock")
	check(eye.crash_site.scout_visual.visible and not sim.get_bot(bot_id).is_empty(), "both bots exist; the survey bot is drawn")
	panel.refresh()
	check(panel.scout_send_button.visible and panel.scout_send_button.text == "Send survey bot" and panel.scout_status.text.contains("at its dock"), "survey controls: " + panel.scout_status.text)
	var docked: String = eye.capture_opening_checkpoint()
	check(not docked.is_empty() and eye.checkpoint_world_matches(sim), "checkpoint with a docked survey bot")
	# Send it. The probe rests with optics off so it can charge the bot.
	recharge(eye, 40000.0)
	panel.refresh()
	panel.scout_send_button.pressed.emit()
	check(bool(sim.get_bot(scout_id)["working"]), "survey bot sent")
	eye.route_optical_power(false)
	check(run_until(eye, func(): return sim.get_bot(scout_id)["state"] == "surveying", 1200.0), "it charges, drives out and surveys: " + String(sim.get_bot(scout_id)["status"]))
	var mid: String = eye.capture_opening_checkpoint()
	check(not mid.is_empty() and eye.checkpoint_world_matches(sim), "checkpoint mid-survey")
	var cache_pre: float = float(sim.get_cache(cache_id)["stored_kg"])
	check(run_until(eye, func(): return not sim.get_outcrop(site["id"]).is_empty(), 200.0), "the survey registers outcrop B")
	check(run_until(eye, func(): return sim.get_bot(scout_id)["state"] == "docked", 600.0) and not bool(sim.get_bot(scout_id)["working"]), "survey bot brings the core back and parks: " + String(sim.get_bot(scout_id)["status"]))
	check(is_equal_approx(float(sim.get_cache(cache_id)["stored_kg"]), cache_pre + 0.5), "the 0.5 kg core is in the cache")
	check(is_equal_approx(float(sim.get_cache(cache_id)["stored"].get("bulk:" + site["id"], 0.0)), 0.5), "cached as outcrop B rock")
	eye.route_optical_power(true)
	panel.refresh()
	check(eye.crash_site.outcrop_b_visual.visible and eye.crash_site.outcrop_b_visual.global_position.distance_to(CrashSite.point(site["native"])) < 1e-3, "outcrop B is drawn at the surveyed site")
	check(not panel.scout_send_button.disabled and panel.scout_send_button.text == "Send survey bot farther" and panel.scout_status.text.contains("Outcrop B found"), "a second survey is offered: " + panel.scout_status.text)
	var found: String = eye.capture_opening_checkpoint()
	check(not found.is_empty() and eye.checkpoint_world_matches(sim), "checkpoint after the survey")
	check(eye.restore_opening_checkpoint(mid) and sim.get_bot(scout_id)["state"] == "surveying", "a survey persists mid-scan")
	check(eye.restore_opening_checkpoint(found) and not sim.get_outcrop(site["id"]).is_empty(), "outcrop B persists")
	# Test outcrop B: choose its rock at the station.
	panel.refresh()
	check(panel.portion_rock_button.visible, "the station offers a choice of rock")
	# One press goes to the rock the NEXT card names; after that the choice is free.
	panel.wanted_portion_rock = site["id"]
	panel.refresh()
	check(panel.portion_rock_button.text.contains("change to outcrop B"), "the button names the rock NEXT asks for: " + panel.portion_rock_button.text)
	panel.portion_rock_button.pressed.emit()
	check(panel.portion_rock == site["id"], "one press chooses the rock NEXT asks for")
	panel.portion_rock_button.pressed.emit()
	panel.wanted_portion_rock = site["id"]
	check(panel.portion_rock != site["id"] and not panel.portion_rock_asked(), "a player who moves on from it is not sent back")
	while panel.portion_rock != site["id"]:
		panel.portion_rock_button.pressed.emit()
	check(panel.portion_rock_button.text.contains("outcrop B"), "outcrop B rock chosen: " + panel.portion_rock_button.text)
	recharge(eye, 5000.0)
	panel.refresh()
	check(panel.station_request_blocker("portion").is_empty(), "portion of B can be prepared: " + panel.station_request_blocker("portion"))
	panel.bank_portion.button_pressed = false  # these checks inspect the loose portion on the bench
	panel.portion_button.pressed.emit()
	check(run_until(eye, func(): return int(sim.get_station(CrashSite.STATION["id"])["rock_portions"].get(site["id"], 0)) == 1 and panel.state != "cutting", 200.0), "a test portion of outcrop B is on the bench: " + panel.message)
	var names: Array = []
	for i in panel.sources().size():
		names.append(panel.source_name(i))
	check(names.has("Station test portion 01 (outcrop B)"), "the B portion is listed for Acquire")
	check(is_equal_approx(float(sim.get_cache(cache_id)["stored"].get("bulk:" + site["id"], 0.0)), 0.4), "it used outcrop B cache rock")
	var b_portion: String = eye.capture_opening_checkpoint()
	check(not b_portion.is_empty() and eye.checkpoint_world_matches(sim), "checkpoint with a B portion on the bench")
	# Forged survey state is refused.
	var forged: Dictionary = JSON.parse_string(found)
	var native: Dictionary = JSON.parse_string(forged["native"])
	for b in native["probes"][0]["worker_bots"]:
		if b["kind"] == "surveyor":
			b["site_m"]["x"] = float(b["site_m"]["x"]) + 1.0
	var probe = ClassDB.instantiate("EverwardSim")
	check(not probe.load_json(JSON.stringify(native)), "a survey site that moved is rejected")
	native = JSON.parse_string(forged["native"])
	for d in native["probes"][0]["world_deposits"]:
		if d["body_id"] == site["id"]:
			d["remaining_kg"] = 45.0
	probe = ClassDB.instantiate("EverwardSim")
	check(not probe.load_json(JSON.stringify(native)), "outcrop B with extra rock is rejected")

# Mine slice 7: send the mining bot to outcrop B and back.
func retarget_checks(eye: Node) -> void:
	var sim = eye.sim
	var panel = eye.terminal.recovery
	var bot_id: String = CrashSite.BOT["id"]
	var b_id: String = CrashSite.SCOUT["site"]["id"]
	var cache_id: String = CrashSite.CACHE["id"]
	check(eye.route_optical_power(true), "optics on for retargeting")
	if bool(sim.get_bot(bot_id)["working"]):
		sim.set_bot_working(bot_id, false)
	run_until(eye, func(): return sim.get_bot(bot_id)["state"] == "docked", 400.0)
	panel.refresh()
	check(panel.bot_target_button.visible and panel.bot_target_button.text == "Mining bot: work outcrop B", "retarget offered once B is known: " + panel.bot_target_button.text)
	if float(sim.get_bot(bot_id)["cargo_kg"]) > 0.0:
		check(panel.bot_target_button.disabled, "a loaded bot cannot change outcrop")
		return
	check(not panel.bot_target_button.disabled, "a parked empty bot can change outcrop: " + panel.bot_target_button.tooltip_text)
	panel.bot_target_button.pressed.emit()
	check(sim.get_bot(bot_id)["outcrop_id"] == b_id and panel.bot_status.text.begins_with("MINING BOT (") and panel.bot_status.text.contains("outcrop B): "), "mining bot now works B: " + panel.bot_status.text)
	check(panel.bot_target_button.text == "Mining bot: work outcrop A", "and can be sent back to A")
	var retargeted: String = eye.capture_opening_checkpoint()
	check(not retargeted.is_empty() and eye.checkpoint_world_matches(sim), "checkpoint with the bot on B")
	var b_cached: float = float(sim.get_cache(cache_id)["stored"].get("bulk:" + b_id, 0.0))
	var b_extracted: float = float(sim.get_outcrop(b_id)["extracted_kg"])
	recharge(eye, 60000.0)
	panel.refresh()
	panel.bot_work_button.pressed.emit()
	eye.route_optical_power(false)
	check(run_until(eye, func(): return sim.get_bot(bot_id)["state"] == "drilling", 1500.0), "the bot drives to B and drills: " + String(sim.get_bot(bot_id)["status"]))
	var pos: PackedFloat64Array = sim.get_bot(bot_id)["position"]
	check(absf(pos[0] - 5.45) < 1e-6 and absf(pos[1] + 3.40) < 1e-6, "drilling at its B stop: %s" % pos)
	check(run_until(eye, func(): return float(sim.get_cache(cache_id)["stored"].get("bulk:" + b_id, 0.0)) >= b_cached + 1.0 - 1e-6, 1500.0), "the bot hauls 1.0 kg of B rock to the cache: " + String(sim.get_bot(bot_id)["status"]))
	check(is_equal_approx(float(sim.get_outcrop(b_id)["extracted_kg"]), b_extracted + 1.0), "the rock came out of outcrop B")
	eye.route_optical_power(true)
	panel.refresh()
	check(panel.bot_target_button.disabled, "a working bot cannot change outcrop")
	var working: String = eye.capture_opening_checkpoint()
	check(not working.is_empty() and eye.checkpoint_world_matches(sim), "checkpoint while it works B")

# Mine slice 8: build the fabricator, prove outcrop B hard, raise the cache
# wall and hard-face the mining bot's drill bit.
func fab_checks(eye: Node) -> void:
	var sim = eye.sim
	var panel = eye.terminal.recovery
	var bot_id: String = CrashSite.BOT["id"]
	var b_id: String = CrashSite.SCOUT["site"]["id"]
	var cache_id: String = CrashSite.CACHE["id"]
	var fab_id: String = CrashSite.FAB["id"]
	var b_lot: String = b_id + "-portion-01"
	check(eye.route_optical_power(true), "optics on for the fabricator")
	panel.refresh()
	check(eye.terminal.planned_building().get("name", "") == "Fabricator", "the fabricator's place is marked once the station stands")
	var site: Dictionary = eye.terminal.CrashSite.BUILDINGS[2]
	check(eye.terminal.building_place(site).contains("3 m ahead and to the left") and eye.terminal.building_place(site).contains("You do not pick the spot"), "the card says where it goes: " + eye.terminal.building_place(site))
	check(not bool(sim.get_fabricator(fab_id)["exists"]) and panel.fab_build_button.visible and not eye.crash_site.fab_visual.visible, "fabricator offered once the station exists")
	# The mining bot gathers rock (B if it was retargeted) until the cache can
	# pay for the fabricator and both recipes.
	if sim.get_bot(bot_id)["state"] == "docked" and float(sim.get_bot(bot_id)["cargo_kg"]) <= 0.0 and sim.get_bot(bot_id)["outcrop_id"] != b_id:
		panel.bot_target_button.pressed.emit()
	check(sim.get_bot(bot_id)["outcrop_id"] == b_id or bool(sim.get_bot(bot_id)["working"]), "the miner works outcrop B")
	sim.set_bot_working(bot_id, true)
	eye.route_optical_power(false)
	check(run_until(eye, func(): return float(sim.get_cache(cache_id)["stored"].get("bulk:" + b_id, 0.0)) >= 3.6 and float(sim.get_cache(cache_id)["stored_kg"]) >= 9.8, 20000.0), "the miner fills the cache: %.2f kg" % float(sim.get_cache(cache_id)["stored_kg"]))
	sim.set_bot_working(bot_id, false)
	check(run_until(eye, func(): return sim.get_bot(bot_id)["state"] == "docked", 600.0), "mining bot parks")
	recharge(eye, 20000.0)
	# Bank the outcrop B test portion from the bench.
	for i in panel.sources().size():
		if panel.sources()[i]["id"] == b_id + ":portion-01":
			panel.selected = i
	panel.refresh()
	panel.action.pressed.emit()
	check(run_until(eye, func(): return panel.state in ["complete", "blocked"], 300.0) and panel.state == "complete", "bank the outcrop B portion: " + panel.message)
	# Build the fabricator.
	recharge(eye, 12000.0)
	panel.refresh()
	check(not panel.fab_build_button.disabled, "fabricator can be built: " + panel.fab_request_blocker("fabricator", ""))
	var cache_before: float = float(sim.get_cache(cache_id)["stored_kg"])
	panel.fab_build_button.pressed.emit()
	check(run_until(eye, func(): return sim.get_outcrop_job().get("kind", "") == "fabricator", 120.0), "arm builds the fabricator at its site: " + panel.message)
	check(run_until(eye, func(): return bool(sim.get_fabricator(fab_id)["exists"]) and panel.state != "cutting", 300.0), "fabricator built: " + panel.message)
	check(is_equal_approx(float(sim.get_cache(cache_id)["stored_kg"]), cache_before - 6.0), "it used 6.0 kg of cache rock")
	check(eye.crash_site.fab_visual.visible and eye.crash_site.fab_visual.get_node("FabBase").global_position.distance_to(CrashSite.point(CrashSite.FAB["native"])) < 0.3, "the fabricator is drawn at its site")
	panel.refresh()
	check(eye.terminal.planned_building().is_empty(), "nothing is marked once all three stand")
	check(panel.fab_wall_button.visible and panel.fab_wall_button.disabled and panel.fab_wall_button.tooltip_text.contains("Prove a rock hard"), "recipes wait for hard proof: " + panel.fab_wall_button.tooltip_text)
	check(panel.fab_status.text.contains("none yet"), "status explains the proof: " + panel.fab_status.text)
	# Prove B hard: no fracture at 750 N.
	if bool(sim.get_arm_state(0).get("tool_attached", false)):
		check(sim.detach_tool(0), "fixture work needs the bare gripper")
	eye.step(0.2)
	check(sim.stage_campaign_optics(b_lot) and sim.run_research_question(b_lot, "inspect")["accepted"], "inspect the outcrop B lot")
	check(sim.attach_tool(0) and sim.seat_campaign_crusher(b_lot) and sim.set_campaign_crusher_load(1) and sim.run_research_question(b_lot, "crush")["accepted"], "crush outcrop B at 250 N")
	var high: Dictionary = {}
	if sim.set_campaign_crusher_load(2):
		high = sim.run_research_question(b_lot, "higher_load")
	check(high.get("accepted", false) and String(high["observation"].get("outcome", "")).to_lower().contains("no"), "outcrop B does not fracture at 750 N")
	sim.release_campaign_crusher()
	check(bool(sim.get_fabricator(fab_id)["rock_proven_hard"][b_id]) and not bool(sim.get_fabricator(fab_id)["rock_proven_hard"][CrashSite.OUTCROP["id"]]), "B is proven hard; brittle A is not")
	# Cache wall.
	recharge(eye, 8000.0)
	panel.refresh()
	check(not panel.fab_wall_button.disabled and panel.fab_rock("cache-wall") == b_id, "cache wall offered from B rock: " + panel.fab_wall_button.tooltip_text)
	var b_before: float = float(sim.get_cache(cache_id)["stored"].get("bulk:" + b_id, 0.0))
	panel.fab_wall_button.pressed.emit()
	check(run_until(eye, func(): return sim.get_outcrop_job().get("kind", "") == "fabricate", 120.0), "the arm fabricates at the bench: " + panel.message)
	eye.step(0.5)
	check(eye.crash_site.fab_lamp.material_override.emission.r > 0.9, "the lamp shows amber while fabricating")
	check(run_until(eye, func(): return bool(sim.get_fabricator(fab_id)["cache_wall"]) and panel.state != "cutting", 300.0), "cache wall raised: " + panel.message)
	check(is_equal_approx(float(sim.get_cache(cache_id)["capacity_kg"]), 45.0) and is_equal_approx(float(sim.get_cache(cache_id)["stored"].get("bulk:" + b_id, 0.0)), b_before - 2.0), "the cache holds 45 kg; 2.0 kg of B rock used")
	check(eye.crash_site.cache_wall_visual.visible, "the wall is drawn on the cache")
	panel.refresh()
	check(not panel.fab_wall_button.visible and panel.cache_status.text.contains("of 45 kg"), "cache status shows the new capacity: " + panel.cache_status.text)
	# Hard-face the parked miner's bit.
	var bit: String = String(sim.get_bot(bot_id)["drill_bit_lot"])
	recharge(eye, 8000.0)
	panel.refresh()
	check(not panel.fab_bit_button.disabled and panel.fab_status.text.contains(preload("res://earned_eye/plain_words.gd").lot(bit)), "hard-facing offered for the miner's bit: " + panel.fab_bit_button.tooltip_text)
	panel.fab_bit_button.pressed.emit()
	check(run_until(eye, func(): return bool(sim.get_fabricator(fab_id)["facing_bit_hard_faced"]) and panel.state != "cutting", 400.0), "the bit is hard-faced: " + panel.message)
	check(panel.message.contains("900 J"), "result names the new pass cost: " + panel.message)
	var faced: String = eye.capture_opening_checkpoint()
	check(not faced.is_empty() and eye.checkpoint_world_matches(sim), "checkpoint with the fabricator and upgrades")
	# The hard-faced miner drills shorter, cheaper passes.
	recharge(eye, 60000.0)
	sim.set_bot_working(bot_id, true)
	eye.route_optical_power(false)
	check(run_until(eye, func(): return sim.get_bot(bot_id)["state"] == "drilling", 1500.0), "the miner drills with its hard-faced bit")
	check(float(sim.get_bot(bot_id)["job_remaining_s"]) <= 36.0 + 1e-6, "a pass now takes at most 36 s: %.1f" % float(sim.get_bot(bot_id)["job_remaining_s"]))
	eye.route_optical_power(true)
	check(eye.restore_opening_checkpoint(faced) and bool(sim.get_fabricator(fab_id)["cache_wall"]) and bool(sim.get_fabricator(fab_id)["exists"]), "fabricator and upgrades persist")
	# Mine slice 9: with Bank portion when ready on, a new portion goes
	# straight from the bench through the arm intake into the bank.
	recharge(eye, 20000.0)
	panel.refresh()
	check(panel.bank_portion.visible, "the auto-bank option is shown at the station")
	panel.bank_portion.button_pressed = true
	while panel.portion_rock != b_id:
		panel.portion_rock_button.pressed.emit()
	var n_before: int = int(sim.get_station(CrashSite.STATION["id"])["rock_portions"].get(b_id, 0))
	var next_lot: String = b_id + "-portion-%02d" % (n_before + 1)
	check(panel.station_request_blocker("portion").is_empty(), "another B portion can be prepared: " + panel.station_request_blocker("portion"))
	panel.portion_button.pressed.emit()
	check(run_until(eye, func(): return panel.state == "complete" and sim.get_research_samples().has(next_lot), 600.0), "the portion is banked without pressing Acquire: " + panel.message)
	check(String(sim.get_station(CrashSite.STATION["id"])["loose_portion"]).is_empty(), "the bench is clear again")
	var rec: Dictionary = {}
	for r in sim.get_research_knowledge():
		if r.get("lot", "") == next_lot:
			rec = r
	check(rec.get("provenance", "") == "physical intake receipt" and rec.get("source_body_id", "") == b_id + ":portion-%02d" % (n_before + 1), "the receipt came through the ordinary intake: %s" % rec.get("provenance", ""))
	# Forged upgrades are refused.
	var forged: Dictionary = JSON.parse_string(faced)
	var native: Dictionary = JSON.parse_string(forged["native"])
	var structures: Array = []
	for st in native["probes"][0]["opening_structures"]:
		if st["kind"] != "fabricator":
			structures.append(st)
	native["probes"][0]["opening_structures"] = structures
	var probe = ClassDB.instantiate("EverwardSim")
	check(not probe.load_json(JSON.stringify(native)), "upgrades without a fabricator are rejected")
	native = JSON.parse_string(forged["native"])
	native["probes"][0]["opening_upgrades"].append("hard-faced-bit:not-a-bit")
	probe = ClassDB.instantiate("EverwardSim")
	check(not probe.load_json(JSON.stringify(native)), "a hard-faced bit that is not fitted is rejected")

# Mine slice 10: send the survey bot farther, find outcrop C, mine it.
func outcrop_c_checks(eye: Node) -> void:
	var sim = eye.sim
	var panel = eye.terminal.recovery
	var scout_id: String = CrashSite.SCOUT["id"]
	var bot_id: String = CrashSite.BOT["id"]
	var c: Dictionary = CrashSite.SCOUT["next_site"]
	var cache_id: String = CrashSite.CACHE["id"]
	if bool(sim.get_bot(bot_id)["working"]):
		sim.set_bot_working(bot_id, false)
	run_until(eye, func(): return sim.get_bot(bot_id)["state"] == "docked", 600.0)
	recharge(eye, 40000.0)
	panel.refresh()
	check(sim.get_outcrop(c["id"]).is_empty() and not eye.crash_site.outcrop_c_visual.visible, "outcrop C is unknown before the second survey")
	check(panel.scout_send_button.text == "Send survey bot farther" and not panel.scout_send_button.disabled, "a farther survey is offered: " + panel.scout_send_button.text)
	var cache_pre: float = float(sim.get_cache(cache_id)["stored_kg"])
	panel.scout_send_button.pressed.emit()
	check(sim.get_bot(scout_id)["outcrop_id"] == c["id"] and bool(sim.get_bot(scout_id)["working"]), "the survey bot heads for the second site: " + panel.message)
	eye.route_optical_power(false)
	check(run_until(eye, func(): return sim.get_bot(scout_id)["state"] == "surveying", 1500.0), "it drives out and surveys: " + String(sim.get_bot(scout_id)["status"]))
	check(run_until(eye, func(): return not sim.get_outcrop(c["id"]).is_empty() and sim.get_bot(scout_id)["state"] == "docked", 1500.0), "the survey registers outcrop C and the bot parks: " + String(sim.get_bot(scout_id)["status"]))
	eye.route_optical_power(true)
	panel.refresh()
	check(is_equal_approx(float(sim.get_cache(cache_id)["stored"].get("bulk:" + c["id"], 0.0)), 0.5) and is_equal_approx(float(sim.get_cache(cache_id)["stored_kg"]), cache_pre + 0.5), "a 0.5 kg core of C is in the cache")
	check(eye.crash_site.outcrop_c_visual.visible and eye.crash_site.outcrop_c_visual.global_position.distance_to(CrashSite.point(c["native"])) < 1e-3, "outcrop C is drawn at its site")
	check(panel.scout_send_button.disabled and panel.scout_status.text.contains("Outcrop C found"), "no third survey: " + panel.scout_status.text)
	var found: String = eye.capture_opening_checkpoint()
	check(not found.is_empty() and eye.checkpoint_world_matches(sim), "checkpoint after finding C")
	check(eye.restore_opening_checkpoint(found) and not sim.get_outcrop(c["id"]).is_empty(), "outcrop C persists")
	# The mining bot can be sent to C (A -> B -> C cycle).
	panel.refresh()
	var guard := 0
	while sim.get_bot(bot_id)["outcrop_id"] != c["id"] and guard < 3:
		guard += 1
		panel.bot_target_button.pressed.emit()
	check(sim.get_bot(bot_id)["outcrop_id"] == c["id"] and panel.bot_status.text.contains("outcrop C"), "the mining bot works outcrop C: " + panel.bot_status.text)
	check(panel.bot_target_button.text == "Mining bot: work outcrop A", "and cycles back to A next")
	recharge(eye, 60000.0)
	panel.refresh()
	panel.bot_work_button.pressed.emit()
	eye.route_optical_power(false)
	check(run_until(eye, func(): return float(sim.get_cache(cache_id)["stored"].get("bulk:" + c["id"], 0.0)) >= 1.5 - 1e-6, 2500.0), "the miner hauls C rock to the cache: " + String(sim.get_bot(bot_id)["status"]))
	eye.route_optical_power(true)
	# C can be portioned at the station.
	panel.refresh()
	var guard2 := 0
	while panel.portion_rock != c["id"] and guard2 < 5:
		guard2 += 1
		panel.portion_rock_button.pressed.emit()
	check(panel.portion_rock == c["id"] and panel.portion_rock_button.text.contains("outcrop C"), "outcrop C rock can be chosen at the station")
	# Forged C is refused.
	var forged: Dictionary = JSON.parse_string(found)
	var native: Dictionary = JSON.parse_string(forged["native"])
	for d in native["probes"][0]["world_deposits"]:
		if d["body_id"] == c["id"]:
			d["remaining_kg"] = 45.0
	var probe = ClassDB.instantiate("EverwardSim")
	check(not probe.load_json(JSON.stringify(native)), "outcrop C with extra rock is rejected")

# Mine slice 11: prove C hard and insulating, then fabricate the insulated
# charging lead (bots charge at 80 W instead of 40 W).
func lead_checks(eye: Node) -> void:
	var sim = eye.sim
	var panel = eye.terminal.recovery
	var bot_id: String = CrashSite.BOT["id"]
	var c_id: String = CrashSite.SCOUT["next_site"]["id"]
	var b_id: String = CrashSite.SCOUT["site"]["id"]
	var fab_id: String = CrashSite.FAB["id"]
	var cache_id: String = CrashSite.CACHE["id"]
	if bool(sim.get_bot(bot_id)["working"]):
		sim.set_bot_working(bot_id, false)
	check(run_until(eye, func(): return sim.get_bot(bot_id)["state"] == "docked", 600.0), "mining bot parks before the lead")
	check(eye.route_optical_power(true), "optics on for the lead")
	recharge(eye, 20000.0)
	panel.refresh()
	check(panel.fab_lead_button.visible and panel.fab_lead_button.disabled and panel.fab_lead_button.tooltip_text.contains("hard and insulating"), "the lead waits for hard, insulating rock: " + panel.fab_lead_button.tooltip_text)
	check(panel.fab_status.text.contains("40 W") and panel.fab_status.text.contains("none proven yet"), "status explains the lead: " + panel.fab_status.text)
	check(not bool(sim.get_fabricator(fab_id)["rock_proven_insulator"][b_id]), "conductive B is not an insulator")
	# Bank a C portion straight from the bench.
	panel.bank_portion.button_pressed = true
	var guard := 0
	while panel.portion_rock != c_id and guard < 5:
		guard += 1
		panel.portion_rock_button.pressed.emit()
	var n_before: int = int(sim.get_station(CrashSite.STATION["id"])["rock_portions"].get(c_id, 0))
	var c_lot: String = c_id + "-portion-%02d" % (n_before + 1)
	check(panel.station_request_blocker("portion").is_empty(), "a C portion can be prepared: " + panel.station_request_blocker("portion"))
	panel.portion_button.pressed.emit()
	check(run_until(eye, func(): return panel.state == "complete" and sim.get_research_samples().has(c_lot), 600.0), "the C portion is banked: " + panel.message)
	# Prove C hard, then measure it.
	if bool(sim.get_arm_state(0).get("tool_attached", false)):
		check(sim.detach_tool(0), "fixture work needs the bare gripper")
	eye.step(0.2)
	check(sim.stage_campaign_optics(c_lot) and sim.run_research_question(c_lot, "inspect")["accepted"], "inspect the outcrop C lot")
	check(sim.attach_tool(0) and sim.seat_campaign_crusher(c_lot) and sim.set_campaign_crusher_load(1) and sim.run_research_question(c_lot, "crush")["accepted"], "crush outcrop C at 250 N")
	var high: Dictionary = {}
	if sim.set_campaign_crusher_load(2):
		high = sim.run_research_question(c_lot, "higher_load")
	check(high.get("accepted", false) and String(high["observation"].get("outcome", "")).to_lower().contains("no"), "outcrop C does not fracture at 750 N")
	var el: Dictionary = {}
	if sim.set_campaign_crusher_load(0):
		el = sim.run_research_question(c_lot, "electrical")
	check(el.get("accepted", false) and float(el["observation"].get("resistance_ohm", 0.0)) >= 1.0e4, "outcrop C measures as an insulator: %s" % str(el.get("observation", {}).get("resistance_ohm", "none")))
	sim.release_campaign_crusher()
	check(bool(sim.get_fabricator(fab_id)["rock_proven_insulator"][c_id]) and bool(sim.get_fabricator(fab_id)["rock_proven_hard"][c_id]), "C is proven hard and insulating")
	# Fabricate the lead.
	recharge(eye, 8000.0)
	panel.refresh()
	check(not panel.fab_lead_button.disabled and panel.fab_rock("insulated-lead") == c_id, "the lead is offered from C rock: " + panel.fab_lead_button.tooltip_text)
	var c_before: float = float(sim.get_cache(cache_id)["stored"].get("bulk:" + c_id, 0.0))
	check(is_equal_approx(float(sim.get_bot(bot_id)["charge_w"]), 40.0), "bots charge at 40 W before")
	panel.fab_lead_button.pressed.emit()
	check(run_until(eye, func(): return bool(sim.get_fabricator(fab_id)["insulated_lead"]) and panel.state != "cutting", 400.0), "the lead is insulated: " + panel.message)
	check(panel.message.contains("80 W"), "result names the new charge rate: " + panel.message)
	check(is_equal_approx(float(sim.get_cache(cache_id)["stored"].get("bulk:" + c_id, 0.0)), c_before - 1.0), "1.0 kg of C rock used")
	check(is_equal_approx(float(sim.get_bot(bot_id)["charge_w"]), 80.0), "bots now charge at 80 W")
	eye.step(0.2)
	check(eye.crash_site.lead_visual.visible, "the sleeved lead is drawn at the dock")
	panel.refresh()
	check(not panel.fab_lead_button.visible and panel.bot_status.text.contains("80 W"), "bot status shows the faster charge: " + panel.bot_status.text)
	var led: String = eye.capture_opening_checkpoint()
	check(not led.is_empty() and eye.checkpoint_world_matches(sim), "checkpoint with the insulated lead")
	check(eye.restore_opening_checkpoint(led) and bool(sim.get_fabricator(fab_id)["insulated_lead"]), "the lead persists")
	# Forged: the lead without an insulating measurement is refused.
	var forged: Dictionary = JSON.parse_string(led)
	var native: Dictionary = JSON.parse_string(forged["native"])
	for r in native["probes"][0]["specimen_provenance"]:
		if r["lot_id"] == c_lot:
			r["electrical_resistance_ohm"] = 100.0
	var probe = ClassDB.instantiate("EverwardSim")
	check(not probe.load_json(JSON.stringify(native)), "a lead without insulating proof is rejected")

# Mine slice 12: a second mining bot with its own dock works outcrop C while
# the first keeps working.
func bot2_checks(eye: Node) -> void:
	var sim = eye.sim
	var panel = eye.terminal.recovery
	var bot_id: String = CrashSite.BOT["id"]
	var bot2_id: String = CrashSite.BOT2["id"]
	var c_id: String = CrashSite.SCOUT["next_site"]["id"]
	var cache_id: String = CrashSite.CACHE["id"]
	check(eye.route_optical_power(true), "optics on for the second bot")
	recharge(eye, 20000.0)
	panel.refresh()
	check(panel.bot2_build_button.visible and panel.bot2_build_button.disabled and panel.bot2_build_button.tooltip_text.contains("second drill bit"), "the second bot waits for a bit: " + panel.bot2_build_button.tooltip_text)
	check(not eye.crash_site.bot2_visual.visible, "no second bot drawn yet")
	# Grind the hard C lot into a second bit.
	var cand: Dictionary = panel.drill_bit_candidate()
	check(not String(cand.get("lot", "")).is_empty() and not panel.bit_button.disabled, "Recovery offers a hard lot for the second bit: %s" % str(cand))
	panel.bit_button.pressed.emit()
	check(run_until(eye, func(): return sim.get_outcrop_job().is_empty() and not String(sim.get_fitted_drill_bit()).is_empty(), 60.0), "second bit ground")
	var bit2: String = sim.get_fitted_drill_bit()
	# The first bot hauls enough rock for the second one's chassis.
	if float(sim.get_cache(cache_id)["stored_kg"]) < 5.0:
		recharge(eye, 60000.0)
		sim.set_bot_working(bot_id, true)
		eye.route_optical_power(false)
		check(run_until(eye, func(): return float(sim.get_cache(cache_id)["stored_kg"]) >= 5.0, 6000.0), "the first bot refills the cache: %.2f kg" % float(sim.get_cache(cache_id)["stored_kg"]))
		sim.set_bot_working(bot_id, false)
		check(run_until(eye, func(): return sim.get_bot(bot_id)["state"] == "docked", 600.0), "first bot parks")
		eye.route_optical_power(true)
	recharge(eye, 30000.0)
	panel.refresh()
	check(not panel.bot2_build_button.disabled, "second bot build offered: " + panel.station_request_blocker("bot2"))
	var cache_before: float = float(sim.get_cache(cache_id)["stored_kg"])
	panel.bot2_build_button.pressed.emit()
	check(run_until(eye, func(): return sim.get_outcrop_job().get("kind", "") == "bot", 120.0), "arm assembles the second bot: " + panel.message)
	check(run_until(eye, func(): return not sim.get_bot(bot2_id).is_empty() and panel.state != "cutting", 200.0), "second bot assembled: " + panel.message)
	var b2: Dictionary = sim.get_bot(bot2_id)
	check(b2["outcrop_id"] == c_id and b2["drill_bit_lot"] == bit2 and sim.get_fitted_drill_bit() == "", "it works C with the new bit")
	check(is_equal_approx(float(sim.get_cache(cache_id)["stored_kg"]), cache_before - 4.0), "it used 4.0 kg of cache rock")
	eye.step(0.2)
	check(eye.crash_site.bot2_visual.visible and eye.crash_site.bot_visual.visible, "both bots are drawn")
	panel.refresh()
	check(not panel.bot2_build_button.visible and panel.bot2_work_button.visible and panel.bot2_status.text.begins_with("SECOND MINING BOT (") and panel.bot2_status.text.contains("outcrop C): "), "second bot controls: " + panel.bot2_status.text)
	var two: String = eye.capture_opening_checkpoint()
	check(not two.is_empty() and eye.checkpoint_world_matches(sim), "checkpoint with two bots")
	# Both bots drill at once.
	var x0: float = float(sim.get_outcrop(c_id)["extracted_kg"])
	recharge(eye, 80000.0)
	panel.refresh()
	if not bool(sim.get_bot(bot_id)["working"]):
		panel.bot_work_button.pressed.emit()
	panel.bot2_work_button.pressed.emit()
	check(bool(sim.get_bot(bot2_id)["working"]) and panel.message.contains("Second mining bot started"), "second bot started: " + panel.message)
	eye.route_optical_power(false)
	var both := [false]
	check(run_until(eye, func():
		if sim.get_bot(bot_id)["state"] == "drilling" and sim.get_bot(bot2_id)["state"] == "drilling":
			both[0] = true
		return both[0] and float(sim.get_outcrop(c_id)["extracted_kg"]) >= x0 + 1.0 - 1e-6, 4000.0), "both bots drill C at the same time: " + String(sim.get_bot(bot2_id)["status"]))
	eye.step(0.2)
	check(eye.crash_site.bot2_visual.global_position.distance_to(eye.crash_site.bot_visual.global_position) > 0.2, "the bots stay apart")
	sim.set_bot_working(bot_id, false)
	sim.set_bot_working(bot2_id, false)
	check(run_until(eye, func(): return sim.get_bot(bot_id)["state"] == "docked" and sim.get_bot(bot2_id)["state"] == "docked", 900.0), "both bots park")
	eye.route_optical_power(true)
	check(eye.restore_opening_checkpoint(two) and not sim.get_bot(bot2_id).is_empty(), "the second bot persists")
	# Forged: the second bot on the first bot's bit is refused.
	var forged: Dictionary = JSON.parse_string(two)
	var native: Dictionary = JSON.parse_string(forged["native"])
	for b in native["probes"][0]["worker_bots"]:
		if b["body_id"] == bot2_id:
			b["drill_bit_lot"] = String(sim.get_bot(bot_id)["drill_bit_lot"])
	var probe = ClassDB.instantiate("EverwardSim")
	check(not probe.load_json(JSON.stringify(native)), "two bots on one bit are rejected")

# Mine slice 13: hard rock plates widen the mining bots' cargo trays.
func tray_checks(eye: Node) -> void:
	var sim = eye.sim
	var panel = eye.terminal.recovery
	var bot2_id: String = CrashSite.BOT2["id"]
	var fab_id: String = CrashSite.FAB["id"]
	check(eye.route_optical_power(true), "optics on for the tray")
	# The second bot hauls C rock for the plates (recharging the probe as it goes).
	var c_id: String = CrashSite.SCOUT["next_site"]["id"]
	sim.set_bot_working(bot2_id, true)
	check(work_until(eye, func(): return float(sim.get_station(CrashSite.STATION["id"])["rock_cache_kg"].get(c_id, 0.0)) >= 1.6), "C rock for the plates: %.2f kg" % float(sim.get_station(CrashSite.STATION["id"])["rock_cache_kg"].get(c_id, 0.0)))
	sim.set_bot_working(bot2_id, false)
	check(run_until(eye, func(): return sim.get_bot(bot2_id)["state"] == "docked", 900.0), "second bot parks before the tray")
	recharge(eye, 10000.0)
	panel.refresh()
	check(is_equal_approx(float(sim.get_bot(bot2_id)["cargo_capacity_kg"]), 1.0), "trays hold 1.0 kg before")
	check(panel.fab_tray_button.visible and not panel.fab_tray_button.disabled and not panel.fab_rock("wide-tray").is_empty(), "the wide tray is offered from proven-hard rock: " + panel.fab_tray_button.tooltip_text)
	var rock: String = panel.fab_rock("wide-tray")
	var before: float = float(sim.get_station(CrashSite.STATION["id"])["rock_cache_kg"].get(rock, 0.0))
	panel.fab_tray_button.pressed.emit()
	check(run_until(eye, func(): return bool(sim.get_fabricator(fab_id)["wide_tray"]) and panel.state != "cutting", 400.0), "the trays are widened: " + panel.message)
	check(panel.message.contains("1.5 kg"), "result names the new load: " + panel.message)
	check(is_equal_approx(float(sim.get_station(CrashSite.STATION["id"])["rock_cache_kg"].get(rock, 0.0)), before - 1.5), "1.5 kg of hard rock used")
	check(is_equal_approx(float(sim.get_bot(bot2_id)["cargo_capacity_kg"]), 1.5) and is_equal_approx(float(sim.get_bot(CrashSite.BOT["id"])["cargo_capacity_kg"]), 1.5), "both miners now carry 1.5 kg")
	panel.refresh()
	check(not panel.fab_tray_button.visible and panel.bot2_status.text.contains("of 1.5 kg"), "bot status shows the wider tray: " + panel.bot2_status.text)
	# A full trip now brings three passes.
	sim.set_bot_working(bot2_id, true)
	check(work_until(eye, func(): return float(sim.get_bot(bot2_id)["cargo_kg"]) >= 1.5 - 1e-6), "the second bot fills a 1.5 kg tray: " + String(sim.get_bot(bot2_id)["status"]))
	eye.step(0.2)
	check(is_equal_approx(eye.crash_site.bot_parts[bot2_id]["tray"].scale.x, 1.5), "the wider tray is drawn")
	var loaded: String = eye.capture_opening_checkpoint()
	check(not loaded.is_empty() and eye.checkpoint_world_matches(sim), "checkpoint with a 1.5 kg load")
	sim.set_bot_working(bot2_id, false)
	check(run_until(eye, func(): return sim.get_bot(bot2_id)["state"] == "docked", 900.0), "second bot parks")
	eye.route_optical_power(true)
	check(eye.restore_opening_checkpoint(loaded) and bool(sim.get_fabricator(fab_id)["wide_tray"]) and float(sim.get_bot(bot2_id)["cargo_kg"]) > 1.0, "the wide tray and its load persist")
	var forged: Dictionary = JSON.parse_string(loaded)
	var native: Dictionary = JSON.parse_string(forged["native"])
	native["probes"][0]["opening_upgrades"].erase("wide-tray")
	var probe = ClassDB.instantiate("EverwardSim")
	check(not probe.load_json(JSON.stringify(native)), "a 1.5 kg load without the wide tray is rejected")

## Enough rock gas in the tank for a reaction test, from whatever drilled rock is
## at hand. Dry rock gives under a gram a batch, so it can take a few.
func bake_gas(eye: Node) -> void:
	var sim = eye.sim
	var panel = eye.terminal.recovery
	# The mining bot brings rock that holds gas; outcrop B is too dry to bake.
	var bot: String = CrashSite.BOT["id"]
	var wet: String = CrashSite.OUTCROP["id"]
	sim.set_bot_working(bot, false)
	check(run_until(eye, func(): return sim.get_bot(bot)["state"] == "docked", 900.0), "the mining bot docks")
	for stop in panel.miner_stops():
		if stop[0] == wet and String(sim.get_bot(bot)["outcrop_id"]) != wet:
			check(sim.set_bot_target(bot, wet, stop[1]), "the mining bot works outcrop A")
	var stock := func() -> float: return float(sim.get_station(CrashSite.STATION["id"])["rock_cache_kg"].get(wet, 0.0))
	sim.set_bot_working(bot, true)
	check(work_until(eye, func(): return stock.call() >= 1.0), "outcrop A rock is in the cache: %.1f kg" % stock.call())
	sim.set_bot_working(bot, false)
	hibernate_until(eye, 95000.0)
	# The arm takes the rock with the most measured gas out of the cache, so measure it.
	eye.route_optical_power(true)
	sim.allocate_power(2, 25.0)
	sim.release_campaign_crusher()
	var piece: String = wet + "-cut-01"
	if not sim.get_research_knowledge().any(func(r): return r["lot"] == piece and r.has("outgas_test_tick")):
		var measured: Dictionary = sim.run_research_question(piece, "outgas_test")
		check(measured.get("accepted", false), "outcrop A's gas is measured: " + str(measured))
	for attempt in 12:
		var baked := false
		for rock in CrashSite.rock_ids():
			if String(sim.get_bulk_degas_blocker(rock)).is_empty() and sim.start_bulk_degas(rock):
				check(run_until(eye, func(): return not bool(sim.get_bulk_degas(rock)["baking"]), 900.0), "a batch of rock is baked for gas")
				baked = true
				break
		if sim.get_inventory_kg("propellant:gas") >= 0.002:
			return
		if baked:
			hibernate_until(eye, 95000.0)
			continue
		eye.route_optical_power(true)
		panel.refresh()
		check(not panel.cache_take_button.disabled, "rock comes from the cache for a bake: " + panel.cache_request_blocker("take"))
		panel.cache_take_button.pressed.emit()
		# One load is enough for a bake. Until the sun furnace stands, the arm would go on
		# fetching rock for it, and be on its way when the next job here is asked for.
		panel.take_on = false
		run_until(eye, func(): return sim.get_outcrop_job().get("kind", "") == "take", 120.0)
		run_until(eye, func(): return sim.get_outcrop_job().is_empty() and panel.state != "cutting", 120.0)
		hibernate_until(eye, 95000.0)
	check(false, "some rock can be baked: " + str(CrashSite.rock_ids().map(func(rock): return sim.get_bulk_degas_blocker(rock))))

# Strong press and reaction cell (docs/STRONG_PRESS_AND_REACTION_CELL_MK1.md), by
# the buttons and the NEXT card a player would use.
func lab_part_checks(eye: Node) -> void:
	var sim = eye.sim
	var t = eye.terminal
	var panel = t.recovery
	var fab_id: String = CrashSite.FAB["id"]
	eye.route_optical_power(true)
	for part in [["strong-press", "strong_press", "instrument:higher_load"], ["reaction-cell", "reaction_cell", "instrument:burn"]]:
		var rock: String = panel.fab_rock(part[0])
		var needed: float = float(panel.fab_info()["recipes"][part[0]]["rock_kg"])
		var bot: String = CrashSite.BOT2["id"]
		var stock := func() -> float: return float(sim.get_station(CrashSite.STATION["id"])["rock_cache_kg"].get(rock, 0.0))
		if stock.call() < needed:
			sim.set_bot_working(bot, true)
			work_until(eye, func(): return stock.call() >= needed or not panel.fab_rock(part[0]) == rock)
			sim.set_bot_working(bot, false)
			run_until(eye, func(): return sim.get_bot(bot)["state"] == "docked", 900.0)
		hibernate_until(eye, 60000.0)
		eye.route_optical_power(true)
		panel.refresh()
		var button: Button = panel.fab_lab_buttons[part[0]]
		check(button.visible and not button.disabled, "%s is offered: %s" % [part[0], button.tooltip_text])
		t.refresh()
		t.chosen_id = part[2]
		var card: Dictionary = t.guidance_state()
		check(String(card.get("control", "")).contains(button.text), "the chosen project leads to that button: " + str(card))
		button.pressed.emit()
		check(run_until(eye, func(): return bool(sim.get_fabricator(fab_id)[part[1]]) and panel.state != "cutting", 400.0), "%s is made: %s" % [part[0], panel.message])
		panel.refresh()
		check(not button.visible, "a fitted part is not offered twice")
		t.chosen_id = part[2]
		t.refresh()
		check((t.chosen_id.is_empty() and "is done" in t.guidance.text) or t.guidance_state()["module"] != "Hardware", "a finished lab part leads on, or to its first test: " + t.guidance.text)
	t.show_module("Research")
	t.refresh()
	check(t.crusher_top.visible, "the fixture shows its 1500 N button")
	var stood: Array = sim.get_research_knowledge().filter(func(r): return r.get("provenance") == "physical intake receipt" and float(r.get("no_fracture_at_n", 0.0)) >= 750.0 and float(r.get("intact_mass_kg", 0.0)) >= 0.05)
	check(not stood.is_empty(), "a specimen that stood 750 N is still whole")
	if stood.is_empty():
		return
	var lot: String = stood[0]["lot"]
	bake_gas(eye)
	hibernate_until(eye, 60000.0)
	t.chosen_id = "instrument:burn"
	t.refresh()
	var burn: Dictionary = t.guidance_state()
	check(burn.get("target", {}).get("question_id", "") == "burn", "the card goes on to the reaction test: " + str(burn))
	# The reaction test itself, saved and loaded with the gas it spent.
	var gas: float = sim.get_inventory_kg("propellant:gas")
	check(gas >= 0.002, "the tank holds rock gas for the test: %.4f kg" % gas)
	if burn.get("target", {}).is_empty():
		return
	var tested: String = burn["target"]["lot"]
	check(sim.run_research_question(tested, "burn").get("accepted", false), "reaction test runs")
	check(is_equal_approx(gas - sim.get_inventory_kg("propellant:gas"), 0.002), "2 g of gas spent")
	var saved: String = eye.capture_opening_checkpoint()
	check(not saved.is_empty() and eye.restore_opening_checkpoint(saved), "the result survives a save and a load")
	sim = eye.sim
	eye.route_optical_power(true)
	var known: Dictionary = sim.get_research_knowledge().filter(func(r): return r["lot"] == tested)[0]
	check(known.has("reaction_test_tick") and float(known["reaction_loss_mg"]) >= 0.0, "the record keeps the reading")
	var native: Dictionary = JSON.parse_string(JSON.parse_string(saved)["native"])
	native["probes"][0]["opening_upgrades"].erase("reaction-cell")
	check(not ClassDB.instantiate("EverwardSim").load_json(JSON.stringify(native)), "a reaction test without the cell is rejected")
	var rows: Array = sim.get_research_questions(lot)
	var higher: Dictionary = rows.filter(func(q): return q["id"] == "higher_load")[0]
	check(higher["state"] == "blocked" and not String(higher["explanation"]).contains("Build"), "the press is known to the specimen: " + str(higher))
	t.active_module = "Research"
	t.refresh()
	t.research_lot = lot
	t.crusher_command("seat")
	t.crusher_command("top")
	check(is_equal_approx(sim.get_campaign_crusher_load_n(), 1500.0), "1500 N by its button: " + t.research_message)
	var held: String = eye.capture_opening_checkpoint()
	check(not held.is_empty() and is_equal_approx(sim.get_campaign_crusher_load_n(), 1500.0), "saving keeps the 1500 N load")
	var broke: Dictionary = sim.run_research_question(lot, "higher_load")
	check(broke.get("accepted", false), "pressed: " + str(broke))
	var after: Dictionary = sim.get_research_knowledge().filter(func(r): return r["lot"] == lot)[0]
	check(is_equal_approx(float(after.get("fracture_at_n", 0.0)), 1500.0), "it breaks at 1500 N")
	sim.release_campaign_crusher()
	check(sim.get_fabricator(fab_id)["rock_proven_hard"].values().has(true), "the rock stays proven hard")
	t.chosen_id = ""
	t.refresh()

## Alternate probe recharges and bot work until done (bots draw the probe
## down to its 20 kJ floor while they charge).
func work_until(eye: Node, done: Callable) -> bool:
	for i in 12:
		if done.call():
			return true
		recharge(eye, 100000.0)
		eye.route_optical_power(false)
		if run_until(eye, done, 900.0):
			return true
	return done.call()

# Fix_It slice 2: the damaged arm is repaired with hard-rock bearings, then
# braces the wreck so arm jobs take two thirds of the time.
func arm_checks(eye: Node) -> void:
	var sim = eye.sim
	var t = eye.terminal
	var panel = t.recovery
	var fab_id: String = CrashSite.FAB["id"]
	var cache_id: String = CrashSite.CACHE["id"]
	var bot_id: String = CrashSite.BOT["id"]
	var repair_step := func() -> Dictionary:
		var s: Dictionary = t.snapshot()
		for e in Planner.recommend(s):
			if e["id"] == "arm":
				return Plan.for_item(e, s)["steps"][-1]
		return {}
	check(eye.route_optical_power(true), "optics on for the arm repair")
	# The first bot hauls the bearing rock if the second bot used it up.
	if panel.fab_request_blocker("fabricate", "starboard-arm").contains("in the cache"):
		check(repair_step.call()["state"] == Plan.BLOCKED and String(repair_step.call()["note"]).contains("in the cache"), "the plan says the repair waits for rock")
		recharge(eye, 60000.0)
		sim.set_bot_working(bot_id, true)
		eye.route_optical_power(false)
		check(run_until(eye, func(): return float(panel.station_info()["rock_cache_kg"].get(panel.fab_rock("starboard-arm"), 0.0)) >= 2.0, 6000.0), "the bot hauls bearing rock: " + String(sim.get_bot(bot_id)["status"]))
		sim.set_bot_working(bot_id, false)
		check(run_until(eye, func(): return sim.get_bot(bot_id)["state"] == "docked", 600.0), "the bot parks")
	recharge(eye, 20000.0)
	panel.refresh()
	check(not panel.fab_arm_button.disabled and panel.fab_arm_button.visible, "arm repair offered: " + panel.fab_arm_button.tooltip_text)
	var ready: Dictionary = repair_step.call()
	check(ready["title"] == "Repair or replace the damaged arm" and ready["state"] == Plan.NEXT and ready.get("module") == "Recovery", "Engineering offers the repair: %s" % ready)
	t.show_module("Fix_It")
	t.refresh()
	check(t.fix_it.findings.any(func(f): return f["id"] == "upgrade:starboard-arm" and f["title"] == "Repair the damaged arm"), "Fix_It advises the repair")
	check(not eye.brace_arm.visible, "no working starboard arm drawn yet")
	var before: String = eye.capture_opening_checkpoint()
	var stock: float = float(sim.get_cache(cache_id)["stored_kg"])
	var pass_s: float = float(sim.get_outcrop(CrashSite.OUTCROP["id"])["drill_seconds"])
	panel.fab_arm_button.pressed.emit()
	check(run_until(eye, func(): return bool(sim.get_fabricator(fab_id)["starboard_arm"]) and panel.state != "cutting", 400.0), "the arm is repaired: " + panel.message)
	check(panel.message.contains("a third less time"), "result names the gain: " + panel.message)
	check(is_equal_approx(float(sim.get_cache(cache_id)["stored_kg"]), stock - 2.0), "2.0 kg of rock used")
	eye.step(0.2)
	check(eye.brace_arm.visible and not eye.brace_arm.planted, "the repaired arm is drawn, folded while idle")
	check(preload("res://earned_eye/probe_plan.gd").read(eye)["arms"][1].begins_with("Two arms of four"), "the Hardware drawing counts the repaired arm")
	check(absf(float(sim.get_outcrop(CrashSite.OUTCROP["id"])["drill_seconds"]) - pass_s * 2.0 / 3.0) < 0.01, "a drill pass is reported a third shorter")
	panel.refresh()
	check(not panel.fab_arm_button.visible and panel.fab_status.text.contains("Starboard arm: repaired"), "Recovery shows the arm repaired")
	check(repair_step.call()["state"] == Plan.DONE, "Engineering marks the repair done")
	# A real arm job is measurably faster and costs the same energy.
	recharge(eye, 20000.0)
	panel.refresh()
	check(not panel.portion_button.disabled, "a test portion can be prepared: " + panel.portion_button.tooltip_text)
	panel.bank_portion.button_pressed = false
	panel.portion_button.pressed.emit()
	check(run_until(eye, func(): return sim.get_outcrop_job().get("kind", "") == "portion", 120.0), "portion job starts: " + panel.message)
	eye.step(0.05)
	check(eye.brace_arm.planted, "the arm plants its foot during the job")
	var t0: int = sim.get_tick()
	check(run_until(eye, func(): return sim.get_outcrop_job().is_empty(), 60.0), "portion finished: " + panel.message)
	var took: float = float(sim.get_tick() - t0) / 1000000.0
	check(took > 12.0 and took < 14.0, "a 20 s job took %.1f s" % took)
	# Saves: the repair persists, an older save loads unrepaired, a forged one fails.
	var fixed: String = eye.capture_opening_checkpoint()
	check(not fixed.is_empty() and eye.restore_opening_checkpoint(before) and not bool(sim.get_fabricator(fab_id)["starboard_arm"]), "a save from before the repair loads unrepaired")
	check(eye.restore_opening_checkpoint(fixed) and bool(sim.get_fabricator(fab_id)["starboard_arm"]), "the repair persists")
	var forged: Dictionary = JSON.parse_string(JSON.parse_string(fixed)["native"])
	for r in forged["probes"][0]["specimen_provenance"]:
		r["crush_trials"] = []
	check(not ClassDB.instantiate("EverwardSim").load_json(JSON.stringify(forged)), "a repaired arm without hard rock is rejected")
