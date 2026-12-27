extends Control
## A worker at a glance: its picture, whether it is at work, its charge and its load.
const Look = preload("res://earned_eye/interface_theme.gd")
const Icons = preload("res://earned_eye/icons.gd")
const Pictures = preload("res://earned_eye/item_pictures.gd")
var id := ""
var body: Callable
var working := false
var charge := -1.0             # 0 to 1, or -1 where there is no such store
var load_share := -1.0
var charge_words := ""
var load_words := ""
var store_sign := "battery"

func _init(who: String, node: Callable) -> void:
	id = who
	body = node
	custom_minimum_size = Vector2(168, 196)
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN

func show_state(now_working: bool, energy: float, energy_words: String, cargo: float, cargo_words: String) -> void:
	working = now_working
	charge = energy
	charge_words = energy_words
	load_share = cargo
	load_words = cargo_words
	queue_redraw()

func _draw() -> void:
	var well := Rect2(0, 0, size.x, 132)
	draw_style_box(Look.box(Look.BASALT.darkened(0.12), 0, 0, 8), well)
	var side := 128.0
	draw_texture_rect(Pictures.of_body(id, body), Rect2(well.get_center() - Vector2.ONE*side*0.5, Vector2.ONE*side), false)
	var ink := Look.GREEN if working else Look.MUTED
	var font := Look.lettering(0.3)
	var words := "At work" if working else "Resting"
	draw_circle(Vector2(14, 15), 4.5, ink, true, -1.0, true)
	draw_string(font, Vector2(25, 20), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink)
	_bar(142.0, store_sign, charge, charge_words, Look.RED if charge < 0.15 else Look.ICE)
	_bar(170.0, "box", load_share, load_words, Look.AMBER)

func _bar(y: float, sign_name: String, share: float, words: String, ink: Color) -> void:
	if share < 0.0:
		return
	var font := Look.lettering(0.2)
	draw_texture_rect(Icons.get_icon(sign_name, 20, Look.MUTED), Rect2(0, y, 20, 20), false)
	draw_string(font, Vector2(28, y + 11), words, HORIZONTAL_ALIGNMENT_LEFT, size.x - 28.0, 13, Look.INK)
	draw_style_box(Look.box(Look.RAISED, 0, 0, 3), Rect2(28, y + 15, size.x - 28.0, 6))
	if share > 0.0:
		draw_style_box(Look.box(ink, 0, 0, 3), Rect2(28, y + 15, maxf((size.x - 28.0)*clampf(share, 0.0, 1.0), 6.0), 6))
