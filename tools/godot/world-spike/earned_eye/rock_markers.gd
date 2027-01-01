extends Control
## Brackets over the rocks the probe already knows, drawn on the optical feed.
## They mark recorded positions only: an unsurveyed rock never gets one.
const Look = preload("res://earned_eye/interface_theme.gd")
const Navigation = preload("res://earned_eye/survey_navigation.gd")
const CrashSite = preload("res://earned_eye/crash_site.gd")
const BuildingOutline = preload("res://earned_eye/building_outline.gd")
const EDGE := 26.0
const GOAL_REACHED_M := 0.3
const PARKING_Y := -1.0
const GOAL_FONT := 18
const MACHINES := ["FURNACE", "TENDER", "ENGINE BELL", "DEBRIS SHIELD", "BURST TANK"]
var host: Node
var marks: Array[Dictionary] = []
## The one spot to drive to now: a pin standing on it, or an arrow at the edge of the picture.
var goal_mark: Dictionary = {}
## The buildings at the crash site, and the frame of the one that comes next.
var places: Array[Dictionary] = []
const PLACE_RANGE_M := 12.0
var outline: BuildingOutline
var outline_key: Array = []
var outline_lines := PackedVector2Array()

func mount(eye: Node) -> void:
	host = eye
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

## The 16:9 feed as drawn: it covers the window, so it may run past two edges.
func feed_rect() -> Rect2:
	var view: Control = host.image
	var shape := Vector2(host.feed.size)
	var fit := maxf(view.size.x/shape.x, view.size.y/shape.y)
	return Rect2(view.position + (view.size - shape*fit)*0.5, shape*fit)

func refresh() -> void:
	var panel = host.terminal.recovery if host.terminal != null else null
	visible = panel != null and host.eye_online and not host.terminal.menu.visible and host.camera != null
	marks.clear()
	places.clear()
	goal_mark = {}
	if not visible:
		return
	goal_mark = place_goal(panel)
	mark_places()
	var known: Array = panel.known_floor_rocks()
	# From the crash point only surveyed crags are marked; outcrop E joins on the way down.
	if not panel.off_spine():
		known = known.filter(func(r): return r["id"] != CrashSite.FLOOR["id"] or is_selected(r["id"]))
	for rock in known:
		marks.append(place(rock, panel.rock_offset(rock).length()))
	var kiln: Dictionary = panel.furnace_info()
	if bool(kiln.get("built", false)):
		var mark := place({"id":"FURNACE", "native":Array(kiln["hearth"]), "radius":float(kiln["hearth_radius"])}, panel.furnace_offset(kiln).length())
		mark["name"] = "FURNACE"
		mark["tag"] = panel.furnace_tag(kiln)
		marks.append(mark)
		# Out on its round the tender has a mark of its own; at the furnace that one serves.
		var bot: Dictionary = panel.tender_info()
		if String(bot.get("state", "")) in ["to_rock", "chiselling", "to_dock"]:
			var spot: PackedFloat64Array = bot["position"]
			var mid := [spot[0], spot[1], spot[2]]
			var out := place({"id":"TENDER", "native":mid, "radius":0.3}, host.camera.global_position.distance_to(CrashSite.point(mid)))
			out["name"] = "TENDER"
			out["tag"] = {"to_rock":"on its way out", "chiselling":"chiselling", "to_dock":"bringing rock home"}[bot["state"]]
			marks.append(out)
	if panel.off_spine():
		for hulk in panel.salvage_info().get("hulks", []):
			if float(hulk["left_kg"]) <= 0.0:
				continue
			var lies := place({"id":"WRECK", "native":Array(hulk["center"]), "radius":float(hulk["radius"])}, panel.hulk_offset(hulk).length())
			lies["name"] = String(panel.HULK_NAMES[hulk["section"]]).to_upper()
			lies["tag"] = panel.hulk_tag(hulk)
			marks.append(lies)
	# The pinned waypoint gets first claim on an edge slot, even if it is farther away.
	marks.sort_custom(func(a,b):
		if bool(a.get("selected",false)) != bool(b.get("selected",false)):
			return bool(a.get("selected",false))
		if a["metres"] != b["metres"]:
			return a["metres"] < b["metres"]
		return a["name"] < b["name"])
	queue_redraw()

