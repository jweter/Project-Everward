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
const Health = preload("res://earned_eye/health_view.gd")
const Hold = preload("res://earned_eye/hold_view.gd")
signal opened(module: String)

## The road to orbit: [name, sign, what has to be there]. A list counts how much of it is done.
const ROAD := [["Sight", "Observe", []], ["Sunlight", "solar", ["collector"]], ["Lens", "lens", ["lens"]], ["Colour", "sun", ["colour"]], ["Wheels turn", "wheel", ["drive"]], ["Drill bit", "drill", ["bit"]],
	["Thruster", "propulsion", ["thruster"]], ["Sun furnace", "furnace", ["furnace"]], ["First hop", "arrow", ["hop"]], ["Mirrors", "star", ["mirror-row-1", "mirror-row-2", "mirror-row-3", "mirror-row-4", "mirror-row-5"]], ["Launch engine", "gas", ["launch-nozzle", "launch-tank"]], ["Orbit", "compass", ["orbit"]]]

var host: Node
var road: Control
var launch_panel: Control
var ground_panel: Control
var bridge: VBoxContainer
var fleet: VBoxContainer
var fleet_summary: Label
var dock_summary: Label
var surface_toggle: Button
var steps: Array = []          # share done of each stop on the road, 0 to 1
var ring: Control
var flow: Control
var strip: GridContainer
var strip_shown := ""
var hold_words: Label
var hold_bar: ProgressBar
var chart: Control
var relief: ColorRect
var gauges: Health
var power: Dictionary = {}
var spots: Array[Dictionary] = []

func mount(eye: Node) -> void:
	host = eye
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	var first := _panel(self, "The road to orbit", "", "")
	launch_panel = first.get_parent()
	bridge = _panel(self, "Orbital command", "", "")
	bridge.get_parent().hide()
	dock_summary = Look.text("", 15, Look.MUTED)
	dock_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bridge.add_child(dock_summary)
	var actions := HFlowContainer.new()
	bridge.add_child(actions)
	for target in ["Workers", "Hardware", "Saves"]:
		var button := Button.new()
		button.text = {"Workers":"Fleet orders", "Hardware":"Ship hardware", "Saves":"Save / load"}[target]
		button.pressed.connect(func(): opened.emit(target))
		actions.add_child(button)
	surface_toggle = Button.new()
	surface_toggle.text = "Surface tools"
	surface_toggle.toggle_mode = true
	surface_toggle.tooltip_text = "Show the original basin pages. This does not move your ship."
	actions.add_child(surface_toggle)
	road = Control.new()
	road.custom_minimum_size.y = 70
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
	ring.custom_minimum_size = Vector2(96, 96)
	ring.draw.connect(_draw_ring)
	pair.add_child(ring)
	flow = Control.new()
	flow.custom_minimum_size = Vector2(200, 96)
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.draw.connect(_draw_flow)
	pair.add_child(flow)

	var cargo := _panel(left, "In the hold", "Materials", "box")
	# The hold takes what height is left, so both columns end on one line.
	cargo.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	strip = GridContainer.new()
	strip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	strip.add_theme_constant_override("h_separation", 6)
	strip.add_theme_constant_override("v_separation", 6)
	strip.custom_minimum_size.y = 64
	strip.clip_contents = true
	cargo.add_child(strip)
	hold_bar = ProgressBar.new()
	hold_bar.show_percentage = false
	hold_bar.max_value = 1.0
	hold_bar.custom_minimum_size.y = 8
	cargo.add_child(hold_bar)
	hold_words = Look.text("", 14, Look.MUTED)
	hold_words.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hold_words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hold_words.size_flags_stretch_ratio = 2.0
	hold_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# Beside the title: the panel has to fit a small window.
	cargo.get_child(0).add_child(hold_words)
	cargo.get_child(0).move_child(hold_words, 2)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	row.add_child(right)
	var ground := _panel(right, "Where you are", "Map", "Map")
	ground_panel = ground.get_parent()
	fleet = _panel(right, "Fleet", "", "")
	fleet.get_parent().hide()
	fleet.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	fleet_summary = Look.text("", 15, Look.INK)
	fleet_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fleet.add_child(fleet_summary)
	ground.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ground.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	chart = Control.new()
	chart.clip_contents = true
	chart.custom_minimum_size.y = 96
	chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chart.draw.connect(_draw_chart)
	ground.add_child(chart)
	relief = Relief.new()
	relief.show_behind_parent = true
	relief.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	chart.add_child(relief)
	var body := _panel(right, "Condition", "Diagnostics", "Diagnostics")
	gauges = Health.new()
	body.add_child(gauges)

