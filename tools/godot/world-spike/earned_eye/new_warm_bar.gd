extends Control
## How far a cold world has come (docs/WARMING_MK1.md): a thermometer from where it was to where it
## can get, its mills, and what the air and the ground are doing. Gives way to the field once there is water.
const Look := preload("res://earned_eye/interface_theme.gd")
const BOX := Rect2(22, 22, 244, 262)

var v: Node

func mount(view: Node) -> void:
	v = view
	name = "WarmBar"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func wanted() -> bool:
	return v.on_ground() and not v.bare and not v.notes.visible and not v.heat.here().is_empty() and v.heat.deep() and not v.over.bar.visible and not v.over.sea_bar.visible

func present(_delta: float) -> void:
	visible = wanted()
	if visible:
		queue_redraw()

func _draw() -> void:
	var m: Dictionary = v.heat.here()
	var w: Dictionary = v.heat.world()
	if m.is_empty() or w.is_empty():
		return
	var font := get_theme_default_font()
	draw_rect(BOX, Color(Look.BASALT, 0.80))
	var x := BOX.position.x + 14
	var y := BOX.position.y
	draw_string(font, Vector2(x, y + 24), "WARMING %s" % v.called().to_upper(), HORIZONTAL_ALIGNMENT_LEFT, 216, 14, Look.INK)
	var now := float(v.world["mean_c"])
	draw_string(font, Vector2(x, y + 58), "%.0f °C" % now, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Look.GREEN if now > 0.0 else Look.ICE)
	draw_string(font, Vector2(x + 100, y + 58), "on average", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Look.MUTED)
	# The line begins where this world was, and has a mark where ice melts.
	var cold := float(w["cold_c"])
	var most := maxf(float(w["goal_c"]) + 4.0, now)
	var at := func(c: float) -> float: return 216.0*clampf((c - cold)/(most - cold), 0.0, 1.0)
	draw_rect(Rect2(x, y + 70, 216, 8), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(x, y + 70, at.call(now), 8), Look.ICE.lerp(Look.AMBER, clampf((now - cold)/(float(w["goal_c"]) - cold), 0.0, 1.0)))
	draw_rect(Rect2(x + at.call(0.0) - 1.0, y + 66, 2, 16), Look.INK)
	draw_string(font, Vector2(x + at.call(0.0) - 52, y + 96), "ice melts at 0", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Look.MUTED)
	# One small mill for each that stands, and an empty place for each that is still missing.
	for k in range(maxi(int(w["full"]), int(w["mills"]))):
		var p := Vector2(x + 12 + k*27.0, y + 134)
		var ink: Color = Look.AMBER if k < int(w["mills"]) else Color(Look.MUTED, 0.45)
		draw_line(p, p + Vector2(0, -18), ink, 3.0, true)
		draw_line(p + Vector2(-7, 0), p + Vector2(7, 0), ink, 3.0, true)
		if k < int(w["mills"]):
			for i in range(3):
				draw_circle(p + Vector2(3.0 + i*4.0, -21.0 - i*2.5), 1.6 + i*0.7, Color(Look.AMBER, 0.6 - i*0.15))
	draw_string(font, Vector2(x, y + 154), "%d of %d mills" % [int(w["mills"]), int(w["full"])], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Look.MUTED)
	var parts := "parts for %d on board" % int(m["sets"]) if int(m["sets"]) > 0 else "parts in %s" % v.DockWorks.span(float(m["next_s"]))
	draw_string(font, Vector2(x + 86, y + 154), parts if int(w["mills"]) < int(w["most"]) else "", HORIZONTAL_ALIGNMENT_RIGHT, 130, 12, Look.AMBER if int(m["sets"]) > 0 else Look.MUTED)
	for q in [["Rods in the air", float(w["rods"]), Look.AMBER, 176.0], ["Gas out of the ground", float(w["freed"]), Look.INK, 196.0], ["Ice melted", float(w["thaw"]), Look.ICE, 216.0]]:
		draw_string(font, Vector2(x, y + q[3]), q[0], HORIZONTAL_ALIGNMENT_LEFT, 136, 12, Look.MUTED)
		draw_rect(Rect2(x + 140, y + q[3] - 7, 76, 6), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(x + 140, y + q[3] - 7, 76.0*clampf(q[1], 0.0, 1.0), 6), q[2])
	draw_multiline_string(font, Vector2(x, y + 236), v.heat.state(), HORIZONTAL_ALIGNMENT_LEFT, 216, 12, 2, Look.INK)
