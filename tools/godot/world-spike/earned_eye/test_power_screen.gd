extends SceneTree
## The Power screen: its forecast against the simulation itself, and sleeping.
const Scene = preload("res://earned_eye/awakening.tscn")
const Screen = preload("res://earned_eye/power_screen.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("POWER_SCREEN_FAIL ", label)

func _initialize() -> void:
	run.call_deferred()

func column(grid: GridContainer, index: int) -> Array:
	var out := []
	for i in range(index, grid.get_child_count(), grid.columns):
		out.append(grid.get_child(i).text)
	return out

func run() -> void:
	var eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	var t = eye.terminal
	var s = t.power_screen
	t.show_module("Power")
	t.refresh()
	check(s.visible and column(s.sources, 0).has("Surviving solar fragment") and column(s.sources, 1).has("50.0 W"), "sources listed: %s" % [column(s.sources, 0)])
	check(column(s.loads, 1) == ["Now", "25 W", "off", "off", "off", "25 W"], "each circuit's draw: %s" % [column(s.loads, 1)])
	# The forecast must be what the simulation then does.
	eye.set_survival_circuit(0, true)
	t.refresh()
	var ahead: Array[Dictionary] = s.course
	var start: int = eye.sim.get_tick()
	var worst := 0.0
	var worst_w := 0.0
	for i in range(1, 30):
		eye.sim.advance_ticks(10_000_000)
		var p: Dictionary = eye.survival_energy()
		if p["hibernate"]:
			break
		worst = maxf(worst, absf(float(p["reserve_j"]) - float(ahead[i]["reserve_j"])))
		worst_w = maxf(worst_w, absf(float(p["generation_w"]) - float(ahead[i]["gen_w"])))
	check(worst_w < 0.01 and worst < 400.0, "forecast matches the simulation: %.1f J, %.3f W" % [worst, worst_w])
	check(eye.sim.get_tick() > start + 200_000_000, "compared over a real stretch of time")
	eye.step(0.0)
	t.refresh()
	# Night: sleep until it is light, and the same circuits come back.
	if eye.survival_energy()["hibernate"]:
		eye.sim.advance_ticks(200_000_000)
		eye.set_survival_circuit(2, true)
	while float(eye.survival_energy()["irradiance_w_m2"]) > 0.0:
		eye.sim.advance_ticks(10_000_000)
	t.refresh()
	check(not s.to_light.disabled, "sleeping until light is offered at night")
	var was: PackedFloat64Array = eye.sim.get_power_allocations()
	s.to_light.pressed.emit()
	check(float(eye.survival_energy()["irradiance_w_m2"]) >= 150.0 and eye.sim.get_power_allocations() == was, "wakes in daylight with the same circuits on: " + s.note.text)
	check(s.to_light.disabled and s.note.text.contains("went by"), "says how long it took")
	t.recovery.select_recharge_target(0)
	t.refresh()
	check(s.to_target.text == "Recharge to 50%", "target is the chosen one")
	s.to_target.pressed.emit()
	var part: float = eye.survival_energy()["charge_fraction"]
	check(part >= 0.5 and part < 0.52 and eye.sim.get_power_allocations() == was, "recharges to the target and no further: %.3f" % part)
	# Refused work leaves everything as it was.
	t.recovery.select_recharge_target(3)
	eye.sim.toggle_arm(0)
	var before: float = eye.sim.get_stored_energy_j()
	var tick: int = eye.sim.get_tick()
	s.to_target.pressed.emit()
	check(eye.sim.get_tick() == tick and eye.sim.get_stored_energy_j() == before and eye.sim.get_power_allocations() == was and s.note.text.contains("arm"), "a moving arm is not left alone: " + s.note.text)
	eye.set_survival_circuit(0, true)
	eye.set_survival_circuit(3, true)
	t.refresh()
	s.only_cpu.pressed.emit()
	check(eye.sim.get_power_allocations() == PackedFloat64Array([0.0, 0.0, 25.0, 0.0]), "only the computer stays on")
	eye.set_survival_circuit(0, true)
	eye.hibernate()
	check(s.wake.visible and s.wake.text == "Turn back on: computer, optics", "says what Hibernate turned off: " + s.wake.text)
	s.wake.pressed.emit()
	check(eye.sim.get_power_allocations() == PackedFloat64Array([50.0, 0.0, 25.0, 0.0]) and not s.wake.visible, "and turns it back on")
	t.show_module("Knowledge")
	t.refresh()
	check(not s.visible, "only on the Power screen")
	print("POWER_SCREEN_%s checks=%d failures=%d" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
