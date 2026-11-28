extends RefCounted
# Is the key mapping actually configurable? (Owner direction 2026-11-28: "the key mapping should be completely
# configurable".)
#
# input_binding.hpp has carried the whole remapping system since the Unreal audit -- a semantic action catalog,
# two binding slots per action, conflict detection, fail-closed clearing of the actions needed to reach the
# remapping screen itself, and versioned JSON persistence. No engine had ever called it. The Godot path hardcoded
# keys in a GDScript match statement, so nothing could be remapped, and the two layouts had quietly diverged: the
# core's defaults are the Unreal audit, where R is camera righting, Y toggles the autopilot and T selects a
# target, while this project's first loop uses those three for scan, tool and arm.
#
# So this checks the thing the owner asked for, end to end through the extension: that a binding can be read,
# changed, collided, refused, persisted and reloaded. It also pins the divergence above, because a remapping
# system that silently inherits the wrong layout is worse than a hardcoded one -- at least the hardcoded keys
# were the ones the game actually used.

const ACTION_SCAN := "toggle_auto_approach_mining_target"   # resolved from the catalog at run time
var m: Node3D
var checks_run := 0


func _init(game: Node3D) -> void:
	m = game


func _check(name: String, ok: bool, detail: String) -> void:
	checks_run += 1
	print("INPUT %02d %-4s %s" % [checks_run, "ok" if ok else "FAIL", name])
	m.evidence.check(name, ok, detail)


