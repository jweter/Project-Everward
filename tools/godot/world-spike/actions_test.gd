extends RefCounted
# Does the action registry tell the truth? (#384 slice 2.)
#
# A registry that says what the probe can do is only worth having if it agrees with the code that actually does it.
# The risk is not that it looks wrong -- it is that it drifts: a rule changes in first_loop.handle_key() or in the
# simulation, the registry keeps describing the old behaviour, and the interface confidently tells the player the
# wrong thing. That is worse than no guidance at all.
#
# So this walks the whole registry against reality, three times, at three different points in the loop, and for
# every action checks the one claim the registry makes:
#
#     the registry says possible  ->  pressing its key must do the thing
#     the registry says blocked   ->  pressing its key must NOT do the thing
#
# "The thing" is each action's own characteristic change in authoritative state, not "something happened": several
# actions share a key (R scans or cancels, T deploys or stows, P approaches or cancels), so pressing a key while
# one half is blocked legitimately performs the other half.
#
# Mining is checked harder, because its blocker is the one the registry derives itself rather than quoting: the
# simulation's own verdict from mine_deposit (accepted/refused) must match what the registry predicted.
#
# Negative control: --selftest-fail=driftaction makes one blocker lie, and must fail.

const FirstLoop = preload("res://first_loop.gd")
const ActionRegistry = preload("res://action_registry.gd")
const MATERIAL := "iron_bearing_silicate_regolith"
const DEPOSIT := "ore-1"
const START_KG := 120.0

var m: Node3D
var reg
var checks_run := 0
var disagreements := 0


func _init(game: Node3D) -> void:
	m = game


func _snap() -> Dictionary:
	var fl = m.first_loop
	return {
		"scanning": m.sim.is_scanning(),
		"arm": [m.sim.get_arm_state(0).duplicate(), m.sim.get_arm_state(1).duplicate()],
		"selected_arm": int(fl.selected_arm),
		"selected_capability": int(fl.selected_capability),
		"panel": bool(fl.panel_open),
		"policy": bool(m.sim.get_policy_status()["installed"]),
		"power": Array(m.sim.get_power_allocations()),
		"approaching": bool(fl.approaching),
		"aligned": bool(fl.aligned),
		"waypoint": int(fl.waypoint_index),
		"cargo": float(m.sim.get_inventory_kg(MATERIAL)),
	}


# Did this particular action's characteristic change happen?
func _happened(id: String, before: Dictionary, after: Dictionary) -> bool:
	var fl = m.first_loop
	var sel: int = int(before["selected_arm"])
	match id:
		"scan":
			return bool(after["scanning"]) and not bool(before["scanning"])
		"cancel_scan":
			return bool(before["scanning"]) and not bool(after["scanning"])
		"select_port":
			return int(after["selected_arm"]) == 0
		"select_starboard":
			return int(after["selected_arm"]) == 1
		# Travel is observed through deployment_fraction, not only the deploying/stowing flags. An arm caught
		# mid-deploy and then told to stow REVERSES, and that reversal could finish inside one sample window:
		# the flags then read false afterwards and the arm was never fully deployed, so a flag-only test
		# concluded the key "did not do it" while the game had plainly just said "STARBOARD arm stowing".
		# The fraction moves whichever way the arm travelled, so it sees the reversal either way.
		"deploy_arm":
			return bool(after["arm"][sel]["deploying"]) 				or float(after["arm"][sel]["deployment_fraction"]) > float(before["arm"][sel]["deployment_fraction"]) + 1e-9 				or (bool(after["arm"][sel]["deployed"]) and not bool(before["arm"][sel]["deployed"]))
		"stow_arm":
			return bool(after["arm"][sel]["stowing"]) 				or float(after["arm"][sel]["deployment_fraction"]) < float(before["arm"][sel]["deployment_fraction"]) - 1e-9 				or (bool(before["arm"][sel]["deployed"]) and not bool(after["arm"][sel]["deployed"]))
		"attach_tool":
			return bool(after["arm"][sel]["tool_attached"]) and not bool(before["arm"][sel]["tool_attached"])
		"detach_tool":
			return bool(before["arm"][sel]["tool_attached"]) and not bool(after["arm"][sel]["tool_attached"])
		"approach":
			return (bool(after["approaching"]) or int(after["waypoint"]) >= 0 or bool(after["aligned"])) \
				and not bool(before["approaching"])
		"cancel_approach":
			return bool(before["approaching"]) and not bool(after["approaching"])
		"mine":
			return float(after["cargo"]) > float(before["cargo"]) + 1e-9
		"restore_sensor_power":
			return float(after["power"][0]) >= FirstLoop.SENSOR_SCAN_MINIMUM_W \
				and float(before["power"][0]) < FirstLoop.SENSOR_SCAN_MINIMUM_W
		"install_policy":
			return bool(after["policy"]) and not bool(before["policy"])
		"clear_policy":
			return bool(before["policy"]) and not bool(after["policy"])
		"toggle_panel":
			return bool(after["panel"]) != bool(before["panel"])
		"select_next":
			return int(after["selected_capability"]) > int(before["selected_capability"])
		"select_previous":
			return int(after["selected_capability"]) < int(before["selected_capability"])
		"act_on_selected":
			var k: int = int(before["selected_capability"])
			if k < 0 or k >= 4:
				return false
			return absf(float(after["power"][k]) - float(before["power"][k])) > 1e-9
		_:
			return false