func mark_places() -> void:
	if host.worker_view != null and host.worker_view.driving():
		return
	var next: Dictionary = host.terminal.planned_building()
	var job := String(host.sim.get_outcrop_job().get("kind", "")) if host.sim.has_method("get_outcrop_job") else ""
	for site in CrashSite.BUILDINGS:
		var stands: bool = not host.sim.get_body_center(site["id"]).is_empty()
		if not stands and next.get("id", "") != site["id"]:
			continue
		var at := CrashSite.point(site["native"])
		var far: float = host.camera.global_position.distance_to(at)
		if far > PLACE_RANGE_M:
			continue
		var name := String(site["name"]).to_upper()
		# The distance is the one the guide gives: over the ground, from the probe.
		var from: PackedFloat64Array = host.sim.get_position()
		var mark := place({"id": site["id"], "native": site["native"], "radius": site["radius"]}, Vector2(site["native"][0] - from[0], site["native"][1] - from[1]).length())
		mark["name"] = name if stands else "BUILDING: " + name if job == site["kind"] else name + " GOES HERE"
		mark["planned"] = not stands
		mark["frame"] = frame_of(site["id"]) if not stands and mark["side"] == 0 else PackedVector2Array()
		places.append(mark)

## The building itself as lines in the picture, as pairs of points.
func frame_of(id: String) -> PackedVector2Array:
	if host.crash_site == null:
		return PackedVector2Array()
	if outline == null:
		outline = BuildingOutline.new(host.crash_site)
	var camera: Camera3D = host.camera
	var key: Array = [id, camera.global_transform, camera.fov, feed_rect()]
	if key != outline_key:
		outline_key = key
		var area := feed_rect()
		var shape := Vector2(host.feed.size)
		outline_lines = outline.lines(id, camera, func(at: Vector3) -> Vector2: return area.position + camera.unproject_position(at)/shape*area.size)
	return outline_lines

## José's own goal while he drives, else the one NEXT asks for.
func goal_spot(panel) -> Vector2:
	if host.time_lapse.active or (host.worker_view != null and host.worker_view.driving()):
		return Vector2.INF
	if host.sim.has_method("get_hop") and host.sim.get_hop().get("in_flight", false):
		return Vector2.INF
	return panel.jose_target(panel.jose_places()[panel.jose_place]) if panel.jose_engaged else host.terminal.drive_goal

func place_goal(panel) -> Dictionary:
	var spot := goal_spot(panel)
	if not spot.is_finite():
		return {}
	var at: PackedFloat64Array = host.sim.get_position()
	var way := spot - Vector2(at[0], at[1])
	if way.length() < GOAL_REACHED_M:
		return {}
	var bearing := Navigation.bearing(way, panel.heading())
	var mark := {"spot":spot, "metres":way.length(), "bearing":bearing,
		"text":"%s  %s" % ["JOSÉ DRIVES HERE" if panel.jose_engaged else "DRIVE HERE", host.direction_text(way)]}
	# The parking spot lies on the rock where the probe woke, everything else on open ground.
	var foot := CrashSite.point([spot.x, spot.y, 0.0])
	foot.y = PARKING_Y if spot.length() < 1.0 else host.crash_ground.ground_y(foot.x, foot.z) if host.crash_ground != null else CrashSite.point([0, 0, -3.75]).y
	var camera: Camera3D = host.camera
	var local := camera.global_transform.affine_inverse()*foot
	var area := feed_rect()
	var open := Navigation.visible_feed(area, size)
	open.end.y = minf(open.end.y, host.status_panel.get_global_rect().position.y - global_position.y)
	mark["foot"] = Vector2.INF
	if local.z < -0.1:
		var seen := area.position + camera.unproject_position(foot)/Vector2(host.feed.size)*area.size
		if seen.x > open.position.x + EDGE and seen.x < open.end.x - EDGE and seen.y > open.position.y + EDGE:
			# Too near to see its foot: the pin stands on the lower edge, still above the right place.
			mark["under"] = seen.y > open.end.y - EDGE
			mark["foot"] = Vector2(seen.x, minf(seen.y, open.end.y - EDGE))
	if not mark["foot"].is_finite() and absf(bearing) < 30.0:
		# The eye sits ahead of the hull's middle, so the last steps lie right under the picture.
		mark["under"] = true
		mark["foot"] = Vector2(open.get_center().x + open.size.x*bearing/90.0, open.end.y - EDGE)
	if not mark["foot"].is_finite():
		mark["side"] = 1 if bearing > 0.0 else -1
	return mark

