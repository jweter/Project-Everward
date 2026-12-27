extends SceneTree
## Desktop playtest scenarios for the Godot game as it exists: the earned-eye
## opening (res://earned_eye/awakening.tscn), where the probe wakes blind and
## cannot move until it earns a ground drive. Replaces the Unreal-era
## free-flight scenarios in the default suite (owner, 2026-12-21).
##
##   --controltest   every key the opening binds, pressed through the real
##                   input path, each with the effect it must have.
##   --exploretest   seeded random play (keys, terminal screens, buttons,
##                   waiting) with invariants checked after every action.
##                   --seed=N --steps=K make the run reproducible.
##
## Both run as plain headless tests, or as playtest modes with
## `--playtest=<mode> --out=<dir>`.
const Scene = preload("res://earned_eye/awakening.tscn")
const PlaytestEvidence = preload("res://earned_eye/playtest_evidence.gd")
const PlanChecks = preload("res://earned_eye/engineering_plan_checks.gd")

var checks := 0
var failures := 0
var playtest: RefCounted
var mode := ""
var eye: Node
var t: CanvasLayer
var r: VBoxContainer
var start_position := PackedFloat64Array()
var trace: Array[String] = []

func check(ok: bool, label: String) -> bool:
	checks += 1
	if playtest != null:
		playtest.check(label, ok)
	if not ok:
		failures += 1
		printerr("PLAYTEST_CONTROLS_FAIL " + label)
	return ok

func _initialize() -> void:
	call_deferred("run")

func settle() -> void:
	await process_frame
	await process_frame

func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	Input.parse_input_event(e)
	await settle()
	var up := InputEventKey.new()
	up.keycode = code
	up.pressed = false
	Input.parse_input_event(up)
	await settle()

func wait(seconds: float) -> void:
	var steps := int(ceil(seconds / 0.25))
	for i in steps:
		eye.step(0.25)
	await settle()

func allocation(index: int) -> float:
	return float(eye.sim.get_power_allocations()[index])

func run() -> void:
	var args := OS.get_cmdline_user_args()
	mode = "exploretest" if "--exploretest" in args else "controltest"
	playtest = PlaytestEvidence.open(mode)
	if playtest != null and not String(playtest.refused).is_empty():
		quit(2)
		return
	root.size = Vector2i(960, 540)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	await settle()
	if playtest != null:
		playtest.evidence.sim_tick = func(): return eye.sim.get_tick() if eye.ready_for_boot else -1
		playtest.precondition("native opening initialized", eye.ready_for_boot, "actual awakening scene")
	if not check(eye.ready_for_boot, "the opening boots the native simulation"):
		return finish()
	t = eye.terminal
	r = t.recovery
	start_position = eye.sim.get_position()
	if mode == "exploretest":
		await explore(args)
	else:
		await controls()
	finish()

func finish() -> void:
	if playtest != null:
		if mode == "exploretest":
			playtest.evidence.report["trace"] = trace
		playtest.finish(0 if failures == 0 else 1)
	print("PLAYTEST_", mode.to_upper(), "_", "PASS" if failures == 0 else "FAIL", " checks=", checks)
	if eye != null:
		eye.queue_free()
	quit(0 if failures == 0 else 1)

func immobile(label: String) -> bool:
	var p: PackedFloat64Array = eye.sim.get_position()
	var drive: float = float(eye.survival_energy().get("drive_force_n", 0.0))
	return check(drive > 0.0 or (p.size() == start_position.size() and p == start_position), "no ground drive, so the probe has not moved: " + label)