# One pass over every action: predict, press, compare.
func _walk(tag: String) -> void:
	for a in reg.actions():
		var id := String(a["id"])
		var why := String((a["blocker"] as Callable).call())
		if m.selftest_fail == "driftaction" and id == "mine":
			why = ""   # the negative control: claim mining is possible whatever the state says
		var predicted_possible := why == ""
		var before := _snap()
		if id == "mine":
			# A mine() that refuses before reaching the simulation leaves the previous verdict in place, which
			# would be compared against this press. Clear it so a stale accept cannot vouch for a new attempt.
			m.first_loop.last_mine = {}
		m._press(int(a["key"]))
		await m._sim_run(0.25)
		var after := _snap()
		var did := _happened(id, before, after)
		var agrees := did == predicted_possible
		checks_run += 1
		if not agrees:
			disagreements += 1
		print("ACTION %-5s %-20s %-9s %-9s %s" % [tag, id, "possible" if predicted_possible else "blocked",
			"happened" if did else "no-op", "ok" if agrees else "DISAGREES"])
		m.evidence.check("%s: the registry's account of %s matches what its key does" % [tag, id], agrees,
			"registry said %s%s; pressing %s %s. Game said: %s" % [
				"possible" if predicted_possible else "blocked",
				"" if predicted_possible else " (%s)" % why,
				OS.get_keycode_string(int(a["key"])),
				"did it" if did else "did not do it",
				m.first_loop.message])
		# Mining is the one blocker the registry derives rather than quotes, so compare against the simulation's
		# own verdict as well as the observable effect.
		if id == "mine" and m.selftest_fail != "driftaction":
			var verdict = m.first_loop.last_mine
			if verdict != null and not (verdict as Dictionary).is_empty():
				var accepted := bool((verdict as Dictionary)["accepted"])
				m.evidence.check("%s: the registry agrees with mine_deposit's own verdict" % tag,
					accepted == predicted_possible,
					"registry said %s, simulation %s%s" % [
						"possible" if predicted_possible else "blocked",
						"accepted" if accepted else "refused",
						"" if accepted else ": " + String((verdict as Dictionary)["reason"])])
				checks_run += 1


