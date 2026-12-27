extends VBoxContainer
## The first screen of the onboard computer: how far it is to orbit, and the state of
## power, hold, ground and hull in pictures. Every panel opens the screen behind it.
## Read only: nothing here changes the simulation.
const Look = preload("res://earned_eye/interface_theme.gd")
const Icons = preload("res://earned_eye/icons.gd")
const Marks = preload("res://earned_eye/map_marks.gd")
const MapScreen = preload("res://earned_eye/map_screen.gd")
const Relief = preload("res://earned_eye/relief.gd")
const Achievements = preload("res://earned_eye/achievements.gd")
const Hold = preload("res://earned_eye/hold_view.gd")
signal opened(module: String)

## The road to orbit: [name, sign, what has to be there]. A list counts how much of it is done.
const ROAD := [["Sight", "Observe", []], ["Sunlight", "solar", ["collector"]], ["Lens", "lens", ["lens"]], ["Wheels turn", "wheel", ["drive"]], ["Drill bit", "drill", ["bit"]], ["Colour", "sun", ["colour"]],
	["Thruster", "propulsion", ["thruster"]], ["First hop", "arrow", ["hop"]], ["Sun furnace", "furnace", ["furnace"]], ["Mirrors", "star", ["mirror-row-1", "mirror-row-2", "mirror-row-3", "mirror-row-4", "mirror-row-5"]], ["Launch engine", "gas", ["launch-nozzle", "launch-tank"]], ["Orbit", "compass", ["orbit"]]]
const SYSTEMS := [["sensors", "Eyes and sensors", "lens"], ["computation", "Computer", "computer"], ["thermal", "Heat control", "heat"], ["propulsion", "Propulsion", "propulsion"]]

var host: Node
var road: Control
var steps: Array = []          # share done of each stop on the road, 0 to 1
var ring: Control
var flow: Control
var strip: HBoxContainer
var strip_shown := ""
var hold_words: Label
var hold_bar: ProgressBar
var chart: Control
var relief: ColorRect
var gauges: Control
var power: Dictionary = {}
var integrity: Dictionary = {}
var spots: Array[Dictionary] = []

func mount(eye: Node) -> void:
	host = eye
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	var first := _panel(self, "The road to orbit", "", "")
	road = Control.new()
	road.custom_minimum_size.y = 78
	road.draw.connect(_draw_road)
	first.add_child(road)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.55
	left.add_theme_constant_override("separation", 10)
	row.add_child(left)

	var energy := _panel(left, "Power", "Power", "load")
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 18)
	energy.add_child(pair)
	ring = Control.new()
	ring.custom_minimum_size = Vector2(118, 118)
	ring.draw.connect(_draw_ring)
	pair.add_child(ring)
	flow = Control.new()
	flow.custom_minimum_size = Vector2(200, 118)
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.draw.connect(_draw_flow)
	pair.add_child(flow)

	var cargo := _panel(left, "In the hold", "Materials", "box")
	strip = HBoxContainer.new()
	strip.add_theme_constant_override("separation", 6)
	strip.custom_minimum_size.y = 74
	strip.clip_contents = true
	cargo.add_child(strip)
	hold_bar = ProgressBar.new()
	hold_bar.show_percentage = false
	hold_bar.max_value = 1.0
	hold_bar.custom_minimum_size.y = 8
	cargo.add_child(hold_bar)
	hold_words = Look.text("", 14, Look.MUTED)
	cargo.add_child(hold_words)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	row.add_child(right)
	var ground := _panel(right, "Where you are", "Map", "Map")
	ground.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ground.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	chart = Control.new()
	chart.clip_contents = true
	chart.custom_minimum_size.y = 130
	chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chart.draw.connect(_draw_chart)
	ground.add_child(chart)
	relief = Relief.new()
	relief.show_behind_parent = true
	relief.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	chart.add_child(relief)
	var body := _panel(right, "Condition", "Diagnostics", "Diagnostics")
	gauges = Control.new()
	gauges.custom_minimum_size.y = 96
	gauges.draw.connect(_draw_systems)
	body.add_child(gauges)

func _panel(into: Control, title: String, module: String, sign_name: String) -> VBoxContainer:
	var plate := PanelContainer.new()
	plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	into.add_child(plate)
	var column := VBoxContainer.new()
	plate.add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	if not sign_name.is_empty():
		head.add_child(Icons.mark(sign_name, 22, Look.MUTED))
	var words := Look.text(title, 19, Look.INK, true)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(words)
	if not module.is_empty():
		var open := Button.new()
		open.text = "Open " + module
		open.theme_type_variation = "BareButton"
		open.add_theme_font_size_override("font_size", 15)
		open.pressed.connect(func(): opened.emit(module))
		head.add_child(open)
	return column

