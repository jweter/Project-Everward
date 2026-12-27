extends Control
## Two small helps on the optical feed: what is being done now (top left) and a
## map of the ground round the probe (top right). It only shows what the Map
## screen knows, so nothing is given away.
const Look = preload("res://earned_eye/interface_theme.gd")
const WorkNow = preload("res://earned_eye/work_now.gd")
const MapScreen = preload("res://earned_eye/map_screen.gd")
const Marks = preload("res://earned_eye/map_marks.gd")
const Icons = preload("res://earned_eye/icons.gd")
const Relief = preload("res://earned_eye/relief.gd")
const REFRESH_MS := 500
const RANGES := [6.0, 12.0, 24.0, 48.0]
## How the player set the map with Z: by itself, or held at one of these.
const HELD := [0.0, 8.0, 48.0]
const HELD_NAMES := ["auto", "near", "wide"]
## The map is round and grows with the window.
const MAP_SHARE := 0.31
const MAP_LEAST := 150.0
const MAP_MOST := 330.0
## Metres between two marks of the way driven, and how many are kept.
const TRAIL_STEP := 0.6
const TRAIL_MOST := 600
## How far round itself the probe can make out the lie of the land.
const EYE_M := 13.0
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
var relief: ColorRect
var held := 0
## What is drawn now glides after what is true, so the map never jumps.
var shown_range := RANGES[0]
var shown_turn := INF
## The way driven since the game was opened; a load or a hop starts a new one.
var trail: PackedVector2Array = []
## The arm job being timed: the native answer gives only the time that is left.
var timed := {"key": "", "left": 0.0, "all": 0.0}

func mount(eye: Node) -> void:
	host = eye
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	relief = Relief.new(true)
	relief.show_behind_parent = true
	add_child(relief)
	picture = TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.size = Vector2(320, 180)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.texture = host.send_off.view.get_texture()
	picture.material = host.image.material   # no colour the eye has not earned
	picture.hide()
	add_child(picture)

## Z: by itself, near, wide.
func next_range() -> void:
	held = (held + 1) % HELD.size()
	range_m = pick_range()

func refresh(shown: bool) -> void:
	keep_trail()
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
	glide(get_process_delta_time())
	queue_redraw()

func keep_trail() -> void:
	if host.sim == null or not host.ready_for_boot:
		return
	var now := here()
	if not trail.is_empty() and now.distance_to(trail[-1]) > 6.0:
		trail.clear()
	if trail.is_empty() or now.distance_to(trail[-1]) >= TRAIL_STEP:
		trail.append(now)
		if trail.size() > TRAIL_MOST:
			trail = trail.slice(trail.size() - TRAIL_MOST)

func glide(delta: float) -> void:
	var turn := deg_to_rad(host.terminal.recovery.heading())
	shown_turn = turn if not is_finite(shown_turn) else lerp_angle(shown_turn, turn, 1.0 - exp(-14.0*delta))
	shown_range = range_m if absf(shown_range - range_m) < 0.02 else lerpf(shown_range, range_m, 1.0 - exp(-7.0*delta))
	relief.visible = visible
	if visible:
		var box := map_rect()
		relief.position = box.position
		relief.size = box.size
		relief.show_ground(here(), box.size.x*0.5/shown_range, shown_turn, seen_ground(), host.terminal.map_screen.knows_rift())

## Circles of ground the probe has looked at: x and y in metres, and how far round.
func seen_ground(places: Array = spots) -> Array:
	var now := here()
	var out := [Vector3(now.x, now.y, EYE_M), Vector3(0.0, 0.0, EYE_M)]
	for s in places:
		if s["kind"] in ["rock", "ice", "built"] and s["at"].length() > 6.0:
			out.append(Vector3(s["at"].x, s["at"].y, 9.0))
	var last := now
	for i in range(trail.size() - 1, -1, -1):
		if trail[i].distance_to(last) > 7.0 and trail[i].length() > 6.0:
			last = trail[i]
			out.append(Vector3(last.x, last.y, EYE_M))
	return out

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
	if held > 0:
		return HELD[held]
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
		if need <= r*0.85:
			return r
	return RANGES[-1]

func map_size() -> float:
	return roundf(clampf(size.y*MAP_SHARE, MAP_LEAST, minf(MAP_MOST, size.x*0.30)))