## Every key the opening binds, in the order a player meets it.
func controls() -> void:
	# The probe wakes blind with the onboard computer open and no way to move.
	check(t.menu.visible and not eye.eye_online, "wakes blind with the onboard computer open")
	check(eye.sim.get_storage_used_kg() == 0.0, "starts with nothing in storage")
	t.show_module("Power")
	t.refresh()
	check(t.forward_button.disabled and t.reverse_button.disabled, "Power: forward and reverse are unavailable before a drive exists")
	check(t.turn_left_button.disabled and t.turn_right_button.disabled and t.square_button.disabled, "Power: turning is unavailable before a drive exists")
	immobile("opening")
	# N does nothing while blind.
	await key(KEY_N)
	check(r.selected == 0, "N selects nothing while blind")
	# O restores optics (the same native request as the Restore eye button).
	await key(KEY_O)
	check(allocation(0) > 0.0 and eye.eye_online, "O powers the optical head and the first image appears")
	# X isolates optics again, O brings them back.
	await key(KEY_X)
	check(allocation(0) == 0.0 and not eye.eye_online, "X disconnects optical power and the image goes dark")
	await key(KEY_O)
	check(eye.eye_online, "O restores the eye a second time")
	# The drive keys explain themselves until a drive is installed.
	if t.menu.visible:
		await key(KEY_TAB)
	for code in [KEY_W, KEY_S, KEY_A, KEY_D]:
		eye.last_command = ""
		await key(code)
		check(eye.status.text.contains("install the ground drive"), "drive keys say what is missing")
	immobile("drive keys without a drive")
	# Tab toggles the onboard computer.
	if t.menu.visible:
		await key(KEY_TAB)
	check(not t.menu.visible, "Tab closes the onboard computer")
	await key(KEY_TAB)
	check(t.menu.visible, "Tab reopens the onboard computer")
	await key(KEY_TAB)
	# F5 opens the save games from the optical feed, without saving anything itself.
	var save_count: int = t.saves.library.entries().size()
	await key(KEY_F5)
	check(t.menu.visible and t.active_module == "Saves" and t.saves.library.entries().size() == save_count, "F5 opens the save games and writes nothing")
	await key(KEY_TAB)
	# V switches the camera between forward and work framing, without spending time or energy.
	var clock: int = eye.sim.get_tick()
	var charge: float = eye.sim.get_stored_energy_j()
	var view: bool = eye.work_view
	await key(KEY_V)
	check(eye.work_view != view, "V switches forward and work view")
	await key(KEY_V)
	check(eye.work_view == view and eye.sim.get_tick() == clock and eye.sim.get_stored_energy_j() == charge, "V back again; no time or energy used")
	# M toggles the opt-in sound; the game starts silent.
	var cues = eye.interface_cues
	var sound: bool = cues.enabled
	await key(KEY_M)
	check(cues.enabled != sound, "M toggles sound")
	await key(KEY_M)
	check(cues.enabled == sound, "M toggles sound back")
	# N cycles the local specimen target once the eye works.
	# The guide has already aimed at the rock it asks for, so only the change counts.
	var aimed: int = r.selected
	await key(KEY_N)
	check(r.selected != aimed, "N moves the optical target to the next local specimen")
	await key(KEY_N)
	check(r.selected != 1, "N moves on again")
	while r.selected != 0:
		r.cycle_local()
	# G starts the real arm recovery and switches to the work view.
	var stored: float = eye.sim.get_storage_used_kg()
	await key(KEY_G)
	check(r.state != "idle" and eye.work_view, "G starts recovering the selected specimen in work view")
	for i in 600:
		eye.step(0.25)
		if r.state in ["complete", "blocked"]:
			break
	await settle()
	check(r.state == "complete" and eye.sim.get_storage_used_kg() > stored, "the arm delivers the specimen into storage: " + r.message)
	immobile("after a recovery")
	# H hibernates: every powered workload is suspended for passive recharge.
	await key(KEY_H)
	check(allocation(0) == 0.0 and allocation(2) == 0.0 and allocation(3) == 0.0, "H suspends optics, computer and thermal loads")
	check(bool(eye.survival_energy().get("hibernate", false)), "hibernation is reported by the simulation")
	await wait(5.0)
	# C restarts the computer; circuits never restart by themselves.
	check(allocation(2) == 0.0, "the computer stays off until asked")
	await key(KEY_C)
	check(allocation(2) > 0.0, "C restarts the computer")
	await key(KEY_O)
	check(eye.eye_online, "O brings the eye back after hibernation")
	immobile("after hibernation")
	# The plans the player follows are sound at the end of the scenario.
	t.refresh()
	var problems: Array[String] = PlanChecks.audit(t.snapshot())
	check(problems.is_empty(), "every Engineering plan is sound: " + "; ".join(problems))
	var save: String = eye.sim.save_json()
	check(not save.is_empty() and eye.sim.load_json(save) and eye.sim.save_json() == save, "the game saves and reloads after the scenario")

