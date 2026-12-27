extends PanelContainer
## Draws the purpose guide so the next step reads first. The complete advice
## stays in `source`, whose text the guide writes; every line of it is shown.
const Look = preload("res://earned_eye/interface_theme.gd")
var source: Label
var button: Button
var leave: Button              # shown while the goal is optional research
var stack: VBoxContainer
var shown := "-"
var also := ""                 # something the workers could do meanwhile; never the next step
var shown_also := ""

func _init() -> void:
	var style := Look.box(Look.PANEL.lightened(0.03), 14, 8)
	style.border_color = Look.AMBER
	style.border_width_left = 3
	add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	add_child(row)
	stack = VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stack.add_theme_constant_override("separation", 1)
	row.add_child(stack)
	source = Label.new()
	source.hide()
	row.add_child(source)
	button = Button.new()
	button.theme_type_variation = "PrimaryButton"
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.custom_minimum_size.x = 112
	var buttons := VBoxContainer.new()
	buttons.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(buttons)
	buttons.add_child(button)
	leave = Button.new()
	leave.text = "Main path"
	leave.tooltip_text = "This goal is optional research. Nothing you need to launch waits for it. Press to go back to the main path; you can return to it in Engineering."
	leave.hide()
	buttons.add_child(leave)

func present() -> void:
	if source.text == shown and also == shown_also:
		return
	shown = source.text
	shown_also = also
	for child in stack.get_children():
		stack.remove_child(child)
		child.queue_free()
	var lines := Array(shown.split("\n"))
	# The action leads; purpose and goal follow as supporting text.
	var rank := func(line: String) -> int:
		var key := line.strip_edges()
		return 0 if key.begins_with("NEXT") else 1 if key.begins_with("BLOCKED") else 2
	var context := PackedStringArray()
	for wanted in 3:
		for line: String in lines:
			if line.strip_edges().is_empty() or rank.call(line) != wanted:
				continue
			if wanted < 2:
				context.append(line.strip_edges())
			var label := Label.new()
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label.text = line
			if wanted == 0:
				label.add_theme_color_override("font_color", Look.AMBER)
			elif wanted == 2 and lines.size() > 1:
				label.theme_type_variation = "MutedLabel"
			elif wanted == 1:
				label.add_theme_color_override("font_color", Look.RED)
				label.add_theme_font_size_override("font_size", Look.SMALL)
			stack.add_child(label)
	button.tooltip_text = "\n".join(context)
	if also != "":
		var hint := Label.new()
		hint.name = "Also"
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.text = "ALSO: " + also
		hint.add_theme_color_override("font_color", Look.ICE)
		hint.add_theme_font_size_override("font_size", Look.SMALL)
		stack.add_child(hint)
