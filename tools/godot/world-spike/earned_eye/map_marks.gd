extends RefCounted
## The signs on the charts: one round badge per place, the same on the small map
## beside the eye's picture and on the Map screen.
const Look = preload("res://earned_eye/interface_theme.gd")
const Icons = preload("res://earned_eye/icons.gd")

const BUILT := {"crash-cache-a": "cache", "crash-station-a": "station", "crash-fab-a": "fabricator", "basin-furnace": "furnace"}
const SIGN := {"wreck": "wreck", "ledge": "arm", "rock": "rock", "ice": "ice", "planned": "setup", "salvage": "parts", "worker": "Workers", "note": "note"}
const TEXT_PX := 13

static func sign_of(spot: Dictionary) -> String:
	return BUILT.get(spot["id"], "box") if spot["kind"] == "built" else SIGN.get(spot["kind"], "target")

## What stands there now is a filled badge; what is only planned is an open one.
static func badge(on: CanvasItem, at: Vector2, spot: Dictionary, ink: Color, r: float, lit := false) -> void:
	if lit:
		on.draw_circle(at, r + 4.0, Color(Look.AMBER, 0.95), false, 2.0, true)
	on.draw_circle(at, r + 1.5, Color(Look.BASALT, 0.85), true, -1.0, true)
	if spot["kind"] == "planned":
		on.draw_circle(at, r, ink, false, 1.8, true)
	else:
		on.draw_circle(at, r, ink, true, -1.0, true)
	var side := r*1.45
	on.draw_texture_rect(Icons.get_icon(sign_of(spot), 24, ink if spot["kind"] == "planned" else Look.BASALT), Rect2(at - Vector2.ONE*side*0.5, Vector2.ONE*side), false)

## The probe itself: a dart, with its nose the way the hull points.
static func dart(on: CanvasItem, at: Vector2, turned: float, long: float) -> void:
	var shape := PackedVector2Array()
	for p: Vector2 in [Vector2(0, -1.0), Vector2(0.72, 0.80), Vector2(0, 0.42), Vector2(-0.72, 0.80)]:
		shape.append(at + (p*long).rotated(turned))
	var edge := shape.duplicate()
	edge.append(shape[0])
	on.draw_polyline(edge, Color(Look.BASALT, 0.9), 5.0, true)
	on.draw_colored_polygon(PackedVector2Array([shape[0], shape[1], shape[2]]), Color("fff3d6"))
	on.draw_colored_polygon(PackedVector2Array([shape[0], shape[2], shape[3]]), Color("ffd27a"))

## Words that stay readable over any ground.
static func words(on: CanvasItem, at: Vector2, text: String, ink: Color, px := TEXT_PX) -> void:
	var font := Look.lettering(0.2)
	on.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(Look.BASALT, 0.88))
	on.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)

static func width(text: String, px := TEXT_PX) -> float:
	return Look.lettering(0.2).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x

## A dashed way to go, brightest at its end.
static func way(on: CanvasItem, from: Vector2, to: Vector2, ink: Color) -> void:
	var long := from.distance_to(to)
	var step := (to - from).normalized()
	var at := 14.0
	while at < long:
		on.draw_line(from + step*at, from + step*minf(at + 6.0, long), Color(ink, 0.35 + 0.55*at/long), 2.0, true)
		at += 11.0
