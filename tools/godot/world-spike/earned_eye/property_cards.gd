extends HFlowContainer
## What the tests found, as small instruments: a sign, a value and where it lies on
## its scale. An open question looks like one.
const Look = preload("res://earned_eye/interface_theme.gd")
const Icons = preload("res://earned_eye/icons.gd")
const Browser = preload("res://earned_eye/material_catalog.gd")
var shown := ""

## [sign, title, value, place on the scale 0..1 or -1, low end, high end]
static func cards(seen: Dictionary, ohm_words: Callable) -> Array:
	var out := []
	var ohm: float = seen.get("resistance_ohm", -1.0)
	out.append(["resistance", "Carries current", ohm_words.call(ohm) if ohm >= 0.0 else "", clampf(1.0 - (log(maxf(ohm, 0.01))/log(10.0) + 2.0)/11.0, 0.0, 1.0) if ohm >= 0.0 else -1.0, "not at all", "like metal"])
	var melts: Variant = seen.get("phase_melted")
	out.append(["melt", "Melts", "" if melts == null else "yes" if melts else "no", -1.0, "", ""])
	var load_n: float = seen.get("fracture_at_n", seen.get("no_fracture_at_n", -1.0))
	out.append(["crush", "Strength", "" if load_n < 0.0 else ("broke at %.0f N" if seen.has("fracture_at_n") else "stood %.0f N") % load_n, clampf(load_n/1500.0, 0.0, 1.0) if load_n >= 0.0 else -1.0, "soft", "hard"])
	var rise: float = seen.get("temperature_rise_k", -1.0)
	out.append(["thermal", "Warms up", "" if rise < 0.0 else "by %.1f °C" % rise, clampf(rise/6.0, 0.0, 1.0) if rise >= 0.0 else -1.0, "slowly", "fast"])
	var gas: float = seen.get("volatile_fraction", -1.0)
	out.append(["gas", "Holds gas", "" if gas < 0.0 else "%.1f%%" % (100.0*gas), clampf(gas/0.15, 0.0, 1.0) if gas >= 0.0 else -1.0, "none", "a lot"])
	if seen.has("refined_purity"):
		out.append(["refine", "Refined to", "%.0f%% pure" % (100.0*float(seen["refined_purity"])), float(seen["refined_purity"]), "", ""])
	return out

func present(all: Array) -> void:
	var key := var_to_str(all)
	if key == shown:
		return
	shown = key
	for child in get_children():
		remove_child(child)
		child.queue_free()
	for card in all:
		var known: bool = not String(card[2]).is_empty()
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", Look.box(Look.RAISED if known else Color(Look.RAISED, 0.30), 10, 7, 8))
		box.custom_minimum_size.x = 142
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_child(box)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 1)
		box.add_child(column)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 7)
		column.add_child(top)
		top.add_child(Icons.mark(card[0], 20, Look.ICE if known else Look.MUTED.darkened(0.2)))
		top.add_child(Look.text(card[1], 13, Look.MUTED))
		column.add_child(Look.text(card[2] if known else "not tested yet", 17 if known else 14, Look.INK if known else Look.MUTED, true))
		if float(card[3]) >= 0.0:
			var scale := Control.new()
			scale.custom_minimum_size.y = 8
			scale.tooltip_text = "" if String(card[4]).is_empty() else "From %s to %s" % [card[4], card[5]]
			scale.draw.connect(func():
				scale.draw_rect(Rect2(0, 3, scale.size.x, 3), Look.BASALT)
				scale.draw_rect(Rect2(0, 3, scale.size.x*float(card[3]), 3), Color(Look.ICE, 0.55))
				scale.draw_circle(Vector2(clampf(scale.size.x*float(card[3]), 4.0, scale.size.x - 4.0), 4.5), 4.0, Look.ICE, true, -1.0, true))
			column.add_child(scale)
