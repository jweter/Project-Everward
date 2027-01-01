extends SceneTree
## Test-only adversarial player. Every case gets a new real awakening scene.
## Later-state inputs are the repository's checked-in test fixtures, never a
## player save. The seed changes case/refusal ordering, not simulation state.
const Scene = preload("res://earned_eye/awakening.tscn")
const CrashSite = preload("res://earned_eye/crash_site.gd")
const CASES := ["prerequisites", "cut_interrupt", "factory_lab", "storage_pressure", "worker_conflict", "power_loss", "orbit_guard"]
const BOT := "crash-bot-01"
const FAB := "crash-fab-a"
const CACHE := "crash-cache-a"
const ROCK := "crash-outcrop-b"
var eye: Node
var rng := RandomNumberGenerator.new()
var checks := 0
var failures := 0
var case_id := ""
var environment_error := ""

func _initialize() -> void:
	run.call_deferred()

func emit(kind: String, values: Dictionary) -> void:
	var record := values.duplicate()
	record["event"] = kind
	print("CHAOS_ADVERSARIAL ", JSON.stringify(record))

func admit(args: PackedStringArray) -> Dictionary:
	var sandbox := ""
	var seed_text := ""
	for arg in args:
		if arg.begins_with("--sandbox=") and sandbox.is_empty():
			sandbox = arg.substr(10).replace("\\", "/").simplify_path()
		elif arg.begins_with("--seed=") and seed_text.is_empty():
			seed_text = arg.substr(7)
		else:
			return {}
	if sandbox.is_empty() or not sandbox.is_absolute_path() or not seed_text.is_valid_int():
		return {}
	var seed := int(seed_text)
	if seed < 0 or seed > 2147483647:
		return {}
	var actual := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	if OS.get_name() == "Windows":
		actual = actual.to_lower()
		sandbox = sandbox.to_lower()
	if not actual.begins_with(sandbox + "/") or FileAccess.get_file_as_string(sandbox.path_join(".everward-chaos-adversarial")) != "everward.chaos-adversarial/1\n":
		return {}
	if FileAccess.file_exists("user://genesis-opening-v1.json") or (DirAccess.dir_exists_absolute("user://saves") and not DirAccess.get_files_at("user://saves").is_empty()):
		return {}
	return {"seed": seed}

func ordered(items: Array) -> Array:
	var out := items.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var previous: Variant = out[i]
		out[i] = out[j]
		out[j] = previous
	return out

func begin(id: String) -> void:
	emit("attempt", {"case": case_id, "id": id, "tick": eye.sim.get_tick()})

func finish_check(id: String, ok: bool, detail: String = "") -> bool:
	checks += 1
	if not ok:
		failures += 1
	emit("result", {"case": case_id, "id": id, "ok": ok, "detail": detail,
		"tick": eye.sim.get_tick(), "energy_j": eye.sim.get_stored_energy_j(),
		"storage_kg": eye.sim.get_storage_used_kg()})
	return ok

func spawn(fixture: String = "") -> bool:
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	await process_frame
	await process_frame
	if not eye.ready_for_boot:
		environment_error = "native opening unavailable"
		return false
	if not fixture.is_empty():
		var path := "res://earned_eye/" + fixture + "_save.json"
		if not FileAccess.file_exists(path) or not eye.sim.load_json(FileAccess.get_file_as_string(path)):
			environment_error = "bundled fixture unavailable: " + fixture
			return false
	return true

