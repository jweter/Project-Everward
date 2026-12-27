extends VBoxContainer
## Engineering inspection of the actual scene geometry; not a second sensor.
## The picture shows only the wreck (its own render layer), and every mount on
## it is outlined and named from live native receipts, so an empty mount, a
## planned part and an installed part never look alike (D16).
const Look = preload("res://earned_eye/interface_theme.gd")
const Readout = preload("res://earned_eye/readout.gd")
const KINDS := ["battery", "metrology", "tray", "drive", "collector", "screen"]
const TITLES := {"battery":"Auxiliary battery", "metrology":"Density instrument", "tray":"Storage tray", "drive":"Ground drive", "collector":"Solar collector", "screen":"Fragment screen"}
## What the mount is for, shown while nothing is installed on it.
const PURPOSE := {"battery":"adds reserve capacity", "metrology":"measures apparent density", "tray":"adds storage", "drive":"moves the wreck over ground", "collector":"adds solar power", "screen":"sorts crushed fragments"}
## Engineering project id -> the mount its part goes on.
const PLANNED := {"battery":"battery", "propulsion":"drive", "solar":"collector"}
## Half extents of each mounted part, in metres on the rear face.
const EXTENT := {"tray":Vector2(0.075, 0.06), "battery":Vector2(0.135, 0.095), "metrology":Vector2(0.10, 0.09), "collector":Vector2(0.12, 0.12), "drive":Vector2(0.125, 0.11), "screen":Vector2(0.10, 0.09)}
const VIEW_LAYER := 1 << 9
const HOME_TURN := Vector2(-0.30, 0.20)
const FULL_SIZE := 2.35
const FULL_CENTER := Vector3(0, 0.17, 0)
const FOCUS_SIZE := 0.78
const MIN_ZOOM_FACTOR: float = 0.4
const MAX_ZOOM_FACTOR: float = 2.5
signal news_forgotten
var host: Node
var feed: SubViewport
var screen: TextureRect
var overlay: Control
var status: Label
var report: VBoxContainer
var news: Label
var camera: Camera3D
var xrf_focus: CheckButton
var before_toggle: CheckButton
var zoom_in_button: Button
var zoom_out_button: Button
var reset_view_button: Button
var picks: Dictionary = {}
var zoom_factor: float = 1.0
var turn := HOME_TURN
## Mount being inspected, or "" for the whole rear core.
var selected := ""
var last_enabled: bool = false
var last_online: bool = false
## Installed kinds seen so far; null until the first look, so a loaded
## campaign's older parts are never announced as new.
var known: Variant = null
var fresh := ""
var layered := false
var layered_parts: Array = []
var hits: Dictionary = {}

func mount(eye: Node) -> void:
	host = eye
	news = Label.new()
	news.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	news.add_theme_color_override("font_color", Look.GREEN)
	news.hide()
	add_child(news)
	feed = SubViewport.new()
	feed.name = "InstalledHardwareViewport"
	feed.size = Vector2i(960, 440)
	feed.render_target_update_mode = SubViewport.UPDATE_DISABLED
	feed.msaa_3d = Viewport.MSAA_4X
	feed.world_3d = host.get_world_3d()
	add_child(feed)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = FULL_SIZE
	camera.near = 0.03
	camera.far = 30.0
	camera.cull_mask = VIEW_LAYER
	# A plain, evenly lit backdrop: the drawing reads the same day or night.
	var studio := Environment.new()
	studio.background_mode = Environment.BG_COLOR
	studio.background_color = Look.BASALT.lightened(0.04)
	studio.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	studio.ambient_light_color = Color(0.86, 0.92, 1.0)
	studio.ambient_light_energy = 1.1
	studio.tonemap_mode = Environment.TONE_MAPPER_AGX
	studio.tonemap_exposure = 1.5
	studio.ssao_enabled = true
	studio.ssao_radius = 0.25
	studio.ssao_intensity = 2.5
	camera.environment = studio
	feed.add_child(camera)
	camera.current = true
	screen = TextureRect.new()
	screen.texture = feed.get_texture()
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode = TextureRect.STRETCH_SCALE
	screen.size_flags_vertical = Control.SIZE_EXPAND_FILL
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(screen)
	overlay = Control.new()
	screen.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.draw.connect(draw_callouts)
	overlay.gui_input.connect(on_picture_input)
	overlay.mouse_filter = Control.MOUSE_FILTER_PASS
	screen.resized.connect(func():
		if screen.size.x >= 2.0 and screen.size.y >= 2.0:
			feed.size = Vector2i(screen.size)
			overlay.queue_redraw())
	var pick_row := HFlowContainer.new()
	add_child(pick_row)
	for kind in KINDS:
		var pick := Button.new()
		pick.toggle_mode = true
		pick.pressed.connect(select.bind(kind))
		pick_row.add_child(pick)
		picks[kind] = pick
	var zoom_row := HFlowContainer.new()
	add_child(zoom_row)
	reset_view_button = Button.new()
	reset_view_button.text = "Whole rear core"
	reset_view_button.pressed.connect(func():
		if reset_view_button.disabled:
			return
		zoom_factor = 1.0
		turn = HOME_TURN
		selected = ""
		represent())
	zoom_row.add_child(reset_view_button)
	zoom_out_button = Button.new()
	zoom_out_button.text = "Zoom out"
	zoom_out_button.pressed.connect(func(): adjust_zoom(1.25))
	zoom_row.add_child(zoom_out_button)
	zoom_in_button = Button.new()
	zoom_in_button.text = "Zoom in"
	zoom_in_button.pressed.connect(func(): adjust_zoom(1.0/1.25))
	zoom_row.add_child(zoom_in_button)
	before_toggle = CheckButton.new()
	before_toggle.text = "Show before installation"
	before_toggle.hide()
	before_toggle.toggled.connect(func(_on: bool): represent())
	zoom_row.add_child(before_toggle)
	xrf_focus = CheckButton.new()
	xrf_focus.text = "Inspect port XRF attachment"
	xrf_focus.hide()
	xrf_focus.toggled.connect(func(_enabled: bool): represent())
	zoom_row.add_child(xrf_focus)
	# The label keeps the plain report; the readout lays it out.
	status = Label.new()
	status.hide()
	add_child(status)
	report = Readout.new()
	add_child(report)
	var note := Label.new()
	note.text = "Engineering reconstruction of the mounted hardware, not a physical external camera. Geometry is provisional; native installation receipts alone grant capacity. Drag the picture to turn it."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.theme_type_variation = "MutedLabel"
	add_child(note)
	present(false, false)

