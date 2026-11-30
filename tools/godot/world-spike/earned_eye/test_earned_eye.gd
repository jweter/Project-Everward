extends SceneTree
const Eye = preload("res://earned_eye/earned_eye.gd")
const Scene = preload("res://earned_eye/earned_eye.tscn")
var checks := 0
var failures := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("EARNED_EYE_FAIL " + label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var eye = Scene.instantiate()
	eye.running = false
	get_root().add_child(eye)
	check(eye.ready_for_boot and eye.sim != null and eye.camera != null, "native runtime and real wreck optical socket")
	if not eye.ready_for_boot:
		eye.queue_free()
		quit(1)
		return
	check(not eye.eye_online and not eye.image.visible and eye.blackout.color.a == 1.0, "starts opaque without optical image")
	check(eye.feed.render_target_update_mode == SubViewport.UPDATE_DISABLED, "offline camera does not render")
	var before: PackedFloat64Array = eye.sim.get_position()
	for i in range(80):
		eye.step(0.25)
	check(not eye.eye_online and not eye.image.visible, "20 seconds of simulation cannot unlock the eye")
	check(eye.sim.get_power_allocations()[0] == 0.0 and eye.sim.get_power_allocations()[1] == 0.0, "sensor and drive power isolated")
	var event := InputEventKey.new()
	event.keycode = KEY_O
	event.pressed = true
	eye._unhandled_key_input(event)
	check(eye.sim.get_power_allocations()[0] == 50.0, "actual native power allocation through player key")
	check(eye.eye_online and eye.image.visible and eye.feed.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "only powered sensor renders")
	check(eye.feed.size == Vector2i(160, 90), "limited resolution")
	var energy_before: float = eye.sim.get_stored_energy_j()
	eye.step(0.25)
	check(absf(eye.sim.get_stored_energy_j() - energy_before) < 0.001, "legacy 75 W baseline balances the 50 W optics and 25 W CPU")
	check(eye.sim.allocate_power(0, 100.0), "native accepts higher diagnostic load")
	eye.step(0.25)
	check(eye.sim.get_stored_energy_j() < energy_before, "higher load exceeds native baseline and drains battery")
	check(eye.sim.allocate_power(0, 50.0), "restore prototype optical power")
	check(eye.sim.get_position() == before, "no player movement or thrust")
	check(eye.sim.allocate_power(2, 0.0), "native computation power disconnect")
	eye.step(0.0)
	check(not eye.eye_online and not eye.image.visible, "computation failure hides vision again")
	check(eye.sim.allocate_power(2, 25.0), "native computation power restored")
	eye.step(0.0)
	check(eye.eye_online, "live native telemetry restores feed")
	event.keycode = KEY_X
	eye._unhandled_key_input(event)
	check(not eye.eye_online and not eye.image.visible, "player disconnect returns to darkness")
	var allocations := PackedFloat64Array([50, 0, 25, 0])
	var health := {"sensors": 0.35, "computation": 0.18}
	check(Eye.eligible(1000.0, allocations, health), "valid state")
	check(not Eye.eligible(0.0, allocations, health), "empty battery fails closed")
	check(not Eye.eligible(NAN, allocations, health), "bad battery telemetry fails closed")
	check(not Eye.eligible(1000.0, PackedFloat64Array([50]), health), "bad allocations fail closed")
	check(not Eye.eligible(1000.0, allocations, {"sensors": 0.0, "computation": 0.18}), "zero sensor integrity fails closed")
	check(not Eye.eligible(1000.0, allocations, {}), "missing integrity fails closed")
	eye.queue_free()
	print("EARNED_EYE_", "PASS" if failures == 0 else "FAIL", " checks=", checks)
	quit(0 if failures == 0 else 1)
