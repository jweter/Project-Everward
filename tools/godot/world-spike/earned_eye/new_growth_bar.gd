extends Control
## The field round the lander as a small map, and the five seeds with what each would do in the square
## under the rover (docs/GROWING_MK1.md). Keys 1 to 5 sow; a click on a row does the same.
const Look := preload("res://earned_eye/interface_theme.gd")
const Guide := preload("res://earned_eye/new_growth_guide.gd")
const WIDE := 47
const SIDE := 188.0
const ROW := 31.0
const BOX := Rect2(22, 22, 244, 424)

var v: Node
var picture := ImageTexture.new()
var shown := PackedByteArray()
var flash := [0.0, 0.0, 0.0, 0.0, 0.0]

func mount(view: Node) -> void:
	v = view
	name = "GrowthBar"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func about() -> Dictionary:
	return v.info.get("growth", {})

func field() -> PackedByteArray:
	return v.field()

func names() -> Array:
	return Guide.SEEDS

func inks() -> Array:
	return Guide.COLOURS

func paint(all: PackedByteArray) -> Image:
	return chart(all)

func wanted() -> bool:
	var g := about()
	return v.on_ground() and not v.diving() and not v.bare and not v.notes.visible and not g.is_empty() and g["can"] and (int(g["samples"]) > 0 or String(g["knows"][0]) == "")

func present(delta: float) -> void:
	visible = wanted()
	if not visible:
		return
	for k in range(5):
		flash[k] = maxf(0.0, flash[k] - delta)
	if field() != shown:
		shown = field()
		picture = ImageTexture.create_from_image(paint(shown))
	queue_redraw()

## One dot for each square: water, rock too steep, bare ground by how damp it is, and what grows.
static func chart(field: PackedByteArray) -> Image:
	var out := Image.create_empty(WIDE, WIDE, false, Image.FORMAT_RGBA8)
	for k in range(field.size()/8):
		var b := k*8
		var c := Color(0, 0, 0, 0)
		match field[b + 7]:
			2: c = Color(0.20, 0.20, 0.21)
			3: c = Color(0.08, 0.20, 0.27)
			1:
				c = Color(0.46, 0.42, 0.36).lerp(Color(0.30, 0.34, 0.36), field[b + 6]/255.0)
				for i in range(3):
					c = c.lerp(Guide.COLOURS[i]*Color(0.85, 0.85, 0.85), minf(1.0, field[b + i]/170.0)*0.9)
				for i in [3, 4]:
					if field[b + i] > 4:
						c = c.lerp(Guide.COLOURS[i], 0.45 + 0.55*field[b + i]/255.0)
		out.set_pixel(k % WIDE, k/WIDE, c)
	return out

func row_at(at: Vector2) -> int:
	var y := at.y - (BOX.position.y + SIDE + 58.0)
	return int(y/ROW) if visible and y >= 0.0 and y < 5*ROW and at.x > BOX.position.x and at.x < BOX.end.x else -1

func heading(g: Dictionary) -> String:
	if not g["lifeless"]:
		return "ASKING THE GROUND   %d of %d" % [int(g["samples"]), int(g["samples_most"])]
	return "FOREST   %.1f hectares" % (int(g["wood"])*0.04) if g["forest"] else "ALIVE   %.1f hectares" % (int(g["green"])*0.04) if g["sown"] else "NOTHING LIVES HERE"

func here_line(g: Dictionary) -> String:
	return "Here: damp %.0f%%, soil %.0f%%" % [100.0*float(g["wet"]), 100.0*float(g["soil"])] if g.has("wet") else ""

func asking(g: Dictionary) -> String:
	return "Hold still to read a sample. Three of them, at least %.0f m apart, tell whether anything lives here." % float(g["apart_m"])

func short(g: Dictionary, k: int) -> String:
	return "Would take here" if String(g["why"][k]) == "" else String(g["why"][k]) if String(g["knows"][k]) == "" else "Seed not written yet"

func good(g: Dictionary, k: int) -> bool:
	return String(g["why"][k]) == ""