func present(s: Dictionary) -> void:
	if host.sim == null or not host.ready_for_boot:
		return
	power = s.get("survival_energy", {})
	integrity = s.get("integrity", {})
	var have: Dictionary = Achievements.read(host)
	steps.clear()
	for stop in ROAD:
		var done := 0.0
		for need: String in stop[2]:
			done += float(_has(need, have, s))
		steps.append(float(bool(host.eye_online)) if stop[2].is_empty() else done/stop[2].size())
	_show_hold(s)
	spots = host.terminal.map_screen.collect() if host.eye_online else []
	chart.queue_redraw()
	for part in [road, ring, flow, gauges]:
		part.queue_redraw()

func _has(need: String, have: Dictionary, s: Dictionary) -> bool:
	match need:
		"colour": return s.get("colour_filters", {}).get("bands", []).size() >= 3
		"hop": return int(s.get("flight_readiness", {}).get("hops_flown", 0)) > 0 or bool(s.get("rift", {}).get("crossed", false))
		"orbit": return bool(host.terminal.recovery.departure_info().get("in_orbit", false))
	return int(have.get(need, {}).get("n", 0)) > 0

## The stop the probe is working towards.
func next_stop() -> int:
	for i in steps.size():
		if steps[i] < 1.0:
			return i
	return steps.size()

func _show_hold(s: Dictionary) -> void:
	var stored: float = s["stored_kg"] if s.get("stored_kg") != null else 0.0
	var room: float = s["storage_capacity_kg"] if s.get("storage_capacity_kg") != null else 0.0
	hold_bar.value = stored/maxf(room, 0.001)
	var all: Array = s.get("campaign_research", [])
	var groups := Hold.groups(all, all, s)
	var items := []
	for group in groups:
		items.append_array(group[2].filter(func(i): return not i.get("gone", false)))
	hold_words.text = "Empty. Pick up a specimen in Recovery." if items.is_empty() else "%d kinds of material, %.1f of %.0f kg on board" % [items.size(), stored, room]
	var key := var_to_str(items.map(func(i): return [i["key"], i.get("tint")])) + str(int(strip.size.x/80.0))
	if key == strip_shown:
		return
	strip_shown = key
	for child in strip.get_children():
		strip.remove_child(child)
		child.queue_free()
	for item in items.slice(0, maxi(int(strip.size.x/80.0), 5)):
		var well := PanelContainer.new()
		well.add_theme_stylebox_override("panel", Look.box(Look.BASALT.darkened(0.12), 3, 3, 8))
		well.tooltip_text = "%s, %s" % [item["name"], item["amount"]]
		var picture := TextureRect.new()
		picture.texture = item["picture"]
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		picture.custom_minimum_size = Vector2(68, 66)
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		well.add_child(picture)
		strip.add_child(well)

func _process(_delta: float) -> void:
	if is_visible_in_tree():
		road.queue_redraw()
		flow.queue_redraw()