func is_selected(id: String) -> bool:
	var panel = host.terminal.recovery
	if panel.navigation == null or panel.navigation.selected_id != id or not panel.optical_online():
		return false
	if host.time_lapse.active or (host.sim.has_method("get_hop") and host.sim.get_hop().get("in_flight",false)):
		return false
	return true

func place(rock: Dictionary, metres: float) -> Dictionary:
	# These rocks stand half buried, so aim at the half that shows.
	var at := CrashSite.point(rock["native"]) + Vector3.UP*float(rock["radius"])*0.4
	var camera: Camera3D = host.camera
	var local := camera.global_transform.affine_inverse()*at
	var area := feed_rect()
	var selected := is_selected(rock["id"])
	# At a worker's controls every distance counts from the worker.
	if host.worker_view != null and host.worker_view.driving():
		var from: PackedFloat64Array = host.worker_view.info["position"]
		metres = Vector2(float(rock["native"][0]) - from[0], float(rock["native"][1]) - from[1]).length()
	var mark := {"selected":selected,"name":"Ice seam" if rock["id"]==CrashSite.SEAM["id"] else String(rock["id"]).right(1).to_upper(), "native":rock["native"], "metres":metres, "side":0, "tag":host.terminal.recovery.light_tag(rock["id"])}
	var spot := camera.unproject_position(at)/Vector2(host.feed.size) if local.z < -0.1 else Vector2(-1, -1)
	var visible_area := Navigation.visible_feed(area,size)
	var projected := area.position+spot*area.size
	if local.z < -0.1 and visible_area.grow(-EDGE).has_point(projected):
		var edge := camera.unproject_position(at + camera.global_transform.basis.x*float(rock["radius"]))/Vector2(host.feed.size)
		mark["at"] = area.position + spot*area.size
		mark["half"] = clampf((edge.x - spot.x)*area.size.x*1.1, 9.0, 260.0)
	else:
		mark["side"] = 1 if local.x > 0.0 else -1
		mark["at"] = Vector2(visible_area.end.x - EDGE if local.x > 0.0 else visible_area.position.x + EDGE, visible_area.position.y + visible_area.size.y*0.40)
	return mark

# Far rocks first, and a label that would cover another moves up a line (or down one, with way 1).
func _clear_row(rows: Array[Rect2], box: Rect2, way := -1.0) -> Rect2:
	for tries in range(8):
		var hit := false
		for r in rows:
			if r.intersects(box):
				box.position.y = r.position.y - box.size.y - 1.0 if way < 0.0 else r.end.y + 1.0
				hit = true
		if not hit:
			break
	rows.append(box)
	return box

