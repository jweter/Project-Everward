extends VBoxContainer
## Readable layout for the first eye's status bar: what the camera is, the
## power reserve, what is happening, and which keys work now.
const Look = preload("res://earned_eye/interface_theme.gd")
const ReserveStrip = preload("res://earned_eye/reserve_strip.gd")
const Icons = preload("res://earned_eye/icons.gd")
const SMALL_WINDOW := 620.0
const EXTRA_KEYS := ["P", "M", "T", "V", "X"]
## Switches and tools: they stay readable, but step back behind the keys that act.
const QUIET_KEYS := ["V", "T", "P", "X", "C", "H", "M", "F6", "Esc"]
var next_row: HBoxContainer
var feed_line: Label
var reserve: HBoxContainer
var message: Label
var navigation: Label
var next_line: Label
var keys: HFlowContainer
var quiet_keys: HFlowContainer
var shown_keys: Array = []
var was_small := false
var wanted_keys: Array = []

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

## The guide's NEXT line as it reads on the picture itself, where "View eye" is already done.
static func next_step(advice: String, g_takes_it := false) -> String:
	for line in advice.split("\n"):
		if line.strip_edges().begins_with("NEXT"):
			var step := line.strip_edges().get_slice(":", 0) + ": "
			var rest := line.strip_edges().trim_prefix(step).trim_prefix("View eye, ")
			# This picture is the eye, so there is nothing left to press.
			if rest.begins_with("View eye"):
				return ""
			if g_takes_it and rest.ends_with("→ Acquire local specimen"):
				return step + "Press G to pick up " + rest.get_slice(" → ", 1)
			return step + rest.left(1).to_upper() + rest.substr(1) + ("   [Tab]" if rest.contains("→") else "")
	return ""

func _init() -> void:
	resized.connect(fit)
	add_theme_constant_override("separation", 9)
	next_row = HBoxContainer.new()
	next_row.add_theme_constant_override("separation", 10)
	next_row.hide()
	add_child(next_row)
	next_line = Label.new()
	next_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	next_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	next_line.add_theme_font_override("font", Look.lettering(0.25))
	next_line.add_theme_font_size_override("font_size", 20)
	next_line.add_theme_color_override("font_color", Look.AMBER)
	# The whole way there, for whoever needs the words; the row shows its two ends.
	var whole := Control.new()
	whole.hide()
	next_row.add_child(whole)
	whole.add_child(next_line)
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
	# The switches wait on a quiet line of their own.
	quiet_keys = HFlowContainer.new()
	quiet_keys.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quiet_keys.add_theme_constant_override("h_separation", 14)
	add_child(quiet_keys)
	feed_line = Label.new()
	feed_line.theme_type_variation = "MutedLabel"
	# Beside the message, so the key row keeps the whole width.
	feed_line.size_flags_vertical = Control.SIZE_SHRINK_END
	# In a narrow window this line gives way, never the message.
	feed_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feed_line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	feed_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	middle.add_child(feed_line)

## In a small window the lines close up, so that the picture keeps most of the screen.
func fit() -> bool:
	var small := is_inside_tree() and get_viewport_rect().size.y < SMALL_WINDOW
	reserve.set_small(small)
	add_theme_constant_override("separation", 4 if small else 9)
	if small != was_small:
		was_small = small
		show_next()
		lay_keys()
	message.add_theme_font_size_override("font_size", 14 if small else 16)
	var pane := get_parent() as PanelContainer
	if pane != null and pane.get_theme_stylebox("panel") is StyleBoxTexture:
		pane.get_theme_stylebox("panel").content_margin_top = 20 if small else 34
	return small

## The step itself large, and the screen it is on beside the key that opens it.
func show_next() -> void:
	for child in next_row.get_children().slice(1):
		next_row.remove_child(child)
		child.queue_free()
	if next_line.text.is_empty():
		return
	var words := next_line.text.trim_suffix("[Tab]").strip_edges()
	if words.begins_with("NEXT"):
		words = words.substr(words.find(":") + 1).strip_edges()
	var way := words.split(" → ")
	var small := is_inside_tree() and get_viewport_rect().size.y < SMALL_WINDOW
	next_row.add_child(Icons.mark(way[0] if way.size() > 1 and Icons.has(way[0]) else "target", 20 if small else 26, Look.AMBER))
	var step := Look.text(way[-1], 16 if small else 21, Look.AMBER, true)
	next_row.add_child(step)
	if way.size() > 1:
		next_row.add_child(key_cap("Tab", 13, Look.AMBER))
		var there := Look.text(", ".join(way.slice(0, -1)), 14, Look.INK)
		there.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		there.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		next_row.add_child(there)
	else:
		step.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		step.size_flags_horizontal = Control.SIZE_EXPAND_FILL

static func key_cap(key: String, px: int, ink: Color) -> PanelContainer:
	var cap := PanelContainer.new()
	cap.theme_type_variation = "KeyCap"
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cap.add_child(Look.text(key, px, ink, true))
	return cap

## key_list: [[key, action], ...]
func present(phase: String, power: Dictionary, target: float, feedback: String, key_list: Array, waypoint: String = "", next: String = "") -> void:
	if next_line.text != next:
		next_line.text = next
		show_next()
	next_line.visible = not next.is_empty()
	next_row.visible = next_line.visible
	# The marks in the picture already say where the rocks are.
	var parts := Array(phase.split(" // ")).filter(func(part): return part != "FORWARD VIEW" and not part.begins_with("CRAG "))
	var where := func(part): return part.begins_with("HEADING") or part.begins_with("RAMP") or part.begins_with("ON THE RAMP")
	feed_line.text = "   ".join(parts.filter(where)+parts.filter(func(part): return not where.call(part)))
	reserve.present(power, target)
	message.text = feedback
	navigation.text = waypoint
	navigation.visible = not waypoint.is_empty()
	wanted_keys = key_list
	fit()
	lay_keys()

func lay_keys() -> void:
	# In a small window the picture matters more than the keys it can do without.
	var small := was_small
	var key_list := wanted_keys.filter(func(pair): return not pair[0] in EXTRA_KEYS) if small else wanted_keys
	if key_list == shown_keys and quiet_keys.visible != small:
		return
	shown_keys = key_list.duplicate(true)
	quiet_keys.visible = not small
	for child in keys.get_children() + quiet_keys.get_children():
		child.get_parent().remove_child(child)
		child.queue_free()
	for pair in key_list:
		var quiet: bool = pair[0] in QUIET_KEYS
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.add_child(key_cap(pair[0], 13 if quiet or small else 16, Look.MUTED if quiet else Look.AMBER))
		row.add_child(Look.text(pair[1], 13 if quiet or small else 15, Look.MUTED if quiet else Look.INK))
		(quiet_keys if quiet and not small else keys).add_child(row)
