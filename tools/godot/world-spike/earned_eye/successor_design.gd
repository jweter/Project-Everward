extends CanvasLayer
## The design of the first child (docs/FIRST_SUCCESSOR_MK1.md): the one thing it does better than
## its maker, the first thing it is told, and its name. Nothing is chosen beforehand.
const Look := preload("res://earned_eye/interface_theme.gd")
const BETTER := [
	["engine", "How far it can go", "Three more chambers round the main engine, and a hotter jet. It is sooner everywhere, and can cross a gap that the others cannot."],
	["eye", "What it can see", "A second eye under gold, for warmth. It finds what is dark but not cold, and looks closer without being asked."],
	["hold", "What it can carry", "Two long bays on its flanks, with room to bring the parts of a dock along. It builds in half the time and sends home twice as much."]]
const TASKS := [
	["look", "Look, and tell me what is there", "It goes as far as its tank allows, and writes to you from every place."],
	["dock", "Build a dock where you arrive", "It stays where there is ice and iron. Others can fill two tanks there, and you get parcels from it."],
	["spread", "Go on, and make others", "It stays where there is ice and iron, and makes others there. It will choose who comes after it. You will not."]]

var host: Node
var shade: ColorRect
var name_box: LineEdit
var version_box: LineEdit
var version_note: Label
var offered := ""                # the version name that was put there for you
var missing: Label
var compare: GridContainer
var begin_button: Button
var chosen := {"better":"", "task":""}
var buttons := {"better":{}, "task":{}}
var notes := {}
var focus_before: Control
var form: VBoxContainer
var inspect_button: Button
var preview: VBoxContainer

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
	form = rows
	var header := HBoxContainer.new()
	rows.add_child(header)
	_heading(header, "THE NEXT ONE")
	inspect_button = Button.new()
	inspect_button.text = "Preview hull"
	inspect_button.pressed.connect(inspect_hull)
	header.add_child(inspect_button)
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
	_heading(line, "Its version")
	version_box = LineEdit.new()
	version_box.custom_minimum_size.x = 220
	version_box.placeholder_text = "The name of the design"
	version_box.max_length = 16
	version_box.text_changed.connect(func(_t): refresh())
	version_box.text_submitted.connect(func(_t): begin())
	line.add_child(version_box)
	version_note = _words(rows, "")
	version_note.theme_type_variation = "MutedLabel"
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
	chosen = {"better":"", "task":""}
	name_box.text = ""
	version_box.text = ""
	offered = ""
	refresh()
	show()
	buttons["better"]["engine"].grab_focus()

## Use the same assembled hull as change-of-body. Allocate only while inspecting.
func inspect_hull() -> void:
	var variant := String(chosen["better"])
	if preview != null or variant.is_empty():
		return
	preview = VBoxContainer.new()
	form.get_parent().add_child(preview)
	form.hide()
	var caption := {"engine":"Extra engine chambers", "eye":"Thermal eye", "hold":"Extended cargo bays"}
	_heading(preview, version_box.text.strip_edges() + "  /  " + String(caption[variant]))
	var frame := SubViewportContainer.new()
	frame.custom_minimum_size = Vector2(800, 400)
	preview.add_child(frame)
	var stage := SubViewport.new()
	stage.size = Vector2i(800, 400)
	stage.own_world_3d = true
	stage.transparent_bg = true
	frame.add_child(stage)
	stage.render_target_update_mode = SubViewport.UPDATE_ONCE
	var pivot := Node3D.new()
	stage.add_child(pivot)
	var hull := preload("res://earned_eye/successor.gd").new()
	pivot.add_child(hull)
	hull.wear(variant)
	hull.position.z = -hull.MIDDLE
	pivot.rotation.y = 0.55 if variant == "engine" else -0.55
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 8.0
	camera.position = Vector3(16, 5, 0)
	camera.look_at(Vector3.ZERO)
	for side in [1, -1]:
		var light := DirectionalLight3D.new()
		stage.add_child(light)
		light.light_energy = 1.7 if side == 1 else 0.85
		light.light_color = Color("fff0dd") if side == 1 else Color("a2ceff")
		light.rotation_degrees = Vector3(-38 * side, 60 * side, 0)
	frame.gui_input.connect(func(event):
		if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			pivot.rotation.y += event.relative.x * 0.012
			hull.body.rotation.z -= event.relative.y * 0.012
			stage.render_target_update_mode = SubViewport.UPDATE_ONCE)
	var back := Button.new()
	back.text = "Back to design [Esc]    /    Drag the model to rotate"
	back.pressed.connect(end_preview)
	preview.add_child(back)
	back.grab_focus()