func _panel(into: Control, title: String, module: String, sign_name: String) -> VBoxContainer:
	var plate := PanelContainer.new()
	plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	into.add_child(plate)
	var column := VBoxContainer.new()
	plate.add_child(column)
	var head := HBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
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
	var orbital := bool(host.terminal.recovery.departure_info().get("in_orbit", false))
	show_command(orbital, host.sim.get_works() if orbital else {})
	power = s.get("survival_energy", {})
	gauges.present(s.get("integrity", {}))
	var have: Dictionary = Achievements.read(host)
	steps.clear()
	for stop in ROAD:
		var done := 0.0
		for need: String in stop[2]:
			done += float(_has(need, have, s))
		steps.append(float(bool(host.eye_online)) if stop[2].is_empty() else done/stop[2].size())
	_show_hold(s)
	spots.assign(host.terminal.map_screen.collect() if host.eye_online and not orbital else [])
	chart.queue_redraw()
	for part in [road, ring, flow]:
		part.queue_redraw()

func show_command(orbital: bool, works: Dictionary) -> void:
	launch_panel.visible = not orbital
	ground_panel.visible = not orbital
	bridge.get_parent().visible = orbital
	fleet.get_parent().visible = orbital
	if orbital:
		dock_summary.text = dock_goal(works)
		fleet_summary.text = fleet_report(works)

static func fleet_report(w: Dictionary) -> String:
	if w.is_empty():
		return "Dock offline. Check flight guidance for the next rendezvous."
	var count := "%d diggers   /   %d survey probes   /   %d freighters" % [
		w["diggers"], w["probes"].size(), w["freighters"].size()]
	var progress := "%d of %d surveyed" % [w["seen"], w["bodies"].size()]
	var repair := "Main engine repaired" if w["engine"] else "Heavy metal: %.1f of %.1f kg for engine repair" % [
		w["heavy_kg"], w["engine_heavy_kg"]]
	return "\n".join([count, progress, repair])