func run() -> void:
	m._begin_evidence("inputtest")
	if not m._sim_start(Vector3.ZERO):
		m._fail("simulation extension (EverwardSim) not loaded", 5)
		return
	var sim = m.sim

	# 1. The catalog exists and describes itself. A remapping screen needs the action, its context and a
	#    description that stays true whatever key is bound to it.
	var catalog: Array = sim.input_catalog()
	var described := true
	var contexts := {}
	for row in catalog:
		var d: Dictionary = row
		if String(d["action"]).is_empty() or String(d["description"]).is_empty() or String(d["context"]).is_empty():
			described = false
		contexts[String(d["context"])] = true
	_check("every bindable action describes itself", catalog.size() >= 20 and described,
		"%d actions across contexts %s" % [catalog.size(), str(contexts.keys())])

	# 2. Essential navigation is marked. The system must know which actions a remapping screen may not leave
	#    unbound, or a player can lock themselves out of the screen that would fix it.
	var essential := 0
	for row in catalog:
		if bool((row as Dictionary)["essential"]):
			essential += 1
	_check("the actions needed to reach the remapping screen are marked essential", essential >= 1,
		"%d of %d actions are essential navigation" % [essential, catalog.size()])

	# 3. A default binding resolves. Reading a key back as a named action is the whole point: it is what lets the
	#    dispatch be a lookup instead of a hardcoded match.
	var first_action := String((catalog[0] as Dictionary)["action"])
	var first_bindings: PackedStringArray = sim.input_bindings_for(first_action)
	var resolved := ""
	if first_bindings.size() > 0:
		var parts: PackedStringArray = String(first_bindings[0]).split(":")
		if parts.size() == 2:
			resolved = String(sim.input_resolve(String((catalog[0] as Dictionary)["context"]), parts[0], parts[1]))
	_check("a bound key resolves to its action", resolved == first_action,
		"%s is bound to %s and resolved to '%s'" % [first_action, str(first_bindings), resolved])

	# 4. An unbound key resolves to nothing, rather than to a guess. This is what keeps a key the player has not
	#    bound genuinely inert.
	_check("an unbound key resolves to nothing", String(sim.input_resolve("gameplay", "Keyboard", "F19")).is_empty(),
		"F19 resolved to '%s'" % sim.input_resolve("gameplay", "Keyboard", "F19"))

	# 4b. Rubbish arguments must come back as values, not take the game down. The core's device and action
	#     parsers THROW on anything they do not recognise, and the first run of this test crashed the whole
	#     process on a lower-case "keyboard" -- a remapping screen would have done the same on any typo. The
	#     binding layer now parses defensively, accepts either case, and reports the failure.
	var junk := {
		"an unknown device": sim.input_resolve("gameplay", "Harmonica", "F19"),
		"an unknown context": sim.input_resolve("telepathy", "Keyboard", "F19"),
		"an empty identifier": sim.input_resolve("gameplay", "Keyboard", ""),
		"lower-case keyboard still works": sim.input_resolve("gameplay", "keyboard", "F19"),
	}
	var inert := true
	for k in junk:
		if not String(junk[k]).is_empty():
			inert = false
	var bad_rebind: Dictionary = sim.input_rebind("no_such_action", 0, "Keyboard", "F14")
	var bad_device: Dictionary = sim.input_rebind(first_action, 0, "Ouija", "F14")
	var bad_clear := String(sim.input_clear("no_such_action", 0))
	_check("rubbish arguments are reported, not fatal",
		inert and String(bad_rebind["result"]) == "unknown_action"
		and String(bad_device["result"]) == "unknown_device" and bad_clear == "unknown_action",
		"resolve gave %s; rebind gave %s / %s; clear gave '%s'"
		% [str(junk), bad_rebind["result"], bad_device["result"], bad_clear])

	# 5. Rebinding works and the change is observable.
	var rebind: Dictionary = sim.input_rebind(first_action, 0, "keyboard", "F13")
	var after: PackedStringArray = sim.input_bindings_for(first_action)
	var now_f13 := false
	for b in after:
		if String(b).ends_with(":F13"):
			now_f13 = true
	_check("a binding can be changed", String(rebind["result"]) == "applied" and now_f13,
		"result=%s, %s now bound to %s" % [rebind["result"], first_action, str(after)])
	_check("the changed key resolves to the action it was given to",
		String(sim.input_resolve(String((catalog[0] as Dictionary)["context"]), "keyboard", "F13")) == first_action,
		"F13 resolves to '%s'" % sim.input_resolve(String((catalog[0] as Dictionary)["context"]), "keyboard", "F13"))

	# 6. A collision is reported, and says what it collides with. Refusing without explanation is the behaviour
	#    that makes remapping screens hated.
	var second := {}
	for row in catalog:
		var d: Dictionary = row
		if String(d["action"]) != first_action and String(d["context"]) == String((catalog[0] as Dictionary)["context"]):
			second = d
			break
	var clash: Dictionary = sim.input_rebind(String(second["action"]), 0, "keyboard", "F13")
	_check("a conflicting binding is refused and names the conflict",
		String(clash["result"]) == "conflict" and String(clash["conflicts_with"]) == first_action,
		"rebinding %s to F13 gave %s, conflicting with '%s'"
		% [second["action"], clash["result"], clash["conflicts_with"]])

	# 7. Clearing an essential action is refused. The system fails closed on the path to its own screen.
	var essential_action := ""
	for row in catalog:
		if bool((row as Dictionary)["essential"]):
			essential_action = String((row as Dictionary)["action"])
			break
	var cleared := "no essential action in the catalog"
	if essential_action != "":
		cleared = String(sim.input_clear(essential_action, 0))
	_check("clearing an essential action is refused", cleared == "refused_essential_navigation",
		"clearing %s gave '%s'" % [essential_action, cleared])

	var before_empty := String(sim.input_dump())
	var empty_rebind: Dictionary = sim.input_rebind(essential_action, 0, "Keyboard", "")
	_check("empty identifiers cannot remove essential bindings",
		String(empty_rebind["result"]) == "invalid_identifier" and String(sim.input_dump()) == before_empty,
		"empty rebind returned %s" % empty_rebind["result"])

	# 8. Preferences persist and reload exactly. Configurable is worth nothing if it resets on restart.
	var dumped := String(sim.input_dump())
	var reloaded: bool = sim.input_load(dumped)
	var after_reload: PackedStringArray = sim.input_bindings_for(first_action)
	var same := after_reload.size() == after.size()
	for i in after.size():
		if i < after_reload.size() and String(after[i]) != String(after_reload[i]):
			same = false
	_check("preferences survive a save and reload", reloaded and same and dumped.length() > 50,
		"%d characters of JSON; %s reloaded as %s" % [dumped.length(), first_action, str(after_reload)])

	# 9. The divergence, pinned. The core's defaults are the Unreal layout and this project's first loop uses
	#    three of those keys for something else. Recorded as a check so wiring the dispatch to the core cannot
	#    silently rebind scan, tool and arm out from under a player who learned them.
	var malformed_loaded: bool = sim.input_load("not json")
	var fallback := String(sim.input_dump())
	var unsupported_loaded: bool = sim.input_load('{"schema_version":999,"actions":[]}')
	var empty_loaded: bool = sim.input_load("")
	_check("invalid preferences report failure and restore defaults",
		not malformed_loaded and not unsupported_loaded and not empty_loaded
		and fallback == String(sim.input_dump()) and fallback != dumped,
		"malformed=%s unsupported=%s empty=%s" % [malformed_loaded, unsupported_loaded, empty_loaded])
	var collisions := []
	for probe in [["R", "scan"], ["Y", "tool attach/detach"], ["T", "arm deploy/stow"]]:
		var core_action := String(sim.input_resolve("gameplay", "keyboard", String(probe[0])))
		if core_action == "":
			core_action = String(sim.input_resolve("manipulator", "keyboard", String(probe[0])))
		if core_action != "":
			collisions.append("%s: core says %s, this project uses it for %s" % [probe[0], core_action, probe[1]])
	m.evidence.report["input"] = {"catalog": catalog.size(), "default_layout_collisions": collisions}
	_check("the default layout's collisions with this project are known, not discovered later",
		collisions.size() == 3,
		"; ".join(PackedStringArray(collisions)) if collisions.size() > 0 else "none found, which means the layouts converged")

	m._finish_evidence("INPUTTEST", 19)
