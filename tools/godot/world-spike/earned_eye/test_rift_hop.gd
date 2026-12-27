extends SceneTree
## The rift hop (docs/RIFT_HOP_MK1.md) played through the optical view. The save
## comes from specimen_native_smoke.cpp, which earned its gas in the sun furnace:
##   EVERWARD_RIFT_SAVE=rift.json ./specimen_native_smoke
##   ... --script res://earned_eye/test_rift_hop.gd -- --rift-save=rift.json
const Rift = preload("res://earned_eye/rift.gd")
const Plan = preload("res://earned_eye/engineering_plan.gd")
var checks := 0
var failures := 0

## Degrees the eye looks above (+) or below (-) level.
func gaze(eye: Node) -> float:
	return rad_to_deg(asin(clampf(-eye.camera.global_basis.z.y, -1.0, 1.0)))

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("RIFT_HOP_FAIL ", label)

func _initialize() -> void:
	run.call_deferred()

func press(eye: Node, key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	eye._unhandled_key_input(event)

func at(eye: Node) -> Vector3:
	var p: PackedFloat64Array = eye.sim.get_position()
	return Vector3(p[0], p[1], p[2])

func run() -> void:
	var path := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--rift-save="):
			path = arg.trim_prefix("--rift-save=")
	var kept := FileAccess.get_file_as_string(path)
	check(not kept.is_empty(), "a save at the rift was given with --rift-save=")
	var eye: Node = load("res://earned_eye/awakening.tscn").instantiate()
	eye.running = false
	root.add_child(eye)
	for i in range(3):
		await process_frame
	eye.terminal.menu.hide()
	eye._refresh()
	var panel = eye.terminal.recovery
	check(panel.rift_hop() == 0.0, "no rift hop is offered at the crash site")
	check(eye.sim.load_json(kept), "the native save loads")
	if failures > 0:
		quit(1)
		return
	eye.set_survival_circuit(2, true)
	eye.set_survival_circuit(0, true)
	eye.step(0.25)
	eye.route_optical_power(true)
	eye.step(0.25)
	check(panel.basin_prompt() == "The rift. Stow both arms", "it says what is in the way: "+panel.basin_prompt())
	press(eye, KEY_SPACE)
	check(eye.arms_moving() and not eye.sim.get_hop()["in_flight"] and eye.status.text.contains("Stowing both arms first"), "Space folds the arms first and says so: "+eye.last_command)
	for i in range(300):
		eye.step(0.05)
	eye._refresh()
	# Pebbles are all there on the first look after a load, never sprouting later.
	var grit = eye.crash_ground.grit
	if grit.per_tile > 0:
		check(grit.tiles.size() >= int(pow(grit.reach*2 + 1, 2)), "the whole pebble field is laid after a load: %d tiles" % grit.tiles.size())
		grit.follow(eye.camera.global_position + Vector3(60, 0, 0))
		check(grit.tiles.size() == int(pow(grit.reach*2 + 1, 2)), "a jump lays a new field at once: %d tiles" % grit.tiles.size())
		grit.follow(eye.camera.global_position)
		# A pebble's shadow is worth its cost only where the eye can tell it from the pebble.
		var casting: Array = grit.tiles.keys().filter(func(k): return grit.tiles[k] != null and grit.tiles[k].cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		var far: Array = casting.filter(func(k): return maxi(absi(k.x - grit.stood.x), absi(k.y - grit.stood.y)) > 2)
		check(not casting.is_empty() and far.is_empty(), "only the near pebbles throw shadows: %d tiles, %d far" % [casting.size(), far.size()])
	# The drawn rift and the native one are the same crack.
	var here: Vector3 = at(eye)
	var side := 0
	for i in range(321):
		var y := 40.0 + i*0.05
		var drawn: bool = Rift.over(y, -here.x, 0.0)
		side += 1 if drawn else 0
	check(absf(side*0.05 - 2.2) < 0.2, "the crack is drawn about 2.2 m wide: %.2f" % (side*0.05))
	var d: float = panel.rift_hop()
	check(d > 4.0 and d <= 4.9, "the hop that clears it is found: %.2f m" % d)
	check(panel.rift_ready(), "it can be flown: "+eye.sim.get_hop_blocker(1, absf(d)))
	check(panel.basin_prompt().begins_with("Space: hop the rift"), "the screen offers it: "+panel.basin_prompt())
	var tank: float = eye.sim.get_flight_readiness()["propellant_kg"]
	var plan: Dictionary = eye.sim.get_hop_plan(absf(d))
	check(not eye.sim.get_hop()["in_flight"] and eye.last_command.contains("Press Space again"), "with the arms stowed it goes on by itself, and first warns that this is one way: "+eye.last_command)
	check(tank < 2.0*float(plan["gas_kg"]) and panel.basin_prompt().contains("too little left to come back"), "the screen says the tank only goes one way: "+panel.basin_prompt())
	press(eye, KEY_SPACE)
	check(eye.sim.get_hop()["in_flight"], "Space takes off: "+eye.last_command)
	check(eye.sim.save_json().is_empty(), "no save in mid-air")
	var peak := 0.0
	var lean := 0.0
	var step_max := 0.0
	var lean_step := 0.0
	var dusty := false
	var before: Vector3 = at(eye)
	var pitch: float = eye.hop_jet.pitch()
	var spent := 0.0
	var level := gaze(eye)
	var deepest := level
	var gaze_step := 0.0
	var last_gaze := level
	while eye.sim.get_hop()["in_flight"] and spent < 30.0:
		eye.step(1.0/60.0)
		spent += 1.0/60.0
		var now: Vector3 = at(eye)
		step_max = maxf(step_max, now.distance_to(before))
		before = now
		peak = maxf(peak, now.z + 2.75)
		lean_step = maxf(lean_step, absf(eye.hop_jet.pitch()-pitch))
		pitch = eye.hop_jet.pitch()
		lean = maxf(lean, absf(pitch))
		deepest = minf(deepest, gaze(eye))
		gaze_step = maxf(gaze_step, absf(gaze(eye)-last_gaze))
		last_gaze = gaze(eye)
		dusty = dusty or (eye.hop_jet.dust.emitting and eye.hop_jet.jet.visible)
	check(spent < 30.0, "it lands")
	check(eye.hull_detail.marks.laid.is_empty(), "and prints nothing on the way over")
	check(peak > 0.5 and peak < 1.2, "over the crack, not over the moon: %.2f m" % peak)
	check(step_max < 0.03, "the flight never jumps: %.4f m in a frame" % step_max)
	check(lean > 2.0 and lean_step < 0.4, "the hull leans smoothly: %.1f degrees, %.3f at most in a frame" % [lean, lean_step])
	check(deepest < level-20.0 and gaze_step < 0.8, "the eye looks down into the crack on the way over: %.0f degrees, %.2f at most in a frame" % [deepest, gaze_step])
	check(dusty, "the jet raises dust near the ground")
	var there: Vector3 = at(eye)
	var hop: Dictionary = eye.sim.get_hop()
	check(Vector2(there.x-here.x, there.y-here.y).length() > absf(d)-0.02 and absf(there.z+2.75) < 0.01, "it stands on the far floor")
	check(hop["rift_crossed"] and hop["beyond_rift"], "the crossing counts")
	check(absf(tank-float(eye.sim.get_flight_readiness()["propellant_kg"])-float(plan["gas_kg"])) < 0.001, "it cost what was promised")
	for i in range(240):
		eye.step(1.0/60.0)
	check(absf(gaze(eye)-level) < 0.5, "and is level again on the far side")
	check(not eye.hop_jet.jet.visible and not eye.hop_jet.dust.emitting and absf(eye.hop_jet.pitch()) < 0.1, "the jet stops and the hull settles")
	check(Plan.rift_step({"rift":{"crossed":true}})["state"] == Plan.DONE and Plan.rift_step({"rift":{"crossed":false}})["state"] == Plan.TODO, "Engineering ticks the step off")
	# Home again only by hopping: the tracks stop at the edge here too.
	var saved: String = eye.sim.save_json()
	check(not saved.is_empty() and eye.sim.load_json(saved) and at(eye).is_equal_approx(there), "a save on the far side loads")
	var facing: float = panel.rift_hop()
	check(facing < 0.0 and not panel.rift_ready(), "the way back lies behind, and needs more gas than is left: %.2f" % facing)
	press(eye, KEY_SPACE)
	check(not eye.sim.get_hop()["in_flight"], "Space refuses without the gas")
	print("RIFT_HOP_GODOT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
