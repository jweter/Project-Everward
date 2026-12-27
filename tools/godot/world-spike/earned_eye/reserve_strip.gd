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

const Icons = preload("res://earned_eye/icons.gd")
const SIGNS := {"Solar": "sun", "Load": "load", "Net": "net"}
## What the player reads beside the gauge; `caption` holds the full sentence.
var advice: Label
var net_words: Label
var filling := false
var small_words: Array[Label] = []
var is_small := false

func _init() -> void:
	add_theme_constant_override("separation", 20)
	gauge = Control.new()
	gauge.tooltip_text = "How full the battery is. The white mark is the charge you asked for in Recovery. It turns red when the reserve is critical."
	gauge.custom_minimum_size = Vector2(158, 38)
	gauge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gauge.draw.connect(draw_gauge)
	add_child(gauge)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", -2)
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.mouse_filter = Control.MOUSE_FILTER_PASS
	words.tooltip_text = MEANING["Reserve"]
	add_child(words)
	advice = Look.text("", 16, Look.INK, true)
	words.add_child(advice)
	var store := Look.text("", 13, Look.MUTED)
	words.add_child(store)
	values["Reserve"] = store
	for title: String in SIGNS:
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 7)
		cell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		cell.tooltip_text = MEANING[title]
		add_child(cell)
		cell.add_child(Icons.mark(SIGNS[title], 24, Look.MUTED))
		var pair := VBoxContainer.new()
		pair.add_theme_constant_override("separation", -5)
		cell.add_child(pair)
		var value := Look.text("", 19, Look.INK, true)
		pair.add_child(value)
		net_words = Look.text({"Solar": "from the sun", "Load": "in use", "Net": "to the battery"}[title], 12, Look.MUTED)
		pair.add_child(net_words)
		small_words.append(net_words)
		values[title] = value
	caption = Label.new()
	caption.hide()
	add_child(caption)
	hide()

## One line of figures where there is no room for the words under them.
func set_small(wanted: bool) -> void:
	if wanted == is_small:
		return
	is_small = wanted
	add_theme_constant_override("separation", 12 if wanted else 20)
	gauge.custom_minimum_size = Vector2(118, 28) if wanted else Vector2(158, 38)
	for label in small_words + [values["Reserve"]]:
		label.visible = not wanted
	advice.add_theme_font_size_override("font_size", 14 if wanted else 16)
	for title: String in SIGNS:
		values[title].add_theme_font_size_override("font_size", 16 if wanted else 19)

## In the narrowest window a long sentence ends in dots rather than pushing its
## neighbours out of view. 0 shows it whole.
func trim_advice(by: float) -> void:
	advice.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	advice.custom_minimum_size.x = 0.0
	if by > 0.0:
		var whole := advice.get_combined_minimum_size().x
		advice.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		advice.custom_minimum_size.x = maxf(whole - ceilf(by), 60.0)

func draw_gauge() -> void:
	var body := Rect2(1, 1, gauge.size.x - 9.0, gauge.size.y - 2.0)
	var ink := Look.RED if critical else Look.ICE if filling or fraction > 0.35 else Look.AMBER
	gauge.draw_style_box(Look.box(Look.LINE, 0, 0, 3), Rect2(body.end.x - 1.0, body.get_center().y - 7.0, 7, 14))
	gauge.draw_style_box(Look.box(Color(Look.BASALT, 0.92), 0, 0, 8, Look.LINE), body)
	var room := body.grow(-4.0)
	if fraction > 0.0:
		gauge.draw_style_box(Look.box(ink.darkened(0.22), 0, 0, 5), Rect2(room.position, Vector2(maxf(room.size.x*fraction, 5.0), room.size.y)))
		gauge.draw_style_box(Look.box(Color(ink, 0.55), 0, 0, 3), Rect2(room.position + Vector2(2, 2), Vector2(maxf(room.size.x*fraction - 4.0, 1.0), 4)))
	var mark := room.position.x + roundf(room.size.x*goal)
	gauge.draw_line(Vector2(mark, room.position.y), Vector2(mark, room.end.y), Color(Color.WHITE, 0.9), 2.0)
	var font := Look.lettering(0.45)
	var text := "%d%%" % floori(fraction*100.0)
	var tall := 17 if is_small else 21
	var at := Vector2(body.get_center().x - font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x*0.5, body.get_center().y + tall*0.36)
	gauge.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, 6, Color(Look.BASALT, 0.75))
	gauge.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, Color.WHITE)

static func watts(w: float) -> String:
	return "%.0f W" % w if absf(w) >= 10.0 else "%.1f W" % w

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
	filling = p.net_w >= 0
	var amount: float = p.reserve_j/1000.0
	values["Reserve"].text = ("%.2f" if amount < 10.0 else "%.1f") % amount + " of %.0f kJ" % (p.capacity_j/1000.0)
	values["Solar"].text = watts(p.generation_w)
	values["Load"].text = watts(p.load_w)
	net_words.text = "to the battery" if p.net_w >= 0 else "from the battery"
	values["Net"].text = watts(absf(p.net_w))
	values["Net"].add_theme_color_override("font_color", Look.AMBER if p.net_w < 0 else Look.GREEN)
	var warning := String(p.warning) + "  " if critical else ""
	var summary := "%d%%   /   %d%% target     %s%s" % [floori(fraction * 100), roundi(goal * 100), warning, outlook(p, target)]
	if caption.text != summary:
		caption.text = summary
		advice.text = (warning + outlook(p, target)).replace("~", "About ").replace(" if net draw holds", "")
		advice.add_theme_color_override("font_color", Look.RED if critical else Look.INK)
		gauge.queue_redraw()
	elif not is_equal_approx(fraction, previous):
		gauge.queue_redraw()
