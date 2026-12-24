extends VBoxContainer
## Readable layout for the first eye's status bar: what the camera is, the
## power reserve, what is happening, and which keys work now.
const Look = preload("res://earned_eye/interface_theme.gd")
const ReserveStrip = preload("res://earned_eye/reserve_strip.gd")
var feed_line: Label
var reserve: HBoxContainer
var message: Label
var navigation: Label
var keys: HFlowContainer
var shown_keys: Array = []

## Dark glass that fades up into the picture instead of a slab across it.
static func scrim() -> StyleBoxTexture:
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.34, 1.0])
	fade.colors = PackedColorArray([Color(Look.BASALT, 0.0), Color(Look.BASALT, 0.66), Color(Look.BASALT, 0.90)])
	var strip := GradientTexture2D.new()
	strip.gradient = fade
	strip.fill_from = Vector2(0, 0)
	strip.fill_to = Vector2(0, 1)
	strip.width = 8
	strip.height = 128
	var box := StyleBoxTexture.new()
	box.texture = strip
	box.content_margin_left = 24
	box.content_margin_right = 24
	box.content_margin_top = 34
	box.content_margin_bottom = 12
	return box

func _init() -> void:
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	add_child(top)
	reserve = ReserveStrip.new()
	reserve.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(reserve)
	message = Label.new()
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.add_theme_font_size_override("font_size", 16)
	message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var middle := HBoxContainer.new()
	middle.add_theme_constant_override("separation", 18)
	middle.add_child(message)
	add_child(middle)
	navigation = Label.new()
	navigation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	navigation.add_theme_color_override("font_color", Look.AMBER)
	navigation.hide()
	add_child(navigation)
	keys = HFlowContainer.new()
	keys.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	keys.add_theme_constant_override("h_separation", 14)
	add_child(keys)
	feed_line = Label.new()
	feed_line.theme_type_variation = "MutedLabel"
	# Beside the message, so the key row keeps the whole width.
	feed_line.size_flags_vertical = Control.SIZE_SHRINK_END
	# In a narrow window this line gives way, never the message.
	feed_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feed_line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	feed_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	middle.add_child(feed_line)

## key_list: [[key, action], ...]
func present(phase: String, power: Dictionary, target: float, feedback: String, key_list: Array, waypoint: String = "") -> void:
	# The marks in the picture already say where the rocks are.
	var parts := Array(phase.split(" // ")).filter(func(part): return part != "FORWARD VIEW" and not part.begins_with("CRAG "))
	var where := func(part): return part.begins_with("HEADING") or part.begins_with("RAMP") or part.begins_with("ON THE RAMP")
	feed_line.text = "   ".join(parts.filter(where)+parts.filter(func(part): return not where.call(part)))
	reserve.present(power, target)
	message.text = feedback
	navigation.text = waypoint
	navigation.visible = not waypoint.is_empty()
	if key_list == shown_keys:
		return
	shown_keys = key_list.duplicate(true)
	for child in keys.get_children():
		keys.remove_child(child)
		child.queue_free()
	for pair in key_list:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 5)
		var cap := PanelContainer.new()
		cap.theme_type_variation = "KeyCap"
		var key := Label.new()
		key.text = pair[0]
		key.add_theme_font_size_override("font_size", Look.SMALL)
		key.add_theme_color_override("font_color", Look.AMBER)
		cap.add_child(key)
		row.add_child(cap)
		var label := Label.new()
		label.text = pair[1]
		label.theme_type_variation = "MutedLabel"
		row.add_child(label)
		keys.add_child(row)
