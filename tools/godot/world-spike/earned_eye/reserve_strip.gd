extends HBoxContainer
## One read-only instrument shared by the terminal modules. No clock of its own.
var gauge: Control
var caption: Label
var fraction := 0.0
var goal := 0.0
var critical := false
const Look = preload("res://earned_eye/interface_theme.gd")
var values: Dictionary = {}
const MEANING := {
	"Reserve": "Energy stored in the battery, and how much it can hold, in kilojoules (kJ).\n1 kJ runs a 25 W circuit for 40 seconds.",
	"Solar": "Power coming in from the sun now, in watts (joules each second). It rises and falls with the daylight and is 0 at night.",
	"Load": "Power your switched-on circuits use now, in watts. Turn circuits on and off in Power.",
	"Net": "Solar minus load. Green: the battery is filling. Amber: it is draining."}

func _ready() -> void:
	add_theme_constant_override("separation", 16)
	var meter := VBoxContainer.new()
	meter.add_theme_constant_override("separation", 0)
	meter.tooltip_text = "How full the battery is. The white mark is the charge you asked for in Recovery. The bar turns red when the reserve is critical."
	meter.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(meter)
	var meter_title := Label.new()
	meter_title.text = "Battery"
	meter_title.theme_type_variation = "MutedLabel"
	meter_title.add_theme_font_size_override("font_size", 12)
	meter.add_child(meter_title)
	gauge = Control.new()
	gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gauge.custom_minimum_size = Vector2(144, 20)
	gauge.draw.connect(draw_gauge)
	meter.add_child(gauge)
	for title in ["Reserve", "Solar", "Load", "Net"]:
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", -3)
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		cell.tooltip_text = MEANING[title]
		add_child(cell)
		var name_label := Label.new()
		name_label.text = title
		name_label.theme_type_variation = "MutedLabel"
		name_label.add_theme_font_size_override("font_size", 12)
		cell.add_child(name_label)
		var value := Label.new()
		value.add_theme_font_size_override("font_size", 15)
		cell.add_child(value)
		values[title] = value
	caption = Label.new()
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.add_theme_font_size_override("font_size", 13)
	add_child(caption)
	hide()

func draw_gauge() -> void:
	var width := gauge.size.x - 6.0
	var y := floorf(gauge.size.y / 2.0)
	gauge.draw_rect(Rect2(1, y - 4, width, 8), Look.RAISED)
	gauge.draw_rect(Rect2(1, y - 4, width * fraction, 8), Look.RED if critical else Look.ICE)
	for i in range(1, 10):
		var x := 1.0 + floorf(width * i / 10.0)
		gauge.draw_line(Vector2(x, y - 4), Vector2(x, y + 4), Look.BASALT, 2.0)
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
	values["Reserve"].text = "%.2f / %.0f kJ" % [p.reserve_j/1000.0, p.capacity_j/1000.0]
	values["Solar"].text = "%.1f W" % p.generation_w
	values["Load"].text = "%.1f W" % p.load_w
	values["Net"].text = "%+.1f W" % p.net_w
	values["Reserve"].add_theme_color_override("font_color", Look.RED if critical else Look.INK)
	values["Net"].add_theme_color_override("font_color", Look.AMBER if p.net_w < 0 else Look.GREEN)
	var warning := String(p.warning) + "  " if critical else ""
	var summary := "%d%%   /   %d%% target     %s%s" % [floori(fraction * 100), roundi(goal * 100), warning, outlook(p, target)]
	if caption.text != summary:
		caption.text = summary
		caption.add_theme_color_override("font_color", Look.RED if critical else Look.ICE)
		gauge.queue_redraw()
	elif not is_equal_approx(fraction, previous):
		gauge.queue_redraw()