func map_rect() -> Rect2:
	var wide := map_size()
	return Rect2(size.x - wide - 18.0, 18.0, wide, wide)

## A place on the ground in the little map: the way the hull points is up.
func pixel(at: Vector2) -> Vector2:
	var turn := shown_turn if is_finite(shown_turn) else deg_to_rad(host.terminal.recovery.heading())
	var off := (at - here()).rotated(-turn)
	return map_rect().get_center() + Vector2(off.y, -off.x)*(map_size()*0.5/shown_range)

func _draw() -> void:
	picture.visible = work.get("scene", "") == "worker"
	if not work.is_empty():
		_draw_work()
	_draw_map()

## The sign for the kind of work, so a glance is enough.
func work_sign() -> String:
	var key := String(work.get("key", ""))
	for pair in [["furnace", "furnace"], ["melt", "melt"], ["phase", "melt"], ["cast", "cast"], ["refine", "refine"], ["drill", "drill"], ["cut", "crush"], ["bit", "grind"], ["bot", "Workers"], ["scout", "Workers"],
			["station", "station"], ["portion", "station"], ["fabric", "fabricator"], ["build", "cache"], ["store", "cache"], ["take", "cache"], ["salvage", "wreck"], ["gas", "gas"], ["solar", "solar"], ["drive", "wheel"], ["lens", "lens"], ["filter", "lens"], ["reading", "look"], ["survey", "look"], ["route", "arm"], ["worker", "Workers"]]:
		if key.contains(pair[0]):
			return pair[1]
	return "clock"

