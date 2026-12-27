extends Control
## Draws the rows of an ItemList as cards with a sign and a mark for their state. The list
## underneath stays what it was: it holds the words, the choice, the keys and the scrolling.
## Only its own drawing is switched off.
const Look = preload("res://earned_eye/interface_theme.gd")
const Icons = preload("res://earned_eye/icons.gd")
## The word in brackets -> [sign, colour, words for the tooltip].
const MARKS := {"investigated": ["done", Look.GREEN], "ready": ["ready", Look.AMBER], "blocked": ["blocked", Look.RED], "future instrument": ["clock", Look.MUTED],
	"CRITICAL": ["warning", Look.RED], "LIMITING": ["warning", Look.AMBER], "NEXT": ["ready", Look.AMBER], "IMPROVE": ["star", Look.ICE], "WATCH": ["look", Look.MUTED], "DEFERRED": ["clock", Look.MUTED]}
var list: ItemList
## Index -> the sign at the left of the row, or "" for none.
var sign_for := func(_index: int) -> String: return ""

func dress(what: ItemList, signs: Callable, tall := 13) -> void:
	list = what
	sign_for = signs
	list.self_modulate.a = 0.0
	list.add_theme_constant_override("v_separation", tall)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	list.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true

func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()

static func bare(text: String) -> String:
	return text.trim_prefix("NEW • ").get_slice("] ", 1) if text.contains("] ") else text

func _draw() -> void:
	var font := Look.lettering(0.2)
	var bar := list.get_v_scroll_bar()
	var wide := size.x - (bar.size.x + 4.0 if bar.visible else 0.0)
	var over := list.get_item_at_position(list.get_local_mouse_position(), true) if list.get_global_rect().has_point(list.get_global_mouse_position()) else -1
	for i in list.item_count:
		var at := list.get_item_rect(i)
		var plate := Rect2(0, at.position.y - bar.value + 1.0, wide, at.size.y - 3.0)
		if plate.end.y < 0.0 or plate.position.y > size.y:
			continue
		var words := list.get_item_text(i)
		var state := words.get_slice("[", 1).get_slice("]", 0) if words.contains("] ") else ""
		var picked := list.is_selected(i)
		draw_style_box(Look.box(Look.RAISED if picked else Look.PANEL.lightened(0.05) if i == over else Look.PANEL, 0, 0, 7, Look.AMBER if picked else Color.TRANSPARENT), plate)
		var y := plate.get_center().y
		var x := 9.0
		var name_of: String = sign_for.call(i)
		var mark: Array = MARKS.get(state, ["", Look.MUTED])
		var quiet: bool = state in ["future instrument", "DEFERRED", "WATCH"]
		if not name_of.is_empty():
			draw_texture_rect(Icons.get_icon(name_of, 20, Look.MUTED if quiet else Look.INK), Rect2(x, y - 10.0, 20, 20), false)
			x += 29.0
		var room := wide - x - 34.0
		draw_string(font, Vector2(x, y + 5.0), fit(font, bare(words), room), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Look.MUTED if quiet else Look.INK)
		if not String(mark[0]).is_empty():
			draw_texture_rect(Icons.get_icon(mark[0], 18, mark[1]), Rect2(wide - 27.0, y - 9.0, 18, 18), false)
		if words.begins_with("NEW"):
			draw_circle(Vector2(wide - 34.0, y - 8.0), 3.5, Look.AMBER, true, -1.0, true)

static func fit(font: Font, words: String, room: float) -> String:
	if font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x <= room:
		return words
	while words.length() > 4 and font.get_string_size(words + "...", HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x > room:
		words = words.left(-1)
	return words.strip_edges() + "..."
