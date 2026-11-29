extends RefCounted
# One source of truth for what the probe can do right now (#384, docs/CONTEXTUAL_GUIDANCE_AND_ACTION_DISCOVERY.md
# slice 2: "Establish one source for action name/binding/applicability/blocker").
#
# Today the bindings live in first_loop.handle_key()'s match statement and every refusal is a say() at the point of
# failure, so nothing can answer "what can I do right now, and why not that" without pressing keys and reading what
# comes back. That is fine for a player who already knows the game and useless for one who does not, and it is also
# why the control inventory had to press every key to find out.
#
# This registry answers the question from state instead. Each action carries a stable id, a player-facing label,
# its real binding, a category, and a blocker: the empty string when the action is possible, otherwise the reason
# it is not. Every reason is derived from authoritative simulation state or quoted from the simulation's own
# guidance -- none is invented here, and the registry has no power to act. Pressing keys stays with the existing
# command handlers; this only describes.
#
# The registry is only trustworthy if it agrees with the handler, so actions_test.gd walks it and checks that
# claim against reality: what the registry calls possible must happen when its key is pressed, and what it calls
# blocked must not happen and must make the game explain itself.

const FirstLoop = preload("res://first_loop.gd")

var m: Node3D
var fl


func _init(game: Node3D, first_loop) -> void:
	m = game
	fl = first_loop


# ------------------------------------------------------------------------------------------------- the actions
# Each: id, label, key, category, blocker (Callable -> String; "" means available).
func actions() -> Array:
	return [
		{"id": "scan", "label": "Scan the nearest resource body", "key": KEY_R,
			"category": "SCIENCE", "blocker": _scan_blocker},
		{"id": "cancel_scan", "label": "Cancel the scan in progress", "key": KEY_R,
			"category": "SCIENCE", "blocker": _cancel_scan_blocker},
		{"id": "select_port", "label": "Select the port arm", "key": KEY_1,
			"category": "MANIPULATOR", "blocker": _never},
		{"id": "select_starboard", "label": "Select the starboard arm", "key": KEY_2,
			"category": "MANIPULATOR", "blocker": _never},
		{"id": "deploy_arm", "label": "Deploy the selected arm", "key": KEY_T,
			"category": "MANIPULATOR", "blocker": _deploy_blocker},
		{"id": "stow_arm", "label": "Stow the selected arm", "key": KEY_T,
			"category": "MANIPULATOR", "blocker": _stow_blocker},
		{"id": "attach_tool", "label": "Attach the tool", "key": KEY_Y,
			"category": "MANIPULATOR", "blocker": _attach_blocker},
		{"id": "detach_tool", "label": "Detach the tool", "key": KEY_Y,
			"category": "MANIPULATOR", "blocker": _detach_blocker},
		{"id": "approach", "label": "Approach the mining pose", "key": KEY_P,
			"category": "NAVIGATION", "blocker": _approach_blocker},
		{"id": "cancel_approach", "label": "Cancel the approach", "key": KEY_P,
			"category": "NAVIGATION", "blocker": _cancel_approach_blocker},
		{"id": "mine", "label": "Extract material from the target", "key": KEY_G,
			"category": "INDUSTRY", "blocker": _mine_blocker},
		{"id": "restore_sensor_power", "label": "Restore sensors to the scan minimum", "key": KEY_O,
			"category": "POWER", "blocker": _sensor_power_blocker},
		{"id": "install_policy", "label": "Install the GEN1 BASIC SURVIVAL policy", "key": KEY_K,
			"category": "POWER", "blocker": _install_policy_blocker},
		{"id": "clear_policy", "label": "Clear the software policy", "key": KEY_L,
			"category": "POWER", "blocker": _clear_policy_blocker},
		{"id": "toggle_panel", "label": "Open or close the systems panel", "key": KEY_TAB,
			"category": "INTERFACE", "blocker": _never},
		{"id": "select_next", "label": "Select the next system", "key": KEY_BRACKETRIGHT,
			"category": "INTERFACE", "blocker": _select_next_blocker},
		{"id": "select_previous", "label": "Select the previous system", "key": KEY_BRACKETLEFT,
			"category": "INTERFACE", "blocker": _select_previous_blocker},
		{"id": "act_on_selected", "label": "Act on the selected system", "key": KEY_ENTER,
			"category": "POWER", "blocker": _act_blocker},
	]


# ------------------------------------------------------------------------------------------------- blockers
func _never() -> String:
	return ""


func _target() -> Dictionary:
	return fl.nearest_deposit()


