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
var also_urgent := false
var shown_also_urgent := false
const WAY_PX := 190.0
const Icons = preload("res://earned_eye/icons.gd")
var sign_box: Control
var sign_name := "target"
var share := -1.0              # how far the goal is, from "NEXT (7/12)"
## The lines under the step: a sign says what each is about, instead of a word in capitals.
const SIGNS := {"SUGGESTED GOAL": "flag", "GOAL": "flag", "ACTIVE GOAL": "flag", "YOUR GOAL": "flag", "NEED": "parts", "WHERE": "Map", "WHY": "question", "FIRST": "setup", "BLOCKED": "blocked", "ALSO": "Workers"}

func _init() -> void:
	add_theme_stylebox_override("panel", Look.plate(Color(Look.RAISED, 0.62), 14, 9, 12))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	add_child(row)
	sign_box = Control.new()
	sign_box.custom_minimum_size = Vector2(50, 50)
	sign_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sign_box.draw.connect(_draw_sign)
	row.add_child(sign_box)
	stack = VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stack.add_theme_constant_override("separation", 2)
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
	offer_leave(false, false)
	buttons.add_child(leave)

## Out of optional research, or back to the last crossroads.
func offer_leave(optional: bool, crossroads: bool) -> void:
	leave.visible = optional or crossroads
	leave.text = "Main path" if optional or not crossroads else "Choose again"
	leave.tooltip_text = "This goal is optional research. Nothing you need to launch waits for it. Press to go back to the main path; you can return to it in Engineering." if optional or not crossroads else "Go back to the two ways and take the other one. What you have begun is kept."

## On its own screen the card says everything. On the others it keeps to the step and
## what stands in the way, so that the screen itself has the room; the rest is one
## touch of the pointer away.
var brief := false
var was_brief := false

func present() -> void:
	if source.text == shown and also == shown_also and brief == was_brief and also_urgent == shown_also_urgent:
		return
	was_brief = brief
	shown = source.text
	shown_also = also
	shown_also_urgent = also_urgent
	share = -1.0
	sign_name = "target"
	for child in stack.get_children():
		stack.remove_child(child)
		child.queue_free()
	var lines := Array(shown.split("\n"))
	# The action leads; purpose and goal follow as supporting text.
	var rank := func(line: String) -> int:
		var key := line.strip_edges()
		return 0 if key.begins_with("NEXT") else 1 if key.begins_with("BLOCKED") else 2
	var context := PackedStringArray()
	var said := lines.filter(func(line): return line.strip_edges().begins_with("NEXT")).size()
	for wanted in 3:
		for line: String in lines:
			if line.strip_edges().is_empty() or rank.call(line) != wanted:
				continue
			if wanted < 2 or brief:
				# Even the visible supporting line can be ellipsized on a compact screen.
				context.append(line.strip_edges())
			if wanted == 2 and brief and not (said == 1 and stack.get_child_count() == 1 and not line.strip_edges().contains("GOAL")):
				continue
			if wanted == 0:
				_step(line.strip_edges())
			else:
				_note(line.strip_edges(), Look.RED if wanted == 1 else Look.MUTED if lines.size() > 1 else Look.INK)
	button.tooltip_text = "\n".join(context)
	# A hint waits on the first screen; a worker that stands idle is news on all of them.
	if also != "" and (not brief or also_urgent):
		_note("ALSO: " + also, Look.ICE, also_urgent).name = "Also"
	sign_box.queue_redraw()

## "NEXT (3/9): Research → Iron ore → Does it melt?" as a way to follow: the screens
## in grey with their own signs, and what to press at the end of it.
func _step(line: String) -> void:
	var head := line.get_slice(":", 0)
	var rest := line.trim_prefix(head + ":").strip_edges()
	share = -1.0
	if head.contains("("):
		var count := head.get_slice("(", 1).trim_suffix(")").split("/")
		if count.size() == 2 and float(count[1]) > 0.0:
			share = clampf((float(count[0]) - 1.0)/float(count[1]), 0.0, 1.0)
	var way := HFlowContainer.new()
	way.add_theme_constant_override("h_separation", 8)
	way.add_theme_constant_override("v_separation", 0)
	stack.add_child(way)
	var parts := rest.split(" → ")
	sign_name = parts[0] if Icons.has(parts[0]) else "target"
	for i in parts.size():
		# The arrow belongs to what it leads to, so the two wrap together.
		var stop := HBoxContainer.new()
		stop.add_theme_constant_override("separation", 8)
		if i > 0:
			stop.add_child(Icons.mark("ready", 11, Look.MUTED.darkened(0.2)))
		var last := i == parts.size() - 1
		var words := Look.text(parts[i], 19 if last else 16, Look.AMBER if last else Look.INK, true)
		if parts.size() == 1 or (last and words.get_minimum_size().x > WAY_PX):
			# A long final action must wrap rather than expand the card off-screen.
			words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			stop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		elif i > 0 and not last and words.get_minimum_size().x > WAY_PX:
			# The way there may be cut short, never its end.
			words.tooltip_text = parts[i]
			words.mouse_filter = Control.MOUSE_FILTER_PASS
			words.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			words.custom_minimum_size.x = WAY_PX
		stop.add_child(words)
		way.add_child(stop)

func _note(line: String, ink: Color, force_wrap := false) -> Control:
	var head := line.get_slice(":", 0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	var words := line
	for key: String in SIGNS:
		if head == key:
			var mark := Icons.mark(SIGNS[key], 16, ink)
			mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			mark.tooltip_text = key.capitalize()
			row.add_child(mark)
			words = line.trim_prefix(head + ":").strip_edges()
			break
	var label := Look.text(words, Look.SMALL, ink)
	if brief and ink != Look.RED and not force_wrap:
		# One line on the other screens; the whole of it is in the tooltip and on Ship.
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.tooltip_text = words
		label.mouse_filter = Control.MOUSE_FILTER_PASS
	else:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	stack.add_child(row)
	return row

func _draw_sign() -> void:
	var middle := sign_box.size*0.5
	sign_box.draw_circle(middle, 21.0, Color(Look.AMBER, 0.16), true, -1.0, true)
	sign_box.draw_arc(middle, 22.0, 0.0, TAU, 48, Color(Look.AMBER, 0.30), 3.0, true)
	if share >= 0.0:
		sign_box.draw_arc(middle, 22.0, -PI*0.5, -PI*0.5 + TAU*maxf(share, 0.02), 48, Look.AMBER, 3.0, true)
	sign_box.draw_texture_rect(Icons.get_icon(sign_name, 26, Look.AMBER), Rect2(middle - Vector2(13, 13), Vector2(26, 26)), false)
