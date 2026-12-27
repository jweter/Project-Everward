extends Label
## One line of a project's plan. The label keeps the plain words ("2. [NEXT] Melt it");
## what is seen is a stepper: numbered stops on one line, green where they are done.
const Look = preload("res://earned_eye/interface_theme.gd")
const Icons = preload("res://earned_eye/icons.gd")
const Note = preload("res://earned_eye/note_view.gd")
var number := 0
var state := ""
var ink := Color.WHITE
var last := false

func _init(words: String, colour: Color) -> void:
	text = words
	ink = colour
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var line := words.strip_edges()
	if words.left(1).is_valid_int() and line.contains(". [") and line.contains("] "):
		number = int(line.get_slice(".", 0))
		state = line.get_slice("[", 1).get_slice("]", 0)
		_seen(line.get_slice("] ", 1), 34, 16, Look.AMBER if state == "NEXT" else Look.INK if state != "DONE" else Look.MUTED, "", state == "NEXT")
	elif words.begins_with("     "):
		var key := line.get_slice(":", 0)
		if Note.KEYS.has(key):
			_seen(line.substr(key.length() + 1).strip_edges(), 34, 14, colour, Note.KEYS[key][0])
		else:
			_seen(line, 34, 14, colour, "")
	elif words.begins_with("WHY THIS PROJECT: "):
		_seen(words.trim_prefix("WHY THIS PROJECT: "), 0, 15, Look.INK, "target")
	elif words.begins_with("IT NEEDS: "):
		var need := words.trim_prefix("IT NEEDS: ")
		_seen("Needs " + need, 0, 15, Look.AMBER, "rock")

func _seen(words: String, indent: int, px: int, colour: Color, sign_name: String, strong := false) -> void:
	self_modulate.a = 0.0
	add_theme_font_size_override("font_size", px)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = indent
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	if not sign_name.is_empty():
		var mark := Icons.mark(sign_name, 17, colour)
		mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(mark)
	var seen := Look.text(words, px, colour, strong or number > 0)
	seen.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	seen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seen.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(seen)
	# The words without their prefix take no more lines than the label itself does,
	# except where the indent narrows them.
	row.minimum_size_changed.connect(func(): custom_minimum_size.y = row.get_combined_minimum_size().y)
	if number > 0:
		var stop := Control.new()
		stop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		stop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stop.draw.connect(func(): _stop(stop))
		add_child(stop)

func _stop(on: Control) -> void:
	var at := Vector2(12, 12)
	var done := state == "DONE"
	var next := state == "NEXT"
	if done:
		on.draw_circle(at, 10.0, Color(Look.GREEN, 0.20), true, -1.0, true)
		on.draw_texture_rect(Icons.get_icon("done", 18, Look.GREEN), Rect2(at - Vector2.ONE*9.0, Vector2.ONE*18.0), false)
		return
	on.draw_circle(at, 10.5, Look.AMBER if next else Look.LINE, next, -1.0 if next else 1.6, true)
	var font := Look.lettering(0.5)
	var words := str(number)
	on.draw_string(font, at + Vector2(-font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x*0.5, 5), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Look.BASALT if next else Look.MUTED)
