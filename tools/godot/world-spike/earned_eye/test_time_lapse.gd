extends SceneTree
## Time-lapse (docs/TIME_LAPSE_MK1.md): time runs faster, nothing else changes.
const VisualQuality = preload("res://earned_eye/visual_quality.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("TIME_LAPSE_FAIL ", label)

func _initialize() -> void:
	run.call_deferred()

func press(eye: Node, key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	eye._unhandled_key_input(event)

func run() -> void:
	var noon := VisualQuality.sun_rotation(0.0)
	check(noon.is_equal_approx(Vector3(deg_to_rad(-27.0), deg_to_rad(-42.0), 0.0)), "noon keeps the sun where the opening was composed")
	check(absf(VisualQuality.sun_rotation(150.0).x) < 0.001 and absf(VisualQuality.sun_rotation(450.0).x) < 0.001, "the sun meets the horizon as the native light ends and begins")
	check(VisualQuality.sun_rotation(300.0).x > 0.3, "the sun is below the ground at midnight")
	var jump := 0.0
	for i in range(1200):
		jump = maxf(jump, VisualQuality.sun_rotation(i*0.5).distance_to(VisualQuality.sun_rotation((i+1)*0.5)))
	check(jump < deg_to_rad(0.7), "the sun never jumps: %.3f" % rad_to_deg(jump))

	var eye: Node = load("res://earned_eye/awakening.tscn").instantiate()
	eye.running = false
	root.add_child(eye)
	for i in range(3):
		await process_frame
	eye.terminal.menu.hide()
	eye._refresh()
	var dark: int = eye.sim.get_tick()
	press(eye, KEY_T)
	check(not eye.time_lapse.active and eye.sim.get_tick() == dark, "a blind probe cannot watch")
	eye.set_survival_circuit(2, true)
	eye.step(0.25)
	eye.route_optical_power(true)
	eye.step(0.25)
	check(eye.eye_online, "the eye opens")
	var loads: PackedFloat64Array = eye.sim.get_power_allocations()
	press(eye, KEY_T)
	check(eye.time_lapse.active and eye.eye_online, "T starts it with the picture on: "+eye.last_command)
	check(is_equal_approx(eye.survival_energy()["load_w"], eye.time_lapse.EYE_W), "only the resting eye draws power")
	var from: int = eye.sim.get_tick()
	for i in range(90):
		eye.step(1.0/30.0)
	var passed: float = (eye.sim.get_tick()-from)/1_000_000.0
	check(passed > 100.0 and passed < 181.0, "three seconds pass as minutes: %.1f" % passed)
	check(eye.status.text.contains("times faster"), "the screen says so")
	check(not eye.world_sun.rotation.is_equal_approx(noon), "the sun has moved")
	press(eye, KEY_W)
	check(not eye.time_lapse.active and eye.sim.get_power_allocations() == loads, "any key stops it and restores the circuits")
	check(eye.held_drive.is_empty(), "the key that stops it does nothing else")
	var resumed: int = eye.sim.get_tick()
	eye.step(0.1)
	check(absi(eye.sim.get_tick()-resumed-100000) < 20000, "time is normal again")
	# Left alone it always ends by itself: at the battery target or its floor.
	press(eye, KEY_T)
	var guard := 0
	while eye.time_lapse.active and guard < 40000:
		eye.step(0.1)
		guard += 1
	check(not eye.time_lapse.active and eye.last_command.begins_with("Time-lapse stopped"), "it ends by itself: "+eye.last_command)
	check(eye.sim.get_stored_energy_j() > 0.0, "it never drains the battery")
	print("TIME_LAPSE_GODOT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
