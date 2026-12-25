extends Control
## What goes round this moon, seen from above it (docs/DOCK_WORKS_MK1.md). Heights are drawn
## larger than they are; the angles are true.
const Look := preload("res://earned_eye/interface_theme.gd")
const DockWorks := preload("res://earned_eye/dock_works.gd")
const TALL := 300.0
const SHADES := {"ahead":Color(0.62, 0.76, 0.86), "low":Color(0.60, 0.57, 0.53), "high":Color(0.72, 0.55, 0.42), "steep":Color(0.90, 0.80, 0.62)}
var works: Dictionary = {}
var names := true               # the list beside it
var ship_at := -2                # where the whole probe is, and where it is bound; -2 when it is not told
var ship_to := -2

func _init() -> void:
	custom_minimum_size = Vector2(300, TALL)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func show_works(info: Dictionary) -> void:
	works = info
	queue_redraw()

func _middle() -> Vector2:
	return Vector2(minf(size.x*0.34, 190.0) if names else size.x*0.5, TALL*0.5)

## The dock is at the top; things ahead of it on the road lie clockwise.
func spot(i: int) -> Vector2:
	var b: Dictionary = {"round_deg":0.0, "up_km":0.0} if i < 0 else works["bodies"][i]
	return at(float(b["round_deg"]), float(b["up_km"]))

func at(deg: float, up_km: float) -> Vector2:
	return _middle() + Vector2.UP.rotated(deg_to_rad(deg))*(104.0 + up_km*3.2)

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
	# The moon, lit from the left.
	draw_circle(c, 70.0, Color(0.17, 0.145, 0.125), true, -1.0, true)
	for i in range(9):
		draw_arc(c, 68.0 - i*1.6, PI*0.62 + i*0.05, PI*1.38 - i*0.05, 40, Color(0.52, 0.42, 0.34, 0.30 - 0.028*i), 2.4, true)
	for hole in [Vector3(-26, -18, 9), Vector3(12, 22, 13), Vector3(24, -30, 6), Vector3(-34, 20, 6), Vector3(-4, -44, 5)]:
		draw_arc(c + Vector2(hole.x, hole.y), hole.z, 0, TAU, 28, Color(0.36, 0.30, 0.25, 0.7), 1.0, true)
	draw_string(font, c + Vector2(-22, 5), "Moon", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Look.MUTED)
	for i in range(72):
		draw_arc(c, 104.0, TAU*i/72.0, TAU*(i + 0.5)/72.0, 3, Color(Look.MUTED, 0.45), 1.0, true)
	for i in range(works["bodies"].size()):
		var b: Dictionary = works["bodies"][i]
		var here := spot(i)
		if b["seen"]:
			draw_circle(here, 4.0 + sqrt(float(b["across_m"]))*0.24, SHADES[b["id"]], true, -1.0, true)
		else:
			draw_circle(here, 3.0, Color(Look.INK, 0.65), true, -1.0, true)
			draw_arc(here, 8.0, 0, TAU, 24, Color(Look.MUTED, 0.8), 1.0, true)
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
	if not names:
		return
	var x := c.x + 165.0
	var y := 34.0
	for i in range(works["bodies"].size()):
		var b: Dictionary = works["bodies"][i]
		var head := String(DockWorks.NAMES[b["id"]]) if b["seen"] else "a light nobody has looked at"
		draw_string(font, Vector2(x, y), "%d   %s" % [i + 1, head.left(1).to_upper() + head.substr(1)], HORIZONTAL_ALIGNMENT_LEFT, size.x - x, 16, Look.INK if b["seen"] else Look.MUTED)
		draw_string(font, Vector2(x + 24, y + 19), DockWorks.road(b), HORIZONTAL_ALIGNMENT_LEFT, size.x - x - 24, 13, Look.MUTED)
		if b["seen"]:
			draw_string(font, Vector2(x + 24, y + 36), DockWorks.tell(b).get_slice(": ", 1), HORIZONTAL_ALIGNMENT_LEFT, size.x - x - 24, 13, SHADES[b["id"]])
		y += 66.0