func end_preview() -> void:
	if preview == null:
		return
	preview.hide()
	preview.queue_free()
	preview = null
	form.show()
	inspect_button.grab_focus()

func close() -> void:
	end_preview()
	hide()
	if is_instance_valid(focus_before) and focus_before.is_visible_in_tree():
		focus_before.grab_focus()

func begin() -> void:
	refresh()
	if begin_button.disabled:
		return
	if not host.sim.design_successor(chosen["better"], chosen["task"], name_box.text.strip_edges(), version_box.text.strip_edges()):
		missing.text = "The dock cannot begin it now."
		return
	close()
	host.last_command = "The dock begins with %s: %s." % [name_box.text.strip_edges(), version_line(version_box.text.strip_edges(), int(host.sim.get_successor()["version"]))]
	host.free_flight.look_at_dock()

static func name_ok(text: String) -> bool:
	return RegEx.create_from_string("^[A-Za-z0-9.-]([A-Za-z0-9 .-]{0,14}[A-Za-z0-9.-])?$").search(text) != null

## A version as it is written everywhere: its name and its number.
static func version_line(called: String, number: int) -> String:
	return "%s, version %d" % [called, number] if called != "" else "Version %d, unnamed" % number

## The design that name belongs to already, empty for a new one.
func had(text: String) -> Dictionary:
	for one in host.sim.get_designs()["all"]:
		if one["name"] == text and text != "":
			return one
	return {}

## What comes of the version name that stands there, and why it cannot be used.
func _version() -> String:
	var all: Dictionary = host.sim.get_designs()
	if chosen["better"] != "" and version_box.text == offered:       # yours is never written over
		offered = String(all["free"][chosen["better"]])
		version_box.text = offered
	var text := version_box.text.strip_edges()
	var same := had(text)
	var from := "the wreck you woke in" if int(all["mine"]) == 1 else "the version you are"
	version_note.text = "A new design is version %d. It comes from version %d, %s." % [int(all["next"]), int(all["mine"]), from]
	if same.is_empty():
		return "" if chosen["better"] == "" else "Its version needs a name." if text == "" else "" if name_ok(text) else "A version name has only letters, digits, spaces, hyphens and full stops."
	version_note.text = "This builds version %d once more. For a new design, give it another name." % int(same["version"])
	return "" if chosen["better"] in ["", same["better"]] else "%s does something else better. Give this one another name." % text

## No two of them answer to one name.
func taken(text: String) -> bool:
	var f: Dictionary = host.sim.get_family() if host.sim.has_method("get_family") else {}
	var body: Dictionary = host.sim.get_legacy() if host.sim.has_method("get_legacy") else {}
	return f.get("children", []).any(func(c): return c["name"] == text) or String(body.get("name", "")) == text

func refresh() -> void:
	inspect_button.disabled = chosen["better"] == ""
	for what in chosen:
		var all: Array = BETTER if what == "better" else TASKS
		notes[what].text = "Choose one."
		for option in all:
			buttons[what][option[0]].set_pressed_no_signal(chosen[what] == option[0])
			if chosen[what] == option[0]:
				notes[what].text = option[2]
	var called := name_box.text.strip_edges()
	missing.text = "Choose what it does better." if chosen["better"] == "" else "Choose what you tell it first." if chosen["task"] == "" else "It needs a name." if called == "" else "Somebody has that name already." if taken(called) else "" if name_ok(called) else "Only letters, digits, spaces, hyphens and full stops."
	var wrong := _version()
	if missing.text == "":
		missing.text = wrong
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
	var f: Dictionary = host.sim.get_family() if host.sim.has_method("get_family") else {}
	if not f.is_empty() and f["places"][3]["told"]:
		var far: bool = f["last_open"] or float(it["reach_mps"]) >= float(f["last_step_mps"])
		lines.insert(4, ["Gets to the last place out there", "", "yes" if far else "no, it takes %.0f m/s" % float(f["last_step_mps"])])
	for line in lines:
		for i in range(3):
			var label := Label.new()
			label.text = line[i]
			if i == 0 or line == lines[0]:
				label.theme_type_variation = "MutedLabel"
			elif i == 2 and line[2] != line[1] and line != lines[-1]:
				label.add_theme_color_override("font_color", Look.GREEN)
			compare.add_child(label)

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if preview != null:
			end_preview()
		else:
			close()
		get_viewport().set_input_as_handled()
