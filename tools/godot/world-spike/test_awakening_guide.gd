extends SceneTree
# Verifies the actual first-eye guide's state reducer and the main scene parse.
# No fake repair, saved-state mutation, or fabricated accepted action is allowed.
const Guide = preload("res://awakening_guide.gd")
var failures: Array[String] = []
var checks := 0

func check(actual: Dictionary, expected: String, context: String) -> void:
	checks += 1
	if String(actual.get("phase", "")) != expected:
		failures.append("%s: expected %s, got %s" % [context, expected, actual])
		printerr("AWAKENING_GUIDE_FAIL " + failures.back())

func _initialize() -> void:
	var state: Dictionary = {
		"sim_ready": true,
		"fix": {"enabled": true, "state": "waiting", "subsystem": "COMPUTATION",
			"material_required_kg": 2.0, "energy_required_j": 300.0},
		"actions": {"scan": "", "restore_sensor_power": "", "deploy_arm": "",
			"attach_tool": "", "approach": "", "mine": "tool is not in reach"},
		"has_deposit": true, "surveyed": false, "scanning": false,
		"approaching": false, "stored_kg": 0.0, "energy_j": 900.0,
	}
	checks += 2
	if not Guide.should_show_opening(PackedStringArray(["--sim"])):
		failures.append("damaged --sim must show the first eye")
	if Guide.should_show_opening(PackedStringArray(["--sim", "--no-awakening"])):
		failures.append("--no-awakening must not mount the first-eye overlay")
	check(Guide.plan(state), "OBSERVE", "scan is the first available objective")
	var scan_hint: String = Guide.plan(state)["hint"]
	checks += 1
	if not scan_hint.contains("R"):
		failures.append("scan objective lacks the actual R key")
	state["scanning"] = true
	check(Guide.plan(state), "OBSERVE", "scanning means wait, not press R again")
	state["scanning"] = false
	state["actions"]["scan"] = "sensors below minimum"
	check(Guide.plan(state), "POWER", "sensor power is actionable before a blocked scan")
	state["actions"]["restore_sensor_power"] = "policy blocks power"
	check(Guide.plan(state), "BLOCKED", "never advertise an action that registry refuses")
	state["actions"]["restore_sensor_power"] = ""
	state["policy_installed"] = true
	state["scan_guidance"] = "Clear policy; raise power; scan"
	state["actions"]["clear_policy"] = ""
	check(Guide.plan(state), "POLICY", "policy must be cleared before allocating scanner power")
	checks += 1
	var recovery_hint: String = Guide.plan(state)["hint"]
	if not (recovery_hint.contains("L") and recovery_hint.contains("O") and recovery_hint.contains("R")):
		failures.append("power-policy recovery must guide L -> O -> R")
	state["actions"]["clear_policy"] = "cannot clear policy"
	check(Guide.plan(state), "BLOCKED", "never pretend policy can be cleared if registry refuses")
	checks += 1
	if not String(Guide.plan(state)["hint"]).contains("Clear policy"):
		failures.append("policy blocker must quote authoritative scan power guidance")
	state["policy_installed"] = false
	check(Guide.plan(state), "POWER", "after policy is clear O becomes the next action")
	state["actions"]["scan"] = ""
	state["surveyed"] = true
	check(Guide.plan(state), "REACH", "a surveyed deposit needs an available arm")
	state["actions"]["deploy_arm"] = "already deployed"
	check(Guide.plan(state), "TOOL", "deployed arm needs its tool")
	state["actions"]["attach_tool"] = "already attached"
	check(Guide.plan(state), "APPROACH", "ready arm can begin safe approach")
	state["approaching"] = true
	check(Guide.plan(state), "ALIGN", "never issue duplicate P while moving")
	state["approaching"] = false
	state["actions"]["mine"] = ""
	check(Guide.plan(state), "GATHER", "mining readiness outranks further approach")
	state["stored_kg"] = 3.0
	state["energy_j"] = 50.0
	check(Guide.plan(state), "CHARGE", "repair material present but battery insufficient")
	checks += 1
	if not String(Guide.plan(state)["hint"]).contains("Think. Wait."):
		failures.append("low energy narrative must explain waiting without claiming restoration")
	state["energy_j"] = 900.0
	state["fix"]["state"] = "repairing"
	check(Guide.plan(state), "REPAIR", "core repair already running")
	state["fix"]["enabled"] = false
	check(Guide.plan(state), "STANDBY", "no fake Fix_It activation")
	state["sim_ready"] = false
	check(Guide.plan(state), "OFFLINE", "no simulation no claim of recovery")
	state["sim_ready"] = true
	state["fix"]["enabled"] = true
	state["fix"]["state"] = "waiting"
	state["has_deposit"] = false
	state["stored_kg"] = 0.0
	check(Guide.plan(state), "SEARCH", "no deposit cannot recommend imaginary scanning")
	# Diagnostic output is derived from actual runtime fields, never estimated.
	var telemetry := {"sim_ready": true, "energy_j": 7500.0, "stored_kg": 0.25,
		"solar": {"generation_w": 0.0},
		"integrity": {"computation": 0.18, "sensors": 0.35, "propulsion": 0.40, "thermal": 0.22},
		"fix": {"enabled": true, "state": "waiting", "material_required_kg": 2.0,
			"energy_required_j": 300.0}}
	var diagnostic: String = Guide.diagnostics(telemetry)
	checks += 5
	if not diagnostic.contains("BAT 7.50 kJ") or not diagnostic.contains("SOLAR 0.00 W"):
		failures.append("battery units or measured zero solar generation incorrect")
	if not diagnostic.contains("CORE 18.00%") or not diagnostic.contains("OPTICS 35.00%"):
		failures.append("integrity must reflect observed subsystem values")
	if not diagnostic.contains("NEXT REPAIR COST 2.00 kg + 0.30 kJ"):
		failures.append("next repair cost must come from Fix_It")
	telemetry["solar"] = {}
	if not Guide.diagnostics(telemetry).contains("SOLAR ?"):
		failures.append("missing solar telemetry must not be reported as zero")
	telemetry["fix"] = {"enabled": true, "state": "repairing", "progress": 0.4,
		"material_consumed_kg": 0.8, "energy_consumed_j": 120.0}
	if not Guide.diagnostics(telemetry).contains("REPAIR 40.00% | 0.80 kg material used | 0.12 kJ energy used"):
		failures.append("repair progress must be the actual observed transaction")
	checks += 2
	if Guide.diagnostics({"sim_ready": false}) != "TELEMETRY // unavailable":
		failures.append("offline telemetry must be unavailable")
	if Guide.measured(NAN, 1.0, " W") != "?" or Guide.measured(-1.0, 1.0, " W") != "?":
		failures.append("invalid numeric telemetry must be unknown")
	# Exercise the real CanvasLayer/Label/ColorRect nodes headlessly, not just string logic.
	var holder := Node3D.new()
	get_root().add_child(holder)
	var guide = Guide.new()
	guide.mount(holder)
	checks += 1
	if guide.cue == null or guide.curtain == null or guide.intro == null:
		failures.append("the first-eye HUD must mount in a real Godot tree")
	guide.update_intro(1.5)
	checks += 1
	if not guide.intro.text.contains("eye") or not guide.curtain.visible:
		failures.append("the first-eye opening must begin dark")
	guide.update_intro(6.0)
	checks += 1
	if guide.curtain.visible or guide.intro.visible or not guide.cue.visible:
		failures.append("intro must clear without hiding persistent gameplay guidance")
	# Deterministic elapsed-time tests: no real-world waiting and no health data.
	var reminder = Guide.new()
	var settings_path := "user://human_maintenance_test_%d.cfg" % Time.get_ticks_usec()
	checks += 9
	if reminder.advance_wellness(1799.0, true, true):
		failures.append("reminder appeared before interval")
	if reminder.advance_wellness(60.0, false, true):
		failures.append("unfocused time counted")
	if reminder.advance_wellness(1.0, true, false):
		failures.append("reminder interrupted an unsafe operation")
	if not reminder.advance_wellness(0.0, true, true):
		failures.append("due reminder did not appear at safe point")
	reminder.dismiss_wellness()
	if reminder.advance_wellness(0.0, true, true):
		failures.append("dismissal did not reset interval")
	reminder.wellness_enabled = false
	if reminder.advance_wellness(9999.0, true, true):
		failures.append("disabled reminder appeared")
	reminder.wellness_interval = 900.0
	if reminder.save_wellness_preferences(settings_path) != OK:
		failures.append("preference write failed")
	var restored = Guide.new()
	restored.load_wellness_preferences(settings_path)
	if restored.wellness_enabled or restored.wellness_interval != 900.0:
		failures.append("preferences did not round trip")
	if guide.wellness_label == null or guide.wellness_label.visible:
		failures.append("reminder must start hidden in mounted UI")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(settings_path))
	holder.queue_free()
	var entry: Variant = load("res://main.gd")
	checks += 1
	if not (entry is GDScript and (entry as GDScript).can_instantiate()):
		failures.append("actual main.gd fails to parse the first-eye integration")
	if failures.is_empty():
		print("AWAKENING_GUIDE_PASS checks=%d main=parse" % checks)
	quit(0 if failures.is_empty() else 1)