func represent() -> void:
	present(last_enabled, last_online and host.eye_online)

func adjust_zoom(factor: float) -> void:
	if zoom_in_button.disabled:
		return
	zoom_factor = clampf(zoom_factor*factor, MIN_ZOOM_FACTOR, MAX_ZOOM_FACTOR)
	represent()

func select(kind: String) -> void:
	if zoom_in_button.disabled:
		represent()
		return
	selected = "" if selected == kind else kind
	zoom_factor = 1.0
	before_toggle.set_pressed_no_signal(false)
	xrf_focus.set_pressed_no_signal(false)
	if kind == fresh:
		fresh = ""
	represent()

func on_picture_input(event: InputEvent) -> void:
	if zoom_in_button.disabled:
		return
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		turn.x = clampf(turn.x - event.relative.x*0.008, -1.1, 1.1)
		turn.y = clampf(turn.y + event.relative.y*0.008, -0.35, 1.0)
		represent()
		overlay.accept_event()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for kind in hits:
			if (hits[kind] as Rect2).has_point(event.position):
				select(kind)
				overlay.accept_event()
				return

## A restored save is not a new achievement.
func forget_news() -> void:
	known = null
	fresh = ""
	news_forgotten.emit()
	represent()

func watch_news(installed: Dictionary) -> void:
	if known != null:
		for kind in installed:
			if not known.has(kind):
				fresh = kind
		if not fresh.is_empty() and not installed.has(fresh):
			fresh = ""
	known = installed.keys()

static func capability(kind: String, item: Dictionary) -> String:
	match kind:
		"tray": return "+%.2f kg storage" % item["capacity_kg"]
		"battery": return "+%.1f kJ reserve capacity" % (item["capacity_j"]/1000.0)
		"collector": return "+%.3f W peak" % item["peak_w"]
		"drive": return "%.0f N force proxy" % item["force_n"]
		"screen": return "fragment classification attachment"
	return "apparent-density instrument"

func planned_kind() -> String:
	var terminal: Variant = host.get("terminal")
	return PLANNED.get(terminal.chosen_id, "") if terminal != null else ""

## installed, planned or empty: always from receipts and the player's own goal.
func state_of(kind: String) -> String:
	if host.installed_hardware.installed.has(kind):
		return "installed"
	return "planned" if planned_kind() == kind else "empty"

func summary(kind: String) -> String:
	match state_of(kind):
		"installed":
			# The two instruments carry no number, so say what they do.
			return PURPOSE[kind] if kind in ["metrology", "screen"] else capability(kind, host.installed_hardware.installed[kind])
		"planned": return "your goal, not built yet"
	return "empty mount"

func state_color(kind: String) -> Color:
	match state_of(kind):
		"installed": return Look.GREEN
		"planned": return Look.AMBER
	return Look.MUTED