func _scan_blocker() -> String:
	if m.sim.is_scanning():
		return "a scan is already running (%.1f s left)" % m.sim.get_scan_remaining_s()
	if _target().is_empty():
		return "no resource body within %d m" % int(FirstLoop.SCAN_RANGE_M)
	# The simulation's own power guidance, quoted rather than reinvented: it already says what is wrong and how to
	# recover when sensors cannot run a scan (#378 G09).
	var g: Dictionary = m.sim.get_scan_power_guidance()
	if String(g["state"]) != "ready":
		return String(g["compact"])
	return ""


func _cancel_scan_blocker() -> String:
	return "" if m.sim.is_scanning() else "no scan is running"


func _arm() -> Dictionary:
	return m.sim.get_arm_state(fl.selected_arm)


func _arm_name() -> String:
	return FirstLoop.ARM_NAMES[fl.selected_arm]


# Deploy and stow are one key. The simulation decides both what that key would do and whether it would be
# refused, by running the real rule on a throwaway copy of the rig; these two only add which DIRECTION each
# listed action means. The hand-written version here claimed "the arm is already moving" and refused, while
# the same keypress was accepted and stowed the arm (--actionstest, 1 disagreement) -- the rig allows a
# reversal mid-travel and the copy here did not know that.
func _deploy_blocker() -> String:
	var plan: Dictionary = m.sim.arm_toggle_plan(fl.selected_arm)
	var refusal: String = String(plan["refusal"])
	if not refusal.is_empty():
		return refusal
	if bool(plan["deploying"]):
		return ""
	return "the %s arm is already %s" % [_arm_name(), "deploying" if bool(_arm()["deploying"]) else "deployed"]


func _stow_blocker() -> String:
	var plan: Dictionary = m.sim.arm_toggle_plan(fl.selected_arm)
	var refusal: String = String(plan["refusal"])
	if not refusal.is_empty():
		return refusal
	if bool(plan["deploying"]):
		return "the %s arm is already %s" % [_arm_name(), "stowing" if bool(_arm()["stowing"]) else "stowed"]
	# The handler's own rule: a tool has to come off before the arm folds away. toggle_arm() returns false for
	# this, which the handler reports in exactly these words.
	return "detach the tool before stowing" if bool(_arm()["tool_attached"]) else ""


func _attach_blocker() -> String:
	var st := _arm()
	if bool(st["tool_attached"]):
		return "the %s arm already has its tool" % _arm_name()
	return "" if bool(st["deployed"]) and not bool(st["stowing"]) else "needs a fully deployed arm"


func _detach_blocker() -> String:
	return "" if bool(_arm()["tool_attached"]) else "no tool on the %s arm" % _arm_name()


# The refusals toggle_approach actually applies, each asked of the simulation through a read-only query
# (plan_staging and get_approach_blocker are both const) or quoted from the game itself.
#
# This comment used to say auto-approach does NOT need powered propulsion, and that a previous claim to the
# contrary had been an invented rule. The game disagrees: first_loop.gd::toggle_approach() refuses the
# keypress outright at zero propulsion. So the registry advertised an action a stranded player cannot take,
# and withheld the one piece of advice that would help them -- repair the drive (Codex #472).
#
# The fix is to QUOTE the gate, not to restate it. approach_propulsion_refusal() lives in first_loop.gd
# beside the code that acts on it; a copy here is what drifted in the first place.
func _approach_blocker() -> String:
	if fl.approaching:
		return "already approaching"
	# Typed explicitly: fl is untyped here, so := cannot infer the return type and the script will not parse.
	var propulsion: String = fl.approach_propulsion_refusal()
	if propulsion != "":
		return propulsion
	var d := _target()
	if d.is_empty():
		return "no resource body in range for auto-approach"
	var plan: Dictionary = m.sim.plan_staging(fl.selected_arm, String(d["id"]))
	if not bool(plan["has_solution"]):
		return "no collision-free mining pose for the %s arm at this attitude; rotate the probe" % _arm_name()
	var p: PackedFloat64Array = plan["position"]
	var hit := String(m.sim.get_approach_blocker(p[0], p[1], p[2]))
	if hit != "":
		return "the straight path to the mining pose is blocked by %s" % hit
	return ""


func _cancel_approach_blocker() -> String:
	return "" if fl.approaching else "no approach is under way"