func run() -> void:
	m._begin_evidence("actionstest")
	var origin := Vector3(0, 300, 0)
	m._place_ship(origin, origin + Vector3(0, 0, -100))
	await m._wait_stream()
	if not m._sim_start(origin):
		m._fail("simulation extension (EverwardSim) not loaded", 5)
		return
	m.first_loop = FirstLoop.new(m)
	m.sim.enable_fix_it(true)
	var registered: bool = m.first_loop.add_deposit(
		DEPOSIT, origin + Vector3(0, 0, -40), 3.0, MATERIAL, "Iron-bearing regolith", START_KG)
	m.evidence.precondition("a resource body is in range", registered,
		"%s at 40 m with %.1f kg" % [DEPOSIT, START_KG])
	if not registered:
		m._finish_evidence("ACTIONSTEST", 17)
		return
	reg = ActionRegistry.new(m, m.first_loop)
	await m._sim_run(0.2)

	# Every action must describe itself: a blank label, a missing binding or an empty reason would make the
	# interface useless however well the predictions agreed.
	var described := true
	var detail := ""
	for a in reg.actions():
		var why := String((a["blocker"] as Callable).call())
		if String(a["label"]).strip_edges().is_empty() or int(a["key"]) == 0 \
			or String(a["category"]).strip_edges().is_empty():
			described = false
			detail += "%s has no label/binding/category. " % String(a["id"])
		if why.to_lower().contains("todo") or why.to_lower().contains("unknown") or why == "blocked":
			described = false
			detail += "%s gives a placeholder reason '%s'. " % [String(a["id"]), why]
	m.evidence.check("every action has a label, a binding and a real reason when it is blocked", described,
		detail if detail != "" else "%d actions, each with a label, a key, a category, and a reason drawn from state"
			% reg.actions().size())
	checks_run += 1

	# 1. The damaged awakening: nothing scanned, nothing deployed, the probe as the player first meets it.
	await _walk("awake")

	# 2. Powered and surveyed: the scan has told the player what the body is made of.
	m.sim.allocate_power(0, FirstLoop.SENSOR_SCAN_MINIMUM_W)
	await m._sim_run(0.2)
	if not m.sim.is_scanning():
		m._press(KEY_R)
	var sensors: float = maxf(0.05, float(m.sim.get_integrity()["sensors"]))
	await m._until(func() -> bool: return m.sim.is_surveyed(DEPOSIT), FirstLoop.SCAN_DURATION_S / sensors + 10.0)
	m.evidence.precondition("the body is surveyed for the second pass", m.sim.is_surveyed(DEPOSIT),
		"surveyed=%s" % m.sim.is_surveyed(DEPOSIT))
	await _walk("surveyed")

	# 3. Ready to work: an arm out, its tool on, aligned on the mining pose -- the state in which mining is the
	#    action the registry should finally be offering.
	m._press(KEY_1)
	if not bool(m.sim.get_arm_state(0)["deployed"]):
		m._press(KEY_T)
		await m._until(func() -> bool: return bool(m.sim.get_arm_state(0)["deployed"]), 8.0)
	if not bool(m.sim.get_arm_state(0)["tool_attached"]):
		m._press(KEY_Y)
		await m._sim_run(0.3)
	# Derive the alignment budget from the speed the probe can actually fly, never a flat number. A damaged probe
	# approaches at a fraction of the nominal speed, so a constant that is ample at full propulsion silently
	# becomes too short and the run reports INCONCLUSIVE for a reason that has nothing to do with the registry.
	# This is #468's lesson, which controltest already learned; the same flat wait was still sitting here.
	var fl = m.first_loop
	var target: Dictionary = fl.nearest_deposit()
	var gap: float = 40.0
	if not target.is_empty():
		gap = maxf(1.0, m.ship.global_position.distance_to(target["center"]))
	var align_budget: float = gap / maxf(0.1, fl.approach_speed_mps()) + 25.0
	if not fl.aligned:
		m._press(KEY_P)
		await m._until(func() -> bool: return fl.aligned, align_budget)
	m.evidence.precondition("the probe is aligned and tooled for the third pass",
		fl.aligned and bool(m.sim.get_arm_state(0)["tool_attached"]),
		"%.1f m to the target at %.2f m/s (%d%% propulsion) allowed %.0f s; aligned=%s tool=%s"
		% [gap, fl.approach_speed_mps(), int(round(fl.propulsion_effectiveness() * 100.0)), align_budget,
		fl.aligned, m.sim.get_arm_state(0)["tool_attached"]])
	await _walk("ready")

	# 4. Stranded: propulsion at zero. toggle_approach() refuses that keypress outright, and the registry
	#    went on advertising auto-approach as available -- so a player with a wrecked drive was invited to
	#    press P instead of being told to repair the drive, which is the one thing that would help
	#    (Codex #472). Walked last because it leaves the probe unable to fly.
	if fl.approaching:
		fl.cancel_approach("stranded pass: starting from a clean state")
		await m._sim_run(0.2)
	fl.force_zero_propulsion = true
	await m._sim_run(0.2)
	m.evidence.precondition("the stranded pass really has no propulsion",
		fl.propulsion_effectiveness() == 0.0,
		"propulsion effectiveness %.2f" % fl.propulsion_effectiveness())
	var stranded_refusal: String = fl.approach_propulsion_refusal()
	var stranded_blocker := ""
	for a in reg.actions():
		if String(a["id"]) == "approach":
			stranded_blocker = String((a["blocker"] as Callable).call())
	# Quoted, not merely non-empty: a registry that invents its own wording for this rule is a registry that
	# can drift from it again.
	m.evidence.check("with propulsion gone the registry quotes the game's own refusal",
		stranded_refusal != "" and stranded_blocker == stranded_refusal,
		"game refuses with '%s'; registry says '%s'" % [stranded_refusal, stranded_blocker])
	checks_run += 1
	await _walk("stranded")
	fl.force_zero_propulsion = false

	m.evidence.report["actions"] = {"checked": checks_run, "disagreements": disagreements,
		"registry_size": reg.actions().size()}
	print("ACTIONSTEST %d checks, %d disagreements" % [checks_run, disagreements])
	m._finish_evidence("ACTIONSTEST", 17)
