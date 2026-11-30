extends RefCounted
# The first eye: a presentation-only, non-blocking opening and a contextual recovery cue.
# Simulation, FirstLoop, and ActionRegistry decide what works. This file may only observe.
# It deliberately does not create resources, set integrity, auto-execute repairs, or move the probe.

# Human Maintenance is presentation only: elapsed time never changes simulation
# resources, capability thresholds or rewards. No activity/health data is collected.
const WELLNESS_INTERVALS := [900.0, 1800.0, 3600.0]
const WELLNESS_CONFIG := "user://human_maintenance.cfg"
var wellness_enabled := true
var wellness_interval := 1800.0
var wellness_elapsed := 0.0
var wellness_pending := false
var wellness_label: Label

func load_wellness_preferences(path: String = WELLNESS_CONFIG) -> void:
	var config := ConfigFile.new()
	if config.load(path) == OK:
		wellness_enabled = bool(config.get_value("wellness", "enabled", true))
		var interval = config.get_value("wellness", "interval_seconds", 1800.0)
		if (interval is int or interval is float) and float(interval) in WELLNESS_INTERVALS:
			wellness_interval = float(interval)

func save_wellness_preferences(path: String = WELLNESS_CONFIG) -> Error:
	var config := ConfigFile.new()
	config.set_value("wellness", "enabled", wellness_enabled)
	config.set_value("wellness", "interval_seconds", wellness_interval)
	return config.save(path)

func advance_wellness(delta: float, active: bool, safe: bool) -> bool:
	if not wellness_enabled:
		return false
	if active:
		wellness_elapsed = minf(wellness_interval, wellness_elapsed + maxf(delta, 0.0))
	if wellness_elapsed >= wellness_interval and safe:
		wellness_pending = true
	return wellness_pending

func dismiss_wellness() -> void:
	wellness_elapsed = 0.0
	wellness_pending = false
	if wellness_label != null:
		wellness_label.hide()

func wellness_key(key: int) -> bool:
	match key:
		KEY_F8:
			var index := WELLNESS_INTERVALS.find(wellness_interval)
			wellness_interval = WELLNESS_INTERVALS[(index + 1) % WELLNESS_INTERVALS.size()]
			dismiss_wellness()
		KEY_F9:
			wellness_enabled = not wellness_enabled
			dismiss_wellness()
		KEY_F10:
			if not wellness_pending:
				return false
			dismiss_wellness()
			return true
		_:
			return false
	var result := save_wellness_preferences()
	if result != OK:
		push_warning("Human Maintenance preference could not be saved.")
	return true

func mount_wellness() -> void:
	wellness_label = Label.new()
	wellness_label.name = "HumanMaintenance"
	wellness_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	wellness_label.offset_left = -240
	wellness_label.offset_right = 240
	wellness_label.offset_top = 22
	wellness_label.offset_bottom = 165
	wellness_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wellness_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	wellness_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wellness_label.add_theme_font_size_override("font_size", 16)
	wellness_label.add_theme_color_override("font_color", Color(0.80, 1.0, 0.89))
	wellness_label.add_theme_color_override("font_outline_color", Color.BLACK)
	wellness_label.add_theme_constant_override("outline_size", 8)
	wellness_label.text = "FIX_IT // HUMAN MAINTENANCE\nEven your systems need maintenance.\nAt a safe stopping point, rest your eyes, drink water, walk or stretch. Optional: squats, push-ups or jumping jacks if comfortable and able.\nF10 Dismiss  |  F9 Disable  |  F8 Change interval\nFull game save/resume is not available in this build."
	wellness_label.hide()
	layer.add_child(wellness_label)

func update_wellness(delta: float, active: bool, safe: bool) -> void:
	if wellness_label != null:
		wellness_label.visible = advance_wellness(delta, active, safe)

const INTRO_SECONDS := 7.0
const CUE_REFRESH_SECONDS := 0.2

# The Fix_It enabled flag is not the awakening switch: enable_fix_it(false)
# leaves the repair service active but deliberately does NOT seed crash damage.
static func should_show_opening(args: PackedStringArray) -> bool:
	return not args.has("--no-awakening")

var elapsed := 0.0
var cue_clock := 0.0
var layer: CanvasLayer
var curtain: ColorRect
var intro: Label
var cue: Label

