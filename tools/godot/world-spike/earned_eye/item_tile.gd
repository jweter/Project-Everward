extends Button
## One thing in the hold: its picture, what it is called and how much there is.
## The coloured foot appears once tests have shown what the material is; until then
## the tile stays grey and wears a question mark.
const Look = preload("res://earned_eye/interface_theme.gd")
const Icons = preload("res://earned_eye/icons.gd")
const SIZE := Vector2(148, 176)

## {key, picture, name, amount, count, tint (Color or null), unknown, tests ([done, all]), level (0..1 or -1), gone}
var item := {}

func _init(what: Dictionary) -> void:
	item = what
	custom_minimum_size = SIZE
	toggle_mode = true
	clip_contents = true
	focus_mode = Control.FOCUS_ALL
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tooltip_text = String(what.get("tip", ""))
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())

static func lines(font: Font, text: String, px: int, wide: float) -> Array[String]:
	var out: Array[String] = [""]
	for word in text.split(" "):
		var longer := (out[-1] + " " + word).strip_edges()
		if out[-1].is_empty() or font.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= wide:
			out[-1] = longer
		else:
			out.append(word)
	if out.size() > 2:
		out = [out[0], " ".join(out.slice(1))]
	return out

func _draw() -> void:
	var full := Rect2(Vector2.ZERO, size)
	var over := is_hovered() or has_focus()
	var tint: Variant = item.get("tint")
	var gone: bool = item.get("gone", false)
	draw_style_box(Look.box(Look.RAISED if button_pressed else Look.PANEL.lightened(0.07) if over else Look.PANEL.lightened(0.015), 0, 0, 10), full)
	# The well the thing lies in, lit from above in the colour of its material.
	var well := Rect2(8, 8, size.x - 16.0, 96)
	draw_style_box(Look.box(Look.BASALT.darkened(0.12), 0, 0, 7), well)
	var glow: Color = tint if tint is Color else Look.MUTED
	draw_texture_rect(_light(), well, false, Color(glow, 0.10 if gone else 0.42 if tint is Color else 0.16))
	var shadow := Rect2(well.get_center().x - 40.0, well.end.y - 24.0, 80, 18)
	draw_texture_rect(_light(), shadow, false, Color(0, 0, 0, 0.75))
	var side := 100.0
	draw_texture_rect(item["picture"], Rect2(well.get_center() - Vector2(side, side)*0.5 + Vector2(0, 1), Vector2(side, side)), false, Color(1, 1, 1, 0.28 if gone else 1.0))
	if item.get("unknown", false):
		var at := Vector2(well.end.x - 13.0, well.position.y + 13.0)
		draw_circle(at, 10.0, Look.BASALT, true, -1.0, true)
		draw_texture_rect(Icons.get_icon("question", 18, Look.MUTED), Rect2(at - Vector2.ONE*9.0, Vector2.ONE*18.0), false)
	var font := Look.lettering(0.2)
	if int(item.get("count", 1)) > 1:
		var words := "%d" % item["count"]
		var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 14.0
		draw_style_box(Look.box(Look.BASALT.lightened(0.10), 0, 0, 9), Rect2(well.position + Vector2(5, 5), Vector2(wide, 19)))
		draw_string(font, well.position + Vector2(12, 20), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Look.INK)
	var ink := Look.MUTED if gone else Look.INK
	var rows := lines(font, item["name"], 15, size.x - 18.0)
	for i in rows.size():
		draw_string(font, Vector2(10, 122 + i*17), rows[i], HORIZONTAL_ALIGNMENT_LEFT, size.x - 18.0, 15, ink)
	draw_string(font, Vector2(10, size.y - 13.0), item["amount"], HORIZONTAL_ALIGNMENT_LEFT, size.x - 20.0, 15, Look.MUTED if gone else Look.INK.darkened(0.12) if tint == null else (tint as Color).lightened(0.35))
	# One dot for each basic test, filled when it is done.
	var tests: Array = item.get("tests", [])
	if not tests.is_empty() and not gone:
		for i in int(tests[1]):
			var at := Vector2(size.x - 13.0 - 9.0*(int(tests[1]) - 1 - i), size.y - 18.0)
			draw_circle(at, 3.0, Look.GREEN if i < int(tests[0]) else Look.LINE, i < int(tests[0]), 1.2 if i >= int(tests[0]) else -1.0, true)
	var level: float = item.get("level", -1.0)
	if level >= 0.0:
		draw_rect(Rect2(8, size.y - 7.0, size.x - 16.0, 3), Look.RAISED)
		draw_rect(Rect2(8, size.y - 7.0, (size.x - 16.0)*clampf(level, 0.02, 1.0), 3), glow.lightened(0.15))
	elif tint is Color and not gone:
		draw_style_box(Look.box(tint, 0, 0, 2), Rect2(8, size.y - 6.0, size.x - 16.0, 3))
	if button_pressed or has_focus():
		var edge := Look.box(Color.TRANSPARENT, 0, 0, 10, Look.AMBER if button_pressed else Look.ICE)
		edge.draw_center = false
		edge.set_border_width_all(2)
		draw_style_box(edge, full)

static var _soft_light: GradientTexture2D
static func _light() -> Texture2D:
	if _soft_light == null:
		var fade := Gradient.new()
		fade.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
		_soft_light = GradientTexture2D.new()
		_soft_light.gradient = fade
		_soft_light.fill = GradientTexture2D.FILL_RADIAL
		_soft_light.fill_from = Vector2(0.5, 0.5)
		_soft_light.fill_to = Vector2(1.0, 0.5)
		_soft_light.width = 96
		_soft_light.height = 96
	return _soft_light
