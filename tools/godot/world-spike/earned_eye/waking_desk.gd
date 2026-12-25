extends CanvasLayer
## Whole and dark in the ring (docs/CHANGE_OF_BODY_MK1.md): wake it, and it is somebody else, or
## move into it. Which of the two it was cannot be taken back, so nothing is chosen beforehand.
const Look := preload("res://earned_eye/interface_theme.gd")

var host: Node
var shade: ColorRect
var heading: Label
var others: Label
var mine: Label
var wake_button: Button
var move_button: Button
var cancel: Button
var missing: Label
var focus_before: Control

func mount(eye: Node) -> void:
	name = "WakingDesk"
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
	rows.add_theme_constant_override("separation", 14)
	box.add_child(rows)
	heading = _label(rows, "HeadingLabel")
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 28)
	rows.add_child(both)
	var left := _side(both)
	others = _label(left, "")
	wake_button = _button(left, wake)
	var right := _side(both)
	mine = _label(right, "")
	move_button = _button(right, move)
	missing = _label(rows, "MutedLabel")
	cancel = _button(rows, close)
	cancel.text = "Not yet [Esc]"
	cancel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hide()

func _side(under: Node) -> VBoxContainer:
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 400
	side.add_theme_constant_override("separation", 12)
	under.add_child(side)
	return side

func _label(under: Node, kind: String) -> Label:
	var label := Label.new()
	label.theme_type_variation = kind
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	under.add_child(label)
	return label

func _button(under: Node, act: Callable) -> Button:
	var button := Button.new()
	button.pressed.connect(act)
	under.add_child(button)
	return button

func open() -> void:
	focus_before = get_viewport().gui_get_focus_owner()
	refresh()
	show()
	cancel.grab_focus()

func close() -> void:
	hide()
	if is_instance_valid(focus_before) and focus_before.is_visible_in_tree():
		focus_before.grab_focus()

func refresh() -> void:
	var c: Dictionary = host.sim.get_successor()
	var form: Dictionary = host.sim.get_successor_form(c["better"])
	var who := String(c["name"])
	heading.text = "NOBODY IS IN IT YET"
	others.text = "Wake %s, and it is somebody else. It starts with what you know today, does first what you told it, and goes its own way.\n\nYou stay in the body you have." % who
	wake_button.text = "Wake %s" % who
	mine.text = "Or move into it yourself. It weighs %.0f kg, a third of what you weigh now, and %s Its tank holds %.0f kg of gas.\n\nYour old body stays here and works for the dock. You can change back whenever the two are together." % [float(form["dry_kg"]),
		{"engine":"its engine goes farther on the same gas.", "eye":"its eye can look closer.", "hold":"its hauler carries twice as much."}[c["better"]], float(c["gas_kg"])]
	move_button.text = "Move into %s" % who
	wake_button.disabled = not String(c["wake_blocker"]).is_empty()
	move_button.disabled = not String(c["body_blocker"]).is_empty()
	missing.text = "" if not move_button.disabled or wake_button.disabled else "To move: %s." % (String(c["body_blocker"]).left(1).to_lower() + String(c["body_blocker"]).substr(1))
	missing.visible = missing.text != ""

func wake() -> void:
	close()
	host.work_dock("wake")

func move() -> void:
	close()
	host.move_in()

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