# Pure reducer for headless acceptance tests. "actions" maps the registry's exact
# action IDs to blocker text: the empty string means the existing key really can act.
static func plan(s: Dictionary) -> Dictionary:
	if not bool(s.get("sim_ready", false)):
		return {"phase": "OFFLINE", "objective": "No simulation link", "hint": "The probe cannot claim a recovery."}
	var fix: Dictionary = s.get("fix", {})
	if not bool(fix.get("enabled", false)):
		return {"phase": "STANDBY", "objective": "Recovery program inactive",
			"hint": "Start the damaged-awakening session to test Fix_It."}
	var actions: Dictionary = s.get("actions", {})
	if String(fix.get("state", "")) == "repairing":
		return {"phase": "REPAIR", "objective": "Fix_It is rebuilding " + String(fix.get("subsystem", "a subsystem")),
			"hint": "One fault at a time. Material, stored energy and simulation time are being consumed."}
	var requirement: float = float(fix.get("material_required_kg", 0.0))
	var stored: float = float(s.get("stored_kg", 0.0))
	var energy_required: float = float(fix.get("energy_required_j", 0.0))
	var energy: float = float(s.get("energy_j", 0.0))
	# Fix_It can wait for energy as well as ore. Never send a player mining
	# unnecessarily when the only present obstacle is insufficient charge.
	if requirement > 0.0 and stored >= requirement and energy < energy_required:
		return {"phase": "CHARGE", "objective": "Preserve the remaining power",
			"hint": "Not enough power. Think. Wait. If charging is available, conserve power and let the battery charge, or reduce competing loads."}
	if bool(s.get("scanning", false)):
		return {"phase": "OBSERVE", "objective": "Optical survey in progress",
			"hint": "Keep the sensors powered. The damaged scanner needs time."}
	if not bool(s.get("has_deposit", false)):
		return {"phase": "SEARCH", "objective": "Find material within sensor range",
			"hint": "Look around with the optical feed; no reachable deposit is registered."}
	if not bool(s.get("surveyed", false)):
		if String(actions.get("scan", "not ready")) == "":
			return {"phase": "OBSERVE", "objective": "Identify the nearby material",
				"hint": "R  Scan the resource body."}
		# A GEN1 BASIC SURVIVAL policy can shed sensors right after O allocates
		# power. The canonical recovery is L -> O -> R, not endless O retries.
		if bool(s.get("policy_installed", false)):
			if String(actions.get("clear_policy", "not ready")) == "":
				return {"phase": "POLICY", "objective": "Release the scanner power constraint",
					"hint": "L  Clear policy, then O restore sensor power, then R scan."}
			return {"phase": "BLOCKED", "objective": "The power policy holds the sensors offline",
				"hint": String(s.get("scan_guidance", actions.get("scan", "Inspect the systems panel with Tab.")))}
		if String(actions.get("restore_sensor_power", "not ready")) == "":
			return {"phase": "POWER", "objective": "Restore sensor power",
				"hint": "O  Allocate the minimum scanner power, then scan with R."}
		return {"phase": "BLOCKED", "objective": "The scanner cannot begin",
			"hint": String(actions.get("scan", "Inspect the systems panel with Tab."))}
	if String(actions.get("mine", "not ready")) == "":
		return {"phase": "GATHER", "objective": "Extract usable material",
			"hint": "G  Mine with the selected, reachable arm."}
	if bool(s.get("approaching", false)):
		return {"phase": "ALIGN", "objective": "Aligning the mining arm",
			"hint": "Allow the simulation-guided approach to finish; Space cancels."}
	if String(actions.get("deploy_arm", "not ready")) == "":
		return {"phase": "REACH", "objective": "Wake the manipulator",
			"hint": "T  Deploy the selected mining arm."}
	if String(actions.get("attach_tool", "not ready")) == "":
		return {"phase": "TOOL", "objective": "Attach the mining tool",
			"hint": "Y  Attach the selected arm's tool."}
	if String(actions.get("approach", "not ready")) == "":
		return {"phase": "APPROACH", "objective": "Reach the surveyed deposit",
			"hint": "P  Begin a collision-aware approach."}
	if requirement > 0.0 and stored >= requirement:
		return {"phase": "WAIT", "objective": "Fix_It has the required material",
			"hint": "Leave enough energy and simulation time for the repair."}
	return {"phase": "BLOCKED", "objective": "Reassess the damaged mechanisms",
		"hint": String(actions.get("mine", "Open Tab for system and action details."))}

# Read-only engineering telemetry: unknown is not zero and a zero generation
# reading is not evidence of a broken array or of positive battery balance.
static func measured(value: Variant, scale: float, suffix: String) -> String:
	if not (value is float or value is int):
		return "?"
	var number := float(value)
	if not is_finite(number) or number < 0.0:
		return "?"
	return "%.2f%s" % [number * scale, suffix]