func _draw() -> void:
	var font := get_theme_default_font()
	var edge_count := {1:0, -1:0}
	var optical_area := Navigation.visible_feed(feed_rect(),size)
	var bottom := minf(optical_area.end.y,host.status_panel.get_global_rect().position.y-global_position.y)-6.0
	var rows: Array[Rect2] = []
	_draw_goal(font, rows, optical_area, bottom)
	_draw_places(font, rows, optical_area, bottom)
	var map: Array[Rect2] = []
	if host.site_guide != null and host.site_guide.covered().has_area():
		map.append(host.site_guide.covered())
	# Brackets come first: no label may cover the thing another one points at.
	var middle := feed_rect().get_center()
	var looked_at: Dictionary = {}
	for mark in marks:
		if mark["side"] == 0:
			var h := Vector2.ONE*(float(mark["half"]) + 3.0)
			rows.append(Rect2(mark["at"] - h, h*2.0))
			if not mark["name"] in MACHINES and (looked_at.is_empty() or absf(mark["at"].x - middle.x) < absf(looked_at["at"].x - middle.x)):
				looked_at = mark
	for mark in marks:
		var at: Vector2 = mark["at"]
		var selected: bool = mark.get("selected",false)
		var ink := Look.AMBER if selected else Look.ICE
		var text := "%s%s  %.0f m" % ["TARGET " if selected else "", mark["name"], mark["metres"]]
		var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.SMALL).x
		var side: int = mark["side"]
		if side == 0:
			# The little map already shows what stands behind it.
			if not map.is_empty() and map[0].has_point(at):
				continue
			var h: float = mark["half"]
			var arm := minf(h*0.5, 14.0)
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					var corner := at + Vector2(sx, sy)*h
					_line(corner, corner - Vector2(sx*arm, 0), ink)
					_line(corner, corner - Vector2(0, sy*arm), ink)
			# The label stays in the picture and never lies over another one.
			# Only the rock being looked at spells out its reading.
			var tag: String = mark["tag"] if mark["name"] in MACHINES or (mark == looked_at or selected) else ""
			var broad := maxf(wide, font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.SMALL).x)
			var line := 18.0
			var tall := line*(1.0 if tag.is_empty() else 2.0)
			var box := Rect2(at.x - broad*0.5, maxf(at.y - h - tall - 5.0, 6.0), broad, tall)
			if mark["name"] in MACHINES:
				# Under it on one line: above are the dish and the rocks' own labels.
				text = "%s  %s" % [text, tag]
				tag = ""
				wide = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.SMALL).x
				broad = wide
				box = _clear_row(rows, Rect2(at.x - broad*0.5, at.y + h + 5.0, broad, line), 1.0)
				if box.end.y > host.status_panel.get_global_rect().position.y - 6.0:
					rows.pop_back()
					box = _clear_row(rows, Rect2(at.x - broad*0.5, maxf(at.y - h - line - 5.0, 6.0), broad, line))
			else:
				if not map.is_empty() and map[0].intersects(box):
					box.position.y = at.y + h + 5.0
				box = _clear_row(rows, box, 1.0 if box.position.y > at.y else -1.0)
			box.position.x = clampf(box.position.x, 12.0, maxf(size.x - broad - 12.0, 12.0))
			_text(font, box.position + Vector2((broad - wide)*0.5, 13.0), text, ink)
			if not tag.is_empty():
				_text(font, box.position + Vector2(0, 13.0 + line), tag, ink)
		else:
			# Sorted selected first, then by range. Displacement does not consume
			# the three available slots; labels never escape the visible feed.
			if edge_count[side] >= 3:
				continue
			var plate := Rect2(at.x - wide - 14.0 if side > 0 else at.x - 2.0, at.y - 10.0, wide + 18.0, 20.0)
			plate = Navigation.edge_slot(plate,rows+map,optical_area.position.y+6.0,bottom)
			if not plate.has_area():
				continue # Persistent HUD still reports the waypoint even in a cramped view.
			edge_count[side] += 1
			rows.append(plate)
			at.y = plate.position.y+10.0
			var tip := at + Vector2(side*10.0, 0)
			_line(tip, tip + Vector2(-side*9.0, -8.0), ink)
			_line(tip, tip + Vector2(-side*9.0, 8.0), ink)
			_text(font, at + Vector2(-wide - 8.0 if side > 0 else 8.0, 5.0), text, ink)

