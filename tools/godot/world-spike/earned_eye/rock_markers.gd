extends Control
## Brackets over the rocks the probe already knows, drawn on the optical feed.
## They mark recorded positions only: an unsurveyed rock never gets one.
const Look = preload("res://earned_eye/interface_theme.gd")
const CrashSite = preload("res://earned_eye/crash_site.gd")
const EDGE := 26.0
var host: Node
var marks: Array[Dictionary] = []

func mount(eye: Node) -> void:
	host = eye
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

## The part of the screen the 16:9 feed fills.
func feed_rect() -> Rect2:
	var view: Control = host.image
	var shape := Vector2(host.feed.size)
	var fit := minf(view.size.x/shape.x, view.size.y/shape.y)
	return Rect2(view.position + (view.size - shape*fit)*0.5, shape*fit)

func refresh() -> void:
	var panel = host.terminal.recovery if host.terminal != null else null
	visible = panel != null and host.eye_online and not host.terminal.menu.visible and host.camera != null
	marks.clear()
	if not visible:
		return
	var known: Array = panel.known_floor_rocks()
	# From the crash point only surveyed crags are marked; outcrop E joins on the way down.
	if not panel.off_spine():
		known = known.filter(func(r): return r["id"] != CrashSite.FLOOR["id"])
	for rock in known:
		marks.append(place(rock, panel.rock_offset(rock).length()))
	queue_redraw()

func place(rock: Dictionary, metres: float) -> Dictionary:
	var at := CrashSite.point(rock["native"])
	var camera: Camera3D = host.camera
	var local := camera.global_transform.affine_inverse()*at
	var area := feed_rect()
	var mark := {"name":String(rock["id"]).right(1).to_upper(), "metres":metres, "side":0, "tag":host.terminal.recovery.light_tag(rock["id"])}
	var spot := camera.unproject_position(at)/Vector2(host.feed.size) if local.z < -0.1 else Vector2(-1, -1)
	if local.z < -0.1 and spot.x > 0.03 and spot.x < 0.97 and spot.y > 0.03 and spot.y < 0.97:
		var edge := camera.unproject_position(at + camera.global_transform.basis.x*float(rock["radius"]))/Vector2(host.feed.size)
		mark["at"] = area.position + spot*area.size
		mark["half"] = clampf((edge.x - spot.x)*area.size.x*1.25, 9.0, 220.0)
	else:
		mark["side"] = 1 if local.x > 0.0 else -1
		mark["at"] = Vector2(area.end.x - EDGE if local.x > 0.0 else area.position.x + EDGE, area.position.y + area.size.y*0.42)
	return mark

func _draw() -> void:
	var font := get_theme_default_font()
	var stacked := {1:0, -1:0}
	for mark in marks:
		var at: Vector2 = mark["at"]
		var text := "%s  %.0f m" % [mark["name"], mark["metres"]]
		var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.SMALL).x
		var side: int = mark["side"]
		if side == 0:
			var h: float = mark["half"]
			var arm := minf(h*0.5, 14.0)
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					var corner := at + Vector2(sx, sy)*h
					_line(corner, corner - Vector2(sx*arm, 0))
					_line(corner, corner - Vector2(0, sy*arm))
			_text(font, at + Vector2(-wide*0.5, -h - 9.0), text)
			if not String(mark["tag"]).is_empty():
				_text(font, at + Vector2(-font.get_string_size(mark["tag"], HORIZONTAL_ALIGNMENT_LEFT, -1, Look.SMALL).x*0.5, h + 20.0), mark["tag"])
		else:
			at.y += 34.0*stacked[side]
			stacked[side] += 1
			var tip := at + Vector2(side*10.0, 0)
			_line(tip, tip + Vector2(-side*9.0, -8.0))
			_line(tip, tip + Vector2(-side*9.0, 8.0))
			_text(font, at + Vector2(-wide - 8.0 if side > 0 else 8.0, 5.0), text)

# Dark edge first, so a mark reads on bright dust and black sky alike.
func _line(a: Vector2, b: Vector2) -> void:
	draw_line(a, b, Color(0, 0, 0, 0.55), 4.0, true)
	draw_line(a, b, Look.ICE, 1.6, true)

func _text(font: Font, at: Vector2, text: String) -> void:
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.SMALL, 5, Color(0, 0, 0, 0.7))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.SMALL, Look.ICE)
