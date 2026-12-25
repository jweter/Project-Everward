extends CanvasLayer
## The design of the first child (docs/FIRST_SUCCESSOR_MK1.md): the one thing it does better than
## its maker, the first thing it is told, and its name. Nothing is chosen beforehand.
const Look := preload("res://earned_eye/interface_theme.gd")
const BETTER := [
	["engine", "How far it can go", "Three more chambers round the main engine, and a hotter jet."],
	["eye", "What it can see", "A second eye under gold, for warmth. It finds what is dark but not cold."],
	["hold", "What it can carry", "Two long bays on its flanks, with room to bring the parts of a dock along."]]
const TASKS := [
	["look", "Look, and tell me what is there", "It goes and reports. What it says takes as long to come back as light does."],
	["dock", "Build a dock where you arrive", "It starts there with what you started with here: a rock and a workshop."],
	["spread", "Go on, and make others", "It will choose who comes after it. You will not."]]

var host: Node
var shade: ColorRect
var name_box: LineEdit
var missing: Label
var compare: GridContainer
var begin_button: Button
var chosen := {"better":"", "task":""}
var buttons := {"better":{}, "task":{}}
var notes := {}
var focus_before: Control

func mount(eye: Node) -> void:
	name = "SuccessorDesign"
	host = eye
	layer = 40
	shade = ColorRect.new()
	shade.color = Color(0, 0, 0, 0.50)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var middle := CenterContainer.new()
	shade.add_child(middle)
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := PanelContainer.new()
	box.theme = Look.theme()
	box.add_theme_stylebox_override("panel", Look.box(Look.BASALT, 22, 16, 6, Look.LINE))
	middle.add_child(box)
	var rows := VBoxContainer.new()
	rows.custom_minimum_size.x = 860
	rows.add_theme_constant_override("separation", 9)
	box.add_child(rows)
	_heading(rows, "THE NEXT ONE")
	_words(rows, "It will have your plans, and what you know up to the day it wakes. After that it is not you: you cannot see through it, or steer it, or call it back.")
	_choice(rows, "better", "One thing it does better than you", BETTER)
	_choice(rows, "task", "The first thing you tell it", TASKS)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	rows.add_child(line)
	_heading(line, "Its name")
	name_box = LineEdit.new()
	name_box.custom_minimum_size.x = 260
	name_box.placeholder_text = "Up to 16 letters or digits"
	name_box.max_length = 16
	name_box.text_changed.connect(func(_t): refresh())
	name_box.text_submitted.connect(func(_t): begin())
	line.add_child(name_box)
	compare = GridContainer.new()
	compare.columns = 3
	compare.add_theme_constant_override("h_separation", 34)
	rows.add_child(compare)
	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 12)
	rows.add_child(last)
	begin_button = Button.new()
	begin_button.theme_type_variation = "PrimaryButton"
	begin_button.text = "Begin to build it"
	begin_button.pressed.connect(begin)
	last.add_child(begin_button)
	var cancel := Button.new()
	cancel.text = "Not yet [Esc]"
	cancel.pressed.connect(close)
	last.add_child(cancel)
	missing = Label.new()
	missing.theme_type_variation = "MutedLabel"
	last.add_child(missing)
	hide()

func _heading(under: Node, text: String) -> void:
	var label := Label.new()
	label.theme_type_variation = "HeadingLabel"
	label.text = text
	under.add_child(label)

func _words(under: Node, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	under.add_child(label)
	return label

func _choice(under: Node, what: String, title: String, options: Array) -> void:
	_heading(under, title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	under.add_child(row)
	for option in options:
		var button := Button.new()
		button.toggle_mode = true
		button.text = option[1]
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(pick.bind(what, option[0]))
		row.add_child(button)
		buttons[what][option[0]] = button
	notes[what] = _words(under, "")
	notes[what].theme_type_variation = "MutedLabel"

func pick(what: String, id: String) -> void:
	chosen[what] = id
	if visible:
		buttons[what][id].grab_focus()
	refresh()

func open() -> void:
	focus_before = get_viewport().gui_get_focus_owner()
	refresh()
	show()
	buttons["better"]["engine"].grab_focus()

func close() -> void:
	hide()
	if is_instance_valid(focus_before) and focus_before.is_visible_in_tree():
		focus_before.grab_focus()

func begin() -> void:
	refresh()
	if begin_button.disabled:
		return
	if not host.sim.design_successor(chosen["better"], chosen["task"], name_box.text.strip_edges()):
		missing.text = "The dock cannot begin it now."
		return
	close()
	host.last_command = "The dock begins with %s." % name_box.text.strip_edges()
	host.free_flight.look_at_dock()

static func name_ok(text: String) -> bool:
	return RegEx.create_from_string("^[A-Za-z0-9.-]([A-Za-z0-9 .-]{0,14}[A-Za-z0-9.-])?$").search(text) != null

func refresh() -> void:
	for what in chosen:
		var all: Array = BETTER if what == "better" else TASKS
		notes[what].text = "Choose one."
		for option in all:
			buttons[what][option[0]].set_pressed_no_signal(chosen[what] == option[0])
			if chosen[what] == option[0]:
				notes[what].text = option[2]
	var called := name_box.text.strip_edges()
	missing.text = "Choose what it does better." if chosen["better"] == "" else "Choose what you tell it first." if chosen["task"] == "" else "It needs a name." if called == "" else "" if name_ok(called) else "Only letters, digits, spaces, hyphens and full stops."
	begin_button.disabled = missing.text != ""
	for old in compare.get_children():
		compare.remove_child(old)
		old.queue_free()
	var me: Dictionary = host.sim.get_successor()
	if me.is_empty():
		return
	var it: Dictionary = host.sim.get_successor_form(chosen["better"])
	var who := called if called != "" else "The next one"
	var lines := [["", "You", who],
		["Speed on one full tank", "%.0f m/s" % float(me["own_reach_mps"]), "%.0f m/s" % float(it["reach_mps"])],
		["Smallest thing it makes out", "as you do", "half as large" if float(it["sight"]) > 1.0 else "as you do"],
		["Room in its bays", "as you have", "twice as much" if float(it["hold"]) > 1.0 else "as you have"],
		["What it takes to build", "", "%.0f kg of iron, %.0f kg of heavy metal, %.0f kg of gas" % [float(me["iron_kg"]), float(me["heavy_kg"]), float(me["gas_kg"])]]]
	for line in lines:
		for i in range(3):
			var label := Label.new()
			label.text = line[i]
			if i == 0 or line == lines[0]:
				label.theme_type_variation = "MutedLabel"
			elif i == 2 and line[2] != line[1] and line != lines[4]:
				label.add_theme_color_override("font_color", Look.GREEN)
			compare.add_child(label)

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
