extends Control
## What goes round this moon, seen from above it (docs/DOCK_WORKS_MK1.md). Heights are drawn
## larger than they are; the angles are true.
const Look := preload("res://earned_eye/interface_theme.gd")
const DockWorks := preload("res://earned_eye/dock_works.gd")
const TALL := 300.0
const SHADES := {"ahead":Color(0.62, 0.76, 0.86), "low":Color(0.60, 0.57, 0.53), "high":Color(0.72, 0.55, 0.42), "steep":Color(0.90, 0.80, 0.62)}
var works: Dictionary = {}
var names := true:               # report in Fleet; map only in Where to
	set(value):
		names = value
		if is_instance_valid(report):
			report.visible = value
			_schedule_report_layout()
			queue_redraw()
var report: PanelContainer
var target_picker: OptionButton
var survey_summary: Label
var target_detail: Label
var selected_slot := -1
var _choices: Array[String] = []
var _layout_pending := false
var ship_at := -2                # where the whole probe is, and where it is bound; -2 when it is not told
var ship_to := -2

func _init() -> void:
	custom_minimum_size = Vector2(300, TALL)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	report = PanelContainer.new()
	add_child(report)
	report.add_theme_stylebox_override("panel", Look.plate(Look.PANEL, 12, 10))
	var column := VBoxContainer.new()
	report.add_child(column)
	column.add_child(Look.text("Orbital survey records", Look.HEADING, Look.ICE))
	survey_summary = Label.new()
	survey_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(survey_summary)
	target_picker = OptionButton.new()
	target_picker.fit_to_longest_item = false
	target_picker.item_selected.connect(_select_target)
	column.add_child(target_picker)
	target_detail = Label.new()
	target_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(target_detail)
	report.minimum_size_changed.connect(func(): _schedule_report_layout())
	resized.connect(func(): _schedule_report_layout())
	report.hide()

func show_works(info: Dictionary) -> void:
	works = info
	_refresh_report()
	queue_redraw()

func _schedule_report_layout() -> void:
	if _layout_pending:
		return
	_layout_pending = true
	_layout_report.call_deferred()

func _layout_report() -> void:
	_layout_pending = false
	report.visible = names and not works.is_empty()
	if not report.visible:
		custom_minimum_size.y = TALL
		return
	report.position = Vector2(0, TALL + 8)
	var required := report.get_combined_minimum_size()
	report.size = Vector2(maxf(size.x, 300.0), required.y)
	custom_minimum_size.y = TALL + 8 + report.get_combined_minimum_size().y

static func _target_name(body: Dictionary, slot: int) -> String:
	if not body.get("seen", false):
		return "Unsurveyed target %d" % (slot + 1)
	var earned := String(DockWorks.NAMES.get(body.get("id", ""), "surveyed target"))
	return "%s %s" % [str(slot + 1), earned.capitalize()]

static func _number(data: Dictionary, key: String) -> bool:
	return data.has(key) and (data[key] is float or data[key] is int)

static func _measurement(data: Dictionary, key: String, pattern: String) -> String:
	return pattern % float(data[key]) if _number(data, key) else "Not reported"