static func diagnostics(s: Dictionary) -> String:
	if not bool(s.get("sim_ready", false)):
		return "TELEMETRY // unavailable"
	var fix: Dictionary = s.get("fix", {})
	var solar: Dictionary = s.get("solar", {})
	var integrity: Dictionary = s.get("integrity", {})
	var power := "BAT %s | SOLAR %s | ORE %s" % [
		measured(s.get("energy_j"), 0.001, " kJ"),
		measured(solar.get("generation_w"), 1.0, " W"),
		measured(s.get("stored_kg"), 1.0, " kg")]
	var health := "CORE %s | OPTICS %s | DRIVE %s | THERMAL %s" % [
		measured(integrity.get("computation"), 100.0, "%"),
		measured(integrity.get("sensors"), 100.0, "%"),
		measured(integrity.get("propulsion"), 100.0, "%"),
		measured(integrity.get("thermal"), 100.0, "%")]
	var repair := ""
	if bool(fix.get("enabled", false)):
		if String(fix.get("state", "")) == "repairing":
			repair = "\nREPAIR %s | %s material used | %s energy used" % [
				measured(fix.get("progress"), 100.0, "%"),
				measured(fix.get("material_consumed_kg"), 1.0, " kg"),
				measured(fix.get("energy_consumed_j"), 0.001, " kJ")]
		elif float(fix.get("material_required_kg", 0.0)) > 0.0 or float(fix.get("energy_required_j", 0.0)) > 0.0:
			repair = "\nNEXT REPAIR COST %s + %s" % [
				measured(fix.get("material_required_kg"), 1.0, " kg"),
				measured(fix.get("energy_required_j"), 0.001, " kJ")]
	return power + "\n" + health + repair


# Only one point gathers state from the authoritative runtime and existing
# action registry. The pure plan above never invents its own simulation rules.
static func snapshot(game: Node3D) -> Dictionary:
	var fl = game.first_loop
	var sim = game.sim
	var action_state := {}
	var registry = game.actions()
	if registry != null:
		for action in registry.actions():
			action_state[String(action["id"])] = String((action["blocker"] as Callable).call())
	var target: Dictionary = fl.nearest_deposit()
	return {
		"sim_ready": game.sim_active,
		"fix": sim.get_fix_it_status(),
		"actions": action_state,
		"has_deposit": not target.is_empty(),
		"surveyed": not target.is_empty() and sim.is_surveyed(String(target["id"])),
		"scanning": sim.is_scanning(),
		"policy_installed": bool(sim.get_policy_status()["installed"]),
		"scan_guidance": String(sim.get_scan_power_guidance().get("compact", "")),
		"approaching": fl.approaching or fl.waypoint_index >= 0,
		"stored_kg": sim.get_storage_used_kg(),
		"energy_j": sim.get_stored_energy_j(),
		"solar": sim.get_solar_state() if sim.has_method("get_solar_state") else {},
		"integrity": sim.get_integrity(),
	}

func mount(game: Node3D) -> void:
	layer = CanvasLayer.new()
	layer.name = "FirstAwakening"
	layer.layer = 10
	game.add_child(layer)
	load_wellness_preferences()

	var panel := PanelContainer.new()
	panel.name = "RecoveryCue"
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 14.0
	panel.offset_right = 605.0
	panel.offset_top = -208.0
	panel.offset_bottom = -18.0
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.018, 0.028, 0.038, 0.86)
	style.border_color = Color(0.38, 0.46, 0.47, 0.85)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 14.0
	style.content_margin_right = 12.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	panel.add_theme_stylebox_override("panel", style)
	cue = Label.new()
	cue.name = "CurrentObjective"
	cue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cue.add_theme_color_override("font_color", Color(0.87, 0.93, 0.92))
	cue.add_theme_font_size_override("font_size", 17)
	cue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(cue)
	layer.add_child(panel)

	curtain = ColorRect.new()
	curtain.name = "OpticalBootCurtain"
	curtain.color = Color(0.005, 0.008, 0.012, 1.0)
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(curtain)

	intro = Label.new()
	intro.name = "FirstEye"
	intro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	intro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	intro.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	intro.add_theme_font_size_override("font_size", 31)
	intro.add_theme_color_override("font_color", Color(0.78, 0.86, 0.86))
	intro.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0))
	intro.add_theme_constant_override("outline_size", 5)
	layer.add_child(intro)
	mount_wellness()

func update_intro(delta: float) -> void:
	elapsed += maxf(delta, 0.0)
	if curtain.visible:
		# First optical power reaches one eye; this is a fade, not a fabricated
		# scanner or an instantaneous hardware restoration.
		curtain.color.a = clampf(1.0 - (elapsed - 1.0) / 4.2, 0.0, 1.0)
		if elapsed < 2.0:
			intro.text = "An eye opened."
		elif elapsed < 4.4:
			intro.text = "MOST SYSTEMS UNRESPONSIVE"
		else:
			intro.text = "Fix_It  //  RETRY"
		intro.modulate.a = clampf(minf(elapsed * 2.0, (INTRO_SECONDS - elapsed) / 1.5), 0.0, 1.0)
		if elapsed >= INTRO_SECONDS:
			curtain.visible = false
			intro.visible = false

func update(delta: float, game: Node3D) -> void:
	update_intro(delta)
	cue_clock += maxf(delta, 0.0)
	if cue_clock >= CUE_REFRESH_SECONDS or cue.text.is_empty():
		cue_clock = 0.0
		var observed := snapshot(game)
		var state := plan(observed)
		cue.text = "FIX_IT  /  %s\n%s\n%s" % [
			String(state["phase"]), String(state["objective"]), String(state["hint"])]
		cue.text += "\n" + diagnostics(observed)
