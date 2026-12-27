extends Control
## How whole the wreck still is: one dial for each system, green to red. Shown on Ship
## and Diagnostics. Read only.
const Look = preload("res://earned_eye/interface_theme.gd")
const Icons = preload("res://earned_eye/icons.gd")
const SYSTEMS := [["sensors", "Eyes and sensors", "lens"], ["computation", "Computer", "computer"], ["thermal", "Heat control", "heat"], ["propulsion", "Old drive", "propulsion"]]
var integrity: Dictionary = {}
var large := false

func _init(big := false) -> void:
	large = big
	custom_minimum_size.y = 168 if big else 78
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resized.connect(queue_redraw)

func present(now: Dictionary) -> void:
	if now != integrity:
		integrity = now.duplicate()
		queue_redraw()

static func ink_of(share: float) -> Color:
	return Look.GREEN if share >= 0.75 else Look.AMBER if share >= 0.3 else Look.RED

func _draw() -> void:
	var font := Look.lettering(0.2)
	var gap := minf(size.x/SYSTEMS.size(), 230.0)
	var r := 48.0 if large else 23.0
	for i in SYSTEMS.size():
		var share := clampf(float(integrity.get(SYSTEMS[i][0], 0.0)), 0.0, 1.0)
		var at := Vector2((i + 0.5)*gap, r + (7.0 if large else 4.0))
		var thick := 9.0 if large else 6.0
		draw_arc(at, r, PI*0.75, PI*2.25, 64, Look.RAISED, thick, true)
		if share > 0.0:
			draw_arc(at, r, PI*0.75, PI*0.75 + PI*1.5*share, 64, ink_of(share), thick, true)
		var side := 38.0 if large else 20.0
		draw_texture_rect(Icons.get_icon(SYSTEMS[i][2], 38, Look.INK), Rect2(at - Vector2(side*0.5, side*0.62), Vector2.ONE*side), false)
		_centred(font, "%.0f%%" % (share*100.0), Vector2(at.x, at.y + r*0.97), 19 if large else 13, Look.INK)
		var words: String = SYSTEMS[i][1]
		if font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x > gap - 8.0:
			words = words.get_slice(" ", 0)
		_centred(font, words, Vector2(at.x, at.y + r + (32.0 if large else 19.0)), 16 if large else 13, Look.MUTED)

func _centred(font: Font, words: String, at: Vector2, px: int, ink: Color) -> void:
	draw_string(font, at - Vector2(font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x*0.5, 0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