# Projection of existing native get_works fields. Never reveal the generated
# name/composition/size before a survey; never invent timestamps, precision,
# link status, travel eligibility or stock.
static func survey_record(info: Dictionary, slot: int) -> String:
	var bodies: Array = info.get("bodies", [])
	if slot < 0 or slot >= bodies.size():
		return "No survey target selected."
	var b: Dictionary = bodies[slot]
	var known := bool(b.get("seen", false))
	var lines: Array[String] = [
		"Survey status: " + ("Reported by survey probe" if known else "Unsurveyed — send a survey probe to learn what it contains."),
		"Angle from dock: " + _measurement(b, "round_deg", "%.0f°"),
		"Relative height: " + _measurement(b, "up_km", "%+.1f km"),
		"Orbital tilt: " + _measurement(b, "tilt_deg", "%.1f°")
	]
	if known:
		lines.append("Diameter: " + _measurement(b, "across_m", "%.0f m"))
		for pair in [["ice", "Ice"], ["iron", "Iron"], ["heavy", "Heavy metal"]]:
			lines.append(pair[1] + ": " + ("%.0f%%" % (100.0 * float(b[pair[0]])) if _number(b, pair[0]) else "Not reported"))
		lines.append("Completed freight loads: " + _measurement(b, "loads", "%.0f"))
		lines.append("Estimated freighter round trip: " + (DockWorks.span(float(b["trip_s"])) if _number(b, "trip_s") else "Not reported"))
		lines.append("Use the existing dock freight orders to gather, when available.")
	else:
		lines.append("Diameter, composition and freight route remain unknown until surveyed.")
	for i in range(info.get("probes", []).size()):
		var p: Dictionary = info["probes"][i]
		if int(p.get("to", -2)) == slot:
			lines.append("Survey probe %d en route · %s remaining" % [i + 1, DockWorks.span(float(p["left_s"])) if _number(p, "left_s") else "time not reported"])
	lines.append("Observation time, measurement uncertainty and remote link status: not reported.")
	return "\n".join(lines)

func _refresh_report() -> void:
	if not names or works.is_empty():
		report.hide()
		selected_slot = -1
		_choices.clear()
		target_picker.clear()
		_schedule_report_layout()
		return
	var bodies: Array = works.get("bodies", [])
	var labels: Array[String] = []
	var seen := 0
	for i in range(bodies.size()):
		labels.append(_target_name(bodies[i], i))
		if bodies[i].get("seen", false):
			seen += 1
	survey_summary.text = "%d of %d targets surveyed · %s" % [seen, bodies.size(), "Survey complete" if seen > 0 and seen == bodies.size() else "Survey active" if works.get("surveying", false) else "Survey paused" if not works.get("probes", []).is_empty() else "No survey probes"]
	if labels != _choices:
		_choices = labels
		target_picker.clear()
		for label in labels:
			target_picker.add_item(label)
	if selected_slot < 0 or selected_slot >= labels.size():
		selected_slot = 0 if not labels.is_empty() else -1
	target_picker.disabled = labels.is_empty()
	target_picker.select(selected_slot)
	target_detail.text = survey_record(works, selected_slot)
	report.show()
	_schedule_report_layout()

func _select_target(slot: int) -> void:
	if slot >= 0 and slot < _choices.size():
		selected_slot = slot
		target_detail.text = survey_record(works, selected_slot)
		_schedule_report_layout()
		queue_redraw()

func _middle() -> Vector2:
	return Vector2(size.x*0.5, TALL*0.5)

func _map_scale() -> float:
	# Reserve room for labels instead of clipping the orbit at narrow width.
	var reach := 104.0
	for b in works.get("bodies", []):
		reach = maxf(reach, absf(104.0 + float(b.get("up_km", 0.0))*3.2))
	return clampf((minf(size.x, TALL)*0.5 - 34.0)/reach, 0.1, 1.0)

## The dock is at the top; things ahead of it on the road lie clockwise.
func spot(i: int) -> Vector2:
	var b: Dictionary = {"round_deg":0.0, "up_km":0.0} if i < 0 else works["bodies"][i]
	return at(float(b["round_deg"]), float(b["up_km"]))

func at(deg: float, up_km: float) -> Vector2:
	return _middle() + Vector2.UP.rotated(deg_to_rad(deg))*(104.0 + up_km*3.2)*_map_scale()

## Part of the way there, the shorter way round.
func between(p: Dictionary) -> Vector2:
	if int(p["to"]) < 0:
		return spot(int(p["at"]))
	var from: Dictionary = {"round_deg":0.0, "up_km":0.0} if int(p["at"]) < 0 else works["bodies"][int(p["at"])]
	var to: Dictionary = works["bodies"][int(p["to"])]
	var s := 1.0 - float(p["left_s"])/maxf(float(p["way_s"]), 1.0)
	return at(rad_to_deg(lerp_angle(deg_to_rad(float(from["round_deg"])), deg_to_rad(float(to["round_deg"])), s)), lerpf(float(from["up_km"]), float(to["up_km"]), s))