func _draw_road() -> void:
	if steps.is_empty():
		return
	var font := Look.lettering(0.2)
	var gap := road.size.x/ROAD.size()
	var now := next_stop()
	var r := minf(22.0, gap*0.30)
	var y := 26.0
	for i in ROAD.size() - 1:
		var from := Vector2((i + 0.5)*gap + r + 4.0, y)
		var to := Vector2((i + 1.5)*gap - r - 4.0, y)
		road.draw_line(from, to, Look.LINE, 3.0, true)
		if steps[i] >= 1.0:
			road.draw_line(from, to, Look.GREEN if i + 1 < now or steps[i + 1] >= 1.0 else Look.AMBER, 3.0, true)
	var beat := 0.5 + 0.5*sin(Time.get_ticks_msec()*0.003)
	for i in ROAD.size():
		var at := Vector2((i + 0.5)*gap, y)
		var done: bool = steps[i] >= 1.0
		var here := i == now
		if done:
			road.draw_circle(at, r, Color(Look.GREEN, 0.22), true, -1.0, true)
			road.draw_circle(at, r, Look.GREEN, false, 2.0, true)
		elif here:
			road.draw_circle(at, r + 3.0 + 4.0*beat, Color(Look.AMBER, 0.45*(1.0 - beat)), false, 2.0, true)
			road.draw_circle(at, r, Look.AMBER, true, -1.0, true)
		else:
			road.draw_circle(at, r, Look.BASALT, true, -1.0, true)
			road.draw_circle(at, r, Look.LINE, false, 1.5, true)
			if steps[i] > 0.0:
				road.draw_arc(at, r, -PI*0.5, -PI*0.5 + TAU*steps[i], 32, Look.AMBER, 3.0, true)
		var side := r*1.15
		road.draw_texture_rect(Icons.get_icon(ROAD[i][1], 24, Look.BASALT if here else Look.GREEN if done else Look.MUTED.darkened(0.15)), Rect2(at - Vector2.ONE*side*0.5, Vector2.ONE*side), false)
		var words := font.get_string_size(ROAD[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		road.draw_string(font, Vector2(clampf(at.x - words*0.5, 0.0, road.size.x - words), y + r + 24.0), ROAD[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Look.AMBER if here else Look.INK if done else Look.MUTED)

func _draw_ring() -> void:
	if power.is_empty():
		return
	var middle := ring.size*0.5
	var share := clampf(float(power["charge_fraction"]), 0.0, 1.0)
	var ink := Look.RED if power["critical"] else Look.ICE
	ring.draw_arc(middle, 50.0, 0.0, TAU, 72, Look.RAISED, 11.0, true)
	if share > 0.0:
		ring.draw_arc(middle, 50.0, -PI*0.5, -PI*0.5 + TAU*share, 72, ink, 11.0, true)
	var font := Look.lettering(0.4)
	var text := "%d%%" % floori(share*100.0)
	ring.draw_string(font, middle + Vector2(-font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x*0.5, 7), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Look.INK)
	var under := "%.0f kJ" % (float(power["reserve_j"])/1000.0)
	ring.draw_string(font, middle + Vector2(-font.get_string_size(under, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x*0.5, 26), under, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Look.MUTED)

## What comes in and what goes out, as two bars on one scale.
func _draw_flow() -> void:
	if power.is_empty():
		return
	var font := Look.lettering(0.2)
	var most := maxf(maxf(float(power["generation_w"]), float(power["load_w"])), 60.0)
	var wide := flow.size.x
	for row in [[8.0, "sun", "Coming in from the sun", float(power["generation_w"]), Look.AMBER], [66.0, "load", "Used by what is switched on", float(power["load_w"]), Look.ICE]]:
		var y: float = row[0]
		flow.draw_texture_rect(Icons.get_icon(row[1], 24, row[4]), Rect2(0, y, 26, 26), false)
		flow.draw_string(font, Vector2(36, y + 14), row[2], HORIZONTAL_ALIGNMENT_LEFT, wide - 100.0, 15, Look.INK)
		flow.draw_string(font, Vector2(36, y + 14), "%.0f W" % row[3], HORIZONTAL_ALIGNMENT_RIGHT, wide - 36.0, 17, row[4])
		flow.draw_style_box(Look.box(Look.RAISED, 0, 0, 5), Rect2(36, y + 23, wide - 36.0, 10))
		if row[3] > 0.0:
			var long := maxf((wide - 36.0)*float(row[3])/most, 10.0)
			flow.draw_style_box(Look.box(row[4], 0, 0, 5), Rect2(36, y + 23, long, 10))

func _draw_systems() -> void:
	var font := Look.lettering(0.2)
	var gap := gauges.size.x/SYSTEMS.size()
	for i in SYSTEMS.size():
		var share := clampf(float(integrity.get(SYSTEMS[i][0], 0.0)), 0.0, 1.0)
		var at := Vector2((i + 0.5)*gap, 34.0)
		var ink := Look.GREEN if share >= 0.75 else Look.AMBER if share >= 0.3 else Look.RED
		gauges.draw_arc(at, 27.0, PI*0.75, PI*2.25, 48, Look.RAISED, 6.0, true)
		gauges.draw_arc(at, 27.0, PI*0.75, PI*0.75 + PI*1.5*share, 48, ink, 6.0, true)
		gauges.draw_texture_rect(Icons.get_icon(SYSTEMS[i][2], 24, Look.INK), Rect2(at - Vector2(12, 14), Vector2(24, 24)), false)
		var text := "%.0f%%" % (share*100.0)
		gauges.draw_string(font, at + Vector2(-font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x*0.5, 27), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Look.INK)
		var name_text: String = SYSTEMS[i][1] if gap > 118.0 else String(SYSTEMS[i][1]).get_slice(" ", 0)
		var wide := font.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		gauges.draw_string(font, Vector2(at.x - wide*0.5, 84), name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Look.MUTED)

func _draw_chart() -> void:
	if host == null or host.sim == null or host.site_guide == null:
		return
	relief.visible = host.eye_online
	if not host.eye_online:
		Marks.words(chart, Vector2(14, 30), "No map until the eye works.", Look.MUTED, 15)
		return
	var now: Vector2 = host.site_guide.here()
	var box := Rect2(now, Vector2.ZERO)
	for s in spots:
		box = box.expand(s["at"])
	box = box.grow(3.0)
	var middle := box.get_center()
	var scale_px := clampf(minf(chart.size.y/box.size.x, chart.size.x/box.size.y), 2.0, 40.0)
	relief.show_ground(middle, scale_px, 0.0, host.site_guide.seen_ground(), host.terminal.map_screen.knows_rift())
	var spot := func(at: Vector2) -> Vector2: return chart.size*0.5 + Vector2(at.y - middle.y, middle.x - at.x)*scale_px
	var down: Array[Vector2] = []
	for s in spots:
		var at: Vector2 = spot.call(s["at"])
		if s["id"] == "ledge" or down.any(func(p): return p.distance_to(at) < 13.0):
			continue
		down.append(at)
		Marks.badge(chart, at, s, MapScreen.INK[s["kind"]], 9.0)
	Marks.dart(chart, spot.call(now), deg_to_rad(host.terminal.recovery.heading()), 11.0)