func press(code: Key, down: bool = true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	eye._unhandled_key_input(event)

func wait_until(done: Callable, seconds: float, dt: float = 0.25) -> bool:
	for i in range(int(ceil(seconds / dt))):
		if done.call():
			return true
		eye.step(dt)
	return done.call()

# Refusals below are synchronous; no native simulation tick is advanced.
func protected_state() -> Dictionary:
	return {"position": eye.sim.get_position(), "tick": eye.sim.get_tick(),
		"energy": eye.sim.get_stored_energy_j(), "storage": eye.sim.get_storage_used_kg(),
		"bit": eye.sim.get_fitted_drill_bit(), "job": eye.sim.get_outcrop_job(),
		"flight": eye.sim.get_departure(), "hop": eye.sim.get_hop()}

func prerequisites() -> void:
	var refusals := {
		"premature_launch": func(): return eye.sim.start_departure(),
		"premature_hop": func(): return eye.sim.start_hop(1, 5.0),
		"ground_without_drive": func(): return eye.sim.start_ground_trial(1),
		"drill_without_bit": func(): return eye.sim.start_drill_pass(0, CrashSite.OUTCROP["id"]),
		"fabricate_without_bench": func(): return eye.sim.start_fabricate(0, FAB, "sample-changer", ROCK),
		"lab_without_changer": func(): return eye.sim.set_lab_fetch(true),
		"missing_worker": func(): return eye.sim.set_worker_orders("missing-worker", 5.0, true, 40000.0),
		"dock_on_ground": func(): return eye.sim.start_docking()}
	for id in ordered(refusals.keys()):
		begin(id)
		var before := protected_state()
		var accepted: bool = refusals[id].call()
		finish_check(id, not accepted and protected_state() == before, "refusal leaves native position, energy, inventory, job and flight unchanged")

func cut_interrupt() -> void:
	var panel = eye.terminal.recovery
	var id: String = CrashSite.OUTCROP["id"]
	begin("start_cut")
	eye.route_optical_power(true)
	panel.refresh()
	panel.outcrop_button.pressed.emit()
	if not finish_check("start_cut", wait_until(func(): return panel.state == "cutting", 120.0, 0.05)
			and bool(eye.sim.get_outcrop(id).get("cutting", false)), panel.message):
		return
	begin("busy_save_and_duplicate")
	var before: Dictionary = eye.sim.get_outcrop(id)
	var energy: float = eye.sim.get_stored_energy_j()
	var stored: float = eye.sim.get_storage_used_kg()
	var p: Array = CrashSite.OUTCROP["native"]
	var duplicate: bool = eye.sim.start_outcrop_cut(0, id, p[0], p[1], p[2])
	var saved: String = eye.terminal.saves.library.save("CHAOS invalid busy save")
	finish_check("busy_save_and_duplicate", not duplicate and saved.is_empty()
		and eye.sim.save_json().is_empty() and eye.terminal.saves.library.entries().is_empty()
		and eye.sim.get_stored_energy_j() == energy and eye.sim.get_outcrop(id) == before,
		"duplicate work and save during cut are refused without spending again")
	begin("cancel_no_credit")
	panel.outcrop_cancel_button.pressed.emit()
	var after: Dictionary = eye.sim.get_outcrop(id)
	if not finish_check("cancel_no_credit", panel.state == "idle" and not after["cutting"]
		and after["cuts"] == before["cuts"] and after["remaining_kg"] == before["remaining_kg"]
		and after["loose_chip"] == before["loose_chip"] and eye.sim.get_storage_used_kg() == stored
		and eye.sim.get_stored_energy_j() == energy and "not refunded" in eye.sim.get_last_outcrop_result(),
		"cancelled cut creates no sample, debit or refilled battery"):
		return
	begin("retry_one_cut")
	panel.outcrop_button.pressed.emit()
	var completed := wait_until(func(): return panel.state == "cutting", 60.0, 0.05)
	completed = completed and wait_until(func(): return panel.state == "idle", 60.0, 0.05)
	after = eye.sim.get_outcrop(id)
	finish_check("retry_one_cut", completed and after["cuts"] == int(before["cuts"]) + 1
		and is_equal_approx(float(before["remaining_kg"]) - float(after["remaining_kg"]), 0.1)
		and not String(after["loose_chip"]).is_empty() and eye.sim.get_storage_used_kg() == stored,
		"one retry makes exactly one loose chip, not duplicate inventory")

func factory_lab() -> void:
	var panel = eye.terminal.recovery
	eye.set_survival_circuit(2, true)
	eye.set_survival_circuit(3, true)
	eye.step(0.05)
	eye.route_optical_power(true)
	eye.terminal.show_module("Recovery")
	eye.terminal.refresh_module()
	begin("start_fabrication")
	var ready := wait_until(func(): return panel.fab_request_blocker("fabricate", "sample-changer").is_empty(), 400.0, 1.0)
	if ready:
		panel.start_fab_job("fabricate", "sample-changer")
		ready = wait_until(func(): return eye.sim.get_outcrop_job().get("kind", "") == "fabricate", 120.0, 0.25)
	if not finish_check("start_fabrication", ready, panel.message):
		return
	begin("busy_fabrication")
	var job: Dictionary = eye.sim.get_outcrop_job()
	var cache: Dictionary = eye.sim.get_cache(CACHE)
	var power: float = eye.sim.get_stored_energy_j()
	var rock: String = panel.fab_rock("sample-changer")
	var duplicate: bool = eye.sim.start_fabricate(0, FAB, "sample-changer", rock)
	finish_check("busy_fabrication", not duplicate and eye.sim.get_outcrop_job() == job
		and eye.sim.get_cache(CACHE) == cache and eye.sim.get_stored_energy_j() == power,
		"second request cannot prepay or replace the active manufacturing job")
	begin("cancel_fabrication")
	panel.outcrop_cancel_button.pressed.emit()
	if not finish_check("cancel_fabrication", eye.sim.get_outcrop_job().is_empty()
		and not eye.sim.get_fabricator(FAB).get("sample_changer", false)
		and eye.sim.get_cache(CACHE) == cache and eye.sim.get_stored_energy_j() == power,
		"cancelled fabrication consumes no rock, creates no upgrade and does not refund energy"):
		return
	begin("restart_fabrication")
	# Let the panel settle its native cancellation and re-evaluate the recipe.
	eye.step(0.05)
	ready = wait_until(func(): return panel.fab_request_blocker("fabricate", "sample-changer").is_empty(), 400.0, 1.0)
	if ready:
		panel.start_fab_job("fabricate", "sample-changer")
		ready = wait_until(func(): return bool(eye.sim.get_fabricator(FAB).get("sample_changer", false)), 1000.0)
	if not finish_check("restart_fabrication", ready and not eye.sim.get_laboratory().is_empty(), panel.message):
		return
	begin("stop_lab_orders")
	var ordered_ok: bool = eye.sim.set_lab_test("inspect", true) and eye.sim.set_lab_fetch(true) and eye.sim.set_laboratory_working(true)
	var active: Dictionary = eye.sim.get_laboratory()
	var stop_ok: bool = eye.sim.set_lab_cut(false) and eye.sim.set_laboratory_working(false)
	var stopped: Dictionary = eye.sim.get_laboratory()
	eye.share_the_lab()
	eye.sim.advance_ticks(1_000_000)
	var later: Dictionary = eye.sim.get_laboratory()
	finish_check("stop_lab_orders", ordered_ok and active.get("cut", false) and active.get("fetch", false)
		and stop_ok and not stopped.get("cut", true) and not stopped.get("fetch", true)
		and not later.get("working", true) and later.get("reports") == stopped.get("reports"),
		"disabling lab cutting also clears fetching; stopped program files no new report")

func storage_pressure() -> void:
	begin("fill_cache")
	var data: Dictionary = eye.sim.get_cache(CACHE)
	if data.is_empty():
		finish_check("fill_cache", false, "fixture cache missing")
		return
	var room: float = float(data["capacity_kg"]) - float(data["stored_kg"])
	var fill: bool = room >= 0.1 and eye.sim.receive_parcel("chaos-fill", "bulk:" + ROCK, room)
	var full: Dictionary = eye.sim.get_cache(CACHE)
	if not finish_check("fill_cache", fill and is_equal_approx(float(full["stored_kg"]), float(full["capacity_kg"])), "local native parcel fills cache, no network"):
		return
	begin("refuse_overflow")
	var accepted: bool = eye.sim.receive_parcel("chaos-overflow", "bulk:" + ROCK, 0.5)
	finish_check("refuse_overflow", not accepted and "no room" in eye.sim.get_receive_blocker("chaos-overflow", "bulk:" + ROCK, 0.5)
		and eye.sim.get_cache(CACHE) == full, "overflow is refused without changing storage")
	begin("duplicate_delivery")
	finish_check("duplicate_delivery", eye.sim.receive_parcel("chaos-fill", "bulk:" + ROCK, room)
		and eye.sim.get_cache(CACHE) == full, "repeated delivery is acknowledged without duplicate mass")
	begin("recover_capacity")
	var sent: bool = eye.sim.send_parcel("chaos-send", "chaos-peer", "bulk:" + ROCK, 1.0) and eye.sim.settle_parcel("chaos-send", true)
	var retry: bool = eye.sim.receive_parcel("chaos-overflow", "bulk:" + ROCK, 0.5)
	var after: Dictionary = eye.sim.get_cache(CACHE)
	finish_check("recover_capacity", sent and retry and is_equal_approx(float(after["stored_kg"]), float(full["stored_kg"]) - 0.5),
		"making room permits the previously refused delivery exactly once")

func worker_conflict() -> void:
	eye.set_survival_circuit(2, true)
	eye.step(0.05)
	eye.route_optical_power(true)
	eye.terminal.show_module("Workers")
	eye.terminal.refresh_module()
	begin("reject_worker_order")
	var previous: Dictionary = eye.sim.get_worker_orders(BOT)
	var rejected: bool = not eye.sim.set_worker_orders(BOT, -1.0, true, 40000.0)
	finish_check("reject_worker_order", not previous.is_empty() and rejected and eye.sim.get_worker_orders(BOT) == previous, "invalid demand cannot replace valid orders")
	begin("capture_worker")
	var card: Dictionary = eye.terminal.workers.cards[BOT]
	card["wheel"].pressed.emit()
	var probe: PackedFloat64Array = eye.sim.get_position()
	if not finish_check("capture_worker", eye.worker_view.driving() and eye.worker_view.info["id"] == BOT and not eye.terminal.menu.visible, "remote takes only the selected worker"):
		return
	begin("conflicting_keys_menu")
	for code in ordered([KEY_W, KEY_S, KEY_A, KEY_D]):
		press(code)
	# Opening the terminal during contradictory movement must relinquish input.
	press(KEY_TAB)
	eye.terminal.menu.show()
	eye.step(0.05)
	finish_check("conflicting_keys_menu", eye.worker_view.held.is_empty() and eye.sim.get_position() == probe, "terminal clears worker keys; the probe has not moved")
	begin("blind_control_refused")
	eye.terminal.menu.hide()
	# Exercise loss of optics while both native control and a held input are live.
	press(KEY_W)
	var captured: bool = eye.worker_view.driving() and eye.worker_view.info.get("id", "") == BOT \
		and eye.sim.get_driven_worker().get("id", "") == BOT and eye.worker_view.held.has(KEY_W)
	var disconnected: bool = eye.route_optical_power(false)
	eye.step(0.05)
	var released: bool = not eye.eye_online and not eye.worker_view.driving() \
		and eye.worker_view.held.is_empty() and eye.sim.get_driven_worker().is_empty()
	var refused: bool = not eye.worker_view.next()
	finish_check("blind_control_refused", captured and disconnected and released and refused \
		and not eye.worker_view.driving() and eye.sim.get_position() == probe,
		"disconnecting optics during active held input releases native and UI control; blind recapture is refused")

func power_loss() -> void:
	begin("depleted_fixture")
	# Only edit a disposable in-memory checkpoint to create the boundary.
	var data: Variant = JSON.parse_string(eye.sim.save_json())
	if not data is Dictionary:
		finish_check("depleted_fixture", false, "fresh native save unavailable")
		return
	var p: Dictionary = data["probes"][0]["probe"]
	p["stored_energy_j"] = 0.0
	p["is_energy_depleted"] = true
	for field in ["sensors", "propulsion", "computation", "thermal"]:
		p["power_allocated_" + field + "_w"] = 0.0
	var loaded: bool = eye.sim.load_json(JSON.stringify(data))
	if not finish_check("depleted_fixture", loaded and eye.sim.get_stored_energy_j() == 0.0, "validated zero-energy fixture"):
		return
	begin("no_free_optics")
	var storage: float = eye.sim.get_storage_used_kg()
	eye.route_optical_power(true)
	finish_check("no_free_optics", not eye.eye_online and eye.sim.get_stored_energy_j() == 0.0
		and eye.sim.get_storage_used_kg() == storage, "zero energy cannot make the eye operational or grant inventory")
	begin("hibernate_isolation")
	var asleep: bool = eye.hibernate()
	eye.sim.advance_ticks(5_000_000)
	var loads: PackedFloat64Array = eye.sim.get_power_allocations()
	finish_check("hibernate_isolation", asleep and loads == PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
		and eye.sim.get_stored_energy_j() >= 0.0 and eye.sim.get_stored_energy_j() <= eye.sim.get_energy_capacity_j(),
		"passive recharge keeps workloads off and reserve bounded")

func orbit_guard() -> void:
	eye.route_optical_power(true)
	eye.terminal.menu.hide()
	eye.step(0.1)
	begin("orbit_fixture")
	if not finish_check("orbit_fixture", eye.sim.get_departure().get("in_orbit", false) and not eye.flying_free.is_empty(), "native orbit fixture active"):
		return
	if eye.departure_view.asking():
		eye.departure_view.stay.pressed.emit()
	begin("relaunch_refused")
	var before: Dictionary = protected_state()
	var rejected: bool = not eye.sim.start_departure()
	finish_check("relaunch_refused", rejected and protected_state() == before, "a second launch must not consume gas or leave orbit")
	begin("brake_in_orbit")
	press(KEY_SPACE)
	eye.step(0.1)
	press(KEY_SPACE, false)
	finish_check("brake_in_orbit", eye.sim.get_departure().get("in_orbit", false), "Space is flight control, not surface restore")
	begin("milestone_review")
	press(KEY_B)
	var review: bool = eye.departure_view.asking() and eye.sim.get_departure().get("in_orbit", false)
	if eye.departure_view.asking():
		eye.departure_view.stay.pressed.emit()
	finish_check("milestone_review", review and eye.sim.get_departure().get("in_orbit", false), "B opens the record; staying never returns to ground")

func run() -> void:
	var args := admit(OS.get_cmdline_user_args())
	if args.is_empty():
		printerr("CHAOS_ADVERSARIAL_REFUSED invalid seed, flags or isolated home")
		quit(2)
		return
	rng.seed = args["seed"]
	root.size = Vector2i(960, 540)
	emit("start", {"seed": args["seed"], "case_count": CASES.size()})
	var fixtures := {"factory_lab": "team", "storage_pressure": "team", "worker_conflict": "workers", "orbit_guard": "orbit"}
	var complete := 0
	for id in ordered(CASES):
		case_id = id
		if not await spawn(fixtures.get(id, "")):
			break
		emit("case_start", {"case": id})
		var before := failures
		match id:
			"prerequisites": prerequisites()
			"cut_interrupt": cut_interrupt()
			"factory_lab": factory_lab()
			"storage_pressure": storage_pressure()
			"worker_conflict": worker_conflict()
			"power_loss": power_loss()
			"orbit_guard": orbit_guard()
		emit("case_end", {"case": id, "failures": failures - before})
		complete += 1
		eye.queue_free()
		await process_frame
		eye = null
	if not environment_error.is_empty():
		printerr("CHAOS_ADVERSARIAL_REFUSED " + environment_error)
		quit(2)
		return
	emit("end", {"cases": complete, "checks": checks, "failures": failures})
	quit(0 if failures == 0 else 1)