func _draw() -> void:
	if works.is_empty():
		return
	var font := get_theme_default_font()
	var c := _middle()
	var map_scale := _map_scale()
	# The moon, lit from the left.
	draw_circle(c, 70.0*map_scale, Color(0.17, 0.145, 0.125), true, -1.0, true)
	for i in range(9):
		draw_arc(c, (68.0 - i*1.6)*map_scale, PI*0.62 + i*0.05, PI*1.38 - i*0.05, 40, Color(0.52, 0.42, 0.34, 0.30 - 0.028*i), 2.4, true)
	for hole in [Vector3(-26, -18, 9), Vector3(12, 22, 13), Vector3(24, -30, 6), Vector3(-34, 20, 6), Vector3(-4, -44, 5)]:
		draw_arc(c + Vector2(hole.x, hole.y)*map_scale, hole.z*map_scale, 0, TAU, 28, Color(0.36, 0.30, 0.25, 0.7), 1.0, true)
	draw_string(font, c + Vector2(-22, 5), "Moon", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Look.MUTED)
	for i in range(72):
		draw_arc(c, 104.0*map_scale, TAU*i/72.0, TAU*(i + 0.5)/72.0, 3, Color(Look.MUTED, 0.45), 1.0, true)
	for i in range(works["bodies"].size()):
		var b: Dictionary = works["bodies"][i]
		var here := spot(i)
		if b["seen"]:
			draw_circle(here, 4.0 + sqrt(maxf(float(b.get("across_m", 0.0)), 0.0))*0.24, SHADES.get(b.get("id", ""), Look.INK), true, -1.0, true)
		else:
			draw_circle(here, 3.0, Color(Look.INK, 0.65), true, -1.0, true)
			draw_arc(here, 8.0, 0, TAU, 24, Color(Look.MUTED, 0.8), 1.0, true)
		if names and i == selected_slot:
			draw_arc(here, 12.0, 0, TAU, 32, Look.ICE, 2.0, true)
		var out := (here - c).normalized()
		draw_string(font, here + out*17.0 + Vector2(-4, 5), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Look.INK)
	for p in works["probes"]:
		if int(p["to"]) >= 0:
			var now := between(p)
			draw_dashed_line(now, spot(int(p["to"])), Color(Look.INK, 0.35), 1.0, 5.0)
			draw_colored_polygon(PackedVector2Array([now + Vector2(0, -6), now + Vector2(5, 4), now + Vector2(-5, 4)]), Look.INK)
	for f in works.get("freighters", []):
		if f["leg"] == "home":
			continue
		var there := spot(int(f["body"]))
		var share := 1.0 - float(f["left_s"])/maxf(float(f["leg_s"]), 1.0)
		var trip := {"at":-1, "to":int(f["body"]), "way_s":1.0, "left_s":{"out":1.0 - share, "dig":0.0, "back":share}[f["leg"]]}
		var now := between(trip)
		draw_dashed_line(now, there if f["leg"] == "out" else spot(-1), Color(Look.AMBER, 0.45), 1.0, 5.0)
		draw_rect(Rect2(now - Vector2(5, 4), Vector2(10, 8)), Look.AMBER, true)
	var top := spot(-1)
	draw_rect(Rect2(top - Vector2(5, 5), Vector2(10, 10)), Look.INK, true)
	draw_string(font, top + Vector2(-32, -12), "Your dock", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Look.INK)
	if ship_at >= -1:
		var ship := spot(ship_at)
		if ship_to >= -1:
			draw_dashed_line(ship, spot(ship_to), Look.GREEN, 1.5, 6.0)
		draw_arc(ship, 14.0, 0, TAU, 32, Look.GREEN, 2.0, true)