# The wreck, its parts and the arm join the drawing's layer; terrain does not.
func join_layer() -> void:
	# Lenses and the fan are fitted while the game runs, so look again after each.
	var detail = host.get("hull_detail")
	var hull = detail.hull if detail != null else null
	var parts := [hull.eye_stage, hull.eye_filters, hull.fan != null] if hull != null else []
	if layered and parts == layered_parts:
		return
	layered_parts = parts
	for source in [host.get("wreck_model"), host.get("native_arm"), host.get("brace_arm")]:
		if source == null:
			return
		for node in source.find_children("*", "VisualInstance3D", true, false):
			if not node is Light3D:
				node.layers |= VIEW_LAYER
	layered = true

func present(enabled: bool, online: bool) -> void:
	# Remember refusals too: controls may not resurrect a previously authorized feed.
	last_enabled = enabled
	last_online = online
	var hardware: Node3D = host.installed_hardware
	var active := enabled and online and hardware != null and hardware.core != null
	if hardware != null:
		watch_news(hardware.installed)
	var arm: Node3D = host.native_arm
	var xrf_available: bool = active and arm != null and arm.xrf_attachment.is_visible_in_tree()
	xrf_focus.visible = xrf_available
	if not xrf_available:
		xrf_focus.set_pressed_no_signal(false)
	screen.visible = active
	screen.custom_minimum_size.y = clampf(get_viewport().get_visible_rect().size.y*0.44, 230.0, 520.0) if is_inside_tree() else 230.0
	for button in [zoom_in_button, zoom_out_button, reset_view_button]:
		button.disabled = not active
	for kind in picks:
		picks[kind].disabled = not active
	feed.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE if active else SubViewport.UPDATE_DISABLED
	if not active:
		news.hide()
		before_toggle.hide()
		hits.clear()
		status.text = "Hardware inspection unavailable: restore optics and open Hardware." if hardware != null else "Mount geometry unavailable."
		report.present(status.text)
		return
	join_layer()
	for kind in picks:
		picks[kind].text = TITLES[kind]
		picks[kind].tooltip_text = summary(kind).capitalize() if state_of(kind) != "installed" else "Installed: " + summary(kind)
		picks[kind].set_pressed_no_signal(kind == selected)
	news.visible = not fresh.is_empty()
	if news.visible:
		news.text = "New: %s installed. Before: empty mount. Now: %s." % [TITLES[fresh], capability(fresh, hardware.installed[fresh])]
	before_toggle.visible = hardware.installed.has(selected)
	if not before_toggle.visible:
		before_toggle.set_pressed_no_signal(false)
	show_before(hardware)
	aim(hardware)
	var lines: Array[String] = ["INSTALLED HARDWARE // REAR CORE"]
	for kind in (KINDS if selected.is_empty() else [selected]):
		if not hardware.installed.has(kind):
			lines.append("%s: %s (%s)" % [TITLES[kind], summary(kind), PURPOSE[kind]])
			continue
		var item: Dictionary = hardware.installed[kind]
		lines.append("%s: %s" % [TITLES[kind], capability(kind, item)])
		lines.append("Made from: %s | %.3f kg" % [item["lot"], item["mass_kg"]])
	if xrf_available:
		lines.append("XRF (X-ray fluorescence spectroscopy): %s | %.3f kg precursor | %s" % [arm.xrf_receipt["lot"], arm.xrf_receipt["mass_kg"], "reference checked" if arm.xrf_receipt["reference_checked"] else "reference check required"])
		if xrf_focus.button_pressed:
			var target: Vector3 = arm.xrf_attachment.to_global(Vector3(0.10, 0, 0))
			var basis: Basis = arm.xrf_attachment.global_basis
			camera.size = 0.40
			camera.global_position = target + basis.x.normalized()*0.65 + basis.z.normalized()*0.45 + basis.y.normalized()*0.12
			camera.look_at(target, basis.y.normalized())
			lines = ["PORT XRF PROTOTYPE | " + String(arm.xrf_receipt["lot"]), "Reference checked" if arm.xrf_receipt["reference_checked"] else "Reference check required", "Provisional housing only; not a new native collision shape or actual instrument design."]
	status.text = "\n".join(lines)
	report.present(status.text)
	overlay.queue_redraw()

# View only: the part leaves this drawing's layer, never the wreck.
func show_before(hardware: Node3D) -> void:
	var parts: Variant = hardware.get("parts")
	if parts == null:
		return
	for kind in parts:
		var hidden: bool = before_toggle.button_pressed and kind == selected
		for node in parts[kind].find_children("*", "VisualInstance3D", true, false):
			node.set_layer_mask_value(10, not hidden)