func _draw() -> void:
	var g := about()
	if g.is_empty():
		return
	var font := get_theme_default_font()
	draw_rect(BOX, Color(Look.BASALT, 0.80))
	var corner := BOX.position + Vector2(28, 34)
	draw_string(font, BOX.position + Vector2(14, 22), heading(g), HORIZONTAL_ALIGNMENT_LEFT, 220, 13, Look.GREEN if g["sown"] else Look.INK)
	draw_texture_rect(picture, Rect2(corner, Vector2(SIDE, SIDE)), false)
	var to := func(x: float, z: float) -> Vector2: return corner + Vector2(x/20.0 + WIDE*0.5, z/20.0 + WIDE*0.5)*SIDE/WIDE
	for s in g["sampled"]:
		draw_arc(to.call(s.x, s.y), 4.0, 0, TAU, 16, Look.ICE, 1.4, true)
	draw_rect(Rect2(to.call(0.0, 0.0) - Vector2(2.5, 2.5), Vector2(5, 5)), Look.AMBER)
	var at: Vector3 = v.standing()
	var yaw: float = v.facing()
	var p: Vector2 = to.call(at.x, at.z)
	var ahead := Vector2(cos(yaw), -sin(yaw))
	draw_colored_polygon(PackedVector2Array([p + ahead*8.0, p - ahead*4.0 + ahead.orthogonal()*4.5, p - ahead*4.0 - ahead.orthogonal()*4.5]), Color.WHITE)
	var y := corner.y + SIDE + 17.0
	if here_line(g) != "":
		draw_string(font, Vector2(BOX.position.x + 14, y), here_line(g), HORIZONTAL_ALIGNMENT_LEFT, 216, 12, Look.MUTED)
	if g["lifeless"]:
		draw_string(font, BOX.position + Vector2(BOX.size.x - 94, 22), "%d packet%s" % [int(g["packs"]), "" if int(g["packs"]) == 1 else "s"], HORIZONTAL_ALIGNMENT_RIGHT, 80, 12, Look.AMBER if int(g["packs"]) > 0 else Look.MUTED)
	if not g["lifeless"]:
		var share := float(g["sample_share"])
		draw_rect(Rect2(BOX.position.x + 14, y + 12, 216, 5), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(BOX.position.x + 14, y + 12, 216*share, 5), Look.ICE)
		_lines(font, Vector2(BOX.position.x + 14, y + 36), asking(g), Look.MUTED)
		return
	for k in range(5):
		var top := BOX.position.y + SIDE + 58.0 + k*ROW
		var can := good(g, k)
		if flash[k] > 0.0:
			draw_rect(Rect2(BOX.position.x + 4, top, BOX.size.x - 8, ROW - 2), Color(Look.GREEN, 0.35*flash[k]))
		var ink: Color = Look.AMBER if can else Look.MUTED
		draw_rect(Rect2(BOX.position.x + 12, top + 4, 20, 20), Color(ink, 0.20))
		draw_string(font, Vector2(BOX.position.x + 18, top + 19), str(k + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink)
		draw_circle(Vector2(BOX.position.x + 43, top + 14), 5.0, Color(inks()[k], 1.0 if can else 0.55))
		draw_string(font, Vector2(BOX.position.x + 54, top + 12), names()[k], HORIZONTAL_ALIGNMENT_LEFT, 110, 13, Look.INK if can else Look.MUTED)
		var have := float(g["have"][k]) if g.has("have") else 0.0
		if have > 0.0:
			draw_rect(Rect2(BOX.end.x - 72, top + 5, 58, 5), Color(0, 0, 0, 0.5))
			draw_rect(Rect2(BOX.end.x - 72, top + 5, 58*have, 5), inks()[k])
		draw_string(font, Vector2(BOX.position.x + 54, top + 25), short(g, k), HORIZONTAL_ALIGNMENT_LEFT, 186, 10, Look.GREEN if can else Look.MUTED)

func _lines(font: Font, at: Vector2, text: String, ink: Color) -> void:
	draw_multiline_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, 216, 13, -1, ink)