## A name on what stands there, a frame in amber where something will stand.
func _draw_places(font: Font, rows: Array[Rect2], area: Rect2, bottom: float) -> void:
	for mark in places:
		var planned: bool = mark["planned"]
		var ink := Look.AMBER if planned else Look.GREEN
		var text := "%s  %.0f m" % [mark["name"], mark["metres"]] if planned else String(mark["name"])
		var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.SMALL).x
		var at: Vector2 = mark["at"]
		if mark["side"] != 0:
			# Out of the picture only the one to build is pointed at.
			if not planned:
				continue
			if not host.work_view and not host.terminal.recovery.off_spine():
				# It lies below the forward view; the work view looks down at it.
				text += "   V: look down"
				wide = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.SMALL).x
				var low := Vector2(area.get_center().x - area.size.x*0.2, bottom - 4.0)
				_arrow(low, Vector2.DOWN)
				var under := Rect2(low.x - wide*0.5, low.y - 44.0, wide, 20.0)
				rows.append(under.grow(6))
				_text(font, under.position + Vector2(0, 15), text, ink)
				continue
			var side: int = mark["side"]
			var tip := Vector2(at.x + side*10.0, lerpf(area.position.y, bottom, 0.5))
			_arrow(tip, Vector2(side, 0))
			var plate := Rect2(tip.x - 30.0 - wide if side > 0 else tip.x + 30.0, tip.y - 10.0, wide, 20.0)
			rows.append(plate.grow(6))
			_text(font, plate.position + Vector2(0, 15), text, ink)
			continue
		var frame: PackedVector2Array = mark["frame"]
		for i in range(0, frame.size(), 2):
			_line(frame[i], frame[i + 1], ink)
		var h: float = mark["half"]
		var box := _clear_row(rows, Rect2(clampf(at.x - wide*0.5, 12.0, maxf(size.x - wide - 12.0, 12.0)), clampf(at.y - h - 24.0, 6.0, maxf(bottom - 20.0, 6.0)), wide, 18.0))
		_text(font, box.position + Vector2(0, 13), text, ink)

func _draw_goal(font: Font, rows: Array[Rect2], area: Rect2, bottom: float) -> void:
	if goal_mark.is_empty():
		return
	var text: String = goal_mark["text"]
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, GOAL_FONT).x
	var tall := float(GOAL_FONT) + 10.0
	var foot: Vector2 = goal_mark["foot"]
	var plate: Rect2
	if foot.is_finite():
		var top := foot - Vector2(0, clampf(420.0/float(goal_mark["metres"]), 34.0, 90.0))
		if not goal_mark["under"]:
			var ring := PackedVector2Array()
			for i in range(33):
				ring.append(foot + Vector2(cos(TAU*i/32.0)*24.0, sin(TAU*i/32.0)*8.0))
			draw_polyline(ring, Color(0, 0, 0, 0.55), 5.0, true)
			draw_polyline(ring, Look.AMBER, 2.4, true)
		_line(top, foot, Look.AMBER)
		_arrow(foot, Vector2.DOWN)
		plate = Rect2(clampf(top.x - wide*0.5, area.position.x + 14.0, area.end.x - wide - 14.0), maxf(top.y - tall, area.position.y + 6.0), wide, tall)
	else:
		var side: float = goal_mark["side"]
		var tip := Vector2(area.end.x - 14.0 if side > 0.0 else area.position.x + 14.0, lerpf(area.position.y, bottom, 0.62))
		_arrow(tip, Vector2(side, 0))
		plate = Rect2(tip.x - 34.0 - wide if side > 0.0 else tip.x + 34.0, tip.y - tall*0.5, wide, tall)
	draw_rect(plate.grow_individual(8, 0, 8, 0), Color(Look.BASALT, 0.78))
	draw_string(font, plate.position + Vector2(0, tall - 9.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, GOAL_FONT, Look.AMBER)
	# The names of rocks keep clear of it.
	rows.append(plate.grow(8))

func _arrow(tip: Vector2, way: Vector2) -> void:
	var across := way.orthogonal()*11.0
	var head := PackedVector2Array([tip, tip - way*20.0 + across, tip - way*20.0 - across])
	draw_colored_polygon(head, Look.AMBER)
	draw_polyline(PackedVector2Array([head[0], head[1], head[2], head[0]]), Color(0, 0, 0, 0.7), 1.5, true)

# Dark edge first, so a mark reads on bright dust and black sky alike.
func _line(a: Vector2, b: Vector2, ink: Color = Look.ICE) -> void:
	draw_line(a, b, Color(0, 0, 0, 0.55), 4.0, true)
	draw_line(a, b, ink, 1.6, true)

func _text(font: Font, at: Vector2, text: String, ink: Color = Look.ICE) -> void:
	# A dark plate keeps the words readable over pale dust.
	var extent := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.SMALL)
	draw_rect(Rect2(at.x - 5.0, at.y - 13.0, extent.x + 10.0, 18.0), Color(Look.BASALT, 0.62))
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.SMALL, 5, Color(0, 0, 0, 0.7))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.SMALL, ink)
