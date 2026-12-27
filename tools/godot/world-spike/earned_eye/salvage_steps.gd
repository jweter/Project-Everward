extends VBoxContainer
## The whole salvage job as numbered steps, each with the place it is done at
## (docs/SALVAGE_MK1.md): off the wreck, down the ramp, into the furnace, out as
## a part. It only reads the simulation; NEXT and the buttons do the work.
const Look = preload("res://earned_eye/interface_theme.gd")
const RIDGE := "crash site, up on the ridge"
const DONE := "done"
const NOW := "now"
const LATER := "later"
var shown := ""

func _init() -> void:
	add_theme_constant_override("separation", 3)

## {title, steps: [{title, where, state, note}]}, or empty while there is nothing to salvage for.
static func read(panel: Node) -> Dictionary:
	if not panel.optical_online() or panel.salvage_info().is_empty() or not panel.host.sim.has_method("get_flight_core"):
		return {}
	var salvage: Dictionary = panel.salvage_info()
	var hulks: Array = salvage.get("hulks", [])
	if hulks.is_empty() and not bool(panel.host.sim.get_flight_readiness().get("gravity_measured", false)):
		return {}
	var part: Dictionary = panel.host.terminal.refit.part_offered()
	if part.is_empty() or panel.departure_info().get("in_orbit", false):
		return {}
	var kiln: Dictionary = panel.furnace_info()
	var melt: Dictionary = salvage.get("melt", {})
	var need := float(part["metal_kg"])
	var metal := float(salvage["metal_kg"])
	var hearth := float(melt.get("kg", 0.0))
	var scrap := float(salvage["scrap_kg"])
	var built := bool(kiln.get("built", false))
	var cut: int = hulks.size()
	var steps: Array[Dictionary] = []
	var add := func(title: String, where: String, done: bool, note: String) -> void:
		steps.append({"title": title, "where": where, "state": DONE if done else LATER, "note": note})
	add.call("Cut a dead section off the wreck", RIDGE, cut > 0,
		"%d of 3 cut off. The pieces slid down to the basin floor by themselves, so there is nothing to fetch from the ridge." % cut if cut > 0 else "Under \"Flight core\" below. One is enough to start. Each piece slides down to the basin floor by itself.")
	if not built:
		var rock := float(kiln.get("rock_on_board_kg", 0.0))
		var wanted := float(kiln.get("build_kg", 8.0))
		# The same amount the NEXT card loads: the walls, the first load and the tender.
		var short: float = 0.0 if panel.off_spine() else maxf(0.0, panel.host.terminal.rock_to_load(kiln))
		add.call("Load drilled rock before you drive down", RIDGE, short <= 0.0 and rock + 1e-6 >= wanted,
			"The furnace is built from %.0f kg, and it needs rock to bake. You have %.1f kg on board%s." % [wanted, rock, ", take %.1f kg more" % short if short > 0.0 else ""])
	add.call("Build the sun furnace", "basin floor, on level ground", built, "" if built else "It melts the metal. Press F where you want it.")
	var nearest: Dictionary = panel.nearest_hulk()
	var lies := "basin floor"
	if not nearest.is_empty() and panel.off_spine():
		lies += ", %s %s" % [panel.HULK_NAMES[nearest["section"]], panel.host.direction_text(panel.hulk_offset(nearest)).to_lower()]
	var have := metal + hearth + scrap
	add.call("Cut up a fallen piece for %.0f kg of metal" % need, lies, have + 1e-6 >= need, cutting_note(panel, have, need))
	var at: String = "sun furnace" + (", " + panel.host.direction_text(panel.furnace_offset(kiln)).to_lower() if built and panel.off_spine() else "")
	add.call("Melt it in the sun furnace", at, metal + 1e-6 >= need, melting_note(panel, kiln, melt, metal, need, float(salvage.get("max_melt_kg", 6.0))))
	add.call("Cast the part: %s" % String(part["name"]).to_lower(), at, false, "Press F beside the furnace.")
	for one in steps:
		if one["state"] == LATER:
			one["state"] = NOW
			break
	return {"title": String(part["name"]), "steps": steps}

static func cutting_note(panel: Node, have: float, need: float) -> String:
	var note := "%.0f of %.0f kg so far. " % [floorf(have), need] if have > 1e-6 else ""
	var near: Dictionary = panel.hulk_in_reach()
	if near.is_empty():
		return note + "Stop with it 2 to 4 m ahead and 1 to 2 m to your left, then press F. This works at night, and while the furnace is busy."
	var why := String(panel.salvage_order(near)["blocker"])
	return note + ("It is in reach: press F." if why.is_empty() else why)

static func melting_note(panel: Node, kiln: Dictionary, melt: Dictionary, metal: float, need: float, most: float) -> String:
	var note := "%.0f of %.0f kg melted and poured. " % [floorf(metal), need] if metal > 1e-6 else ""
	var dark := " It needs sunlight, and it is dark now." if panel.host.time_lapse.too_dark() else ""
	if not melt.is_empty():
		return note + ("The metal has melted: press F beside the furnace to pour it." if melt["done"] else "%.0f kg is melting: %.0f%%, about %s to go.%s Press T to speed up time." % [float(melt["kg"]), floorf(100.0*float(melt["melted"])), panel.minutes(float(melt["seconds_left"])), dark])
	var load: Dictionary = kiln.get("load", {})
	if not load.is_empty():
		return note + ("The rock in the furnace is baked: press F to collect its gas, then F again for the scrap." if load["done"] else "The furnace still bakes rock: %.0f%%, about %s to go.%s The scrap goes in after that. Press T to speed up time." % [floorf(100.0*float(load["baked"])), panel.minutes(float(load["seconds_left"])), dark])
	return note + "Press F beside the furnace. It takes up to %.0f kg at a time%s." % [most, ", so this takes %d loads" % ceili((need - metal)/most - 1e-6) if need - metal > most + 1e-6 else ""]

## The step in hand, as a short lead for the NEXT card.
static func lead(panel: Node) -> String:
	var plan := read(panel)
	if plan.is_empty():
		return ""
	for i in plan["steps"].size():
		if plan["steps"][i]["state"] == NOW:
			return "Step %d of %d." % [i + 1, plan["steps"].size()]
	return ""

func present(plan: Dictionary) -> void:
	visible = not plan.is_empty()
	var key := str(plan)
	if key == shown:
		return
	shown = key
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if plan.is_empty():
		return
	_line("STEP BY STEP: from the wreck to your %s" % String(plan["title"]).to_lower(), Look.INK, Look.HEADING)
	for i in plan["steps"].size():
		var one: Dictionary = plan["steps"][i]
		var now: bool = one["state"] == NOW
		var mark := "✓" if one["state"] == DONE else "▶" if now else "   "
		_line("%s  %d. %s  (%s)" % [mark, i + 1, one["title"], one["where"]], Look.AMBER if now else Look.GREEN if one["state"] == DONE else Look.MUTED, Look.BODY)
		if one["note"] != "" and (now or i == 0):
			_line("        " + one["note"], Look.INK if now else Look.MUTED, Look.SMALL)

func _line(text: String, ink: Color, size: int) -> void:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = text
	label.add_theme_color_override("font_color", ink)
	label.add_theme_font_size_override("font_size", size)
	add_child(label)