func _draw_work() -> void:
	var font := get_theme_default_font()
	var head := Look.lettering(0.3)
	var tail: String = WorkNow.left_text(work["left_s"]) if work["left_s"] >= 0.0 else "%.0f%%" % (100.0*work["share"]) if work["share"] >= 0.0 else ""
	var lead := 58.0
	var wide := maxf(head.get_string_size(work["title"], HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 28.0 + head.get_string_size(tail, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x, font.get_string_size(work["does"], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x)
	wide = clampf(wide, 230.0, maxf(size.x - map_size() - lead - 90.0, 230.0))
	var has_bar: bool = work["share"] >= 0.0
	var box := Rect2(18, 18, wide + lead + 18.0, 78.0 if has_bar else 64.0)
	draw_style_box(Look.box(Color(Look.BASALT, 0.84), 0, 0, 12), box)
	# A ring round the sign fills as the work goes on.
	var ring := box.position + Vector2(32, box.size.y*0.5)
	draw_arc(ring, 20.0, 0.0, TAU, 48, Look.RAISED, 4.0, true)
	if has_bar:
		draw_arc(ring, 20.0, -PI*0.5, -PI*0.5 + TAU*clampf(work["share"], 0.004, 1.0), 48, Look.ICE, 4.0, true)
	else:
		var from := fmod(Time.get_ticks_msec()*0.0022, TAU)
		draw_arc(ring, 20.0, from, from + 1.3, 24, Look.ICE, 4.0, true)
	draw_texture_rect(Icons.get_icon(work_sign(), 24, Look.INK), Rect2(ring - Vector2.ONE*12.0, Vector2.ONE*24.0), false)
	var at := box.position + Vector2(lead + 4.0, 0)
	draw_string(head, at + Vector2(0, 28), work["title"], HORIZONTAL_ALIGNMENT_LEFT, wide, 20, Look.INK)
	draw_string(head, at + Vector2(0, 28), tail, HORIZONTAL_ALIGNMENT_RIGHT, wide, 18, Look.ICE)
	draw_string(font, at + Vector2(0, 49), work["does"], HORIZONTAL_ALIGNMENT_LEFT, wide, 14, Look.INK.darkened(0.12))
	if work["scene"] == "worker":
		picture.position = Vector2(18, box.end.y + 6.0)
	if has_bar:
		draw_rect(Rect2(at + Vector2(0, 60), Vector2(wide, 5)), Look.RAISED)
		draw_rect(Rect2(at + Vector2(0, 60), Vector2(wide*work["share"], 5)), Look.ICE)

## The way each miner at work drives, from its dock to its rock.
func _draw_roads(middle: Vector2, reach: float) -> void:
	for id in host.terminal.workers.MINERS:
		var info: Dictionary = host.sim.get_bot(id)
		if not info.get("working", false):
			continue
		var road: PackedVector2Array = info.get("road", PackedVector2Array())
		for i in range(1, road.size()):
			var from := pixel(road[i - 1])
			var to := pixel(road[i])
			if from.distance_to(middle) < reach and to.distance_to(middle) < reach and from.distance_to(to) > 1.0:
				draw_dashed_line(from, to, Color(MapScreen.INK["worker"], 0.55), 1.6, 5.0, true, true)

func _draw_map() -> void:
	var box := map_rect()
	var middle := box.get_center()
	var out_r := box.size.x*0.5
	var scale_px := out_r/shown_range
	# What the eye takes in, as a wedge of light.
	var half := deg_to_rad(38.0)
	var fan := PackedVector2Array([middle])
	var glow := PackedColorArray([Color(1.0, 0.95, 0.8, 0.26)])
	for i in 13:
		fan.append(middle + Vector2.UP.rotated(lerpf(-half, half, i/12.0))*out_r*0.80)
		glow.append(Color(1.0, 0.95, 0.8, 0.0))
	draw_polygon(fan, glow)
	draw_arc(middle, out_r*0.5, 0.0, TAU, 64, Color(Look.INK, 0.10), 1.0, true)
	_draw_trail(middle, out_r)
	_draw_roads(middle, out_r - 6.0)
	MapScreen.draw_hull(self, middle, 0.0, scale_px)

	var inner := out_r - 15.0
	var r := clampf(out_r*0.075, 8.0, 12.0)
	var taken: Array[Rect2] = [Rect2(middle - Vector2.ONE*13.0, Vector2.ONE*26.0)]
	var named: Array[Dictionary] = []
	var goal: Vector2 = host.terminal.drive_goal
	var going := goal.is_finite() and goal.distance_to(here()) > 0.3
	for lies in pieces:
		if pixel(lies).distance_to(middle) < inner:
			draw_circle(pixel(lies), 4.0, Color(Look.BASALT, 0.8), true, -1.0, true)
			draw_circle(pixel(lies), 2.8, MapScreen.INK["ledge"], true, -1.0, true)
	# Where things crowd, what stands or will stand there goes before what passes by.
	var ranks := ["planned", "built", "ice", "rock", "salvage", "note", "worker"]
	var order := spots.duplicate()
	order.sort_custom(func(a, b): return ranks.find(a["kind"]) < ranks.find(b["kind"]))
	var set_down: Array[Vector2] = []
	for s in order:
		var at := pixel(s["at"])
		if s["id"] in ["wreck", "ledge"] or at.distance_to(middle) > inner or set_down.any(func(p): return p.distance_to(at) < r*1.5):
			continue
		set_down.append(at)
		Marks.badge(self, at, s, MapScreen.INK[s["kind"]], r, going and goal.distance_to(s["at"]) < 1.5)
		taken.append(Rect2(at - Vector2.ONE*(r + 2.0), Vector2.ONE*(r + 2.0)*2.0))
		named.append({"at": at, "name": s["name"], "ink": MapScreen.INK[s["kind"]].lightened(0.25), "first": s["kind"] == "planned", "far": at.distance_to(middle)})
	if chosen.is_finite() and pixel(chosen).distance_to(middle) < inner:
		draw_arc(pixel(chosen), 8.0, 0.0, TAU, 24, Look.AMBER, 2.0, true)
		named.append({"at": pixel(chosen), "name": "Next specimen", "ink": Look.AMBER, "first": true, "far": 0.0})
	if going:
		var at := pixel(goal)
		var way := at - middle
		var on_map := way.length() < inner
		if not on_map:
			at = middle + way.normalized()*(out_r - 13.0)
		Marks.way(self, middle, at, Look.AMBER)
		var beat := 0.5 + 0.5*sin(Time.get_ticks_msec()*0.004)
		if on_map:
			draw_circle(at, 9.0 + 5.0*beat, Color(Look.AMBER, 0.55*(1.0 - beat)), false, 2.0, true)
			draw_circle(at, 6.5, Look.BASALT, true, -1.0, true)
			draw_circle(at, 5.0, Look.AMBER, true, -1.0, true)
		else:
			var d := way.normalized()
			draw_colored_polygon(PackedVector2Array([at + d*12.0, at + d.orthogonal()*10.0 - d*6.0, at - d.orthogonal()*10.0 - d*6.0]), Look.AMBER)
		taken.append(Rect2(at - Vector2.ONE*9.0, Vector2.ONE*18.0))
		named.append({"at": at if on_map else at - way.normalized()*16.0, "name": "%.0f m" % goal.distance_to(here()), "ink": Look.AMBER, "first": true, "far": -1.0})
	# The way home, once the crash site is off the map.
	var home := pixel(Vector2.ZERO) - middle
	if home.length() > inner:
		var at := middle + home.normalized()*(out_r - 13.0)
		Marks.badge(self, at, {"id": "wreck", "kind": "wreck"}, MapScreen.INK["wreck"], r*0.9)
		taken.append(Rect2(at - Vector2.ONE*r, Vector2.ONE*r*2.0))
	named.sort_custom(func(a, b): return a["far"] < b["far"] if a["first"] == b["first"] else a["first"])
	for n in named:
		var wide := Marks.width(n["name"])
		for corner in [Vector2(r + 5.0, -8), Vector2(-r - 5.0 - wide, -8), Vector2(-wide*0.5, r + 3.0), Vector2(-wide*0.5, -r - 19.0)]:
			var plate := Rect2(n["at"] + corner, Vector2(wide, 16))
			if _inside(plate, middle, out_r - 5.0) and not taken.any(func(t): return t.intersects(plate)):
				taken.append(plate)
				Marks.words(self, plate.position + Vector2(0, 13), n["name"], n["ink"])
				break
	Marks.dart(self, middle, 0.0, 12.0)
	# The rim, and on it which way the wreck's own nose pointed: the chart's top.
	draw_circle(middle, out_r + 1.0, Color(Look.BASALT, 0.9), false, 7.0, true)
	draw_circle(middle, out_r + 1.0, Color(Look.INK, 0.42), false, 1.5, true)
	for i in 24:
		var d := Vector2.UP.rotated(TAU*i/24.0 - shown_turn)
		draw_line(middle + d*(out_r - (7.0 if i % 6 == 0 else 2.0)), middle + d*(out_r + 1.0), Color(Look.INK, 0.8 if i % 6 == 0 else 0.35), 2.0 if i % 6 == 0 else 1.0, true)
	_draw_caption(box)

func _inside(plate: Rect2, middle: Vector2, r: float) -> bool:
	for c in [plate.position, plate.end, Vector2(plate.end.x, plate.position.y), Vector2(plate.position.x, plate.end.y)]:
		if c.distance_to(middle) > r:
			return false
	return true

func _draw_trail(middle: Vector2, r: float) -> void:
	for i in range(1, trail.size()):
		var at := pixel(trail[i])
		if at.distance_to(middle) < r - 6.0 and trail.size() - i < 240:
			draw_circle(at, 1.6, Color(Look.INK, 0.42), true, -1.0, true)

## Under the map: the key that changes how far it reaches, and how far that is.
## What the map and its caption cover, for the marks at the edge of the view.
func covered() -> Rect2:
	return map_rect().grow(8).expand(map_rect().end + Vector2(0, 40)) if visible else Rect2()

func _draw_caption(box: Rect2) -> void:
	var middle := box.get_center().x
	var text := "%.0f m across, %s" % [2.0*range_m, HELD_NAMES[held]]
	var wide := 30.0 + Marks.width(text)
	var at := Vector2(roundf(middle - wide*0.5), box.end.y + 10.0)
	draw_style_box(Look.box(Color(Look.BASALT, 0.80), 0, 0, 12), Rect2(at - Vector2(6, 0), Vector2(wide + 16.0, 24)))
	draw_style_box(Look.box(Look.RAISED, 0, 0, 5, Look.LINE), Rect2(at + Vector2(0, 3), Vector2(20, 18)))
	draw_string(Look.lettering(0.3), at + Vector2(0, 17), "Z", HORIZONTAL_ALIGNMENT_CENTER, 20, 14, Look.INK)
	draw_string(Look.lettering(), at + Vector2(27, 17), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Look.INK.darkened(0.1))
