extends "res://earned_eye/test_playtest_controls.gd"
## Development-only player. The parent supplies the same input route as the
## existing control/explore acceptance tests. No gameplay state is granted.
const MAX_STEPS := 200
const NORMAL := ["O", "close_menu", "G", "wait", "wait", "wait", "wait", "wait", "wait", "wait", "wait", "wait", "wait", "save", "H", "restore", "O"]
const REBEL := ["O", "X", "H", "C", "Tab", "V", "N", "G", "W", "S", "A", "D", "Space", "B", "save", "restore", "wait", "guidance"]
const KEYS := {"O": KEY_O, "X": KEY_X, "H": KEY_H, "C": KEY_C, "Tab": KEY_TAB, "V": KEY_V, "N": KEY_N, "G": KEY_G, "W": KEY_W, "S": KEY_S, "A": KEY_A, "D": KEY_D, "Space": KEY_SPACE, "B": KEY_B}
var saved_path := ""
var saved_tick := -1
var saves_made := 0
var restores := 0

func run() -> void:
	var profile := ""
	var seed := 1
	var steps := 24
	var sandbox := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--profile="): profile = arg.substr(10)
		elif arg.begins_with("--seed="): seed = int(arg.substr(7))
		elif arg.begins_with("--steps="): steps = int(arg.substr(8))
		elif arg.begins_with("--sandbox="): sandbox = arg.substr(10).replace("\\", "/").simplify_path()
	# Fail closed BEFORE instantiating the game. The launcher assigns a fresh
	# data home; never fall back to the player's real user:// directory.
	var actual := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	if sandbox.is_empty() or not sandbox.is_absolute_path() or not actual.to_lower().begins_with(sandbox.to_lower() + "/") or not profile in ["normal", "rebel"] or steps < 17 or steps > MAX_STEPS:
		printerr("CHAOS_REFUSED invalid profile, step budget or isolated data home")
		quit(2)
		return
	root.size = Vector2i(960, 540)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	await settle()
	if not eye.ready_for_boot:
		printerr("CHAOS_REFUSED native opening unavailable")
		quit(2)
		return
	t = eye.terminal
	r = t.recovery
	t.saves.library.dir = sandbox.path_join("saves")
	t.saves.library.legacy_path = sandbox.path_join("legacy.json")
	if not t.saves.library.entries().is_empty():
		printerr("CHAOS_REFUSED test saves already exist")
		quit(2)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	print("CHAOS_START ", JSON.stringify({"profile": profile, "seed": seed, "steps": steps}))
	for i in steps:
		var action: String = NORMAL[i % NORMAL.size()] if profile == "normal" else REBEL[rng.randi_range(0, REBEL.size() - 1)]
		# A rebellion begins with an explicit out-of-order attempt and a
		# recovery checkpoint; later choices are unconstrained by guidance.
		if profile == "rebel" and i < 6:
			action = ["Space", "W", "save", "H", "restore", "X"][i]
		var ticks := 60 if profile == "normal" else rng.randi_range(1, 12)
		print("CHAOS_ACTION ", JSON.stringify({"index": i, "action": action, "wait_ticks": ticks if action == "wait" else 0}))
		var result := "attempted"
		if KEYS.has(action):
			await key(KEYS[action])
		elif action == "close_menu":
			if t.menu.visible:
				await key(KEY_TAB)
			else:
				result = "already closed"
		elif action == "wait":
			for j in ticks:
				eye.step(0.25)
		elif action == "guidance":
			if not t.guidance_button.disabled:
				t.guidance_button.pressed.emit()
			else:
				result = "unavailable"
		elif action == "save":
			var path: String = t.saves.library.save("CHAOS checkpoint")
			if not path.is_empty():
				saved_path = path
				saved_tick = eye.sim.get_tick()
				saves_made += 1
				result = "saved"
			else:
				result = "refused"
		elif action == "restore":
			if not saved_path.is_empty():
				var restored: bool = t.saves.library.load_save(saved_path)
				check(restored and eye.sim.get_tick() == saved_tick, "isolated checkpoint restores its tick")
				if restored: restores += 1
				result = "restored" if restored else "failed"
			else:
				result = "no checkpoint"
		eye.step(0.25)
		t.refresh()
		await settle()
		var energy: float = eye.sim.get_stored_energy_j()
		var used: float = eye.sim.get_storage_used_kg()
		var capacity: float = eye.sim.get_energy_capacity_j()
		var storage_capacity: float = eye.sim.get_storage_capacity_kg()
		check(is_finite(energy) and energy >= 0.0 and energy <= capacity + 1e-6, "bounded energy at step %d" % i)
		check(is_finite(used) and used >= 0.0 and used <= storage_capacity + 1e-9, "bounded inventory at step %d" % i)
		print("CHAOS_RESULT ", JSON.stringify({"index": i, "result": result, "tick": eye.sim.get_tick(), "energy_j": energy, "storage_kg": used, "failures": failures}))
		if failures > 0: break
	if profile == "normal":
		check(eye.sim.get_storage_used_kg() > 0.0, "normal player collects a specimen")
		check(saves_made > 0 and restores > 0, "normal player saves and restores")
	print("CHAOS_END ", JSON.stringify({"checks": checks, "failures": failures, "saves": saves_made, "restores": restores}))
	eye.queue_free()
	quit(0 if failures == 0 else 1)