# Mining has no read-only predicate in the simulation, so this derives the blocker from authoritative state in the
# order the simulation itself applies. actions_test.gd holds it honest: whenever this says mining is possible,
# mine_deposit must accept, and whenever it says blocked, mine_deposit must refuse. If those ever disagree, the
# answer is a mining_refusal() query in the core, not a cleverer guess here.
func _mine_blocker() -> String:
	var d := _target()
	if d.is_empty():
		return "no resource body in range"
	if not m.sim.is_surveyed(d["id"]):
		return "the target must be surveyed before extraction"
	if float(m.sim.get_world_deposit_remaining_kg(d["id"])) <= 0.0:
		return "%s is exhausted" % String(d["name"])
	var used: float = m.sim.get_storage_used_kg()
	var capacity: float = m.sim.get_storage_capacity_kg()
	if used >= capacity:
		return "storage full: %.1f / %.0f kg" % [used, capacity]
	# Ask the simulation, never guess. This used to end with `if not fl.aligned: return "...approach with P
	# first"`, a Godot-side proxy for a rule the core actually decides by tool-tip reach. The two disagreed:
	# the registry told the player mining was blocked while the very same G keypress mined 5.0 kg at a tool gap
	# of 0.46 m (--actionstest, 1 disagreement). evaluate_mine() runs the identical gate mine_deposit() runs and
	# changes nothing, so the account the player reads and the rule the key obeys cannot drift apart.
	var verdict: Dictionary = m.sim.evaluate_mine(String(d["id"]))
	if bool(verdict["ready"]):
		return ""
	var why: String = String(verdict["reason"])
	return why if not why.is_empty() else "the simulation will not accept extraction right now"


func _sensor_power_blocker() -> String:
	var now: float = m.sim.get_power_allocations()[0]
	if now >= FirstLoop.SENSOR_SCAN_MINIMUM_W:
		return "sensors are already at or above the %d W scan minimum" % int(FirstLoop.SENSOR_SCAN_MINIMUM_W)
	return ""


func _install_policy_blocker() -> String:
	var pol: Dictionary = m.sim.get_policy_status()
	if bool(pol["installed"]):
		return "%s is already installed" % String(pol.get("policy_id", "a software policy"))
	return ""


func _clear_policy_blocker() -> String:
	return "" if bool(m.sim.get_policy_status()["installed"]) else "no software policy is installed"


# The selection clamps at both ends rather than wrapping (the simulation's bounded_selection), so at the end of
# the list the key is bound and does nothing. Saying "possible" there would be a small lie that the agreement test
# duly caught.
func _select_next_blocker() -> String:
	var last: int = FirstLoop.CAPABILITIES.size() - 1
	if fl.selected_capability >= last:
		return "%s is the last system" % FirstLoop.CAPABILITIES[last]
	return ""


func _select_previous_blocker() -> String:
	if fl.selected_capability <= 0:
		return "%s is the first system" % FirstLoop.CAPABILITIES[0]
	return ""


func _act_blocker() -> String:
	var k: int = fl.selected_capability
	if k < 0 or k >= FirstLoop.CAPABILITIES.size():
		return "nothing is selected"
	if k >= 4:
		return "%s: use T to deploy or stow, Y for the tool" % FirstLoop.CAPABILITIES[k]
	var minimums := [FirstLoop.SENSOR_SCAN_MINIMUM_W, 0.0, FirstLoop.COMPUTATION_MINIMUM_W, 0.0]
	if float(minimums[k]) <= 0.0:
		return "%s has no operating minimum to restore" % FirstLoop.CAPABILITIES[k]
	return ""


# ------------------------------------------------------------------------------------------------- presentation
# The actions that are possible right now, each with the key that performs it.
func available() -> Array:
	var out := []
	for a in actions():
		if String((a["blocker"] as Callable).call()) == "":
			out.append(a)
	return out


# Everything that is not possible, with the reason, so a player is never left guessing which key to hunt for.
func blocked() -> Array:
	var out := []
	for a in actions():
		var why := String((a["blocker"] as Callable).call())
		if why != "":
			out.append({"id": a["id"], "label": a["label"], "key": a["key"], "reason": why})
	return out


# A compact block for the systems panel: what can be done, and how many things cannot, with the first few reasons.
# Bounded on purpose -- the HUD has to stay inside the viewport, which --visualtest checks.
func panel_lines(max_shown := 6, max_blocked := 2) -> String:
	var ready := available()
	var out := "ACTIONS NOW"
	for i in mini(max_shown, ready.size()):
		out += "\n  %-5s %s" % [OS.get_keycode_string(int(ready[i]["key"])), String(ready[i]["label"])]
	if ready.size() > max_shown:
		out += "\n  and %d more" % (ready.size() - max_shown)
	var stuck := blocked()
	if not stuck.is_empty():
		out += "\n  %d not possible:" % stuck.size()
		for i in mini(max_blocked, stuck.size()):
			out += "\n    %s: %s" % [String(stuck[i]["label"]), String(stuck[i]["reason"])]
	return out
