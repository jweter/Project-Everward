extends HBoxContainer
## One read-only instrument shared by the terminal modules. No clock of its own.
var gauge: Control
var caption: Label
var fraction := 0.0
var goal := 0.0
var critical := false
const AQUA := Color("78e8d2")
const AMBER := Color("ffbf75")

func _ready() -> void:
	gauge = Control.new()
	gauge.custom_minimum_size = Vector2(144, 20)
	gauge.draw.connect(draw_gauge)
	add_child(gauge)
	caption = Label.new()
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.add_theme_font_size_override("font_size", 15)
	add_child(caption)
	hide()

func draw_gauge() -> void:
	var width := gauge.size.x - 6.0
	var y := floorf(gauge.size.y / 2.0)
	gauge.draw_rect(Rect2(1, y - 4, width, 8), Color("24413f"))
	gauge.draw_rect(Rect2(1, y - 4, width * fraction, 8), AMBER if critical else AQUA)
	for i in range(1, 10):
		var x := 1.0 + floorf(width * i / 10.0)
		gauge.draw_line(Vector2(x, y - 4), Vector2(x, y + 4), Color("0a1719"), 2.0)
	var mark := 1.0 + floorf(width * goal)
	gauge.draw_line(Vector2(mark, y - 8), Vector2(mark, y + 8), Color.WHITE, 2.0)

static func outlook(p: Dictionary, target: float) -> String:
	if p.depleted:
		return "Wait for solar charge before restarting."
	if p.hibernate:
		if p.reserve_j >= p.capacity_j * target:
			return "Target reached. Restart CPU in Power."
		return "Charging in hibernation." if p.net_w > 0 else "Hibernating. Waiting for sunlight."
	if p.net_w < 0 and p.has("seconds_at_current_load"):
		var seconds := float(p.seconds_at_current_load)
		var estimate := "%.1f min" % (seconds / 60.0) if seconds >= 60 else "%.0f s" % ceilf(seconds)
		return "~%s to empty if net draw holds." % estimate
	if p.reserve_j >= p.capacity_j:
		return "Full reserve."
	return "Charging." if p.net_w > 0 else "Balanced load."

func present(p: Dictionary, target: float) -> void:
	visible = not p.is_empty()
	if not visible:
		return
	var previous := fraction
	fraction = clampf(p.charge_fraction, 0, 1)
	goal = target
	critical = p.critical
	var warning := String(p.warning) + "  " if critical else ""
	var summary := "%d%%   /   %d%% target     %s%s" % [floori(fraction * 100), roundi(goal * 100), warning, outlook(p, target)]
	if caption.text != summary:
		caption.text = summary
		caption.add_theme_color_override("font_color", AMBER if critical else AQUA)
		gauge.queue_redraw()
	elif not is_equal_approx(fraction, previous):
		gauge.queue_redraw()