## Seeded random play with invariants after every action.
func explore(args: PackedStringArray) -> void:
	var seed := 1
	var steps := 24
	for a in args:
		if a.begins_with("--seed="):
			seed = int(a.substr(7))
		elif a.begins_with("--steps="):
			steps = clampi(int(a.substr(8)), 1, 200)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var modules := ["Fix_It","Engineering","Power","Recovery","Research","Observe","Hardware","Knowledge","Materials","Diagnostics"]
	var actions := ["O","X","V","M","H","C","N","G","Tab","module","guidance","acquire","wait","wait"]
	var capacity: float = eye.sim.get_energy_capacity_j()
	var stored: float = eye.sim.get_storage_used_kg()
	var plan_problems := 0
	for i in steps:
		var action: String = actions[rng.randi_range(0, actions.size() - 1)]
		var detail := action
		match action:
			"O": await key(KEY_O)
			"X": await key(KEY_X)
			"V": await key(KEY_V)
			"M": await key(KEY_M)
			"H": await key(KEY_H)
			"C": await key(KEY_C)
			"N": await key(KEY_N)
			"G": await key(KEY_G)
			"Tab": await key(KEY_TAB)
			"module":
				var m: String = modules[rng.randi_range(0, modules.size() - 1)]
				t.show_module(m)
				detail += " " + m
			"guidance":
				if not t.guidance_button.disabled:
					detail += " " + t.guidance_button.text
					t.guidance_button.pressed.emit()
			"acquire":
				t.show_module("Recovery")
				t.refresh()
				if not r.action.disabled:
					r.action.pressed.emit()
				else:
					detail += " (unavailable)"
			"wait":
				await wait(rng.randf_range(0.5, 6.0))
		eye.step(0.25)
		t.refresh()
		await settle()
		trace.append("%d %s tick=%d" % [i + 1, detail, eye.sim.get_tick()])
		var energy: float = eye.sim.get_stored_energy_j()
		var used: float = eye.sim.get_storage_used_kg()
		var ok := is_finite(energy) and energy >= 0.0 and energy <= capacity + 1e-6
		ok = ok and used >= stored - 1e-9 and used <= float(eye.sim.get_storage_capacity_kg()) + 1e-9
		check(ok, "step %d (%s): energy %.1f J within 0..%.1f, storage %.3f kg never lost" % [i + 1, detail, energy, capacity, used])
		stored = used
		immobile("step %d" % (i + 1))
		var problems: Array[String] = PlanChecks.audit(t.snapshot())
		if not problems.is_empty():
			plan_problems += 1
			check(false, "step %d (%s): Engineering plans sound: %s" % [i + 1, detail, "; ".join(problems)])
	# Let any recovery in flight finish, then the game must still save and reload.
	for i in 600:
		if r.state in ["idle","complete","blocked"]:
			break
		eye.step(0.25)
	await settle()
	var save: String = eye.sim.save_json()
	check(r.state in ["idle","complete","blocked"], "random play never leaves a recovery stuck mid-route: " + r.state)
	check(not save.is_empty() and eye.sim.load_json(save) and eye.sim.save_json() == save, "the game saves and reloads after random play (seed %d, %d steps)" % [seed, steps])
	check(plan_problems == 0, "Engineering plans stayed sound through %d random actions" % steps)
	print("PLAYTEST_EXPLORE_TRACE ", JSON.stringify(trace))
