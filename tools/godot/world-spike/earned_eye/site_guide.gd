extends Control
## Two small helps on the optical feed: what is being done now (top left) and a
## map of the ground round the probe (top right). It only shows what the Map
## screen knows, so nothing is given away.
const Look = preload("res://earned_eye/interface_theme.gd")
const WorkNow = preload("res://earned_eye/work_now.gd")
const MapScreen = preload("res://earned_eye/map_screen.gd")
const REFRESH_MS := 500
const MAP_SIZE := 210.0
const RANGES := [4.0, 8.0, 16.0, 32.0]
const SMALL_WINDOW := Vector2(900, 480)
var host: Node
var work: Dictionary = {}
var spots: Array[Dictionary] = []
## The specimens that lie on the ledge now, and the one Recovery has chosen.
var pieces: Array[Vector2] = []
var chosen := Vector2.INF
var range_m: float = RANGES[0]
var due := 0
## A worker setting out, for as long as that is news.
var picture: TextureRect
## The arm job being timed: the native answer gives only the time that is left.
var timed := {"key": "", "left": 0.0, "all": 0.0}

func mount(eye: Node) -> void:
	host = eye
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picture = TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.size = Vector2(320, 180)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.texture = host.send_off.view.get_texture()
	picture.material = host.image.material   # no colour the eye has not earned
	picture.hide()
	add_child(picture)

func refresh(shown: bool) -> void:
	work = with_share(WorkNow.read(host))
	if host.terminal.work_panel != null and host.terminal.menu.visible:
		host.terminal.work_panel.present(work)
	visible = shown and host.eye_online and not host.terminal.menu.visible
	if not visible:
		return
	if Time.get_ticks_msec() >= due and host.terminal.map_screen != null:
		due = Time.get_ticks_msec() + REFRESH_MS
		spots = host.terminal.map_screen.collect()
		find_pieces()
		range_m = pick_range()
	queue_redraw()

func find_pieces() -> void:
	pieces.clear()
	chosen = Vector2.INF
	var panel: Node = host.terminal.recovery
	for i in panel.SOURCES.size():
		var id: String = panel.fresh_piece(panel.SOURCES[i], maxi(1, host.sim.get_specimen_pieces(panel.SOURCES[i]["id"])))["id"]
		var at: PackedFloat64Array = host.sim.get_body_center(id)
		if at.size() == 3:
			pieces.append(Vector2(at[0], at[1]))
			if i == panel.selected:
				chosen = pieces[-1]

func with_share(now: Dictionary) -> Dictionary:
	var left: float = now.get("left_s", -1.0)
	if left < 0.0:
		timed["key"] = ""
		return now
	if timed["key"] != now["key"] or left > timed["left"] + 0.001:
		timed["key"] = now["key"]
		timed["all"] = left
	timed["left"] = left
	now["share"] = 1.0 - left/maxf(timed["all"], 0.001)
	return now

func here() -> Vector2:
	var at: PackedFloat64Array = host.sim.get_position()
	return Vector2(at[0], at[1])

## Wide enough for the place NEXT is about, else for the nearest thing.
func pick_range() -> float:
	var need := RANGES[0]*0.8
	var goal: Vector2 = host.terminal.drive_goal
	if goal.is_finite():
		need = maxf(need, goal.distance_to(here()))
	else:
		var near := INF
		for s in spots:
			if s["kind"] != "note":
				near = minf(near, s["at"].distance_to(here()))
		if is_finite(near):
			need = maxf(need, near)
	for r in RANGES:
		if need <= r*0.9:
			return r
	return RANGES[-1]

func map_rect() -> Rect2:
	return Rect2(size.x - MAP_SIZE - 16.0, 16.0, MAP_SIZE, MAP_SIZE)

## A place on the ground in the little map: the way the hull points is up.
func pixel(at: Vector2) -> Vector2:
	var off := (at - here()).rotated(-deg_to_rad(host.terminal.recovery.heading()))
	return map_rect().get_center() + Vector2(off.y, -off.x)*(MAP_SIZE*0.5/range_m)

func _draw() -> void:
	var font := get_theme_default_font()
	picture.visible = work.get("scene", "") == "worker"
	if not work.is_empty():
		_draw_work(font)
	if size.x >= SMALL_WINDOW.x and size.y >= SMALL_WINDOW.y:
		_draw_map(font)

