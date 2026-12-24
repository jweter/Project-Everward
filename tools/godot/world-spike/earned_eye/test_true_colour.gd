extends SceneTree
## Three colour filters (docs/COLOUR_FILTER_WHEEL_MK1.md) seen through the
## optical view. The save comes from specimen_native_smoke.cpp, which mounted
## all three by the ordinary bench route:
##   EVERWARD_COLOUR_SAVE=colour.json ./specimen_native_smoke
##   ... --script res://earned_eye/test_true_colour.gd -- --colour-save=colour.json
const CrashSite = preload("res://earned_eye/crash_site.gd")
const Plan = preload("res://earned_eye/engineering_plan.gd")
const Planner = preload("res://earned_eye/engineering_planner.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("TRUE_COLOUR_FAIL ", label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var path := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--colour-save="):
			path = arg.trim_prefix("--colour-save=")
	var kept := FileAccess.get_file_as_string(path)
	check(not kept.is_empty(), "a save with three filters was given with --colour-save=")
	var eye: Node = load("res://earned_eye/awakening.tscn").instantiate()
	eye.running = false
	root.add_child(eye)
	for i in range(3):
		await process_frame
	eye.terminal.menu.hide()
	check(eye.sim.load_json(kept), "the native save loads")
	if failures > 0:
		quit(1)
		return
	eye.set_survival_circuit(2, true)
	eye.set_survival_circuit(0, true)
	eye.step(0.25)
	check(eye.route_optical_power(true), "the eye is powered")
	eye.step(0.25)
	eye._refresh()
	var mat := eye.image.material as ShaderMaterial
	check(mat.get_shader_parameter("band_mask") == Vector3.ONE, "all three bands are measured: %s" % mat.get_shader_parameter("band_mask"))
	check(float(mat.get_shader_parameter("saturation")) > 0.7, "the colour is strong: %s" % mat.get_shader_parameter("saturation"))
	check(eye.status.text.contains("FILTERS RGB") and not eye.status.text.contains("ESTIMATED"), "the status says true colour: "+eye.status.text)
	# The tint drawn on each crag is the tint its glass really has.
	var tinted := 0
	for site in eye.sim.get_basin_survey()["found"]:
		var words := String(site["appearance"])
		var drawn := CrashSite.glass_of(site["id"])
		check(words.ends_with("tinted "+drawn) if not drawn.is_empty() else not words.contains("tinted"), "%s is drawn as it is described: %s / %s" % [site["id"], words, drawn])
		if not drawn.is_empty():
			tinted += 1
			var c: Color = CrashSite.crag_colour(site["id"])
			var most := "red" if c.r > c.g and c.r > c.b else "green" if c.g > c.b else "blue"
			check(most == drawn, "%s leans %s" % [site["id"], drawn])
	check(tinted == 5, "five crags carry coloured glass: %d" % tinted)
	# This fixture contains real, persisted readings for F, H and J. The native
	# smoke test proves H's gas interval falls below the propellant threshold
	# and F's above it, so these two observations must not be marked ambiguous.
	var panel = eye.terminal.recovery
	eye.terminal.show_module("Recovery")
	eye.terminal.menu.show()
	panel.refresh()
	var h_index: int = panel.navigation.ids.find("crash-crag-h")
	check(h_index > 0, "the earlier surveyed and optically measured crag is selectable")
	if h_index > 0:
		var before: String = eye.sim.save_json()
		panel.navigation.picker.select(h_index)
		panel.navigation.picker.item_selected.emit(h_index)
		var native: Dictionary = eye.sim.get_rock_light("crash-crag-h").get("reading", {})
		check(not native.is_empty(), "the three-filter checkpoint retains the earlier real H measurement")
		if not native.is_empty():
			var gas := "Estimated frozen gas: %.1f%% ± %.1f percentage points." % [100.0 * float(native["gas"]), 100.0 * float(native["gas_error"])]
			check(panel.navigation_report.text.contains(gas) and panel.navigation_report.text.contains("Crag F: other site's estimated gas interval is higher"), "observed H report uses the exact native measurement and compares the disjoint F interval")
		check(panel.light_target().get("id", "") == "crash-crag-h" and not before.is_empty() and eye.sim.save_json() == before, "selecting a measured site sets the optical target without mutating native state")
		eye.terminal.menu.hide()
	var s: Dictionary = eye.terminal.snapshot()
	var steps := Plan.filter_steps(s, true)
	check(steps.size() == 1 and steps[0]["state"] == Plan.DONE and String(steps[0]["title"]).contains("3 of 3"), "Engineering says the wheel is full")
	print("TRUE_COLOUR %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