static func dock_goal(w: Dictionary) -> String:
	if w.is_empty():
		return "Join the stern, weld the hull and build an asteroid dock."
	if w["engine"]:
		return "Choose a successor design at the dock or review the fleet and its routes."
	if not w["all_seen"]:
		if w["probes"].is_empty():
			return "Build a survey probe in Fleet to find new mining sites."
		return "Survey running. Use T in flight to advance time, or direct a digger in Fleet." if w["surveying"] else "Resume the survey in Fleet to unlock freighters."
	if w["heavy_kg"] >= w["engine_heavy_kg"]:
		return "Main engine repair needs %.0f kg iron and %.0f kg heavy metal at the dock." % [w["engine_iron_kg"], w["engine_heavy_kg"]]
	return "Build a freighter in Fleet to reach the iron splinter." if w["freighters"].is_empty() else "Check freight routes to the iron splinter for heavy metal."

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
	# As many as the window has room for; asking the strip itself would only ever let it grow.
	var many := clampi(int((get_viewport_rect().size.x - 330.0)*0.58/82.0), 4, 12)
	# A tall window shows more rows of them instead of taller tiles.
	strip.columns = many
	many *= clampi(1 + int((get_viewport_rect().size.y - 720.0)/90.0), 1, 4)
	var key := var_to_str(items.map(func(i): return [i["key"], i.get("tint")])) + str(many)
	if key == strip_shown:
		return
	strip_shown = key
	for child in strip.get_children():
		strip.remove_child(child)
		child.queue_free()
	for item in items.slice(0, many):
		var well := PanelContainer.new()
		well.add_theme_stylebox_override("panel", Look.box(Look.BASALT.darkened(0.12), 3, 3, 8))
		well.tooltip_text = "%s, %s" % [item["name"], item["amount"]]
		var picture := TextureRect.new()
		picture.texture = item["picture"]
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		picture.custom_minimum_size = Vector2(68, 56)
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		well.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		well.size_flags_vertical = Control.SIZE_EXPAND_FILL
		well.add_child(picture)
		well.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		well.gui_input.connect(func(event):
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				opened.emit("Materials")
				host.terminal.material_browser.pick(item))
		strip.add_child(well)
	# The free places: a first specimen has somewhere to go.
	for i in range(mini(items.size(), many), many):
		var free := PanelContainer.new()
		free.add_theme_stylebox_override("panel", Look.box(Color(Look.BASALT, 0.35), 3, 3, 8, Color(Look.LINE, 0.45)))
		free.custom_minimum_size = Vector2(68, 56)
		free.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		free.size_flags_vertical = Control.SIZE_EXPAND_FILL
		strip.add_child(free)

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
	var y := 24.0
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
		# Where the stops stand close, a name of two words takes two lines.
		var lines: PackedStringArray = ROAD[i][0].split(" ") if gap < 84.0 else PackedStringArray([ROAD[i][0]])
		for n in lines.size():
			var words := font.get_string_size(lines[n], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			road.draw_string(font, Vector2(clampf(at.x - words*0.5, 0.0, road.size.x - words), y + r + (24.0 if gap >= 84.0 else 18.0) + 15.0*n), lines[n], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Look.AMBER if here else Look.INK if done else Look.MUTED)

func _draw_ring() -> void:
	if power.is_empty():
		return
	var middle := ring.size*0.5
	var share := clampf(float(power["charge_fraction"]), 0.0, 1.0)
	var ink := Look.RED if power["critical"] else Look.ICE
	ring.draw_arc(middle, 41.0, 0.0, TAU, 72, Look.RAISED, 9.0, true)
	if share > 0.0:
		ring.draw_arc(middle, 41.0, -PI*0.5, -PI*0.5 + TAU*share, 72, ink, 9.0, true)
	var font := Look.lettering(0.4)
	var text := "%d%%" % floori(share*100.0)
	ring.draw_string(font, middle + Vector2(-font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x*0.5, 5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Look.INK)
	var under := "%.0f kJ" % (float(power["reserve_j"])/1000.0)
	ring.draw_string(font, middle + Vector2(-font.get_string_size(under, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x*0.5, 21), under, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Look.MUTED)

## What comes in and what goes out, as two bars on one scale.
func _draw_flow() -> void:
	if power.is_empty():
		return
	var font := Look.lettering(0.2)
	var most := maxf(maxf(float(power["generation_w"]), float(power["load_w"])), 60.0)
	var wide := flow.size.x
	for row in [[2.0, "sun", "Coming in from the sun", float(power["generation_w"]), Look.AMBER], [52.0, "load", "Used by what is switched on", float(power["load_w"]), Look.ICE]]:
		var y: float = row[0]
		flow.draw_texture_rect(Icons.get_icon(row[1], 24, row[4]), Rect2(0, y, 26, 26), false)
		flow.draw_string(font, Vector2(36, y + 14), row[2], HORIZONTAL_ALIGNMENT_LEFT, wide - 100.0, 15, Look.INK)
		flow.draw_string(font, Vector2(36, y + 14), "%.0f W" % row[3], HORIZONTAL_ALIGNMENT_RIGHT, wide - 36.0, 17, row[4])
		flow.draw_style_box(Look.box(Look.RAISED, 0, 0, 5), Rect2(36, y + 23, wide - 36.0, 10))
		if row[3] > 0.0:
			var long := maxf((wide - 36.0)*float(row[3])/most, 10.0)
			flow.draw_style_box(Look.box(row[4], 0, 0, 5), Rect2(36, y + 23, long, 10))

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
	relief.show_ground(middle, scale_px, 0.0, host.site_guide.seen_ground(spots), host.terminal.map_screen.knows_rift())
	var spot := func(at: Vector2) -> Vector2: return chart.size*0.5 + Vector2(at.y - middle.y, middle.x - at.x)*scale_px
	var down: Array[Vector2] = []
	for s in spots:
		var at: Vector2 = spot.call(s["at"])
		if s["id"] == "ledge" or down.any(func(p): return p.distance_to(at) < 13.0):
			continue
		down.append(at)
		Marks.badge(chart, at, s, MapScreen.INK[s["kind"]], 9.0)
	Marks.dart(chart, spot.call(now), deg_to_rad(host.terminal.recovery.heading()), 11.0)