func aim(hardware: Node3D) -> void:
	var center := FULL_CENTER
	camera.size = FULL_SIZE*zoom_factor
	if hardware.mounts.has(selected):
		center = hardware.mounts[selected].position
		camera.size = FOCUS_SIZE*zoom_factor
	# Core-local -z points out of the rear face.
	var away := Vector3(sin(turn.x)*cos(turn.y), sin(turn.y), -cos(turn.x)*cos(turn.y))
	camera.global_position = hardware.core.to_global(center + away*4.0)
	camera.look_at(hardware.core.to_global(center), hardware.core.global_basis.y.normalized())

## Outline of one mount as fractions of the picture (0 to 1 on each axis).
func outline(kind: String) -> PackedVector2Array:
	var hardware: Node3D = host.installed_hardware
	var at: Vector3 = hardware.mounts[kind].position
	var e: Vector2 = EXTENT[kind]
	var points := PackedVector2Array()
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var p: Vector3 = hardware.core.to_global(at + Vector3(corner.x*e.x, corner.y*e.y, -0.02))
		points.append(camera.unproject_position(p)/Vector2(feed.size))
	return points

func draw_callouts() -> void:
	hits.clear()
	if zoom_in_button.disabled or xrf_focus.button_pressed:
		return
	var font := ThemeDB.fallback_font
	var area := overlay.size
	overlay.draw_string(font, Vector2(12, 20), "Your old body, seen from behind" if host.sim != null and host.sim.has_method("get_legacy") and not host.sim.get_legacy().get("first", true) else "Rear of the wreck, seen from behind", HORIZONTAL_ALIGNMENT_LEFT, -1, Look.BODY, Look.INK)
	overlay.draw_string(font, Vector2(12, 38), "Engineering reconstruction, not a camera", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Look.MUTED)
	overlay.draw_string(font, Vector2(12, area.y - 10), "Port side", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Look.MUTED)
	overlay.draw_string(font, Vector2(area.x - 92, area.y - 10), "Starboard side", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Look.MUTED)
	var shown: Array = KINDS if selected.is_empty() else [selected]
	var sides := {-1:[], 1:[]}
	for kind in shown:
		if not host.installed_hardware.mounts.has(kind):
			continue
		var points := outline(kind)
		for i in points.size():
			points[i] *= area
		var middle := (points[0] + points[2])*0.5
		var before: bool = before_toggle.button_pressed and kind == selected
		var color := Look.MUTED if before else state_color(kind)
		var ring := points.duplicate()
		ring.append(points[0])
		if state_of(kind) == "installed" and not before:
			overlay.draw_colored_polygon(points, Color(color, 0.05))
			overlay.draw_polyline(ring, color, 2.0, true)
		else:
			for i in 4:
				overlay.draw_dashed_line(ring[i], ring[i + 1], color, 1.5, 6.0)
		var box := Rect2(points[0], Vector2.ZERO)
		for p in points:
			box = box.expand(p)
		hits[kind] = box
		# The middle pair is reached from above and below, so no leader line
		# crosses a neighbouring mount.
		var side := -1 if kind in ["battery", "drive", "metrology"] else 1
		var end := Vector2(box.position.x if side < 0 else box.end.x, middle.y)
		var order := middle.y
		if kind == "metrology":
			end = Vector2(middle.x, box.position.y)
			order = -INF
		elif kind == "collector":
			end = Vector2(middle.x, box.end.y)
			order = INF
		sides[side].append({"kind":kind, "end":end, "order":order, "color":color, "text":"before: empty mount" if before else summary(kind)})
	for side in sides:
		var column: Array = sides[side]
		column.sort_custom(func(a, b): return a["order"] < b["order"])
		for i in column.size():
			var row: Dictionary = column[i]
			var kind: String = row["kind"]
			var width := 190.0
			# On a wide picture the labels stay close to the wreck.
			var reach := minf(area.x*0.5 - 12.0, area.y*0.75 + width)
			var x: float = area.x*0.5 - reach if side < 0 else area.x*0.5 + reach - width
			var y: float = 58.0 + (area.y - 96.0)*(float(i) + 0.5)/float(column.size())
			var plate := Rect2(x, y - 19, width, 38)
			var start := Vector2(plate.end.x if side < 0 else plate.position.x, y)
			var end: Vector2 = row["end"]
			overlay.draw_line(start, end, Color(row["color"], 0.8), 1.5, true)
			overlay.draw_circle(end, 3.0, row["color"])
			overlay.draw_rect(plate, Look.PANEL)
			overlay.draw_rect(Rect2(plate.position, Vector2(3, plate.size.y)), row["color"])
			overlay.draw_string(font, plate.position + Vector2(10, 16), TITLES[kind], HORIZONTAL_ALIGNMENT_LEFT, width - 14, 14, Look.INK)
			overlay.draw_string(font, plate.position + Vector2(10, 32), row["text"], HORIZONTAL_ALIGNMENT_LEFT, width - 14, 12, row["color"])
			hits[kind] = (hits[kind] as Rect2) if (hits[kind] as Rect2).has_area() else plate
