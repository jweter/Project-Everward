extends Control
## Brackets over the rocks the probe already knows, drawn on the optical feed.
## They mark recorded positions only: an unsurveyed rock never gets one.
const Look = preload("res://earned_eye/interface_theme.gd")
const CrashSite = preload("res://earned_eye/crash_site.gd")
const EDGE := 26.0
const MACHINES := ["FURNACE", "TENDER", "ENGINE BELL", "DEBRIS SHIELD", "BURST TANK"]
var host: Node
var marks: Array[Dictionary] = []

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
	if not visible:
		return
	var known: Array = panel.known_floor_rocks()
	# From the crash point only surveyed crags are marked; outcrop E joins on the way down.
	if not panel.off_spine():
		known = known.filter(func(r): return r["id"] != CrashSite.FLOOR["id"])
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
	queue_redraw()

func place(rock: Dictionary, metres: float) -> Dictionary:
	# These rocks stand half buried, so aim at the half that shows.
	var at := CrashSite.point(rock["native"]) + Vector3.UP*float(rock["radius"])*0.4
	var camera: Camera3D = host.camera
	var local := camera.global_transform.affine_inverse()*at
	var area := feed_rect()
	var mark := {"name":String(rock["id"]).right(1).to_upper(), "metres":metres, "side":0, "tag":host.terminal.recovery.light_tag(rock["id"])}
	var spot := camera.unproject_position(at)/Vector2(host.feed.size) if local.z < -0.1 else Vector2(-1, -1)
	if local.z < -0.1 and spot.x > 0.03 and spot.x < 0.97 and spot.y > 0.03 and spot.y < 0.97:
		var edge := camera.unproject_position(at + camera.global_transform.basis.x*float(rock["radius"]))/Vector2(host.feed.size)
		mark["at"] = area.position + spot*area.size
		mark["half"] = clampf((edge.x - spot.x)*area.size.x*1.1, 9.0, 260.0)
	else:
		mark["side"] = 1 if local.x > 0.0 else -1
		mark["at"] = Vector2(area.end.x - EDGE if local.x > 0.0 else area.position.x + EDGE, area.position.y + area.size.y*0.40)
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
	var stacked := {1:0, -1:0}
	var rows: Array[Rect2] = []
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
			# The label stays in the picture and never lies over another one.
			# Only the rock being looked at spells out its reading.
			var tag: String = mark["tag"] if mark["name"] in MACHINES or mark == looked_at else ""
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
				box = _clear_row(rows, box)
			box.position.x = clampf(box.position.x, 12.0, maxf(size.x - broad - 12.0, 12.0))
			_text(font, box.position + Vector2((broad - wide)*0.5, 13.0), text)
			if not tag.is_empty():
				_text(font, box.position + Vector2(0, 13.0 + line), tag)
		else:
			# Three a side at most, the nearest: more is a list, and Recovery has that.
			if marks.filter(func(m): return m["side"] == side and m["metres"] < mark["metres"]).size() >= 3:
				continue
			at.y += 34.0*stacked[side]
			var plate := Rect2(at.x - wide - 14.0 if side > 0 else at.x - 2.0, at.y - 10.0, wide + 18.0, 20.0)
			while rows.any(func(r): return r.intersects(plate)):
				at.y += 34.0
				plate.position.y += 34.0
				stacked[side] += 1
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
	# A dark plate keeps the words readable over pale dust.
	var extent := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.SMALL)
	draw_rect(Rect2(at.x - 5.0, at.y - 13.0, extent.x + 10.0, 18.0), Color(Look.BASALT, 0.62))
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.SMALL, 5, Color(0, 0, 0, 0.7))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.SMALL, Look.ICE)