func _draw_work(font: Font) -> void:
	var tail: String = WorkNow.left_text(work["left_s"]) if work["left_s"] >= 0.0 else "%.0f%% done" % (100.0*work["share"]) if work["share"] >= 0.0 else ""
	var wide := maxf(font.get_string_size(work["title"], HORIZONTAL_ALIGNMENT_LEFT, -1, Look.HEADING).x + 24.0 + font.get_string_size(tail, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.SMALL).x, font.get_string_size(work["does"], HORIZONTAL_ALIGNMENT_LEFT, -1, Look.SMALL).x)
	wide = clampf(wide, 240.0, maxf(size.x - MAP_SIZE - 90.0, 240.0))
	var has_bar: bool = work["share"] >= 0.0
	var box := Rect2(16, 16, wide + 28.0, 72.0 if has_bar else 58.0)
	draw_rect(box, Color(Look.BASALT, 0.80))
	draw_rect(Rect2(box.position, Vector2(3, box.size.y)), Look.ICE)
	var at := box.position + Vector2(14, 0)
	draw_string(font, at + Vector2(0, 23), work["title"], HORIZONTAL_ALIGNMENT_LEFT, wide, Look.HEADING, Look.INK)
	draw_string(font, at + Vector2(0, 22), tail, HORIZONTAL_ALIGNMENT_RIGHT, wide, Look.SMALL, Look.ICE)
	draw_string(font, at + Vector2(0, 44), work["does"], HORIZONTAL_ALIGNMENT_LEFT, wide, Look.SMALL, Look.INK.darkened(0.12))
	if work["scene"] == "worker":
		picture.position = Vector2(16, box.end.y)
	if has_bar:
		draw_rect(Rect2(at + Vector2(0, 55), Vector2(wide, 6)), Look.RAISED)
		draw_rect(Rect2(at + Vector2(0, 55), Vector2(wide*work["share"], 6)), Look.ICE)

func _draw_map(font: Font) -> void:
	var box := map_rect()
	var middle := box.get_center()
	draw_rect(box, Color(Look.BASALT, 0.78))
	draw_rect(box, Look.LINE, false, 1.0)
	for share in [0.5, 1.0]:
		draw_arc(middle, MAP_SIZE*0.5*share - 1.0, 0.0, TAU, 48, Color(Look.LINE, 0.8), 1.0, true)
	# What the eye takes in, as a wedge.
	var half := deg_to_rad(38.0)
	var reach := MAP_SIZE*0.42
	draw_colored_polygon(PackedVector2Array([middle, middle + Vector2.UP.rotated(-half)*reach, middle + Vector2.UP*reach*1.08, middle + Vector2.UP.rotated(half)*reach]), Color(Look.INK, 0.06))
	var inner := box.grow(-8.0)
	var scale_px := MAP_SIZE*0.5/range_m
	MapScreen.draw_hull(self, middle, 0.0, scale_px)
	var taken: Array[Rect2] = [Rect2(middle - Vector2.ONE*9.0, Vector2.ONE*18.0), Rect2(box.position + Vector2(0, box.size.y - 20.0), Vector2(box.size.x, 20.0))]
	var named: Array[Dictionary] = []
	for s in spots:
		var at := pixel(s["at"])
		if s["id"] in ["wreck", "ledge"] or not inner.has_point(at):
			continue
		var ink: Color = MapScreen.INK[s["kind"]]
		if s["kind"] == "planned":
			draw_rect(Rect2(at - Vector2.ONE*5.0, Vector2.ONE*10.0), ink, false, 2.0)
		elif s["kind"] == "built":
			draw_rect(Rect2(at - Vector2.ONE*4.0, Vector2.ONE*8.0), ink)
		else:
			draw_circle(at, maxf(4.0, MapScreen.CrashSite.rock_radius(s["id"])*scale_px), ink, true, -1.0, true)
		taken.append(Rect2(at - Vector2.ONE*6.0, Vector2.ONE*12.0))
		named.append({"at": at, "name": s["name"], "ink": ink, "first": s["kind"] == "planned"})
	for lies in pieces:
		if inner.has_point(pixel(lies)):
			draw_circle(pixel(lies), 2.5, MapScreen.INK["ledge"], true, -1.0, true)
	if chosen.is_finite() and inner.has_point(pixel(chosen)):
		draw_arc(pixel(chosen), 6.0, 0.0, TAU, 20, MapScreen.INK["ledge"], 1.5, true)
		named.append({"at": pixel(chosen), "name": "Next specimen", "ink": MapScreen.INK["ledge"], "first": true})
	var goal: Vector2 = host.terminal.drive_goal
	if goal.is_finite() and goal.distance_to(here()) > 0.3:
		var at := pixel(goal).clamp(inner.position, inner.end)
		draw_line(middle, at, Color(Look.AMBER, 0.6), 1.5, true)
		draw_circle(at, 5.0, Look.AMBER, true, -1.0, true)
		named.append({"at": at, "name": "Drive here", "ink": Look.AMBER, "first": true})
	named.sort_custom(func(a, b): return a["first"] and not b["first"])
	for n in named:
		var wide := font.get_string_size(n["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		for corner in [Vector2(8, -7), Vector2(-8.0 - wide, -7), Vector2(-wide*0.5, 7), Vector2(-wide*0.5, -21)]:
			var plate := Rect2(n["at"] + corner, Vector2(wide, 14))
			if box.grow(-3.0).encloses(plate) and not taken.any(func(t): return t.intersects(plate)):
				taken.append(plate)
				draw_string(font, plate.position + Vector2(0, 11), n["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, n["ink"])
				break
	draw_colored_polygon(PackedVector2Array([middle + Vector2(0, -9), middle + Vector2(6, 7), middle + Vector2(-6, 7)]), MapScreen.INK["you"])
	draw_string(font, box.position + Vector2(7, box.size.y - 6.0), "You, facing up", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, MapScreen.INK["you"])
	draw_string(font, box.position + Vector2(0, box.size.y - 6.0), "edge: %.0f m" % range_m, HORIZONTAL_ALIGNMENT_RIGHT, box.size.x - 7.0, 11, Look.MUTED)
