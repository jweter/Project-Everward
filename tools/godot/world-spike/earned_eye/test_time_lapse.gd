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

## A bake or a cut would be lost if the probe went to sleep in the middle of it.
class BusySim:
	var bake := false
	var cut := ""
	var scan := false
	func is_scanning() -> bool: return scan
	func get_outcrop_job() -> Dictionary: return {}
	func get_flight_core() -> Dictionary: return {"cutting":cut}
	func get_bulk_degas(rock: String) -> Dictionary: return {"baking":bake and rock == "crash-outcrop-b"}
	func get_stored_energy_j() -> float: return 100000.0
class BusyHost extends Node:
	var eye_online := true
	var sim := BusySim.new()
	func probe_moving() -> bool: return false

func busy_checks() -> void:
	var host := BusyHost.new()
	var lapse: Object = load("res://earned_eye/time_lapse.gd").new()
	lapse.setup(host)
	check(lapse.blocker().is_empty(), "an idle probe may let time go")
	host.sim.bake = true
	check(lapse.blocker().contains("baking"), "not while rock is baking")
	host.sim.bake = false
	host.sim.cut = "main-engine"
	check(lapse.blocker().contains("cut"), "not while the arm is cutting")
	# Long waits go faster in stages, and never faster than the computer can follow.
	lapse.shown_s = 2.0
	check(is_equal_approx(lapse.top_rate(), lapse.RATE), "a short wait runs at the usual speed")
	lapse.shown_s = 9.0
	check(is_equal_approx(lapse.top_rate(), lapse.HAUL_RATE), "a longer one goes faster")
	lapse.shown_s = 60.0
	check(is_equal_approx(lapse.top_rate(), lapse.LONGEST_RATE), "a wait of hours goes fastest")
	for i in 20:
		lapse.pace_to_machine(0.012, 0.016)
	check(lapse.top_rate() >= lapse.RATE and lapse.top_rate() < 0.5*lapse.LONGEST_RATE, "a slow computer gets less speed: %.0f" % lapse.top_rate())
	for i in 200:
		lapse.pace_to_machine(0.003, 0.016)
	check(is_equal_approx(lapse.top_rate(), lapse.LONGEST_RATE), "and gets it back when it can")
	host.free()

func _initialize() -> void:
	run.call_deferred()

func press(eye: Node, key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	eye._unhandled_key_input(event)

func run() -> void:
	busy_checks()
	var noon := VisualQuality.sun_rotation(0.0)
	check(noon.is_equal_approx(Vector3(deg_to_rad(-27.0), deg_to_rad(VisualQuality.NOON_AZIMUTH), 0.0)), "noon keeps the sun where the opening was composed")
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
	# A battery just short of its target is no reason to stop again at once, or
	# waiting for anything becomes hammering T.
	var panel: Object = eye.terminal.recovery
	var fraction: float = panel.recharge_target_fraction
	panel.recharge_target_fraction = (eye.sim.get_stored_energy_j()+200.0)/eye.sim.get_energy_capacity_j()
	press(eye, KEY_T)
	for i in 200:
		eye.step(0.1)
	check(eye.time_lapse.active and eye.sim.get_stored_energy_j() > eye.time_lapse.target_j(), "it runs on past a target that was nearly met: "+eye.last_command)
	press(eye, KEY_W)
	panel.recharge_target_fraction = fraction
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
